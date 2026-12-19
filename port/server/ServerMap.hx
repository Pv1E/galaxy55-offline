import Msg;
import ExpData;
import GameServer.Session;
import Handshake.TokenBucket;

/** lo que el servidor lleva del mapa de estrellas de un jugador conectado (ServerMap), mientras dura su conexion */
class MapTrack {
	/** CMap: unos pocos por segundo como mucho; los de mas se ignoran (el juego manda uno cada MultiSession.MAP_EVERY s, y algun suelto) */
	public var rate = new TokenBucket(4, 8);
	/** lo recorrido segun su juego en su ultimo CMap tomado (UniInfo.traveled); null hasta el primero de esta conexion */
	public var said : Null<Float>;
	/** lo que aun puede contar como recorrido (px, ServerMap.travel) y desde cuando se suma (MonoClock) */
	public var budget = ServerMap.TRAVEL_SLACK;
	public var at = MonoClock.now();
	/** sistemas de las galaxias de otros jugadores que le ha mandado el servidor (ServerWorlds.sendForeign): su mapa los pone en filas */
	public var foreign = 0;

	public function new() {}
}

/**
 * El mapa de estrellas de cada jugador en el servidor (anadido del port, multijugador): donde esta la nave (UniInfo.pos, ship), el
 * robot comerciante (robot) y lo recorrido (traveled). Se juega solo en el juego (Explorer: la nave vuela donde se pulsa, el robot va
 * al azar de un sistema a otro), que lo dice con CMap; antes iba en la partida que manda el juego (cada 2 minutos, F5, al despegar) y
 * con la conexion cortada en el mapa se volvia a un sitio viejo. El servidor pone lo demas: al aterrizar (ServerWorlds.land,
 * cometLand), al despegar de una cometa (Comets.leave) y con Rejoindre (ExpOffline.joinSector). Solo en el espacio, y mirado: su
 * galaxia, el sector y lo que la nave puede recorrer. Tambien donde esta dentro de la nave nodriza llegando del mapa (SaveInfo.inMother),
 * que antes iba solo en la partida que mandaba el juego. Cambia a menudo: va a la partida sin marcarla cada vez (ServerWorlds.lazyRecord)
 */
class ServerMap {

	/**
	 * px por segundo que recorre en el mapa una nave de velocidad 1, como mucho: ExpEntity.update acelera 3 * speed por imagen de
	 * 1/30 s y frena a 0.83; con las imagenes mas largas (GalaxyApp: dt hasta 0.1 s) da unos 630
	 */
	static inline var MAP_PX = 700.;
	/** margen sobre lo que la nave puede recorrer: el reloj del juego y el del servidor, los mensajes que llegan juntos */
	static inline var TRAVEL_MARGIN = 2.;
	/** px que se aceptan de entrada y siempre de mas: la salida disparada al entrar en un sistema o al sector (Explorer.hyperjumpArrivalFx) */
	public static inline var TRAVEL_SLACK = 500.;
	/** lo recorrido que se puede ir sumando sin decirlo (s de vuelo a tope): un juego cortado un rato manda junto lo de ese rato */
	static inline var TRAVEL_HOLD = 60.;
	/** px fuera del sector o del sistema que se aceptan: la nave se pasa un poco de donde va, el robot se para junto a un sistema */
	static inline var EDGE = 200.;

	var worlds : ServerWorlds;

	public function new( worlds : ServerWorlds ) {
		this.worlds = worlds;
	}

	public static function track( s : Session ) : MapTrack {
		if( s.map == null ) s.map = new MapTrack();
		return s.map;
	}

	/**
	 * CMap: donde esta s en el mapa. Solo en el espacio (uni.space, sin planeta: con el mapa abierto, o en la nave nodriza llegando de el,
	 * keepMother), nunca en el hangar. Un mensaje con algo que no es de su mapa (un sistema o un planeta que no existe, fuera del sector
	 * o del sistema) se ignora entero; lo recorrido solo suma (traveled del juego que baja: nada) y como mucho lo que su nave puede
	 * recorrer desde la ultima vez (travel). De mas de unos pocos por segundo, los demas se ignoran. Lo que no dice (pos vacia, sin nave,
	 * sin robot, sin sitio en la nodriza) se queda como estaba. El sitio en la nodriza (mother) solo dentro de ella y si puede ser de su
	 * mundo (ServerWorlds.motherSpot): al volver se aparece alli (GameView), y si no, en el teletransportador (keepMother)
	 */
	public function moved( s : Session, m : NetMap ) {
		var r = s.record;
		if( r == null || r.uni == null || !track(s).rate.take() ) return;
		var u = r.uni;
		if( u.space != true || s.instance != null || s.clientPlace == WHangar ) return;
		var d = worlds.galaxyMap(s);
		if( d == null || !validPos(s, d, m.pos) || (m.ship != null && !validShip(s, d, m.ship)) || (m.robot != null && !inSector(s, d, m.robot.x, m.robot.y)) )
			return;
		if( m.mother != null && (s.clientPlace != WMother || !ServerWorlds.motherSpot(m.mother)) ) return;
		var changed = false;
		if( m.mother != null ) {
			var at = r.inMother, p = m.mother;
			if( at == null || at.x != p.x || at.y != p.y || at.z != p.z || at.yaw != p.yaw || at.pitch != p.pitch ) {
				r.inMother = { x : p.x, y : p.y, z : p.z, yaw : p.yaw, pitch : p.pitch };
				changed = true;
			}
		}
		if( m.pos.length > 0 && (u.pos == null || u.pos.join(",") != m.pos.join(",")) ) {
			u.pos = m.pos.copy();
			changed = true;
		}
		if( m.ship != null ) {
			var ship : SaveData.MapShip = m.ship.sys < 0 ? { x : m.ship.x, y : m.ship.y } : { x : m.ship.x, y : m.ship.y, sys : m.ship.sys };
			if( u.ship == null || u.ship.x != ship.x || u.ship.y != ship.y || u.ship.sys != ship.sys ) {
				u.ship = ship;
				changed = true;
			}
		}
		if( m.robot != null && (u.robot == null || u.robot.x != m.robot.x || u.robot.y != m.robot.y) ) {
			u.robot = { x : m.robot.x, y : m.robot.y };
			changed = true;
		}
		if( travel(s, m.traveled) ) changed = true;
		if( changed ) worlds.lazyRecord(s);
	}

	/**
	 * lo recorrido que dice el juego (UniInfo.traveled, Space.travel): lo de mas desde su ultimo CMap (o, el primero de la conexion,
	 * desde el de su partida, que recibio al entrar), y como mucho lo que la nave de su partida puede haber recorrido desde entonces
	 * (Hangar.mapSpeed, MAP_PX, con margen; se acumula hasta TRAVEL_HOLD s). Lo de mas no cuenta: el siguiente sigue desde lo que dijo.
	 * Lo contado va a la Administracion (estadistica "ship"). true si cambia
	 */
	function travel( s : Session, said : Float ) : Bool {
		var u = s.record.uni, t = track(s);
		var have = u.traveled == null ? 0. : u.traveled;
		var delta = said - (t.said == null ? have : t.said);
		t.said = said;
		var now = MonoClock.now();
		var rate = MAP_PX * TRAVEL_MARGIN * Hangar.mapSpeed(Hangar.currentShip(s.record));
		t.budget = Math.min(t.budget + rate * (now - t.at), rate * TRAVEL_HOLD + TRAVEL_SLACK);
		t.at = now;
		if( !(delta > 0) ) return false;
		var take = Math.min(delta, t.budget);
		t.budget -= take;
		u.traveled = have + take;
		worlds.server.stats.add("ship", take);
		return take > 0;
	}

	/** el sistema sys de su mapa: uno de su galaxia, o uno de las de otros jugadores si se las ha mandado (sendForeign) */
	function validSystem( s : Session, d : ExpInfos, sys : Int ) : Bool {
		if( ExpOffline.system(d, sys) != null ) return true;
		return track(s).foreign > 0 && sys >= ExpOffline.FOREIGN_FIRST && sys < ExpOffline.FOREIGN_FIRST + ExpOffline.FOREIGN_SLOTS;
	}

	/** UniInfo.pos: [0, x, y] una casilla del sector, [1, sistema] uno de su mapa, [2, planeta] uno de sus sistemas o su cometa; vacia, nada */
	function validPos( s : Session, d : ExpInfos, pos : Array<Int> ) : Bool {
		if( pos.length == 0 ) return true;
		return switch( pos[0] ) {
			case 0: pos.length == 3 && pos[1] >= 0 && pos[1] < d.sector.width && pos[2] >= 0 && pos[2] < rows(s, d);
			case 1: pos.length == 2 && validSystem(s, d, pos[1]);
			// un planeta de su galaxia; si no, el de un sistema de su mapa (su cometa: Comets.idOf, o uno de otro jugador)
			case 2: pos.length == 2 && pos[1] >= 0 && (ExpOffline.planet(d, pos[1]) != null || validSystem(s, d, Std.int(pos[1] / 10)));
			default: false;
		}
	}

	/** la nave: en el sector, o dentro de un sistema de su mapa (sys), dentro de lo que se ve de el */
	function validShip( s : Session, d : ExpInfos, ship : { x : Float, y : Float, sys : Int } ) : Bool {
		if( ship.sys < 0 ) return inSector(s, d, ship.x, ship.y);
		return validSystem(s, d, ship.sys) && ship.x >= -EDGE && ship.x <= ExpOffline.SOLAR_SIZE + EDGE && ship.y >= -EDGE && ship.y <= ExpOffline.SOLAR_SIZE + EDGE;
	}

	/** un sitio del sector (px), con lo de los sistemas de otros jugadores debajo (rows) */
	function inSector( s : Session, d : ExpInfos, x : Float, y : Float ) : Bool {
		return x >= -EDGE && x <= d.sector.width * ExpOffline.CELL + EDGE && y >= -EDGE && y <= rows(s, d) * ExpOffline.CELL + EDGE;
	}

	/** casillas de alto del sector en su mapa: el del sector o, con muchos sistemas de otros jugadores, hasta el ultimo (foreignSpot) */
	function rows( s : Session, d : ExpInfos ) : Int {
		var n = track(s).foreign;
		return n == 0 ? d.sector.height : Std.int(Math.max(d.sector.height, ExpOffline.foreignSpot(n - 1).y + 1));
	}
}
