import Msg;

/**
 * El servidor dedicado en Node, para Eternaltwin (anadido del port): `node build/server.js`. Lo mismo que `hl server.hl`, pero
 * todo lo guardado va a PostgreSQL (PgStore) y nada a una carpeta; se configura con variables de entorno (o un archivo .env en
 * la carpeta de trabajo, el que escribe Katal, el desplegador de Eternaltwin; las variables ya puestas mandan):
 * - GALAXY55_PORT: puerto TCP del juego (si no, 55055); GALAXY55_HOST: donde escucha (0.0.0.0, todas las interfaces);
 * - PORT: puerto HTTP del juego web (NodeHttp: cuentas de Eternaltwin, archivos de las cuentas), el main_port de Katal (si no,
 *   8080); GALAXY55_HTTP_HOST: donde escucha (::, todas las interfaces, IPv6 e IPv4: los upstream de nginx son [::1]);
 * - SELF_URL, ETERNALTWIN_URL, ETERNALTWIN_CLIENT_ID y ETERNALTWIN_CLIENT_SECRET (los pone Katal): entrar con Eternaltwin;
 *   GALAXY55_WEB_DIR: carpeta del juego web que sirve el HTTP (solo desarrollo: en produccion la sirve nginx);
 * - GALAXY55_DATABASE_URL: postgres://usuario:contrasena@host:puerto/base (si no, DATABASE_URL, la de Katal; si no, las PGHOST,
 *   PGPORT, PGDATABASE, PGUSER y PGPASSWORD de PostgreSQL); GALAXY55_DATABASE_SCHEMA: esquema de las tablas (si no, public);
 * - GALAXY55_NAME: nombre del servidor en el juego (si no, el guardado; "Galaxy 55" la primera vez);
 * - GALAXY55_OWNER: uid (16 cifras hexadecimales) del propietario: el registro lo da cuando un jugador entra ("joins (uid,").
 *   Sin el, nadie pasa a ser propietario solo por entrar el primero (GALAXY55_FIRST_PLAYER_OWNER=1: como el dedicado de siempre).
 * Ordenes por la entrada estandar si la hay (las de ServerMain: list, kick, ban, op, say, save, stop...). SIGTERM y SIGINT
 * paran el servidor: avisa a los jugadores, guarda y espera a que PostgreSQL lo tenga todo (20 s como mucho).
 */
class NodeServer {

	static var server : GameServer;
	static var store : PgStore;
	/** el HTTP del juego web (sessionOf: la sesion de Eternaltwin de una peticion) */
	public static var http(default, null) : NodeHttp;
	static var loop : js.node.Timers.Timeout;
	static var stopping = false;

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

	static function dbConfig() : Dynamic {
		var config : Dynamic = { max : 4, idleTimeoutMillis : 60000 };
		var url = env("GALAXY55_DATABASE_URL");
		if( url == null ) url = env("DATABASE_URL");
		if( url != null ) config.connectionString = url;
		return config;
	}

	static function gamePort() : Int {
		return intEnv("GALAXY55_PORT", GameServer.DEFAULT_PORT);
	}

	public static inline var HTTP_DEFAULT_PORT = 8080;

	static function httpPort() : Int {
		return intEnv("PORT", HTTP_DEFAULT_PORT);
	}

	static function errorText( e : Dynamic ) : String {
		return e != null && e.message != null ? e.message : Std.string(e);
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

	/**
	 * `node build/server.js --web-page public/index.html`: la pagina del dominio del servidor (katal:build: nginx sirve public/),
	 * con la direccion que se pone en el juego: GALAXY55_ADDRESS si esta (otro puerto publico), si no el host de SELF_URL (el
	 * dominio, en el .env de Katal) y el puerto del juego
	 */
	public static function webPage( file : String ) {
		var address = env("GALAXY55_ADDRESS");
		if( address == null ) {
			var self = env("SELF_URL");
			var host = self == null ? null : try (js.Syntax.code("new URL({0})", self) : Dynamic).hostname catch( e : Dynamic ) null;
			if( host == null || host == "" ) host = "localhost";
			address = host + ":" + gamePort();
		}
		var name = env("GALAXY55_NAME");
		var html = Res.text("index.html");
		for( kv in [["{{ADDRESS}}", address], ["{{VERSION}}", GameVersion.VERSION], ["{{NAME}}", name == null ? "Galaxy 55" : ServerFiles.cleanName(name)]] )
			html = html.split(kv[0]).join(StringTools.htmlEscape(kv[1], true));
		var dir = haxe.io.Path.directory(file);
		if( dir != "" ) sys.FileSystem.createDirectory(dir);
		sys.io.File.saveContent(file, html);
		Sys.println(file + ": " + address);
	}

	/**
	 * `node server.js --import-kubes CARPETA`: los .kube de la carpeta (los del editor de kubes del juego) a la tabla kubes, con el
	 * nombre del archivo sin .kube; el servidor los manda a los jugadores desde su siguiente arranque. Uno con el mismo nombre se
	 * sustituye (sus bloques del mundo pasan a ser los del nuevo: el numero va con el nombre, server_files "kubes.json")
	 */
	public static function importKubes( dir : String ) {
		var names = try sys.FileSystem.readDirectory(dir) catch( e : Dynamic ) {
			Sys.println("cannot read " + dir + ": " + e);
			js.Node.process.exit(1);
			null;
		};
		PgStore.open(dbConfig(), env("GALAXY55_DATABASE_SCHEMA"), s -> Sys.println(s)).then(function( s : PgStore ) {
			names.sort(Reflect.compare);
			var n = 0;
			for( f in names ) {
				if( !StringTools.endsWith(f.toLowerCase(), ".kube") ) continue;
				var id = f.substr(0, f.length - 5).toLowerCase();
				if( !~/^[a-z0-9_.\-]{1,40}$/.match(id) ) {
					Sys.println("skipped (name): " + f);
					continue;
				}
				var data = sys.io.File.getBytes(dir + "/" + f);
				var k = try KubeCore.fromKubeFile(data, id) catch( e : Dynamic ) null;
				if( k == null ) {
					Sys.println("skipped (not a kube): " + f);
					continue;
				}
				s.setKube(id, data);
				Sys.println("kube " + id);
				n++;
			}
			s.drain(20000, function( ok : Bool ) {
				Sys.println(ok ? n + " kube(s) imported" : "database unreachable: import not finished");
				s.end().then(function(_) {
					js.Node.process.exit(ok ? 0 : 1);
					return null;
				});
			});
			return null;
		}, function( e : Dynamic ) {
			Sys.println("cannot open the database: " + errorText(e));
			js.Node.process.exit(1);
			return null;
		});
	}

	public static function start() {
		var port = gamePort();
		var host = env("GALAXY55_HOST");
		if( host == null ) host = "0.0.0.0";
		var webPort = httpPort();
		if( webPort == port ) {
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

	static function run( host : String, port : Int, webPort : Int ) {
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
		var changed = false;
		// ni red local ni router: un servidor con su puerto abierto en Internet
		if( files.options.lanVisible || files.options.upnp || files.options.port != port ) {
			files.options.lanVisible = false;
			files.options.upnp = false;
			files.options.port = port;
			changed = true;
		}
		if( changed ) files.saveOptions();
		server.genBudgetMs = 15;
		server.loadKubes(null);
		server.onListenError = function(_) shutdown(1);
		server.listen(host, port);
		Sys.println("Galaxy 55 - server \"" + files.options.name + "\" on " + host + ":" + port + " (fingerprint " + server.fingerprint + ")");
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
		var config : NodeHttp.NodeHttpConfig = {
			selfUrl : env("SELF_URL"),
			etwinUrl : env("ETERNALTWIN_URL"),
			clientId : env("ETERNALTWIN_CLIENT_ID"),
			clientSecret : env("ETERNALTWIN_CLIENT_SECRET"),
			webDir : webDir,
			status : () -> { name : server.files.options.name, version : GameVersion.VERSION, online : server.playersOnline() },
			log : s -> server.files.log(s),
		};
		var web = new WebStore(store.pool);
		function listen( h : String ) {
			http = NodeHttp.open(h, port, web, config, function() {
				server.files.log("web: HTTP on [" + h + "]:" + port + (webDir != null ? " (serving " + webDir + ")" : ""));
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
		}
		listen(host);
	}

	/** para el servidor: los jugadores lo saben, se guarda todo y se espera a PostgreSQL */
	static function shutdown( code : Int ) {
		if( stopping ) return;
		stopping = true;
		if( loop != null ) js.Node.clearInterval(loop);
		if( http != null ) try http.close() catch( e : Dynamic ) {}
		if( server != null ) try server.stop() catch( e : Dynamic ) Sys.println("server error [stop]: " + e);
		if( store == null ) {
			js.Node.process.exit(code);
			return;
		}
		store.drain(20000, function( ok : Bool ) {
			if( !ok ) Sys.println("database: " + store.pendingWrites() + " transaction(s) not written (database unreachable)");
			store.end().then(function(_) {
				js.Node.process.exit(ok ? code : 1);
				return null;
			}, function(_) {
				js.Node.process.exit(ok ? code : 1);
				return null;
			});
		});
	}
}
