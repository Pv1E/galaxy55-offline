import Common;
import Msg;
import SaveData.SaveInfo;
import GameServer.Session;
import Transport;

/** accesos de un planeta (planets.access en JSON, ServerWorlds.readAccess): visita de todo el servidor (solo mirar) y los invitados
    (uid), que construyen, rompen y fabrican como el propietario */
typedef PlanetAccess = { serverVisit : Bool, guests : Array<String> };

/** la galaxia de un jugador para los mapas de los demas (ServerWorlds.galaxyOf): semilla, planeta de inicio, sistemas desaparecidos, su mapa y el pseudo */
typedef ForeignGalaxy = { seed : Int, start : { seed : Int, biome : String, size : Int }, gone : Array<Int>, map : ExpData.ExpInfos, display : String };

/**
 * El mundo compartido del servidor (anadido del port, multijugador): la partida de cada jugador (su SaveInfo, guardado en la
 * base de datos), los planetas cargados (PlanetInstance) y lo que pasa en ellos: aterrizar y despegar, la posicion de cada uno
 * (a los demas del mismo planeta, 20 veces por segundo), romper y poner bloques (comprobado aqui y mandado a todos) y el
 * proceso del mundo, que solo corre en el servidor. Cada segundo se guarda todo junto en una transaccion: tras un corte, nunca
 * queda un bloque roto en un sitio y no en otro.
 */
class ServerWorlds {

	public var server(default, null) : GameServer;
	var db : ServerDb;
	var instances = new Map<String, PlanetInstance>();
	var dirtyRecords = new Map<String, Session>();
	public var items(default, null) : ServerItems;
	public var econ(default, null) : ServerEcon;
	/** el mapa de estrellas de cada uno (UniInfo.pos, ship, robot, traveled: CMap) */
	public var map(default, null) : ServerMap;
	/** la vida de cada uno (SaveInfo.life: CLife) */
	public var life(default, null) : ServerLife;
	/** pruebas (port/headless/NetTest.hx): semilla de todas las partidas nuevas, para tener siempre el mismo terreno */
	public static var fixedSeed : Null<Int> = null;
	var tickAcc = 0.;
	var commitAcc = 0.;
	/** diagnostico (--mpprof, tambien en el servidor dedicado): generar, los pasos del mundo y el commit de mas de 30 ms */
	public static var prof = Sys.args().indexOf("--mpprof") >= 0;
	/** planetas cuya generacion ha fallado, ya apuntados en el registro */
	var reported = new Map<String, Bool>();
	/** planetas cuyo paso esta fallando (tick): los pasos fallados seguidos; el primero ya esta en el registro */
	var tickFailing = new Map<String, Int>();
	static inline var TICK = 0.05;
	static inline var COMMIT = 1.;
	/** un planeta vacio se descarga al cabo de (s) */
	static inline var UNLOAD = 60.;
	/** distancia maxima (bloques) entre un jugador y la celda que rompe o pone */
	static inline var REACH = 10.;
	/**
	 * lo que se toma de la partida del juego sin que de nada (clientRecord), como mucho: la Base de datos ESCorp en JSON (una
	 * partida muy larga, con muchos kubes del editor, se queda en unas decenas de KiB)
	 */
	static inline var KUB_MAX = 256 << 10;
	/**
	 * el sitio dentro de la nave nodriza que manda el juego (SaveInfo.inMother), como mucho (x e y): la Hades (mothership.bin, 347
	 * bloques de largo) ocupa 3 trozos, la generada 1. El servidor no carga la nave: el juego vuelve a mirar su mundo exacto
	 * (GameView) y fuera de el aparece en el teletransportador
	 */
	static inline var MOTHER_MAX = 4 << Const.BITS;

	public function new( server : GameServer, db : ServerDb ) {
		this.server = server;
		this.db = db;
		items = new ServerItems(this, server, db);
		econ = new ServerEcon(this, server);
		map = new ServerMap(this);
		life = new ServerLife(this);
	}

	// ---------------------------------------------------------------- partidas de los jugadores

	/** al entrar: su partida, o null si es nuevo (espera CNewGame) */
	public function onLogin( s : Session ) : Bool {
		if( s.record == null ) {
			var row = db.getPlayer(s.uid);
			if( row == null || row.record == "" ) return false;
			try s.record = SaveData.parse(haxe.Json.parse(row.record), s.uid) catch( e : Dynamic ) s.record = null;
			if( s.record == null ) {
				server.files.log("unreadable game of " + s.display + ": starting a new one");
				return false;
			}
			settleEdits(s);
		}
		// lo que se quedo en una cantina de la nave sin su bloque (hangar de antes de ShipChests): vuelve como regalo
		server.gifts.recoverShipChests(s);
		syncDropOption(s);
		sendRecord(s);
		items.sendInv(s);
		sendForeign(s);
		return true;
	}

	function newGame( s : Session, tuto : Bool ) {
		if( s.record != null ) return;
		var seed = fixedSeed != null ? fixedSeed : 1 + SecureRandom.int(999998);
		s.record = TutoSetup.newGame(s.display, seed, tuto);
		s.ship = null;
		s.record.dropOnDeath = server.files.options.deathDrop;
		saveRecord(s);
		server.files.log(s.display + " starts in sector " + seed + (tuto ? " with the tutorial" : ""));
		sendRecord(s);
		items.sendInv(s);
		sendForeign(s);
		welcomeNew(s, tuto);
	}


	/**
	 * Crear una partida multijugador desde una partida guardada (anadido del port): la partida del anfitrion pasa a ser la suya
	 * en este servidor. Los cambios de sus planetas se pasan al servidor al visitarlos (planetRow); aqui, las cantinas de los
	 * planetas (planet_chests). Los contenedores del equipo que quedaban en sus planetas no se pasan.
	 */
	public function importHost( s : Session, save : SaveInfo ) {
		var info : SaveInfo = SaveData.parse(haxe.Json.parse(haxe.Json.stringify(save)), s.uid);
		if( info == null ) return;
		var ship = [];
		db.begin();
		if( info.chests != null )
			for( c in info.chests ) {
				if( StringTools.startsWith(c.key, "s:") ) {
					ship.push(c);
					continue;
				}
				var i = c.key.indexOf(":");
				var pid = i > 1 ? Std.parseInt(c.key.substr(1, i - 1)) : null;
				if( c.key.charAt(0) == "p" && pid != null ) db.saveChest(s.uid + ":" + pid, c.key.substr(i + 1), haxe.Json.stringify(c.t));
			}
		db.commit();
		info.chests = ship;
		info.deathDrops = null;
		// los cambios del planeta en el que estaba van con los de los demas planetas visitados (se pasan al visitarlo, planetRow)
		settleEdits(s, info);
		// los kubes del editor de su partida (por su archivo) pasan a los del servidor, que lee la misma carpeta (ServerKubes)
		var raw = info.editorKubes;
		if( raw != null ) {
			KubeSaveData.merge(info, raw, function( n ) {
				var i = n >> 2;
				return i < 0 || i >= raw.ids.length ? null : server.kubes.blockOf(raw.ids[i], n & 3);
			});
			info.editorKubes = null;
		}
		s.record = info;
		syncDropOption(s);
		saveRecord(s);
		server.files.log(s.display + " brings their game " + save.name + " (" + save.id + ")");
	}
	/**
	 * La partida al cliente, sin los cambios de los planetas (cambio del port: iban en el JSON, y los del planeta donde esta se
	 * quedaban ademas en s.record, reescritos en la base en cada commit). Si esta en un planeta, su terreno va justo detras, como al
	 * aterrizar (SPlanetData, empaquetado): el JSON lo dice (planetData) y el cliente espera a tenerlo para empezar
	 */
	function sendRecord( s : Session ) {
		var info = s.record;
		// se fue estando en una cometa: ya no vuelve a ella (Comets.leave), queda en el espacio sobre su sistema
		if( info.comet != null ) {
			Comets.leave(info);
			if( info.uni != null ) info.uni.space = true;
			saveRecord(s);
		}
		// el hangar y la nodriza los dice el cliente al entrar y al salir (CWhere: s.clientPlace) y su partida nunca empieza dentro (el
		// juego guarda la de antes de entrar, sin la marca). Antes se tomaban de la partida del juego: una que las traia (un juego
		// cambiado) se queda fuera, como la dejaba la siguiente partida que mandaba el juego
		if( info.hangar == true || info.mothership == true ) {
			info.hangar = null;
			info.mothership = null;
			saveRecord(s);
		}
		if( settlePlanets(s) ) saveRecord(s);
		var inst : PlanetInstance = null;
		var visit = info.uni != null ? info.uni.visit : null;
		if( info.uni != null && info.uni.space != true ) {
			// en el planeta de otro jugador (uni.visit): se vuelve a el como a uno suyo
			inst = visit != null ? enterVisit(s, visit) : enter(s, ownKey(s, info.uni.planetId), info.uni.planetId);
			if( inst != null ) s.send(SRights(s.rights));
			else {
				// ya no puede estar alli (sin derechos, sin licencia): en el espacio sobre su sistema (antes empezaba en un planeta que
				// el servidor no llevaba)
				info.uni.space = true;
				saveRecord(s);
			}
		}
		if( inst == null && visit != null ) {
			// no vuelve al de otro jugador (ya no puede entrar o ya no existe): en el espacio de su galaxia, como antes de apuntarlo,
			// y en su nave: el sitio de alli no es de ningun planeta suyo
			info.uni.visit = null;
			info.uni.space = true;
			info.px = info.py = info.pz = -1;
			saveRecord(s);
		}
		var out : SaveInfo = Reflect.copy(info);
		out.edits = [];
		if( info.uni != null ) {
			out.uni = Reflect.copy(info.uni);
			out.uni.planets = [for( p in info.uni.planets ) { id : p.id, edits : [], shipAt : p.shipAt, genVersion : p.genVersion, events : p.events, seed : p.seed, biome : p.biome, size : p.size }];
		}
		if( inst != null ) {
			Reflect.setField(out, "planetData", true);
			// en el de otro jugador: su galaxia y su numero, para que el juego lo busque en su mapa (ForeignMap) como al aterrizar
			if( inst.row.galaxy != s.uid ) Reflect.setField(out, "foreignAt", { pub : db.pubOf(inst.row.galaxy), pid : inst.row.pid });
			// lo del planeta en el que esta, como en SPlanetData: su version del generador, sus eventos y el sitio de la nave
			out.genVersion = inst.row.gen;
			out.events = CalendarEvents.decode(inst.row.events);
			out.shipAt = readShipAt(inst.row.shipAt);
		}
		s.send(SRecord(NetZip.packString(haxe.Json.stringify(out))));
		if( inst != null ) {
			s.send(planetData(s, inst));
			sendSharedKeep(s, inst);
		}
	}

	/** el terreno del planeta inst para s (SPlanetData): al entrar estando en el (sendRecord) */
	function planetData( s : Session, inst : PlanetInstance ) : ServerMsg {
		var row = inst.row;
		return SPlanetData(inst.key, row.seed, row.biome, row.size, row.gen, row.events == null ? "" : row.events, row.shipAt, NetZip.packInts(currentEdits(inst)), db.displayOf(row.owner), s.rights);
	}

	// ---------------------------------------------------------------- sauvegarde d'equipement compartida

	/**
	 * row es el planeta principal de su propietario y este tiene encendida su sauvegarde d'equipement (EscorpUpgrades.KEEP_MAIN):
	 * nadie pierde alli el equipo al morir o con Mayus+K, tampoco los demas jugadores (DeathDrops.GearSpot.shared). El principal no
	 * se cede (CTransfer): es de su galaxia y de su propietario. Las cometas, nunca
	 */
	public function sharedKeep( row : ServerDb.PlanetRow ) : Bool {
		if( row.galaxy != row.owner || CometRules.isComet(row.biome) ) return false;
		var main = keptMain(row.owner);
		return main != null && main == row.pid;
	}

	/** detras de SPlanetData, que la quita en el juego: si en inst no se pierde el equipo (sharedKeep) */
	function sendSharedKeep( s : Session, inst : PlanetInstance ) {
		if( sharedKeep(inst.row) ) s.send(SSharedKeep(true));
	}

	/**
	 * La sauvegarde de uid ha podido cambiar (comprada, encendida, apagada, o perdida al cambiar de principal: ServerEcon): a los
	 * que estan en sus planetas, como queda (SSharedKeep)
	 */
	public function sharedKeepChanged( uid : String ) {
		for( inst in instances ) if( inst.row.galaxy == uid ) {
			var on = sharedKeep(inst.row);
			for( p in inst.players ) p.send(SSharedKeep(on));
		}
	}

	/** planeta principal con la sauvegarde encendida de los jugadores desconectados (-1: sin ella), hasta que su partida cambie (commit) */
	var offlineKeeps = new Map<String, Int>();

	/** el planeta principal de uid si tiene encendida su sauvegarde; si no, null. De su partida en memoria o, desconectado, de la base */
	function keptMain( uid : String ) : Null<Int> {
		var rec : SaveInfo = null;
		for( p in server.playing() ) if( p.uid == uid && p.record != null ) rec = p.record;
		// recien desconectado: su partida aun no esta en la base
		var dirty = dirtyRecords.get(uid);
		if( rec == null && dirty != null ) rec = dirty.record;
		if( rec != null ) return keptMainOf(rec);
		var c = offlineKeeps.get(uid);
		if( c != null ) return c < 0 ? null : c;
		var row = db.getPlayer(uid);
		var o : Dynamic = row == null || row.record == "" ? null : try haxe.Json.parse(row.record) catch( e : Dynamic ) null;
		var main = o == null ? null : keptMainOf(SaveData.parse(o, uid));
		offlineKeeps.set(uid, main == null ? -1 : main);
		return main;
	}

	static function keptMainOf( info : SaveInfo ) : Null<Int> {
		return info != null && EscorpUpgrades.isOn(info, EscorpUpgrades.KEEP_MAIN) ? info.uni.main : null;
	}

	/**
	 * Los cambios de terreno que quedan en la partida (info, la de s si no se da) estan donde se pasan al servidor la primera vez
	 * que se visita cada planeta (planetRow): los de los planetas visitados en uni.planets; los del planeta en el que estaba (los
	 * de una partida solo traida al servidor, o los que el servidor de antes copiaba en s.record al entrar) van alli tambien, o se
	 * quitan si su planeta ya esta en el servidor. Sin esto, tras despegar se quedaban en el planeta equivocado
	 */
	function settleEdits( s : Session, ?info : SaveInfo ) {
		if( info == null ) info = s.record;
		var uni = info.uni;
		if( uni == null ) return;
		var changed = false;
		if( info.edits != null && info.edits.length > 0 ) {
			if( db.getPlanet(ownKey(s, uni.planetId)) == null && !Lambda.exists(uni.planets, p -> p.id == uni.planetId && p.edits != null && p.edits.length > 0) ) {
				uni.planets = uni.planets.filter(p -> p.id != uni.planetId);
				uni.planets.push({ id : uni.planetId, edits : info.edits, shipAt : info.shipAt, genVersion : info.genVersion, events : info.events });
			}
			info.edits = [];
			changed = true;
		}
		for( p in uni.planets )
			if( p.edits != null && p.edits.length > 0 && db.getPlanet(ownKey(s, p.id)) != null ) {
				p.edits = [];
				changed = true;
			}
		if( changed && info == s.record ) saveRecord(s);
	}

	/**
	 * Los planetas visitados de su galaxia (uni.planets) con lo de su fila, que hace fe: la version del generador, los eventos del
	 * calendario y el sitio de la nave. Antes se tomaban de la partida del juego, que no manda los eventos (SaveData.forServer): cada
	 * partida guardada los borraba, y tras volver a entrar sus kubes de evento ya no salian en la Base de datos ESCorp. Los que aun no
	 * tienen fila (de una partida solo, sin pisar desde entonces) se quedan como estan. true si ha cambiado algo
	 */
	function settlePlanets( s : Session ) : Bool {
		var uni = s.record.uni;
		if( uni == null ) return false;
		var changed = false;
		for( p in uni.planets ) {
			var row = db.getPlanet(ownKey(s, p.id));
			if( row != null && fromRow(p, row) ) changed = true;
		}
		return changed;
	}

	/** lo de su fila (settlePlanets) en el planeta visitado p; el bioma con el que se genero, si no lo tenia. true si ha cambiado */
	static function fromRow( p : SaveData.UniPlanet, row : ServerDb.PlanetRow ) : Bool {
		var at = readShipAt(row.shipAt), events = CalendarEvents.decode(row.events);
		var same = p.genVersion == row.gen && (p.shipAt == null ? at == null : at != null && p.shipAt.x == at.x && p.shipAt.y == at.y)
			&& p.events != null && p.events.join(",") == events.join(",") && p.seed != null;
		if( same ) return false;
		p.genVersion = row.gen;
		p.shipAt = at;
		p.events = events;
		if( p.seed == null ) {
			p.seed = row.seed;
			p.biome = row.biome;
			p.size = row.size;
		}
		return true;
	}

	/**
	 * s llega al planeta arrive de su galaxia (land, cometLand, Rejoindre): como hace el juego (GalaxyApp.landOnPlanet), el que deja
	 * (uni.planetId, con licencia; una cometa no la tiene) pasa a los visitados (uni.planets) con lo de su fila, y arrive sale de ellos
	 * (lo de una partida solo ya esta en su fila: planetRow). Sin fila (el planeta actual de una partida solo, aun sin pisar en el
	 * servidor) entra con lo de la partida, que aun es el suyo: se generara como entonces. Nunca se tiran cambios que aun no estan en
	 * el servidor. Antes la lista se tomaba del juego, sin los eventos
	 */
	function planetLeft( s : Session, arrive : Int ) {
		var info = s.record, uni = s.record.uni;
		var left = uni.planetId;
		if( left != arrive && left % 10 != Comets.ID && Licenses.has(uni, left) ) {
			var row = db.getPlanet(ownKey(s, left));
			var p = Lambda.find(uni.planets, q -> q.id == left);
			if( p == null ) {
				p = row != null ? { id : left, edits : [] } : { id : left, edits : [], shipAt : info.shipAt, genVersion : SaveData.genVersion(info.genVersion),
					events : info.events, seed : info.seed, biome : info.biome, size : info.sizeChunks };
				uni.planets.push(p);
			}
			if( row != null ) fromRow(p, row);
		}
		uni.planets = uni.planets.filter(p -> p.id != arrive || (p.edits != null && p.edits.length > 0));
	}

	/** la partida de s ha cambiado: se guarda en el siguiente commit */
	public inline function markRecord( s : Session ) saveRecord(s);

	/**
	 * La opcion del servidor de perder el equipo (ServerOptions.deathDrop) pasa a la partida del jugador (SaveInfo.dropOnDeath):
	 * el cliente la mira para las mejoras de la ESCorp que la necesitan (EscorpUpgrades.shown: sin ella no se ven ni se
	 * venden) y para la barra (las bouees). Al entrar, al traer su partida y cuando un gestionnaire la cambia (GameServer.admin,
	 * que manda tambien SPatch "dropOnDeath")
	 */
	public function syncDropOption( s : Session ) {
		if( s.record == null || s.record.dropOnDeath == server.files.options.deathDrop ) return;
		s.record.dropOnDeath = server.files.options.deathDrop;
		saveRecord(s);
	}

	function saveRecord( s : Session ) {
		if( s.record == null ) return;
		dirtyRecords.set(s.uid, s);
	}

	/** como mucho cada cuanto (s) se escribe una partida por lo que cambia a menudo (lazyRecord) */
	static inline var LAZY_SAVE = 30.;
	/** partidas cambiadas solo en lo que cambia a menudo, aun sin marcar: uid => su sesion y desde cuando (MonoClock) */
	var lazyRecords = new Map<String, { s : Session, since : Float }>();

	/**
	 * La partida de s ha cambiado en algo que su juego dice a menudo (el mapa de estrellas: CMap, ServerMap; la vida: CLife, ServerLife,
	 * y las bombas): ya esta en s.record, pero no se marca cada vez (commit reescribe toda la partida en la base). Va con la siguiente
	 * escritura de su partida por otra cosa, como mucho LAZY_SAVE s despues (commit) y siempre al salir (onLeave) o al parar el servidor
	 * (close). Lo que lee s.record (Rejoindre, aterrizar) lo tiene ya
	 */
	public function lazyRecord( s : Session ) {
		if( s.record != null && !lazyRecords.exists(s.uid) ) lazyRecords.set(s.uid, { s : s, since : MonoClock.now() });
	}

	/** las partidas de lazyRecord que toca escribir (all: todas): marcadas, y fuera de la lista */
	function settleLazy( all : Bool ) {
		var now = MonoClock.now();
		for( uid in [for( k in lazyRecords.keys() ) k] ) {
			var l = lazyRecords.get(uid);
			if( !all && !dirtyRecords.exists(uid) && now - l.since < LAZY_SAVE ) continue;
			lazyRecords.remove(uid);
			saveRecord(l.s);
		}
	}

	/**
	 * El sitio de su partida (px, py, pz, yaw, pitch) es el que ve el servidor: su ultimo estado (CState, ya mirado por el
	 * anti-triche), a pie o en su nave, en un planeta suyo o al que ha ido (uni.visit). Se toma en cada guardado de la partida
	 * (commit), al irse al hangar o a la nodriza (CWhere) y al salir (onLeave). Antes solo valia el de la partida que manda el
	 * juego (cada 2 minutos, F5, al despegar): echado, con la conexion cortada o la pestana cerrada, volvia a ese sitio viejo.
	 * false si no lo sabe: en el espacio, en el hangar o la nodriza, en un planeta de otra galaxia (Rejoindre), muerto por el
	 * anti-triche o recien llegado sin estado aun (leaveInstance lo borra); entonces vale el de la partida (clientRecord)
	 */
	public function keepPlace( s : Session ) : Bool {
		var r = s.record, p = s.pos;
		if( r == null || p == null || s.instance == null || away(s) || elsewhere(s) || server.cheat.dead(s) ) return false;
		r.px = p.x;
		r.py = p.y;
		r.pz = p.z;
		r.yaw = p.yaw;
		r.pitch = p.pitch;
		r.fly = false;
		return true;
	}

	/** al aterrizar (land, cometLand): en su nave, como hace el juego (GalaxyApp: -1). Si no, hasta su primer estado alli la partida
	    guardaba el sitio del planeta de antes, y echado enseguida volvia a ese sitio en el nuevo */
	static function placeAboard( r : SaveInfo ) {
		r.px = r.py = r.pz = -1;
		r.yaw = r.pitch = 0;
		r.fly = false;
	}

	/** la partida de s cambiada desde GameServer (licencias de mas de un gestor): se guarda como las demas */
	public function recordChanged( s : Session ) saveRecord(s);

	/**
	 * La partida que manda el cliente (al guardar, al despegar): solo se toma lo que no da nada, donde esta y lo que ha visto.
	 * Lo demas es del servidor, que lo cambia con sus reglas: inventario y contenedores (ServerItems), creditos, mercado,
	 * contratos y planeta principal (ServerEcon), licencias (land, CAbandon), terreno (planet_edits), modo y tiempo de juego.
	 * La nave (plano del hangar, cambios, cantinas, stockage y sueltos) es de ServerShip; las cometas, de cometLand. Tambien lo
	 * lleva el servidor, ya no se toma: en el espacio o en un planeta (uni.space: takeoff, land), los planetas visitados
	 * (uni.planets: planetLeft), el sitio en el mapa al aterrizar (land), el hangar y la nodriza (CWhere: s.clientPlace, keepMother),
	 * el tutorial (TutoSetup.newGame), cuando se guardo (persist), el mapa de estrellas (CMap: ServerMap) y la vida (CLife:
	 * ServerLife). Aun del cliente: la Base de datos ESCorp y el paso del tutorial.
	 */
	function clientRecord( s : Session, data : haxe.io.Bytes ) {
		var o : Dynamic;
		// sin los cambios de los planetas (SaveData.forServer) es pequena: inflar mas era un regalo para quien quisiera parar el
		// servidor (16 MiB de ceros por mensaje). Una que pase no se toma, y se dice en el registro
		try o = haxe.Json.parse(NetZip.unpackString(data, Msg.RECORD_MAX)) catch( e : Dynamic ) {
			server.files.log("game sent by " + s.display + " not taken (" + e + ")");
			return;
		}
		var info = SaveData.parse(o, s.uid);
		var r = s.record;
		if( info == null || r == null ) return;
		// en el planeta de otro jugador al que ha ido (land: uni.visit) el sitio se guarda como en los suyos, y al volver entra en
		// el. En uno de otra galaxia que no es ese (Rejoindre de los moderadores) su partida sigue en su galaxia (al volver, en el
		// espacio): el sitio de alli no es el de su partida y se queda el de antes (antes se tomaba, y al volver el juego cargaba el
		// planeta de la partida con ese sitio, que podia caer fuera de el)
		var foreign = elsewhere(s);
		// el sitio: el que ve el servidor (keepPlace), no el de la partida. Solo si no lo sabe, el de la partida, con el anti-triche
		// (recordPlace: en el hangar o la nodriza, el de antes)
		if( !foreign && !keepPlace(s) ) {
			server.cheat.recordPlace(s, info, r);
			r.px = info.px;
			r.py = info.py;
			r.pz = info.pz;
			r.yaw = info.yaw;
			r.pitch = info.pitch;
			r.fly = info.fly;
		}
		// la vida ya no: la dice el juego con CLife (ServerLife), y la pone el servidor al morir. Antes se tomaba de aqui (cada 2 minutos):
		// con la conexion cortada se volvia con la vida de entonces
		// lo que no da nada pero se guarda: con mas de lo que deja una partida, se queda lo de antes. Antes se tomaba tal cual, hasta
		// 2 MiB (Msg.RECORD_MAX) en cada partida guardada
		if( info.kub == null || haxe.Json.stringify(info.kub).length <= KUB_MAX ) r.kub = withServerCrafts(info.kub, r.kub);
		else server.files.log("ESCorp database sent by " + s.display + " not taken (too big)");
		// el tutorial: sus pasos los lleva el cliente (no dan nada); se acaba o se pasa solo con CEcon (el envio lo da el servidor),
		// no se vuelve a el, y donde estan sus bloques (spots) los pone el servidor (seedTutorial). Antes, mientras no los tenia, se
		// tomaban los del juego: cualquier lista de enteros, y el servidor ya no ponia los bloques
		if( r.tuto != null && info.tuto != null ) {
			info.tuto.spots = r.tuto.spots;
			r.tuto = info.tuto;
		}
		var ru = r.uni;
		// dentro de la nodriza llegando del mapa (keepMother): el sitio exacto que guarda el juego, si puede ser de su mundo; si no, el
		// que ya tenia (al entrar, el teletransportador de su nave)
		if( s.clientPlace == WMother && ru != null && ru.space == true && motherSpot(info.inMother) )
			r.inMother = { x : info.inMother.x, y : info.inMother.y, z : info.inMother.z, yaw : info.inMother.yaw, pitch : info.inMother.pitch };
		// el mapa (pos, ship, robot, traveled) ya no: lo dice el juego con CMap (ServerMap) y lo pone el servidor al aterrizar y con
		// Rejoindre. Antes se tomaba de aqui (cada 2 minutos): con la conexion cortada en el mapa se volvia a un sitio viejo
		saveRecord(s);
	}

	/**
	 * La Base de datos ESCorp del juego con lo fabricado que lleva el servidor. En multijugador fabrica el servidor (CShipCraft:
	 * ServerShip.craft apunta Kubindex.crafted) y el juego no apunta nada: las veces de cada receta (crafts) y lo que han dado las
	 * recetas al azar (stats.r) son las del servidor (las de una partida solo traida ya estan en ellas). Antes se tomaban las del
	 * juego, las de su entrada: lo fabricado desde entonces se perdia en cada partida mandada
	 */
	static function withServerCrafts( kub : Kubindex.KubInfo, old : Kubindex.KubInfo ) : Kubindex.KubInfo {
		if( old == null ) return kub;
		var rolled = new Map<String, Int>();
		for( st in old.stats ) if( st.r != null ) rolled.set(st.k, st.r);
		if( kub == null ) {
			if( old.crafts.length == 0 && !rolled.iterator().hasNext() ) return null;
			kub = Kubindex.empty();
		}
		kub.crafts = old.crafts;
		// puestos y rotos (p, b), los del juego; r, el del servidor
		var stats : Array<Kubindex.KubStat> = [];
		for( st in kub.stats ) {
			var n : Kubindex.KubStat = { k : st.k, p : st.p, b : st.b };
			if( rolled.exists(st.k) ) n.r = rolled.get(st.k);
			rolled.remove(st.k);
			stats.push(n);
		}
		// las que el juego no tiene: solo salidas de una receta al azar
		for( st in old.stats ) if( rolled.exists(st.k) ) {
			stats.push({ k : st.k, p : st.p, b : st.b, r : rolled.get(st.k) });
			rolled.remove(st.k);
		}
		kub.stats = stats;
		return kub;
	}

	/**
	 * un sitio dentro de la nodriza que puede ser de su mundo: numeros finitos, x e y hasta MOTHER_MAX, z hasta la altura de un
	 * mundo. Que caiga dentro de la de su juego lo vuelve a mirar el juego (GameView)
	 */
	static function motherSpot( p : SaveData.MotherPos ) : Bool {
		if( p == null ) return false;
		for( v in [p.x, p.y, p.z, p.yaw, p.pitch] ) if( !Math.isFinite(v) ) return false;
		return p.x >= 0 && p.x < MOTHER_MAX && p.y >= 0 && p.y < MOTHER_MAX && p.z >= 0 && p.z < WorldData.HEIGHT;
	}

	/**
	 * Dentro de la nave nodriza (SaveInfo.inMother), segun lo que dice el cliente (CWhere: s.clientPlace): llegando del mapa
	 * (uni.space), al volver a entrar se aparece en ella, en el teletransportador de su nave (-1: fuera de su mundo, GameView), o donde
	 * estaba si su juego ya lo ha guardado (clientRecord); en cualquier otro sitio, no. Se quita tambien al aterrizar y al despegar.
	 * Antes se tomaba de la partida del juego (cada 2 minutos, F5): echado o con la conexion cortada al poco de acoplarse, volvia al
	 * mapa. Solo se guarda si cambia
	 */
	public function keepMother( s : Session ) {
		var r = s.record;
		if( r == null ) return;
		var inside = s.clientPlace == WMother && r.uni != null && r.uni.space == true;
		if( inside == (r.inMother != null) ) return;
		r.inMother = inside ? { x : -1, y : -1, z : -1, yaw : 0, pitch : 0 } : null;
		saveRecord(s);
	}

	// ---------------------------------------------------------------- planetas

	inline function ownKey( s : Session, pid : Int ) return s.uid + ":" + pid;

	static function readShipAt( j : String ) : { x : Int, y : Int } {
		if( j == null || j == "" ) return null;
		try {
			var o : Dynamic = haxe.Json.parse(j);
			return { x : Std.int(o.x), y : Std.int(o.y) };
		} catch( e : Dynamic ) return null;
	}

	/**
	 * el planeta pid de la galaxia de s: lo da de alta la primera vez (semilla, bioma y tamano los da el mapa, ExpOffline), con la
	 * version del generador y los eventos del calendario de hoy en el servidor (CalendarEvents, --date): se generara siempre con
	 * ellos. Uno que viene de una partida solo (la del anfitrion), con los suyos
	 */
	function planetRow( s : Session, pid : Int ) : ServerDb.PlanetRow {
		var gkey = ownKey(s, pid);
		var row = db.getPlanet(gkey);
		if( row != null ) return row;
		var uni = s.record.uni;
		if( uni == null ) return null;
		// abandonado (CAbandon): como en solo (Space.canLand) ya no se va a el. Si no, volvia nuevo (menas otra vez) y con licencia
		var d = ExpData.ExpOffline.make(uni.seed, uni.start, null, null, uni.abandoned, uni.gone);
		var f = ExpData.ExpOffline.planet(d, pid);
		if( f == null || f.p.status == ExpData.ExpPlanetStatus.PAbandonned ) return null;
		// licencias: el servidor cuenta los planetas que tiene (tambien los cedidos por otros); con el derecho GLicenses o en una
		// partida creativa, sin limite
		if( !s.has(GLicenses) && s.record.creative != true && ownedCount(s.uid) >= Licenses.max(s.record) ) return null;
		row = { gkey : gkey, owner : s.uid, galaxy : s.uid, pid : pid, seed : f.p.seed, biome : f.p.biome, size : f.p.size,
			gen : gen.Generator.VERSION, shipAt : "", access : "", events : CalendarEvents.encode(CalendarEvents.active()) };
		// lo de una partida solo (la del anfitrion, al hospedarla): el planeta guardado pasa al servidor la primera vez
		var saved : Array<Int> = null;
		for( q in uni.planets ) if( q.id == pid ) {
			// los eventos van con la version: uno visitado antes de guardarlos (null) no tiene ninguno
			if( q.genVersion != null ) {
				row.gen = SaveData.genVersion(q.genVersion);
				row.events = CalendarEvents.encode(q.events);
			}
			if( q.shipAt != null ) row.shipAt = haxe.Json.stringify(q.shipAt);
			saved = q.edits;
		}
		// el planeta actual de la partida: como los visitados, con su version, sus eventos y el sitio de la nave aunque no tenga
		// cambios (antes solo con cambios: sin ellos salia con la version y los eventos de ahora). En el espacio y sin su licencia
		// (partida nueva, aun sin aterrizar) es uno nuevo, como en solo (GalaxyApp.landOnPlanet)
		var edited = s.record.edits != null && s.record.edits.length > 0;
		if( uni.planetId == pid && (edited || uni.space != true || Licenses.has(uni, pid)) ) {
			if( edited ) saved = s.record.edits;
			row.gen = SaveData.genVersion(s.record.genVersion);
			row.events = CalendarEvents.encode(s.record.events);
			if( s.record.shipAt != null ) row.shipAt = haxe.Json.stringify(s.record.shipAt);
		}
		db.begin();
		db.putPlanet(row);
		if( saved != null && saved.length > 0 ) importEdits(row, saved);
		db.commit();
		// ya estan en el servidor: fuera de la partida (no se reescriben en cada commit ni vuelven a un planeta abandonado)
		if( saved != null && saved.length > 0 ) {
			for( q in uni.planets ) if( q.id == pid ) q.edits = [];
			if( uni.planetId == pid ) s.record.edits = [];
			saveRecord(s);
		}
		return row;
	}

	/** los cambios de una partida solo, a los trozos del servidor */
	function importEdits( row : ServerDb.PlanetRow, flat : Array<Int> ) {
		var size = row.size << Const.BITS;
		var chunks = new Map<Int, Array<Int>>();
		var i = 0;
		while( i + 1 < flat.length ) {
			var k = flat[i], v = flat[i + 1];
			i += 2;
			var col = k >> WorldData.ZBITS;
			var c = k < 0 ? -1 : ((col % size) >> 4) | ((Std.int(col / size) >> 4) << 8);
			var l = chunks.get(c);
			if( l == null ) chunks.set(c, l = []);
			l.push(k);
			l.push(v);
		}
		for( c => l in chunks ) db.saveEditChunk(row.gkey, c, l);
	}

	function ownedCount( uid : String ) : Int {
		var n = 0;
		for( p in db.allPlanets() ) if( p.owner == uid ) n++;
		return n;
	}

	function instance( gkey : String, row : ServerDb.PlanetRow ) : PlanetInstance {
		var inst = instances.get(gkey);
		if( inst != null ) return inst;
		var created : PlanetInstance = null;
		inst = created = new PlanetInstance(row, db.loadEdits(gkey), function( x, y, z, b ) items.onBreak(created, x, y, z, b, false), function( x, y, z, b ) items.lavaBomb(created, x, y, z));
		items.load(inst);
		instances.set(gkey, inst);
		server.files.log("planet " + gkey + " loaded (" + row.biome + ", " + row.size + ")");
		return inst;
	}

	function currentEdits( inst : PlanetInstance ) : Array<Int> {
		return inst.ready() ? inst.world.editsFlat() : db.loadEdits(inst.key);
	}

	/** s entra en el planeta row; staff: con Rejoindre (CStaffJoin), con los derechos del equipo (rightsIn) */
	function enterRow( s : Session, row : ServerDb.PlanetRow, staff = false ) : PlanetInstance {
		leaveInstance(s);
		var inst = instance(row.gkey, row);
		// el anfitrion genera el planeta en su juego: aqui se espera su terreno (como mucho 60 s, por si no llega)
		if( !inst.ready() && Std.isOfType(s.channel.transport, LocalTransport) && WorldData.onGenerated != null )
			inst.hostWaitUntil = MonoClock.now() + 60;
		planetTalk(s, inst, Msg.TALK_ARRIVE);
		inst.players.push(s);
		items.sendLoots(s, inst);
		s.instance = inst;
		s.where = row.gkey;
		s.staffJoin = staff ? row.gkey : null;
		server.cheat.onPlanet(s);
		s.rights = rightsIn(s, inst.row);
		server.whereChanged(s);
		server.planetReplay(s, row.gkey);
		return inst;
	}

	/** s entra en el planeta pid de su galaxia (al conectarse, si estaba en el) */
	function enter( s : Session, gkey : String, pid : Int ) : PlanetInstance {
		var row = planetRow(s, pid);
		if( row == null || rightsFor(s.uid, row) & REnter == 0 ) return null;
		return enterRow(s, row);
	}

	/** s entra en el planeta gkey de otro jugador (al conectarse, si estaba en el: uni.visit), si aun puede entrar como al aterrizar */
	function enterVisit( s : Session, gkey : String ) : PlanetInstance {
		var row = db.getPlanet(gkey);
		if( row == null || row.galaxy == s.uid || rightsFor(s.uid, row) & REnter == 0 ) return null;
		return enterRow(s, row);
	}

	/** s esta en un planeta de otra galaxia que no es el de su partida (Rejoindre de los moderadores; no uno al que ha ido: uni.visit) */
	function elsewhere( s : Session ) : Bool {
		return s.instance != null && s.instance.row.galaxy != s.uid && (s.record == null || s.record.uni == null || s.record.uni.visit != s.instance.row.gkey);
	}

	/** s deja su planeta; depart: la linea de salida en el chat de los que se quedan (planetTalk); al desconectarse, no (onLeave) */
	function leaveInstance( s : Session, depart = true ) {
		var inst = s.instance;
		if( inst == null ) return;
		// el anfitrion se va antes de tener el terreno: se genera aqui
		if( Std.isOfType(s.channel.transport, LocalTransport) ) inst.hostWaitUntil = 0;
		inst.players.remove(s);
		if( inst.players.length == 0 ) inst.emptySince = MonoClock.now();
		// invisible (GameServer.setHidden): los demas no lo tenian
		if( !s.hidden ) for( o in inst.players ) o.send(SGone(s.id));
		if( depart ) planetTalk(s, inst, Msg.TALK_DEPART);
		items.release(s);
		s.instance = null;
		s.where = "";
		s.pos = null;
		server.cheat.onPlanet(s);
		s.rights = 0;
		s.staffJoin = null;
		s.joinWatch = null;
		server.whereChanged(s);
	}

	/**
	 * la linea gris del chat de los que estan en el planeta inst cuando s llega (aterriza, se conecta en el, Rejoindre) o se va
	 * (despega, lo echan del planeta): Msg.TALK_ARRIVE / TALK_DEPART; al desconectarse, solo la de desconexion (onLeave). s ya no
	 * esta o aun no esta en inst.players: a el no le llega. Un administrador invisible no se anuncia, ni al hacerse invisible o
	 * visible estando alli (GameServer.setHidden). Nada si un administrador las ha quitado (regla del chat ChatRules.PLANET)
	 */
	function planetTalk( s : Session, inst : PlanetInstance, what : String ) {
		if( s.hidden || server.chatLog.rule(ChatRules.PLANET) == 0 ) return;
		for( o in inst.players ) if( o != s ) o.send(STalk(s.id, s.display, CServer, what));
	}

	function land( s : Session, galaxy : String, pid : Int ) {
		// desde una cometa (el juego despega antes, CTakeoff): se deja como al despegar, visitada y borrada. Si no, volver a
		// aterrizar en ella la reutilizaba con su tiempo otra vez entero, e ir a otro sitio dejaba sus cambios en la base
		if( endComet(s) && s.record.uni != null ) s.record.uni.space = true;
		// tutorial en curso: como en solo (Space.canLand) solo se aterriza en su planeta, ni en otro, ni en una cometa, ni en el de otro
		if( s.record.tuto != null && (galaxy != "" || pid != TutoSetup.PLANET) ) {
			s.send(SPlanetLost("mp.land.denied"));
			return;
		}
		if( galaxy == "" && pid % 10 == Comets.ID ) {
			cometLand(s, Std.int(pid / 10));
			return;
		}
		var row : ServerDb.PlanetRow = null;
		if( galaxy == "" ) row = planetRow(s, pid);
		else {
			var g = db.uidOfPub(galaxy);
			if( g != null ) row = db.getPlanet(g + ":" + pid);
		}
		if( row == null || rightsFor(s.uid, row) & REnter == 0 ) {
			s.send(SPlanetLost("mp.land.denied"));
			return;
		}
		var inst = enterRow(s, row);
		if( s.ship != null ) s.ship.clearLoot();
		placeAboard(s.record);
		s.record.inMother = null;
		if( galaxy == "" ) {
			var uni = s.record.uni;
			planetLeft(s, pid);
			uni.planetId = pid;
			uni.space = null;
			uni.visit = null;
			// en el mapa, en ese planeta (como el juego al aterrizar)
			uni.pos = [2, pid];
			uni.ship = null;
			// escanear gasta una licencia (GalaxyApp.landOnPlanet hace lo mismo en su copia); planetRow ya ha mirado que quede. Uno de
			// su galaxia que cedio (CTransfer) es del otro: entra de explorador y no recupera la licencia (el SPatch quita la de su copia)
			if( row.owner == s.uid ) Licenses.claim(s.record, pid);
			saveRecord(s);
			s.send(SPatch("licenses", haxe.Json.stringify({ licenses : uni.licenses, main : uni.main })));
		} else if( s.record.uni != null ) {
			// el de otro jugador: como uno suyo, se apunta en su partida (con su sitio, clientRecord) y al volver entra en el
			s.record.uni.visit = row.gkey;
			s.record.uni.space = null;
			saveRecord(s);
		}
		s.send(SPlanetData(inst.key, row.seed, row.biome, row.size, row.gen, row.events != null ? row.events : "", row.shipAt,
			NetZip.packInts(currentEdits(inst)), server.db.displayOf(row.owner), s.rights));
		sendSharedKeep(s, inst);
		seedTutorial(inst);
	}

	/** la nave del jugador en el servidor (ServerShip): se hace la primera vez que la usa */
	public function shipOf( s : Session ) : ServerShip {
		if( s.ship == null ) s.ship = new ServerShip(s, this);
		return s.ship;
	}

	function takeoff( s : Session ) {
		endComet(s);
		leaveInstance(s);
		if( s.ship != null ) s.ship.clearLoot();
		if( s.record != null && s.record.uni != null ) {
			s.record.uni.space = true;
			s.record.uni.visit = null;
			s.record.inMother = null;
			saveRecord(s);
		}
	}

	/**
	 * Rejoindre (CStaffJoin, moderadores y administradores): s va con su nave al planeta donde esta el jugador t (no a una cometa, ni
	 * si t esta en el espacio o la nodriza; en el hangar, si su nave esta en un planeta), con los derechos del equipo (rightsIn), y
	 * recibe el terreno como al aterrizar. Llega a pie junto a t (SJoinSpot, StaffSpot) si hay sitio; si no, en su nave, como antes.
	 * Su nave se queda donde aterrizan las de todos en ese planeta. Uno de otra galaxia no se apunta en su partida: al volver o al
	 * despegar, en el espacio de la suya. El cliente ya ha dejado donde estaba: si no se puede, al espacio con el motivo
	 * (SPlanetLost), aqui tambien
	 */
	function staffJoin( s : Session, t : Session ) {
		// desde el hangar o la nodriza (el cliente no lo manda): nada cambia
		if( s.clientPlace != WNone ) {
			s.send(SNotice("mp.goto.notnow", []));
			return;
		}
		var reason = !s.isManager() ? "mp.admin.denied"
			: s.record.tuto != null ? "mp.goto.notnow"
			: t == null || t == s || t.hidden || t.instance == null || t.clientPlace == WMother || isComet(t.instance) ? "mp.goto.gone"
			: null;
		// desde una cometa: se deja como al despegar (visitada y borrada)
		endComet(s);
		if( reason != null ) {
			expel(s, reason);
			return;
		}
		var row = t.instance.row;
		var inst = enterRow(s, row, true);
		if( s.ship != null ) s.ship.clearLoot();
		var uni = s.record.uni;
		if( uni != null ) {
			// de su galaxia: como aterrizar en el (sin escanear: ya tiene su fila)
			if( row.galaxy == s.uid ) {
				planetLeft(s, row.pid);
				uni.planetId = row.pid;
				uni.space = null;
			} else uni.space = true;
			uni.visit = null;
			// en el mapa, al despegar de alli, en el sector de su galaxia: como el juego al irse (antes se tomaba de su partida)
			ExpData.ExpOffline.joinSector(uni);
			saveRecord(s);
		}
		// a pie junto a el: el sitio llega antes que el terreno (el juego empieza alli); el anti-triche lo espera alli (joinAt)
		var a = joinAnchor(t);
		var spot = a == null ? null : StaffSpot.find(inst.world, a.x, a.y, a.z);
		if( spot != null ) {
			s.send(SJoinSpot(spot.x, spot.y, spot.z, StaffSpot.yawTo(inst.world.size, spot.x, spot.y, a.x, a.y)));
			server.cheat.joinAt(s, spot.x, spot.y);
		}
		s.joinWatch = { target : t.id, x : a == null ? -1. : a.x, y : a == null ? -1. : a.y, sent : spot != null };
		s.send(planetData(s, inst));
		sendSharedKeep(s, inst);
		server.files.log(s.display + " joins " + t.display + " on " + row.gkey + (s.rights & RVisitor != 0 ? " (look only)" : "")
			+ (spot != null ? " near them" : ""));
	}

	/** Rejoindre: el jugador se ha ido mas lejos que esto del sitio junto al que se buscaba el de s mientras s llegaba: otro sitio */
	static inline var REJOIN = 6.;

	/**
	 * Rejoindre: junto a que se busca el sitio a pie de quien va a ver a t (StaffSpot): donde esta t a pie; en su nave o en el hangar
	 * (al que se va desde ella), al pie del rayo de su nave, por donde baja (CShipOffset y la entrada de su nave; si no cuadra con
	 * donde estaba a bordo, bajo ese sitio); sin estado aun (acaba de llegar: esta en su nave), donde aterrizan las naves del
	 * planeta. null con el planeta aun sin terreno
	 */
	function joinAnchor( t : Session ) : { x : Float, y : Float, z : Float } {
		var inst = t.instance;
		if( inst == null || !inst.ready() ) return null;
		var w = inst.world, size = w.size;
		var p = t.pos;
		if( p != null && t.clientPlace == WNone && p.z < WorldData.SHIP_Z - 1 ) return { x : p.x, y : p.y, z : p.z };
		inline function wrap( v : Int ) return ((v % size) + size) % size;
		var bx : Int, by : Int;
		if( p != null ) {
			bx = Math.floor(p.x);
			by = Math.floor(p.y);
			var e = t.record == null ? null : try ShipData.load(ShipData.current(t.record)).entry catch( err : Dynamic ) null;
			if( e != null ) {
				var ex = t.shipDX + e.x, ey = t.shipDY + e.y;
				var dx = Math.abs(wrap(ex - bx)), dy = Math.abs(wrap(ey - by));
				if( Math.min(dx, size - dx) <= 16 && Math.min(dy, size - dy) <= 16 ) {
					bx = ex;
					by = ey;
				}
			}
		} else {
			var at = readShipAt(inst.row.shipAt);
			if( at == null ) at = w.shipPlace();
			if( at == null ) return null;
			bx = at.x;
			by = at.y;
		}
		bx = wrap(bx);
		by = wrap(by);
		return { x : bx + 0.5, y : by + 0.5, z : w.topCollide(bx, by) };
	}

	/**
	 * Rejoindre: el primer estado de s en el planeta (ya juega alli). Si el jugador al que ha ido a ver se ha ido lejos mientras
	 * cargaba el planeta (o no habia sitio junto a el entonces), s va junto a donde esta ahora (SJoinSpot otra vez; el anti-triche
	 * no lo cuenta, joinMoved). Si sigue sin sitio, se queda donde esta
	 */
	function joinArrived( s : Session ) {
		var j = s.joinWatch;
		s.joinWatch = null;
		var t = server.sessionById(j.target);
		var inst = s.instance;
		if( t == null || t.hidden || inst == null || t.instance != inst || !inst.ready() ) return;
		var a = joinAnchor(t);
		if( a == null ) return;
		if( j.sent ) {
			var size = inst.world.size;
			inline function d( u : Float, v : Float ) {
				var r = Math.abs(u - v) % size;
				return r > size * 0.5 ? size - r : r;
			}
			var dx = d(a.x, j.x), dy = d(a.y, j.y);
			if( Math.sqrt(dx * dx + dy * dy) <= REJOIN ) return;
		}
		var spot = StaffSpot.find(inst.world, a.x, a.y, a.z);
		if( spot == null ) return;
		s.send(SJoinSpot(spot.x, spot.y, spot.z, StaffSpot.yawTo(inst.world.size, spot.x, spot.y, a.x, a.y)));
		server.cheat.joinMoved(s, spot.x, spot.y, spot.z);
		server.files.log(s.display + " joins " + t.display + " where they are now");
	}

	/**
	 * /join pseudo en el chat (CJoinByName, anadido del port): solo los administradores (los moderadores tienen Rejoindre en la
	 * Administracion). El jugador conectado con ese pseudo (GameServer.playersNamed): si esta en el planeta de s, s va a pie junto a
	 * el sin cargar nada (SJoinSpot, como joinArrived; el anti-triche no cuenta el salto, joinMoved); si esta en otro, el cliente va
	 * con Rejoindre (SJoinGo, luego CStaffJoin: staffJoin). Si no se puede, una linea en el chat de s (SNotice "cmd.*"): varios con
	 * ese pseudo, nadie conectado, el mismo, s en el hangar, la nodriza o el tutorial, o el otro en ningun planeta (el espacio, la
	 * nodriza, una cometa o invisible: en la lista de jugadores esta en el espacio, placeFor)
	 */
	function joinByName( s : Session, name : String ) {
		function no( key : String, ?arg : String ) s.send(SNotice(key, arg == null ? [] : [arg]));
		if( s.role != Owner ) {
			no("cmd.adminonly");
			return;
		}
		var l = server.playersNamed(name);
		var t = l.length == 1 ? l[0] : null;
		if( l.length > 1 ) no("cmd.join.many", [for( o in l ) o.display].join(", "));
		else if( t == null ) no("cmd.join.offline", SafeText.clean(name, Msg.NAME_MAX + 8));
		else if( t == s ) no("cmd.join.self");
		else if( s.clientPlace != WNone || s.record.tuto != null ) no("cmd.join.notnow");
		else if( t.hidden || t.instance == null || t.clientPlace == WMother || isComet(t.instance) ) no("cmd.join.noplanet", t.display);
		else if( t.instance != s.instance ) s.send(SJoinGo(t.id));
		else {
			var inst = s.instance;
			var a = joinAnchor(t);
			var spot = a == null ? null : StaffSpot.find(inst.world, a.x, a.y, a.z);
			if( spot == null ) {
				no("cmd.join.nospot", t.display);
				return;
			}
			s.send(SJoinSpot(spot.x, spot.y, spot.z, StaffSpot.yawTo(inst.world.size, spot.x, spot.y, a.x, a.y)));
			server.cheat.joinMoved(s, spot.x, spot.y, spot.z);
			server.files.log(s.display + " joins " + t.display + " on the same planet (/join)");
		}
	}

	public function onLeave( s : Session ) {
		// donde estaba al irse (echado, conexion cortada, pestana cerrada: sin ultima partida del juego), antes de dejar el planeta
		// (leaveInstance borra s.pos): al volver, alli
		if( keepPlace(s) ) saveRecord(s);
		// lo que cambia a menudo y aun no se habia escrito (lazyRecord: el mapa de estrellas, la vida) sale ya, con el commit de abajo
		var lazy = lazyRecords.get(s.uid);
		if( lazy != null && lazy.s == s ) {
			lazyRecords.remove(s.uid);
			saveRecord(s);
		}
		// lo que sigue suelto a bordo pasa a su inventario: si no, se perdia con la sesion (ServerShip.keepLoot)
		if( s.ship != null && s.record != null ) s.ship.keepLoot();
		if( endComet(s) && s.record != null && s.record.uni != null ) s.record.uni.space = true;
		// en uno de otra galaxia que no es el de su partida (Rejoindre): al volver, en el espacio. En el de otro jugador al que ha
		// ido (uni.visit), no: vuelve a el
		if( elsewhere(s) && s.record != null && s.record.uni != null ) {
			s.record.uni.space = true;
			saveRecord(s);
		}
		// se desconecta: a los del planeta les llega la linea de desconexion (SUserLeave), no tambien la de salida del planeta; sin
		// lineas de conexion (regla del chat ChatRules.JOINS), la de salida, o nadie alli veria que se ha ido
		leaveInstance(s, server.chatLog.rule(ChatRules.JOINS) == 0);
		// su partida y lo que ha cambiado en el mundo se guardan ya, juntos: si vuelve a entrar enseguida (antes del commit de cada
		// segundo) leeria una partida vieja, y lo recogido se perderia o lo tirado estaria dos veces
		commit();
	}


	// ---------------------------------------------------------------- cometas (de cada jugador, nunca compartidas)

	static inline function isComet( inst : PlanetInstance ) return inst != null && CometRules.isComet(inst.row.biome);

	/**
	 * Aterrizar en la cometa del sistema sys de su galaxia: solo si el servidor, con su hora (Comets.of, Clock), dice que la hay
	 * ahora y no la ha visitado ya. Es suya y de nadie mas (no esta en la tabla de planetas: nadie puede ir, no gasta licencia)
	 * y su tiempo lo cuenta el servidor (SaveInfo.comet.left, segun la velocidad de su nave).
	 */
	function cometLand( s : Session, sys : Int ) {
		var info = s.record, uni = s.record.uni;
		var d = ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone);
		var sobj : ExpData.ExpSystem = null;
		for( q in d.systems ) if( q.id == sys ) sobj = q;
		var p = sobj == null ? null : Comets.of(uni, sobj);
		if( p == null ) {
			s.send(SPlanetLost("mp.land.denied"));
			return;
		}
		var row : ServerDb.PlanetRow = { gkey : s.uid + ":c" + sys + ":" + p.comet, owner : s.uid, galaxy : s.uid, pid : p.id, seed : p.seed,
			biome : p.biome, size : 1, gen : gen.Generator.VERSION, shipAt : "", access : "" };
		var inst = enterRow(s, row);
		if( s.ship != null ) s.ship.clearLoot();
		placeAboard(info);
		info.inMother = null;
		planetLeft(s, p.id);
		uni.planetId = p.id;
		uni.space = null;
		uni.visit = null;
		uni.pos = [2, p.id];
		uni.ship = null;
		info.comet = { sys : sys, slot : p.comet, left : Comets.dockTime(Hangar.speedOf(ShipData.current(info))) };
		saveRecord(s);
		server.files.log(s.display + " lands on comet " + row.gkey + " (" + p.biome + ")");
		s.send(SPlanetData(inst.key, row.seed, row.biome, row.size, row.gen, "", "", NetZip.packInts(currentEdits(inst)), server.db.displayOf(s.uid), s.rights));
	}

	/** se va de su cometa (despega o se desconecta): ya no vuelve (Comets.leave) y la cometa se borra con sus cambios. true si lo estaba */
	function endComet( s : Session ) : Bool {
		var inst = s.instance;
		if( !isComet(inst) ) return false;
		leaveInstance(s);
		// el hilo que la generaba (si aun no estaba) para: si no, seguia con el cerrojo del generador
		inst.cancel();
		instances.remove(inst.key);
		db.begin();
		db.deletePlanet(inst.key);
		db.commit();
		if( s.record != null ) {
			Comets.leave(s.record);
			saveRecord(s);
		}
		return true;
	}

	/** en su cometa con el tiempo acabado: ya no rompe, no pone ni recoge */
	public function cometOver( s : Session ) : Bool {
		return isComet(s.instance) && s.record != null && s.record.comet != null && s.record.comet.left <= 0;
	}

	// ---------------------------------------------------------------- tutorial

	/**
	 * El planeta del tutorial de un jugador ya generado y aun sin lo suyo: el servidor pone los citronox, el etherium y la bauxita
	 * (TutoSetup.seedPlanet, junto a donde aterriza su nave, como Ship) y le manda tuto.spots. En multijugador el cliente no los
	 * pone (TutoSeed): si no, el servidor no los tendria y no se podrian romper.
	 */
	function seedTutorial( inst : PlanetInstance ) {
		if( !inst.ready() ) return;
		for( s in inst.players ) {
			var info = s.record;
			if( info == null || info.tuto == null || info.tuto.spots != null || inst.row.galaxy != s.uid || inst.row.pid != TutoSetup.PLANET ) continue;
			var w = inst.world, size = w.size;
			var at = readShipAt(inst.row.shipAt), p = w.shipPlace();
			var x = at != null ? ((at.x % size) + size) % size : p != null ? p.x : 14;
			var y = at != null ? ((at.y % size) + size) % size : p != null ? p.y : 12;
			// Ship.groundAt: encima del bloque mas alto de la columna con colision
			var zz = WorldData.HEIGHT - 1;
			while( zz > 0 && !w.collidePoint(x + 0.5, y + 0.5, zz) ) zz--;
			var b = w.block(x, y, zz);
			var gz = Std.int(zz + (b != null && b.size != null ? b.size.z2 : 1)) - 1;
			TutoSetup.seedPlanet(w, info, x, y, gz);
			saveRecord(s);
			s.send(SPatch("tuto", haxe.Json.stringify(info.tuto)));
			server.files.log(s.display + "'s tutorial set up in " + inst.key);
		}
	}

	/** pasar el tutorial (CEcon ESkipTutorial): la partida como si hubiera empezado sin el; su planeta vuelve a estar sin explorar */
	public function skipTutorial( s : Session ) : Bool {
		var info = s.record;
		if( info == null || info.tuto == null ) return false;
		leaveInstance(s);
		var gkey = ownKey(s, TutoSetup.PLANET);
		var inst = instances.get(gkey);
		if( inst != null ) {
			// sus invitados vuelven al espacio, como cuando se les quita el acceso (enforce): si no, se quedaban en un planeta que ya
			// nadie llevaba ni guardaba
			for( p in inst.players.copy() ) expel(p, "mp.planet.removed");
			inst.cancel();
			instances.remove(gkey);
		}
		db.begin();
		db.deletePlanet(gkey);
		db.commit();
		TutoSetup.skip(info);
		s.ship = null;
		saveRecord(s);
		sendRecord(s);
		tutorialOver(s);
		return true;
	}

	// ---------------------------------------------------------------- bienvenida

	/**
	 * Un jugador nuevo en el servidor empieza su partida (CNewGame): sin tutorial, su bienvenida publica ya (GameServer.welcome); con
	 * el, al acabarlo o pasarlo (tutorialOver). Una sola vez por jugador: lo que queda se guarda en la base (meta
	 * ServerDb.WELCOME_KEY + uid), y ni volver a entrar, ni volver a arrancar el servidor, ni otra partida nueva la repiten. Los que
	 * ya jugaban antes de la bienvenida no tienen nada guardado: no se les da nunca, tampoco al acabar un tutorial empezado antes
	 */
	function welcomeNew( s : Session, tuto : Bool ) {
		if( db.meta(ServerDb.WELCOME_KEY + s.uid) != null ) return;
		if( tuto ) setWelcome(s, "1") else welcome(s);
	}

	/** s acaba el tutorial (ServerEcon, EEndTutorial) o lo pasa (skipTutorial): su bienvenida, si la espera */
	public function tutorialOver( s : Session ) {
		if( db.meta(ServerDb.WELCOME_KEY + s.uid) == "1" ) welcome(s);
	}

	function welcome( s : Session ) {
		setWelcome(s, "0");
		server.welcome(s);
	}

	function setWelcome( s : Session, v : String ) {
		db.begin();
		db.setMeta(ServerDb.WELCOME_KEY + s.uid, v);
		db.commit();
	}
	// ---------------------------------------------------------------- accesos

	/**
	 * Los accesos guardados. Los de antes (sin "v": 2) tenian un interruptor de abierto, invitados exploradores o visitantes y lo
	 * que podian hacer los visitantes: se leen sin dar a nadie mas de lo que tenia. Cerrado, nadie; los invitados visitantes (o
	 * todos, con "todos de visita") dejan de serlo, porque ahora todo invitado construye; la visita del servidor ya solo mira
	 */
	static function readAccess( j : String ) : PlanetAccess {
		var a : PlanetAccess = { serverVisit : false, guests : [] };
		if( j == null || j == "" ) return a;
		try {
			var o : Dynamic = haxe.Json.parse(j);
			var old = o.v != 2;
			if( old && o.open != true ) return a;
			a.serverVisit = o.serverVisit == true;
			if( o.guests != null ) for( g in (o.guests : Array<Dynamic>) ) {
				if( old && (o.allVisitors == true || Std.int(g.role) == 1) ) continue;
				var uid = Std.string(old ? g.uid : g);
				if( a.guests.indexOf(uid) < 0 ) a.guests.push(uid);
			}
		} catch( e : Dynamic ) {}
		return a;
	}

	static inline function writeAccess( a : PlanetAccess ) : String return haxe.Json.stringify({ v : 2, serverVisit : a.serverVisit, guests : a.guests });

	/** derechos de uid en el planeta row (Rights): el propietario todo; un invitado como el, salvo ceder y abandonar; con la visita
	    de todo el servidor, los demas solo miran */
	public function rightsFor( uid : String, row : ServerDb.PlanetRow ) : Int {
		if( row.owner == uid ) return Rights.ALL;
		var a = readAccess(row.access);
		if( a.guests.indexOf(uid) >= 0 ) return Rights.EXPLORER;
		if( a.serverVisit ) return (REnter : Int) | (RVisitor : Int);
		return 0;
	}

	/**
	 * derechos de s en el planeta row: los suyos (rightsFor) y, en el que ha ido con Rejoindre (staffJoin), al menos los del equipo:
	 * un administrador hace todo lo de un invitado (construir, romper, cantinas, recoger), un moderador sin acceso solo mira
	 */
	public function rightsIn( s : Session, row : ServerDb.PlanetRow ) : Int {
		var r = rightsFor(s.uid, row);
		if( s.staffJoin != row.gkey ) return r;
		return switch( s.role ) {
		case Owner: r & ROwner != 0 ? r : Rights.EXPLORER;
		case Manager: r & REnter != 0 ? r : (REnter : Int) | (RVisitor : Int);
		default: r;
		}
	}

	/** su papel ha cambiado (GameServer.applyFiles): en el planeta al que fue con Rejoindre, sus derechos con el papel nuevo */
	public function roleChanged( s : Session ) {
		var inst = s.instance;
		if( inst == null || s.staffJoin != inst.row.gkey ) return;
		var r = rightsIn(s, inst.row);
		if( r & REnter == 0 ) expel(s, "mp.planet.removed");
		else if( r != s.rights ) {
			s.rights = r;
			s.send(SRights(r));
		}
	}

	/** uid esta en la lista de invitados del planeta row (CInvite) */
	function isGuest( uid : String, row : ServerDb.PlanetRow ) : Bool return readAccess(row.access).guests.indexOf(uid) >= 0;

	/**
	 * el planeta pid de s como propietario: en su galaxia, o cedido por otro y en el que esta ahora o, desde el mapa (los mensajes
	 * solo llevan el numero), el unico cedido con ese numero si su galaxia no tiene licencia de uno igual
	 */
	function ownedPlanet( s : Session, pid : Int ) : ServerDb.PlanetRow {
		var row = db.getPlanet(ownKey(s, pid));
		if( row != null && row.owner == s.uid ) return row;
		if( s.instance != null && s.instance.row.pid == pid && s.instance.row.owner == s.uid ) return s.instance.row;
		if( s.record == null || Licenses.has(s.record.uni, pid) ) return null;
		var given = [for( p in db.allPlanets() ) if( p.owner == s.uid && p.galaxy != s.uid && p.pid == pid ) p];
		return given.length == 1 ? given[0] : null;
	}

	/**
	 * Un planeta cedido (CTransfer) que abandona quien lo tiene: queda abandonado tambien en la partida del dueno de la galaxia
	 * (Licenses.abandon), este conectado o no. Si no, este lo volvia a escanear nuevo, con sus menas otra vez: en solo un planeta
	 * abandonado no vuelve nunca (Space.canLand)
	 */
	/**
	 * nombres separados por comas para un aviso: los que caben en Msg.NOTICE_MAX y "..." si quedan mas (antes la lista entera:
	 * con muchos jugadores pasaba del limite y el cliente se desconectaba al leerla)
	 */
	public static function nameList( names : Array<String> ) : String {
		var out = "";
		for( i in 0...names.length ) {
			var next = (i == 0 ? "" : ", ") + names[i];
			if( SafeText.length(out + next) > Msg.NOTICE_MAX - 5 ) return out + ", ...";
			out += next;
		}
		return out;
	}

	function abandonInGalaxy( uid : String, pid : Int ) {
		var o = Lambda.find(server.playing(), p -> p.uid == uid && p.record != null);
		var info : SaveInfo = o != null ? o.record : null;
		if( o == null ) {
			var p = db.getPlayer(uid);
			if( p == null || p.record == "" ) return;
			try info = SaveData.parse(haxe.Json.parse(p.record), uid) catch( e : Dynamic ) info = null;
		}
		var uni = info == null ? null : info.uni;
		if( uni == null ) return;
		var f = ExpData.ExpOffline.planet(ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone), pid);
		if( f == null ) return;
		Licenses.abandon(info, f.p, f.s);
		// se fue estando en el (de explorador): al volver, en el espacio
		if( uni.planetId == pid ) uni.space = true;
		if( o != null ) {
			saveRecord(o);
			o.send(SPatch("licenses", haxe.Json.stringify({ licenses : uni.licenses, main : uni.main, abandoned : uni.abandoned, gone : uni.gone })));
		} else {
			db.begin();
			db.setRecord(uid, haxe.Json.stringify(info));
			db.commit();
		}
	}

	/** before: la fila como estaba (si ya se ha cambiado algo, como el propietario al cederlo), para saber a quien le cambia el mapa */
	function saveAccess( row : ServerDb.PlanetRow, a : PlanetAccess, ?before : ServerDb.PlanetRow ) {
		if( before == null ) before = Reflect.copy(row);
		row.access = writeAccess(a);
		db.begin();
		db.putPlanet(row);
		db.commit();
		var inst = instances.get(row.gkey);
		if( inst != null ) inst.row = row;
		enforce(row, before);
	}

	/**
	 * tras cambiar los accesos: derechos al dia de los que estan alli, fuera los que ya no pueden (el propietario les ha quitado
	 * el acceso o la visita del servidor), mapas al dia
	 */
	function enforce( row : ServerDb.PlanetRow, before : ServerDb.PlanetRow ) {
		var inst = instances.get(row.gkey);
		if( inst != null )
			for( p in inst.players.copy() ) {
				// el equipo que ha venido con Rejoindre se queda (rightsIn)
				var r = rightsIn(p, row);
				if( r & REnter == 0 ) expel(p, "mp.planet.removed");
				else if( r != p.rights ) {
					p.rights = r;
					p.send(SRights(r));
				}
			}
		// el mapa de los demas, solo a quienes les cambia lo que pueden hacer en el (antes a todos, y cada mapa cuesta: sendForeign).
		// Pasar a ser invitado o dejar de serlo (NetForeignPlanet.guest, Renunciar) siempre cambia sus derechos
		for( p in server.playing() ) if( rightsFor(p.uid, before) != rightsFor(p.uid, row) ) sendForeign(p);
	}

	/**
	 * p ya no puede estar en el planeta donde esta: al espacio (SPlanetLost con el motivo). Su partida tambien, ya (cambio del port:
	 * antes seguia en el planeta hasta que el cliente guardara, y al volver a entrar enseguida intentaba entrar en el)
	 */
	function expel( p : Session, reason : String ) {
		leaveInstance(p);
		if( p.record != null && p.record.uni != null ) {
			p.record.uni.space = true;
			p.record.uni.visit = null;
			saveRecord(p);
		}
		p.send(SPlanetLost(reason));
	}

	function sendAccess( s : Session, row : ServerDb.PlanetRow ) {
		var a = readAccess(row.access);
		var guests = [for( uid in a.guests ) {
			var o = Lambda.find(server.playing(), p -> p.uid == uid);
			{ pub : db.pubOf(uid), name : db.displayOf(uid), id : o == null ? 0 : o.id };
		}];
		s.send(SAccess(row.pid, a.serverVisit, guests));
	}

	/** galaxias de otros con planetas accesibles para s: sus sistemas enteros, con el estado de cada planeta para s */
	public function sendForeign( s : Session ) {
		if( s.record == null ) return;
		var byGalaxy = new Map<String, Array<ServerDb.PlanetRow>>();
		for( p in db.allPlanets() ) {
			if( p.galaxy == s.uid ) continue;
			if( rightsFor(s.uid, p) & REnter == 0 ) continue;
			var l = byGalaxy.get(p.galaxy);
			if( l == null ) byGalaxy.set(p.galaxy, l = []);
			l.push(p);
		}
		var out = [], systemCount = 0;
		for( g => rows in byGalaxy ) {
			var gx = galaxyOf(g);
			if( gx == null ) continue;
			var seed = gx.seed, start = gx.start, gone = gx.gone, d = gx.map;
			var planets = new Array<NetForeignPlanet>();
			var systems = new Map<Int, Bool>();
			for( r in rows ) {
				var f = ExpData.ExpOffline.planet(d, r.pid);
				if( f != null ) systems.set(f.s.id, true);
			}
			for( sys in d.systems ) {
				if( !systems.exists(sys.id) ) continue;
				systemCount++;
				for( p in sys.planets ) {
					var row = Lambda.find(rows, r -> r.pid == p.id);
					var status : ExpData.ExpPlanetStatus = PForbidden;
					var guest = false;
					if( row != null ) {
						var r = rightsFor(s.uid, row);
						status = r & ROwner != 0 ? PActive : (r & RVisitor != 0 ? PVisit : PInvited);
						guest = r & ROwner == 0 && isGuest(s.uid, row);
					}
					planets.push({ pid : p.id, status : Type.enumIndex(status), guest : guest });
				}
			}
			out.push({ pub : db.pubOf(g), owner : gx.display, seed : seed, startSeed : start == null ? 0 : start.seed,
				startBiome : start == null ? "" : start.biome, startSize : start == null ? 0 : start.size, gone : gone, planets : planets });
		}
		s.send(SForeign(out));
		// su mapa pone esos sistemas en filas en el sector: donde puede estar su nave (ServerMap)
		ServerMap.track(s).foreign = systemCount;
	}

	/** galaxias de los jugadores desconectados (de su partida en la base: leerla entera cuesta), hasta que su partida cambie (commit) */
	var offlineGalaxies = new Map<String, ForeignGalaxy>();
	/** mapas de galaxia ya hechos (ExpOffline.make), por semilla, planeta de inicio y sistemas desaparecidos */
	var galaxyMaps = new Map<String, ExpData.ExpInfos>();
	var galaxyMapCount = 0;

	/**
	 * La galaxia del jugador uid para los mapas de los demas (sendForeign): de su partida en memoria si esta conectado, si no de la
	 * base; null si aun no tiene partida. Cambio del port: antes cada mapa leia y rehacia todas las galaxias, y un cambio de accesos
	 * los mandaba a todos: unos cuantos CAccess seguidos paraban el servidor
	 */
	function galaxyOf( uid : String ) : ForeignGalaxy {
		var uni : Dynamic = null, display : String = null;
		for( p in server.playing() ) if( p.uid == uid && p.record != null && p.record.uni != null ) {
			uni = p.record.uni;
			display = p.display;
		}
		if( uni == null ) {
			var c = offlineGalaxies.get(uid);
			if( c != null ) return c;
			var owner = db.getPlayer(uid);
			if( owner == null || owner.record == "" ) return null;
			var rec : Dynamic = try haxe.Json.parse(owner.record) catch( e : Dynamic ) null;
			if( rec == null || rec.uni == null ) return null;
			uni = rec.uni;
			display = owner.display;
		}
		var seed = Std.int(uni.seed), st : Dynamic = uni.start;
		var gone : Array<Int> = uni.gone == null ? [] : [for( v in (uni.gone : Array<Dynamic>) ) Std.int(v)];
		var start = st == null ? null : { seed : Std.int(st.seed), biome : SaveNames.biome(Std.string(st.biome)), size : Std.int(st.size) };
		var key = seed + "|" + (start == null ? "" : start.seed + "," + start.biome + "," + start.size) + "|" + gone.join(",");
		var d = galaxyMaps.get(key);
		if( d == null ) {
			if( ++galaxyMapCount > 256 ) {
				galaxyMaps = new Map();
				galaxyMapCount = 1;
			}
			galaxyMaps.set(key, d = ExpData.ExpOffline.make(seed, start, null, null, null, gone));
		}
		var g : ForeignGalaxy = { seed : seed, start : start, gone : gone, map : d, display : display };
		if( !Lambda.exists(server.playing(), p -> p.uid == uid) ) offlineGalaxies.set(uid, g);
		return g;
	}

	/** el mapa de la galaxia de s, el de su partida (galaxyOf: el mismo para todos con la misma galaxia, hecho una vez) */
	public function galaxyMap( s : Session ) : ExpData.ExpInfos {
		var g = galaxyOf(s.uid);
		return g == null ? null : g.map;
	}

	/**
	 * Abandonar el planeta pid (CAbandon) o el cedido de fila row (CLeaveAccess de su propietario): row, su fila si la tiene (de su
	 * galaxia o cedido por otro); sin ella, uno de su galaxia con licencia y aun sin fila
	 */
	function abandonPlanet( s : Session, pid : Int, row : ServerDb.PlanetRow ) {
		var uni = s.record == null ? null : s.record.uni;
		// de su galaxia: con su fila, o con licencia y aun sin fila (de la partida solo del anfitrion, sin pisar desde entonces)
		var own = uni != null && (row == null ? Licenses.has(uni, pid) : row.galaxy == s.uid);
		if( row == null && !own ) return;
		// el principal no se abandona (el cliente no lo ofrece)
		if( own && Licenses.isMain(uni, pid) ) return;
		// ni el planeta en el que esta: como en solo, se abandona desde el mapa, en el espacio (Liberar una licencia tampoco lo
		// ofrece, Licenses.releasable). Si no, seguia jugando en un planeta que ya no esta
		if( (row != null && s.instance != null && s.instance.row.gkey == row.gkey) || (own && uni.space != true && uni.planetId == pid) ) {
			s.send(SNotice("license.keephere", []));
			return;
		}
		var inst = row == null ? null : instances.get(row.gkey);
		if( inst != null ) {
			// con otros jugadores dentro no se abandona: el propietario les quita antes el acceso (enforce los expulsa). Un
			// administrador invisible no cuenta (no se le ve): sale al espacio como si le quitaran el acceso
			var others = [for( p in inst.players ) if( p != s && !p.hidden ) p.display];
			if( others.length > 0 ) {
				others.sort(Reflect.compare);
				s.send(SNotice("mp.abandon.occupied", [nameList(others)]));
				return;
			}
			for( p in inst.players.copy() ) if( p != s && p.hidden ) expel(p, "mp.planet.removed") else leaveInstance(p);
			inst.cancel();
			instances.remove(row.gkey);
		}
		if( row != null ) {
			db.begin();
			db.deletePlanet(row.gkey);
			db.commit();
		}
		// un planeta de su galaxia: pierde la licencia y, si era el ultimo del sistema, el sistema (Licenses.abandon; el cliente
		// hace lo mismo en su copia al recibir el SPatch); uno cedido por otro queda abandonado en la galaxia de la que es
		if( own ) {
			var f = ExpData.ExpOffline.planet(ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone), pid);
			if( f != null ) Licenses.abandon(s.record, f.p, f.s);
			saveRecord(s);
			s.send(SPatch("licenses", haxe.Json.stringify({ licenses : uni.licenses, main : uni.main, abandoned : uni.abandoned, gone : uni.gone })));
		} else {
			abandonInGalaxy(row.galaxy, pid);
			// no tiene licencia en su partida: el aviso (en el mapa, SForeign lo quita) lo da aqui
			s.send(SNotice("abandon.freed", []));
		}
		server.files.log(s.display + " abandons " + (row != null ? row.gkey : ownKey(s, pid)));
		// el mapa, solo a quienes podian ir a algun planeta de esa galaxia (si se va un sistema, cambian los de alrededor)
		var galaxy = row != null ? row.galaxy : s.uid;
		var rows = [for( r in db.allPlanets() ) if( r.galaxy == galaxy ) r];
		if( row != null ) rows.push(row);
		for( p in server.playing() ) if( Lambda.exists(rows, r -> rightsFor(p.uid, r) & REnter != 0) ) sendForeign(p);
	}

	function accessMessage( s : Session, m : ClientMsg ) {
		switch( m ) {
		case CGetAccess(pid):
			var row = ownedPlanet(s, pid);
			if( row != null ) sendAccess(s, row);
		case CAccess(pid, serverVisit):
			var row = ownedPlanet(s, pid);
			if( row == null ) return;
			var a = readAccess(row.access);
			// la visita de todo el servidor solo la pone un gestionnaire
			a.serverVisit = serverVisit && s.isManager();
			saveAccess(row, a);
			sendAccess(s, row);
		case CInvite(pid, target):
			var row = ownedPlanet(s, pid);
			var t = server.sessionById(target);
			if( row == null || t == null || t.uid == s.uid ) return;
			var a = readAccess(row.access);
			// ya invitado: nada que cambiar ni que avisarle
			if( a.guests.indexOf(t.uid) < 0 ) {
				a.guests.push(t.uid);
				saveAccess(row, a);
				t.send(SNotice("mp.invited", [s.display]));
				server.files.log(s.display + " invites " + t.display + " to " + row.gkey);
			}
			sendAccess(s, row);
		case CRemoveGuest(pid, pub):
			var row = ownedPlanet(s, pid);
			var uid = db.uidOfPub(pub);
			if( row == null || uid == null ) return;
			var a = readAccess(row.access);
			a.guests.remove(uid);
			saveAccess(row, a);
			sendAccess(s, row);
		case CTransfer(pid, target):
			var row = ownedPlanet(s, pid);
			var t = server.sessionById(target);
			if( row == null || t == null || t.uid == s.uid || t.record == null ) return;
			// el principal no se cede (como no se abandona): seria un planeta que ya no es suyo, y el otro lo podria abandonar
			if( row.galaxy == s.uid && Licenses.isMain(s.record.uni, pid) ) {
				s.send(SNotice("mp.transfer.main", []));
				return;
			}
			// el que lo recibe necesita una licencia libre, salvo con licencias sin limite (GLicenses, partida creativa)
			if( !t.has(GLicenses) && t.record.creative != true && ownedCount(t.uid) >= Licenses.max(t.record) ) {
				s.send(SNotice("mp.transfer.full", [t.display]));
				return;
			}
			// uno cedido al dia como mucho por jugador que lo recibe, se lo den uno u otros (fecha del servidor, ServerStats.dayKey):
			// quien lo recibe no tiene que aceptarlo, y uno que no pudiera abandonar le quitaria una licencia. El dia queda en la base
			// (meta ServerDb.TRANSFER_KEY + uid): volver a arrancar el servidor no lo borra
			var today = ServerStats.dayKey(Sys.time());
			if( db.meta(ServerDb.TRANSFER_KEY + t.uid) == today ) {
				s.send(SNotice("mp.transfer.daily", [t.display]));
				return;
			}
			var a = readAccess(row.access);
			a.guests = a.guests.filter(g -> g != t.uid && g != s.uid);
			// el que lo cede se queda invitado
			a.guests.push(s.uid);
			var before : ServerDb.PlanetRow = Reflect.copy(row);
			row.owner = t.uid;
			if( s.record.uni != null && row.galaxy == s.uid ) {
				var uni = s.record.uni;
				uni.licenses = uni.licenses.filter(l -> l != pid);
				// ni en sus visitados (solo estan los que tiene, como en el juego): antes lo quitaba la siguiente partida que mandaba el
				// juego. Lo suyo ya esta en la fila, que se queda
				uni.planets = uni.planets.filter(p -> p.id != pid || (p.edits != null && p.edits.length > 0));
			}
			saveRecord(s);
			// el dia, en la misma transaccion que el dueno nuevo (saveAccess la cierra)
			db.begin();
			db.setMeta(ServerDb.TRANSFER_KEY + t.uid, today);
			saveAccess(row, a, before);
			server.files.log(s.display + " gives " + row.gkey + " to " + t.display);
			t.send(SNotice("mp.transfer.got", [s.display]));
			s.send(SNotice("mp.transfer.done", [t.display]));
		case CAbandon(pid):
			abandonPlanet(s, pid, ownedPlanet(s, pid));
		case CLeaveAccess(galaxy, pid):
			// un invitado renuncia al planeta de otro: sale de la lista de invitados y, si esta en el, vuelve al espacio
			var g = db.uidOfPub(galaxy);
			var row = g == null ? null : db.getPlanet(g + ":" + pid);
			// el que lo tiene porque se lo cedieron (CTransfer): lo abandona. CAbandon solo lleva el numero, que puede ser tambien el de
			// una licencia de su galaxia o el de otro cedido de otra galaxia (ownedPlanet no sabria cual); este lleva los dos
			if( row != null && row.owner == s.uid && g != s.uid ) {
				abandonPlanet(s, pid, row);
				return;
			}
			if( row == null || row.owner == s.uid || !isGuest(s.uid, row) ) return;
			var a = readAccess(row.access);
			a.guests.remove(s.uid);
			// fuera antes de guardar: enforce lo echaria con el aviso de cuando el propietario quita el acceso
			var here = s.instance != null && s.instance.row.gkey == row.gkey;
			if( here ) leaveInstance(s);
			// su mapa sin el planeta (o, si sigue abierto a todo el servidor, sin Renunciar): enforce
			saveAccess(row, a);
			if( here ) expel(s, "mp.giveup.done") else s.send(SNotice("mp.giveup.done", []));
			// el propietario, si esta conectado, ve la lista de invitados sin el
			for( o in server.playing() ) if( o.uid == row.owner ) sendAccess(o, row);
			server.files.log(s.display + " leaves " + row.gkey);
		default:
		}
	}

	// ---------------------------------------------------------------- romper y poner

	/**
	 * dice estar en el hangar o en la nave nodriza (CWhere): alli se juega en el cliente, que no manda estados ni toca el planeta
	 * (sin NetGame). Lo que llegue de el para el planeta no cuenta (CState) ni se hace (romper, poner, ServerItems.handle)
	 */
	public static inline function away( s : Session ) : Bool return s.clientPlace != WNone;

	/** romper o poner desde fuera del planeta (away): no se hace; la celda y el inventario vuelven a ser los del servidor */
	function refuseAway( s : Session, m : ClientMsg ) {
		var w = s.instance != null && s.instance.ready() ? s.instance.world : null;
		switch( m ) {
		case CBreak(seq, x, y, z, _), CPlace(seq, x, y, z, _, _, _):
			var inside = w != null && x >= 0 && y >= 0 && x < w.size && y < w.size && z >= 0 && z < WorldData.HEIGHT;
			s.send(SSetResult(seq, false, inside ? w.valueAt(((x + y * w.size) << WorldData.ZBITS) | z) : 0));
			// lo que el juego ya ha quitado de su copia (el bloque puesto, la carga del laser) vuelve a verse
			s.ack = seq;
			items.sendInv(s);
		default:
		}
	}

	function near( s : Session, inst : PlanetInstance, x : Int, y : Int, z : Int ) : Bool {
		var p = s.pos;
		// muerto por el anti-triche y aun no en su nave: no toca nada
		if( p == null || server.cheat.dead(s) ) return false;
		var size = inst.world.size;
		inline function d( a : Float, b : Float ) {
			var v = Math.abs(a - b) % size;
			return v > size * 0.5 ? size - v : v;
		}
		var dx = d(p.x, x + 0.5), dy = d(p.y, y + 0.5), dz = p.z + 1.5 - (z + 0.5);
		return dx * dx + dy * dy + dz * dz <= REACH * REACH;
	}

	function blockChange( s : Session, m : ClientMsg ) {
		var inst = s.instance;
		if( inst == null ) return;
		// lo que no se hace: la celda vuelve a ser la del servidor y el inventario tambien (el bloque puesto o la carga del laser que
		// el juego ya ha quitado de su copia). Con ack, lo que el juego adelanto hasta esta orden ya no cuenta (NetGame.applyInv):
		// antes, tras una pose rechazada, su inventario se quedaba con un kube de menos hasta la siguiente orden aceptada, y sin
		// derecho a construir la celda volvia vacia
		function refuse( seq : Int, x : Int, y : Int, z : Int ) {
			var w = inst.ready() ? inst.world : null;
			var inside = w != null && x < w.size && y < w.size && z < WorldData.HEIGHT;
			s.send(SSetResult(seq, false, inside ? w.valueAt(((x + y * w.size) << WorldData.ZBITS) | z) : 0));
			if( seq > s.ack ) s.ack = seq;
			items.sendInv(s);
		}
		// en una cometa, acabado su tiempo no se toca nada (el cliente ya ha vuelto a la nave)
		if( s.rights & RBuild == 0 || cometOver(s) ) {
			switch( m ) {
			case CBreak(seq, x, y, z, _), CPlace(seq, x, y, z, _, _, _): refuse(seq, x, y, z);
			default:
			}
			return;
		}
		if( !inst.ready() ) {
			inst.waiting.push({ s : s, m : m });
			return;
		}
		switch( m ) {
		case CBreak(seq, x, y, z, gi):
			// la nave es de cada uno y aun no la lleva el servidor
			if( z >= WorldData.SHIP_Z ) { s.send(SSetResult(seq, true, gi)); return; }
			var w = inst.world;
			var key = ((x + y * w.size) << WorldData.ZBITS) | z;
			var cur = x < w.size && y < w.size && z < WorldData.HEIGHT ? w.blockAtKey(key) : null;
			// las reglas del laser al final (mineCharge gasta la carga): la roca madre no se rompe, y lo que pide una carga sin ella tampoco.
			// Cambio del port: la roca madre puesta por un jugador la rompe un operador en creativo (PortRules.operatorBreaks)
			// anti-triche: no mas rapido que el laser (antes de gastar la carga). Solo lo que el laser apunta (PCanPick: ni el agua, ni la
			// lava, ni la decoracion), o la hierba alta que el juego rompe antes de poner encima (PortRules.placeOver): antes se rompia
			// cualquier bloque, tambien el mar
			if( cur == null || cur.index != gi || z < 1 || !(cur.hasProp(PCanPick) || PortRules.placeOver(cur)) || !near(s, inst, x, y, z)
				|| !server.cheat.mine(s, cur, x, y, z)
				|| !(PortRules.operatorBreaks(w, x, y, z, cur, s.creative && s.isManager()) || items.mineCharge(s, cur)) ) {
				refuse(seq, x, y, z);
				return;
			}
			w.setBlock(x, y, z, null);
			items.onBreak(inst, x, y, z, cur, s.creative);
			inst.process.onSet(x, y, z, cur, null);
			s.send(SSetResult(seq, true, 0));
			server.stats.add("break", 1);
		case CPlace(seq, x, y, z, gi, _, slot):
			if( z >= WorldData.SHIP_Z ) { s.send(SSetResult(seq, true, gi)); return; }
			var w = inst.world;
			var b = gi < Block.all.length ? Block.all[gi] : null;
			var key = ((x + y * w.size) << WorldData.ZBITS) | z;
			var inside = x < w.size && y < w.size && z >= 1 && z < WorldData.HEIGHT - 1;
			var cur = inside ? w.blockAtKey(key) : null;
			if( b == null || !inside || (cur != null && !cur.canOverride() && cur.type != BTWater) || !near(s, inst, x, y, z) ) {
				refuse(seq, x, y, z);
				return;
			}
			// el agua no se pone en la esfera de una braise solidificada (el cliente ya no la manda): no se gasta, y el inventario
			// del jugador vuelve a ser el del servidor
			if( WorldProcess.repelled(b) && inst.process.heated(x, y, z) ) {
				refuse(seq, x, y, z);
				return;
			}
			// el bloque sale de su inventario (lo lleva el servidor): si no lo tiene, no se pone
			if( !items.consumeForPlace(s, slot, gi) ) {
				refuse(seq, x, y, z);
				return;
			}
			// el agua puesta por un jugador se extiende como la cascada (WorldProcess.PLACED), como en el juego: el nivel lo pone el
			// servidor. Antes se tomaba el del mensaje, y con 0 era agua del mar, que inunda sin fin
			if( b.type == BTWater ) w.setWater(x, y, z, b, WorldProcess.PLACED) else w.setBlock(x, y, z, b);
			inst.process.onSet(x, y, z, cur, b);
			s.send(SSetResult(seq, true, gi));
			s.ack = seq;
			if( !s.creative ) items.sendInv(s);
			server.stats.add("place", 1);
		default:
		}
	}

	// ---------------------------------------------------------------- mensajes

	/** mensajes del mundo de un jugador ya dentro; true si era uno de ellos */
	public function handle( s : Session, m : ClientMsg ) : Bool {
		switch( m ) {
		case CNewGame(tuto):
			newGame(s, tuto);
		case CLand(galaxy, pid):
			if( s.record != null ) land(s, galaxy, pid);
		case CTakeoff:
			takeoff(s);
		case CMap(m):
			map.moved(s, m);
		case CLife(v):
			life.said(s, v);
		case CStaffJoin(target):
			if( s.record != null ) staffJoin(s, server.sessionById(target));
		case CJoinByName(name):
			if( s.record != null ) joinByName(s, name);
		case CState(p):
			// del hangar o de la nave nodriza no llegan estados (away): uno que llegue no mueve al jugador en el planeta (los demas le
			// siguen viendo donde estaba) ni para el anti-triche, que al volver sigue desde el ultimo sitio visto. Antes, quien decia
			// estar alli iba adonde queria sin que se le mirase, y desde alli rompia, ponia, recogia y abria cantinas
			if( away(s) ) return true;
			p.id = s.id;
			// en un planeta, x e y en 0..size (anadido del port): el protocolo deja hasta 100000 y sin el anti-triche (apagado en un
			// servidor de PC) se toma tal cual; lo que tiraba o dejaba al morir nacia alli. El mismo sitio: quien pilota la manda sin
			// dar la vuelta y los demas la ven cerca de ellos (RemotePlayers.near)
			if( s.instance != null ) {
				var w = s.instance.world;
				p.x = w.wrapCoord(p.x);
				p.y = w.wrapCoord(p.y);
			}
			// anti-triche: el estado que vale (el de donde se le devuelve si era imposible), o ninguno
			var q = server.cheat.onState(s, p);
			if( q != null ) {
				var old = s.pos;
				s.pos = q;
				moved(s, old, q);
			}
			// Rejoindre: ya juega en el planeta; el jugador puede haberse ido mientras cargaba
			if( s.joinWatch != null && s.instance != null ) joinArrived(s);
		case CBreak(_, _, _, _, _), CPlace(_, _, _, _, _, _, _):
			if( away(s) ) refuseAway(s, m) else blockChange(s, m);
		case CAccess(_, _), CInvite(_, _), CRemoveGuest(_, _), CTransfer(_, _), CAbandon(_), CGetAccess(_), CLeaveAccess(_, _):
			if( s.record != null ) accessMessage(s, m);
		case CSaveRecord(data):
			if( s.record != null ) clientRecord(s, data);
		case CEcon(seq, op, a, n):
			if( s.record != null ) econ.handle(s, seq, op, a, n);
		case CShipMove(x, y):
			// el punto de aterrizaje del planeta lo mueve solo su propietario (pilotando); los demas llevan alli su nave
			var inst = s.instance;
			if( inst == null || s.rights & ROwner == 0 || isComet(inst) ) return true;
			var size = inst.world.size;
			inst.row.shipAt = haxe.Json.stringify({ x : x % size, y : y % size });
			db.begin();
			db.putPlanet(inst.row);
			db.commit();
			for( p in inst.players ) if( p != s ) p.send(SShipMove(x % size, y % size));
			// las naves de todos van alli, con quien este dentro
			for( p in inst.players ) server.cheat.onShipMoved(p);
		default:
			return items.handle(s, m);
		}
		return true;
	}

	// ---------------------------------------------------------------- bucle

	/** un planeta acaba de estar listo: lo del tutorial y las peticiones que esperaban */
	function generated( inst : PlanetInstance, how : String ) {
		server.files.log("planet " + inst.key + " " + how);
		seedTutorial(inst);
		var w = inst.waiting;
		inst.waiting = [];
		for( q in w ) if( q.s.instance == inst ) blockChange(q.s, q.m);
	}

	/**
	 * El juego del anfitrion (mismo proceso) acaba de generar un planeta (WorldData.onGenerated, terreno aun sin cambios): los
	 * planetas que se estan generando aqui con los mismos datos lo toman en vez de generarlo otra vez. Los que esperaban al
	 * anfitrion y no eran ese siguen generandose aqui.
	 */
	public function adoptTerrain( src : WorldData ) {
		for( inst in instances ) {
			if( inst.ready() || inst.generating() ) continue;
			var t0 = MonoClock.now();
			if( inst.adopt(src) ) generated(inst, "taken from the host's game (" + Std.int((MonoClock.now() - t0) * 1000) + " ms)");
			else inst.hostWaitUntil = 0;
		}
	}

	/** budgetMs: el tiempo de generador de cada planeta en cada vuelta en Node; en HashLink los planetas se generan en otro hilo (PlanetInstance.generateAsync) */
	public function pump( dt : Float, budgetMs : Float ) {
		var t0 = MonoClock.now();
		for( inst in instances ) {
			if( inst.ready() ) continue;
			// el juego del anfitrion lo esta generando: se espera su terreno (adoptTerrain)
			if( inst.hostWaitUntil > t0 ) continue;
			if( inst.genError != null ) {
				if( !reported.exists(inst.key) ) {
					reported.set(inst.key, true);
					server.files.log("planet " + inst.key + ": generation failed (" + inst.genError + ")");
				}
				continue;
			}
			if( inst.generateAsync(budgetMs) ) generated(inst, "generated");
		}
		if( prof && MonoClock.now() - t0 > 0.03 ) Sys.println("mpprof generate " + Std.int((MonoClock.now() - t0) * 1000) + " ms");
		tickAcc += dt;
		var n = 0;
		var tt = MonoClock.now();
		while( tickAcc >= TICK && n++ < 3 ) {
			tickAcc -= TICK;
			tick();
		}
		if( prof && MonoClock.now() - tt > 0.03 ) Sys.println("mpprof tick " + n + " steps " + Std.int((MonoClock.now() - tt) * 1000) + " ms");
		if( tickAcc > TICK * 3 ) tickAcc = 0;
		commitAcc += dt;
		if( commitAcc >= COMMIT ) {
			commitAcc = 0;
			var tc = MonoClock.now();
			commit();
			if( prof && MonoClock.now() - tc > 0.03 ) Sys.println("mpprof commit " + Std.int((MonoClock.now() - tc) * 1000) + " ms");
		}
	}

	function tick() {
		var now = MonoClock.now();
		server.cheat.tick();
		// el tiempo de juego de cada uno (los precios del robot vuelven a lo normal con el: Market.advance); se guarda con lo demas
		for( s in server.playing() ) if( s.record != null ) s.record.playSeconds += TICK;
		// el tiempo en su cometa corre abajo, no a bordo (GameView.updateComet)
		for( s in server.playing() )
			if( isComet(s.instance) && s.record.comet != null && s.pos != null && s.pos.z < WorldData.SHIP_Z ) s.record.comet.left -= TICK;
		for( inst in instances.copy() ) {
			if( inst.players.length == 0 ) {
				if( now - inst.emptySince > UNLOAD ) unload(inst);
				continue;
			}
			// aun generandose (en otro hilo): ni sueltos ni cambios (los sueltos guardados miraban un mundo sin celdas)
			if( !inst.ready() ) continue;
			// anadido del port: un planeta cuyo paso falla no para el de los que van detras en la lista (antes el error salia de
			// tick, GameServer.pump lo apuntaba y esos planetas dejaban de simularse con el)
			try {
				tickPlanet(inst);
				var n = tickFailing.get(inst.key);
				if( n != null ) {
					tickFailing.remove(inst.key);
					server.files.log("planet " + inst.key + " ticks again (" + n + " failed steps)");
				}
			} catch( e : Dynamic ) {
				db.rollback();
				var n = tickFailing.get(inst.key);
				tickFailing.set(inst.key, n == null ? 1 : n + 1);
				// una vez, no veinte por segundo
				if( n == null )
					server.files.log("planet " + inst.key + ": tick failed (" + e + "), the other planets go on"
						+ haxe.CallStack.toString(haxe.CallStack.exceptionStack().slice(0, 6)));
			}
		}
	}

	/** un paso de un planeta con jugadores y listo: su mundo, sus sueltos, y a sus jugadores lo cambiado y los demas */
	function tickPlanet( inst : PlanetInstance ) {
		// Administracion: sus anomalias, la primera vez que se genera
		if( !isComet(inst) && !server.stats.planetCounted(inst.key) ) server.stats.planetReady(inst.key, inst.world.anomalies().length);
		var dropped = inst.tick(TICK);
		items.tick(inst, TICK);
		var ch = inst.takeChanges();
		if( ch != null ) {
			var i = 0;
			while( i < ch.length ) {
				var part = ch.slice(i, i + Msg.CHANGES_MAX);
				for( p in inst.players ) p.send(SChanges(part));
				i += Msg.CHANGES_MAX;
			}
		}
		if( dropped ) for( p in inst.players ) p.send(SReduceWater);
		// los de los demas, sin los invisibles (GameServer.setHidden): ni su cono, ni su nombre, ni su laser, ni su jetpack
		var seen = [for( p in inst.players ) if( p.pos != null && !p.hidden ) p.pos];
		if( seen.length > 0 )
			for( p in inst.players ) {
				var l = [for( st in seen ) if( st.id != p.id ) st];
				if( l.length > 0 ) p.send(SStates(l));
			}
	}

	/**
	 * Administracion: el jugador se ha movido (CState) en un planeta: lo andado (no en la nave) y la primera vez que entra en una de
	 * sus anomalias (como Kubindex.encounter en el juego: no en creativo, ni en una cometa, ni a la altura de la nave); si nadie
	 * habia entrado antes en ella y es muy rara (RareFind), se anuncia a todos
	 */
	function moved( s : Session, old : NetState, p : NetState ) {
		var inst = s.instance;
		if( inst == null || !inst.ready() || isComet(inst) || p.flags & (FInShip : Int) != 0 || p.z >= WorldData.SHIP_Z ) return;
		var size = inst.world.size;
		if( old != null && old.flags & (FInShip : Int) == 0 && old.z < WorldData.SHIP_Z ) server.stats.walked(old.x, old.y, old.z, p.x, p.y, p.z, size);
		if( s.creative ) return;
		var f = server.stats.check(s.uid, inst.key, inst.row.biome, size, inst.world.anomalies(), p.x, p.y, p.z);
		if( f == null ) return;
		server.files.log(s.display + " discovers the anomaly " + f.a + " (planet " + inst.key + ")");
		if( f.first && RareFind.isRare(f.a) ) server.rareFind(s, f.a);
	}

	function unload( inst : PlanetInstance ) {
		// sin poder guardarlo (base de datos ocupada) se queda cargado y se vuelve a probar dentro de un rato
		if( !persist([inst], new Map()) ) {
			inst.emptySince = MonoClock.now();
			return;
		}
		inst.cancel();
		instances.remove(inst.key);
		tickFailing.remove(inst.key);
		server.files.log("planet " + inst.key + " unloaded");
	}

	function saveInstance( inst : PlanetInstance ) {
		if( !inst.ready() ) return;
		for( c => pairs in inst.world.takeDirty() ) db.saveEditChunk(inst.key, c, pairs);
		items.save(inst);
	}

	/** todo lo cambiado, en una transaccion */
	public function commit() {
		// lo que cambia a menudo (lazyRecord): con la partida si se escribe ya, o si lleva LAZY_SAVE s sin escribirse
		settleLazy(false);
		var records = dirtyRecords;
		dirtyRecords = new Map();
		// cada partida que se guarda, con el sitio donde esta ahora (keepPlace)
		for( s in records ) keepPlace(s);
		if( !persist([for( inst in instances ) inst], records) )
			for( uid => s in records ) if( !dirtyRecords.exists(uid) ) dirtyRecords.set(uid, s);
	}

	/** la ultima escritura fallo (ya apuntado en el registro) */
	var persistFailing = false;

	/**
	 * Guarda en una transaccion lo cambiado de insts y las partidas de records. Si falla (base de datos ocupada o bloqueada por
	 * otro programa, disco lleno), la transaccion se deshace y todo vuelve a quedar por guardar para la siguiente vez (cambio del
	 * port: antes la excepcion paraba el servidor, y lo ya marcado como guardado se perdia). false si no se pudo
	 */
	function persist( insts : Array<PlanetInstance>, records : Map<String, Session> ) : Bool {
		var marks = [for( inst in insts ) if( inst.ready() ) { inst : inst, chunks : [for( c in inst.world.dirty.keys() ) c],
			chests : [for( k in inst.items.dirtyChests.keys() ) k], loot : [for( k in inst.items.dirtyLoot.keys() ) k] }];
		try {
			db.begin();
			for( inst in insts ) saveInstance(inst);
			// cuando se guardo y con que version, como al escribir su archivo en solo (SaveData.write): el juego en multijugador no los
			// cambia (antes se tomaban de su partida y se quedaban como al entrar)
			var now = Date.now().getTime();
			for( uid => s in records ) if( s.record != null ) {
				s.record.saved = now;
				s.record.savedWith = GameVersion.VERSION;
				db.setRecord(uid, haxe.Json.stringify(s.record));
			}
			db.commit();
		} catch( e : Dynamic ) {
			db.rollback();
			for( m in marks ) {
				for( c in m.chunks ) m.inst.world.dirty.set(c, true);
				for( k in m.chests ) m.inst.items.dirtyChests.set(k, true);
				for( k in m.loot ) m.inst.items.dirtyLoot.set(k, true);
			}
			if( !persistFailing ) server.files.log("cannot save the world (" + e + "): retrying every second");
			persistFailing = true;
			return false;
		}
		if( persistFailing ) server.files.log("the world is saved again");
		persistFailing = false;
		// sus galaxias, como quedan (sendForeign de los que estan desconectados)
		for( uid in records.keys() ) {
			offlineGalaxies.remove(uid);
			offlineKeeps.remove(uid);
		}
		return true;
	}

	public function close() {
		settleLazy(true);
		commit();
		for( inst in instances ) inst.cancel();
	}
}
