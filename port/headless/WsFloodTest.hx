import haxe.io.Bytes;
import js.node.buffer.Buffer;

/**
 * Pruebas de los transportes del servidor de Node (anadido del port), sin servidor ni base de datos: NodeWsTransport sobre un
 * WebSocket de mentira (un EventEmitter con lo que el transporte usa de ws) y NodeTransport sobre un socket de mentira. Un aluvion
 * de mensajes vacios o de 1 byte tiene que cerrar la conexion sin parar el hilo del servidor (todo va en uno), y lo que manda un
 * cliente normal tiene que llegar entero y en orden, tambien tras una parada larga del servidor. Al final, lo mismo por un socket
 * local con el paquete ws de verdad, si esta instalado (npm ci). Antes, la IP del jugador detras del proxy (X-Real-IP) y la
 * direccion que cuenta para los limites (addresses). Sale con 1 si algo falla.
 * Uso, desde la raiz del repo: haxe port/headless/ws_flood_test_node.hxml y luego node port/out/node/ws_flood_test.js
 * Con --server, contra un servidor de Node local en marcha (serverFlood)
 */
class WsFloodTest {

	static var fails = 0;
	/** lo que puede tardar como mucho cada caso (ms): son unos pocos; con el defecto eran segundos */
	static inline var SLOW_MS = 1000;

	static function check( name : String, ok : Bool, ?info : String ) {
		if( ok ) Sys.println("ok   " + name + (info == null ? "" : " (" + info + ")"));
		else {
			fails++;
			Sys.println("MAL  " + name + (info == null ? "" : " (" + info + ")"));
		}
	}

	static inline function ms( t0 : Float ) : Int return Math.round((haxe.Timer.stamp() - t0) * 1000);

	/** el WebSocket de ws de mentira: sus eventos (message, pong, close, error) y lo que NodeWsTransport le llama */
	static function fakeWs() : Dynamic {
		var ws : Dynamic = js.Syntax.code("new (require('events').EventEmitter)()");
		ws.bufferedAmount = 0;
		ws.pauses = 0;
		ws.resumes = 0;
		ws.closes = 0;
		ws.terminates = 0;
		ws.pause = function() ws.pauses++;
		ws.resume = function() ws.resumes++;
		ws.ping = function() {};
		ws.send = function( b : Dynamic, o : Dynamic ) {};
		ws.close = function( code : Int ) ws.closes++;
		ws.terminate = function() ws.terminates++;
		return ws;
	}

	/** el socket TCP de mentira: el evento data y lo que NodeTransport le llama */
	static function fakeSocket() : Dynamic {
		var s : Dynamic = js.Syntax.code("new (require('events').EventEmitter)()");
		s.remoteAddress = "::ffff:127.0.0.1";
		s.remotePort = 40000;
		s.writableLength = 0;
		s.pauses = 0;
		s.resumes = 0;
		s.setNoDelay = function( b : Bool ) {};
		s.pause = function() s.pauses++;
		s.resume = function() s.resumes++;
		s.write = function( b : Dynamic ) return true;
		s.end = function() {};
		s.destroy = function() {};
		return s;
	}

	static function newWs( ws : Dynamic ) : NodeWsTransport return new NodeWsTransport(ws, { id : "prueba", name : "prueba" }, "127.0.0.1");

	/** el byte numero k de lo que manda el cliente de la prueba (para ver que llega entero y en orden) */
	static inline function pattern( k : Int ) : Int return (k * 31 + (k >> 8) * 7 + (k >> 16)) & 0xFF;

	/** un mensaje de n bytes, los siguientes de la serie (pos: cuantos van mandados) */
	static function chunk( pos : Int, n : Int ) : Buffer {
		var b = Buffer.alloc(n);
		for( i in 0...n ) b[i] = pattern(pos + i);
		return b;
	}

	/** true si b son los bytes de la serie desde pos */
	static function matches( b : Bytes, pos : Int ) : Bool {
		for( i in 0...b.length ) if( b.get(i) != pattern(pos + i) ) return false;
		return true;
	}

	/** como Channel.receive: lee mientras no este cerrado. Devuelve los bytes leidos y la lectura mas lenta (ms) */
	static function drain( t : Transport ) : { bytes : Int, reads : Int, worst : Int } {
		var bytes = 0, reads = 0, worst = 0;
		while( !t.closed ) {
			var t0 = haxe.Timer.stamp();
			var b = t.read();
			var d = ms(t0);
			if( d > worst ) worst = d;
			if( b == null ) break;
			bytes += b.length;
			reads++;
		}
		return { bytes : bytes, reads : reads, worst : worst };
	}

	/** 200 000 mensajes vacios (~1,2 MB en el cable): no sumaban bytes, y leerlos paraba el servidor */
	static function emptyFlood() {
		var ws : Dynamic = fakeWs(), t = newWs(ws);
		t.setReadMax(16 << 10);
		var empty = Buffer.alloc(0);
		var t0 = haxe.Timer.stamp();
		for( i in 0...200000 ) ws.emit("message", empty, true);
		var cut = t.closed;
		var r = drain(t);
		var d = ms(t0);
		check("ws: un mensaje vacio cierra la conexion", cut, cut ? t.closeReason : "sigue abierta");
		check("ws: 200000 mensajes vacios no paran el servidor", d < SLOW_MS, d + " ms, la lectura mas lenta " + r.worst + " ms");
		var ws2 : Dynamic = fakeWs(), t2 = newWs(ws2);
		ws2.emit("message", empty, true);
		check("ws: cerrada y cortada al primer mensaje vacio", t2.closed && ws2.closes == 1 && ws2.terminates == 1 && t2.read() == null);
	}

	/** 300 000 mensajes de 1 byte antes de entrar (readMax de 16 KiB): cada lectura sacaba 16 384 trozos de una cola enorme */
	static function tinyFlood() {
		var ws : Dynamic = fakeWs(), t = newWs(ws);
		t.setReadMax(16 << 10);
		var one = Buffer.alloc(1, 7);
		var t0 = haxe.Timer.stamp();
		for( i in 0...300000 ) ws.emit("message", one, true);
		var cut = t.closed;
		var r = drain(t);
		var d = ms(t0);
		check("ws: demasiados mensajes sin leer cierran la conexion", cut, cut ? t.closeReason : "sigue abierta, " + r.bytes + " bytes leidos");
		check("ws: 300000 mensajes de 1 byte no paran el servidor", d < SLOW_MS, d + " ms, la lectura mas lenta " + r.worst + " ms");
		// justo en el limite (NodeWsTransport.INBOX_MSGS): 4096 esperan sin problema y se leen de una vez, el siguiente corta
		var ws2 : Dynamic = fakeWs(), t2 = newWs(ws2);
		for( i in 0...4096 ) ws2.emit("message", one, true);
		var open = !t2.closed;
		var b = t2.read();
		check("ws: 4096 mensajes sin leer caben y se leen", open && b != null && b.length == 4096 && !t2.closed);
		for( i in 0...4097 ) ws2.emit("message", one, true);
		check("ws: con 4097 sin leer se corta", t2.closed && ws2.terminates == 1 && t2.read() == null, t2.closeReason);
	}

	/**
	 * cerrada por el servidor (una expulsion, un mensaje que no cuadra): close espera 5 s al otro lado, y ws sigue abriendo lo que
	 * llega. Lo que el jugador tenia en camino se tira sin mas; si sigue mandando, el socket se corta ya
	 */
	static function lateFlood() {
		var one = Buffer.alloc(1, 7);
		var ws : Dynamic = fakeWs(), t = newWs(ws);
		t.close("kicked");
		check("ws: un cierre normal espera al otro lado", t.closed && ws.closes == 1 && ws.terminates == 0);
		for( i in 0...256 ) ws.emit("message", one, true);
		check("ws: cerrada, lo que estaba en camino se tira sin cortar", ws.terminates == 0 && t.read() == null);
		for( i in 0...50000 ) ws.emit("message", one, true);
		check("ws: cerrada, quien sigue mandando se corta ya", ws.terminates == 1);
		var ws2 : Dynamic = fakeWs(), t2 = newWs(ws2);
		t2.close("kicked");
		ws2.emit("message", Buffer.alloc(1 << 20, 1), true);
		var before : Int = ws2.terminates;
		ws2.emit("message", one, true);
		check("ws: cerrada, mas de 1 MiB despues se corta ya", before == 0 && ws2.terminates == 1);
	}

	/**
	 * un cliente normal con el servidor parado 30 s (su limite sin noticias): como mucho un mensaje por vuelta del juego y 60 por
	 * segundo (GameServer.msgRate), unos 1800 mensajes pequenos de golpe. Tienen que llegar todos
	 */
	static function honest() {
		var ws : Dynamic = fakeWs(), t = newWs(ws);
		var pos = 0;
		for( i in 0...1800 ) {
			var n = 20 + (i * 37) % 200;
			ws.emit("message", chunk(pos, n), true);
			pos += n;
		}
		check("ws: 1800 mensajes de un cliente normal no cierran", !t.closed, t.closeReason);
		var t0 = haxe.Timer.stamp();
		var b = t.read();
		var d = ms(t0);
		check("ws: llegan enteros y en orden en una lectura", b != null && b.length == pos && matches(b, 0), (b == null ? 0 : b.length) + " de " + pos + " bytes, " + d + " ms");
		check("ws: nada mas que leer", t.read() == null && !t.closed);
		// y siguen llegando despues (la cola vuelve a empezar)
		ws.emit("message", chunk(pos, 300), true);
		var b2 = t.read();
		check("ws: el siguiente mensaje llega", b2 != null && b2.length == 300 && matches(b2, pos));
	}

	/** antes de entrar (readMax pequeno): mensajes de todos los tamanos salen en lecturas de readMax como mucho, sin perder nada */
	static function split() {
		var ws : Dynamic = fakeWs(), t = newWs(ws);
		var max = 16 << 10;
		t.setReadMax(max);
		var pos = 0, sizes = [1, 5000, 16384, 3, 40000, 16383, 16385, 1, 1, 70000, 2];
		for( i in 0...200 ) {
			var n = sizes[i % sizes.length];
			ws.emit("message", chunk(pos, n), true);
			pos += n;
		}
		var got = 0, ok = true, full = true, reads = 0;
		while( true ) {
			var b = t.read();
			if( b == null ) break;
			reads++;
			if( !matches(b, got) ) ok = false;
			got += b.length;
			if( b.length > max || (b.length < max && got != pos) ) full = false;
		}
		check("ws: lecturas de readMax, todo entero y en orden", ok && got == pos && !t.closed, got + " de " + pos + " bytes en " + reads + " lecturas");
		check("ws: cada lectura llena readMax salvo la ultima", full);
	}

	/**
	 * una cola que nunca se vacia (llega tanto como se lee, con 2000 mensajes siempre esperando) durante 5000 vueltas: 800 000
	 * mensajes pasan por ella. El coste no crece y la cola no guarda lo ya leido
	 */
	static function backlog() {
		var ws : Dynamic = fakeWs(), t = newWs(ws);
		t.setReadMax(16000);
		var pos = 0, got = 0, ok = true, worst = 0;
		for( i in 0...2000 ) {
			ws.emit("message", chunk(pos, 100), true);
			pos += 100;
		}
		var t0 = haxe.Timer.stamp();
		var longest = 0;
		for( round in 0...5000 ) {
			for( i in 0...160 ) {
				ws.emit("message", chunk(pos, 100), true);
				pos += 100;
			}
			var r0 = haxe.Timer.stamp();
			var b = t.read();
			var d = ms(r0);
			if( d > worst ) worst = d;
			if( b == null || b.length != 16000 || !matches(b, got) ) {
				ok = false;
				break;
			}
			got += b.length;
			var len : Int = (cast t : Dynamic).inbox.length;
			if( len > longest ) longest = len;
		}
		var d = ms(t0);
		check("ws: cola siempre llena, todo entero y en orden", ok && !t.closed, got + " bytes leidos, " + (t.closed ? t.closeReason : "abierta"));
		check("ws: cola siempre llena, el coste no crece", d < SLOW_MS * 5 && worst < 100, d + " ms, la lectura mas lenta " + worst + " ms");
		check("ws: la cola no guarda lo ya leido", longest < 20000, "hasta " + longest + " trozos");
	}

	/** los limites en bytes de siempre: pausa por encima de 8 MiB, sigue al bajar de 4 MiB, corte por encima de 16 MiB */
	static function bytesLimits() {
		var ws : Dynamic = fakeWs(), t = newWs(ws);
		var mb = Buffer.alloc(1 << 20, 1);
		for( i in 0...9 ) ws.emit("message", mb, true);
		check("ws: pausa con mas de 8 MiB sin leer", ws.pauses == 1 && !t.closed);
		var a = t.read();
		check("ws: sigue en pausa con 5 MiB", a != null && a.length == 4 << 20 && ws.resumes == 0);
		var b = t.read();
		check("ws: sigue leyendo al bajar de 4 MiB", b != null && b.length == 4 << 20 && ws.resumes == 1);
		for( i in 0...16 ) ws.emit("message", mb, true);
		check("ws: mas de 16 MiB sin leer cierra la conexion", t.closed, t.closeReason);
		var ws2 : Dynamic = fakeWs(), t2 = newWs(ws2);
		ws2.emit("message", Buffer.from("hola"), false);
		check("ws: un mensaje de texto cierra la conexion", t2.closed, t2.closeReason);
	}

	/** TCP (NodeTransport): 300 000 trozos de 1 byte antes de entrar; su lectura junta todo de una vez y no se atasca */
	static function tcp() {
		var s : Dynamic = fakeSocket();
		var t = new NodeTransport(s);
		t.setReadMax(16 << 10);
		var t0 = haxe.Timer.stamp();
		var pos = 0;
		for( i in 0...300000 ) {
			s.emit("data", chunk(pos, 1));
			pos++;
		}
		var got = 0, ok = true, worst = 0;
		while( !t.closed ) {
			var r0 = haxe.Timer.stamp();
			var b = t.read();
			var d = ms(r0);
			if( d > worst ) worst = d;
			if( b == null ) break;
			if( !matches(b, got) ) ok = false;
			got += b.length;
		}
		var d = ms(t0);
		check("tcp: 300000 trozos de 1 byte, todo entero y en orden", ok && got == pos, got + " de " + pos + " bytes");
		check("tcp: 300000 trozos de 1 byte no paran el servidor", d < SLOW_MS, d + " ms, la lectura mas lenta " + worst + " ms");
		var mb = Buffer.alloc(1 << 20, 1);
		for( i in 0...9 ) s.emit("data", mb);
		check("tcp: pausa con mas de 8 MiB sin leer", s.pauses == 1 && !t.closed);
		t.setReadMax(1 << 22);
		t.read();
		t.read();
		check("tcp: sigue leyendo al bajar de 4 MiB", s.resumes == 1);
	}

	/**
	 * el cliente de la prueba con ws de verdad, en otro proceso de Node (lo que tarda en mandar no cuenta como parada del
	 * servidor): un socket con el saludo del WebSocket hecho a mano (con la cookie y el Origin que se le den), que manda count
	 * mensajes binarios de size bytes (menos de 126) con las tramas ya hechas (el primero solo, y el resto wait ms despues) y no
	 * hace caso de nada de lo que llega, tampoco del cierre. Escribe la primera linea de la respuesta al saludo y "closed" cuando
	 * lo cortan
	 */
	static var CLIENT = "
		const net = require('net');
		const port = +process.argv[1], count = +process.argv[2], size = +process.argv[3], wait = +process.argv[4];
		const host = process.argv[5] || '127.0.0.1', extra = process.argv[6] || '';
		const frame = Buffer.alloc(6 + size, 7);
		frame[0] = 0x82;
		frame[1] = 0x80 | size;
		frame.fill(0, 2, 6);
		const per = Math.min(count, 10000), block = Buffer.alloc(frame.length * per, frame);
		let left = count - 1, open = false;
		const s = net.connect(port, host);
		s.on('error', function() {});
		s.on('close', function() { console.log('closed'); process.exit(0); });
		s.on('connect', function() {
			s.write('GET /ws HTTP/1.1\\r\\nHost: ' + host + ':' + port + '\\r\\nUpgrade: websocket\\r\\nConnection: Upgrade\\r\\n'
				+ 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\\r\\nSec-WebSocket-Version: 13\\r\\n' + extra + '\\r\\n');
		});
		s.on('data', function( d ) {
			if( open ) return;
			open = true;
			console.log(String(d).split('\\r\\n')[0]);
			s.write(frame);
			setTimeout(function more() {
				while( left > 0 ) {
					const n = Math.min(left, per);
					left -= n;
					if( !s.write(n == per ? block : block.subarray(0, frame.length * n)) ) {
						s.once('drain', more);
						return;
					}
				}
			}, wait);
		});
	";

	/**
	 * lo mismo con el paquete ws de verdad (npm ci), por un socket local: otro proceso manda count mensajes de size bytes mientras
	 * una vuelta cada 10 ms lee como GameServer (200 lecturas como mucho) y mide su retraso mas largo. want: el motivo de cierre que
	 * se espera, y el socket del cliente se tiene que cortar enseguida (no a los 5 s); null: no se cierra y llega todo. kick: el
	 * servidor cierra el al primer mensaje (como una expulsion) y el cliente manda el resto despues
	 */
	static function real( name : String, size : Int, count : Int, want : Null<String>, kick : Bool, done : Void -> Void ) {
		var lib : Dynamic = try js.Lib.require("ws") catch( e : Dynamic ) null;
		if( lib == null ) {
			Sys.println("--   " + name + ": falta el paquete ws (npm ci), sin probar");
			done();
			return;
		}
		var wss : Dynamic = js.Syntax.construct(lib.WebSocketServer, { port : 0, host : "127.0.0.1", maxPayload : 4 << 20, perMessageDeflate : false });
		var t : NodeWsTransport = null;
		var client : Dynamic = null;
		var said = "", got = 0, worst = 0, last = 0., since = haxe.Timer.stamp(), closedAt = 0., cutAfter = -1;
		wss.on("connection", function( ws : Dynamic ) {
			t = newWs(ws);
			t.setReadMax(16 << 10);
		});
		wss.on("listening", function() {
			var args = ["-e", CLIENT, "" + wss.address().port, "" + count, "" + size, kick ? "300" : "0"];
			client = js.node.ChildProcess.spawn(js.Node.process.execPath, args, { stdio : ["ignore", "pipe", "inherit"] });
			client.stdout.on("data", function( d : Dynamic ) said += Std.string(d));
		});
		var loop : Dynamic = null;
		loop = js.Node.setInterval(function() {
			var now = haxe.Timer.stamp();
			if( last > 0 && Math.round((now - last) * 1000) > worst ) worst = Math.round((now - last) * 1000);
			last = now;
			if( t != null ) {
				var n = 0;
				while( !t.closed && n++ < 200 ) {
					var b = t.read();
					if( b == null ) break;
					got += b.length;
				}
				if( kick && got > 0 && !t.closed ) t.close("kicked");
				if( t.closed && closedAt == 0 ) closedAt = now;
			}
			var gone = said.indexOf("closed") >= 0;
			if( gone && cutAfter < 0 ) cutAfter = Math.round((now - closedAt) * 1000);
			var over = want != null ? t != null && t.closed && gone : got == count * size;
			if( !over && now - since < 30 ) return;
			js.Node.clearInterval(loop);
			if( want != null ) {
				check(name + ": la conexion se cierra", t != null && t.closeReason == want, t == null ? "sin conexion" : t.closed ? t.closeReason : "sigue abierta");
				check(name + ": el socket se corta enseguida", gone && cutAfter < SLOW_MS, gone ? cutAfter + " ms despues de cerrar" : "el cliente sigue");
			} else
				check(name + ": llega todo y sigue abierta", t != null && !t.closed && !gone && got == count * size, got + " bytes");
			check(name + ": el servidor no se para", worst < SLOW_MS, "la vuelta mas larga " + worst + " ms");
			try client.kill() catch( e : Dynamic ) {}
			if( t != null ) t.close("end of the test");
			wss.close();
			done();
		}, 10);
	}

	/**
	 * contra el servidor de Node en marcha, como WsBots (desde la raiz del repo, con el .env del servidor), y solo si SELF_URL es
	 * de esta maquina: nunca el servidor de Eternaltwin. Crea una sesion (como la que deja la conexion con Eternaltwin) y un
	 * cliente entra por /ws con su cookie y manda count mensajes de size bytes. Mientras, se pide /api/status cada 10 ms: la
	 * respuesta mas lenta es lo que el servidor se para para todos.
	 *   node port/out/node/ws_flood_test.js --server [COUNT] [SIZE]   (200000 mensajes vacios por defecto)
	 */
	static function serverFlood( count : Int, size : Int ) {
		NodeServer.loadEnvFile();
		var selfUrl = Sys.getEnv("SELF_URL");
		var url : Dynamic = selfUrl == null ? null : try js.Syntax.code("new URL({0})", selfUrl) catch( e : Dynamic ) null;
		var host : String = url == null ? null : url.hostname;
		if( host != "localhost" && host != "127.0.0.1" && host != "[::1]" ) {
			Sys.println("SELF_URL tiene que ser un servidor local (" + selfUrl + ")");
			Sys.exit(2);
		}
		var port = url.port == "" ? 80 : Std.parseInt(url.port);
		var origin : String = url.origin;
		var pool : Dynamic = @:privateAccess PgStore.newPool(@:privateAccess NodeServer.dbConfig(), Sys.getEnv("GALAXY55_DATABASE_SCHEMA"), s -> Sys.println(s));
		var token = js.node.Crypto.randomBytes(32).toString("base64url");
		new WebStore(pool).createSession(token, "00000000-0000-4000-8000-0000000000f1", "Aluvion").then(function( _ ) {
			pool.end();
			var http : Dynamic = js.Lib.require("http");
			var worst = 0, before = 0, probes = 0, lost = 0, busy = false, flooding = false;
			var probe : Dynamic = js.Node.setInterval(function() {
				if( busy ) return;
				busy = true;
				var p0 = haxe.Timer.stamp();
				function back( ok : Bool ) {
					busy = false;
					if( !ok ) lost++;
					var d = ms(p0);
					if( flooding ) {
						probes++;
						if( d > worst ) worst = d;
					} else if( d > before ) before = d;
				}
				var req : Dynamic = http.get(selfUrl + "/api/status", function( res : Dynamic ) {
					res.resume();
					res.on("end", function() back(res.statusCode == 200));
				});
				req.on("error", function( _ ) back(false));
			}, 10);
			// cutAfter: desde que el WebSocket se abre (la primera linea del cliente) hasta que el servidor corta el socket
			var said = "", t0 = 0., openedAt = 0., cutAfter = -1;
			// medio segundo sin aluvion: lo que tarda /api/status de normal
			js.Node.setTimeout(function() {
				flooding = true;
				t0 = haxe.Timer.stamp();
				var extra = "Origin: " + origin + "\r\nCookie: g55_session=" + token + "\r\n";
				var args = ["-e", CLIENT, "" + port, "" + count, "" + size, "0", host == "[::1]" ? "::1" : host, extra];
				var client : Dynamic = js.node.ChildProcess.spawn(js.Node.process.execPath, args, { stdio : ["ignore", "pipe", "inherit"] });
				client.stdout.on("data", function( d : Dynamic ) {
					said += Std.string(d);
					if( openedAt == 0 && said.indexOf("\n") >= 0 ) openedAt = haxe.Timer.stamp();
					if( cutAfter < 0 && said.indexOf("closed") >= 0 ) cutAfter = ms(openedAt);
				});
				var wait : Dynamic = null;
				wait = js.Node.setInterval(function() {
					// sin cortar por el aluvion, el servidor echa al cliente a los loginTimeout (15 s), y corta su socket 5 s despues
					if( (cutAfter < 0 || busy) && ms(t0) < 60000 ) return;
					js.Node.clearInterval(wait);
					js.Node.clearInterval(probe);
					try client.kill() catch( e : Dynamic ) {}
					var first = said.split("\n")[0];
					Sys.println("--   " + count + " mensajes de " + size + " bytes contra " + selfUrl + "; /api/status sin aluvion: " + before + " ms como mucho");
					check("servidor: el WebSocket se abre con la sesion", StringTools.startsWith(first, "HTTP/1.1 101"), first);
					check("servidor: la conexion se corta enseguida", cutAfter >= 0 && cutAfter < SLOW_MS, cutAfter < 0 ? "sigue abierta" : cutAfter + " ms");
					check("servidor: no se para para los demas", lost == 0 && worst < SLOW_MS, "/api/status tarda hasta " + worst + " ms (" + probes + " pedidas, " + lost + " sin respuesta)");
					Sys.println(fails == 0 ? "todo bien" : fails + " fallo(s)");
					Sys.exit(fails == 0 ? 0 : 1);
				}, 10);
			}, 500);
		}, function( e ) {
			Sys.println("no se pudo crear la sesion: " + Std.string(e));
			Sys.exit(2);
		});
	}

	/** una peticion de mentira: lo que NodeWsListener.realIp mira (la direccion del socket y X-Real-IP) */
	static function fakeReq( from : String, ?realIp : String ) : js.node.http.IncomingMessage {
		var h : Dynamic = {};
		if( realIp != null ) Reflect.setField(h, "x-real-ip", realIp);
		return cast { socket : { remoteAddress : from }, headers : h };
	}

	/**
	 * La IP del jugador (NodeWsListener.realIp) y la direccion de los limites (GameServer.addressKey): X-Real-IP solo vale si la
	 * conexion viene de esta maquina, en cualquiera de sus formas (el nginx de Katal llega por [::1]); sin ella, o con una de esta
	 * maquina, no se sabe (null: el servidor limita por cuenta, no a todos los jugadores juntos)
	 */
	static function addresses() {
		function real( from : String, ?h : String ) return NodeWsListener.realIp(fakeReq(from, h));
		check("direccion: el proxy por ::1 con X-Real-IP: la del jugador", real("::1", "203.0.113.9") == "203.0.113.9");
		check("direccion: el proxy por 127.0.0.1 o ::ffff:127.0.0.1: tambien", real("127.0.0.1", "203.0.113.9") == "203.0.113.9"
			&& real("::ffff:127.0.0.1", " 2001:db8::7 ") == "2001:db8::7" && real("127.0.1.1", "::ffff:198.51.100.4") == "198.51.100.4");
		check("direccion: de fuera, X-Real-IP no cuenta", real("198.51.100.4", "203.0.113.9") == "198.51.100.4"
			&& real("::ffff:198.51.100.4") == "198.51.100.4" && real("2001:db8::5", "127.0.0.1") == "2001:db8::5");
		check("direccion: el proxy sin X-Real-IP: no se sabe", real("::1") == null && real("127.0.0.1") == null && real("::ffff:127.0.0.1") == null);
		check("direccion: X-Real-IP de esta maquina o que no es una IP: no se sabe", real("::1", "127.0.0.1") == null && real("::1", "::1") == null
			&& real("::1", "::ffff:127.0.0.2") == null && real("::1", "unknown") == null && real("::1", "203.0.113.9, 198.51.100.4") == null && real("::1", "") == null);
		check("direccion: el registro tiene siempre una", NodeWsListener.clientIp(fakeReq("::1")) == "::1" && NodeWsListener.clientIp(fakeReq("::1", "203.0.113.9")) == "203.0.113.9");
		check("direccion: esta maquina en todas sus formas", GameServer.loopback("127.0.0.1") && GameServer.loopback("127.9.8.7") && GameServer.loopback("::1")
			&& GameServer.loopback("::ffff:127.0.0.1") && GameServer.loopback("0:0:0:0:0:0:0:1") && !GameServer.loopback("128.0.0.1") && !GameServer.loopback("::2")
			&& !GameServer.loopback("::") && !GameServer.loopback(NodeWsListener.ACCOUNT_PREFIX + "00000000-0000-4000-8000-000000000010"));
		var k = GameServer.addressKey;
		check("direccion: una IPv6 cuenta por su /64", k("2001:db8:1:2::1") == "2001:db8:1:2::/64" && k("2001:0DB8:0001:0002:aaaa:bbbb:cccc:dddd") == k("2001:db8:1:2:1:2:3:4")
			&& k("2001:db8:1:3::1") != k("2001:db8:1:2::1") && k("::ffff:0:203.0.113.9") == "0:0:0:0::/64", k("2001:db8:1:2::1"));
		check("direccion: IPv4, esta maquina y la cuenta, tal cual", k("203.0.113.9") == "203.0.113.9" && k("::1") == "::1"
			&& k(NodeWsListener.ACCOUNT_PREFIX + "x") == NodeWsListener.ACCOUNT_PREFIX + "x" && k("1:2:3") == "1:2:3" && k("1::2::3") == "1::2::3");
	}

	static function main() {
		var a = Sys.args();
		if( a[0] == "--server" ) {
			serverFlood(a.length > 1 ? Std.parseInt(a[1]) : 200000, a.length > 2 ? Std.parseInt(a[2]) : 0);
			return;
		}
		addresses();
		emptyFlood();
		tinyFlood();
		honest();
		split();
		backlog();
		bytesLimits();
		lateFlood();
		tcp();
		// 30 000 000 de mensajes vacios o de 1 byte (unos 200 MB): un aluvion que no para aunque le cierren
		real("ws de verdad, mensajes vacios", 0, 30000000, "empty message", false, function()
			real("ws de verdad, mensajes de 1 byte", 1, 30000000, "too many messages waiting", false, function()
				real("ws de verdad, sigue mandando tras una expulsion", 100, 3000000, "kicked", true, function()
					real("ws de verdad, 1800 mensajes de un cliente normal", 100, 1800, null, false, function() {
						Sys.println(fails == 0 ? "todo bien" : fails + " fallo(s)");
						Sys.exit(fails == 0 ? 0 : 1);
					}))));
	}
}
