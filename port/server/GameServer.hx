import haxe.io.Bytes;
import Msg;
import Handshake.TokenBucket;
import Transport;

private enum SessionState {
	SHello;
	SLogin;
	SPlay;
	SClosed;
}

/** Una conexion al servidor */
class Session {
	public var id : Int;
	public var channel : Channel;
	public var state : SessionState = SHello;
	public var transcript : Bytes;
	public var uid : String;
	public var display : String;
	public var role : Role = Player;
	/** sus derechos (Grant), los de GameServer.grantsOf al entrar y al cambiar droits.txt o gestionnaires.txt */
	public var grants = 0;
	public var creative = false;
	public var lastSeen = MonoClock.now();
	/** cuando se conecto: la que no entra a tiempo se cierra (GameServer.loginTimeout) */
	public var created = MonoClock.now();
	/** el jugador del anfitrion (en memoria): sin limites de ritmo ni de tiempo; echarle pararia su servidor para todos */
	public var local(default, null) : Bool;
	/**
	 * de donde viene ("" en memoria), para los limites por direccion (GameServer.addressKey): la IP, una IPv6 por su /64; del
	 * WebSocket detras del proxy sin X-Real-IP, la cuenta de Eternaltwin (NodeWsListener.realIp)
	 */
	public var ip(default, null) : String;
	public var chatRate = new TokenBucket(2, 5);
	public var msgRate = new TokenBucket(60, 120);
	/** mensajes de mas (msgRate) tirados, que se olvidan con el tiempo (GameServer.flood) */
	public var floodStrikes = 0.;
	public var floodAt = 0.;
	/** lo que cuesta al servidor (aterrizar, despegar, cambiar los accesos): si va mas deprisa, espera su turno (held) */
	public var heavyRate = new TokenBucket(2, 8);
	/** CSaveRecord: una cada 2 s como mucho; la que llega antes espera en pendingRecord y la siguiente la sustituye */
	public var recordRate = new TokenBucket(0.5, 4);
	/**
	 * CKub (Base de datos ESCorp, ServerKub): el juego manda como mucho MultiSession.KUB_RATE por segundo, y al salir del hangar lo
	 * puesto y roto alli de una vez (una por ficha). Los de mas se ignoran. Lejos de msgRate
	 */
	public var kubRate = new TokenBucket(5, 64);
	/** la ultima vez que se miraron las anomalias cerca de el para su Base de datos (ServerKub.near, MonoClock) */
	public var kubNearAt = -1e9;
	public var pendingRecord : Bytes;
	/** CTuto: unos pocos por segundo como mucho; los de mas se ignoran (ServerWorlds.tutoStep), no esperan */
	public var tutoRate = new TokenBucket(4, 8);
	/** mensaje ya leido que espera su turno (GameServer.admit): lo que llega detras espera con el, en orden */
	public var held : ClientMsg;
	/** un mensaje que no se ha podido mandar (mas grande que su limite): GameServer corta la conexion */
	public var failed : String;
	/** lo mandado de verdad la ultima vez que avanzo y desde cuando no avanza (GameServer.checkOutput) */
	public var sentMark = 0;
	public var stallSince = MonoClock.now();
	/**
	 * el ultimo terreno mandado (SPlanetData): donde acaba en lo mandado (Channel.bytesOut) y lo que ocupa. Mientras sale no cuenta
	 * en el limite de lo que espera (GameServer.OUT_MAX): un planeta muy cambiado puede pasar de el (Msg.PLANET_FRAME)
	 */
	public var planetEnd = 0;
	public var planetBytes = 0;
	/** donde esta (clave de planeta, "" en el espacio) */
	public var where = "";
	/** lo que juega en su cliente (CWhere): el hangar o la nave nodriza, para la lista de jugadores */
	public var clientPlace : ClientPlace = WNone;
	/** su partida en este servidor (null hasta CNewGame si es nuevo) */
	public var record : SaveData.SaveInfo;
	/** el planeta donde esta (null en el espacio) */
	public var instance : PlanetInstance;
	/** su ultima posicion (CState) */
	public var pos : NetState;
	/** derechos en el planeta donde esta (Rights) */
	public var rights = 0;
	/** el planeta (clave) al que ha ido con Rejoindre (CStaffJoin), mientras sigue en el: alli tiene los derechos del equipo
	    (ServerWorlds.rightsIn) */
	public var staffJoin : String;
	/**
	 * Rejoindre, hasta su primer estado en el planeta: a quien ha ido a ver (id de sesion), desde donde se ha buscado su sitio a pie
	 * (ServerWorlds.joinAnchor) y si lo ha tenido (SJoinSpot). Al llegar se mira otra vez (ServerWorlds.joinArrived)
	 */
	public var joinWatch : { target : Int, x : Float, y : Float, sent : Bool };
	/** invisible para los demas (CHide: administrador en creativo, GameServer.setHidden) */
	public var hidden = false;
	/** ultima peticion de objetos ya hecha (SInventory.ack) */
	public var ack = 0;
	/** cantina que tiene abierta ("x,y,z" del planeta donde esta) */
	public var chest : String;
	/** su nave (ServerShip), mientras esta conectado; y donde esta en el planeta en el que juega (CShipOffset) */
	public var ship : ServerShip;
	public var shipDX = 0;
	public var shipDY = 0;
	/** lo que el anti-triche sabe de el (ServerAnticheat), si esta encendido */
	public var cheat : ServerAnticheat.CheatTrack;
	/** cuando hizo algo por ultima vez (ServerIdle: los inactivos salen) */
	public var idle : ServerIdle.IdleTrack;
	/** su mapa de estrellas en esta conexion (ServerMap): lo que ha dicho de lo recorrido y lo que aun puede recorrer */
	public var map : ServerMap.MapTrack;
	/** CLife: unas pocas por segundo como mucho (el juego manda 2); las de mas se ignoran (ServerLife.said) */
	public var lifeRate = new TokenBucket(4, 8);

	public function new( id : Int, t : Transport ) {
		this.id = id;
		channel = new Channel(t);
		local = Std.isOfType(t, LocalTransport);
		var p = t.peerName(), i = p.lastIndexOf(":");
		ip = local ? "" : GameServer.addressKey(i > 0 ? p.substr(0, i) : p);
	}

	/** nunca lanza (cambio del port): lo que no se puede mandar queda en failed y GameServer corta la conexion */
	public function send( m : ServerMsg ) {
		if( failed != null ) return;
		var b = try Msg.encodeServer(m) catch( e : Dynamic ) {
			failed = "cannot encode " + Type.enumConstructor(m) + ": " + e;
			null;
		}
		// el terreno de un planeta muy cambiado puede pasar del limite de siempre (Msg.PLANET_FRAME, el mismo en el cliente)
		var planet = Type.enumConstructor(m) == "SPlanetData", before = channel.bytesOut;
		if( b != null && !channel.send(b, planet ? Msg.PLANET_FRAME : Channel.MAX_FRAME) )
			failed = Type.enumConstructor(m) + " too large (" + b.length + " bytes)";
		else if( b != null && planet ) {
			planetEnd = channel.bytesOut;
			planetBytes = channel.bytesOut - before;
		}
	}

	public inline function isManager() return role == Manager || role == Owner;

	public inline function has( g : Grant ) return grants & (g : Int) != 0;
}

/**
 * Servidor del multijugador (anadido del port). El mismo codigo para el servidor dentro del juego (Crear, y el solo de una
 * partida con servidor) y para el servidor dedicado (ServerMain): sin hilos, pump() en cada fotograma o en cada vuelta del bucle
 * del dedicado. Aqui: conexiones (TCP y en memoria), saludo cifrado, entrada de los jugadores (identidad, prohibidos, contrasena,
 * pseudo con #2 si ya lo usa otro), chat, ordenes de los gestionnaires y descubrimiento en la red local.
 */
class GameServer {

	public var files(default, null) : ServerFiles;
	public var db(default, null) : ServerDb;
	var keys : { pk : Bytes, sk : Bytes };
	public var fingerprint(default, null) : String;
	#if nodejs
	var listener : NodeListener;
	#elseif web
	/** navegador: no escucha nunca (no hay hospedaje en el juego web) */
	var listener : NoListener;
	#else
	var listener : sys.net.Socket;
	var upnp : Upnp;
	#end
	var upnpNotice : ServerMsg;
	/** escucha en la red (false: solo el juego del anfitrion, una partida guardada jugada sin red) */
	public var listening(get, never) : Bool;
	inline function get_listening() return listener != null;
	#if !(nodejs || web)
	var udps = new Array<sys.net.UdpSocket>();
	var udpBuf = Bytes.alloc(64);
	var udpFrom = new sys.net.Address();
	#end
	var sessions = new Array<Session>();
	var nextId = 1;
	/** puerto TCP abierto (0 = solo conexiones en memoria) */
	public var port(default, null) = 0;
	public var stopped(default, null) = false;
	public var worlds(default, null) : ServerWorlds;
	/** Administracion: estadisticas y descubrimientos de anomalias (ServerStats) */
	public var stats(default, null) : ServerStats;
	/** Administracion: los ultimos mensajes del chat, publicos y privados (ServerChatLog) */
	public var chatLog(default, null) : ServerChatLog;
	/** anti-triche (ServerAnticheat): lo enciende el servidor de Eternaltwin (NodeServer), o GALAXY55_ANTICHEAT=1 */
	public var cheat(default, null) : ServerAnticheat;
	/** Administracion: las ultimas detecciones del anti-triche (ServerCheatLog) */
	public var cheatLog(default, null) : ServerCheatLog;
	/** regalos de bloques que esperan a los jugadores (ServerGifts) */
	public var gifts(default, null) : ServerGifts;
	/** los que no hacen nada durante idleMinutes (serveur.json) salen (ServerIdle) */
	public var idle(default, null) : ServerIdle;
	/** la partida solo del anfitrion al crear la partida desde ella (MultiSession.host): la del propietario la primera vez */
	public var hostSave : SaveData.SaveInfo;
	/**
	 * partida solo de aventura compartida (MultiSession.host): se juega como en solo, sin creativo ni licencias sin limite para
	 * nadie, el anfitrion tampoco (grantsOf). Una partida creativa compartida y el servidor dedicado: los derechos de droits.txt
	 */
	public var adventureWorld = false;
	/**
	 * el mundo de Eternaltwin (NodeServer): de aventura, pero los derechos dados en el juego por un operador (que los tiene todos)
	 * valen, como los de droits.txt; nadie mas los tiene, el propietario tampoco (grantsOf)
	 */
	public var adventureGrants = false;
	/** el mundo de Eternaltwin (NodeServer): nombre, contrasena, red local y deposito a la muerte fijos, nadie los cambia en el juego */
	public var fixedOptions = false;
	/** kubes del editor que manda a los jugadores (loadKubes) */
	public var kubes(default, null) : ServerKubes;
	var dir : String;

	/** los .kube de kubesDir pasan a ser los del servidor (el anfitrion: su carpeta; el dedicado: <datos>/kubes) */
	/** sin kubes del editor (anadido del port): en el servidor de Eternaltwin solo hay los bloques oficiales del juego */
	public function officialKubesOnly() kubes.officialOnly = true;

	public function loadKubes( kubesDir : String ) {
		kubes.load(kubesDir, dir + "/kubes.json");
		syncNames();
	}

	/** la base con los numeros de bloque de este servidor (ServerDb.syncNames): con los kubes ya leidos, antes del primer jugador */
	function syncNames() {
		var r = db.syncNames(kubes.ids);
		if( r != null ) files.log(r);
	}
	/** tiempo para generar planetas en cada pump (ms): poco dentro del juego (no se nota en los fotogramas), mas en un dedicado */
	public var genBudgetMs = 4.;
	/** tiempo maximo sin noticias de un cliente antes de cerrarlo (s) */
	static inline var TIMEOUT = 30.;

	// limites contra quien quiera parar el servidor (anadido del port): conexiones a medias, saludos, mensajes y lo que no se lee
	/**
	 * conexiones que aun no han entrado (saludo, CLogin), en total, por IP (este PC sin limite) y por cuenta de Eternaltwin (las del
	 * WebSocket llegan con ella, Transport.account: una cuenta llenaba las 64 desde varias IP): las de mas reciben RFull. Un jugador
	 * tiene una a medias, dos si recarga la pagina mientras la anterior aun entra
	 */
	public var maxPending = 64;
	public var maxPendingPerIp = 8;
	public var maxPendingPerAccount = 2;
	/** tiempo para entrar desde que se conecta (s) */
	public var loginTimeout = 15.;
	/**
	 * saludos: cada uno cuesta unos 60 ms de este hilo (CHello: dos X25519 y una firma; CLogin: una verificacion, en Haxe; CryptoTest
	 * da los tiempos): en total, por IP y en cada vuelta; los de mas esperan su turno
	 */
	var helloRate = new TokenBucket(3, 10);
	/** comprobar una contrasena (ServerFiles.checkPassword) cuesta ~0,1 s en este hilo: una por segundo para todos */
	var passwordRate = new TokenBucket(1, 2);
	var helloByIp = new Map<String, TokenBucket>();
	var helloIps = 0;
	var hellos = 0;
	static inline var HELLOS_PER_PUMP = 1;
	static inline var ACCEPTS_PER_PUMP = 16;
	var refusedFull = 0;
	var refusedAt = 0.;
	/** mensajes de mas tirados que se olvidan por segundo, y cuantos sin olvidar echan (RFlood): solo un exceso que dura */
	static inline var FLOOD_DECAY = 20.;
	static inline var FLOOD_KICK = 300.;
	/**
	 * un cliente que no lee (checkOutput): con mas de STALL_BYTES por mandar y stallTime s sin que salgan STALL_PROGRESS (unos
	 * 4 KB/s: menos que eso no deja jugar), fuera; con mas de OUT_MAX esperando (sin contar el terreno que se le esta mandando), fuera
	 * ya. Medido (anadido del port): lo mas que se manda de golpe sin terreno es la entrada con 128 kubes del editor (SKubeDef de
	 * 33 KB cada uno: 4,2 MB); un terreno de verdad comprimido, 260 KB el mas cambiado de las partidas guardadas. Antes, 160 MiB por
	 * conexion antes de cortar, y quien leia un byte de vez en cuando no se cortaba nunca
	 */
	static inline var STALL_BYTES = 4 << 20;
	static inline var STALL_PROGRESS = 64 << 10;
	public var stallTime = 15.;
	static inline var OUT_MAX = 16 << 20;
	/**
	 * lo que se descifra de un jugador por segundo (Channel.inRate), con una rafaga de la trama mas grande (CSaveRecord,
	 * Msg.CLIENT_FRAME): lo demas espera sin descifrar. Medido (anadido del port): un jugador en un planeta manda 400 bytes por
	 * segundo de media y 1 KB en el peor segundo (CState hasta 20 veces por segundo), y su partida comprimida (CSaveRecord) pesa
	 * 2 KB como mucho en las partidas guardadas. Antes, sus tramas de 1 MiB se descifraban todas (200 por vuelta) antes de que
	 * msgRate tirara las de mas
	 */
	static inline var IN_RATE = 64 << 10;
	static inline var IN_BURST = Msg.CLIENT_FRAME + Nacl.TAG;
	/** descubrimiento: respuestas a direcciones de fuera de la red local (udpAllowed) */
	var udpRate = new TokenBucket(10, 20);
	var udpLast = new Map<String, Float>();
	var udpIps = 0;
	/** errores ya apuntados en el registro (el mismo en cada vuelta lo llenaria) */
	var errorAt = -100.;
	var errorsHidden = 0;
	/**
	 * el primer jugador que entra pasa a ser el propietario si aun no hay (gestionnaires.txt). El servidor de Eternaltwin no: esta
	 * abierto a todos desde el principio, el propietario lo da GALAXY55_OWNER (NodeServer)
	 */
	public var firstPlayerOwns = true;
	/** solo se entra con una cuenta de Eternaltwin (Transport.account): el servidor de Eternaltwin (NodeServer) */
	public var requireAccount = false;
	/**
	 * cuentas de Eternaltwin (su id) que llevan el servidor (NodeServer: GALAXY55_OPERATORS): como el propietario (gestionnaires,
	 * echar, bannir, opciones) y con todos los derechos (creativo, licencias sin limite), tambien en el mundo de aventura
	 */
	public var operators = new Map<String, Bool>();

	/**
	 * dir: la carpeta de los datos (en Node, solo un nombre: todo va a la base); store: la base ya abierta (PgStore en Node);
	 * name: otro nombre del servidor que el guardado (GALAXY55_NAME en Node), antes de la primera linea del registro
	 */
	public function new( dir : String, ?store : ServerStore, ?name : String ) {
		SecureRandom.init(dir);
		files = new ServerFiles(dir);
		if( name != null && ServerFiles.cleanName(name) != files.options.name ) {
			files.options.name = ServerFiles.cleanName(name);
			files.saveOptions();
		}
		db = new ServerDb(dir + "/monde.sqlite", store);
		files.names = db.displayOf;
		keys = files.serverKeys();
		fingerprint = Handshake.fingerprint(keys.pk);
		stats = new ServerStats(db);
		chatLog = new ServerChatLog(db);
		worlds = new ServerWorlds(this, db);
		cheat = new ServerAnticheat(this);
		cheat.enabled = Sys.getEnv("GALAXY55_ANTICHEAT") == "1";
		cheatLog = new ServerCheatLog(db);
		gifts = new ServerGifts(this, db);
		idle = new ServerIdle(this);
		kubes = new ServerKubes(files);
		this.dir = dir;
		files.log("server \"" + files.options.name + "\" ready (fingerprint " + fingerprint + ", randomness: " + SecureRandom.source + ")");
	}

	public function publicKey() return keys.pk;

	/** el puerto de siempre: los juegos buscan partidas en la red local en el (MultiServers.PORT) */
	public static inline var DEFAULT_PORT = 55055;
	/** donde se escucha ("0.0.0.0" todas las interfaces, "127.0.0.1" solo este PC); el de setPort sin listen antes */
	var listenHost = "0.0.0.0";

	/** abre el puerto TCP (y el de descubrimiento UDP si lanVisible); host "0.0.0.0" = todas las interfaces */
	public function listen( host = "0.0.0.0", ?port : Int ) {
		if( port == null ) port = files.options.port;
		listenHost = host;
		listener = openListener(host, port);
		this.port = port;
		files.log("listening on " + host + ":" + port);
		openUpnp();
		openLan();
	}

	/**
	 * Cambia el puerto con la partida en marcha (Pausa > Opciones del multijugador del anfitrion, orden "port" de la consola):
	 * escucha en el nuevo y deja el anterior (las conexiones abiertas siguen), con su UPnP y su descubrimiento en la red local,
	 * y lo guarda en serveur.json. Un servidor que no escuchaba (partida multijugador abierta sin red) empieza a escuchar.
	 * null si se hizo; si no, el error, y sigue el puerto de antes.
	 */
	public function setPort( newPort : Int ) : String {
		if( newPort <= 0 || newPort > 65535 ) return "invalid port " + newPort;
		if( stopped ) return "server stopped";
		#if nodejs
		// el puerto del servidor de Eternaltwin es el de su despliegue
		if( newPort != port ) return "the port of this server is set by GALAXY55_PORT";
		#end
		if( listener != null && newPort == port ) return null;
		var l = try openListener(listenHost, newPort) catch( e : Dynamic ) return Std.string(e);
		if( listener != null ) try listener.close() catch( e : Dynamic ) {}
		closeUpnp();
		closeLan();
		var old = port;
		listener = l;
		port = newPort;
		files.options.port = newPort;
		files.saveOptions();
		files.log("listening on " + listenHost + ":" + port + (old > 0 ? " (port " + old + " closed)" : ""));
		openUpnp();
		openLan();
		return null;
	}

	#if nodejs
	/** un puerto ocupado se sabe despues (onListenError: el servidor dedicado de Node se para) */
	public var onListenError : Dynamic -> Void;

	function openListener( host : String, port : Int ) : NodeListener {
		return NodeListener.open(host, port, function() files.log("port " + port + " open"), function( e : Dynamic ) {
			files.log("cannot listen on " + host + ":" + port + " (" + (e != null && e.message != null ? e.message : Std.string(e)) + ")");
			if( onListenError != null ) onListenError(e);
		});
	}
	#elseif web
	static function openListener( host : String, port : Int ) : NoListener throw "no server in a browser";
	#else
	static function openListener( host : String, port : Int ) : sys.net.Socket {
		var l = new sys.net.Socket();
		try {
			l.bind(new sys.net.Host(host), port);
			l.listen(16);
		} catch( e : Dynamic ) {
			try l.close() catch( _ : Dynamic ) {}
			throw e;
		}
		l.setBlocking(false);
		return l;
	}
	#end

	/** abrir el puerto en el router (UPnP), en un hilo: el resultado lo recoge pump */
	function openUpnp() {
		#if !(nodejs || web)
		if( !files.options.upnp ) return;
		upnp = new Upnp();
		upnp.start(port, files.options.name);
		#end
	}

	function closeUpnp() {
		#if !(nodejs || web)
		if( upnp != null ) upnp.close();
		upnp = null;
		#end
	}

	/**
	 * Descubrimiento en la red local: contesta a "G55?" en su puerto y, si es otro, tambien en el de siempre, que es donde
	 * buscan los juegos (la respuesta lleva el puerto de verdad). Si el de siempre lo tiene otro servidor de este PC, solo el suyo.
	 */
	function openLan() {
		#if !(nodejs || web)
		if( !files.options.lanVisible || listener == null ) return;
		for( p in (port == DEFAULT_PORT ? [port] : [port, DEFAULT_PORT]) ) {
			try {
				var u = new sys.net.UdpSocket();
				u.bind(new sys.net.Host(listenHost), p);
				u.setBlocking(false);
				udps.push(u);
			} catch( e : Dynamic ) files.log("LAN discovery unavailable on port " + p + ": " + e);
		}
		#end
	}

	function closeLan() {
		#if !(nodejs || web)
		for( u in udps ) try u.close() catch( e : Dynamic ) {}
		udps = [];
		#end
	}

	/** conexion en memoria (el jugador del anfitrion): devuelve el extremo del cliente */
	public function connectLocal() : Transport {
		var p = LocalTransport.pair();
		addSession(p[1]);
		return p[0];
	}

	function addSession( t : Transport ) : Session {
		// un servidor sin loadKubes (pruebas): sin kubes del editor, antes de leer nada de la base
		if( db.names == null ) syncNames();
		var s = new Session(nextId++, t);
		// el jugador del anfitrion (en memoria) sin limite, como en todo
		if( !s.local ) s.channel.inRate = new TokenBucket(IN_RATE, IN_BURST);
		sessions.push(s);
		return s;
	}

	public function sessionById( id : Int ) : Session {
		for( o in sessions ) if( o.id == id && o.state == SPlay ) return o;
		return null;
	}

	/** las sesiones dentro del juego */
	public function playing() : Array<Session> return [for( o in sessions ) if( o.state == SPlay ) o];

	/**
	 * /join (ServerWorlds.joinByName): los jugadores dentro del juego con ese pseudo, sin mirar mayusculas ni acentos
	 * (ServerStats.fold); si uno lo lleva tal cual, solo el (asi se elige entre "Elodie" y "Élodie")
	 */
	public function playersNamed( name : String ) : Array<Session> {
		var f = ServerStats.fold(StringTools.trim(name));
		var l = [for( o in sessions ) if( o.state == SPlay && ServerStats.fold(o.display) == f ) o];
		for( o in l ) if( o.display == StringTools.trim(name) ) return [o];
		return l;
	}

	public function playersOnline() : Int {
		var n = 0;
		for( s in sessions ) if( s.state == SPlay ) n++;
		return n;
	}

	// ---------------------------------------------------------------- bucle

	/**
	 * Una vuelta. Cambio del port: un error (del juego, de la base de datos ocupada, de un archivo bloqueado) ya no para el servidor
	 * dedicado ni corta a medias la vuelta del anfitrion; se apunta y, si venia de un mensaje, se corta solo esa conexion (fault)
	 */
	public function pump( dt : Float ) {
		try pumpUpnp() catch( e : Dynamic ) error("UPnP", e);
		if( stopped ) return;
		hellos = 0;
		try accept() catch( e : Dynamic ) error("accept", e);
		try pumpUdp() catch( e : Dynamic ) error("LAN discovery", e);
		// los tiempos del servidor (conexiones, ritmo, inactividad): un reloj que no salta con la hora del sistema (MonoClock)
		var now = MonoClock.now();
		for( s in sessions.copy() ) {
			if( s.state == SClosed ) continue;
			try pumpSession(s, now) catch( e : Dynamic ) fault(s, null, e);
		}
		try worlds.pump(dt, genBudgetMs) catch( e : Dynamic ) {
			db.rollback();
			error("the world", e);
		}
		try if( files.poll(dt) ) applyFiles() catch( e : Dynamic ) error("the server files", e);
		try stats.tick(dt) catch( e : Dynamic ) {
			db.rollback();
			error("the statistics", e);
		}
		try chatLog.tick(dt) catch( e : Dynamic ) {
			db.rollback();
			error("the chat history", e);
		}
		try cheatLog.tick(dt) catch( e : Dynamic ) {
			db.rollback();
			error("the anti-cheat history", e);
		}
		// a quien no se ha podido mandar algo durante la vuelta (mensaje demasiado grande): fuera
		for( s in sessions.copy() ) if( s.failed != null && s.state != SClosed ) sendFailed(s);
	}

	function pumpUpnp() {
		#if !(nodejs || web)
		if( upnp != null ) {
			var r = upnp.poll();
			if( r != null ) {
				files.log(r.ok ? "UPnP: opened on " + r.external + ":" + port : "UPnP: " + r.error + " (local IP " + r.local + ")");
				upnpNotice = r.ok ? SNotice("mp.upnp.ok", [(r.external != "" ? r.external : "?") + ":" + port]) : SNotice("mp.upnp.fail", [port + " → " + r.local]);
			}
		}
		#end
		// el resultado de UPnP, al propietario en cuanto esta (aviso, y la ayuda para abrirlo a mano si no se pudo)
		if( upnpNotice != null ) for( o in sessions ) if( o.state == SPlay && o.role == Owner ) {
			o.send(upnpNotice);
			upnpNotice = null;
			break;
		}
	}

	/** conexiones nuevas: unas pocas por vuelta; con demasiadas a medias (en total o de esa IP), RFull y fuera */
	function accept() {
		if( listener != null ) for( _ in 0...ACCEPTS_PER_PUMP ) {
			#if (nodejs || web)
			var t = listener.accept();
			if( t == null ) break;
			#else
			var c : sys.net.Socket = null;
			try c = listener.accept() catch( e : Dynamic ) c = null;
			if( c == null ) break;
			var t = new TcpTransport(c);
			#end
			acceptOne(t);
		}
		// las demas entradas (el WebSocket del servidor web de Eternaltwin: addSource)
		for( src in sources )
			for( _ in 0...ACCEPTS_PER_PUMP ) {
				var t = src();
				if( t == null ) break;
				acceptOne(t);
			}
	}

	/**
	 * otra entrada de conexiones ademas del puerto (anadido del port): el servidor web de Eternaltwin da las de su WebSocket
	 * (NodeWsListener), ya con la cuenta de la sesion. Se recogen en pump, como las del puerto
	 */
	public function addSource( next : Void -> Null<Transport> ) sources.push(next);

	var sources = new Array<Void -> Null<Transport>>();

	/** una conexion nueva (del puerto o de addSource): con demasiadas a medias (en total o de esa IP), RFull y fuera */
	function acceptOne( t : Transport ) {
		{
			// hasta entrar lee poco cada vez (sus tramas son de Channel.HELLO_FRAME como mucho)
			t.setReadMax(16 << 10);
			var s = addSession(t);
			var acc = t.account();
			var pending = 0, fromIp = 0, fromAccount = 0;
			for( o in sessions ) if( o.state != SPlay && !o.local ) {
				pending++;
				if( o.ip == s.ip ) fromIp++;
				var oa = acc == null ? null : o.channel.transport.account();
				if( oa != null && oa.id == acc.id ) fromAccount++;
			}
			if( pending > maxPending || (fromIp > maxPendingPerIp && !loopback(s.ip)) || fromAccount > maxPendingPerAccount ) {
				s.send(SRefuse(RFull, ""));
				close(s);
				// en el registro una vez cada rato, no cada una
				refusedFull++;
				var now = MonoClock.now();
				if( now - refusedAt > 10 ) {
					files.log(refusedFull + " connection(s) refused: too many connections not logged in (last from " + s.ip + ")");
					refusedFull = 0;
					refusedAt = now;
				}
				return;
			}
			// una linea por conexion, con un limite (ServerFiles.logConnection): un bucle de conexiones no llena el disco
			files.logConnection("connection " + s.id + " from " + t.peerName(), s.ip);
		}
	}

	/**
	 * esta maquina, sin limites por direccion: 127.x.x.x, ::1 y una IPv4 en IPv6 (::ffff:127.x.x.x). Cambio del port: antes solo
	 * "127.", y el "::1" del nginx de Katal (NodeWsListener) era una IP de fuera
	 */
	public static function loopback( ip : String ) : Bool {
		var a = ip.toLowerCase();
		if( StringTools.startsWith(a, "::ffff:") && a.indexOf(".") > 0 ) a = a.substr(7);
		if( StringTools.startsWith(a, "127.") ) return true;
		var g = ipv6(a);
		if( g == null ) return false;
		for( i in 0...7 ) if( g[i] != 0 ) return false;
		return g[7] == 1;
	}

	/**
	 * la direccion de ip para los limites por IP (anadido del port): una IPv6 cuenta por su /64, lo que tiene cada abonado (con
	 * una direccion por conexion, el limite no servia de nada); una IPv4, esta maquina y lo demas (la cuenta de NodeWsListener)
	 * tal cual
	 */
	public static function addressKey( ip : String ) : String {
		if( loopback(ip) ) return ip;
		var g = ipv6(ip);
		if( g == null ) return ip;
		return [for( i in 0...4 ) StringTools.hex(g[i]).toLowerCase()].join(":") + "::/64";
	}

	/** los 8 grupos de 16 bits de una IPv6 ("2001:db8::1", con una IPv4 al final o "%zona"); null si no lo es */
	static function ipv6( ip : String ) : Null<Array<Int>> {
		var a = ip.toLowerCase();
		var pct = a.indexOf("%");
		if( pct >= 0 ) a = a.substr(0, pct);
		var halves = a.split("::");
		if( a.indexOf(":") < 0 || halves.length > 2 ) return null;
		var parts = [for( h in halves ) h == "" ? [] : h.split(":")];
		var groups = [for( _ in 0...2 ) new Array<Int>()];
		for( k in 0...parts.length ) for( j in 0...parts[k].length ) {
			var p = parts[k][j];
			if( p.indexOf(".") >= 0 ) {
				// una IPv4 al final: los dos ultimos grupos
				var q = p.split(".");
				if( k != parts.length - 1 || j != parts[k].length - 1 || q.length != 4 ) return null;
				var v = 0;
				for( x in q ) {
					var n = Std.parseInt(x);
					if( n == null || n < 0 || n > 255 || Std.string(n) != x ) return null;
					v = (v << 8) | n;
				}
				groups[k].push(v >>> 16);
				groups[k].push(v & 0xFFFF);
				continue;
			}
			if( p.length == 0 || p.length > 4 ) return null;
			var n = 0;
			for( c in 0...p.length ) {
				var d = "0123456789abcdef".indexOf(p.charAt(c));
				if( d < 0 ) return null;
				n = (n << 4) | d;
			}
			groups[k].push(n);
		}
		var missing = 8 - groups[0].length - groups[1].length;
		if( halves.length == 1 ? missing != 0 : missing < 1 ) return null;
		return groups[0].concat([for( _ in 0...(halves.length == 1 ? 0 : missing) ) 0]).concat(groups[1]);
	}

	/** los mensajes llegados de s, lo que espera (su partida, held) y lo que no cuadra (sin noticias, no lee lo que se le manda) */
	function pumpSession( s : Session, now : Float ) {
		var n = 0;
		while( s.state != SClosed && n++ < 200 ) {
			var m = s.held;
			if( m != null ) {
				if( !admit(s, m) ) break;
				s.held = null;
			} else {
				var b = s.channel.receive();
				if( b == null ) break;
				s.lastSeen = now;
				try m = Msg.decodeClient(b) catch( e : NetReader.NetError ) {
					drop(s, RProtocol, e.msg);
					break;
				} catch( e : Dynamic ) {
					drop(s, RProtocol, Std.string(e));
					break;
				}
				// los de mas se tiran (el jugador del anfitrion no tiene limite)
				if( !s.local && !s.msgRate.take() ) {
					flood(s, now);
					continue;
				}
				if( !admit(s, m) ) {
					s.held = m;
					break;
				}
			}
			// lo que hace el jugador (no el ping ni los estados repetidos): no esta inactivo
			if( s.state == SPlay ) idle.heard(s, m);
			dispatch(s, m);
			if( s.failed != null && s.state != SClosed ) sendFailed(s);
		}
		if( s.state == SPlay && s.pendingRecord != null && s.recordRate.take() ) applyRecord(s);
		// sin noticias: 30 s jugando, loginTimeout desde que se conecto si aun no ha entrado. El jugador del anfitrion nunca: va en
		// el mismo hilo, y una parada de su juego (equipo en suspension) para tambien el servidor. Un navegador con la pestana
		// oculta no manda nada (el juego esta parado), pero su WebSocket contesta a los ping (heardAt): sigue dentro
		if( s.state != SClosed && !s.local && (s.state == SPlay ? now - Math.max(s.lastSeen, s.channel.transport.heardAt()) > TIMEOUT : now - s.created > loginTimeout) ) drop(s, RProtocol, "timed out");
		// sin hacer nada durante idleMinutes (ServerIdle): fuera, con un aviso antes
		if( s.state == SPlay && idle.expired(s) ) kickIdle(s);
		if( s.state != SClosed && s.channel.transport.closed ) leave(s, s.channel.transport.closeReason);
		s.channel.flush();
		if( s.state != SClosed ) checkOutput(s, now);
	}

	/**
	 * Si m se trata ya; si no, espera su turno en s.held (y lo que llega detras con el). El saludo cuesta X25519 y una firma en
	 * este hilo: unos pocos por vuelta y por segundo (por IP y en total). Lo que pesa (aterrizar con todo el terreno, despegar,
	 * accesos, que rehacen los mapas, y la nave del hangar) va con heavyRate
	 */
	function admit( s : Session, m : ClientMsg ) : Bool {
		if( s.local ) return true;
		switch( m ) {
		case CHello(_, _, _, _):
			if( hellos >= HELLOS_PER_PUMP || !helloAllowed(s.ip) ) return false;
			hellos++;
			return true;
		case CLogin(_, _, _, _, _) if( s.state == SLogin && files.hasPassword() ):
			return passwordRate.take();
		case CLand(_, _), CTakeoff, CNewGame(_), CAccess(_, _), CInvite(_, _), CRemoveGuest(_, _), CTransfer(_, _), CAbandon(_),
			CLeaveAccess(_, _), CSaveShip(_, _, _):
			return s.heavyRate.take();
		// ir al planeta de otro jugador (moderadores): como aterrizar; /join (administradores) busca un sitio junto a el
		case CStaffJoin(_), CJoinByName(_):
			return s.heavyRate.take();
		// entrar y salir del hangar o de la nodriza: se manda a todos (whereChanged)
		case CWhere(_):
			return s.heavyRate.take();
		// invisible o visible otra vez: tambien (whereChanged)
		case CHide(_):
			return s.heavyRate.take();
		// regalos: cada uno escribe en la base en el momento (ServerGifts.write)
		case CGiftSend(_, _, _), CGiftClaim(_):
			return s.heavyRate.take();
		default:
			return true;
		}
	}

	/** primero las fichas de su IP (este PC sin limite), luego las de todos: un saludo que espera no gasta las de los demas */
	function helloAllowed( ip : String ) : Bool {
		if( !loopback(ip) ) {
			var b = helloByIp.get(ip);
			if( b == null ) {
				if( ++helloIps > 4096 ) {
					helloByIp = new Map();
					helloIps = 1;
				}
				helloByIp.set(ip, b = new TokenBucket(1, 5));
			}
			if( !b.take() ) return false;
		}
		return helloRate.take();
	}

	function dispatch( s : Session, m : ClientMsg ) {
		switch( m ) {
		case CSaveRecord(d) if( !s.local && s.state == SPlay ):
			// una cada 2 s como mucho (inflarla y leerla cuesta): la que llega antes espera, y la siguiente la sustituye
			if( !s.recordRate.take() ) {
				s.pendingRecord = d;
				return;
			}
			s.pendingRecord = null;
		case CLand(_, _), CTakeoff, CNewGame(_), CStaffJoin(_):
			// lo mandado antes va antes: la partida que esperaba (si no, la vieja pisaria donde esta ahora)
			applyRecord(s);
			if( s.state == SClosed ) return;
		default:
		}
		try handle(s, m) catch( e : Dynamic ) fault(s, m, e);
	}

	/** la partida que mando s y esperaba su turno (CSaveRecord), ya */
	function applyRecord( s : Session ) {
		var d = s.pendingRecord;
		if( d == null || s.state != SPlay ) return;
		s.pendingRecord = null;
		try handle(s, CSaveRecord(d)) catch( e : Dynamic ) fault(s, CSaveRecord(d), e);
	}

	/** mensajes de mas: se tiran, y solo si siguen llegando de mas un buen rato se le echa (antes, 50 en toda la sesion) */
	function flood( s : Session, now : Float ) {
		s.floodStrikes = Math.max(0, s.floodStrikes - (now - s.floodAt) * FLOOD_DECAY) + 1;
		s.floodAt = now;
		if( s.floodStrikes > FLOOD_KICK ) drop(s, RFlood, "too many messages");
	}

	/**
	 * lo que se manda a un cliente que no lee se acumula (TcpTransport) hasta llenar la memoria: con mucho esperando, si no salen
	 * STALL_PROGRESS en stallTime s, fuera; y con mas de OUT_MAX esperando ademas del terreno que esta saliendo, fuera ya
	 */
	function checkOutput( s : Session, now : Float ) {
		var p = s.channel.transport.pending();
		var sent = s.channel.bytesOut - p;
		// cambio del port: antes valia cualquier avance (un byte leido de vez en cuando y la cola seguia ahi)
		if( p <= STALL_BYTES || sent - s.sentMark >= STALL_PROGRESS ) {
			s.sentMark = sent;
			s.stallSince = now;
		}
		var terrain = s.planetEnd - sent;
		if( terrain < 0 ) terrain = 0;
		if( terrain > s.planetBytes ) terrain = s.planetBytes;
		if( p - terrain > OUT_MAX ) drop(s, RProtocol, "too much data waiting (" + p + " bytes)");
		else if( now - s.stallSince > stallTime ) drop(s, RProtocol, "not reading (" + p + " bytes waiting)");
	}

	/** un mensaje para s no ha salido (demasiado grande): fuera, salvo el jugador del anfitrion (se apunta y sigue) */
	function sendFailed( s : Session ) {
		var why = s.failed;
		s.failed = null;
		if( s.local ) {
			error("a message to " + who(s), why);
			return;
		}
		try drop(s, RProtocol, why) catch( e : Dynamic ) fault(s, null, e);
	}

	/**
	 * Un error al tratar el mensaje m de s (o en su vuelta): la transaccion a medias se deshace, se apunta y se corta su conexion;
	 * los demas siguen. El jugador del anfitrion sigue (echarle pararia su servidor para todos)
	 */
	function fault( s : Session, m : Null<ClientMsg>, e : Dynamic ) {
		db.rollback();
		error(who(s) + (m == null ? "" : " (" + Type.enumConstructor(m) + ")"), e);
		if( s.local || s.state == SClosed ) return;
		try drop(s, RProtocol, "server error") catch( e2 : Dynamic ) {
			db.rollback();
			error("closing " + who(s), e2);
			forceClose(s);
		}
	}

	/** cerrar s sin pasar por su salida del mundo (que ha fallado): que nadie la siga viendo */
	function forceClose( s : Session ) {
		var wasPlaying = s.state == SPlay;
		if( s.instance != null ) s.instance.players.remove(s);
		if( s.state != SClosed ) close(s);
		if( wasPlaying ) for( o in sessions ) if( o.state == SPlay ) o.send(SUserLeave(s.id));
	}

	function who( s : Session ) return s.display != null ? s.display + " (connection " + s.id + ")" : "connection " + s.id;

	/** apunta un error con donde ha pasado; el mismo en cada vuelta llenaria el registro: uno cada 10 s como mucho */
	function error( where : String, e : Dynamic ) {
		var now = MonoClock.now();
		if( now - errorAt < 10 ) {
			errorsHidden++;
			return;
		}
		errorAt = now;
		var st = haxe.CallStack.toString(haxe.CallStack.exceptionStack().slice(0, 6));
		files.log("server error [" + where + "]: " + e + (errorsHidden > 0 ? " (and " + errorsHidden + " more not shown)" : "") + st);
		errorsHidden = 0;
	}

	/** el anfitrion o el servidor dedicado se paran: avisa y cierra todo */
	public function stop() {
		closeUpnp();
		if( stopped ) return;
		closing = [];
		for( s in sessions.copy() ) if( s.state != SClosed ) try drop(s, RServerStop, "") catch( e : Dynamic ) {
			db.rollback();
			error("stopping " + who(s), e);
			forceClose(s);
		}
		// el aviso de parada sale antes de cerrar: hasta 1 s mientras quede algo por mandar (antes se cerraba tras un solo intento
		// sin esperar y, con un cliente lento, el aviso se perdia)
		// (en Node lo manda el propio socket despues de cerrarlo: NodeTransport.close)
		#if !(nodejs || web)
		var t0 = MonoClock.now();
		while( true ) {
			var left = false;
			for( s in closing ) {
				s.channel.flush();
				if( !s.channel.transport.closed && s.channel.transport.pending() > 0 ) left = true;
			}
			if( !left || MonoClock.now() - t0 > 1 ) break;
			Sys.sleep(0.01);
		}
		#end
		for( s in closing ) s.channel.close("server stopped");
		closing = null;
		if( listener != null ) try listener.close() catch( e : Dynamic ) {}
		closeLan();
		try worlds.close() catch( e : Dynamic ) files.log("server error [saving at stop]: " + e);
		try stats.flush() catch( e : Dynamic ) files.log("server error [saving the statistics]: " + e);
		try chatLog.flush() catch( e : Dynamic ) files.log("server error [saving the chat history]: " + e);
		try cheatLog.flush() catch( e : Dynamic ) files.log("server error [saving the anti-cheat history]: " + e);
		try db.close() catch( e : Dynamic ) files.log("server error [closing the database]: " + e);
		stopped = true;
		files.log("server stopped");
	}

	// ---------------------------------------------------------------- mensajes

	function handle( s : Session, m : ClientMsg ) {
		switch( [s.state, m] ) {
		case [SHello, CHello(proto, version, content, eph)]:
			if( proto != Msg.PROTOCOL || version != GameVersion.VERSION || content != GameVersion.contentHash() ) {
				s.send(SRefuse(RVersion, GameVersion.VERSION));
				// lo que manda un cliente antes de entrar, sin saltos de linea (no puede escribir lineas falsas en serveur.log)
				files.logConnection("connection " + s.id + " refused: version " + SafeText.clean(version, 32) + " (protocol " + proto + ", content "
					+ SafeText.clean(content, 64) + ")", s.ip);
				close(s);
				return;
			}
			var e = Handshake.ephemeral();
			s.transcript = Handshake.transcript(eph, e.pk, keys.pk);
			var sig = Nacl.sign(s.transcript, keys.sk);
			s.send(SServerHello(files.options.name, keys.pk, e.pk, sig, files.hasPassword()));
			var k = Handshake.keys(e.sk, eph, s.transcript);
			s.channel.setKeys(k.s2c, k.c2s);
			s.state = SLogin;
		case [SLogin, CLogin(pk, sig, pseudo, password, tuto)]:
			login(s, pk, sig, pseudo, password, tuto);
		case [SPlay, CPing(t)]:
			s.send(SPong(t, Sys.time()));
		// ha tocado el teclado, el raton o la pantalla: ya contado (ServerIdle.heard), nada mas
		case [SPlay, CActive]:
		case [SPlay, CTalk(chan, to, msg)]:
			talk(s, chan, to, msg);
		case [SPlay, CAdmin(op, target, arg)]:
			admin(s, op, target, arg);
		case [SPlay, CAdminUid(op, uid, arg)]:
			adminUid(s, op, uid, arg);
		case [SPlay, CAdminQuery(q, arg)]:
			adminQuery(s, q, arg);
		case [SPlay, CSetMode(creative)]:
			if( !s.has(GCreative) ) return;
			// a supervivencia: con la vida llena, como el juego (GameView.netSetMode); si ya lo estaba, nada
			if( s.creative && !creative ) worlds.life.full(s);
			s.creative = creative;
			saveMode(s);
			s.send(SMode(creative));
			files.log(s.display + " switches to " + (creative ? "creative" : "survival"));
			// invisible solo en creativo
			if( !creative && s.hidden ) setHidden(s, false);
		case [SPlay, CHide(on)]:
			if( on && s.role != Owner ) s.send(SNotice("mp.admin.adminonly", []));
			setHidden(s, on);
		case [SPlay, CWhere(w)]:
			if( w == s.clientPlace ) return;
			// al hangar o a la nodriza: el sitio de su partida, el ultimo en el planeta (despues ya no llegan estados, away)
			if( worlds.keepPlace(s) ) worlds.markRecord(s);
			s.clientPlace = w;
			// en la nodriza llegando del mapa: al volver, dentro (SaveInfo.inMother); al salir de ella, ya no
			worlds.keepMother(s);
			whereChanged(s);
			// el hangar se juega en el cliente: sus cantinas de la nave como estan aqui (las de a bordo, que mandan), para que no
			// deje quitar una con algo dentro (ShipChests)
			if( w == WHangar && s.record != null ) s.send(SPatch("chests", ShipChests.toJson(s.record.chests)));
		case [SPlay, CGiftSend(uid, gift, inv)]:
			gifts.send(s, uid, gift, inv);
		case [SPlay, CGiftClaim(id)]:
			gifts.claim(s, id);
		case [_, CBye]:
			leave(s, "left");
		default:
			if( s.state == SPlay && worlds.handle(s, m) ) return;
			drop(s, RProtocol, "unexpected message: " + Type.enumConstructor(m));
		}
	}

	function login( s : Session, pk : Bytes, sig : Bytes, pseudo : String, password : String, tuto : Int ) {
		if( !Nacl.verify(Handshake.loginMessage(s.transcript), sig, pk) ) {
			refuse(s, RBadLogin, "invalid identity signature");
			return;
		}
		var key = pk.toHex();
		// servidor de Eternaltwin: la conexion llega con su cuenta (WebSocket con sesion); la cuenta es la identidad y su nombre el
		// pseudo. La clave del juego (pk) solo firma la entrada
		var acc = s.channel.transport.account();
		if( acc == null && requireAccount ) {
			refuse(s, RBadLogin, "an Eternaltwin account is needed");
			return;
		}
		if( acc != null ) pseudo = acc.name;
		var uid = acc != null ? db.findIdentity("etwin", acc.id) : db.findIdentity("ed25519", key);
		if( uid != null && files.banned.exists(uid) && !isOperator(s) ) {
			refuse(s, RBanned, "");
			return;
		}
		// el anfitrion en su propio juego (LocalTransport) no da contrasena (MultiSession.host): la pone el, no se le pide
		if( !s.local && !files.checkPassword(password) ) {
			refuse(s, RPassword, "");
			return;
		}
		// la identidad del anfitrion ya jugando en su propio juego (otra ventana con los mismos datos): se rechaza la nueva. Si
		// sustituyera a la del anfitrion como a cualquier otra, este saldria de la partida y su servidor se pararia para todos
		if( uid != null )
			for( o in sessions )
				if( o != s && o.state == SPlay && o.uid == uid && Std.isOfType(o.channel.transport, LocalTransport) ) {
					refuse(s, RHostIdentity, "");
					return;
				}
		var name = cleanPseudo(pseudo);
		db.begin();
		var first = uid == null;
		if( first ) {
			uid = db.createPlayer(name, uniqueDisplay(name, null));
			if( acc != null ) db.addIdentity("etwin", acc.id, uid) else db.addIdentity("ed25519", key, uid);
		} else {
			var row = db.getPlayer(uid);
			var display = row.pseudo == name ? row.display : uniqueDisplay(name, uid);
			db.setNames(uid, name, display);
		}
		db.commit();
		// una sola conexion por identidad: la nueva sustituye a la vieja
		for( o in sessions ) if( o != s && o.state == SPlay && o.uid == uid ) drop(o, RReplaced, "");
		s.uid = uid;
		s.display = db.displayOf(uid);
		var owner = false;
		if( files.ownerUid == null && firstPlayerOwns ) {
			files.setOwner(uid);
			owner = true;
			files.log(s.display + " (" + uid + ") is the server owner (first player)");
		}
		s.role = roleOf(s);
		s.grants = grantsFor(s);
		// la partida solo del anfitrion (Crear desde una partida guardada): la primera vez pasa a ser la suya en este servidor. Antes
		// del modo: el de una partida creativa jugada en supervivencia sigue asi
		if( hostSave != null && uid == files.ownerUid ) {
			var r = db.getPlayer(uid);
			if( r == null || r.record == "" ) worlds.importHost(s, hostSave);
			hostSave = null;
		}
		s.creative = loadMode(s, owner);
		s.state = SPlay;
		// ya dentro: sus mensajes pueden ser mayores (CSaveRecord) y se lee como siempre
		s.channel.maxIn = Msg.CLIENT_FRAME;
		s.channel.transport.setReadMax(1 << 22);
		// "primera vez" = sin partida en este servidor: el cliente pregunta lo del tutorial y manda CNewGame
		var row = db.getPlayer(uid);
		var needGame = s.record == null && (row == null || row.record == "");
		s.send(SWelcome(s.id, s.display, s.role, s.creative, Sys.time(), needGame));
		// las reglas del chat antes que nada que las mire (las entradas de los demas)
		s.send(SChatRules(chatLog.netRules()));
		// los kubes del servidor antes que la partida: el mundo y la paleta los necesitan
		kubes.send(s);
		s.send(SPlayers([for( o in sessions ) if( o.state == SPlay ) netPlayer(o, s)]));
		for( o in sessions ) if( o != s && o.state == SPlay ) o.send(SUserJoin(netPlayer(s, o)));
		files.log(s.display + " joins (" + uid + ", connection " + s.id + ", " + s.channel.transport.peerName() + ")" + (first ? " for the first time" : "") + (isOperator(s) ? " (operator)" : ""));
		files.chat("--- " + s.display + " (" + uid + ") joins");
		stats.login(uid, playersOnline(), isOperator(s));
		if( !needGame ) worlds.onLogin(s);
		if( s.isManager() ) s.send(serverInfo());
		// lo ultimo del mundo y sus privados, tambien tras volver a arrancar el servidor (ServerChatLog)
		var replay = chatLog.replay(s.uid);
		if( replay.length > 0 ) s.send(SChatReplay(replay));
		// los regalos que le esperan (su juego avisa si hay alguno)
		gifts.sendList(s);
	}

	/** s llega al planeta gkey: los ultimos mensajes del chat de ese planeta (ServerWorlds.enterRow) */
	public function planetReplay( s : Session, gkey : String ) {
		var l = chatLog.replay(s.uid, gkey);
		if( l.length > 0 ) s.send(SChatReplay(l));
	}

	/**
	 * p en la lista de jugadores de viewer. Sus derechos (creativo, licencias sin limite) y sus licencias de mas solo van a el mismo
	 * y a los gestionnaires, que los dan (seesRights): a los demas jugadores el servidor no se los manda (0)
	 */
	function netPlayer( p : Session, viewer : Session ) : NetPlayer {
		var sees = seesRights(viewer, p);
		var bonus = !sees || p.record == null ? 0 : Licenses.bonus(p.record.uni);
		return { id : p.id, name : p.display, role : p.role, grants : sees ? p.grants : 0, bonus : bonus, place : placeFor(p, viewer) };
	}

	static function seesRights( viewer : Session, p : Session ) : Bool return viewer == p || viewer.isManager();

	/**
	 * Donde esta p en la lista de jugadores de viewer (PlayerList.placeName), lo mismo para todos: "" en el espacio, "H" en el
	 * hangar y "M" en la nave nodriza (lo dice su cliente, CWhere) y en un planeta o una cometa su bioma: el tipo, nunca de quien
	 * es ni cual. Solo si el planeta es de la galaxia de viewer se anade "|planeta" (GalaxyApp.playersOn: quien esta en sus
	 * planetas, al liberar una licencia); tambien desde el hangar, que sigue en el planeta.
	 */
	function placeFor( p : Session, viewer : Session ) : String {
		// invisible: para los demas, en el espacio
		if( p.hidden && viewer != p ) return "";
		var inst = p.instance;
		var code = p.clientPlace != WNone ? ClientPlace.code(p.clientPlace) : inst == null ? "" : inst.row.biome;
		if( inst != null && inst.row.galaxy == viewer.uid ) code += "|" + inst.row.pid;
		return code;
	}

	/**
	 * Invisible (CHide, administradores en creativo): a los demas no les llega nada de el en el planeta (ni su estado: cono, nombre,
	 * laser, jetpack, bocadillo; ni SGone) y lo ven en el espacio en la lista de jugadores (placeFor); el lo recibe todo y lo que
	 * hace en el mundo vale igual. Se quita al dejar el creativo o de ser administrador. Contesta siempre SHidden
	 */
	public function setHidden( s : Session, on : Bool ) {
		if( on && !(s.role == Owner && s.creative) ) on = false;
		if( on != s.hidden ) {
			s.hidden = on;
			// los del planeta dejan de verlo ya: sin SGone su cono se quedaba donde estaba
			if( on && s.instance != null ) for( o in s.instance.players ) if( o != s ) o.send(SGone(s.id));
			whereChanged(s);
			files.log(s.display + (on ? " goes invisible" : " is visible again"));
		}
		s.send(SHidden(on));
	}

	/** p ha cambiado de sitio: todos (el tambien) lo ven en su lista (SUserJoin de alguien que ya estaba solo lo actualiza) */
	public function whereChanged( p : Session ) {
		for( o in sessions ) if( o.state == SPlay ) o.send(SUserJoin(netPlayer(p, o)));
	}

	/** por caracteres (SafeText): copiar unidad a unidad lanzaba con cualquier emoji y cortar por unidades dejaba medio par */
	function cleanPseudo( p : String ) : String {
		var s = SafeText.clean(p, Msg.NAME_MAX, "#".code);
		return s == "" ? "User" + StringTools.lpad(Std.string(SecureRandom.int(1000000)), "0", 6) : s;
	}

	/** el pseudo si nadie mas lo lleva; si no, pseudo#2, pseudo#3... */
	function uniqueDisplay( name : String, uid : String ) : String {
		if( !db.displayTaken(name, uid) ) return name;
		var n = 2;
		while( db.displayTaken(name + "#" + n, uid) ) n++;
		return name + "#" + n;
	}

	/** entra con una cuenta de Eternaltwin de operators */
	function isOperator( s : Session ) : Bool {
		var acc = s.channel.transport.account();
		return acc != null && operators.exists(acc.id);
	}

	function roleOf( s : Session ) : Role {
		return s.uid == files.ownerUid || isOperator(s) ? Owner : (files.managers.exists(s.uid) ? Manager : Player);
	}

	/** los operadores, todos; los demas, grantsOf */
	function grantsFor( s : Session ) : Int return isOperator(s) ? Grant.ALL : grantsOf(s.uid);

	/**
	 * derechos (Grant) del jugador uid: el propietario todos, los demas los de droits.txt; en una partida de aventura compartida,
	 * ninguno; en el mundo de Eternaltwin (adventureGrants), solo los de droits.txt
	 */
	public function grantsOf( uid : String ) : Int {
		if( adventureWorld && !adventureGrants ) return 0;
		if( uid == files.ownerUid && !adventureWorld ) return Grant.ALL;
		var g = files.grants.get(uid);
		return g == null ? 0 : g;
	}

	function loadMode( s : Session, owner : Bool ) : Bool {
		if( !s.has(GCreative) ) return false;
		var v = db.meta("mode:" + s.uid);
		if( v == null ) {
			// el anfitrion (o el primero de un dedicado) empieza en creativo, salvo una partida creativa que jugaba en supervivencia;
			// los demas en supervivencia
			var c = owner && !(s.record != null && s.record.survival == true);
			if( c ) db.setMeta("mode:" + s.uid, "1");
			return c;
		}
		return v == "1";
	}

	function saveMode( s : Session ) {
		db.begin();
		db.setMeta("mode:" + s.uid, s.creative ? "1" : "0");
		db.commit();
	}

	/**
	 * un mensaje del chat sin caracteres de control y con CHAT_MAX caracteres como mucho (SafeText): copiar unidad a unidad
	 * lanzaba con cualquier emoji, y lo que dice la consola no tenia limite (un STalk mas largo, todos los clientes lo rechazan)
	 */
	function clean( msg : String ) : String {
		return SafeText.clean(msg, Msg.CHAT_MAX);
	}

	function talk( s : Session, chan : Int, to : Int, msg : String ) {
		msg = clean(msg);
		if( msg == "" ) return;
		if( !s.chatRate.take() ) {
			s.send(SNotice("mp.chat.slow", []));
			return;
		}
		switch( (chan : ChatChan) ) {
		case CWorld:
			files.chat("[world] " + s.display + " (" + s.uid + "): " + msg);
			chatLog.add(chan, s.display, s.uid, s.role, "", "", msg);
			for( o in sessions ) if( o.state == SPlay ) o.send(STalk(s.id, s.display, chan, msg));
		case CPlanet:
			files.chat("[planete " + (s.where == "" ? "espace" : s.where) + "] " + s.display + " (" + s.uid + "): " + msg);
			chatLog.add(chan, s.display, s.uid, s.role, s.instance == null ? "" : s.instance.row.biome, s.where, msg);
			for( o in sessions ) if( o.state == SPlay && o.where == s.where ) o.send(STalk(s.id, s.display, chan, msg));
		case CPrivate:
			var t = byId(to);
			if( t == null ) {
				s.send(SNotice("mp.chat.nobody", []));
				return;
			}
			files.chat("[private " + s.display + " (" + s.uid + ") -> " + t.display + " (" + t.uid + ")] " + msg);
			chatLog.add(chan, s.display, s.uid, s.role, "", "", msg, t.display, t.uid, t.role);
			t.send(STalk(s.id, s.display, chan, msg));
			if( t != s ) s.send(STalk(s.id, s.display, chan, msg));
		default:
		}
	}

	/**
	 * ALicenseBonus: un gestor pone las licencias de mas de otro jugador conectado (Licenses.bonus), de 0 a Licenses.BONUS_MAX:
	 * las da y las quita, sin bajar de 0. Van en su partida del servidor; su juego las recibe (SPatch) y un solo aviso por cambio
	 * le dice quien se las ha dado o quitado y cuantas tiene
	 */
	function licenseBonus( s : Session, t : Session, arg : String ) {
		if( t == null ) return;
		if( t == s ) {
			s.send(SNotice("mp.bonus.self", []));
			return;
		}
		if( t.role == Owner ) {
			s.send(SNotice("mp.admin.owner", []));
			return;
		}
		var n = Std.parseInt(arg);
		if( n == null ) return;
		n = Licenses.clampBonus(n);
		var uni = t.record == null ? null : t.record.uni;
		if( uni == null ) {
			s.send(SNotice("mp.bonus.nogame", [t.display]));
			return;
		}
		var before = Licenses.bonus(uni);
		if( n == before ) return;
		uni.licenseBonus = n == 0 ? null : n;
		worlds.recordChanged(t);
		t.send(SPatch("licenseBonus", haxe.Json.stringify(n)));
		t.send(SNotice(n > before ? "mp.bonus.got" : "mp.bonus.lost", [s.display, "" + n]));
		files.log(s.display + " sets the license bonus of " + t.display + " to " + n + " (was " + before + ")");
		for( o in sessions ) if( o.state == SPlay && seesRights(o, t) ) o.send(SUserJoin(netPlayer(t, o)));
	}

	/** SServerInfo: lo que ven los gestionnaires de las opciones del servidor, y los prohibidos (para readmitirlos) */
	public function serverInfo() : ServerMsg {
		var o = files.options;
		var banned = [for( u in files.banned.keys() ) { uid : u, name : SafeText.cut(files.nameOf(u), Msg.NAME_MAX + 8) }];
		banned.sort(function(a, b) return Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
		return SServerInfo(o.name, o.lanVisible, o.deathDrop, files.hasPassword(), o.idleMinutes, banned);
	}

	function byId( id : Int ) : Session {
		for( o in sessions ) if( o.id == id && o.state == SPlay ) return o;
		return null;
	}

	function admin( s : Session, op : Int, target : Int, arg : String ) {
		if( !s.isManager() ) {
			s.send(SNotice("mp.admin.denied", []));
			return;
		}
		switch( (op : AdminOp) ) {
		case APromote, ADemote, AKick, ABan, ACreative, ALicenses, ALicenseBonus:
			// los de un jugador: por su uid, como desde la Administracion
			var t = byId(target);
			if( t != null ) adminUid(s, op, t.uid, arg);
			return;
		case AUnban:
			adminUid(s, op, arg, "");
			return;
		case AChatRule:
			chatRule(s, arg);
			return;
		case APassword, AServerName, ALanVisible, ADeathDrop if( fixedOptions ):
			// el mundo de Eternaltwin: su nombre y sus opciones no se cambian desde el juego (NodeServer)
			return;
		case AIdle if( fixedOptions && s.role != Owner ):
			// el mundo de Eternaltwin: el tiempo de inactividad lo cambian los administradores (los moderadores echan, prohiben y readmiten)
			s.send(SNotice("mp.admin.adminonly", []));
			return;
		case APassword, AServerName, ALanVisible, ADeathDrop, AIdle if( s.role != Owner ):
			// un servidor del PC: sus opciones solo las cambia el propietario (Owner); un moderador echa, prohibe y readmite
			s.send(SNotice("mp.admin.adminonly", []));
			return;
		case AIdle:
			var n = Std.parseInt(arg);
			if( n == null || n < 0 || n > Msg.IDLE_MAX ) return;
			files.options.idleMinutes = n;
			files.saveOptions();
			// todos empiezan a contar de nuevo con el tiempo nuevo
			idle.restart(playing());
			files.log(s.display + (n == 0 ? " turns off the idle kick" : " sets the idle kick to " + n + " min"));
		case APassword:
			files.setPassword(arg);
			files.log(s.display + (arg == "" ? " removes the password" : " changes the password"));
		case AServerName:
			files.options.name = ServerFiles.cleanName(arg);
			files.saveOptions();
			files.log(s.display + " renames the server \"" + files.options.name + "\"");
		case ALanVisible:
			files.options.lanVisible = arg == "1";
			files.saveOptions();
			// en el momento, no al volver a hospedar
			closeLan();
			openLan();
		case ADeathDrop:
			files.options.deathDrop = arg == "1";
			files.saveOptions();
			// en la partida de cada uno, al momento: las mejoras que dependen de ella se ven o no (ServerWorlds.syncDropOption)
			for( o in sessions )
				if( o.state == SPlay && o.record != null ) {
					worlds.syncDropOption(o);
					o.send(SPatch("dropOnDeath", haxe.Json.stringify(files.options.deathDrop)));
				}
		}
		// los gestionnaires ven las opciones como quedan (y el nombrado, que ahora lo es)
		for( o in sessions ) if( o.state == SPlay && o.isManager() ) o.send(serverInfo());
		s.send(SNotice("mp.admin.done", []));
	}

	/**
	 * Administracion > Chat: un administrador cambia una regla del chat (ChatRules, arg "clave=valor"); vale al momento para todos
	 * (SChatRules) y se guarda (ServerChatLog.setRule). Tambien en el mundo de Eternaltwin
	 */
	function chatRule( s : Session, arg : String ) {
		if( s.role != Owner ) {
			s.send(SNotice("mp.admin.adminonly", []));
			return;
		}
		var i = arg.indexOf("=");
		var k = i > 0 ? arg.substr(0, i) : "", v = i > 0 ? Std.parseInt(arg.substr(i + 1)) : null;
		if( v == null || !chatLog.setRule(k, v) ) return;
		files.log(s.display + " sets the chat rule " + k + " to " + v);
		var rules = SChatRules(chatLog.netRules());
		for( o in sessions ) if( o.state == SPlay ) o.send(rules);
	}

	/**
	 * Administracion: op (una AdminOp de jugador) sobre el jugador uid, conectado o no. Los administradores (Owner: el propietario y
	 * los operadores) lo hacen todo; de lo de un jugador, los moderadores (Manager) solo expulsan, prohiben y readmiten (las opciones
	 * del servidor, en admin: solo los administradores). A un administrador no lo toca nadie (el operador desconectado se sabe porque
	 * entro como tal: ServerStats.wasOperator), ni uno mismo se toca
	 */
	function adminUid( s : Session, op : Int, uid : String, arg : String ) {
		if( !s.isManager() ) {
			s.send(SNotice("mp.admin.denied", []));
			return;
		}
		if( uid == s.uid ) {
			if( (op : AdminOp) == ALicenseBonus ) s.send(SNotice("mp.bonus.self", []));
			return;
		}
		if( db.displayOf(uid) == null ) return;
		var t = Lambda.find(sessions, o -> o.uid == uid && o.state == SPlay);
		var name = t != null ? t.display : files.nameOf(uid);
		switch( (op : AdminOp) ) {
		case APromote, ADemote, ACreative, ALicenses, ALicenseBonus if( s.role != Owner ):
			s.send(SNotice("mp.admin.adminonly", []));
			return;
		default:
		}
		var isAdmin = uid == files.ownerUid || (t != null ? t.role == Owner : stats.wasOperator(uid));
		if( isAdmin && (op : AdminOp) != AUnban ) {
			s.send(SNotice("mp.admin.owner", []));
			return;
		}
		switch( (op : AdminOp) ) {
		case APromote:
			files.setManager(uid, true);
			files.log(s.display + " makes " + name + " a manager");
		case ADemote:
			files.setManager(uid, false);
			files.log(s.display + " demotes " + name);
		case AKick:
			if( t == null ) return;
			files.log(s.display + " kicks " + name);
			drop(t, RKicked, s.display);
		case ABan:
			files.setBanned(uid, true);
			files.log(s.display + " bans " + name);
			if( t != null ) drop(t, RBanned, s.display);
		case AUnban:
			if( !files.banned.exists(uid) ) return;
			files.setBanned(uid, false);
			files.log(s.display + " unbans " + name + " (" + uid + ")");
		case ACreative, ALicenses:
			var g : Grant = (op : AdminOp) == ACreative ? GCreative : GLicenses;
			// solo quien ya lo tiene lo da o lo quita (en una partida de aventura compartida, nadie)
			if( !s.has(g) ) {
				s.send(SNotice("mp.admin.nogrant", []));
				return;
			}
			var on = arg == "1";
			files.setGrant(uid, g, on);
			files.log(s.display + (on ? " gives " : " takes ") + (g == GCreative ? "creative mode" : "unlimited licenses") + (on ? " to " : " from ") + name);
		case ALicenseBonus:
			if( t != null ) licenseBonus(s, t, arg) else offlineBonus(s, uid, name, arg);
		default:
			return;
		}
		applyFiles();
		for( o in sessions ) if( o.state == SPlay && o.isManager() ) o.send(serverInfo());
		s.send(SNotice("mp.admin.done", []));
	}

	/** licencias de mas de un jugador desconectado: en su partida guardada (como licenseBonus) */
	function offlineBonus( s : Session, uid : String, name : String, arg : String ) {
		var n = Std.parseInt(arg);
		if( n == null ) return;
		n = Licenses.clampBonus(n);
		var p = db.getPlayer(uid);
		var info : SaveData.SaveInfo = null;
		if( p != null && p.record != "" ) try info = SaveData.parse(haxe.Json.parse(p.record), uid) catch( e : Dynamic ) info = null;
		if( info == null || info.uni == null ) {
			s.send(SNotice("mp.bonus.nogame", [name]));
			return;
		}
		var before = Licenses.bonus(info.uni);
		if( n == before ) return;
		info.uni.licenseBonus = n == 0 ? null : n;
		db.begin();
		db.setRecord(uid, haxe.Json.stringify(info));
		db.commit();
		files.log(s.display + " sets the license bonus of " + name + " to " + n + " (was " + before + ", offline)");
	}

	/** Administracion: jugadores de Gestion de derechos sin busqueda (los ultimos que han entrado) */
	static inline var ADMIN_RECENT = 20;

	/** Administracion: una lista pedida (CAdminQuery). arg: "clave=valor" separados por |, los valores escapados (AdminArgs) */
	function adminQuery( s : Session, q : Int, arg : String ) {
		if( !s.isManager() ) {
			s.send(SNotice("mp.admin.denied", []));
			return;
		}
		var f = AdminArgs.parse(arg);
		inline function get( k : String ) return f.exists(k) ? f.get(k) : "";
		switch( (q : AdminQuery) ) {
		case QPlayers:
			s.send(adminPlayers(get("f"), StringTools.trim(get("s"))));
		case QStats:
			// el tiempo de juego: el de los conectados en memoria, el de los demas en su partida guardada
			var play = new Map<String, Float>();
			var online = new Map<String, Session>();
			for( o in sessions ) if( o.state == SPlay && o.record != null ) online.set(o.uid, o);
			var re = ~/"playSeconds":\s*([0-9.eE+-]+)/;
			for( p in db.playerInfos() ) {
				var o = online.get(p.uid);
				if( o != null ) play.set(p.uid, o.record.playSeconds);
				else {
					var row = db.getPlayer(p.uid);
					if( row != null && re.match(row.record) ) {
						var v = Std.parseFloat(re.matched(1));
						if( !Math.isNaN(v) ) play.set(p.uid, v);
					}
				}
			}
			s.send(SAdminStats(stats.report(playersOnline(), play)));
		case QHistory:
			var d = Std.parseInt(get("d"));
			var h = stats.history(get("a"), get("b"), d == null ? 0 : d, get("p"));
			s.send(SAdminHistory(h.total, h.list));
		case QChat:
			// los privados, solo los administradores
			var isPrivate = get("c") == "v";
			if( isPrivate && s.role != Owner ) {
				s.send(SNotice("mp.admin.adminonly", []));
				return;
			}
			var h = chatLog.query(isPrivate, get("p"), get("s"), get("o") == "p");
			s.send(SAdminChat(h.total, h.list));
		case QCheats:
			var c = get("c");
			var h = cheatLog.query(get("p"), CheatChecks.ALL.indexOf(c) >= 0 ? c : "", get("o"));
			s.send(SAdminCheats(h.total, h.list));
		}
	}

	/**
	 * Administracion, Gestion de derechos: los jugadores que han entrado alguna vez, del ultimo que entro (los conectados primero);
	 * filter "t" = equipo (administradores y moderadores), "b" = prohibidos. Con search, los que lo tienen en el nombre (los que
	 * empiezan por el antes)
	 */
	function adminPlayers( filter : String, search : String ) : ServerMsg {
		var who = ServerStats.fold(search);
		var online = new Map<String, Session>();
		for( o in sessions ) if( o.state == SPlay ) online.set(o.uid, o);
		var rows = [];
		for( p in db.playerInfos() ) {
			var name = p.display == null ? "?" : p.display;
			var o = online.get(p.uid);
			var role : Int = o != null ? (o.role : Int) : p.uid == files.ownerUid || stats.wasOperator(p.uid) ? (Owner : Int)
				: files.managers.exists(p.uid) ? (Manager : Int) : (Player : Int);
			var banned = files.banned.exists(p.uid);
			if( (filter == "t" && role == (Player : Int)) || (filter == "b" && !banned) ) continue;
			var fn = ServerStats.fold(name);
			if( who != "" && fn.indexOf(who) < 0 ) continue;
			rows.push({ uid : p.uid, name : name, last : p.last, o : o, role : role, banned : banned, first : who != "" && StringTools.startsWith(fn, who) });
		}
		rows.sort(function(a, b) {
			if( a.first != b.first ) return a.first ? -1 : 1;
			if( (a.o != null) != (b.o != null) ) return a.o != null ? -1 : 1;
			return a.last < b.last ? 1 : a.last > b.last ? -1 : 0;
		});
		var max = who == "" && filter != "t" && filter != "b" ? ADMIN_RECENT : Msg.ADMIN_PLAYERS;
		var reBonus = ~/"licenseBonus":\s*([0-9]+)/;
		var list = [for( r in rows.slice(0, max) ) {
			var bonus = 0;
			if( r.o != null ) bonus = r.o.record == null ? 0 : Licenses.bonus(r.o.record.uni);
			else {
				var row = db.getPlayer(r.uid);
				if( row != null && reBonus.match(row.record) ) bonus = Licenses.clampBonus(Std.parseInt(reBonus.matched(1)));
			}
			var grants = r.o != null ? r.o.grants : r.role == (Owner : Int) && stats.wasOperator(r.uid) ? Grant.ALL : grantsOf(r.uid);
			({ uid : r.uid, name : SafeText.cut(r.name, Msg.NAME_MAX + 8), role : r.role, grants : grants, bonus : bonus, banned : r.banned,
				online : r.o != null, last : r.last } : NetAdminPlayer);
		}];
		return SAdminPlayers(rows.length, list);
	}

	/** gestionnaires.txt, bannis.txt o droits.txt han cambiado: papeles y derechos al dia (sin el creativo, a supervivencia) y fuera los prohibidos */
	function applyFiles() {
		for( o in sessions ) {
			if( o.state != SPlay ) continue;
			if( files.banned.exists(o.uid) && o.uid != files.ownerUid && !isOperator(o) ) {
				drop(o, RBanned, "");
				continue;
			}
			var r = roleOf(o);
			var g = grantsFor(o);
			if( r != o.role || g != o.grants ) {
				var roleChanged = r != o.role, wasManager = o.isManager();
				o.role = r;
				o.grants = g;
				if( !o.has(GCreative) && o.creative ) {
					o.creative = false;
					saveMode(o);
					o.send(SMode(false));
				}
				// invisible: solo un administrador en creativo
				if( o.hidden && !(o.role == Owner && o.creative) ) setHidden(o, false);
				// su papel lo ven todos; sus derechos, solo el y los gestionnaires (netPlayer)
				for( v in sessions ) if( v.state == SPlay && (roleChanged || seesRights(v, o)) ) v.send(SUserJoin(netPlayer(o, v)));
				// pasa a gestionnaire o deja de serlo: su lista entera otra vez, con o sin los derechos de los demas
				if( wasManager != o.isManager() ) o.send(SPlayers([for( x in sessions ) if( x.state == SPlay ) netPlayer(x, o)]));
				// en un planeta al que fue con Rejoindre: sus derechos alli con el papel nuevo
				if( roleChanged ) worlds.roleChanged(o);
			}
		}
	}

	// ---------------------------------------------------------------- salidas

	function refuse( s : Session, r : RefuseReason, detail : String ) {
		s.send(SRefuse(r, detail));
		files.logConnection("connection " + s.id + " refused (" + reasonName(r) + ")" + (detail == "" ? "" : " " + detail), s.ip);
		close(s);
	}

	/** echa a un jugador (o corta una conexion a medias) avisandole */
	function drop( s : Session, r : RefuseReason, detail : String ) {
		if( s.state == SClosed ) return;
		if( s.state == SPlay ) s.send(SKicked(r, detail));
		else s.send(SRefuse(r, detail));
		leave(s, "closed (" + reasonName(r) + ")" + (detail == "" ? "" : " " + detail));
	}

	/**
	 * s no ha hecho nada durante el tiempo de la opcion (ServerIdle): sale guardado como en cualquier salida (leave), con RIdle y los
	 * segundos (su juego lo dice: Desconectado por inactividad)
	 */
	function kickIdle( s : Session ) {
		var secs = Std.int(idle.limit());
		files.log(s.display + " kicked: idle for " + (secs % 60 == 0 ? Std.int(secs / 60) + " min" : secs + " s"));
		drop(s, RIdle, "" + secs);
	}

	/** el motivo de un rechazo o una expulsion, para el registro */
	static function reasonName( r : RefuseReason ) : String {
		return switch( r ) {
		case RVersion: "version";
		case RBanned: "banned";
		case RPassword: "password";
		case RFull: "full";
		case RBadLogin: "bad login";
		case RKicked: "kicked";
		case RReplaced: "replaced";
		case RServerStop: "server stopped";
		case RFlood: "flood";
		case RProtocol: "protocol";
		case RHostIdentity: "host identity";
		case RIdle: "idle";
		default: "" + (r : Int);
		}
	}

	function leave( s : Session, why : String ) {
		if( s.state == SClosed ) return;
		var wasPlaying = s.state == SPlay;
		// la ultima partida que mando y esperaba su turno (al salir guarda y se despide enseguida): no se pierde
		var d = s.pendingRecord;
		s.pendingRecord = null;
		if( wasPlaying && d != null ) try worlds.handle(s, CSaveRecord(d)) catch( e : Dynamic ) {
			db.rollback();
			error(who(s) + " (last CSaveRecord)", e);
		}
		if( wasPlaying ) worlds.onLeave(s);
		close(s);
		if( wasPlaying ) {
			files.log(s.display + " leaves (" + why + ")");
			files.chat("--- " + s.display + " (" + s.uid + ") leaves");
			for( o in sessions ) if( o.state == SPlay ) o.send(SUserLeave(s.id));
		}
	}

	function close( s : Session ) {
		s.state = SClosed;
		sessions.remove(s);
		// parando: se cierra despues de mandar lo que le queda (stop)
		if( closing != null ) closing.push(s);
		else s.channel.close("closed by the server");
	}

	/** al parar (stop): las conexiones ya fuera cuyo aviso (RServerStop) aun se esta mandando */
	var closing : Array<Session> = null;


	// ---------------------------------------------------------------- consola del servidor dedicado (ServerMain)

	/** kick, ban, unban, op, deop, creative, nocreative, licenses, nolicenses sobre el jugador de ese pseudo (conectado o no, salvo
	    kick); lo que ha pasado */
	public function consoleAdmin( cmd : String, pseudo : String ) : String {
		if( pseudo == "" ) return "missing nickname";
		var t : Session = null;
		for( o in sessions ) if( o.state == SPlay && o.display.toLowerCase() == pseudo.toLowerCase() ) t = o;
		var uid = t != null ? t.uid : db.uidOfDisplay(pseudo);
		if( uid == null ) return "nobody with the nickname " + pseudo;
		if( uid == files.ownerUid ) return "the owner can only be changed in gestionnaires.txt";
		if( t != null && isOperator(t) ) return "an operator can only be changed in GALAXY55_OPERATORS";
		var name = t != null ? t.display : pseudo;
		switch( cmd ) {
		case "kick":
			if( t == null ) return name + " is not online";
			files.log("the console kicks " + name);
			drop(t, RKicked, "");
		case "ban":
			files.setBanned(uid, true);
			files.log("the console bans " + name);
			if( t != null ) drop(t, RBanned, "");
		case "unban":
			files.setBanned(uid, false);
			files.log("the console unbans " + name);
		case "op":
			files.setManager(uid, true);
			files.log("the console makes " + name + " a manager");
		case "deop":
			files.setManager(uid, false);
			files.log("the console demotes " + name);
		case "creative", "nocreative", "licenses", "nolicenses":
			var g : Grant = cmd.indexOf("creative") >= 0 ? GCreative : GLicenses;
			var on = !StringTools.startsWith(cmd, "no");
			files.setGrant(uid, g, on);
			files.log("the console " + (on ? "gives " : "takes ") + (g == GCreative ? "creative mode" : "unlimited licenses") + (on ? " to " : " from ") + name);
		default:
			return "unknown command";
		}
		applyFiles();
		for( o in sessions ) if( o.state == SPlay && o.isManager() ) o.send(serverInfo());
		return "done";
	}

	/**
	 * La bienvenida de un jugador nuevo en el servidor (anadido del port, ServerWorlds.welcomeNew: una vez, al acabar o pasar el
	 * tutorial, o al empezar sin el): una linea del chat para todos los conectados, el tambien (STalk del canal CServer,
	 * Msg.TALK_WELCOME), que cada uno esconde con las conexiones (Opciones > Chat). Nada para el jugador del anfitrion (su partida
	 * en su propio servidor), un administrador invisible (no se le anuncia, pero el ve las de los demas) ni si un administrador ha
	 * quitado las lineas de conexion (regla del chat ChatRules.JOINS)
	 */
	public function welcome( s : Session ) {
		if( s.local || s.hidden || chatLog.rule(ChatRules.JOINS) == 0 ) return;
		files.chat("--- " + s.display + " (" + s.uid + ") is welcomed");
		for( o in sessions ) if( o.state == SPlay ) o.send(STalk(s.id, s.display, CServer, Msg.TALK_WELCOME));
	}

	/**
	 * Una anomalia muy rara en la que nadie habia entrado (RareFind, ServerWorlds.moved): una linea dorada del chat para todos los
	 * conectados, el tambien (STalk del canal CServer), con una de sus frases al azar, la misma para todos; sin espera entre dos.
	 * Un administrador invisible no descubre nada: lo es solo en creativo, que no cuenta
	 */
	public function rareFind( s : Session, id : String ) {
		var msg = RareFind.talk(id, Std.random(RareFind.LINES));
		files.chat("--- " + s.display + " (" + s.uid + ") discovers " + id);
		for( o in sessions ) if( o.state == SPlay ) o.send(STalk(s.id, s.display, CServer, msg));
	}

	/** un mensaje del servidor a todos (canal del mundo), apuntado en chat.log */
	public function consoleSay( text : String ) {
		text = clean(text);
		if( text == "" ) return;
		files.chat("[server] " + text);
		for( o in sessions ) if( o.state == SPlay ) o.send(STalk(-1, "[Server]", CWorld, text));
	}
	// ---------------------------------------------------------------- red local

	/** responde a las sondas "G55?" de los clientes que buscan partidas en la red local */
	function pumpUdp() {
		#if !(nodejs || web)
		var now = MonoClock.now();
		for( u in udps ) for( _ in 0...16 ) {
			var n = -1;
			try n = u.readFrom(udpBuf, 0, udpBuf.length, udpFrom) catch( e : Dynamic ) n = -1;
			if( n < 0 ) break;
			if( n != 4 || udpBuf.getString(0, 4) != "G55?" ) continue;
			if( !udpAllowed(now) ) continue;
			// el puerto de verdad (TCP), aunque la sonda haya llegado por el de siempre
			var info = haxe.Json.stringify({ name : files.options.name, version : GameVersion.VERSION, content : GameVersion.contentHash(),
				players : playersOnline(), port : port, password : files.hasPassword() });
			var b = Bytes.ofString("G55!" + info);
			try u.sendTo(b, 0, b.length, udpFrom) catch( e : Dynamic ) {}
		}
		#end
	}

	/**
	 * La respuesta (~150 bytes) a una sonda de 4 (cambio del port): a la red local y a este PC siempre; a una direccion de fuera (el
	 * estado de un servidor guardado en la lista de un jugador, ServerProbe) una vez cada 2 s por IP y unas pocas por segundo en
	 * total. La direccion de origen de UDP se puede falsear: sin esto, el servidor multiplicaba ~37 veces lo que otro mandara
	 * hacia una victima
	 */
	#if !(nodejs || web)
	function udpAllowed( now : Float ) : Bool {
		var ip = try udpFrom.getHost().toString() catch( e : Dynamic ) "";
		if( lanAddress(ip) ) return true;
		var last = udpLast.get(ip);
		if( last != null && now - last < 2 ) return false;
		if( !udpRate.take() ) return false;
		if( ++udpIps > 4096 ) {
			udpLast = new Map();
			udpIps = 1;
		}
		udpLast.set(ip, now);
		return true;
	}
	#end

	/** direccion IPv4 de la red local, de este PC o de enlace local */
	static function lanAddress( ip : String ) : Bool {
		var p = ip.split(".");
		if( p.length != 4 ) return false;
		var a = Std.parseInt(p[0]), b = Std.parseInt(p[1]);
		if( a == null || b == null ) return false;
		return a == 10 || a == 127 || (a == 172 && b >= 16 && b < 32) || (a == 192 && b == 168) || (a == 169 && b == 254);
	}
}

#if web
/** navegador: el GameServer se compila (lo nombra MultiSession) pero no escucha nunca */
private class NoListener {
	public function accept() : Null<WsTransport> return null;
	public function close() {}
}
#end
