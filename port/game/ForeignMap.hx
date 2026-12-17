import Msg;
import ExpData;

/**
 * Multijugador (anadido del port): los sistemas de las galaxias de otros jugadores donde este tiene planetas abiertos (SForeign)
 * se anaden a su mapa como sistemas mas, "Sistema de XXXX", arriba a la izquierda del sector. En ellos solo se aterriza en lo
 * abierto para el (PInvited: explorador, PVisit: visita); el resto sale cerrado (PForbidden) y las cometas no salen nunca.
 * Sus ids van desde BASE para no chocar con los del jugador; targets da, para cada planeta, la galaxia y el id de verdad.
 */
class ForeignMap {

	public static inline var BASE = ExpOffline.FOREIGN;
	static var targets = new Map<Int, { pub : String, pid : Int, owner : String, mine : Bool, sector : Int }>();
	static var STATUSES = Type.getEnumConstructs(ExpPlanetStatus).length;

	public static inline function isForeign( systemId : Int ) return systemId >= BASE;

	/** galaxia (id publico de su descubridor) e id de verdad de un planeta del mapa; null si es del jugador */
	public static function target( mapId : Int ) return targets.get(mapId);

	/**
	 * planeta de otra galaxia cedido a este jugador (CTransfer), que se abandona desde el mapa como los suyos: su id de verdad, o
	 * -1. CAbandon solo lleva el numero: si su galaxia tiene licencia de uno igual u otro cedido lo lleva tambien, el servidor no
	 * sabria cual (ServerWorlds.ownedPlanet) y no se ofrece
	 */
	public static function abandonable( mapId : Int, uni : SaveData.UniInfo ) : Int {
		var t = targets.get(mapId);
		if( t == null || !t.mine || Licenses.has(uni, t.pid) ) return -1;
		for( id => o in targets ) if( id != mapId && o.mine && o.pid == t.pid ) return -1;
		return t.pid;
	}

	/**
	 * planeta de otro jugador en el que este esta invitado y al que puede renunciar (CLeaveAccess), con la lista de ahora: SForeign
	 * llega en cualquier momento y el mapa (o el planeta en el que se esta) se hizo con otra. Su galaxia, id de verdad y
	 * propietario; null si no
	 */
	public static function guestOf( mapId : Int, list : Array<NetForeign> ) {
		var t = targets.get(mapId);
		if( t == null || t.mine || list == null ) return null;
		for( f in list ) if( f.pub == t.pub ) for( p in f.planets ) if( p.pid == t.pid && p.guest ) return t;
		return null;
	}

	/** nombre de un planeta de otro jugador (el de su galaxia), en el idioma actual */
	public static function planetName( mapId : Int ) : String {
		var t = targets.get(mapId);
		return t == null ? "?" : new StarNames(t.sector).planet(Std.int(t.pid / 10), t.pid % 10);
	}

	/**
	 * el id en el mapa del planeta pid de la galaxia pub con la lista list (targets queda con ella, como al hacer el mapa), o -1. Al
	 * volver a una partida que estaba en el planeta de otro jugador (ServerWorlds.sendRecord: foreignAt) el mapa aun no se ha hecho
	 */
	public static function mapIdOf( list : Array<NetForeign>, pub : String, pid : Int ) : Int {
		var d : ExpInfos = { sector : null, systems : [], shipPos : null, energy : 0, freeLicense : false };
		inject(d, list);
		for( id => t in targets ) if( t.pub == pub && t.pid == pid ) return id;
		return -1;
	}

	public static function inject( d : ExpInfos, list : Array<NetForeign> ) {
		targets = new Map();
		if( list == null ) return;
		var k = 0;
		for( f in list ) {
			var start = f.startSize == 0 ? null : { seed : f.startSeed, biome : f.startBiome, size : f.startSize };
			var fd = ExpOffline.make(f.seed, start, null, null, null, f.gone);
			var systems = new Map<Int, Bool>();
			for( p in f.planets ) {
				var at = ExpOffline.planet(fd, p.pid);
				if( at != null ) systems.set(at.s.id, true);
			}
			for( fs in fd.systems ) {
				if( !systems.exists(fs.id) ) continue;
				var sid = BASE + k;
				var copy : ExpSystem = {
					id : sid, seed : fs.seed, name : Lang.t("mp.system.of").split("%n%").join(f.owner),
					x : 4 + (k % 6) * 4, y : 4 + Std.int(k / 6) * 5, status : SOpen, planets : [],
				};
				k++;
				for( i in 0...fs.planets.length ) {
					var p = fs.planets[i];
					var st = Lambda.find(f.planets, q -> q.pid == p.id);
					// un estado que no existe (Msg acepta hasta 15; un servidor roto u hostil): cerrado. createEnumIndex lanzaba en
					// buildExplorer y la pantalla de carga no acababa nunca
					var status : ExpPlanetStatus = st == null || st.status < 0 || st.status >= STATUSES ? PForbidden : Type.createEnumIndex(ExpPlanetStatus, st.status);
					var id = sid * 10 + i;
					copy.planets.push({ id : id, seed : p.seed, size : p.size, distance : p.distance, name : p.name, status : status,
						gas : p.gas, biome : p.biome });
					targets.set(id, { pub : f.pub, pid : p.id, owner : f.owner, mine : status == PActive, sector : fd.sector.seed });
				}
				d.systems.push(copy);
			}
		}
	}

	/** cambio de idioma con el mapa abierto: "Sistema de XXXX" y los nombres de sus planetas (los de su galaxia) en el idioma
	    nuevo. ExpOffline.relabel deja estos sistemas: antes los llamaba como los del jugador ("Sistema Eskel...") */
	public static function relabel( d : ExpInfos ) {
		for( s in d.systems ) {
			if( !isForeign(s.id) ) continue;
			for( p in s.planets ) {
				var t = targets.get(p.id);
				if( t == null ) continue;
				s.name = Lang.t("mp.system.of").split("%n%").join(t.owner);
				p.name = new StarNames(t.sector).planet(Std.int(t.pid / 10), t.pid % 10);
			}
		}
	}
}
