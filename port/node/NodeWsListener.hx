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
	/** ya se ha apuntado en el registro que el proxy no manda la IP del jugador (una vez: seria en cada conexion) */
	var noRealIpLogged = false;
	/** sin recoger como mucho: las de mas se cierran enseguida (un aluvion de conexiones) */
	static inline var WAITING_MAX = 256;
	/** mensaje mas grande que se acepta de un navegador (sus tramas son de Msg.CLIENT_FRAME como mucho, ~68 KiB, y el canal las corta) */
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
				var ip = realIp(req);
				if( ip == null && !l.noRealIpLogged && socketIp(req) != null ) {
					l.noRealIpLogged = true;
					log("websocket: connection from " + socketIp(req) + " (this machine) without a valid X-Real-IP: the proxy does not send the player's address, "
						+ "limits by address count each Eternaltwin account apart (shown only once)");
				}
				account(req).then(function( acc ) {
					try {
						if( acc == null ) return refuse(401, "Unauthorized");
						// sin la IP del jugador (detras del proxy sin X-Real-IP), su cuenta: el proxy no es un solo jugador para los
						// limites por direccion de GameServer (8 conexiones a medias de cualquiera cerraban la puerta a todos)
						if( ip == null ) ip = ACCOUNT_PREFIX + acc.id;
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

	/** la "IP" de una conexion sin la del jugador (GameServer la usa para los limites por direccion): su cuenta de Eternaltwin */
	public static inline var ACCOUNT_PREFIX = "etwin:";

	/**
	 * la IP del jugador: la del socket, o la que pone nginx (X-Real-IP) si la conexion viene de la misma maquina (el nginx de
	 * Katal); de fuera, X-Real-IP lo puede poner cualquiera y no cuenta. null: viene de esta maquina sin una IP valida en la
	 * cabecera (el proxy no la manda, o no hay proxy). Cambio del port: antes solo "::1" y "127.0.0.1" eran esta maquina, y sin la
	 * cabecera todos los jugadores tenian la IP del proxy; una cabecera de esta maquina ("127.0.0.1", que un proxy que deja pasar la
	 * del navegador no cambia) tampoco vale, que GameServer no limita esta maquina
	 */
	public static function realIp( req : IncomingMessage ) : Null<String> {
		var ip = socketIp(req);
		if( ip == null ) return null;
		if( !GameServer.loopback(ip) ) return ip;
		var real : String = req.headers.get("x-real-ip");
		if( real == null ) return null;
		real = unmapped(StringTools.trim(real));
		return js.node.Net.isIP(real) == 0 || GameServer.loopback(real) ? null : real;
	}

	/** la IP para el registro: la del jugador (realIp) o, si no se sabe, la del socket */
	public static function clientIp( req : IncomingMessage ) : String {
		var ip = realIp(req);
		if( ip == null ) ip = socketIp(req);
		return ip == null ? "?" : ip;
	}

	/** la direccion del otro lado del socket (sin "::ffff:" delante de una IPv4) */
	static function socketIp( req : IncomingMessage ) : Null<String> {
		var ip : String = (req.socket : Dynamic).remoteAddress;
		return ip == null ? null : unmapped(ip);
	}

	/** "::ffff:1.2.3.4" (IPv4 en un socket IPv6): la IPv4, como en NodeTransport */
	static function unmapped( ip : String ) : String {
		return StringTools.startsWith(ip.toLowerCase(), "::ffff:") && ip.indexOf(".") > 0 ? ip.substr(7) : ip;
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
