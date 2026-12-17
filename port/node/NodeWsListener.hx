import js.lib.Promise;
import js.node.http.IncomingMessage;

/**
 * El WebSocket del juego web en el servidor de Eternaltwin (anadido del port, lote 4): /ws en el mismo servidor HTTP que /api
 * (NodeHttp; nginx de Katal pasa ^/ws con Upgrade al wss_port, que es el mismo puerto). Solo entra un navegador de esta pagina
 * (Origin = SELF_URL) con una sesion de Eternaltwin (cookie g55_session): sin ella, 401 antes de abrir nada. Las conexiones
 * esperan aqui a que GameServer las recoja (addSource, unas pocas por vuelta), como las de NodeListener.
 */
class NodeWsListener {

	var wss : Dynamic;
	var waiting = new Array<NodeWsTransport>();
	var closed = false;
	/** sin recoger como mucho: las de mas se cierran enseguida (un aluvion de conexiones) */
	static inline var WAITING_MAX = 256;
	/** mensaje mas grande que se acepta de un navegador (sus tramas son de Msg.CLIENT_FRAME como mucho, ~1 MiB) */
	static inline var MAX_PAYLOAD = 4 << 20;

	function new() {}

	/**
	 * origin: el de la pagina ("https://galaxy55.eternaltwin.org"; null = cualquiera, solo para desarrollo). account: la cuenta de
	 * la peticion (NodeHttp.sessionOf); null = sin sesion
	 */
	public static function attach( server : js.node.http.Server, origin : Null<String>, account : IncomingMessage -> Promise<Null<Transport.TransportAccount>>, log : String -> Void ) : NodeWsListener {
		var l = new NodeWsListener();
		var WebSocketServer : Dynamic = js.Lib.require("ws").WebSocketServer;
		l.wss = js.Syntax.construct(WebSocketServer, { noServer : true, maxPayload : MAX_PAYLOAD, perMessageDeflate : false });
		server.on("upgrade", function( req : IncomingMessage, socket : Dynamic, head : Dynamic ) {
			function refuse( code : Int, text : String ) {
				try {
					socket.write("HTTP/1.1 " + code + " " + text + "\r\nConnection: close\r\nContent-Length: 0\r\n\r\n");
					socket.destroy();
				} catch( e : Dynamic ) {}
			}
			// un error al tratar la peticion la rechaza con un 500: sin capturar, paraba el servidor (y dentro del then, la promesa
			// rechazada sin nadie que la espere tambien)
			function fail( e : Dynamic ) {
				log("websocket: error on " + req.url + " (" + Std.string(e) + ")");
				refuse(500, "Internal Server Error");
			}
			try {
				var url : String = req.url;
				var q = url.indexOf("?");
				if( (q < 0 ? url : url.substr(0, q)) != "/ws" ) return refuse(404, "Not Found");
				if( l.closed ) return refuse(503, "Service Unavailable");
				var o : String = req.headers.get("origin");
				if( origin != null && o != origin ) return refuse(403, "Forbidden");
				socket.on("error", function( _ ) {});
				var ip = clientIp(req);
				account(req).then(function( acc ) {
					try {
						if( acc == null ) return refuse(401, "Unauthorized");
						if( l.closed || l.waiting.length >= WAITING_MAX ) return refuse(503, "Service Unavailable");
						l.wss.handleUpgrade(req, socket, head, function( ws : Dynamic ) {
							if( l.closed ) {
								ws.terminate();
								return;
							}
							// ya abierto, no hay 500 que mandar: se corta
							try l.waiting.push(new NodeWsTransport(ws, acc, ip)) catch( e : Dynamic ) {
								log("websocket: error on " + req.url + " (" + Std.string(e) + ")");
								try ws.terminate() catch( _ : Dynamic ) {}
							}
						});
					} catch( e : Dynamic ) fail(e);
				}, function( e : Dynamic ) {
					log("websocket: session lookup failed (" + Std.string(e) + ")");
					refuse(500, "Internal Server Error");
				});
			} catch( e : Dynamic ) fail(e);
		});
		return l;
	}

	/**
	 * la IP del jugador: la del socket, o la que pone nginx (X-Real-IP) si la conexion viene de la misma maquina (el nginx de
	 * Katal); de fuera, X-Real-IP lo puede poner cualquiera y no cuenta
	 */
	public static function clientIp( req : IncomingMessage ) : String {
		var ip : String = (req.socket : Dynamic).remoteAddress;
		if( ip != null && StringTools.startsWith(ip, "::ffff:") ) ip = ip.substr(7);
		var real : String = req.headers.get("x-real-ip");
		if( real != null && (ip == "::1" || ip == "127.0.0.1") ) ip = StringTools.trim(real);
		return ip == null ? "?" : ip;
	}

	/** la siguiente conexion llegada (null si no hay) */
	public function accept() : Null<NodeWsTransport> {
		while( waiting.length > 0 ) {
			var t = waiting.shift();
			if( t.closed ) continue;
			return t;
		}
		return null;
	}

	public function close() {
		closed = true;
		for( t in waiting ) t.close("server stopped");
		waiting = [];
		try wss.close() catch( e : Dynamic ) {}
	}
}
