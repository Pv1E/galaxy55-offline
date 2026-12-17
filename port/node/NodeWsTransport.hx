import haxe.io.Bytes;
import js.node.buffer.Buffer;

/**
 * El WebSocket de un jugador del navegador en el servidor de Eternaltwin (anadido del port, lote 4), sobre un WebSocket del
 * paquete ws: lo mismo que NodeTransport para TCP. Channel pone encima sus tramas cifradas como siempre; cada flush sale en un
 * mensaje binario y los mensajes que llegan se juntan hasta el siguiente read. Llega ya con su cuenta de Eternaltwin (la sesion
 * de la cookie, NodeWsListener) y la IP del jugador (X-Real-IP de nginx).
 */
class NodeWsTransport implements Transport {

	public var closed(get, never) : Bool;
	public var closeReason(get, never) : String;
	var ws : Dynamic;
	var acc : Transport.TransportAccount;
	var inbox = new Array<Buffer>();
	/** lo aun sin leer de inbox va de inboxHead al final (se lee avanzando: un shift por trozo movia toda la cola, cuadratico) */
	var inboxHead = 0;
	var inboxBytes = 0;
	var out = new Array<Buffer>();
	var outBytes = 0;
	var reason : String;
	var peer : String;
	/** bytes que lee como mucho cada read (el servidor lo baja para las conexiones que aun no han entrado, GameServer) */
	public var readMax = 1 << 22;
	/** lo que se guarda sin leer como mucho: por encima se deja de leer del socket hasta que el servidor lo recoja */
	static inline var INBOX_MAX = 8 << 20;
	/** si aun asi llega mas (lo que ws ya tenia leido), la conexion se corta */
	static inline var INBOX_HARD = 16 << 20;
	/**
	 * mensajes sin leer como mucho; con mas, la conexion se corta. Los bytes no bastan: 300 000 mensajes de 1 byte pesan poco y
	 * paraban el servidor al leerlos. Cada mensaje del navegador lleva al menos uno del juego (WsTransport.flush, uno por vuelta) y
	 * el servidor admite 60 por segundo (GameServer.msgRate) y lee cada 10 ms: lo normal es 1 o 2 esperando, y unos 1800 con el
	 * servidor parado 30 s (GameServer.TIMEOUT)
	 */
	static inline var INBOX_MSGS = 4096;
	var paused = false;
	/**
	 * ya cerrada, el otro lado aun puede mandar lo que tenia en camino (se tira). Con mas que esto el socket se corta ya, sin
	 * esperar a los 5 s de close: ws seguia abriendo sus mensajes todo ese tiempo y un aluvion ocupaba el hilo del servidor
	 */
	static inline var LATE_MSGS = 256;
	static inline var LATE_BYTES = 1 << 20;
	var late = 0;
	var lateBytes = 0;
	var gone = false;
	/**
	 * ping del WebSocket cada PING_MS: el navegador contesta (pong) aunque su pestana este oculta, cuando el juego esta parado y
	 * no manda nada. Sin el, GameServer cortaba a los 30 s a quien cambiaba de pestana ("erreur de communication")
	 */
	static inline var PING_MS = 10000;
	var pinger : Dynamic;
	var heard = 0.;

	public function new( ws : Dynamic, acc : Transport.TransportAccount, ip : String ) {
		this.ws = ws;
		this.acc = acc;
		peer = ip + ":ws";
		ws.on("message", function( data : Dynamic, isBinary : Bool ) {
			if( reason != null ) {
				var n : Null<Int> = data.length;
				if( n != null ) lateBytes += n;
				if( ++late > LATE_MSGS || lateBytes > LATE_BYTES ) hangUp();
				return;
			}
			if( isBinary != true ) {
				cut("text message");
				return;
			}
			var b : Buffer = Std.isOfType(data, Array) ? Buffer.concat(data) : data;
			// el juego no manda ninguno vacio (WsTransport.flush); no sumaban bytes y se guardaban sin limite
			if( b.length == 0 ) {
				cut("empty message");
				return;
			}
			inbox.push(b);
			inboxBytes += b.length;
			if( inboxBytes > INBOX_HARD ) {
				cut("too much data");
				return;
			}
			if( inbox.length - inboxHead > INBOX_MSGS ) {
				cut("too many messages waiting");
				return;
			}
			// ws.pause y no ws._socket.pause: ws reanuda el socket el mismo (receiverOnDrain) si no sabe que esta en pausa
			if( inboxBytes > INBOX_MAX && !paused ) {
				paused = true;
				try ws.pause() catch( e : Dynamic ) {}
			}
		});
		ws.on("pong", function( _ ) heard = haxe.Timer.stamp());
		pinger = js.Node.setInterval(function() if( reason == null ) try ws.ping() catch( e : Dynamic ) {}, PING_MS);
		pinger.unref();
		ws.on("close", function( code : Int, why : Dynamic ) close("closed by the other side"));
		ws.on("error", function( e : Dynamic ) close("websocket: " + (e != null && e.code != null ? e.code : Std.string(e))));
	}

	function get_closed() return reason != null;
	function get_closeReason() return reason;

	public function peerName() return peer;

	public function send( b : Bytes ) {
		if( reason != null ) return;
		var buf = Buffer.from(Buffer.hxFromBytes(b));
		out.push(buf);
		outBytes += buf.length;
	}

	public function pending() : Int return outBytes + (reason == null ? Std.int(ws.bufferedAmount) : 0);

	public function flush() {
		if( reason != null || out.length == 0 ) return;
		var b = out.length == 1 ? out[0] : Buffer.concat(out, outBytes);
		out = [];
		outBytes = 0;
		try ws.send(b, { binary : true }) catch( e : Dynamic ) close("send: " + Std.string(e));
	}

	/** como mucho readMax bytes, de los primeros trozos (sin juntar todo lo que espera: antes de entrar, readMax es pequeno) */
	public function read() : Null<Bytes> {
		if( inboxHead >= inbox.length ) return null;
		var parts = [], n = 0;
		while( inboxHead < inbox.length && n < readMax ) {
			var c = inbox[inboxHead];
			if( n + c.length <= readMax ) {
				parts.push(c);
				n += c.length;
				inbox[inboxHead++] = null;
			} else {
				var k = readMax - n;
				parts.push(c.slice(0, k));
				inbox[inboxHead] = c.slice(k);
				n += k;
			}
		}
		inboxBytes -= n;
		// lo ya leido del principio se suelta cuando la cola se vacia o cuando es mas de la mitad (cada trozo se mueve una vez)
		if( inboxHead >= inbox.length ) {
			inbox = [];
			inboxHead = 0;
		} else if( inboxHead >= 1024 && inboxHead * 2 >= inbox.length ) {
			inbox = inbox.slice(inboxHead);
			inboxHead = 0;
		}
		var got = parts.length == 1 ? parts[0] : Buffer.concat(parts, n);
		if( paused && inboxBytes < (INBOX_MAX >> 1) && reason == null ) {
			paused = false;
			try ws.resume() catch( e : Dynamic ) {}
		}
		// una copia: el Buffer de Node puede compartir memoria con el siguiente
		return Buffer.from(got).hxToBytes();
	}

	/** cierra despues de mandar lo pendiente (el SRefuse o el SKicked de antes llega); sin respuesta, se corta a los 5 s */
	public function close( r : String ) {
		if( reason != null ) return;
		flush();
		reason = r;
		js.Node.clearInterval(pinger);
		inbox = [];
		inboxHead = 0;
		inboxBytes = 0;
		var w = ws;
		try w.close(1000) catch( e : Dynamic ) {}
		var t : Dynamic = js.Node.setTimeout(function() try w.terminate() catch( e : Dynamic ) {}, 5000);
		t.unref();
	}

	/** cierra y corta el socket ya: para quien manda lo que el juego no manda nunca (lo que siga mandando no se lee) */
	function cut( r : String ) {
		if( reason != null ) return;
		close(r);
		hangUp();
	}

	function hangUp() {
		if( gone ) return;
		gone = true;
		try ws.terminate() catch( e : Dynamic ) {}
	}

	public function setReadMax( n : Int ) readMax = n;

	public function account() : Null<Transport.TransportAccount> return acc;

	public function heardAt() : Float return heard;
}
