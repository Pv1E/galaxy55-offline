import haxe.io.Bytes;
import js.node.buffer.Buffer;
import js.node.net.Socket;

/**
 * TCP en Node (servidor de Eternaltwin): lo mismo que TcpTransport en HashLink. Lo que llega por el socket (eventos de Node) se
 * guarda hasta el siguiente read; send apunta y flush lo pasa al socket, que lo manda solo (pending: lo que aun no ha salido).
 */
class NodeTransport implements Transport {

	public var closed(get, never) : Bool;
	public var closeReason(get, never) : String;
	var sock : Socket;
	var inbox = new Array<Buffer>();
	var inboxBytes = 0;
	var out = new Array<Buffer>();
	var outBytes = 0;
	var reason : String;
	var peer : String;
	/** bytes que lee como mucho cada read (el servidor lo baja para las conexiones que aun no han entrado, GameServer) */
	public var readMax = 1 << 22;
	/** lo que se guarda sin leer como mucho: por encima se deja de leer del socket hasta que el servidor lo recoja */
	static inline var INBOX_MAX = 8 << 20;
	var paused = false;

	public function new( s : Socket ) {
		sock = s;
		s.setNoDelay(true);
		var host : String = s.remoteAddress;
		// "::ffff:1.2.3.4" (IPv4 en un socket IPv6): la IPv4, como en HashLink (limites por IP, registro)
		if( host != null && StringTools.startsWith(host, "::ffff:") ) host = host.substr(7);
		peer = (host == null ? "?" : host) + ":" + s.remotePort;
		s.on("data", function( b : Buffer ) {
			if( reason != null ) return;
			inbox.push(b);
			inboxBytes += b.length;
			if( inboxBytes > INBOX_MAX && !paused ) {
				paused = true;
				s.pause();
			}
		});
		s.on("end", function() close("closed by the other side"));
		s.on("error", function( e : Dynamic ) close("socket: " + (e.code != null ? e.code : Std.string(e.message))));
		s.on("close", function( _ ) close("closed by the other side"));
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

	public function pending() : Int return outBytes + (reason == null ? Std.int(sock.writableLength) : 0);

	public function flush() {
		if( reason != null || out.length == 0 ) return;
		var b = out.length == 1 ? out[0] : Buffer.concat(out, outBytes);
		out = [];
		outBytes = 0;
		sock.write(b);
	}

	public function read() : Null<Bytes> {
		if( inbox.length == 0 ) return null;
		var all = inbox.length == 1 ? inbox[0] : Buffer.concat(inbox, inboxBytes);
		var n = all.length > readMax ? readMax : all.length;
		var got = all.slice(0, n);
		if( n < all.length ) {
			var rest = all.slice(n);
			inbox = [rest];
			inboxBytes = rest.length;
		} else {
			inbox = [];
			inboxBytes = 0;
		}
		if( paused && inboxBytes < (INBOX_MAX >> 1) && reason == null ) {
			paused = false;
			sock.resume();
		}
		// una copia: el Buffer de Node puede compartir memoria con el siguiente
		return Buffer.from(got).hxToBytes();
	}

	/**
	 * Cierra despues de mandar lo pendiente (como close en HashLink: el SRefuse o el SKicked de antes llega). Sin respuesta del otro
	 * lado, el socket se destruye a los 5 s
	 */
	public function close( r : String ) {
		if( reason != null ) return;
		flush();
		reason = r;
		inbox = [];
		inboxBytes = 0;
		var s = sock;
		try s.end() catch( e : Dynamic ) {}
		var t : Dynamic = js.Node.setTimeout(function() try s.destroy() catch( e : Dynamic ) {}, 5000);
		t.unref();
	}

	public function setReadMax( n : Int ) readMax = n;

	public function account() : Null<Transport.TransportAccount> return null;

	public function heardAt() : Float return 0;
}
