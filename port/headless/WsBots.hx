import haxe.io.Bytes;
import Msg;
import NetClient.NetEvent;

/**
 * Prueba del servidor de Eternaltwin en marcha por su WebSocket, como el juego del navegador (anadido del port): el servidor de
 * Node con PORT y SELF_URL, la base del .env. Crea en web_sessions una sesion para cada bot (como la que deja la conexion con
 * Eternaltwin, sin pasar por ella) y los bots entran por /ws con su cookie:
 * - sin sesion: 401; con otro Origin: 403;
 * - contra un servidor de esta maquina (sin proxy, como detras de un nginx que no manda X-Real-IP): conexiones que no dicen nada
 *   de una misma cuenta no cierran la puerta a los demas (solo las de mas de esa cuenta, RFull), una X-Real-IP de esta maquina no
 *   quita los limites y una X-Real-IP de verdad cuenta como la IP del jugador;
 * - cada bot entra con su nombre de Eternaltwin, ve a los demas y los oye;
 * - el servidor no manda ningun kube del editor (solo los oficiales);
 * - el primero empieza una partida, aterriza (un SPlanetData grande por el WebSocket), rompe y pone un bloque; despues
 *   /api/session dice played.
 *   node port/out/node/ws_bots.js [BOTS]   (desde la raiz del repo, con el .env del servidor; BOTS: 4 por defecto)
 * Un jugador del navegador conectado a la vez (con su cuenta) ve llegar a los bots y oye lo que dicen.
 */
class WsBots {

	static var fails = 0;
	static var clients = new Array<WsBot>();
	static var steps = new Array<{ name : String, run : (Void -> Void) -> Void }>();
	static var selfUrl : String;
	static var origin : String;
	static var wsUrl : String;
	static var store : WebStore;
	static var pool : Dynamic;
	static var WS : Dynamic;
	/** conexiones que entran por /ws y no dicen nada (sin saludo): cada una ocupa una plaza de las que aun no han entrado */
	static var mutes = new Array<Dynamic>();

	static function check( name : String, ok : Bool, ?info : String ) {
		if( ok ) Sys.println("ok   " + name) else {
			fails++;
			Sys.println("MAL  " + name + (info == null ? "" : " (" + info + ")"));
		}
	}

	/** espera a que se cumpla cond (los clientes se bombean cada 10 ms, el bucle de Node sigue) y llama a next con el resultado */
	static function until( cond : Void -> Bool, secs : Float, next : Bool -> Void ) {
		var t0 = haxe.Timer.stamp();
		var timer : Dynamic = null;
		timer = js.Node.setInterval(function() {
			for( c in clients ) c.pump();
			var ok = cond();
			if( ok || haxe.Timer.stamp() - t0 > secs ) {
				js.Node.clearInterval(timer);
				next(ok);
			}
		}, 10);
	}

	static function step( name : String, run : (Void -> Void) -> Void ) steps.push({ name : name, run : run });

	static function runSteps() {
		if( steps.length == 0 ) return finish();
		var s = steps.shift();
		try s.run(runSteps) catch( e : Dynamic ) {
			check(s.name, false, Std.string(e));
			finish();
		}
	}

	static function finish() {
		for( c in clients ) try c.client.close() catch( e : Dynamic ) {}
		until(() -> false, 0.3, function(_) {
			Sys.println(fails == 0 ? "FIN OK" : "FIN CON " + fails + " FALLOS");
			pool.end();
			js.Node.process.exit(fails == 0 ? 0 : 1);
		});
	}

	/** una conexion al WebSocket con esas cabeceras: el codigo HTTP si la rechaza, 101 si entra */
	static function tryUpgrade( headers : Dynamic, next : Int -> Void ) {
		var ws : Dynamic = js.Syntax.construct(WS, wsUrl, { headers : headers });
		var done = false;
		function end( code : Int ) {
			if( done ) return;
			done = true;
			try ws.terminate() catch( e : Dynamic ) {}
			next(code);
		}
		ws.on("unexpected-response", function( _, res : Dynamic ) end(res.statusCode));
		ws.on("open", function() end(101));
		ws.on("error", function( _ ) end(0));
	}

	/** n conexiones mudas con esas cabeceras; next con cuantas ha cerrado el servidor enseguida (RFull, o rechazada) */
	static function openMutes( n : Int, headers : Dynamic, next : Int -> Void ) {
		var socks = [];
		for( _ in 0...n ) {
			var ws : Dynamic = js.Syntax.construct(WS, wsUrl, { headers : headers, perMessageDeflate : false });
			var s = { ws : ws, gone : false };
			ws.on("message", function( _ ) s.gone = true);
			ws.on("close", function( _ ) s.gone = true);
			ws.on("error", function( _ ) s.gone = true);
			socks.push(s);
			mutes.push(ws);
		}
		until(() -> false, 1.5, function( _ ) next(Lambda.count(socks, s -> s.gone)));
	}

	static function closeMutes( next : Void -> Void ) {
		for( ws in mutes ) try ws.terminate() catch( e : Dynamic ) {}
		mutes = [];
		// el servidor las ve cerradas en su siguiente vuelta
		until(() -> false, 0.5, function( _ ) next());
	}

	static function lastInv( c : WsBot ) : NetInv {
		var r : NetInv = null;
		for( m in c.msgs ) switch( m ) { case SInventory(_, i): r = i; default: }
		return r;
	}

	static function count( i : NetInv, k : Int ) : Int {
		var n = 0;
		if( i != null ) for( sl in i.t ) if( sl != null && sl.k == k ) n += sl.n;
		return n;
	}

	static function secret( n : Int ) : Bytes {
		var b = Bytes.alloc(32);
		b.fill(0, 32, n);
		return b;
	}

	static function main() {
		NodeServer.loadEnvFile();
		selfUrl = Sys.getEnv("SELF_URL");
		if( selfUrl == null ) {
			Sys.println("SELF_URL is not set (.env of the server)");
			Sys.exit(2);
		}
		while( StringTools.endsWith(selfUrl, "/") ) selfUrl = selfUrl.substr(0, selfUrl.length - 1);
		origin = js.Syntax.code("new URL({0}).origin", selfUrl);
		wsUrl = (StringTools.startsWith(selfUrl, "https:") ? "wss:" : "ws:") + selfUrl.substr(selfUrl.indexOf(":") + 1) + "/ws";
		var a = Sys.args();
		var nbots = a.length > 0 ? Std.parseInt(a[0]) : 4;
		WS = js.Lib.require("ws");
		PortRules.apply();
		pool = @:privateAccess PgStore.newPool(@:privateAccess NodeServer.dbConfig(), Sys.getEnv("GALAXY55_DATABASE_SCHEMA"), s -> Sys.println(s));
		store = new WebStore(pool);
		var names = ["Alice", "Charlie", "Dan", "Eve", "Frank", "Grace", "Heidi", "Ivan"].slice(0, nbots);
		var tokens = [];
		var bots = new Array<WsBot>();
		// las conexiones mudas: solo contra un servidor de esta maquina (detras de un proxy de verdad, todas tendrian la IP de aqui)
		var host : String = js.Syntax.code("new URL({0}).hostname", selfUrl);
		var local = host == "localhost" || host == "127.0.0.1" || host == "[::1]";
		var muteNames = local ? ["Mallory", "Trudy"] : [];
		var muteTokens = [];

		step("sesiones de los bots", function( next ) {
			var all = [for( i in 0...names.length ) {
				var token = js.node.Crypto.randomBytes(32).toString("base64url");
				tokens.push(token);
				// identificadores fijos: en otra pasada son los mismos jugadores (otra cuenta con el mismo nombre seria Alice#2)
				store.createSession(token, "00000000-0000-4000-8000-0000000000" + StringTools.hex(0x10 + i, 2).toLowerCase(), names[i]);
			}].concat([for( i in 0...muteNames.length ) {
				var token = js.node.Crypto.randomBytes(32).toString("base64url");
				muteTokens.push(token);
				store.createSession(token, "00000000-0000-4000-8000-0000000000" + StringTools.hex(0x1E + i, 2).toLowerCase(), muteNames[i]);
			}]);
			js.lib.Promise.all(all).then(function(_) {
				check(names.length + " sesiones creadas", true);
				next();
			}, function( e ) {
				check("sesiones creadas", false, Std.string(e));
				finish();
			});
		});
		step("sin sesion", function( next ) tryUpgrade({ Origin : origin }, function( code ) {
			check("sin sesion: 401", code == 401, "" + code);
			next();
		}));
		step("sesion falsa", function( next ) tryUpgrade({ Origin : origin, Cookie : "g55_session=" + StringTools.lpad("", "x", 43) }, function( code ) {
			check("sesion que no existe: 401", code == 401, "" + code);
			next();
		}));
		step("otro origen", function( next ) tryUpgrade({ Origin : "http://evil.example", Cookie : "g55_session=" + tokens[0] }, function( code ) {
			check("otro Origin: 403", code == 403, "" + code);
			next();
		}));
		if( !local ) Sys.println("     (servidor que no es de esta maquina: sin las pruebas de conexiones mudas)");
		// 9 conexiones mudas de una cuenta, sin X-Real-IP (como detras de un nginx que no la manda): antes, todas con la IP del proxy,
		// las 8 primeras cerraban la puerta a todos los jugadores; siguen abiertas mientras entran los bots
		if( local ) step("a medias sin X-Real-IP", function( next ) openMutes(9, { Origin : origin, Cookie : "g55_session=" + muteTokens[0] }, function( gone ) {
			check("9 conexiones mudas de una cuenta: las de mas cerradas (" + gone + "), las demas esperan", gone >= 1 && gone < 9);
			next();
		}));
		for( i in 0...names.length ) step("entra " + names[i], function( next ) {
			var ws : Dynamic = js.Syntax.construct(WS, wsUrl, { headers : { Origin : origin, Cookie : "g55_session=" + tokens[i] }, perMessageDeflate : false });
			ws.binaryType = "nodebuffer";
			var c = new WsBot("pseudo" + i, secret(200 + i));
			clients.push(c);
			bots.push(c);
			var opened = false;
			ws.on("open", function() {
				opened = true;
				c.local(new NodeWsTransport(ws, null, "bot"));
			});
			until(() -> c.welcome != null || c.refused != null || c.closed, 15, function( ok ) {
				check(names[i] + " entra con su nombre de Eternaltwin", c.welcome != null && c.name == names[i], opened ? c.lastEvent() : "sin WebSocket");
				next();
			});
		});
		// X-Real-IP de esta maquina (un proxy que deja pasar la del navegador): antes quitaba los limites por IP
		if( local ) step("a medias con X-Real-IP de esta maquina", function( next ) closeMutes(() -> openMutes(9, { Origin : origin, Cookie : "g55_session=" + muteTokens[1], "X-Real-IP" : "127.0.0.1" }, function( gone ) {
			check("X-Real-IP: 127.0.0.1 no quita los limites (" + gone + " de 9 cerradas)", gone >= 1 && gone < 9);
			next();
		})));
		// con la IP del jugador (el proxy la manda): las de mas de esa IP se cierran, los bots (sin ella) siguen dentro
		if( local ) step("a medias con X-Real-IP", function( next ) closeMutes(() -> openMutes(9, { Origin : origin, Cookie : "g55_session=" + muteTokens[1], "X-Real-IP" : "203.0.113.9" }, function( gone ) {
			check("X-Real-IP de un jugador: las de mas de esa IP cerradas (" + gone + " de 9)", gone >= 1 && gone < 9);
			closeMutes(next);
		})));
		step("se ven", function( next ) {
			function sees( c : WsBot, n : String ) return c.has(m -> switch( m ) {
				case SPlayers(l): Lambda.exists(l, p -> p.name == n);
				case SUserJoin(p): p.name == n;
				default: false;
			});
			until(() -> Lambda.foreach(bots, c -> Lambda.foreach(names, n -> n == c.name || sees(c, n))), 10, function( ok ) {
				check("cada bot ve a los demas", ok);
				var others = [];
				for( m in bots[0].msgs ) switch( m ) {
					case SPlayers(l): for( p in l ) if( names.indexOf(p.name) < 0 && others.indexOf(p.name) < 0 ) others.push(p.name);
					default:
				}
				if( others.length > 0 ) Sys.println("     tambien conectados: " + others.join(", "));
				next();
			});
		});
		step("chat", function( next ) {
			var text = "bonjour de " + names[0];
			bots[0].client.send(CTalk(CWorld, 0, text));
			until(() -> Lambda.foreach(bots.slice(1), c -> c.heard(text)), 10, function( ok ) {
				check("los demas oyen a " + names[0], ok);
				next();
			});
		});
		step("kubes", function( next ) {
			var got = 0;
			for( c in bots ) for( m in c.msgs ) switch( m ) { case SKubeDef(_, _): got++; default: }
			check("ningun kube del editor (solo los oficiales)", got == 0, got + " SKubeDef");
			next();
		});
		step("partida", function( next ) {
			var c = bots[0];
			c.client.send(CNewGame(false));
			var rec : Dynamic = null;
			until(() -> {
				for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: }
				rec != null;
			}, 15, function( ok ) {
				check(names[0] + ": partida nueva", ok && rec.uni != null);
				if( !ok ) return finish();
				var pid = TutoSetup.PLANET;
				c.client.send(CLand("", pid));
				var pd = null;
				until(() -> {
					for( m in c.msgs ) switch( m ) {
					case SPlanetData(k, seed, biome, size, gv, ev, _, edits, owner, _): pd = { seed : seed, biome : biome, size : size, gv : gv, events : ev, owner : owner, edits : NetZip.unpackInts(edits, 1 << 24) };
					default:
					}
					pd != null;
				}, 60, function( ok ) {
					var exp = ExpData.ExpOffline.planet(ExpData.ExpOffline.make(rec.uni.seed, rec.uni.start), pid).p;
					check(names[0] + " aterriza en su planeta", ok && pd.seed == exp.seed && pd.size == exp.size && pd.owner == names[0], Std.string(pd));
					if( !ok ) return finish();
					var local = new WorldData(pd.seed, pd.biome, pd.size, null, null, pd.gv, CalendarEvents.decode(pd.events));
					while( !local.genStep(haxe.Timer.stamp(), 1000) ) {}
					// una columna cerca del punto de llegada que la planeta aun no tenga cambiada (en otra pasada, la de la vez
					// anterior ya lo esta): su bloque de arriba es el mismo en el servidor y aqui
					var edited = new Map<Int, Bool>();
					var i = 0;
					while( i + 1 < pd.edits.length ) {
						edited.set(pd.edits[i], true);
						i += 2;
					}
					var sp = local.spawnPoint();
					var bx = Std.int(sp.x), by = Std.int(sp.y), bz = 0;
					for( d in 0...40 ) {
						var x = (Std.int(sp.x) + d) % local.size;
						var z = WorldData.HEIGHT - 1;
						while( z > 0 && local.block(x, by, z) == null ) z--;
						var free = true;
						for( dz in -1...3 ) if( edited.exists(((x + by * local.size) << WorldData.ZBITS) | (z + dz)) ) free = false;
						if( free && z > 0 ) {
							bx = x;
							bz = z;
							break;
						}
					}
					var b = local.block(bx, by, bz);
					// como el juego: aparece en su nave y baja por el teletransportador (si no, el anti-triche lo veria llegar de
					// la nada: ServerAnticheat.arrive)
					c.client.send(CState({ id : 0, x : bx + 0.5, y : by + 0.5, z : WorldData.SHIP_Z + 2., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
					c.client.send(CState({ id : 0, x : bx + 0.5, y : by + 0.5, z : bz + 1., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
					c.client.send(CBreak(1, bx, by, bz, b.index));
					until(() -> c.has(m -> m.match(SSetResult(1, true, _))), 30, function( ok ) {
						check("romper un bloque (" + b.k + ", mismo terreno)", ok, c.lastEvent());
						// en el mundo de Eternaltwin no hay creativo: se pone lo que se tiene (el bloque roto cae al suelo, no va
						// al inventario): un bloque del inventario del principio
						var inv = lastInv(c), got = -1;
						if( inv != null ) for( sl in inv.t ) if( got < 0 && sl != null && sl.n > 0 && Block.all[sl.k] != null && Block.all[sl.k].k != BEmpty ) got = sl.k;
						if( got >= 0 ) c.client.send(CPlace(2, bx, by, bz, got, 0, 1));
						until(() -> got < 0 || c.has(m -> m.match(SSetResult(2, _, _))), 10, function( ok ) {
							if( got < 0 ) Sys.println("     (inventario sin bloques: no se prueba poner)");
							else check("poner un bloque del inventario (" + Block.all[got].k + ")", c.has(m -> m.match(SSetResult(2, true, _))), c.lastEvent());
							c.client.send(CPlace(3, bx, by, bz + 1, Block.get(BBedrock).index, 0, 1));
							until(() -> c.has(m -> m.match(SSetResult(3, _, _))), 10, function( ok ) {
							check("poner bedrock: no (sin creativo)", c.has(m -> m.match(SSetResult(3, false, _))), c.lastEvent());
							c.client.send(CTakeoff);
							next();
							});
						});
					});
				});
			});
		});
		step("played", function( next ) {
			// el servidor guarda el registro del jugador por lotes: se le da un momento
			until(() -> false, 1.5, function(_) {
				js.Lib.global.fetch(selfUrl + "/api/session", { headers : { Cookie : "g55_session=" + tokens[0] } }).then(r -> r.json()).then(function( o : Dynamic ) {
					check("/api/session: " + names[0] + " ya ha jugado", o.user != null && o.user.name == names[0] && o.played == true, haxe.Json.stringify(o));
					var other = names.length > 1 ? tokens[1] : null;
					if( other == null ) return next();
					js.Lib.global.fetch(selfUrl + "/api/session", { headers : { Cookie : "g55_session=" + other } }).then(r -> r.json()).then(function( o : Dynamic ) {
						check("/api/session: " + names[1] + " aun no", o.played == false, haxe.Json.stringify(o));
						next();
					});
				}, function( e ) {
					check("/api/session", false, Std.string(e));
					next();
				});
			});
		});
		step("salir", function( next ) {
			// las sesiones de prueba se borran (los jugadores se quedan en la base, como cualquier otro)
			js.lib.Promise.all([for( t in tokens.concat(muteTokens) ) store.deleteSession(t)]).then(function(_) next(), function(_) next());
		});
		runSteps();
	}
}

/** un jugador de prueba (como TestClient de NetTest, que no compila en Node: TCP y UDP) */
class WsBot {
	public var client : NetClient;
	public var events = new Array<NetEvent>();
	public var msgs = new Array<ServerMsg>();
	public var welcome : NetEvent;
	public var name : String;
	public var refused : Null<RefuseReason>;
	public var closed = false;

	public function new( pseudo : String, secret : Bytes ) {
		client = new NetClient(Identity.fromSecret(secret), pseudo, null, 0, null);
	}

	public function local( t : Transport ) client.connectLocal(t);

	public function pump() {
		client.pump();
		while( client.events.length > 0 ) {
			var e = client.events.shift();
			events.push(e);
			switch( e ) {
			case EWelcome(_, n, _, _, _): welcome = e; name = n;
			case ERefused(r, _): refused = r;
			case EClosed(_): closed = true;
			case EMessage(m): msgs.push(m);
			default:
			}
		}
	}

	public function has( f : ServerMsg -> Bool ) : Bool {
		for( m in msgs ) if( f(m) ) return true;
		return false;
	}

	public function heard( text : String ) return has(m -> switch( m ) { case STalk(_, _, _, t): t == text; default: false; });

	public function lastEvent() return events.length == 0 ? "sin eventos" : Std.string(events[events.length - 1]);
}
