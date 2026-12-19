import Msg;
import NetClient.NetEvent;

/**
 * Partida multijugador en curso en el juego (anadido del port): el cliente (NetClient) y, si este juego hospeda, su servidor
 * (GameServer, en el mismo hilo, con el jugador del anfitrion conectado en memoria). GalaxyApp la bombea en cada fotograma, en
 * todos los estados: el mundo de los demas no se para nunca.
 */
class MultiSession {

	public var server(default, null) : GameServer;
	public var client(default, null) : NetClient;
	public var players = new Map<Int, NetPlayer>();
	/** los ultimos CHAT_MAX mensajes del chat (antes crecian sin limite en una sesion larga); chatBase: los ya quitados del
	    principio, para que la cuenta de los mostrados (GalaxyApp.chatShown) siga contando desde el primero; at: cuando llego
	    (Date, para la hora que sale en el chat) */
	public var chat = new Array<{ from : Int, name : String, chan : Int, msg : String, at : Float, ?role : Int, ?to : String, ?toRole : Int }>();
	/** from de un mensaje de antes (SChatReplay): sin sesion; lleva el papel del que habla (role) y, en un privado, a quien va */
	public static inline var REPLAY = -2;
	/** las reglas del chat del servidor (SChatRules: ChatRules) */
	public var chatRules : Array<NetStat> = [];
	public var chatBase(default, null) = 0;
	static inline var CHAT_MAX = 200;
	public var myId(default, null) = -1;
	public var myName(default, null) = "";
	public var role(default, null) : Role = Player;
	/** mis derechos en el servidor (Grant: creativo, licencias sin limite), los de mi fila de la lista de jugadores */
	public var grants(default, null) = 0;
	public var creative(default, null) = false;
	public var firstTime(default, null) = false;
	public var serverName(default, null) = "";
	public var fingerprint(default, null) : String;
	/** por que se acabo (null mientras dura): clave de Lang "mp.refuse.*" o texto */
	public var ended(default, null) : String;
	public var endReason(default, null) : Null<RefuseReason>;
	/** lo que el servidor dice con el motivo (SKicked): con RIdle, los segundos sin hacer nada (ServerIdle) */
	public var endDetail(default, null) = "";
	/** la cerro este juego (close: Cancelar, Menu principal, salir) antes de que se acabara sola; si no (servidor apagado, firma
	    invalida, red cortada, anfitrion caido) GalaxyApp.endMulti avisa con "mp.closed" */
	public var closedHere(default, null) = false;
	/** avisos para la pantalla (claves de Lang y sus valores) */
	public var notices = new Array<{ key : String, args : Array<String> }>();
	/** kubes del editor del servidor (SKubeDef), por su numero */
	public var kubes = new Array<KubeCore.NetKube>();
	/** lo ultimo dicho al servidor con CWhere (GalaxyApp.mpWhere): en una conexion nueva, nada */
	public var whereSent : ClientPlace = WNone;
	/**
	 * el ultimo paso del tutorial dicho al servidor con CTuto (GalaxyApp.mpTuto), -1 si aun ninguno (una conexion nueva dice el de su
	 * partida una vez) y de nuevo -1 sin tutorial; y cuando (haxe.Timer.stamp). Entre dos CTuto pasan TUTO_EVERY s como poco: el
	 * servidor ignora los de mas (Session.tutoRate), y el paso que cuenta es siempre el ultimo, que se dice al cabo de ese tiempo
	 */
	public var tutoSent = -1;
	public var tutoAt = -1e9;
	public static inline var TUTO_EVERY = 0.3;
	/** lo ultimo que ha mandado el servidor de cada cantina de tu nave en esta conexion (NetChest, clave "x,y,z" con z + SHIP_Z):
	    la ventana en espera la ensena mientras llega su SChest, a bordo y en la nodriza */
	public var shipChests = new Map<String, Protocol.BlockInventory>();
	/**
	 * el mapa de estrellas dicho al servidor con CMap (GalaxyApp.mpMap): lo ultimo mandado ("" en una conexion nueva: lo dice una vez al
	 * abrir el mapa), cuando (haxe.Timer.stamp) y si la nave iba en marcha (al pararse lo dice ya). Mientras cambia, uno cada MAP_EVERY s
	 * como mucho: el servidor ignora los de mas de unos pocos por segundo (ServerMap)
	 */
	public var mapSent = "";
	public var mapAt = -1e9;
	public var mapMoving = false;
	public static inline var MAP_EVERY = 5.;
	/** el sitio dentro de la nave nodriza llegando del mapa dicho con CMap (GalaxyApp.mpMother): el ultimo mandado y cuando, como mapSent */
	public var motherSent = "";
	public var motherAt = -1e9;
	/**
	 * la vida dicha al servidor con CLife (GalaxyApp.mpLife): la ultima mandada (-1 en una conexion nueva: la dice una vez en el planeta) y
	 * cuando. Una cada LIFE_EVERY s como mucho; la que cuenta es la ultima, que se dice al cabo de ese tiempo
	 */
	public var lifeSent = -1;
	public var lifeAt = -1e9;
	public static inline var LIFE_EVERY = 0.5;
	/** invisible para los demas (administrador en creativo): lo ultimo que ha dicho el servidor (SHidden) */
	public var hidden(default, null) = false;
	/** tu linea de entrada en el chat ya esta puesta (la primera lista de jugadores, SPlayers) */
	var joinSaid = false;
	/** opciones del servidor (solo a los gestionnaires, SServerInfo) */
	public var serverInfo : { name : String, lan : Bool, deathDrop : Bool, password : Bool, idle : Int, banned : Array<NetBanned> };
	/** Administracion: la ultima respuesta del servidor de Gestion de derechos, Estadisticas e Historial */
	public var adminPlayers : { total : Int, list : Array<NetAdminPlayer> };
	public var adminStats : Array<NetStat>;
	public var adminHistory : { total : Int, list : Array<NetFind> };
	/** Administracion, Chat: la ultima respuesta del servidor */
	public var adminChat : { total : Int, list : Array<NetChatLine> };
	/** Administracion, Antitrampas: la ultima respuesta del servidor */
	public var adminCheats : { total : Int, list : Array<NetCheat> };
	public var onMessage : ServerMsg -> Void;
	/** jugador nuevo en el servidor: empezar sin preguntar (false = sin tutorial; pruebas). null = la interfaz pregunta */
	public var autoNewGame : Null<Bool>;
	/** galaxias de otros con planetas abiertos para este jugador (SForeign: se anaden al mapa) */
	public var foreign : Array<NetForeign> = [];
	/** regalos que me esperan (SGifts), del mas viejo al mas nuevo; se recogen en el Stockage (ShipStorage) */
	public var gifts : Array<NetGift> = [];
	/** los recien llegados (no vistos en esta sesion): GalaxyApp los anuncia (giftNews) y vacia la lista */
	public var giftNews : Array<NetGift> = [];
	var giftSeen = new Map<Int, Bool>();

	/**
	 * el jugador ha tocado el teclado, el raton o la pantalla desde el ultimo CActive (GalaxyApp.noteInput); se dice al servidor
	 * (ServerIdle: los inactivos salen) como mucho una vez cada ACTIVE_EVERY s, y en el momento si llevaba ese tiempo sin hacerlo
	 */
	var inputSeen = false;
	var activeSent = -1e9;
	public static inline var ACTIVE_EVERY = 5.;

	/**
	 * Base de datos ESCorp: lo que el servidor no ve (CKub, ServerKub.message). Lo visto y lo mirado, en orden y como mucho KUB_RATE
	 * por segundo (el servidor ignora lo que pase de su limite); lo puesto y roto en el hangar, junto por ficha (kubHangar) y mandado
	 * cada KUB_FLUSH s y al salir del hangar (kubFlush, antes de CWhere: fuera del hangar ya no se toma)
	 */
	var kubQueue = new Array<{ op : Kubindex.KubOp, key : String }>();
	var kubHangar = new Map<String, Int>();
	var kubSent = 0.;
	var kubFlushed = 0.;
	static inline var KUB_RATE = 4;
	static inline var KUB_FLUSH = 10.;

	function new() {}

	/**
	 * la Base de datos de aqui ha cambiado (Kubindex.onOp); hangar: se juega en el hangar. Lo puesto y roto fuera del hangar lo
	 * cuenta el servidor
	 */
	public function kub( op : Kubindex.KubOp, key : String, hangar : Bool ) {
		if( !isPlaying() || key.length > Msg.KUB_KEY_MAX ) return;
		switch( op ) {
		case KPlaced, KBroke:
			if( !hangar ) return;
			var k = (op : Int) + ":" + key;
			kubHangar.set(k, (kubHangar.exists(k) ? kubHangar.get(k) : 0) + 1);
		case KSeen, KViewed:
			kubQueue.push({ op : op, key : key });
		}
	}

	/** lo puesto y roto en el hangar, ya (al salir de el: GalaxyApp.mpWhere) */
	public function kubFlush() {
		kubFlushed = haxe.Timer.stamp();
		if( !isPlaying() ) {
			kubHangar = new Map();
			return;
		}
		for( k => n in kubHangar ) {
			var i = k.indexOf(":");
			var left = n;
			while( left > 0 ) {
				var m = left < Msg.KUB_COUNT_MAX ? left : Msg.KUB_COUNT_MAX;
				client.send(CKub(Std.parseInt(k.substr(0, i)), k.substr(i + 1), m));
				left -= m;
			}
		}
		kubHangar = new Map();
	}

	function kubPump() {
		var now = haxe.Timer.stamp();
		if( kubHangar.keys().hasNext() && now - kubFlushed >= KUB_FLUSH ) kubFlush();
		if( kubQueue.length == 0 || now - kubSent < 1 / KUB_RATE ) return;
		kubSent = now;
		var q = kubQueue.shift();
		client.send(CKub(q.op, q.key, 1));
	}

	/** el jugador ha hecho algo con el teclado, el raton o la pantalla (pump lo dice al servidor) */
	public inline function noteInput() inputSeen = true;

	/** throws el texto para el jugador si identite.g55 existe pero no se puede leer (no se toca: se puede volver a intentar) */
	static function identity() : Identity {
		SecureRandom.init(Settings.dir());
		try return Identity.load(Settings.dir()).id catch( e : Identity.IdentityUnreadable ) {
			Sys.stderr().writeString("identite.g55: " + e.message + "\n");
			throw Lang.t("mp.identity.unreadable");
		}
	}

	/** hospedar con los archivos del servidor en dir (listenPort 0: sin red, solo este juego; > 0 abre ese puerto en bindHost,
	    0.0.0.0 = red local e Internet); save: la partida guardada de la que se crea (la del anfitrion en el servidor la primera vez);
	    adventure: es una partida de aventura, sin creativo ni licencias sin limite para nadie (GameServer.adventureWorld) */
	public static function host( dir : String, listenPort : Int, bindHost = "0.0.0.0", ?save : SaveData.SaveInfo, adventure = false ) : MultiSession {
		var m = new MultiSession();
		var id = identity();
		// pruebas: --mpseed=N, la galaxia de los jugadores nuevos (la de siempre, para repetir un caso)
		for( a in Sys.args() ) if( StringTools.startsWith(a, "--mpseed=") ) ServerWorlds.fixedSeed = Std.parseInt(a.substr(9));
		m.server = new GameServer(dir);
		try {
			m.server.hostSave = save;
			m.server.adventureWorld = adventure;
			// los kubes del editor del anfitrion (su carpeta) son los del servidor
			m.server.loadKubes(KubeData.dir());
			if( listenPort > 0 ) try m.server.listen(bindHost, listenPort) catch( e : Dynamic ) throw new PortUnavailable(listenPort, e);
			m.client = new NetClient(id, Settings.myPseudo(), "", 0, Handshake.pin(m.server.publicKey()));
			m.client.connectLocal(m.server.connectLocal());
		} catch( e : Dynamic ) {
			// el servidor que no llega a empezar se para (cambio del port): su base (monde.sqlite) seguia abierta hasta cerrar el
			// juego y su carpeta no se podia borrar (GalaxyApp.hostSave)
			try m.server.stop() catch( _ : Dynamic ) {}
			throw e;
		}
		// el planeta que genera el juego del anfitrion lo toma su servidor (ServerWorlds.adoptTerrain): no se genera dos veces
		WorldData.onGenerated = function( w ) if( m.server != null && Std.isOfType(w, World) ) m.server.worlds.adoptTerrain(w);
		return m;
	}

	/** unirse a la partida de host:port; expectedFp: clave recordada (Handshake.pinMatches; null la primera vez) */
	public static function join( host : String, port : Int, password : String, expectedFp : Null<String>, tuto = -1 ) : MultiSession {
		var m = new MultiSession();
		m.client = new NetClient(identity(), Settings.myPseudo(), password, tuto, expectedFp);
		#if web
		// navegador: siempre el servidor de Eternaltwin de la pagina (WebPage.wsUrl), por WebSocket
		m.client.connectWs(WebPage.wsUrl());
		#else
		m.client.connectTcp(host, port);
		#end
		return m;
	}

	public inline function isPlaying() return client != null && client.isPlaying();

	public inline function isManager() return role == Manager || role == Owner;

	public inline function has( g : Grant ) return grants & (g : Int) != 0;

	/** diagnostico (--mpprof): lo que tarda mas de 30 ms en una vuelta (el servidor del anfitrion, cada mensaje recibido) */
	public static var PROF = Sys.args().indexOf("--mpprof") >= 0;

	public function pump( dt : Float ) {
		var t0 = haxe.Timer.stamp();
		if( server != null ) server.pump(dt);
		if( PROF && haxe.Timer.stamp() - t0 > 0.03 ) Sys.println("mpprof servidor " + Std.int((haxe.Timer.stamp() - t0) * 1000) + " ms");
		if( client == null ) return;
		client.pump();
		if( inputSeen && client.isPlaying() && haxe.Timer.stamp() - activeSent >= ACTIVE_EVERY ) {
			inputSeen = false;
			activeSent = haxe.Timer.stamp();
			client.send(CActive);
		}
		if( client.isPlaying() ) kubPump();
		while( client.events.length > 0 ) {
			var e = client.events.shift();
			var t1 = haxe.Timer.stamp();
			event(e);
			if( PROF && haxe.Timer.stamp() - t1 > 0.03 )
				Sys.println("mpprof " + (switch( e ) { case EMessage(m): Type.enumConstructor(m); default: Type.enumConstructor(e); }) + " " + Std.int((haxe.Timer.stamp() - t1) * 1000) + " ms");
		}
		// lo que el cliente acaba de mandar llega al servidor en el mismo fotograma
		if( server != null ) server.pump(0);
	}

	function event( e : NetEvent ) {
		switch( e ) {
		case EServer(name, fp, _):
			serverName = name;
			fingerprint = fp;
		case EKeyChanged(_, got):
			fingerprint = got;
			end("mp.keychanged", null);
		case EWelcome(id, name, r, c, first):
			myId = id;
			Clock.offset = client.clockOffset;
			myName = name;
			role = r;
			creative = c;
			firstTime = first;
			if( first && autoNewGame != null ) client.send(CNewGame(autoNewGame));
		case ERefused(r, detail):
			// navegador: el juego de la cache es de otra version que el servidor: la pagina se recarga (una vez)
			#if web if( r == RVersion && WebPage.reloadOnce("version") ) return; #end
			end("mp.refuse." + r, r);
		case EKicked(r, detail):
			if( ended == null ) endDetail = detail;
			end("mp.refuse." + r, r);
		case EClosed(why):
			if( ended == null ) end("mp.closed", null);
		case EMessage(m):
			switch( m ) {
			case SPlayers(list):
				players = new Map();
				for( p in list ) {
					players.set(p.id, p);
					if( p.id == myId ) grants = p.grants;
				}
				// tu propia entrada, una vez al entrar (vuelve a llegar si cambia tu papel); el anfitrion no entra en su partida
				if( !joinSaid && server == null && ChatRules.get(chatRules, ChatRules.JOINS) != 0 ) addChat(myId, myName, CServer, "join", role);
				joinSaid = true;
			case SUserJoin(p):
				var known = players.exists(p.id);
				players.set(p.id, p);
				if( p.id == myId ) {
					role = p.role;
					grants = p.grants;
				}
				if( !known && ChatRules.get(chatRules, ChatRules.JOINS) != 0 ) addChat(p.id, p.name, CServer, "join", p.role);
			case SHidden(on):
				hidden = on;
			case SUserLeave(id):
				var p = players.get(id);
				players.remove(id);
				if( p != null && ChatRules.get(chatRules, ChatRules.JOINS) != 0 ) addChat(p.id, p.name, CServer, "leave", p.role);
			case STalk(from, name, chan, msg):
				// from -1: la consola del servidor dedicado (GameServer.consoleSay), con el nombre en el idioma del jugador
				addChat(from, from < 0 ? Lang.t("mp.chat.server") : name, chan, msg);
			case SNotice(key, args):
				notices.push({ key : key, args : args });
			case SForeign(l):
				// las galaxias que el mapa puede hacer (NetSanitize.foreign: un servidor roto u hostil)
				foreign = NetSanitize.foreign(l);
			case SMode(c):
				creative = c;
			case SKubeDef(i, k):
				kubes[i] = k;
			case SServerInfo(name, lan, dd, pw, idle, banned):
				serverInfo = { name : name, lan : lan, deathDrop : dd, password : pw, idle : idle, banned : banned };
			case SAdminPlayers(total, list):
				adminPlayers = { total : total, list : list };
			case SAdminStats(list):
				adminStats = list;
			case SAdminHistory(total, list):
				adminHistory = { total : total, list : list };
			case SAdminChat(total, list):
				adminChat = { total : total, list : list };
			case SAdminCheats(total, list):
				adminCheats = { total : total, list : list };
			case SChatRules(l):
				chatRules = l;
			case SChatReplay(l):
				replay(l);
			case SGifts(list):
				// sin bloques que no existan aqui (NetSanitize.netSlot: un servidor roto u hostil)
				gifts = [for( g in list ) { id : g.id, from : g.from, t : g.t, items : [for( x in g.items ) NetSanitize.netSlot(x)] }];
				for( g in gifts )
					if( !giftSeen.exists(g.id) ) {
						giftSeen.set(g.id, true);
						giftNews.push(g);
					}
			default:
			}
			if( onMessage != null ) onMessage(m);
		}
	}

	function end( key : String, r : Null<RefuseReason> ) {
		if( ended != null ) return;
		Clock.offset = 0;
		ended = key;
		endReason = r;
	}

	/** role: el papel de from en las entradas y salidas (en la de salida ya no esta en players) */
	function addChat( from : Int, name : String, chan : Int, msg : String, ?role : Int ) {
		chat.push({ from : from, name : name, chan : chan, msg : msg, at : Date.now().getTime(), role : role });
		trimChat();
	}

	/**
	 * mensajes de antes (SChatReplay) al chat, con su hora (la del PC) y el papel de cada uno; no los de antes del ultimo /clear
	 * (Settings.chatCleared) ni los que ya estan (llegados en directo o en otra vuelta al mismo planeta: el mismo texto del mismo,
	 * casi a la vez). ChatBox los pone en su sitio por la hora
	 */
	function replay( l : Array<NetChatLine> ) {
		for( c in l ) {
			if( c.t <= Settings.chatCleared ) continue;
			var at = (c.t - Clock.offset) * 1000;
			var known = false;
			for( o in chat ) if( o.chan == c.chan && o.name == c.name && o.msg == c.msg && Math.abs(o.at - at) < 10000 ) known = true;
			if( !known ) chat.push({ from : REPLAY, name : c.name, chan : c.chan, msg : c.msg, at : at, role : c.role, to : c.to, toRole : c.toRole });
		}
		trimChat();
	}

	function trimChat() {
		if( chat.length > CHAT_MAX ) {
			var n = chat.length - CHAT_MAX;
			chat.splice(0, n);
			chatBase += n;
		}
	}

	public function say( text : String, chan : ChatChan = CWorld, to = 0 ) {
		client.send(CTalk(chan, to, text));
	}

	/** salir: el cliente se despide (CBye, con lo que quedaba por mandar: lo ultimo que dice el juego, GalaxyApp.mpSendLast) y, si
	    hospedaba, el servidor lo lee todo, avisa a todos (RServerStop) y se para guardando el mundo (GameServer.stop: worlds.close) */
	public function close() {
		Clock.offset = 0;
		if( client != null ) client.close();
		if( server != null ) {
			server.pump(0);
			server.stop();
			WorldData.onGenerated = null;
		}
		if( ended == null ) {
			ended = "mp.closed";
			closedHere = true;
		}
	}

	/** resumen para las pruebas (print mp) */
	public function devInfo() : String {
		var ps = [for( p in players ) p.name + "(" + p.role + (p.grants != 0 ? "/" + p.grants : "") + ")"];
		ps.sort(Reflect.compare);
		var last = chat.length == 0 ? "-" : chat[chat.length - 1].name + ": " + chat[chat.length - 1].msg;
		return 'mp ${isPlaying() ? "jugando" : "no"} yo=$myName papel=$role derechos=$grants creativo=$creative${hidden ? " invisible" : ""} servidor="$serverName" jugadores=[${ps.join(",")}] chat=${chat.length} ultimo=$last fin=$ended${server != null ? " escucha=" + (server.listening ? "si" : "no") : ""}';
	}
}

/** el puerto para hospedar no se pudo abrir (MultiSession.host): lo usa otro programa u otra partida, o el sistema lo reserva */
class PortUnavailable {
	public var port(default, null) : Int;
	public var cause(default, null) : Dynamic;
	public function new( port : Int, cause : Dynamic ) {
		this.port = port;
		this.cause = cause;
	}
	public function toString() return "port " + port + " unavailable: " + Std.string(cause);
}
