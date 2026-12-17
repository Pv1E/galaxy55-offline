import Msg;

/**
 * El servidor dedicado en Node, para Eternaltwin (anadido del port): `node build/server.js`. Lo mismo que `hl server.hl`, pero
 * todo lo guardado va a PostgreSQL (PgStore) y nada a una carpeta; se configura con variables de entorno (o un archivo .env en
 * la carpeta de trabajo, el que escribe Katal, el desplegador de Eternaltwin; las variables ya puestas mandan):
 * - GALAXY55_PORT: puerto TCP del juego para los clientes del PC, solo si se pone (pruebas: RemoteTest); sin el, el servidor es
 *   solo para el navegador, por el WebSocket /ws del HTTP; GALAXY55_HOST: donde escucha (0.0.0.0, todas las interfaces). Nunca en
 *   el despliegue de Eternaltwin (el registro lo avisa al arrancar);
 * - GALAXY55_REQUIRE_ETWIN: 0 deja entrar sin cuenta de Eternaltwin (con la identidad del juego, pruebas); si no, solo con
 *   cuenta, la de la sesion del WebSocket. Tampoco en el despliegue (el registro lo avisa);
 * - PORT: puerto HTTP del juego web (NodeHttp: cuentas de Eternaltwin, archivos de las cuentas), el main_port de Katal (si no,
 *   8080); GALAXY55_HTTP_HOST: donde escucha (::, todas las interfaces, IPv6 e IPv4: los upstream de nginx son [::1]). Se queda
 *   en :: aunque solo nginx de la misma maquina deba llegar: la direccion que usa el nginx de Katal no se ha podido comprobar, y
 *   una que no fuera la suya dejaria el juego sin servidor. ::1 lo cierra al exterior una vez comprobado; si no, el cortafuegos;
 * - SELF_URL, ETERNALTWIN_URL, ETERNALTWIN_CLIENT_ID y ETERNALTWIN_CLIENT_SECRET (los pone Katal): entrar con Eternaltwin;
 *   GALAXY55_WEB_DIR: carpeta del juego web que sirve el HTTP (solo desarrollo: en produccion la sirve nginx);
 * - GALAXY55_DATABASE_URL: postgres://usuario:contrasena@host:puerto/base (si no, DATABASE_URL, la de Katal; si no, las PGHOST,
 *   PGPORT, PGDATABASE, PGUSER y PGPASSWORD de PostgreSQL); GALAXY55_DATABASE_SCHEMA: esquema de las tablas (si no, public);
 * - GALAXY55_NAME: nombre del servidor en el juego (si no, el guardado; "Galaxy 55" la primera vez);
 * - GALAXY55_OWNER: uid (16 cifras hexadecimales) del propietario: el registro lo da cuando un jugador entra ("joins (uid,").
 *   Sin el, nadie pasa a ser propietario solo por entrar el primero (GALAXY55_FIRST_PLAYER_OWNER=1: como el dedicado de siempre).
 * - GALAXY55_OPERATORS: ids de cuentas de Eternaltwin (separados por comas o espacios) que llevan el servidor: como el
 *   propietario y con el creativo y las licencias sin limite (GameServer.operators). El id esta en la direccion del perfil en
 *   eternaltwin.org y en /api/session de este servidor.
 * Ordenes por la entrada estandar si la hay (las de ServerMain: list, kick, ban, op, say, save, stop...). SIGTERM y SIGINT
 * paran el servidor: avisa a los jugadores, guarda y espera a que PostgreSQL lo tenga todo (20 s como mucho). Un error que nadie
 * captura lo para igual, pero sale con 1 (catchErrors).
 */
class NodeServer {

	static var server : GameServer;
	static var store : PgStore;
	/** el HTTP del juego web (sessionOf: la sesion de Eternaltwin de una peticion) */
	public static var http(default, null) : NodeHttp;
	static var loop : js.node.Timers.Timeout;
	static var stopping = false;
	/** codigo de salida de shutdown: el mas alto pedido (un error sin capturar durante una parada normal sale tambien con 1) */
	static var exitCode = 0;
	static var dying = false;

	static function env( name : String ) : Null<String> {
		var v = Sys.getEnv(name);
		return v == null || StringTools.trim(v) == "" ? null : StringTools.trim(v);
	}

	static function intEnv( name : String, def : Int ) : Int {
		var v = env(name);
		if( v == null ) return def;
		var n = Std.parseInt(v);
		if( n == null || n <= 0 || n > 65535 ) {
			Sys.println(name + ": not a port number (" + v + ")");
			js.Node.process.exit(1);
		}
		return n;
	}

	/**
	 * conexiones a PostgreSQL: DB_MAX en todo, de ellas WEB_DB como mucho para las paginas (PgGate: cuentas, archivos, galeria).
	 * El juego no usa mas de 2 a la vez (sus transacciones una detras de otra y la relectura de server_files): siempre las tiene.
	 * Las peticiones de las paginas esperan su turno, WEB_DB_QUEUE como mucho y WEB_DB_WAIT_MS cada una (si no, 503)
	 */
	static inline var DB_MAX = 4;
	static inline var WEB_DB = 2;
	static inline var WEB_DB_QUEUE = 64;
	static inline var WEB_DB_WAIT_MS = 10000;

	static function dbConfig() : Dynamic {
		var config : Dynamic = { max : DB_MAX, idleTimeoutMillis : 60000 };
		var url = env("GALAXY55_DATABASE_URL");
		if( url == null ) url = env("DATABASE_URL");
		if( url != null ) config.connectionString = url;
		return config;
	}

	/** el puerto TCP de los clientes del PC; null sin GALAXY55_PORT (el servidor de Eternaltwin es para el navegador) */
	static function gamePort() : Null<Int> {
		return env("GALAXY55_PORT") == null ? null : intEnv("GALAXY55_PORT", GameServer.DEFAULT_PORT);
	}

	public static inline var HTTP_DEFAULT_PORT = 8080;

	static function httpPort() : Int {
		return intEnv("PORT", HTTP_DEFAULT_PORT);
	}

	static function errorText( e : Dynamic ) : String {
		return e != null && e.message != null ? e.message : Std.string(e);
	}

	/** el error con su pila, si la tiene */
	static function stackText( e : Dynamic ) : String {
		var s : Dynamic = e == null ? null : e.stack;
		return Std.isOfType(s, String) ? s : errorText(e);
	}

	static function log( s : String ) {
		if( server != null ) server.files.log(s) else Sys.println(s);
	}

	/**
	 * Lo que nadie captura (en un callback de la red, de la base o de un temporizador: la vuelta del servidor ya tiene su try)
	 * paraba Node en seco, sin avisar a los jugadores ni guardar lo ultimo. Un error sin capturar se apunta y para el servidor
	 * como SIGTERM (shutdown: aviso, mundos guardados, espera a PostgreSQL), pero sale con 1. Una promesa rechazada que nadie
	 * espera solo se apunta, y el servidor sigue (Node, desde la version 15, tambien se paraba por ella)
	 */
	static function catchErrors() {
		js.Node.process.on("uncaughtException", function( e : Dynamic ) {
			log("server error [uncaught, stopping]: " + stackText(e));
			js.Node.process.exitCode = 1;
			if( !dying ) {
				dying = true;
				// si la parada se queda colgada (el error salto dentro de ella), sale igual despues de los 20 s de PostgreSQL
				var t = js.Node.setTimeout(function() js.Node.process.exit(1), 30000);
				t.unref();
			}
			shutdown(1);
		});
		js.Node.process.on("unhandledRejection", function( e : Dynamic ) log("server error [unhandled rejection]: " + stackText(e)));
	}

	/**
	 * Las variables del archivo .env de la carpeta de trabajo (KEY=valor por linea; # comentario), sin pisar las ya puestas: Katal
	 * lo escribe en la raiz del repo (DATABASE_URL, PORT, SELF_URL...) y el servicio arranca ahi sin pasarlas
	 */
	public static function loadEnvFile() {
		var path = haxe.io.Path.join([Sys.getCwd(), ".env"]);
		if( !sys.FileSystem.exists(path) ) return;
		var text = try sys.io.File.getContent(path) catch( e : Dynamic ) null;
		if( text == null ) {
			Sys.println(".env: cannot read " + path);
			return;
		}
		for( line in ~/\r?\n/g.split(text) ) {
			var l = StringTools.trim(line);
			if( StringTools.startsWith(l, "export ") ) l = StringTools.trim(l.substr(7));
			var i = l.indexOf("=");
			if( l.charAt(0) == "#" || i <= 0 ) continue;
			var k = StringTools.trim(l.substr(0, i));
			var v = StringTools.trim(l.substr(i + 1));
			var q = v.charAt(0);
			if( v.length >= 2 && (q == '"' || q == "'") && v.charAt(v.length - 1) == q ) v = v.substr(1, v.length - 2);
			if( Sys.getEnv(k) == null ) Sys.putEnv(k, v);
		}
	}

	/** `node build/server.js --db-sync`: crea las tablas que falten y sale (katal:db:sync, con el rol admin de la base) */
	public static function dbSync() {
		PgStore.sync(dbConfig(), env("GALAXY55_DATABASE_SCHEMA"), s -> Sys.println(s)).then(function(_) {
			js.Node.process.exit(0);
			return null;
		}, function( e : Dynamic ) {
			Sys.println("cannot prepare the database: " + errorText(e));
			js.Node.process.exit(1);
			return null;
		});
	}

	public static function start() {
		catchErrors();
		var port = gamePort();
		var host = env("GALAXY55_HOST");
		if( host == null ) host = "0.0.0.0";
		var webPort = httpPort();
		if( port != null && webPort == port ) {
			Sys.println("PORT and GALAXY55_PORT are the same (" + port + "): the web server and the game need one port each");
			js.Node.process.exit(1);
		}
		var config = dbConfig();
		Sys.println("Galaxy 55 - server v" + GameVersion.VERSION + " (Node " + js.Node.process.version + "): opening the database");
		PgStore.open(config, env("GALAXY55_DATABASE_SCHEMA"), s -> Sys.println(s)).then(function( s : PgStore ) {
			store = s;
			Sys.println("database: " + store.summary());
			try run(host, port, webPort) catch( e : Dynamic ) {
				Sys.println("server stopped: " + e);
				shutdown(1);
			}
			return null;
		}, function( e : Dynamic ) {
			Sys.println("cannot open the database: " + errorText(e));
			js.Node.process.exit(1);
			return null;
		});
	}

	static function run( host : String, port : Null<Int>, webPort : Int ) {
		server = new GameServer("serveur", store, env("GALAXY55_NAME"));
		var files = server.files;
		server.firstPlayerOwns = env("GALAXY55_FIRST_PLAYER_OWNER") == "1";
		var owner = env("GALAXY55_OWNER");
		if( owner != null ) {
			owner = owner.toLowerCase();
			if( !~/^[0-9a-f]{16}$/.match(owner) ) Sys.println("GALAXY55_OWNER: not a player id (16 hexadecimal digits): " + owner);
			else if( files.ownerUid != owner ) {
				files.setOwner(owner);
				files.log("owner set by GALAXY55_OWNER: " + owner);
			}
		}
		var ops = env("GALAXY55_OPERATORS");
		if( ops != null ) {
			for( id in ~/[\s,;]+/g.split(ops.toLowerCase()) ) {
				if( id == "" ) continue;
				if( ~/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.match(id) ) server.operators.set(id, true);
				else Sys.println("GALAXY55_OPERATORS: not an Eternaltwin account id: " + id);
			}
			files.log("operators (GALAXY55_OPERATORS): " + Lambda.count(server.operators) + " Eternaltwin accounts");
		}
		var changed = false;
		// ni red local ni router: un servidor con su puerto abierto en Internet
		var tcpPort = port == null ? 0 : port;
		if( files.options.lanVisible || files.options.upnp || files.options.port != tcpPort ) {
			files.options.lanVisible = false;
			files.options.upnp = false;
			files.options.port = tcpPort;
			changed = true;
		}
		// lo que se pierde al morir queda siempre en el suelo (deposito a la muerte), y nadie lo cambia en el juego (fixedOptions)
		if( !files.options.deathDrop ) {
			files.options.deathDrop = true;
			changed = true;
		}
		if( changed ) files.saveOptions();
		server.fixedOptions = true;
		server.genBudgetMs = 15;
		// el mundo de Eternaltwin: aventura clasica (creativo y licencias sin limite: los operadores y a quien ellos se los den),
		// solo con cuenta de Eternaltwin, y solo los bloques oficiales del juego (ningun kube del editor)
		server.adventureWorld = true;
		server.adventureGrants = true;
		server.requireAccount = env("GALAXY55_REQUIRE_ETWIN") != "0";
		if( !server.requireAccount ) files.log("WARNING: GALAXY55_REQUIRE_ETWIN=0, players can join without an Eternaltwin account (tests only)");
		if( port != null ) files.log("WARNING: GALAXY55_PORT is set, the TCP port of the PC game is open on " + host + ":" + port + " (tests only)");
		server.officialKubesOnly();
		server.loadKubes(null);
		// anti-triche (ServerAnticheat): siempre, salvo GALAXY55_ANTICHEAT=0
		server.cheat.enabled = env("GALAXY55_ANTICHEAT") != "0";
		// sus limites ya (unas decimas de segundo de simulacion), no al llegar el primer jugador
		if( server.cheat.enabled ) server.cheat.limitsOf(HeroStats.of(null));
		else files.log("anticheat off (GALAXY55_ANTICHEAT=0)");
		server.onListenError = function(_) shutdown(1);
		if( port != null ) {
			server.listen(host, port);
			Sys.println("Galaxy 55 - server \"" + files.options.name + "\" on " + host + ":" + port + " (fingerprint " + server.fingerprint + ")");
		} else
			Sys.println("Galaxy 55 - server \"" + files.options.name + "\": browsers only, WebSocket /ws on port " + webPort + " (fingerprint " + server.fingerprint + ")");
		openHttp(webPort);
		var last = haxe.Timer.stamp();
		loop = js.Node.setInterval(function() {
			var now = haxe.Timer.stamp();
			var dt = now - last;
			last = now;
			if( dt > 0.25 ) dt = 0.25;
			try server.pump(dt) catch( e : Dynamic ) files.log("server error [loop]: " + e);
		}, 10);
		js.Node.process.on("SIGTERM", function() shutdown(0));
		js.Node.process.on("SIGINT", function() shutdown(0));
		var rl = js.node.Readline.createInterface({ input : js.Node.process.stdin });
		rl.on("line", function( l : String ) {
			if( stopping ) return;
			var ok = try ServerMain.command(server, StringTools.trim(l)) catch( e : Dynamic ) {
				Sys.println("error: " + e);
				true;
			}
			if( !ok ) shutdown(0);
		});
		// sin consola (servicio): la entrada se cierra enseguida y no pasa nada
		rl.on("close", function() {});
	}

	/**
	 * El HTTP del juego web en PORT. Sin GALAXY55_HTTP_HOST escucha en :: (IPv6 e IPv4); si el sistema no tiene IPv6, en 0.0.0.0
	 */
	static function openHttp( port : Int ) {
		var host = env("GALAXY55_HTTP_HOST");
		var fallback = host == null;
		if( host == null ) host = "::";
		var webDir = env("GALAXY55_WEB_DIR");
		var webDb = new PgGate(store.pool, WEB_DB, WEB_DB_QUEUE, WEB_DB_WAIT_MS);
		var config : NodeHttp.NodeHttpConfig = {
			selfUrl : env("SELF_URL"),
			etwinUrl : env("ETERNALTWIN_URL"),
			clientId : env("ETERNALTWIN_CLIENT_ID"),
			clientSecret : env("ETERNALTWIN_CLIENT_SECRET"),
			webDir : webDir,
			status : () -> { name : server.files.options.name, version : GameVersion.VERSION, online : server.playersOnline() },
			played : function( etwinId : String ) : Null<Bool> {
				var uid = server.db.findIdentity("etwin", etwinId);
				if( uid == null ) return false;
				var row = server.db.getPlayer(uid);
				return row != null && row.record != "";
			},
			isOperator : id -> server.operators.exists(id),
			banned : banned,
			sessionEnded : function( key : String ) closeSockets(function( k, _ ) return k == key, "logged out"),
			gallery : new KubeGalleryStore(webDb),
			serverKubes : () -> server.kubes.list,
			log : s -> server.files.log(s),
		};
		var web = new WebStore(webDb);
		function listen( h : String ) {
			http = NodeHttp.open(h, port, web, config, function() {
				server.files.log("web: HTTP and WebSocket /ws on [" + h + "]:" + port + (webDir != null ? " (serving " + webDir + ")" : ""));
			}, function( e : Dynamic ) {
				var code : String = e == null ? null : e.code;
				if( fallback && h == "::" && (code == "EAFNOSUPPORT" || code == "EADDRNOTAVAIL") ) {
					try http.close() catch( _ : Dynamic ) {}
					listen("0.0.0.0");
					return;
				}
				server.files.log("web: cannot listen on [" + h + "]:" + port + " (" + errorText(e) + ")");
				shutdown(1);
			});
			openWebSocket();
		}
		listen(host);
	}

	/**
	 * el WebSocket del juego en /ws del HTTP (nginx de Katal lo pasa con Upgrade al wss_port, el mismo puerto): solo el navegador de
	 * esta pagina (Origin de SELF_URL) y con sesion de Eternaltwin; las conexiones las recoge GameServer (addSource)
	 */
	static function openWebSocket() {
		if( ws != null ) ws.close();
		var self = env("SELF_URL");
		var origin : Null<String> = self == null ? null : try (js.Syntax.code("new URL({0}).origin", self) : String) catch( e : Dynamic ) null;
		if( origin == null ) server.files.log("web: SELF_URL is not set, the WebSocket accepts any Origin (development only)");
		ws = NodeWsListener.attach(http.server, origin, function( req ) {
			var key = http.sessionKey(req);
			return http.socketSession(req).then(function( s ) {
				if( s == null ) return null;
				var acc : Transport.TransportAccount = { id : s.etwinId, name : s.name };
				wsKeys.set(acc, key);
				return acc;
			});
		}, function( s ) server.files.log(s));
		if( !wsSource ) {
			wsSource = true;
			server.addSource(function() {
				var t = ws == null ? null : ws.accept();
				if( t != null ) wsLive.push(t);
				return t;
			});
			revalidateTimer = js.Node.setInterval(revalidate, REVALIDATE_MS);
			revalidateTimer.unref();
		}
	}

	static var ws : NodeWsListener;
	static var wsSource = false;
	/** los WebSocket que el juego ya ha recogido, para revisar sus sesiones (revalidate) */
	static var wsLive = new Array<NodeWsTransport>();
	/** la cuenta de cada WebSocket (el objeto de su account()) -> su sesion (sha-256 del token en hexadecimal) */
	static var wsKeys = new js.lib.WeakMap<String>();
	static var revalidateTimer : js.node.Timers.Timeout;
	/** cada cuanto se revisan las sesiones de los WebSocket abiertos */
	static inline var REVALIDATE_MS = 60000;

	/** la cuenta de Eternaltwin esta prohibida en el servidor (bannis.txt), como al entrar en el juego (un operador nunca) */
	static function banned( etwinId : String ) : Bool {
		if( server.operators.exists(etwinId) ) return false;
		var uid = server.db.findIdentity("etwin", etwinId);
		return uid != null && server.files.banned.exists(uid);
	}

	/** cierra los WebSocket abiertos de las sesiones que cumplen cut (su sesion, su cuenta) */
	static function closeSockets( cut : String -> Transport.TransportAccount -> Bool, why : String ) {
		var live = [];
		for( t in wsLive ) {
			if( t.closed ) continue;
			var acc = t.account();
			if( acc != null && cut(wsKeys.get(acc), acc) ) t.close(why) else live.push(t);
		}
		wsLive = live;
	}

	/**
	 * Un WebSocket se abria con la sesion de la cookie y ya no se miraba mas: seguia abierto tras cerrar la sesion (Deconnexion en
	 * otra pestana, sesion borrada o caducada). Cada REVALIDATE_MS se cierran los de las sesiones que ya no estan en web_sessions y
	 * los de las cuentas prohibidas (el juego ya echa al prohibido al prohibirlo; esto cubre lo demas). Si la base no contesta, se
	 * espera a la vuelta siguiente
	 */
	static function revalidate() {
		closeSockets(function( _, acc ) return banned(acc.id), "banned");
		var keys = [];
		for( t in wsLive ) {
			var acc = t.account();
			var k = acc == null ? null : wsKeys.get(acc);
			if( k != null && keys.indexOf(k) < 0 ) keys.push(k);
		}
		if( keys.length == 0 ) return;
		http.store.liveSessions(keys).then(function( live : Array<String> ) {
			closeSockets(function( k, _ ) return k != null && keys.indexOf(k) >= 0 && live.indexOf(k) < 0, "session ended");
			return null;
		}, function( e : Dynamic ) {
			if( !PgGate.isBusy(e) ) log("web: cannot check the sessions of the open games (" + errorText(e) + ")");
			return null;
		});
	}

	/** para el servidor: los jugadores lo saben, se guarda todo y se espera a PostgreSQL */
	static function shutdown( code : Int ) {
		if( code > exitCode ) exitCode = code;
		if( stopping ) return;
		stopping = true;
		if( loop != null ) js.Node.clearInterval(loop);
		if( revalidateTimer != null ) js.Node.clearInterval(revalidateTimer);
		if( ws != null ) try ws.close() catch( e : Dynamic ) {}
		if( http != null ) try http.close() catch( e : Dynamic ) {}
		if( server != null ) try server.stop() catch( e : Dynamic ) Sys.println("server error [stop]: " + e);
		if( store == null ) {
			js.Node.process.exit(exitCode);
			return;
		}
		store.drain(20000, function( ok : Bool ) {
			if( !ok ) Sys.println("database: " + store.pendingWrites() + " transaction(s) not written (database unreachable)");
			store.end().then(function(_) {
				js.Node.process.exit(ok ? exitCode : 1);
				return null;
			}, function(_) {
				js.Node.process.exit(ok ? exitCode : 1);
				return null;
			});
		});
	}
}
