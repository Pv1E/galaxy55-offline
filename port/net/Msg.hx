import haxe.io.Bytes;

/** Por que el servidor no deja entrar o echa (SRefuse, SKicked); el cliente lo traduce (Lang "mp.refuse.*") */
enum abstract RefuseReason(Int) to Int from Int {
	var RVersion = 0;
	var RBanned = 1;
	var RPassword = 2;
	var RFull = 3;
	var RBadLogin = 4;
	var RKicked = 5;
	var RReplaced = 6;
	var RServerStop = 7;
	var RFlood = 8;
	var RProtocol = 9;
	/** la identidad del anfitrion entrando desde otro juego: no le quita el sitio (el anfitrion se iria y pararia el servidor) */
	var RHostIdentity = 10;
	/** sin hacer nada durante los minutos de la opcion del servidor (ServerIdle): detail = esos minutos */
	var RIdle = 11;
	public static inline var MAX = 11;
}

/** Papel de un jugador en el servidor */
enum abstract Role(Int) to Int from Int {
	var Player = 0;
	var Manager = 1;
	/** el anfitrion o el primero que entro en un servidor dedicado: no se le puede destituir, echar ni prohibir */
	var Owner = 2;
	public static inline var MAX = 2;
}

/** Canales del chat */
enum abstract ChatChan(Int) to Int from Int {
	var CWorld = 0;
	var CPlanet = 1;
	var CPrivate = 2;
	/** mensajes del servidor (llegadas, salidas, avisos) */
	var CServer = 3;
	public static inline var MAX = 3;
}

/** Ordenes de los gestionnaires (CAdmin) */
enum abstract AdminOp(Int) to Int from Int {
	var APromote = 0;
	var ADemote = 1;
	var AKick = 2;
	var ABan = 3;
	var APassword = 4;
	var AServerName = 5;
	var ALanVisible = 6;
	var ADeathDrop = 7;
	/** dar (arg "1") o quitar (arg "0") el derecho al creativo (Grant.GCreative) al jugador target */
	var ACreative = 8;
	/** lo mismo con las licencias sin limite (Grant.GLicenses) */
	var ALicenses = 9;
	/** licencias de mas del jugador target (Licenses.bonus): arg = cuantas, de 0 a Licenses.BONUS_MAX */
	var ALicenseBonus = 10;
	/** readmitir al jugador prohibido arg (su uid, de la lista de SServerInfo) */
	var AUnban = 11;
	/** una regla del chat de todo el servidor (ChatRules): arg "clave=valor"; solo los administradores */
	var AChatRule = 12;
	/**
	 * minutos sin hacer nada antes de que el servidor eche a un jugador (arg, de 0 = nunca a Msg.IDLE_MAX; ServerIdle). Los
	 * gestionnaires, como las demas opciones; en el mundo de Eternaltwin (fixedOptions), solo los administradores
	 */
	var AIdle = 13;
	public static inline var MAX = 13;
}

/**
 * Reglas del chat de todo el servidor (anadido del port): las pone un administrador (CAdmin AChatRule "clave=valor", Administracion >
 * Chat) y el servidor las guarda (ServerChatLog) y las manda a todos (SChatRules): avisos de muerte (1/0), minutos entre dos avisos
 * de muerte del mismo jugador (0: todas), lineas de entrada y salida de los jugadores (1/0; las pinta cada cliente con SUserJoin y
 * SUserLeave) y de llegada y salida de un planeta (1/0: ServerWorlds.planetTalk). Van como lista de claves y valores: una regla
 * nueva no cambia los mensajes
 */
class ChatRules {
	public static inline var DEATHS = "deaths";
	public static inline var DEATH_GAP = "deathgap";
	public static inline var JOINS = "joins";
	public static inline var PLANET = "planet";
	/** las reglas, en el orden de la pantalla */
	public static var KEYS = [DEATHS, DEATH_GAP, JOINS, PLANET];
	/** los minutos que se pueden elegir entre dos avisos de muerte del mismo jugador */
	public static var GAPS = [0, 1, 2, 5, 10, 15];

	public static function defaultOf( k : String ) : Int return k == DEATH_GAP ? 5 : 1;

	/** los valores que puede tener la regla k (vacio: no existe) */
	public static function values( k : String ) : Array<Int> return k == DEATH_GAP ? GAPS : KEYS.indexOf(k) >= 0 ? [1, 0] : [];

	/** el valor de la regla k en una lista (SChatRules), o el de por defecto */
	public static function get( l : Array<NetStat>, k : String ) : Int {
		if( l != null ) for( r in l ) if( r.k == k ) return Std.int(r.v);
		return defaultOf(k);
	}
}

/**
 * Derechos de un jugador en el servidor, aparte de su papel (anadido del port): un gestionnaire modera, el creativo y las licencias
 * sin limite van a parte. El propietario los tiene todos; los da y los quita un gestionnaire que ya los tiene (ACreative,
 * ALicenses). En una partida de aventura compartida (Crear una partida desde una partida solo de aventura) no los tiene nadie.
 */
enum abstract Grant(Int) to Int from Int {
	var GCreative = 1;
	var GLicenses = 2;
	public static inline var ALL = 3;
}

/**
 * Operaciones de la progresion (CEcon): el cliente las hace en su copia de la partida con las reglas del core (lo ve al momento)
 * y el servidor las repite sobre la de verdad; despues manda los campos que han cambiado (SPatch) y el inventario.
 */
enum abstract EconOp(Int) to Int from Int {
	/** comprar n de la mercancia a (Market.ware) */
	var EBuy = 0;
	var ESell = 1;
	/** entregar al contrato n del tablero (Contracts.deliver) */
	var EDeliver = 2;
	/** dar lo que se lleve al contrato en curso n (Contracts.give) */
	var EGive = 3;
	/** abandonar el contrato en curso n */
	var EAbandonContract = 4;
	/** dar tierra roja al contrato especial */
	var EGiveSpecial = 5;
	/** la mejora ESCorp a (su id): n = la accion (EscorpUpgrades.UpgradeAction: comprar, encender, apagar) */
	var EUpgrade = 6;
	/** planeta n como planeta principal */
	var EMainPlanet = 7;
	/** fin del tutorial: el envio de la ESCorp (TutoSetup.grant) y su planeta pasa a principal */
	var EEndTutorial = 8;
	/** pasar el tutorial: la partida como si se hubiera empezado sin el (TutoSetup.skip) */
	var ESkipTutorial = 9;
	public static inline var MAX = 9;
}

/**
 * Estado de un jugador en el mundo, 20 veces por segundo: posicion de los pies, mirada, laser (activo, carga: -1 = sin carga, y
 * punto apuntado) y banderas (NetFlags). Lo que dibujan los demas: el cono, su nombre y su laser.
 */
typedef NetState = { id : Int, x : Float, y : Float, z : Float, yaw : Float, pitch : Float, flags : Int, charge : Int, hx : Float, hy : Float, hz : Float };

/** cambio de una celda del mundo: clave de WorldData (((x + y * size) << 7) | z) y valor de editMap (bloque global | nivel << 16) */
typedef NetChange = { key : Int, v : Int };

/** banderas de NetState */
enum abstract NetFlags(Int) to Int {
	var FLaser = 1;
	/** dentro de su nave (no se dibuja: cada uno ve solo la suya) */
	var FInShip = 2;
	var FJetpack = 4;
}

/** derechos de un jugador en un planeta (SPlanetData.rights) */
enum abstract Rights(Int) to Int from Int {
	var REnter = 1;
	/** romper y poner (propietario e invitados) */
	var RBuild = 2;
	var RChests = 4;
	var RActivate = 8;
	var RPickup = 16;
	/** propietario: accesos, mover la nave, ceder, abandonar */
	var ROwner = 32;
	/** visitante (visita de todo el servidor): solo mira; no pierde el equipo al morir aqui */
	var RVisitor = 64;
	public static inline var ALL = 1 | 2 | 4 | 8 | 16 | 32;
	public static inline var EXPLORER = 1 | 2 | 4 | 8 | 16;
}

/** invitado de un planeta (id publico del jugador, su ultimo pseudo y su id de sesion si esta conectado, 0 si no) */
typedef NetGuest = { pub : String, name : String, id : Int };

/** un jugador prohibido en el servidor (SServerInfo, para los gestionnaires): su uid y su nombre */
typedef NetBanned = { uid : String, name : String };

/**
 * Administracion, Gestion de derechos (SAdminPlayers): un jugador que ha entrado alguna vez, conectado o no. last = su ultima
 * entrada (segundos desde 1970)
 */
typedef NetAdminPlayer = { uid : String, name : String, role : Int, grants : Int, bonus : Int, banned : Bool, online : Bool, last : Float };

/** Administracion, Estadisticas (SAdminStats): una cifra; k dice cual (ServerStats.report) */
typedef NetStat = { k : String, v : Float };

/** Administracion, Historial (SAdminHistory): la primera entrada de un jugador en una anomalia (t: segundos desde 1970) */
typedef NetFind = { t : Float, name : String, anomaly : String, biome : String };

/**
 * Administracion, Chat (SAdminChat): un mensaje del chat (t: segundos desde 1970). chan: CWorld, CPlanet o CPrivate; role: el papel
 * del que habla al decirlo; place: el bioma del planeta en CPlanet ("" = el espacio); to y toRole: a quien va un privado
 */
typedef NetChatLine = { t : Float, chan : Int, name : String, role : Int, place : String, to : String, toRole : Int, msg : String };

/**
 * Administracion, Antitrampas (SAdminCheats): algo imposible que ha corregido el servidor (ServerAnticheat). t: segundos desde
 * 1970; check: lo que era (CheatChecks.ALL); a y b: sus cifras (CheatChecks: bloques, segundos, ms...); place: el bioma del
 * planeta ("" = ninguno)
 */
typedef NetCheat = { t : Float, check : String, name : String, a : Float, b : Float, place : String };

/**
 * Lo que comprueba el anti-triche del servidor (ServerAnticheat), en el orden de la Administracion. Sus nombres en la pantalla:
 * Lang "ac.t.<check>"; sus cifras: Lang "ac.d.<check>" (%a%, %b%)
 */
class CheatChecks {
	/** a: bloques de un estado al siguiente; b: ms entre los dos */
	public static inline var TELEPORT = "teleport";
	/** aparece lejos de su nave y de donde estaba. a: bloques hasta su sitio */
	public static inline var ARRIVE = "arrive";
	/** demasiado deprisa: a y b como TELEPORT */
	public static inline var SPEED = "speed";
	/** sube demasiado sobre el ultimo suelo. a: bloques */
	public static inline var FLY = "fly";
	/** demasiado tiempo en el aire sin caer. a: segundos; b: bloques bajados */
	public static inline var HOVER = "hover";
	/** atraviesa bloques. a: bloques dentro */
	public static inline var NOCLIP = "noclip";
	/** sobrevive a una caida que mata. a: bloques de caida */
	public static inline var NOFALL = "nofall";
	/** sobrevive bajo el agua. a: segundos */
	public static inline var NOAIR = "noair";
	/** sobrevive a mas dano del que aguanta (lava, acido, caidas). a: dano como poco; b: su vida */
	public static inline var NOHURT = "nohurt";
	/** rompe mas deprisa que el laser. a: ms desde el bloque anterior; b: lo que hace falta como poco */
	public static inline var FASTMINE = "fastmine";
	/** rompe un bloque que no ve (detras de bloques enteros). a: bloques hasta el */
	public static inline var SIGHT = "sight";
	/** su nave salta. a: bloques */
	public static inline var SHIP = "ship";
	/**
	 * la partida guardaba un sitio inventado. a: bloques hasta el que ha visto el servidor. Ya no se detecta (el juego ya no manda su
	 * partida, el sitio es el que ve el servidor: ServerWorlds.keepPlace); sigue en ALL para las detecciones de antes del registro
	 * (ServerCheatLog, Administracion > Antitrampas)
	 */
	public static inline var SAVE = "save";
	public static var ALL = [TELEPORT, ARRIVE, SPEED, FLY, HOVER, NOCLIP, NOFALL, NOAIR, NOHURT, FASTMINE, SIGHT, SHIP, SAVE];
}

/** lo que corrige el servidor (SCorrect) */
enum abstract CorrectKind(Int) to Int from Int {
	/** vuelve a (x, y, z), donde estaba bien */
	var KPlace = 0;
	/** la caida le mata (la ha sobrevivido sin morir) */
	var KFall = 1;
	/** se ahoga (ha seguido bajo el agua sin aire) */
	var KDrown = 2;
	/** muere del dano que ha sobrevivido (lava, acido, caidas); x: la causa (DeathCause) */
	var KHurt = 3;
	public static inline var MAX = 3;
}

/** lo que pide la Administracion (CAdminQuery) */
enum abstract AdminQuery(Int) to Int from Int {
	/** arg "f=<r|t|b>|s=<busqueda>": recientes, equipo (administradores y moderadores) o prohibidos, por nombre */
	var QPlayers = 0;
	var QStats = 1;
	/** arg "a=<anomalia>|b=<bioma>|d=<dias>|p=<jugador>" (vacio = todo) */
	var QHistory = 2;
	/**
	 * arg "c=<p|v>|o=<d|p>|p=<jugador>|s=<texto>": publicos (mundo y planeta; moderadores y administradores) o privados (solo los
	 * administradores), de un jugador (el que habla o, en los privados, al que va) y con un texto; por fecha (d, del mas nuevo) o
	 * por jugador (p). El filtro y el orden valen para todo lo guardado, no solo para lo que se manda (ServerChatLog.query)
	 */
	var QChat = 3;
	/**
	 * arg "c=<comprobacion>|p=<jugador>|o=<d|p|c>": las detecciones del anti-triche (CheatChecks; vacio = todas) de un jugador, por
	 * fecha (d, de la mas nueva), por jugador (p) o por tipo (c). Moderadores y administradores (ServerCheatLog.query)
	 */
	var QCheats = 4;
	public static inline var MAX = 4;
}

/**
 * El argumento de CAdminQuery (anadido del port): "clave=valor" separados por "|". En los valores, "%" y "|" van como "%25" y
 * "%7C" (value): un pseudo o un texto buscado con "|" llega entero, y el orden de las claves da igual
 */
class AdminArgs {

	/** un valor, para ponerlo despues de "clave=" */
	public static function value( v : String ) : String {
		return v.split("%").join("%25").split("|").join("%7C");
	}

	/** las claves y sus valores como eran (un "%" que no es "%25" ni "%7C" se queda tal cual) */
	public static function parse( arg : String ) : Map<String, String> {
		var f = new Map<String, String>();
		for( part in arg.split("|") ) {
			var i = part.indexOf("=");
			if( i > 0 ) f.set(part.substr(0, i), decode(part.substr(i + 1)));
		}
		return f;
	}

	static function decode( v : String ) : String {
		var out = new StringBuf(), i = 0;
		while( true ) {
			var j = v.indexOf("%", i);
			if( j < 0 ) break;
			var e = v.substr(j + 1, 2);
			var c = e == "25" ? "%" : e == "7C" ? "|" : null;
			if( c == null ) {
				out.addSub(v, i, j + 1 - i);
				i = j + 1;
				continue;
			}
			out.addSub(v, i, j - i);
			out.add(c);
			i = j + 3;
		}
		out.addSub(v, i, v.length - i);
		return out.toString();
	}
}

/** planeta de otra galaxia al que el jugador tiene acceso y su estado para el (ExpData: PInvited, PVisit, PForbidden...); guest: esta
    invitado (CInvite) y puede renunciar al acceso (CLeaveAccess), no solo entrar con la visita de todo el servidor */
typedef NetForeignPlanet = { pid : Int, status : Int, guest : Bool };

/**
 * Lo que el jugador juega en su cliente y el servidor no lleva (CWhere, anadido del port): el hangar y la nave nodriza. Solo para
 * la lista de jugadores, donde van como "H" y "M" (code)
 */
enum abstract ClientPlace(Int) to Int from Int {
	var WNone = 0;
	var WHangar = 1;
	/** la nave nodriza, la del robot comerciante */
	var WMother = 2;
	public static inline var MAX = 2;

	public static function code( w : ClientPlace ) : String return w == WHangar ? "H" : w == WMother ? "M" : "";
}

/** galaxia de otro jugador con planetas a los que el jugador tiene acceso: lo que hace falta para dibujar su sistema */
typedef NetForeign = { pub : String, owner : String, seed : Int, startSeed : Int, startBiome : String, startSize : Int, gone : Array<Int>, planets : Array<NetForeignPlanet> };

/** inventario (Protocol.InventoryInfos): casillas (bloque global y cantidad, null = vacia) y cargas */
typedef NetInv = { t : Array<Null<{ k : Int, n : Int }>>, charges : Array<{ c : Int, n : Int }> };

/**
 * Bloque suelto en el mundo (Drops), del servidor: id, posicion, velocidad, bloque y cantidad, retraso antes de verse (s) y si es
 * el contenedor del equipo dejado al morir (DeathDrops; container: se ve como una cantina y lo que lleva lo sabe el servidor)
 */
typedef NetLoot = { id : Int, x : Float, y : Float, z : Float, vx : Float, vy : Float, vz : Float, gi : Int, n : Int, delay : Float, container : Bool };

/**
 * Jugador en la lista (Tab, Opciones multijugador): id de la sesion (no la identidad), pseudo, papel, derechos (Grant) y donde esta
 * (place, GameServer.placeFor: "" espacio, ClientPlace.code, o el bioma del planeta; con "|planeta" en los de tu galaxia)
 */
/** bonus: sus licencias de mas (Licenses.bonus) */
typedef NetPlayer = { id : Int, name : String, role : Int, grants : Int, bonus : Int, place : String };

/**
 * Un regalo que espera a su destinatario (SGifts, ServerGifts; anadido del port): su numero, quien lo manda (pseudo), cuando
 * (segundos desde 1970) y los bloques (Msg.GIFT_SLOTS casillas, null = vacia)
 */
typedef NetGift = { id : Int, from : String, t : Float, items : Array<Null<{ k : Int, n : Int }>> };

/**
 * donde esta en el mapa de estrellas (CMap), como en su partida (SaveData.UniInfo): pos ([0, x, y] en el sector, [1, sistema],
 * [2, planeta]; vacia, sin decir), la nave (px del sector, o del sistema sys; sys -1 en el sector; null, sin decir), el robot
 * comerciante (px del sector; null, sin robot) y lo recorrido (Space.travel). Dentro de la nave nodriza llegando del mapa, tambien
 * donde esta en ella (mother, como SaveInfo.inMother; null, sin decir): solo lo sabe su juego
 */
/** un panneau en bois con texto (Sign, ServerSigns): su celda en el planeta y sus Sign.LINES lineas */
typedef NetSign = { x : Int, y : Int, z : Int, l : Array<String> };

typedef NetMap = { pos : Array<Int>, ship : Null<{ x : Float, y : Float, sys : Int }>, robot : Null<{ x : Float, y : Float }>, traveled : Float,
	mother : Null<{ x : Float, y : Float, z : Float, yaw : Float, pitch : Float }> };

enum ClientMsg {
	/** primer mensaje, sin cifrar: protocolo, version del juego, huella del contenido y clave X25519 efimera */
	CHello( proto : Int, version : String, content : String, eph : Bytes );
	/** ya cifrado: clave publica del jugador para este servidor, firma de la transcripcion, pseudo, contrasena, tutorial */
	CLogin( pk : Bytes, sig : Bytes, pseudo : String, password : String, tuto : Int );
	CPing( t : Float );
	CTalk( chan : Int, to : Int, msg : String );
	CAdmin( op : Int, target : Int, arg : String );
	/** cambia su propio modo (solo gestionnaires) */
	CSetMode( creative : Bool );
	CBye;
	/** jugador nuevo: empezar con o sin tutorial (tras SWelcome con firstTime) */
	CNewGame( tuto : Bool );
	/** aterrizar en un planeta: galaxia ("" = la suya) e id del planeta; el servidor contesta SPlanetData */
	CLand( galaxy : String, pid : Int );
	/** despegar: deja el planeta */
	CTakeoff;
	CState( s : NetState );
	/** romper el bloque gi de (x, y, z); seq numera las peticiones (SSetResult) */
	CBreak( seq : Int, x : Int, y : Int, z : Int, gi : Int );
	/** poner el bloque gi (nivel de agua level) en (x, y, z) desde la casilla slot del inventario */
	CPlace( seq : Int, x : Int, y : Int, z : Int, gi : Int, level : Int, slot : Int );
	/** propietario gestionnaire: su planeta pid visitable (solo mirar) por todo el servidor, o ya no */
	CAccess( pid : Int, serverVisit : Bool );
	/** propietario: dar acceso a su planeta pid a un jugador conectado (id de sesion): construye, rompe y fabrica, como el */
	CInvite( pid : Int, target : Int );
	/** propietario: quitar el acceso a un invitado (id publico) */
	CRemoveGuest( pid : Int, pub : String );
	/** propietario: ceder el titulo a un jugador conectado */
	CTransfer( pid : Int, target : Int );
	/** propietario: abandonar el planeta (liberar su licencia). Con otros jugadores dentro, SNotice "mp.abandon.occupied" y nada
	    mas; hecho, SPatch "licenses" (el cliente lo aplica entonces en su copia) */
	CAbandon( pid : Int );
	/** pedir los accesos de un planeta propio (SAccess) */
	CGetAccess( pid : Int );
	/** ha gastado una carga (ChargeKind) al excavar */
	CCharge( c : Int );
	/** recoger el suelto id (que esta a su lado) */
	CPick( seq : Int, id : Int );
	/** tirar n de la casilla slot (R, pantalla de inventario) */
	CThrow( seq : Int, slot : Int, n : Int );
	/** nuevo orden del inventario (pantalla de inventario): mismas cosas, en otras casillas */
	CInvLayout( seq : Int, inv : NetInv );
	/** ha muerto (o Mayus+K, manual): su equipo va a un contenedor donde esta */
	CDeath( manual : Bool );
	/** creativo: pone n del bloque gi en la casilla slot (paleta) */
	CCreative( seq : Int, slot : Int, gi : Int, n : Int );
	/** abrir la cantina de (x, y, z) */
	CChestOpen( x : Int, y : Int, z : Int );
	/** nuevo contenido de la cantina abierta y del inventario (lo que se ha movido entre los dos), sobre la version ver */
	CChestMove( x : Int, y : Int, z : Int, ver : Int, chest : Array<Null<{ k : Int, n : Int }>>, inv : NetInv );
	CChestClose;
	/** activar el bloque de (x, y, z): puerta, bomba... */
	CActivate( x : Int, y : Int, z : Int );
	/** progresion: la operacion op (EconOp) con sus argumentos */
	CEcon( seq : Int, op : Int, a : String, n : Int );
	/** su nave: donde esta en el planeta (shipDX, shipDY), para pasar sus coordenadas a las del planeta (sueltos de la nave) */
	CShipOffset( dx : Int, dy : Int );
	/** su nave: poner (gi) o quitar (gi = 0) en (x, y, z) de la nave, donde habia expect, desde la casilla slot */
	CShipSet( seq : Int, x : Int, y : Int, z : Int, expect : Int, gi : Int, slot : Int );
	/** su nave: el ordenador del sintetizador de (x, y, z) de la nave */
	CShipCraft( x : Int, y : Int, z : Int );
	/** su nave: nuevo contenido del stockage y del inventario (lo movido entre los dos) */
	CStorage( seq : Int, store : NetInv, inv : NetInv );
	/** al salir del hangar con una nave valida: la nave (comprimida, como Hangar.shipBytes) y el inventario tal como quedan */
	CSaveShip( seq : Int, ship : haxe.io.Bytes, inv : NetInv );
	/** el propietario ha aterrizado su nave en (x, y) de su planeta: el punto de aterrizaje de todos */
	CShipMove( x : Int, y : Int );
	/** Administracion: AdminOp sobre el jugador uid, conectado o no (los de jugador: nombrar, destituir, expulsar, prohibir...) */
	CAdminUid( op : Int, uid : String, arg : String );
	/** Administracion: pedir una lista (AdminQuery); contesta SAdminPlayers, SAdminStats o SAdminHistory */
	CAdminQuery( q : Int, arg : String );
	/** ha muerto de cause (DeathCause): el servidor lo cuenta a todos (SNotice "death.<causa>.otherN") */
	CDied( cause : Int );
	/** invitado: renuncia al acceso al planeta pid de la galaxia de otro (id publico); si esta en el, vuelve al espacio */
	CLeaveAccess( galaxy : String, pid : Int );
	/** entra en el hangar o en la nave nodriza (ClientPlace), o sale (WNone): lo ve la lista de jugadores de todos */
	CWhere( w : Int );
	/**
	 * moderadores y administradores: ir al planeta donde esta el jugador target (id de sesion), con la nave. El cliente ya ha dejado
	 * donde estaba (pantalla de carga): SPlanetData como al aterrizar (antes SJoinSpot, el sitio a pie junto a el), o SPlanetLost y
	 * al espacio (ServerWorlds.staffJoin)
	 */
	CStaffJoin( target : Int );
	/**
	 * administradores en creativo: invisible para los demas (on) o visible otra vez. Nada de el les llega en el planeta y lo ven en
	 * el espacio en la lista de jugadores; el servidor contesta SHidden (GameServer.setHidden)
	 */
	CHide( on : Bool );
	/**
	 * mandar un regalo al jugador uid (conectado o no): las GIFT_SLOTS casillas de gift y el inventario tal como queda sin ellas
	 * (los totales de los dos deben ser los del inventario de antes: ServerGifts.send). Por ahora solo los administradores
	 */
	CGiftSend( uid : String, gift : Array<Null<{ k : Int, n : Int }>>, inv : Array<Null<{ k : Int, n : Int }>> );
	/** recoger el regalo id (Stockage del ordenador de a bordo): todo al inventario, o nada si no cabe (ServerGifts.claim) */
	CGiftClaim( id : Int );
	/**
	 * /join pseudo en el chat (solo los administradores): el servidor busca al jugador conectado con ese pseudo (sin mayusculas ni
	 * acentos) y, si se puede ir, lo pone junto a el si ya esta en su planeta (SJoinSpot) o le dice que vaya (SJoinGo: Rejoindre, como
	 * desde la Administracion); si no, una linea en el chat (SNotice "cmd.*", ServerWorlds.joinByName)
	 */
	CJoinByName( name : String );
	/**
	 * el jugador ha tocado el teclado, el raton o la pantalla (como mucho uno cada MultiSession.ACTIVE_EVERY s): no esta inactivo
	 * (ServerIdle), tambien en lo que el servidor no ve (el hangar, el mapa, los menus)
	 */
	CActive;
	/**
	 * donde esta en el mapa de estrellas (Explorer), que solo ve su juego: al entrar en un sistema y al salir al sector, al pararse la
	 * nave, antes de acoplarse al robot, de aterrizar y de Rejoindre, y cada MultiSession.MAP_EVERY s como mucho mientras cambia
	 * (GalaxyApp.mpMap). En la nave nodriza llegando del mapa, donde esta en ella (mother: GalaxyApp.mpMother), cada MAP_EVERY s como mucho
	 * mientras cambia y antes de salir. El servidor lo guarda en su partida si esta en el espacio, mirado (ServerMap.moved)
	 */
	CMap( m : NetMap );
	/**
	 * la vida que le queda en su juego (GameView.life, entera hacia arriba): al cambiar, 2 por segundo como mucho, en un planeta (ni en
	 * el hangar, donde no se recibe dano, ni en la nave nodriza) y no mientras vuelve a su nave (GalaxyApp.mpLife). El servidor la guarda
	 * acotada a su cuerpo (ServerLife.said)
	 */
	CLife( v : Int );
	/**
	 * Base de datos ESCorp, lo que el servidor no ve (anadido del port, ServerKub.message): op (Kubindex.KubOp) en la ficha de clave
	 * key (Kubindex.key), n veces. Vista (el laser la toca por primera vez) y mirada (ya no es nueva), una vez; puesta y rota en el
	 * hangar, juntas por ficha (MultiSession.kub). No da nada: el servidor solo cuenta lo que vale, unos pocos por segundo
	 */
	CKub( op : Int, key : String, n : Int );
	/**
	 * el paso del tutorial que juega su cliente (0..TutoSetup.STEP_MAX, Tutorial): lo manda en cada cambio, nada mas. El servidor lo
	 * guarda en su partida (ServerWorlds.tutoStep) si aun hay tutorial; acabarlo o pasarlo sigue siendo de CEcon
	 */
	CTuto( step : Int );
	/**
	 * protocolo 37: el texto del panneau en bois que acaba de poner en (x, y, z), al cerrar su ventana; vacio, se queda sin texto
	 * (Esc). El servidor lo acepta una sola vez, del que lo puso (ServerSigns), y lo manda limpio a todos los del planeta (SSigns)
	 */
	CSignSet( x : Int, y : Int, z : Int, l1 : String, l2 : String, l3 : String );
}

enum ServerMsg {
	/** respuesta sin cifrar: nombre, clave publica del servidor, su clave X25519 efimera, firma, si pide contrasena */
	SServerHello( name : String, pk : Bytes, eph : Bytes, sig : Bytes, password : Bool );
	SWelcome( id : Int, name : String, role : Int, creative : Bool, clock : Float, firstTime : Bool );
	SRefuse( reason : Int, detail : String );
	SPong( t : Float, serverTime : Float );
	SPlayers( list : Array<NetPlayer> );
	SUserJoin( p : NetPlayer );
	SUserLeave( id : Int );
	/**
	 * un mensaje del chat; en CServer, msg es Msg.TALK_ARRIVE o TALK_DEPART: el jugador from (name) llega al planeta donde estas o
	 * se va de el (ServerWorlds.planetTalk); Msg.TALK_WELCOME: la bienvenida de un jugador nuevo (GameServer.welcome); o
	 * RareFind.talk: from ha descubierto una anomalia muy rara (GameServer.rareFind)
	 */
	STalk( from : Int, name : String, chan : Int, msg : String );
	/** aviso traducible: clave de Lang y sus valores */
	SNotice( key : String, args : Array<String> );
	SMode( creative : Bool );
	SKicked( reason : Int, detail : String );
	/** la partida del jugador en este servidor (SaveInfo en JSON comprimido), con el terreno del planeta donde esta */
	SRecord( data : Bytes );
	/** datos de un planeta al aterrizar: semilla, bioma, tamano, version del generador, eventos del calendario de su primera
	    generacion (CalendarEvents.encode: el cliente genera con ellos, no con su fecha), sitio de la nave (JSON o ""), cambios
	    del terreno (pares de enteros comprimidos), nombre del propietario y derechos del jugador alli (Access) */
	SPlanetData( key : String, seed : Int, biome : String, size : Int, genVersion : Int, events : String, shipAt : String, edits : Bytes, owner : String, rights : Int );
	SChanges( list : Array<NetChange> );
	/** respuesta a CBreak o CPlace: aceptado, o no y lo que hay de verdad en la celda (current) */
	SSetResult( seq : Int, ok : Bool, current : Int );
	SStates( list : Array<NetState> );
	/** ese jugador ya no esta en este planeta */
	SGone( id : Int );
	/** el mar ha bajado una capa en este planeta */
	SReduceWater;
	/** accesos de un planeta propio (para su pantalla): visitable por todo el servidor y sus invitados */
	SAccess( pid : Int, serverVisit : Bool, guests : Array<NetGuest> );
	/** galaxias de otros con planetas accesibles para el jugador (se anaden a su mapa) */
	SForeign( list : Array<NetForeign> );
	/** el jugador ya no puede estar en el planeta donde esta (cerrado, abandonado, retirado): vuelve al espacio */
	SPlanetLost( reason : String );
	/** sus derechos en este planeta han cambiado (Rights) */
	SRights( rights : Int );
	/** el inventario del jugador (lo lleva el servidor); ack: ultima peticion suya ya hecha (para rehacer encima lo que espera) */
	SInventory( ack : Int, inv : NetInv );
	SAddLoot( l : NetLoot );
	SDeleteLoot( id : Int );
	/** al suelto id le quedan n (se ha recogido una parte) */
	SLootCount( id : Int, n : Int );
	/** el suelto id se ha parado aqui (corrige la fisica del cliente) */
	SLootRest( id : Int, x : Float, y : Float, z : Float );
	/** contenido de una cantina abierta (version ver); busy: el pseudo de quien la tiene abierta si no se puede abrir */
	SChest( x : Int, y : Int, z : Int, ver : Int, t : Array<Null<{ k : Int, n : Int }>>, busy : String );
	/** dano al jugador (bomba) */
	SHit( dmg : Float );
	/** una bomba ha explotado en (x, y, z): efecto y temblor */
	SBomb( x : Float, y : Float, z : Float );
	/** un campo de la partida tal como lo tiene el servidor (credits, market, contracts, special, escorp, licenses...), en JSON */
	SPatch( key : String, json : String );
	/** su nave: celdas cambiadas por el servidor (clave de la nave, como SChanges) */
	SShipCells( list : Array<NetChange> );
	/** a los gestionnaires: las opciones del servidor (idle: minutos sin hacer nada antes de echar, 0 = nunca) y los jugadores
	    prohibidos (para Pausa > Opciones multijugador) */
	SServerInfo( name : String, lan : Bool, deathDrop : Bool, password : Bool, idle : Int, banned : Array<NetBanned> );
	/** el propietario ha llevado su nave a (x, y): cada uno lleva alli la suya */
	SShipMove( x : Int, y : Int );
	/** al entrar: el kube del editor numero i del servidor, en bruto (KubeCore.NetKube: nada que descomprimir ni guardar) */
	SKubeDef( i : Int, k : KubeCore.NetKube );
	/** fin de los kubes del servidor: hay n numeros (los que no han llegado no tienen kube) */
	SKubesEnd( n : Int );
	/** Administracion, Gestion de derechos: los que cumplen el filtro (total) y los primeros (ADMIN_PLAYERS) */
	SAdminPlayers( total : Int, list : Array<NetAdminPlayer> );
	SAdminStats( list : Array<NetStat> );
	/** Administracion, Historial: los descubrimientos que cumplen el filtro (total) y los ultimos (ADMIN_FINDS), del mas nuevo */
	SAdminHistory( total : Int, list : Array<NetFind> );
	/** el jugador es invisible para los demas (CHide) o ya no (lo ha pedido, ha dejado el creativo o de ser administrador) */
	SHidden( on : Bool );
	/** Administracion, Chat: los mensajes que cumplen el filtro (total) y los primeros (ADMIN_CHAT) en el orden pedido (QChat) */
	SAdminChat( total : Int, list : Array<NetChatLine> );
	/** las reglas del chat del servidor (ChatRules): al entrar y cuando un administrador cambia una */
	SChatRules( rules : Array<NetStat> );
	/**
	 * mensajes del chat de antes (ServerChatLog.replay): al entrar, los ultimos del mundo y sus privados (los que ha mandado y
	 * recibido); al llegar a un planeta, los ultimos del chat de ese planeta. Del mas viejo
	 */
	SChatReplay( list : Array<NetChatLine> );
	/** los regalos que esperan al jugador (al entrar, al llegarle uno y al recoger uno), del mas viejo al mas nuevo */
	SGifts( list : Array<NetGift> );
	/** el anti-triche corrige al jugador (CorrectKind): vuelve a (x, y, z), o muere de la caida o ahogado (x, y, z sin uso) */
	SCorrect( kind : Int, x : Float, y : Float, z : Float );
	/** Administracion, Antitrampas: las detecciones que cumplen el filtro (total) y las primeras (ADMIN_CHEATS) en el orden pedido */
	SAdminCheats( total : Int, list : Array<NetCheat> );
	/**
	 * Rejoindre (CStaffJoin): aparece a pie en (x, y, z), mirando a yaw (hacia el jugador), en vez de en su nave (StaffSpot). Llega
	 * antes de SPlanetData; y otra vez al llegar si el jugador se ha ido lejos mientras cargaba el planeta (ServerWorlds.joinArrived)
	 */
	SJoinSpot( x : Float, y : Float, z : Float, yaw : Float );
	/** /join (CJoinByName): el jugador target esta en otro planeta; el cliente va con Rejoindre (CStaffJoin), como desde la Administracion */
	SJoinGo( target : Int );
	/**
	 * en este planeta no se pierde el equipo (on): es el principal de su propietario, con su sauvegarde d'equipement encendida
	 * (ServerWorlds.sharedKeep). Llega detras de SPlanetData si es asi, que la quita, y al cambiarla el propietario
	 */
	SSharedKeep( on : Bool );
	/**
	 * protocolo 37: panneaux en bois con texto del planeta (ServerSigns). Todos, justo despues de SPlanetData; uno, al escribirlo
	 * quien lo puso. Un panneau roto se va con su bloque (SChanges): el cliente olvida el texto de una celda sin panneau (SignTexts)
	 */
	SSigns( list : Array<NetSign> );
}

/**
 * Protocolo del multijugador (anadido del port): mensajes del cliente (ClientMsg) y del servidor (ServerMsg), escritos a mano
 * con NetWriter/NetReader. Cada campo tiene su limite al leer (cadenas, listas, rangos): un mensaje que no cuadra lanza NetError.
 * PROTOCOL sube con cualquier cambio de un mensaje.
 */
class Msg {

	public static inline var PROTOCOL = 37;
	/** cambios de celdas en un mensaje, y bytes de un terreno descomprimido */
	public static inline var CHANGES_MAX = 1 << 16;
	public static inline var EDITS_MAX = 64 << 20;
	/**
	 * SPlanetData puede pasar de Channel.MAX_FRAME (un planeta muy cambiado): su trama tiene este limite en los dos lados
	 * (GameServer.Session.send, NetClient), los demas mensajes el de siempre
	 */
	public static inline var PLANET_FRAME = EDITS_MAX + (4 << 10);
	/** CSaveShip: la nave del hangar comprimida (Hangar.serverCheck la infla y la mira) */
	public static inline var SHIP_ZIP_MAX = 1 << 16;
	/**
	 * trama mas grande que el servidor acepta de un jugador ya dentro. Su mensaje mayor es CSaveShip: la nave (SHIP_ZIP_MAX y su
	 * longitud) y el inventario (256 casillas y 16 cargas, 1,6 KB como mucho), unos 67 KB; el resto es margen. Antes era la partida
	 * que mandaba el juego (CSaveRecord, 1 MiB), que ya no existe: un cliente hostil ya no hace guardar ni descifrar tramas de 1 MiB
	 */
	public static inline var CLIENT_FRAME = SHIP_ZIP_MAX + (4 << 10);
	public static inline var NAME_MAX = 24;
	/** SPatch: un campo de la partida en JSON */
	public static inline var PATCH_MAX = 1 << 20;
	/** minutos sin hacer nada antes de echar a un jugador (AIdle, SServerInfo): como mucho un dia */
	public static inline var IDLE_MAX = 1440;
	/** CLife: la vida mas alta que se lee (la de un cuerpo es 100: HeroStats.lifeMax) */
	public static inline var LIFE_MAX = 1 << 16;
	/** caracteres de un mensaje del chat (protocolo 24: antes 200; un cliente de antes no lee uno mas largo) */
	public static inline var CHAT_MAX = 255;
	/** un argumento de SNotice y el motivo de SRefuse y SKicked */
	public static inline var NOTICE_MAX = 200;
	/** STalk del canal CServer: alguien llega al planeta donde estas (aterriza, se conecta en el, Rejoindre) o se va de el */
	public static inline var TALK_ARRIVE = "arrive";
	public static inline var TALK_DEPART = "depart";
	/**
	 * STalk del canal CServer: un jugador nuevo en el servidor acaba o pasa el tutorial, o empieza sin el (GameServer.welcome). Un
	 * cliente de antes no la conoce y no la pinta (ChatBox.addTalk): el mensaje no cambia, PROTOCOL tampoco
	 */
	public static inline var TALK_WELCOME = "welcome";
	public static inline var PASSWORD_MAX = 64;
	public static inline var SERVER_NAME_MAX = 48;
	public static inline var PLAYERS_MAX = 4096;
	/** Administracion: jugadores de una respuesta de Gestion de derechos, cifras de las Estadisticas, filas del Historial */
	public static inline var ADMIN_PLAYERS = 50;
	public static inline var ADMIN_STATS = 400;
	public static inline var ADMIN_FINDS = 100;
	/** Administracion, Chat: mensajes de una respuesta */
	public static inline var ADMIN_CHAT = 100;
	/** Administracion, Antitrampas: detecciones de una respuesta */
	public static inline var ADMIN_CHEATS = 100;
	/**
	 * el argumento de CAdminQuery, en caracteres: el mas largo (QChat, un pseudo de NAME_MAX y un texto de ADMIN_SEARCH) con cada
	 * caracter de los valores escapado (AdminArgs: "|" y "%" ocupan 3)
	 */
	public static inline var ADMIN_ARG_MAX = 240;
	/** el texto buscado en el Chat de la Administracion */
	public static inline var ADMIN_SEARCH = 40;
	/** SChatRules: reglas de una lista; SChatReplay: mensajes de una lista */
	public static inline var CHAT_RULES = 32;
	public static inline var CHAT_REPLAY = 100;

	static function writeChatLine( w : NetWriter, l : NetChatLine ) {
		w.double(l.t); w.uint(l.chan); text(w, l.name, NAME_MAX + 8); w.uint(l.role); text(w, l.place, 32); text(w, l.to, NAME_MAX + 8); w.uint(l.toRole);
		text(w, l.msg, CHAT_MAX);
	}

	/**
	 * un texto con el limite que tiene al leerlo (cortado por caracteres, sin dejar medio emoji): lo que viene de un jugador, de la
	 * base o de varios nombres juntos nunca pasa de lo que el otro lado acepta. Antes un mensaje que se pasaba (una lista de nombres
	 * en un aviso, una linea del historial de una version anterior) hacia que el cliente cerrara la conexion
	 */
	static inline function text( w : NetWriter, s : String, max : Int ) w.string(SafeText.cut(s, max));

	/** un mensaje del chat guardado (SAdminChat, SChatReplay): solo del mundo, de un planeta o privado */
	static function readChatLine( r : NetReader ) : NetChatLine {
		var t = r.double(); var chan = r.uintIn(0, CPrivate); var name = r.string(NAME_MAX + 8); var role = r.uintIn(0, Role.MAX);
		var place = r.string(32); var to = r.string(NAME_MAX + 8); var toRole = r.uintIn(0, Role.MAX); var msg = r.string(CHAT_MAX);
		return { t : t, chan : chan, name : name, role : role, place : place, to : to, toRole : toRole, msg : msg };
	}

	/** CKub: clave de una ficha (un kube del editor: "editor:" + KubeCore.ID_MAX + variante) y veces juntas como mucho */
	public static inline var KUB_KEY_MAX = 64;
	/**
	 * CSignSet: caracteres de una linea que se leen. Mas que Sign.LINE_MAX: una linea mas larga no corta la conexion, la rechaza
	 * ServerSigns (el juego nunca la manda)
	 */
	public static inline var SIGN_LINE_READ = 64;
	/** SSigns: panneaux de un mensaje como mucho (ServerSigns.PER_PLANET con margen) */
	public static inline var SIGNS_MAX = 1024;
	public static inline var KUB_COUNT_MAX = 4096;

	/** casillas de un regalo (CGiftSend) y regalos que pueden esperar a un jugador (ServerGifts) */
	public static inline var GIFT_SLOTS = 4;
	public static inline var GIFTS_MAX = 20;

	static function writeState( w : NetWriter, s : NetState ) {
		w.uint(s.id); w.float(s.x); w.float(s.y); w.float(s.z); w.float(s.yaw); w.float(s.pitch);
		w.uint(s.flags); w.int(s.charge); w.float(s.hx); w.float(s.hy); w.float(s.hz);
	}

	/** angulo llevado a -PI..PI: el juego suma al yaw sin limite al girar (un mando a tope da una vuelta cada 2 s) */
	public static function wrapAngle( a : Float ) : Float {
		a %= Math.PI * 2;
		if( a > Math.PI ) a -= Math.PI * 2;
		else if( a < -Math.PI ) a += Math.PI * 2;
		return a;
	}

	/**
	 * yaw y pitch: cualquier real finito vale (float ya rechaza NaN e infinito). Antes un yaw fuera de -1000..1000 (unos minutos
	 * girando hacia el mismo lado, o una partida solo larga traida al servidor) cerraba la conexion: se lleva a -PI..PI. El pitch
	 * lo limita el juego a +-PI/2 (GameView.clampPitch); aqui igual
	 */
	static function readState( r : NetReader ) : NetState {
		var id = r.uint(); var x = r.floatIn(-1e5, 1e5); var y = r.floatIn(-1e5, 1e5); var z = r.floatIn(-1e3, 1e4);
		var yaw = wrapAngle(r.float()); var pitch = Math.max(-Math.PI / 2, Math.min(Math.PI / 2, r.float()));
		var flags = r.uintIn(0, 255); var charge = r.intIn(-1, 15);
		var hx = r.floatIn(-1e5, 1e5); var hy = r.floatIn(-1e5, 1e5); var hz = r.floatIn(-1e3, 1e4);
		return { id : id, x : x, y : y, z : z, yaw : yaw, pitch : pitch, flags : flags, charge : charge, hx : hx, hy : hy, hz : hz };
	}

	/** coordenadas de celda que puede mandar un cliente (planeta de hasta 384, nave y nodriza por encima) */
	static inline var COORD_MAX = 4096;
	static inline var Z_MAX = 512;

	/** casillas de bloques: cantidad, y por casilla el bloque global (0 = vacia) y su cantidad */
	static function writeSlots( w : NetWriter, t : Array<Null<{ k : Int, n : Int }>> ) {
		w.uint(t.length);
		for( s in t ) {
			if( s == null || s.n <= 0 ) { w.uint(0); continue; }
			w.uint(s.k);
			w.uint(s.n);
		}
	}

	static function readSlots( r : NetReader ) : Array<Null<{ k : Int, n : Int }>> {
		var n = r.count(256, 1);
		var out : Array<Null<{ k : Int, n : Int }>> = [];
		for( _ in 0...n ) {
			var k = r.uintIn(0, 0xFFFF);
			if( k == 0 ) { out.push(null); continue; }
			var c = r.uintIn(1, 1 << 20);
			out.push({ k : k, n : c });
		}
		return out;
	}

	static function writeInv( w : NetWriter, i : NetInv ) {
		writeSlots(w, i.t);
		w.uint(i.charges.length);
		for( c in i.charges ) { w.uint(c.c); w.uint(c.n); }
	}

	static function readInv( r : NetReader ) : NetInv {
		var t = readSlots(r);
		var n = r.count(16, 2);
		var charges = [for( _ in 0...n ) { var c = r.uintIn(0, 15); var k = r.uintIn(0, 1 << 20); { c : c, n : k }; }];
		return { t : t, charges : charges };
	}

	static function writeLoot( w : NetWriter, l : NetLoot ) {
		w.uint(l.id); w.float(l.x); w.float(l.y); w.float(l.z); w.float(l.vx); w.float(l.vy); w.float(l.vz);
		w.uint(l.gi); w.uint(l.n); w.float(l.delay); w.bool(l.container);
	}

	static function readLoot( r : NetReader ) : NetLoot {
		var id = r.uint(); var x = r.floatIn(-1e5, 1e5); var y = r.floatIn(-1e5, 1e5); var z = r.floatIn(-1e3, 1e4);
		var vx = r.floatIn(-100, 100); var vy = r.floatIn(-100, 100); var vz = r.floatIn(-100, 100);
		var gi = r.uintIn(0, 0xFFFF); var n = r.uintIn(0, 1 << 20); var delay = r.floatIn(0, 1000); var c = r.bool();
		return { id : id, x : x, y : y, z : z, vx : vx, vy : vy, vz : vz, gi : gi, n : n, delay : delay, container : c };
	}

	static function writePlayer( w : NetWriter, p : NetPlayer ) {
		w.uint(p.id);
		text(w, p.name, NAME_MAX + 8);
		w.uint(p.role);
		w.uint(p.grants);
		w.uint(p.bonus);
		text(w, p.place, 64);
	}

	static function readPlayer( r : NetReader ) : NetPlayer {
		var id = r.uint();
		var name = r.string(NAME_MAX + 8);
		var role = r.uintIn(0, Role.MAX);
		var grants = r.uintIn(0, Grant.ALL);
		var bonus = r.uintIn(0, Licenses.BONUS_MAX);
		var place = r.string(64);
		return { id : id, name : name, role : role, grants : grants, bonus : bonus, place : place };
	}

	/** el escritor de encodeClient / encodeServer, reutilizado (cambio del port: un buffer nuevo que crecia en cada mensaje); solo
	    desde el hilo principal, como todo el multijugador */
	static var writer = new NetWriter(1024);

	public static function encodeClient( m : ClientMsg ) : Bytes {
		var w = writer;
		w.reset();
		w.byte(Type.enumIndex(m));
		switch( m ) {
		case CHello(proto, version, content, eph):
			w.uint(proto); w.string(version); w.string(content); w.raw(eph);
		case CLogin(pk, sig, pseudo, password, tuto):
			w.raw(pk); w.raw(sig); text(w, pseudo, NAME_MAX); text(w, password, PASSWORD_MAX); w.int(tuto);
		case CPing(t):
			w.double(t);
		case CTalk(chan, to, msg):
			w.uint(chan); w.int(to); text(w, msg, CHAT_MAX);
		case CAdmin(op, target, arg):
			w.uint(op); w.int(target); text(w, arg, 64);
		case CSetMode(creative):
			w.bool(creative);
		case CBye:
		case CNewGame(tuto):
			w.bool(tuto);
		case CLand(galaxy, pid):
			w.string(galaxy); w.uint(pid);
		case CTakeoff:
		case CState(s):
			writeState(w, s);
		case CBreak(seq, x, y, z, gi):
			w.uint(seq); w.uint(x); w.uint(y); w.uint(z); w.uint(gi);
		case CPlace(seq, x, y, z, gi, level, slot):
			w.uint(seq); w.uint(x); w.uint(y); w.uint(z); w.uint(gi); w.uint(level); w.uint(slot);
		case CAccess(pid, serverVisit):
			w.uint(pid); w.bool(serverVisit);
		case CInvite(pid, target):
			w.uint(pid); w.uint(target);
		case CRemoveGuest(pid, pub):
			w.uint(pid); w.string(pub);
		case CTransfer(pid, target):
			w.uint(pid); w.uint(target);
		case CAbandon(pid):
			w.uint(pid);
		case CGetAccess(pid):
			w.uint(pid);
		case CCharge(c):
			w.uint(c);
		case CPick(seq, id):
			w.uint(seq); w.uint(id);
		case CThrow(seq, slot, n):
			w.uint(seq); w.uint(slot); w.uint(n);
		case CInvLayout(seq, inv):
			w.uint(seq); writeInv(w, inv);
		case CDeath(manual):
			w.bool(manual);
		case CCreative(seq, slot, gi, n):
			w.uint(seq); w.uint(slot); w.uint(gi); w.uint(n);
		case CChestOpen(x, y, z):
			w.uint(x); w.uint(y); w.uint(z);
		case CChestMove(x, y, z, ver, chest, inv):
			w.uint(x); w.uint(y); w.uint(z); w.uint(ver); writeSlots(w, chest); writeInv(w, inv);
		case CChestClose:
		case CActivate(x, y, z):
			w.uint(x); w.uint(y); w.uint(z);
		case CEcon(seq, op, a, n):
			w.uint(seq); w.uint(op); w.string(a); w.uint(n);
		case CShipOffset(dx, dy):
			w.int(dx); w.int(dy);
		case CShipSet(seq, x, y, z, expect, gi, slot):
			w.uint(seq); w.uint(x); w.uint(y); w.uint(z); w.uint(expect); w.uint(gi); w.uint(slot);
		case CShipCraft(x, y, z):
			w.uint(x); w.uint(y); w.uint(z);
		case CStorage(seq, store, inv):
			w.uint(seq); writeInv(w, store); writeInv(w, inv);
		case CSaveShip(seq, ship, inv):
			w.uint(seq); w.bytes(ship); writeInv(w, inv);
		case CShipMove(x, y):
			w.uint(x); w.uint(y);
		case CAdminUid(op, uid, arg):
			w.uint(op); text(w, uid, 16); text(w, arg, 64);
		case CAdminQuery(q, arg):
			w.uint(q); text(w, arg, 80);
		case CDied(cause):
			w.uint(cause);
		case CLeaveAccess(galaxy, pid):
			w.string(galaxy); w.uint(pid);
		case CWhere(where):
			w.uint(where);
		case CStaffJoin(target):
			w.uint(target);
		case CHide(on):
			w.bool(on);
		case CGiftSend(uid, gift, inv):
			w.string(uid); writeSlots(w, gift); writeSlots(w, inv);
		case CGiftClaim(id):
			w.uint(id);
		case CJoinByName(name):
			text(w, name, NAME_MAX + 8);
		case CActive:
		case CMap(m):
			w.uint(m.pos.length);
			for( v in m.pos ) w.int(v);
			w.bool(m.ship != null);
			if( m.ship != null ) {
				w.float(m.ship.x); w.float(m.ship.y); w.int(m.ship.sys);
			}
			w.bool(m.robot != null);
			if( m.robot != null ) {
				w.float(m.robot.x); w.float(m.robot.y);
			}
			w.double(m.traveled);
			w.bool(m.mother != null);
			if( m.mother != null ) {
				w.float(m.mother.x); w.float(m.mother.y); w.float(m.mother.z); w.float(m.mother.yaw); w.float(m.mother.pitch);
			}
		case CLife(v):
			w.uint(v);
		case CKub(op, key, n):
			w.uint(op); text(w, key, KUB_KEY_MAX); w.uint(n);
		case CTuto(step):
			w.uint(step);
		case CSignSet(x, y, z, l1, l2, l3):
			w.uint(x); w.uint(y); w.uint(z); text(w, l1, SIGN_LINE_READ); text(w, l2, SIGN_LINE_READ); text(w, l3, SIGN_LINE_READ);
		}
		return w.getBytes();
	}

	/** los campos se leen en variables, en orden: Haxe no asegura el orden en que se evaluan los argumentos de una llamada */
	public static function decodeClient( b : Bytes ) : ClientMsg {
		var r = new NetReader(b);
		var m = switch( r.byte() ) {
		case 0:
			var proto = r.uint(); var version = r.string(32); var content = r.string(64); var eph = r.raw(Nacl.DH);
			CHello(proto, version, content, eph);
		case 1:
			var pk = r.raw(Nacl.SIGN_PK); var sig = r.raw(Nacl.SIGNATURE); var pseudo = r.string(NAME_MAX);
			var password = r.string(PASSWORD_MAX); var tuto = r.intIn(-1, 1);
			CLogin(pk, sig, pseudo, password, tuto);
		case 2: CPing(r.double());
		case 3:
			var chan = r.uintIn(0, ChatChan.MAX); var to = r.int(); var msg = r.string(CHAT_MAX);
			CTalk(chan, to, msg);
		case 4:
			var op = r.uintIn(0, AdminOp.MAX); var target = r.int(); var arg = r.string(64);
			CAdmin(op, target, arg);
		case 5: CSetMode(r.bool());
		case 6: CBye;
		case 7: CNewGame(r.bool());
		case 8:
			var g = r.string(16); var pid = r.uintIn(0, 1 << 20);
			CLand(g, pid);
		case 9: CTakeoff;
		case 10: CState(readState(r));
		case 11:
			var seq = r.uint(); var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX); var gi = r.uintIn(0, 0xFFFF);
			CBreak(seq, x, y, z, gi);
		case 12:
			var seq = r.uint(); var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX); var gi = r.uintIn(1, 0xFFFF);
			var level = r.uintIn(0, 15); var slot = r.uintIn(0, 255);
			CPlace(seq, x, y, z, gi, level, slot);
		case 13:
			var pid = r.uintIn(0, 1 << 20); var sv = r.bool();
			CAccess(pid, sv);
		case 14:
			var pid = r.uintIn(0, 1 << 20); var t = r.uint();
			CInvite(pid, t);
		case 15:
			var pid = r.uintIn(0, 1 << 20); var pub = r.string(16);
			CRemoveGuest(pid, pub);
		case 16:
			var pid = r.uintIn(0, 1 << 20); var t = r.uint();
			CTransfer(pid, t);
		case 17: CAbandon(r.uintIn(0, 1 << 20));
		case 18: CGetAccess(r.uintIn(0, 1 << 20));
		case 19: CCharge(r.uintIn(0, 15));
		case 20:
			var seq = r.uint(); var id = r.uint();
			CPick(seq, id);
		case 21:
			var seq = r.uint(); var slot = r.uintIn(0, 255); var n = r.uintIn(1, 1 << 20);
			CThrow(seq, slot, n);
		case 22:
			var seq = r.uint(); var inv = readInv(r);
			CInvLayout(seq, inv);
		case 23: CDeath(r.bool());
		case 24:
			var seq = r.uint(); var slot = r.uintIn(0, 255); var gi = r.uintIn(0, 0xFFFF); var n = r.uintIn(0, 1 << 20);
			CCreative(seq, slot, gi, n);
		case 25:
			var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX);
			CChestOpen(x, y, z);
		case 26:
			var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX); var ver = r.uint();
			var chest = readSlots(r); var inv = readInv(r);
			CChestMove(x, y, z, ver, chest, inv);
		case 27: CChestClose;
		case 28:
			var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX);
			CActivate(x, y, z);
		case 29:
			var seq = r.uint(); var op = r.uintIn(0, EconOp.MAX); var a = r.string(64); var n = r.uintIn(0, 1 << 20);
			CEcon(seq, op, a, n);
		case 30:
			// cualquier entero: pilotando, la nave no lleva la cuenta en 0..size y unos minutos de vuelo pasaban de COORD_MAX (el
			// servidor lo lleva al tamano del planeta, ServerItems)
			var dx = r.int(); var dy = r.int();
			CShipOffset(dx, dy);
		case 31:
			var seq = r.uint(); var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX);
			var expect = r.uintIn(0, 0xFFFF); var gi = r.uintIn(0, 0xFFFF); var slot = r.uintIn(0, 255);
			CShipSet(seq, x, y, z, expect, gi, slot);
		case 32:
			var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX);
			CShipCraft(x, y, z);
		case 33:
			var seq = r.uint(); var store = readInv(r); var inv = readInv(r);
			CStorage(seq, store, inv);
		case 34:
			var seq = r.uint(); var ship = r.bytes(SHIP_ZIP_MAX); var inv = readInv(r);
			CSaveShip(seq, ship, inv);
		case 35:
			var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX);
			CShipMove(x, y);
		case 36:
			var op = r.uintIn(0, AdminOp.MAX); var uid = r.string(16); var arg = r.string(64);
			CAdminUid(op, uid, arg);
		case 37:
			var q = r.uintIn(0, AdminQuery.MAX); var arg = r.string(ADMIN_ARG_MAX);
			CAdminQuery(q, arg);
		case 38: CDied(r.uintIn(0, DeathCause.MAX));
		case 39:
			var g = r.string(16); var pid = r.uintIn(0, 1 << 20);
			CLeaveAccess(g, pid);
		case 40: CWhere(r.uintIn(0, ClientPlace.MAX));
		case 41: CStaffJoin(r.uint());
		case 42: CHide(r.bool());
		case 43:
			var uid = r.string(16); var gift = readSlots(r); var inv = readSlots(r);
			if( gift.length != GIFT_SLOTS ) throw new NetReader.NetError("gift slots " + gift.length);
			CGiftSend(uid, gift, inv);
		case 44: CGiftClaim(r.uint());
		case 45: CJoinByName(r.string(NAME_MAX + 8));
		case 46: CActive;
		case 47:
			// numeros finitos (float, double); que sean de su mapa lo mira el servidor (ServerMap)
			var n = r.uintIn(0, 3);
			var pos = [for( _ in 0...n ) r.int()];
			var ship : { x : Float, y : Float, sys : Int } = null;
			if( r.bool() ) {
				var x = r.float(); var y = r.float(); var sys = r.intIn(-1, 1 << 30);
				ship = { x : x, y : y, sys : sys };
			}
			var robot : { x : Float, y : Float } = null;
			if( r.bool() ) {
				var x = r.float(); var y = r.float();
				robot = { x : x, y : y };
			}
			var traveled = r.double();
			var mother : { x : Float, y : Float, z : Float, yaw : Float, pitch : Float } = null;
			if( r.bool() ) {
				var x = r.float(); var y = r.float(); var z = r.float(); var yaw = r.float(); var pitch = r.float();
				mother = { x : x, y : y, z : z, yaw : yaw, pitch : pitch };
			}
			CMap({ pos : pos, ship : ship, robot : robot, traveled : traveled, mother : mother });
		// la que cabe en el cuerpo del jugador la mira el servidor (ServerLife)
		case 48: CLife(r.uintIn(0, LIFE_MAX));
		case 49:
			var op = r.uintIn(0, Kubindex.KubOp.MAX); var key = r.string(KUB_KEY_MAX); var n = r.uintIn(1, KUB_COUNT_MAX);
			CKub(op, key, n);
		case 50: CTuto(r.uintIn(0, TutoSetup.STEP_MAX));
		case 51:
			var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX);
			var l1 = r.string(SIGN_LINE_READ); var l2 = r.string(SIGN_LINE_READ); var l3 = r.string(SIGN_LINE_READ);
			CSignSet(x, y, z, l1, l2, l3);
		case k: throw new NetReader.NetError("unknown client message " + k);
		}
		r.done();
		return m;
	}

	public static function encodeServer( m : ServerMsg ) : Bytes {
		var w = writer;
		w.reset();
		w.byte(Type.enumIndex(m));
		switch( m ) {
		case SServerHello(name, pk, eph, sig, password):
			text(w, name, SERVER_NAME_MAX); w.raw(pk); w.raw(eph); w.raw(sig); w.bool(password);
		case SWelcome(id, name, role, creative, clock, firstTime):
			w.uint(id); text(w, name, NAME_MAX + 8); w.uint(role); w.bool(creative); w.double(clock); w.bool(firstTime);
		case SRefuse(reason, detail):
			w.uint(reason); text(w, detail, NOTICE_MAX);
		case SRecord(data):
			w.bytes(data);
		case SPlanetData(key, seed, biome, size, genVersion, events, shipAt, edits, owner, rights):
			w.string(key); w.int(seed); w.string(biome); w.uint(size); w.uint(genVersion); w.string(events); w.string(shipAt); w.bytes(edits);
			text(w, owner, NAME_MAX + 8); w.uint(rights);
		case SChanges(list):
			w.uint(list.length);
			for( c in list ) { w.uint(c.key); w.uint(c.v); }
		case SSetResult(seq, ok, current):
			w.uint(seq); w.bool(ok); w.uint(current);
		case SStates(list):
			w.uint(list.length);
			for( s in list ) writeState(w, s);
		case SGone(id):
			w.uint(id);
		case SReduceWater:
		case SAccess(pid, serverVisit, guests):
			w.uint(pid); w.bool(serverVisit);
			w.uint(guests.length);
			for( g in guests ) { w.string(g.pub); text(w, g.name, NAME_MAX + 8); w.uint(g.id); }
		case SForeign(list):
			w.uint(list.length);
			for( f in list ) {
				w.string(f.pub); text(w, f.owner, NAME_MAX + 8); w.int(f.seed); w.int(f.startSeed); w.string(f.startBiome); w.uint(f.startSize);
				w.uint(f.gone.length);
				for( g in f.gone ) w.uint(g);
				w.uint(f.planets.length);
				for( p in f.planets ) { w.uint(p.pid); w.uint(p.status); w.bool(p.guest); }
			}
		case SRights(r):
			w.uint(r);
		case SInventory(ack, inv):
			w.uint(ack); writeInv(w, inv);
		case SAddLoot(l):
			writeLoot(w, l);
		case SDeleteLoot(id):
			w.uint(id);
		case SLootCount(id, n):
			w.uint(id); w.uint(n);
		case SLootRest(id, x, y, z):
			w.uint(id); w.float(x); w.float(y); w.float(z);
		case SChest(x, y, z, ver, t, busy):
			w.uint(x); w.uint(y); w.uint(z); w.int(ver); writeSlots(w, t); text(w, busy, NAME_MAX + 8);
		case SHit(dmg):
			w.float(dmg);
		case SBomb(x, y, z):
			w.float(x); w.float(y); w.float(z);
		case SPatch(key, json):
			w.string(key); w.string(json);
		case SShipCells(list):
			w.uint(list.length);
			for( c in list ) { w.uint(c.key); w.uint(c.v); }
		case SServerInfo(name, lan, deathDrop, password, idle, banned):
			text(w, name, SERVER_NAME_MAX); w.bool(lan); w.bool(deathDrop); w.bool(password); w.uint(idle);
			w.uint(banned.length);
			for( b in banned ) { w.string(b.uid); text(w, b.name, NAME_MAX + 8); }
		case SShipMove(x, y):
			w.uint(x); w.uint(y);
		case SKubeDef(i, k):
			w.uint(i); w.string(k.id); w.string(k.name); w.uint(k.shape); w.uint(k.render);
			for( v in k.box ) w.uint(v);
			w.float(k.light); w.float(k.reach); w.bool(k.noCollide); w.bytes(k.faces);
			// protocolo 14: los nombres en cada idioma y la receta si se fabrica
			for( n in k.names ) w.string(n);
			w.bool(k.recipe != null);
			if( k.recipe != null ) {
				w.uint(k.recipe.count);
				w.uint(k.recipe.layers.length);
				for( l in k.recipe.layers ) { w.uint(l.shape); w.uint(l.size); w.string(l.ref); }
			}
		case SKubesEnd(n):
			w.uint(n);
		case SPlanetLost(reason):
			w.string(reason);
		case SPong(t, serverTime):
			w.double(t); w.double(serverTime);
		case SPlayers(list):
			w.uint(list.length);
			for( p in list ) writePlayer(w, p);
		case SUserJoin(p):
			writePlayer(w, p);
		case SUserLeave(id):
			w.uint(id);
		case STalk(from, name, chan, msg):
			w.int(from); text(w, name, NAME_MAX + 8); w.uint(chan); text(w, msg, CHAT_MAX);
		case SNotice(key, args):
			w.string(key);
			var n = args.length < 8 ? args.length : 8;
			w.uint(n);
			for( i in 0...n ) text(w, args[i], NOTICE_MAX);
		case SMode(creative):
			w.bool(creative);
		case SKicked(reason, detail):
			w.uint(reason); text(w, detail, NOTICE_MAX);
		case SAdminPlayers(total, list):
			w.uint(total);
			w.uint(list.length);
			for( p in list ) {
				w.string(p.uid); text(w, p.name, NAME_MAX + 8); w.uint(p.role); w.uint(p.grants); w.uint(p.bonus); w.bool(p.banned); w.bool(p.online); w.double(p.last);
			}
		case SAdminStats(list):
			w.uint(list.length);
			for( st in list ) { w.string(st.k); w.double(st.v); }
		case SAdminHistory(total, list):
			w.uint(total);
			w.uint(list.length);
			for( f in list ) { w.double(f.t); text(w, f.name, NAME_MAX + 8); w.string(f.anomaly); w.string(f.biome); }
		case SHidden(on):
			w.bool(on);
		case SAdminChat(total, list):
			// las listas que salen de la base, con su limite al leerlas
			w.uint(total);
			var n = list.length < ADMIN_CHAT ? list.length : ADMIN_CHAT;
			w.uint(n);
			for( i in 0...n ) writeChatLine(w, list[i]);
		case SChatRules(rules):
			w.uint(rules.length);
			for( r in rules ) { w.string(r.k); w.double(r.v); }
		case SChatReplay(list):
			// los ultimos (los mas nuevos van al final)
			var from = list.length > CHAT_REPLAY ? list.length - CHAT_REPLAY : 0;
			w.uint(list.length - from);
			for( i in from...list.length ) writeChatLine(w, list[i]);
		case SGifts(list):
			var n = list.length < GIFTS_MAX ? list.length : GIFTS_MAX;
			w.uint(n);
			for( i in 0...n ) { var g = list[i]; w.uint(g.id); text(w, g.from, NAME_MAX + 8); w.double(g.t); writeSlots(w, g.items); }
		case SCorrect(kind, x, y, z):
			w.uint(kind); w.float(x); w.float(y); w.float(z);
		case SAdminCheats(total, list):
			// cortado a lo que lee el cliente (case 45 de readServer), como los demas textos y listas
			var n = list.length < ADMIN_CHEATS ? list.length : ADMIN_CHEATS;
			w.uint(total);
			w.uint(n);
			for( i in 0...n ) {
				var c = list[i];
				w.double(c.t); text(w, c.check, 16); text(w, c.name, NAME_MAX + 8); w.double(c.a); w.double(c.b); text(w, c.place, 40);
			}
		case SJoinSpot(x, y, z, yaw):
			w.float(x); w.float(y); w.float(z); w.float(yaw);
		case SJoinGo(target):
			w.uint(target);
		case SSharedKeep(on):
			w.bool(on);
		case SSigns(list):
			var n = list.length < SIGNS_MAX ? list.length : SIGNS_MAX;
			w.uint(n);
			for( i in 0...n ) {
				var g = list[i];
				w.uint(g.x); w.uint(g.y); w.uint(g.z);
				for( k in 0...Sign.LINES ) text(w, k < g.l.length ? g.l[k] : "", Sign.LINE_MAX);
			}
		}
		return w.getBytes();
	}

	public static function decodeServer( b : Bytes ) : ServerMsg {
		var r = new NetReader(b);
		var m = switch( r.byte() ) {
		case 0:
			var name = r.string(SERVER_NAME_MAX); var pk = r.raw(Nacl.SIGN_PK); var eph = r.raw(Nacl.DH);
			var sig = r.raw(Nacl.SIGNATURE); var password = r.bool();
			SServerHello(name, pk, eph, sig, password);
		case 1:
			var id = r.uint(); var name = r.string(NAME_MAX + 8); var role = r.uintIn(0, Role.MAX); var creative = r.bool();
			var clock = r.double(); var firstTime = r.bool();
			SWelcome(id, name, role, creative, clock, firstTime);
		case 2:
			var reason = r.uintIn(0, RefuseReason.MAX); var detail = r.string(NOTICE_MAX);
			SRefuse(reason, detail);
		case 3:
			var t = r.double(); var st = r.double();
			SPong(t, st);
		case 4:
			var n = r.count(PLAYERS_MAX, 4);
			SPlayers([for( _ in 0...n ) readPlayer(r)]);
		case 5: SUserJoin(readPlayer(r));
		case 6: SUserLeave(r.uint());
		case 7:
			var from = r.int(); var name = r.string(NAME_MAX + 8); var chan = r.uintIn(0, ChatChan.MAX); var msg = r.string(CHAT_MAX);
			STalk(from, name, chan, msg);
		case 8:
			var key = r.string(64); var n = r.count(8);
			SNotice(key, [for( _ in 0...n ) r.string(NOTICE_MAX)]);
		case 9: SMode(r.bool());
		case 10:
			var reason = r.uintIn(0, RefuseReason.MAX); var detail = r.string(NOTICE_MAX);
			SKicked(reason, detail);
		case 11: SRecord(r.bytes(Channel.MAX_FRAME));
		case 12:
			var key = r.string(48); var seed = r.int(); var biome = r.string(32); var size = r.uintIn(1, 8); var gv = r.uintIn(0, 1000);
			var events = r.string(200); var shipAt = r.string(200); var edits = r.bytes(EDITS_MAX); var owner = r.string(NAME_MAX + 8);
			var rights = r.uintIn(0, 0xFFFF);
			SPlanetData(key, seed, biome, size, gv, events, shipAt, edits, owner, rights);
		case 13:
			var n = r.count(CHANGES_MAX, 2);
			SChanges([for( _ in 0...n ) { var k = r.uint(); var v = r.uint(); { key : k, v : v }; }]);
		case 14:
			var seq = r.uint(); var ok = r.bool(); var cur = r.uint();
			SSetResult(seq, ok, cur);
		case 15:
			var n = r.count(PLAYERS_MAX, 20);
			SStates([for( _ in 0...n ) readState(r)]);
		case 16: SGone(r.uint());
		case 17: SReduceWater;
		case 18:
			var pid = r.uintIn(0, 1 << 20); var sv = r.bool();
			var n = r.count(PLAYERS_MAX, 3);
			var guests = [for( _ in 0...n ) { var pub = r.string(16); var name = r.string(NAME_MAX + 8); var id = r.uint(); { pub : pub, name : name, id : id }; }];
			SAccess(pid, sv, guests);
		case 19:
			var n = r.count(PLAYERS_MAX, 8);
			var list = [for( _ in 0...n ) {
				var pub = r.string(16); var owner = r.string(NAME_MAX + 8); var seed = r.int(); var ss = r.int(); var sb = r.string(32);
				var sz = r.uintIn(0, 8);
				var ng = r.count(1024, 1);
				var gone = [for( _ in 0...ng ) r.uint()];
				var np = r.count(1024, 3);
				var planets = [for( _ in 0...np ) { var pid = r.uint(); var st = r.uintIn(0, 15); var guest = r.bool(); { pid : pid, status : st, guest : guest }; }];
				{ pub : pub, owner : owner, seed : seed, startSeed : ss, startBiome : sb, startSize : sz, gone : gone, planets : planets };
			}];
			SForeign(list);
		case 20: SPlanetLost(r.string(64));
		case 21: SRights(r.uintIn(0, 0xFFFF));
		case 22:
			var ack = r.uint(); var inv = readInv(r);
			SInventory(ack, inv);
		case 23: SAddLoot(readLoot(r));
		case 24: SDeleteLoot(r.uint());
		case 25:
			var id = r.uint(); var n = r.uint();
			SLootCount(id, n);
		case 26:
			var id = r.uint(); var x = r.floatIn(-1e5, 1e5); var y = r.floatIn(-1e5, 1e5); var z = r.floatIn(-1e3, 1e4);
			SLootRest(id, x, y, z);
		case 27:
			var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX); var ver = r.intIn(-1, 1 << 30);
			var t = readSlots(r); var busy = r.string(NAME_MAX + 8);
			SChest(x, y, z, ver, t, busy);
		case 28: SHit(r.floatIn(0, 10000));
		case 29:
			var x = r.floatIn(-1e5, 1e5); var y = r.floatIn(-1e5, 1e5); var z = r.floatIn(-1e3, 1e4);
			SBomb(x, y, z);
		case 30:
			var key = r.string(16); var json = r.string(PATCH_MAX);
			SPatch(key, json);
		case 31:
			var n = r.count(CHANGES_MAX, 2);
			SShipCells([for( _ in 0...n ) { var k = r.uint(); var v = r.uint(); { key : k, v : v }; }]);
		case 32:
			var name = r.string(SERVER_NAME_MAX); var lan = r.bool(); var dd = r.bool(); var pw = r.bool(); var idle = r.uintIn(0, IDLE_MAX);
			var n = r.count(PLAYERS_MAX, 2);
			var banned = [for( _ in 0...n ) { var uid = r.string(16); var bn = r.string(NAME_MAX + 8); { uid : uid, name : bn }; }];
			SServerInfo(name, lan, dd, pw, idle, banned);
		case 33:
			var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX);
			SShipMove(x, y);
		case 34:
			var i = r.uintIn(0, KubeCore.MAX - 1); var id = r.string(KubeCore.ID_MAX); var name = r.string(KubeCore.NAME_MAX * 4);
			var shape = r.uintIn(0, KubeCore.SHAPES.length - 1); var render = r.uintIn(0, KubeCore.RENDERS.length - 1);
			var box = [for( _ in 0...6 ) r.uintIn(0, KubeCore.SIZE)];
			var light = r.floatIn(0, 15); var reach = r.floatIn(0, 15); var nc = r.bool(); var faces = r.bytes(KubeCore.FACES.length * KubeCore.FACE_BYTES);
			var names = [for( _ in KubeCore.LANGS ) KubeCore.cleanName(r.string(KubeCore.NAME_MAX * 4))];
			var recipe : KubeCore.KubeRecipe = null;
			if( r.bool() ) {
				var count = r.uintIn(1, KubeCore.COUNT_MAX);
				var n = r.uintIn(1, KubeCore.LAYERS_MAX);
				recipe = { count : count, layers : [for( _ in 0...n ) {
					var sh = r.uintIn(0, KubeCore.SQUARE); var size = r.uintIn(1, 4); var ref = r.string(KubeCore.REF_MAX);
					{ shape : sh, size : size, ref : ref };
				}] };
			}
			var k : KubeCore.NetKube = { id : id, name : KubeCore.cleanName(name), names : names, recipe : recipe, shape : shape, render : render, box : box,
				light : light, reach : reach, noCollide : nc, faces : faces };
			if( !KubeCore.valid(k) ) throw new NetReader.NetError("invalid kube");
			SKubeDef(i, k);
		case 35: SKubesEnd(r.uintIn(0, KubeCore.MAX));
		case 36:
			var total = r.uint();
			var n = r.count(ADMIN_PLAYERS, 12);
			SAdminPlayers(total, [for( _ in 0...n ) {
				var uid = r.string(16); var name = r.string(NAME_MAX + 8); var role = r.uintIn(0, Role.MAX); var grants = r.uintIn(0, Grant.ALL);
				var bonus = r.uintIn(0, Licenses.BONUS_MAX); var banned = r.bool(); var online = r.bool(); var last = r.double();
				{ uid : uid, name : name, role : role, grants : grants, bonus : bonus, banned : banned, online : online, last : last };
			}]);
		case 37:
			var n = r.count(ADMIN_STATS, 9);
			SAdminStats([for( _ in 0...n ) { var k = r.string(80); var v = r.double(); { k : k, v : v }; }]);
		case 38:
			var total = r.uint();
			var n = r.count(ADMIN_FINDS, 11);
			SAdminHistory(total, [for( _ in 0...n ) {
				var t = r.double(); var name = r.string(NAME_MAX + 8); var a = r.string(32); var b = r.string(32);
				{ t : t, name : name, anomaly : a, biome : b };
			}]);
		case 39: SHidden(r.bool());
		case 40:
			var total = r.uint();
			var n = r.count(ADMIN_CHAT, 15);
			SAdminChat(total, [for( _ in 0...n ) readChatLine(r)]);
		case 41:
			var n = r.count(CHAT_RULES, 9);
			SChatRules([for( _ in 0...n ) { var k = r.string(32); var v = r.double(); { k : k, v : v }; }]);
		case 42:
			var n = r.count(CHAT_REPLAY, 15);
			SChatReplay([for( _ in 0...n ) readChatLine(r)]);
		case 43:
			var n = r.count(GIFTS_MAX, 5);
			SGifts([for( _ in 0...n ) {
				var id = r.uint(); var from = r.string(NAME_MAX + 8); var t = r.double(); var items = readSlots(r);
				if( items.length != GIFT_SLOTS ) throw new NetReader.NetError("gift slots " + items.length);
				{ id : id, from : from, t : t, items : items };
			}]);
		case 44:
			var kind = r.uintIn(0, CorrectKind.MAX); var x = r.floatIn(-1e5, 1e5); var y = r.floatIn(-1e5, 1e5); var z = r.floatIn(-1e3, 1e4);
			SCorrect(kind, x, y, z);
		case 45:
			var total = r.uint();
			var n = r.count(ADMIN_CHEATS, 27);
			SAdminCheats(total, [for( _ in 0...n ) {
				var t = r.double(); var check = r.string(16); var name = r.string(NAME_MAX + 8); var a = r.double(); var b = r.double();
				var place = r.string(40);
				{ t : t, check : check, name : name, a : a, b : b, place : place };
			}]);
		case 46:
			var x = r.floatIn(0, COORD_MAX); var y = r.floatIn(0, COORD_MAX); var z = r.floatIn(0, Z_MAX); var yaw = wrapAngle(r.float());
			SJoinSpot(x, y, z, yaw);
		case 47: SJoinGo(r.uint());
		case 48: SSharedKeep(r.bool());
		case 49:
			var n = r.count(SIGNS_MAX, 3 + Sign.LINES);
			SSigns([for( _ in 0...n ) {
				var x = r.uintIn(0, COORD_MAX); var y = r.uintIn(0, COORD_MAX); var z = r.uintIn(0, Z_MAX);
				var l = [for( _ in 0...Sign.LINES ) r.string(Sign.LINE_MAX)];
				{ x : x, y : y, z : z, l : l };
			}]);
		case k: throw new NetReader.NetError("unknown server message " + k);
		}
		r.done();
		return m;
	}
}
