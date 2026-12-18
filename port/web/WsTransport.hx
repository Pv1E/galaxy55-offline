import haxe.io.Bytes;

/**
 * Transporte del multijugador en el navegador (anadido del port): un WebSocket binario hacia el servidor de Eternaltwin
 * (wss://.../ws). Channel pone encima sus tramas cifradas como en TCP: cada flush sale en un mensaje y lo que llega se junta
 * hasta el siguiente read. Abrir es asincrono: NetClient espera a opened (o a closed, con su motivo).
 */
class WsTransport implements Transport {

	public var closed(get, never) : Bool;
	public var closeReason(get, never) : String;
	public var opened(default, null) = false;
	var ws : js.html.WebSocket;
	var inbox = new Array<Bytes>();
	var inboxBytes = 0;
	var out = new haxe.io.BytesBuffer();
	var reason : String;
	var url : String;
	/** bytes que se juntan como mucho en un read */
	public var readMax = 1 << 22;
	/**
	 * lo que se guarda sin leer como mucho. Con la pestana oculta el juego no corre (no hay imagenes) y nada lee lo que llega: la
	 * cola crecia sin fin (un servidor que no para de mandar, horas oculta sin el aviso de inactividad). Por encima se corta la
	 * conexion (el juego dice al volver que se ha cerrado). Cabe un SPlanetData de los grandes (Msg.PLANET_FRAME) y mucho mas
	 */
	static inline var INBOX_MAX = 2 * Msg.PLANET_FRAME;
	/** mensajes sin leer como mucho (muchos pequenos pesan poco pero cada uno es un objeto): unos 40 minutos de un servidor muy activo */
	static inline var INBOX_MSGS = 1 << 18;

	public function new( url : String ) {
		this.url = url;
		try {
			ws = new js.html.WebSocket(url);
		} catch( e : Dynamic ) {
			reason = "connect: " + Std.string(e);
			return;
		}
		ws.binaryType = js.html.BinaryType.ARRAYBUFFER;
		ws.onopen = function() opened = true;
		ws.onmessage = function( e : js.html.MessageEvent ) {
			if( reason != null ) return;
			if( !Std.isOfType(e.data, js.lib.ArrayBuffer) ) {
				close("unexpected text message");
				return;
			}
			var b = Bytes.ofData(e.data);
			inbox.push(b);
			inboxBytes += b.length;
			if( inboxBytes > INBOX_MAX || inbox.length > INBOX_MSGS ) close("too much data waiting");
		};
		ws.onerror = function( _ ) if( reason == null ) reason = opened ? "connection lost" : "cannot connect";
		ws.onclose = function( e : js.html.CloseEvent ) {
			if( reason == null ) reason = e.reason != null && e.reason != "" ? e.reason : (opened ? "closed by the other side" : "cannot connect (" + e.code + ")");
		};
	}

	/** cerrado y leido todo: lo ultimo del servidor (SRefuse, SKicked) llega aunque el cierre llegue en la misma vuelta */
	function get_closed() return reason != null && inbox.length == 0;
	function get_closeReason() return reason;

	public function peerName() return url;

	public function send( b : Bytes ) {
		if( reason != null ) return;
		out.add(b);
	}

	public function flush() {
		if( reason != null || !opened || out.length == 0 ) return;
		var b = out.getBytes();
		out = new haxe.io.BytesBuffer();
		try ws.send(new js.lib.Uint8Array(b.getData(), 0, b.length)) catch( e : Dynamic ) close("send: " + Std.string(e));
	}

	public function read() : Null<Bytes> {
		if( inbox.length == 0 ) return null;
		if( inbox.length == 1 && inbox[0].length <= readMax ) {
			inboxBytes = 0;
			return inbox.pop();
		}
		var acc = new haxe.io.BytesBuffer();
		while( inbox.length > 0 && acc.length < readMax ) {
			var b = inbox.shift();
			inboxBytes -= b.length;
			acc.add(b);
		}
		return acc.getBytes();
	}

	public function pending() : Int return out.length + (ws != null ? ws.bufferedAmount : 0);

	public function close( r : String ) {
		if( reason != null ) return;
		reason = r;
		inbox = [];
		if( ws != null ) try ws.close(1000) catch( e : Dynamic ) {}
	}

	public function setReadMax( n : Int ) readMax = n;

	public function account() : Null<Transport.TransportAccount> return null;

	public function heardAt() : Float return 0;
}
