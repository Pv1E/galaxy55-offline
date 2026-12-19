import haxe.io.Bytes;
import Msg;

enum NetEvent {
	/** el servidor ha contestado al saludo: su nombre y su clave (Handshake.pin; la primera vez se guarda; si cambia llega EKeyChanged) */
	EServer( name : String, fingerprint : String, password : Bool );
	/** la clave del servidor no es la que se recordaba: se ha cortado (otro servidor en esa direccion, o alguien en medio) */
	EKeyChanged( expected : String, got : String );
	EWelcome( id : Int, name : String, role : Role, creative : Bool, firstTime : Bool );
	ERefused( reason : RefuseReason, detail : String );
	EKicked( reason : RefuseReason, detail : String );
	/** conexion perdida o imposible (motivo para el registro) */
	EClosed( why : String );
	/** cualquier otro mensaje del servidor, ya en juego */
	EMessage( m : ServerMsg );
}

private enum ClientState {
	CConnecting;
	CHelloSent;
	CLoginSent;
	CPlaying;
	CDone;
}

/**
 * Cliente del multijugador (anadido del port): conecta (TCP en un hilo, porque en Windows una conexion rechazada tarda ~2 s; o en
 * memoria con el servidor del anfitrion), hace el saludo cifrado y entra con la identidad del jugador. Sin hilos despues: pump()
 * en cada fotograma; lo que pasa sale como NetEvent en events.
 */
class NetClient {

	public var events(default, null) = new Array<NetEvent>();
	var channel : Channel;
	var state = CConnecting;
	var identity : Identity;
	var pseudo : String;
	var password : String;
	var tuto : Int;
	var expectedFp : Null<String>;
	var eph : { pk : Bytes, sk : Bytes };
	#if web
	/** navegador: el WebSocket que se esta abriendo (connectWs) */
	var connectingWs : WsTransport;
	#elseif !nodejs
	var connecting : sys.thread.Deque<Dynamic>;
	/** conexion abandonada (finish antes de que el hilo conecte: Cancelar, tiempo agotado): el hilo cierra el socket que abra */
	var connectAbandoned = false;
	var connectLock : sys.thread.Mutex;
	#end
	var connectStart = 0.;
	public var serverName(default, null) = "";
	/** la clave publica del servidor en hexadecimal (Handshake.pin): lo que se recuerda de el */
	public var fingerprint(default, null) : String;
	public var myId(default, null) = -1;
	/** diferencia entre la hora del servidor y la de aqui (s) */
	public var clockOffset(default, null) = 0.;
	public var ping(default, null) = 0.;
	var pingTime = 0.;
	static inline var CONNECT_TIMEOUT = 15.;
	/**
	 * jugando, un ping sin nada del servidor despues durante este tiempo (s): la conexion esta muerta (red cortada, equipo del
	 * servidor parado, wifi perdido) sin que nadie haya cerrado el socket, y el juego seguia esperando. El servidor corta a los
	 * 30 s a quien no dice nada (GameServer.TIMEOUT): aqui algo mas, para no cortar antes que el
	 */
	static inline var DEAD_AFTER = 45.;
	/** dos vueltas (pump) separadas por mas que esto: este lado estaba parado (pestana oculta, suspension, una carga larga) */
	static inline var STALL = 5.;
	/** desde cuando se espera al servidor: el primer ping sin nada recibido despues (0: nada pendiente) */
	var waitingSince = 0.;
	var lastPump = 0.;

	/** expectedFp: clave recordada de ese servidor, o su huella corta de antes (Handshake.pinMatches; null = primera vez); tuto: -1
	    preguntar, 0 no, 1 si */
	public function new( identity : Identity, pseudo : String, password : String, tuto : Int, expectedFp : Null<String> ) {
		this.identity = identity;
		// el de settings.json puede estar editado a mano: mas largo, el servidor rechazaria el CLogin (NetReader.string)
		this.pseudo = SafeText.cut(pseudo, Msg.NAME_MAX);
		this.password = password == null ? "" : password;
		this.tuto = tuto;
		this.expectedFp = expectedFp;
	}

	#if web
	/** navegador: WebSocket al servidor de Eternaltwin (wss://.../ws); abre solo, pump espera a que este abierto */
	public function connectWs( url : String ) {
		connectStart = haxe.Timer.stamp();
		connectingWs = new WsTransport(url);
	}
	#elseif !nodejs
	public function connectTcp( host : String, port : Int ) {
		connecting = new sys.thread.Deque();
		connectLock = new sys.thread.Mutex();
		connectStart = haxe.Timer.stamp();
		var q = connecting, lock = connectLock;
		sys.thread.Thread.create(function() {
			try {
				var s = new sys.net.Socket();
				s.setTimeout(CONNECT_TIMEOUT);
				s.connect(new sys.net.Host(host), port);
				// ya nadie lo espera: se cierra (antes se quedaba abierto y el servidor tenia una sesion fantasma hasta su TIMEOUT)
				lock.acquire();
				if( connectAbandoned ) try s.close() catch( e : Dynamic ) {} else q.add(s);
				lock.release();
			} catch( e : Dynamic ) q.add("error: " + Std.string(e));
		});
	}
	#end

	public function connectLocal( t : Transport ) {
		start(t);
	}

	function start( t : Transport ) {
		channel = new Channel(t);
		eph = Handshake.ephemeral();
		channel.send(Msg.encodeClient(CHello(Msg.PROTOCOL, GameVersion.VERSION, GameVersion.contentHash(), eph.pk)));
		channel.flush();
		state = CHelloSent;
	}

	public inline function isPlaying() return state == CPlaying;
	public inline function isDone() return state == CDone;

	/** false si no se ha podido mandar (sin conexion, o mas grande que Channel.MAX_FRAME) */
	public function send( m : ClientMsg ) : Bool {
		if( state != CPlaying ) return false;
		return channel.send(Msg.encodeClient(m));
	}

	/** manda ya lo apuntado (send), sin esperar a la siguiente vuelta (pump): abrir una cantina (NetChest) */
	public function flush() {
		if( state == CPlaying && channel != null ) channel.flush();
	}

	public function pump() {
		if( state == CDone ) return;
		if( state == CConnecting ) {
			#if web
			if( connectingWs == null ) return;
			if( connectingWs.closed ) {
				var why = connectingWs.closeReason;
				connectingWs = null;
				finish(why);
				return;
			}
			if( !connectingWs.opened ) {
				if( haxe.Timer.stamp() - connectStart > CONNECT_TIMEOUT ) finish("no answer");
				return;
			}
			var t = connectingWs;
			connectingWs = null;
			start(t);
			#elseif nodejs
			return; // Node (pruebas, WsBots): solo connectLocal
			#else
			if( connecting == null ) return;
			var r : Dynamic = connecting.pop(false);
			if( r == null ) {
				if( haxe.Timer.stamp() - connectStart > CONNECT_TIMEOUT + 2 ) finish("no answer");
				return;
			}
			connecting = null;
			if( Std.isOfType(r, String) ) {
				finish(r);
				return;
			}
			start(new Transport.TcpTransport(r));
			#end
		}
		var now = haxe.Timer.stamp();
		// este lado ha estado parado: el silencio no es del servidor (sus respuestas esperan en el socket), se cuenta de nuevo
		if( now - lastPump > STALL ) waitingSince = 0;
		lastPump = now;
		var n = 0;
		while( state != CDone && n++ < 500 ) {
			var b = channel.receive();
			if( b == null ) break;
			waitingSince = 0;
			var m : ServerMsg;
			try m = Msg.decodeServer(b) catch( e : Dynamic ) {
				finish("invalid server message: " + e);
				return;
			}
			handle(m);
		}
		if( state != CDone && channel.transport.closed ) finish(channel.transport.closeReason);
		// el servidor del anfitrion (en memoria) va en el mismo hilo: no hay red que se pueda cortar
		if( state == CPlaying && waitingSince > 0 && now - waitingSince > DEAD_AFTER && !Std.isOfType(channel.transport, Transport.LocalTransport) ) {
			finish("no answer from the server");
			return;
		}
		if( state == CPlaying && now - pingTime > 2 ) {
			pingTime = now;
			if( waitingSince == 0 ) waitingSince = now;
			send(CPing(pingTime));
		}
		if( channel != null ) channel.flush();
	}

	function handle( m : ServerMsg ) {
		switch( [state, m] ) {
		case [CHelloSent, SServerHello(name, pk, seph, sig, needPwd)]:
			var t = Handshake.transcript(eph.pk, seph, pk);
			if( !Nacl.verify(t, sig, pk) ) {
				finish("invalid server signature");
				return;
			}
			fingerprint = Handshake.pin(pk);
			serverName = name;
			if( expectedFp != null && !Handshake.pinMatches(expectedFp, pk) ) {
				events.push(EKeyChanged(expectedFp, fingerprint));
				finish("server fingerprint changed");
				return;
			}
			events.push(EServer(name, fingerprint, needPwd));
			var k = Handshake.keys(eph.sk, seph, t);
			channel.setKeys(k.c2s, k.s2c);
			// ya con su firma: lo que mande puede ser grande (el terreno de un planeta muy cambiado, SPlanetData)
			channel.maxIn = Msg.PLANET_FRAME;
			var me = identity.keysFor(pk);
			var loginSig = Nacl.sign(Handshake.loginMessage(t), me.sk);
			channel.send(Msg.encodeClient(CLogin(me.pk, loginSig, pseudo, password, tuto)));
			state = CLoginSent;
		case [_, SRefuse(reason, detail)]:
			events.push(ERefused(reason, detail));
			finish("rechazado");
		case [CLoginSent, SWelcome(id, name, role, creative, clock, firstTime)]:
			myId = id;
			clockOffset = clock - Sys.time();
			state = CPlaying;
			events.push(EWelcome(id, name, role, creative, firstTime));
		case [CPlaying, SKicked(reason, detail)]:
			events.push(EKicked(reason, detail));
			finish("expulsado");
		case [CPlaying, SPong(t, st)]:
			ping = haxe.Timer.stamp() - t;
			clockOffset = st + ping * 0.5 - Sys.time();
		case [CPlaying, _]:
			events.push(EMessage(m));
		default:
			finish("unexpected message: " + Type.enumConstructor(m));
		}
	}

	/** hora del servidor (contratos, cometas, precios) */
	public inline function serverTime() return Sys.time() + clockOffset;

	function finish( why : String ) {
		if( state == CDone ) return;
		state = CDone;
		#if web
		if( connectingWs != null ) {
			connectingWs.close(why);
			connectingWs = null;
		}
		#elseif !nodejs
		if( connecting != null ) {
			// aun conectando: el hilo cierra el socket si conecta despues; el que ya hubiera dejado se cierra aqui
			connectLock.acquire();
			connectAbandoned = true;
			var r : Dynamic;
			while( (r = connecting.pop(false)) != null ) if( !Std.isOfType(r, String) ) try (r : sys.net.Socket).close() catch( e : Dynamic ) {}
			connectLock.release();
			connecting = null;
		}
		#end
		if( channel != null ) channel.close(why);
		events.push(EClosed(why));
	}

	/** salir (avisa al servidor). Por TCP se espera un poco (como mucho CLOSE_WAIT) a que salga lo que quedaba por mandar: lo
	    ultimo que dice el juego (GalaxyApp.mpSendLast) y la despedida no siempre caben en el bufer del socket con lo de antes (la nave
	    del hangar, CSaveShip, unos 67 KB), y al cerrarlo se perdia el resto */
	public function close() {
		if( state == CPlaying ) {
			channel.send(Msg.encodeClient(CBye));
			channel.flush();
			var t0 = haxe.Timer.stamp();
			// en el navegador no se puede esperar: el WebSocket manda solo lo que ya tiene
			while( #if !(web || nodejs) channel.transport.pending() > 0 && #else false && #end !channel.transport.closed && haxe.Timer.stamp() - t0 < CLOSE_WAIT ) {
				Sys.sleep(0.005);
				channel.flush();
			}
		}
		finish("salida");
	}

	static inline var CLOSE_WAIT = 1.5;
}
