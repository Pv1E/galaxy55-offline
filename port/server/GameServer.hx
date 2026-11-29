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
	public var lastSeen = haxe.Timer.stamp();
	public var chatRate = new TokenBucket(2, 5);
	public var msgRate = new TokenBucket(60, 120);
	public var floodStrikes = 0;
	/** donde esta (clave de planeta, "" en el espacio) */
	public var where = "";
	/** su partida en este servidor (null hasta CNewGame si es nuevo) */
	public var record : SaveData.SaveInfo;
	/** el planeta donde esta (null en el espacio) */
	public var instance : PlanetInstance;
	/** su ultima posicion (CState) */
	public var pos : NetState;
	/** derechos en el planeta donde esta (Rights) */
	public var rights = 0;
	/** ultima peticion de objetos ya hecha (SInventory.ack) */
	public var ack = 0;
	/** cantina que tiene abierta ("x,y,z" del planeta donde esta) */
	public var chest : String;
	/** su nave (ServerShip), mientras esta conectado; y donde esta en el planeta en el que juega (CShipOffset) */
	public var ship : ServerShip;
	public var shipDX = 0;
	public var shipDY = 0;

	public function new( id : Int, t : Transport ) {
		this.id = id;
		channel = new Channel(t);
	}

	public function send( m : ServerMsg ) channel.send(Msg.encodeServer(m));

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
	var listener : sys.net.Socket;
	var upnp : Upnp;
	var upnpNotice : ServerMsg;
	/** escucha en la red (false: solo el juego del anfitrion, una partida guardada jugada sin red) */
	public var listening(get, never) : Bool;
	inline function get_listening() return listener != null;
	var udps = new Array<sys.net.UdpSocket>();
	var sessions = new Array<Session>();
	var nextId = 1;
	var udpBuf = Bytes.alloc(64);
	var udpFrom = new sys.net.Address();
	/** puerto TCP abierto (0 = solo conexiones en memoria) */
	public var port(default, null) = 0;
	public var stopped(default, null) = false;
	public var worlds(default, null) : ServerWorlds;
	/** la partida solo del anfitrion al crear la partida desde ella (MultiSession.host): la del propietario la primera vez */
	public var hostSave : SaveData.SaveInfo;
	/**
	 * partida solo de aventura compartida (MultiSession.host): se juega como en solo, sin creativo ni licencias sin limite para
	 * nadie, el anfitrion tampoco (grantsOf). Una partida creativa compartida y el servidor dedicado: los derechos de droits.txt
	 */
	public var adventureWorld = false;
	/** kubes del editor que manda a los jugadores (loadKubes) */
	public var kubes(default, null) : ServerKubes;
	var dir : String;

	/** los .kube de kubesDir pasan a ser los del servidor (el anfitrion: su carpeta; el dedicado: <datos>/kubes) */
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

	public function new( dir : String ) {
		SecureRandom.init(dir);
		files = new ServerFiles(dir);
		db = new ServerDb(dir + "/monde.sqlite");
		files.names = db.displayOf;
		keys = files.serverKeys();
		fingerprint = Handshake.fingerprint(keys.pk);
		worlds = new ServerWorlds(this, db);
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

	/** abrir el puerto en el router (UPnP), en un hilo: el resultado lo recoge pump */
	function openUpnp() {
		if( !files.options.upnp ) return;
		upnp = new Upnp();
		upnp.start(port, files.options.name);
	}

	function closeUpnp() {
		if( upnp != null ) upnp.close();
		upnp = null;
	}

	/**
	 * Descubrimiento en la red local: contesta a "G55?" en su puerto y, si es otro, tambien en el de siempre, que es donde
	 * buscan los juegos (la respuesta lleva el puerto de verdad). Si el de siempre lo tiene otro servidor de este PC, solo el suyo.
	 */
	function openLan() {
		if( !files.options.lanVisible || listener == null ) return;
		for( p in (port == DEFAULT_PORT ? [port] : [port, DEFAULT_PORT]) ) {
			try {
				var u = new sys.net.UdpSocket();
				u.bind(new sys.net.Host(listenHost), p);
				u.setBlocking(false);
				udps.push(u);
			} catch( e : Dynamic ) files.log("LAN discovery unavailable on port " + p + ": " + e);
		}
	}

	function closeLan() {
		for( u in udps ) try u.close() catch( e : Dynamic ) {}
		udps = [];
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
		sessions.push(s);
		return s;
	}

	public function sessionById( id : Int ) : Session {
		for( o in sessions ) if( o.id == id && o.state == SPlay ) return o;
		return null;
	}

	/** las sesiones dentro del juego */
	public function playing() : Array<Session> return [for( o in sessions ) if( o.state == SPlay ) o];

	public function playersOnline() : Int {
		var n = 0;
		for( s in sessions ) if( s.state == SPlay ) n++;
		return n;
	}

	// ---------------------------------------------------------------- bucle

	public function pump( dt : Float ) {
		if( upnp != null ) {
			var r = upnp.poll();
			if( r != null ) {
				files.log(r.ok ? "UPnP: opened on " + r.external + ":" + port : "UPnP: " + r.error + " (local IP " + r.local + ")");
				upnpNotice = r.ok ? SNotice("mp.upnp.ok", [(r.external != "" ? r.external : "?") + ":" + port]) : SNotice("mp.upnp.fail", [port + " → " + r.local]);
			}
		}
		// el resultado de UPnP, al propietario en cuanto esta (aviso, y la ayuda para abrirlo a mano si no se pudo)
		if( upnpNotice != null ) for( o in sessions ) if( o.state == SPlay && o.role == Owner ) {
			o.send(upnpNotice);
			upnpNotice = null;
			break;
		}
		if( stopped ) return;
		if( listener != null ) {
			while( true ) {
				var c : sys.net.Socket = null;
				try c = listener.accept() catch( e : Dynamic ) c = null;
				if( c == null ) break;
				var s = addSession(new TcpTransport(c));
				files.log("connection " + s.id + " from " + s.channel.transport.peerName());
			}
		}
		pumpUdp();
		var now = haxe.Timer.stamp();
		for( s in sessions.copy() ) {
			var n = 0;
			while( s.state != SClosed && n++ < 200 ) {
				var b = s.channel.receive();
				if( b == null ) break;
				s.lastSeen = now;
				var m : ClientMsg;
				try m = Msg.decodeClient(b) catch( e : NetReader.NetError ) {
					drop(s, RProtocol, e.msg);
					break;
				} catch( e : Dynamic ) {
					drop(s, RProtocol, Std.string(e));
					break;
				}
				if( !s.msgRate.take() ) {
					if( ++s.floodStrikes > 50 ) drop(s, RFlood, "too many messages");
					continue;
				}
				handle(s, m);
			}
			if( s.state != SClosed && now - s.lastSeen > TIMEOUT ) drop(s, RProtocol, "timed out");
			if( s.state != SClosed && s.channel.transport.closed ) leave(s, s.channel.transport.closeReason);
			s.channel.flush();
		}
		worlds.pump(dt, genBudgetMs);
		if( files.poll(dt) ) applyFiles();
	}

	/** el anfitrion o el servidor dedicado se paran: avisa y cierra todo */
	public function stop() {
		closeUpnp();
		if( stopped ) return;
		for( s in sessions.copy() ) if( s.state != SClosed ) drop(s, RServerStop, "");
		for( s in sessions ) s.channel.flush();
		if( listener != null ) try listener.close() catch( e : Dynamic ) {}
		closeLan();
		worlds.close();
		db.close();
		stopped = true;
		files.log("server stopped");
	}

	// ---------------------------------------------------------------- mensajes

	function handle( s : Session, m : ClientMsg ) {
		switch( [s.state, m] ) {
		case [SHello, CHello(proto, version, content, eph)]:
			if( proto != Msg.PROTOCOL || version != GameVersion.VERSION || content != GameVersion.contentHash() ) {
				s.send(SRefuse(RVersion, GameVersion.VERSION));
				files.log("connection " + s.id + " refused: version " + version + " (protocol " + proto + ", content " + content + ")");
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
		case [SPlay, CTalk(chan, to, msg)]:
			talk(s, chan, to, msg);
		case [SPlay, CAdmin(op, target, arg)]:
			admin(s, op, target, arg);
		case [SPlay, CSetMode(creative)]:
			if( !s.has(GCreative) ) return;
			s.creative = creative;
			saveMode(s);
			s.send(SMode(creative));
			files.log(s.display + " switches to " + (creative ? "creative" : "survival"));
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
		var uid = db.findIdentity("ed25519", key);
		if( uid != null && files.banned.exists(uid) ) {
			refuse(s, RBanned, "");
			return;
		}
		if( !files.checkPassword(password) ) {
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
			db.addIdentity("ed25519", key, uid);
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
		if( files.ownerUid == null ) {
			files.setOwner(uid);
			owner = true;
			files.log(s.display + " (" + uid + ") is the server owner (first player)");
		}
		s.role = uid == files.ownerUid ? Owner : (files.managers.exists(uid) ? Manager : Player);
		s.grants = grantsOf(uid);
		// la partida solo del anfitrion (Crear desde una partida guardada): la primera vez pasa a ser la suya en este servidor. Antes
		// del modo: el de una partida creativa jugada en supervivencia sigue asi
		if( hostSave != null && uid == files.ownerUid ) {
			var r = db.getPlayer(uid);
			if( r == null || r.record == "" ) worlds.importHost(s, hostSave);
			hostSave = null;
		}
		s.creative = loadMode(s, owner);
		s.state = SPlay;
		// "primera vez" = sin partida en este servidor: el cliente pregunta lo del tutorial y manda CNewGame
		var row = db.getPlayer(uid);
		var needGame = s.record == null && (row == null || row.record == "");
		s.send(SWelcome(s.id, s.display, s.role, s.creative, Sys.time(), needGame));
		// los kubes del servidor antes que la partida: el mundo y la paleta los necesitan
		kubes.send(s);
		s.send(SPlayers([for( o in sessions ) if( o.state == SPlay ) netPlayer(o, s)]));
		for( o in sessions ) if( o != s && o.state == SPlay ) o.send(SUserJoin(netPlayer(s, o)));
		files.log(s.display + " joins (" + uid + ", connection " + s.id + ", " + s.channel.transport.peerName() + ")" + (first ? " for the first time" : ""));
		files.chat("--- " + s.display + " (" + uid + ") joins");
		if( !needGame ) worlds.onLogin(s);
		if( s.isManager() ) s.send(serverInfo());
	}

	function netPlayer( p : Session, viewer : Session ) : NetPlayer {
		return { id : p.id, name : p.display, role : p.role, grants : p.grants, place : placeFor(p, viewer) };
	}

	/**
	 * Lo que ve viewer de donde esta p (lista de jugadores): "" en el espacio o en la nodriza (el cliente pone "Espacio"), "?" en un
	 * planeta al que viewer no puede ir (o una cometa), y si puede, "pseudo del propietario|planeta". Nunca la clave interna del
	 * planeta: lleva el uid del propietario, que no se ensena a nadie.
	 */
	function placeFor( p : Session, viewer : Session ) : String {
		var inst = p.instance;
		if( inst == null ) return "";
		if( p != viewer && worlds.rightsFor(viewer.uid, inst.row) & REnter == 0 ) return "?";
		return db.displayOf(inst.row.owner) + "|" + inst.row.pid;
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

	/** derechos (Grant) del jugador uid: el propietario todos, los demas los de droits.txt; en una partida de aventura compartida, ninguno */
	public function grantsOf( uid : String ) : Int {
		if( adventureWorld ) return 0;
		if( uid == files.ownerUid ) return Grant.ALL;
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
			for( o in sessions ) if( o.state == SPlay ) o.send(STalk(s.id, s.display, chan, msg));
		case CPlanet:
			files.chat("[planete " + (s.where == "" ? "espace" : s.where) + "] " + s.display + " (" + s.uid + "): " + msg);
			for( o in sessions ) if( o.state == SPlay && o.where == s.where ) o.send(STalk(s.id, s.display, chan, msg));
		case CPrivate:
			var t = byId(to);
			if( t == null ) {
				s.send(SNotice("mp.chat.nobody", []));
				return;
			}
			files.chat("[private " + s.display + " (" + s.uid + ") -> " + t.display + " (" + t.uid + ")] " + msg);
			t.send(STalk(s.id, s.display, chan, msg));
			if( t != s ) s.send(STalk(s.id, s.display, chan, msg));
		default:
		}
	}

	/** SServerInfo: lo que ven los gestionnaires de las opciones del servidor */
	public function serverInfo() : ServerMsg {
		var o = files.options;
		return SServerInfo(o.name, o.lanVisible, o.deathDrop, files.hasPassword());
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
		var t = byId(target);
		switch( (op : AdminOp) ) {
		case APromote, ADemote, AKick, ABan:
			if( t == null ) return;
			if( t.role == Owner ) {
				s.send(SNotice("mp.admin.owner", []));
				return;
			}
			switch( (op : AdminOp) ) {
			case APromote:
				files.setManager(t.uid, true);
				files.log(s.display + " makes " + t.display + " a manager");
			case ADemote:
				files.setManager(t.uid, false);
				files.log(s.display + " demotes " + t.display);
			case AKick:
				files.log(s.display + " kicks " + t.display);
				drop(t, RKicked, s.display);
			case ABan:
				files.setBanned(t.uid, true);
				files.log(s.display + " bans " + t.display);
				drop(t, RBanned, s.display);
			default:
			}
			applyFiles();
		case ACreative, ALicenses:
			if( t == null ) return;
			if( t.role == Owner ) {
				s.send(SNotice("mp.admin.owner", []));
				return;
			}
			var g : Grant = (op : AdminOp) == ACreative ? GCreative : GLicenses;
			// solo quien ya lo tiene lo da o lo quita (en una partida de aventura compartida, nadie)
			if( !s.has(g) ) {
				s.send(SNotice("mp.admin.nogrant", []));
				return;
			}
			var on = arg == "1";
			files.setGrant(t.uid, g, on);
			files.log(s.display + (on ? " gives " : " takes ") + (g == GCreative ? "creative mode" : "unlimited licenses") + (on ? " to " : " from ") + t.display);
			applyFiles();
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

	/** gestionnaires.txt, bannis.txt o droits.txt han cambiado: papeles y derechos al dia (sin el creativo, a supervivencia) y fuera los prohibidos */
	function applyFiles() {
		for( o in sessions ) {
			if( o.state != SPlay ) continue;
			if( files.banned.exists(o.uid) && o.uid != files.ownerUid ) {
				drop(o, RBanned, "");
				continue;
			}
			var r : Role = o.uid == files.ownerUid ? Owner : (files.managers.exists(o.uid) ? Manager : Player);
			var g = grantsOf(o.uid);
			if( r != o.role || g != o.grants ) {
				o.role = r;
				o.grants = g;
				if( !o.has(GCreative) && o.creative ) {
					o.creative = false;
					saveMode(o);
					o.send(SMode(false));
				}
				for( v in sessions ) if( v.state == SPlay ) v.send(SUserJoin(netPlayer(o, v)));
			}
		}
	}

	// ---------------------------------------------------------------- salidas

	function refuse( s : Session, r : RefuseReason, detail : String ) {
		s.send(SRefuse(r, detail));
		files.log("connection " + s.id + " refused (" + reasonName(r) + ")" + (detail == "" ? "" : " " + detail));
		close(s);
	}

	/** echa a un jugador (o corta una conexion a medias) avisandole */
	function drop( s : Session, r : RefuseReason, detail : String ) {
		if( s.state == SClosed ) return;
		if( s.state == SPlay ) s.send(SKicked(r, detail));
		else s.send(SRefuse(r, detail));
		leave(s, "closed (" + reasonName(r) + ")" + (detail == "" ? "" : " " + detail));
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
		default: "" + (r : Int);
		}
	}

	function leave( s : Session, why : String ) {
		if( s.state == SClosed ) return;
		var wasPlaying = s.state == SPlay;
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
		s.channel.close("closed by the server");
		sessions.remove(s);
	}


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
		for( u in udps ) for( _ in 0...16 ) {
			var n = -1;
			try n = u.readFrom(udpBuf, 0, udpBuf.length, udpFrom) catch( e : Dynamic ) n = -1;
			if( n < 0 ) break;
			if( n != 4 || udpBuf.getString(0, 4) != "G55?" ) continue;
			// el puerto de verdad (TCP), aunque la sonda haya llegado por el de siempre
			var info = haxe.Json.stringify({ name : files.options.name, version : GameVersion.VERSION, content : GameVersion.contentHash(),
				players : playersOnline(), port : port, password : files.hasPassword() });
			var b = Bytes.ofString("G55!" + info);
			try u.sendTo(b, 0, b.length, udpFrom) catch( e : Dynamic ) {}
		}
	}
}
