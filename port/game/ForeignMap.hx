import Msg;
import ExpData;

/**
 * Multijugador (anadido del port): los sistemas de las galaxias de otros jugadores donde este tiene planetas abiertos (SForeign)
 * se anaden a su mapa como sistemas mas, "Sistema de XXXX", arriba a la izquierda del sector. En ellos solo se aterriza en lo
 * abierto para el (PInvited: explorador, PVisit: visita); el resto sale cerrado (PForbidden) y las cometas no salen nunca.
 * Sus ids van desde FIRST, por encima de los del jugador, y salen de su galaxia y su sistema alli (slotOf): los mismos con
 * cualquier lista. Antes eran BASE + el orden de la lista, que el servidor cambia (al reiniciar, con cada planeta guardado, con
 * una galaxia mas): la nave guardada junto a uno (uni.pos) aparecia junto al sistema de otro jugador. targets da, para cada
 * planeta, la galaxia y el id de verdad.
 */
class ForeignMap {

	public static inline var BASE = ExpOffline.FOREIGN;
	/** el primer id: los de antes (BASE + el orden de la lista), que guardan aun unas partidas, no caen en ningun sistema */
	static inline var FIRST = ExpOffline.FOREIGN_FIRST;
	/** huecos para los sistemas (un primo) */
	static inline var SLOTS = ExpOffline.FOREIGN_SLOTS;
	static var targets = new Map<Int, { pub : String, pid : Int, owner : String, mine : Bool, sector : Int }>();
	static var STATUSES = Type.getEnumConstructs(ExpPlanetStatus).length;

	public static inline function isForeign( systemId : Int ) return systemId >= BASE;

	/** galaxia (id publico de su descubridor) e id de verdad de un planeta del mapa; null si es del jugador */
	public static function target( mapId : Int ) return targets.get(mapId);

	/**
	 * planeta de otra galaxia cedido a este jugador (CTransfer), que se abandona desde el mapa como los suyos: su id de verdad, o
	 * -1. Se pide con su galaxia y su numero (CLeaveAccess de su propietario, GalaxyApp.askAbandon): antes con CAbandon, que solo
	 * lleva el numero, y no se ofrecia si su galaxia tenia licencia de uno igual u otro cedido lo llevaba tambien
	 */
	public static function abandonable( mapId : Int, uni : SaveData.UniInfo ) : Int {
		var t = targets.get(mapId);
		return t == null || !t.mine ? -1 : t.pid;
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

	/** el hueco del sistema sys de la galaxia pub, el mismo con cualquier lista (si choca con otro, inject toma el siguiente) */
	static function slotOf( pub : String, sys : Int ) : Int {
		var h = 7;
		for( i in 0...pub.length ) h = (h * 31 + StringTools.fastCodeAt(pub, i)) % SLOTS;
		return (h * 31 + sys) % SLOTS;
	}

	/**
	 * el primer hueco libre desde slot, el mismo que mirandolos uno tras otro; next lleva, de cada hueco ocupado, por donde seguir
	 * buscando, y los ocupados que cruza una busqueda quedan apuntando al libre. Antes se miraban uno a uno: con muchos sistemas
	 * en los mismos huecos (la misma galaxia muchas veces, o galaxias con el mismo hash) el mapa tardaba segundos en hacerse
	 */
	static function freeSlot( next : Map<Int, Int>, slot : Int ) : Int {
		var free = slot;
		while( next.exists(free) ) free = next.get(free);
		while( slot != free ) {
			var n = next.get(slot);
			next.set(slot, free);
			slot = n;
		}
		return free;
	}

	public static function inject( d : ExpInfos, list : Array<NetForeign> ) {
		targets = new Map();
		if( list == null ) return;
		// por su galaxia: el mismo orden, y el mismo sitio en el sector, con la lista en cualquier orden
		var sorted = list.copy();
		sorted.sort((a, b) -> a.pub < b.pub ? -1 : (a.pub > b.pub ? 1 : 0));
		var next = new Map<Int, Int>();
		var k = 0;
		for( f in sorted ) {
			var start = f.startSize == 0 ? null : { seed : f.startSeed, biome : f.startBiome, size : f.startSize };
			var fd = ExpOffline.make(f.seed, start, null, null, null, f.gone);
			var systems = new Map<Int, Bool>();
			for( p in f.planets ) {
				var at = ExpOffline.planet(fd, p.pid);
				if( at != null ) systems.set(at.s.id, true);
			}
			for( fs in fd.systems ) {
				if( !systems.exists(fs.id) ) continue;
				// todos los huecos ocupados: los demas sistemas se quedan fuera. Antes se buscaba un hueco libre sin fin (mas de
				// SLOTS sistemas: no caben en un SForeign, NetSanitize.foreign los acota antes, pero inject acaba con cualquier lista)
				if( k >= SLOTS ) return;
				var slot = freeSlot(next, slotOf(f.pub, fs.id));
				next.set(slot, (slot + 1) % SLOTS);
				var sid = FIRST + slot;
				var spot = ExpOffline.foreignSpot(k);
				var copy : ExpSystem = {
					id : sid, seed : fs.seed, name : Lang.t("mp.system.of").split("%n%").join(f.owner),
					x : spot.x, y : spot.y, status : SOpen, planets : [],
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
