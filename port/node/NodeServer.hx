import Msg;

/**
 * El servidor dedicado en Node, para Eternaltwin (anadido del port): `node server.js`. Lo mismo que `hl server.hl`, pero todo lo
 * guardado va a PostgreSQL (PgStore) y nada a una carpeta; se configura con variables de entorno:
 * - GALAXY55_PORT: puerto TCP del juego (55055); GALAXY55_HOST: donde escucha (0.0.0.0, todas las interfaces);
 * - GALAXY55_DATABASE_URL: postgres://usuario:contrasena@host:puerto/base; sin ella, las PGHOST, PGPORT, PGDATABASE, PGUSER y
 *   PGPASSWORD de PostgreSQL; GALAXY55_DATABASE_SCHEMA: esquema de las tablas (si no, el de siempre, public);
 * - GALAXY55_NAME: nombre del servidor en el juego (si no, el guardado; "Galaxy 55" la primera vez);
 * - GALAXY55_OWNER: uid (16 cifras hexadecimales) del propietario: el registro lo da cuando un jugador entra ("joins (uid,").
 *   Sin el, nadie pasa a ser propietario solo por entrar el primero (GALAXY55_FIRST_PLAYER_OWNER=1: como el dedicado de siempre).
 * Ordenes por la entrada estandar si la hay (las de ServerMain: list, kick, ban, op, say, save, stop...). SIGTERM y SIGINT
 * paran el servidor: avisa a los jugadores, guarda y espera a que PostgreSQL lo tenga todo (20 s como mucho).
 */
class NodeServer {

	static var server : GameServer;
	static var store : PgStore;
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
		if( url != null ) config.connectionString = url;
		return config;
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
			Sys.println("cannot open the database: " + (e != null && e.message != null ? e.message : Std.string(e)));
			js.Node.process.exit(1);
			return null;
		});
	}

	public static function start() {
		var port = intEnv("GALAXY55_PORT", GameServer.DEFAULT_PORT);
		var host = env("GALAXY55_HOST");
		if( host == null ) host = "0.0.0.0";
		var config = dbConfig();
		Sys.println("Galaxy 55 - server v" + GameVersion.VERSION + " (Node " + js.Node.process.version + "): opening the database");
		PgStore.open(config, env("GALAXY55_DATABASE_SCHEMA"), s -> Sys.println(s)).then(function( s : PgStore ) {
			store = s;
			Sys.println("database: " + store.summary());
			try run(host, port) catch( e : Dynamic ) {
				Sys.println("server stopped: " + e);
				shutdown(1);
			}
			return null;
		}, function( e : Dynamic ) {
			Sys.println("cannot open the database: " + (e != null && e.message != null ? e.message : Std.string(e)));
			js.Node.process.exit(1);
			return null;
		});
	}

	static function run( host : String, port : Int ) {
		server = new GameServer("serveur", store);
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
		var name = env("GALAXY55_NAME");
		var changed = false;
		if( name != null && ServerFiles.cleanName(name) != files.options.name ) {
			files.options.name = ServerFiles.cleanName(name);
			changed = true;
		}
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

	/** para el servidor: los jugadores lo saben, se guarda todo y se espera a PostgreSQL */
	static function shutdown( code : Int ) {
		if( stopping ) return;
		stopping = true;
		if( loop != null ) js.Node.clearInterval(loop);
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
