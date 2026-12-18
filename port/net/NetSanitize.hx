import Common;

/**
 * Lo que manda el servidor, antes de que el juego lo use (anadido del port, multijugador). Msg acota los numeros pero no sabe
 * cuantos bloques tiene este juego ni el tamano de cada mundo: un servidor roto u hostil, o uno con sus propios bloques de
 * remplazo (nombres que solo conoce el, detras de su Block.all), dejaba indices fuera del Block.all de aqui (Block.all[k] nulo
 * en la barra, la nave o las pantallas) y celdas fuera del mundo (WorldData.setCell). Un bloque que no existe pasa a un Kube
 * misterioso en las casillas (se ve que hay algo) y a aire en las celdas, como NetGame.apply. Sin nada del juego: lo prueban
 * SaveTest y NetTest (con lo que manda un servidor de verdad, que debe quedar igual)
 */
@:access(SaveData)
class NetSanitize {

	/** casillas de una lista de bloques como mucho (Msg.readSlots) */
	public static inline var SLOTS_MAX = 256;
	/** cargas de un inventario o un stockage como mucho (Msg.readInv) */
	public static inline var CHARGES_MAX = 16;
	/**
	 * sistemas desaparecidos como mucho (UniInfo.gone): los de otro jugador que caben en SForeign (Msg). Con unos 2000, StarNames
	 * se quedaba sin estrellas para los que los sustituyen y ExpOffline.make no acababa nunca
	 */
	public static inline var GONE_MAX = 1024;
	/** planetas de una galaxia de otro jugador como mucho (SForeign): todos los de sus sistemas (de 2 a StarNames.SLOTS cada uno) */
	public static inline var FOREIGN_PLANETS = ExpData.ExpOffline.SYSTEMS * StarNames.SLOTS;
	/**
	 * sistemas que el mapa hace como mucho para las galaxias de otros jugadores (SForeign, ForeignMap.inject): los SYSTEMS de cada
	 * una mas uno por sistema desaparecido (ExpOffline.make). Los de la lista mas larga que cabe en Msg sin desaparecidos
	 * (PLAYERS_MAX galaxias): con 2000 galaxias de 1000 desaparecidos (una trama de 4 Mio) el mapa tardaba minutos
	 */
	public static inline var FOREIGN_SYSTEMS = Msg.PLAYERS_MAX * ExpData.ExpOffline.SYSTEMS;
	/** la Base de datos ESCorp en JSON como mucho: la misma que el servidor toma del juego (ServerWorlds.KUB_MAX) */
	public static inline var KUB_MAX = 256 << 10;
	/** sitio en altura que se toma (como en Msg: z de -1e3 a 1e4) */
	static inline var Z_MIN = -1e3;
	static inline var Z_MAX = 1e4;

	/** k es un bloque de este juego (0 = aire no lo es). Antes de decir que no se reservan los bloques de los kubes del editor:
	    tienen los mismos indices que en el servidor (como SaveNames) */
	static function knownBlock( k : Int ) : Bool {
		if( k <= 0 ) return false;
		if( k >= Block.all.length ) KubeCore.reserveAll();
		return k < Block.all.length;
	}

	static inline function mystery() return Block.get(BKubeMystery).index;

	/** casilla de bloques del servidor (SInventory, SChest, SPatch "storage"): null si esta vacia o sin cantidad; un bloque que
	    no existe aqui, Kube misterioso */
	public static function netSlot( s : Null<{ k : Int, n : Int }> ) : Null<{ k : Int, n : Int }>
		return s == null || s.k <= 0 || s.n <= 0 ? null : { k : knownBlock(s.k) ? s.k : mystery(), n : s.n };

	/** carga del servidor: false si no es de ChargeKind (Msg acepta hasta 15; la tienda hace createEnumIndex) */
	public static inline function netCharge( c : Int ) return c >= 0 && c < StorageData.CHARGE_KINDS;

	/** lado en celdas del mundo de un planeta (WorldData.new: las cometas van aparte) */
	public static function worldCells( sizeChunks : Int, biome : String ) return CometRules.isComet(biome) ? CometRules.SIZE : sizeChunks << Const.BITS;

	/** un bioma de este juego (WorldData.new hace createEnum: con otro lanzaba al crear el mundo) */
	public static function knownBiome( biome : String ) return biome != null && Type.getEnumConstructs(BiomeKind).indexOf(biome) >= 0;

	/**
	 * Cambios de un mundo del servidor (SPlanetData; los de la partida y de la nave en SRecord), pares [celda, bloque | nivel << 16]:
	 * sin celdas fuera de un mundo de side de lado y con aire en vez de un bloque que no existe aqui (con su nivel). Las claves
	 * negativas son del mar y WorldData.applySaved ya las acota
	 */
	public static function netEdits( e : Array<Int>, side : Int ) : Array<Int> {
		if( e == null ) return null;
		var cols = side * side, out = [];
		var i = 0;
		while( i + 1 < e.length ) {
			var key = e[i], v = e[i + 1];
			i += 2;
			if( key >= 0 ) {
				if( key >> WorldData.ZBITS >= cols ) continue;
				if( v & 0xFFFF != 0 && !knownBlock(v & 0xFFFF) ) v &= ~0xFFFF;
			}
			out.push(key);
			out.push(v);
		}
		return out;
	}

	/**
	 * La nave de la zona construible del servidor (SRecord, SPatch "ship"): null si no tiene la forma de una nave (zlib en base64
	 * de sx, sy, sz, como mucho los de Hangar, y 2 bytes por celda, con su entrada, que Ship usa siempre); un bloque que no existe
	 * aqui pasa a aire
	 */
	public static function netShipData( data : String ) : Null<String> {
		var raw = try haxe.zip.Uncompress.run(haxe.crypto.Base64.decode(data)) catch( e : Dynamic ) null;
		if( raw == null || raw.length < 3 ) return null;
		var sx = raw.get(0), sy = raw.get(1), sz = raw.get(2), n = raw.get(0) * raw.get(1) * raw.get(2);
		if( sx < 1 || sy < 1 || sz < 1 || sx > Hangar.SX || sy > Hangar.SY || sz > Hangar.SZ || raw.length < 3 + n * 2 ) return null;
		var entry = false, unknown = false;
		for( i in 0...n ) {
			var id = raw.get(3 + i * 2) | (raw.get(4 + i * 2) << 8);
			if( id == Type.enumIndex(BShipEntry) ) entry = true;
			else if( id != 0 && !knownBlock(id) ) unknown = true;
		}
		if( !entry ) return null;
		return unknown ? SaveNames.mapShipData(data, function( id ) return knownBlock(id) ? id : 0) : data;
	}

	/**
	 * Donde puso el servidor los bloques del tutorial (SPatch "tuto", SRecord; TutoSetup.seedPlanet): grupos de 4 enteros
	 * [x, y, z, bloque] con x e y dentro de un mundo de side de lado, z entre 0 y HEIGHT y un bloque de este juego. Si no, null:
	 * el tutorial sigue sin marcarlos. Antes se tomaba cualquier cosa: una celda fuera del mundo se leia en cada imagen
	 * (TutoTargets, Tutorial.broken) fuera de WorldData.cells, porque voxel solo da una vuelta (en el navegador el juego se
	 * paraba), y un texto en vez de la lista lanzaba al tomarlo
	 */
	public static function tutoSpots( v : Dynamic, side : Int ) : Null<Array<Int>> {
		if( v == null || !Std.isOfType(v, Array) ) return null;
		var a : Array<Dynamic> = v;
		if( a.length % 4 != 0 ) return null;
		var out = [];
		for( i in 0...a.length ) {
			var n : Dynamic = a[i];
			if( !Std.isOfType(n, Int) ) return null;
			var x : Int = n;
			var ok = switch( i & 3 ) {
				case 0, 1: x >= 0 && x < side;
				case 2: x >= 0 && x < WorldData.HEIGHT;
				default: knownBlock(x);
			}
			if( !ok ) return null;
			out.push(x);
		}
		return out;
	}

	// ---------------------------------------------------------------- SPatch

	/*
	 * Un campo de la partida que manda el servidor (SPatch, GalaxyApp.applyPatch) leido como el de una partida (los lectores de
	 * SaveData: numeros donde van numeros, listas donde van listas) y con lo que este juego puede usar; null si no tiene esa forma,
	 * y el juego se queda con el de antes. Antes se tomaba tal cual: con otro tipo (un numero en vez de un objeto, un texto en vez
	 * de una lista) HashLink lanzaba al tomarlo y el juego se cerraba; en el navegador, un objeto con length en vez de una lista se
	 * recorria hasta ese numero
	 */

	/** un objeto JSON: ni un texto, ni una lista, ni un numero */
	static function isObject( v : Dynamic ) : Bool
		return v != null && Reflect.isObject(v) && !Std.isOfType(v, String) && !Std.isOfType(v, Array);

	/** o leido con f (lanza con lo que no entiende; en HashLink tambien al tomar un campo de un numero); null si no se puede */
	static function read<T>( o : Dynamic, f : Dynamic -> T ) : Null<T> {
		if( !isObject(o) ) return null;
		return try f(o) catch( e : Dynamic ) null;
	}

	/** casillas de bloques en JSON: como mucho SLOTS_MAX, sin bloques que no existen (netSlot). Lanza si no tienen esa forma */
	static function slots( o : Dynamic ) : Protocol.BlockInventory {
		var t = SaveData.readSlots(o);
		if( t.length > SLOTS_MAX ) throw "demasiadas casillas";
		return [for( s in t ) netSlot(s)];
	}

	/** un planeta del mapa (UniInfo.main): null o un numero de 0 en adelante (los mensajes del juego no llevan negativos) */
	static function planetId( v : Dynamic ) : Null<Int> {
		if( v == null ) return null;
		var id = SaveData.int(v);
		if( id < 0 ) throw "planeta " + id;
		return id;
	}

	/** planetas del mapa (licencias, abandonados): null o una lista de numeros de 0 en adelante */
	static function planetIds( v : Dynamic ) : Array<Int> {
		var l = SaveData.ints(v);
		if( l != null ) for( id in l ) if( id < 0 ) throw "planeta " + id;
		return l;
	}

	/** sistemas desaparecidos: null o como mucho GONE_MAX */
	static function goneIds( v : Dynamic ) : Array<Int> {
		var l = SaveData.ints(v);
		if( l != null && l.length > GONE_MAX ) throw "demasiados sistemas";
		return l;
	}

	/**
	 * Niveles de las mejoras (SaveInfo.upgradeLevels; SRecord, SPatch "escorp"): el de una mejora con tope (EscorpUpgrades.ALL)
	 * fuera de 0..tope no se toma (nivel 0). Antes se tomaba cualquiera: con STORAGE_SLOTS a 30 millones, StorageData.ensure
	 * anadia 60 millones de casillas (dos minutos parado) y con mas se quedaba sin memoria
	 */
	public static function levels( l : haxe.DynamicAccess<Int> ) : haxe.DynamicAccess<Int> {
		if( l == null ) return null;
		for( u in EscorpUpgrades.ALL )
			if( u.max != null && l.exists(u.id) ) {
				var n = l.get(u.id);
				if( n < 0 || n > u.max ) l.remove(u.id);
			}
		return l;
	}

	/** SPatch "chests": las cantinas de la nave [{ key, t }] (ShipChests.toJson); una que no tiene esa forma no se toma */
	public static function chests( v : Dynamic ) : Null<Array<{ key : String, t : Protocol.BlockInventory }>> {
		if( !Std.isOfType(v, Array) ) return null;
		var out = [];
		for( c in (v : Array<Dynamic>) ) {
			var t = read(c, function( o ) return Std.isOfType(o.key, String) && ShipChests.isShip(o.key) ? slots(o.t) : null);
			if( t != null ) out.push({ key : (c.key : String), t : t });
		}
		return out;
	}

	/**
	 * Contratos de la ESCorp (SPatch "contracts", y los de SRecord con activeContracts) leidos como los de una partida
	 * (SaveData.parseContracts), con como mucho tantos en curso como lineas tiene un tablero (Contracts.config.count): no se puede
	 * tomar ninguno mas (Contracts.offered solo ofrece las lineas que dejan libres). Antes se tomaban todos: el panel de los
	 * contratos hace una linea por cada uno y se rehace con cada SPatch, y con miles se quedaba parado
	 */
	public static function contracts( v : Dynamic ) : Null<Contracts.ContractsInfo> return activeContracts(SaveData.parseContracts(v));

	static function activeContracts( c : Contracts.ContractsInfo ) : Contracts.ContractsInfo {
		var max = Contracts.config.count;
		if( c != null && c.active != null && c.active.length > max ) c.active.splice(max, c.active.length - max);
		return c;
	}

	/** SPatch "storage": el stockage { t, charges } (sin bloques ni cargas que no existen aqui) */
	public static function storage( v : Dynamic ) : Null<{ t : Protocol.BlockInventory, charges : Protocol.UserCharges }> {
		return read(v, function( o ) {
			if( o.t == null || o.charges == null ) return null;
			var ch = SaveData.readCharges(o.charges);
			if( ch.length > CHARGES_MAX ) throw "demasiadas cargas";
			return { t : slots(o.t), charges : [for( c in ch ) if( netCharge(c.c) ) c] };
		});
	}

	/** SPatch "market": precios y existencias del robot comerciante */
	public static function market( v : Dynamic ) : Null<Market.MarketInfo> return read(v, SaveData.readMarket);

	/** SPatch "special": el contrato especial */
	public static function special( v : Dynamic ) : Null<Contracts.SpecialInfo> return read(v, SaveData.readSpecial);

	/** SPatch "escorp": las mejoras de la ESCorp (EscorpUpgrades.state), con sus niveles dentro de sus topes (levels) */
	public static function escorp( v : Dynamic ) : Null<{ upgrades : Array<String>, levels : haxe.DynamicAccess<Int>, off : Array<String>, keepMain : Null<Int> }> {
		return read(v, function( o ) return { upgrades : SaveData.strs(o.upgrades), levels : levels(SaveData.readLevels(o.levels)), off : SaveData.strs(o.off),
			keepMain : o.keepMain == null ? null : SaveData.int(o.keepMain) });
	}

	/** SPatch "main": el planeta principal, cuando se cambio y cuantas veces */
	public static function mainPlanet( v : Dynamic ) : Null<{ main : Null<Int>, mainTime : Null<Float>, mainChanges : Null<Int> }> {
		return read(v, function( o ) return { main : planetId(o.main), mainTime : o.mainTime == null ? null : SaveData.num(o.mainTime),
			mainChanges : o.mainChanges == null ? null : SaveData.int(o.mainChanges) });
	}

	/** SPatch "licenses": las licencias, el principal y, tras un abandono, los abandonados y los sistemas desaparecidos */
	public static function licenses( v : Dynamic ) : Null<{ licenses : Array<Int>, main : Null<Int>, abandoned : Array<Int>, gone : Array<Int> }> {
		return read(v, function( o ) return { licenses : planetIds(o.licenses), main : planetId(o.main), abandoned : planetIds(o.abandoned), gone : goneIds(o.gone) });
	}

	// ---------------------------------------------------------------- SForeign

	/**
	 * Galaxias de otros jugadores (SForeign) que el mapa puede hacer: cada una una vez (la primera con su id publico), con
	 * FOREIGN_PLANETS planetas como mucho y, por orden de id publico como las pone el mapa, las que caben en FOREIGN_SYSTEMS; las
	 * demas se quedan fuera. La lista de un servidor de verdad (ServerWorlds.sendForeign) queda igual. Antes una lista hostil que
	 * cabe en Msg paraba el juego minutos al hacer el mapa (ForeignMap.inject: ExpOffline.make con cada galaxia)
	 */
	public static function foreign( list : Array<Msg.NetForeign> ) : Array<Msg.NetForeign> {
		if( list == null ) return [];
		var seen = new Map<String, Bool>(), once = [];
		for( f in list ) {
			if( f == null || f.pub == null || f.gone == null || f.planets == null || f.gone.length > GONE_MAX || seen.exists(f.pub) ) continue;
			seen.set(f.pub, true);
			once.push(f);
		}
		var sorted = once.copy();
		sorted.sort((a, b) -> a.pub < b.pub ? -1 : (a.pub > b.pub ? 1 : 0));
		var fits = new Map<String, Bool>(), systems = 0;
		for( f in sorted ) {
			var n = ExpData.ExpOffline.SYSTEMS + f.gone.length;
			if( systems + n > FOREIGN_SYSTEMS ) continue;
			systems += n;
			fits.set(f.pub, true);
		}
		return [for( f in once ) if( fits.exists(f.pub) )
			f.planets.length <= FOREIGN_PLANETS ? f : { pub : f.pub, owner : f.owner, seed : f.seed, startSeed : f.startSeed,
				startBiome : f.startBiome, startSize : f.startSize, gone : f.gone, planets : f.planets.slice(0, FOREIGN_PLANETS) }];
	}

	// ---------------------------------------------------------------- SRecord

	/**
	 * La partida del servidor (SRecord, SaveData.parse: numeros de bloque tal cual) con lo que este juego puede usar: bloques que
	 * existen (casillas: Kube misterioso; celdas: aire), cambios dentro de su mundo, una nave valida (si no, la de serie), los
	 * bloques del tutorial en su mundo (tutoSpots) y cargas de ChargeKind. false si no se puede jugar: un bioma que no existe o un
	 * tamano que no es de planeta (como en Msg, 1 a 8). Tambien lo que no cabe en los mensajes de la partida (Msg) y hacia
	 * pararse o cerrarse el juego: listas de casillas y cargas mas largas, mejoras por encima de su tope (levels), mas sistemas
	 * desaparecidos (GONE_MAX), planetas negativos, una Base de datos ESCorp mas grande que la que toma el servidor y un sitio en
	 * altura fuera del de Msg (en la nave, como una partida nueva)
	 */
	public static function sanitizeRecord( info : SaveData.SaveInfo ) : Bool {
		if( !knownBiome(info.biome) || info.sizeChunks < 1 || info.sizeChunks > 8 ) return false;
		if( info.shipData != null ) info.shipData = netShipData(info.shipData);
		info.edits = netEdits(info.edits, worldCells(info.sizeChunks, info.biome));
		if( info.tuto != null && info.tuto.spots != null ) info.tuto.spots = tutoSpots(info.tuto.spots, worldCells(info.sizeChunks, info.biome));
		info.shipEdits = netEdits(info.shipEdits, 1 << Const.BITS);
		// los de los planetas visitados no se usan en multijugador (llegan en SPlanetData) y el servidor los manda vacios
		if( info.uni != null && info.uni.planets != null ) for( p in info.uni.planets ) p.edits = [];
		// las claves "b<numero>" del mercado no se tocan: una que no es de ninguna mercancia no se usa
		var market = info.market;
		info.market = null;
		SaveNames.mapBlocks(info, function( k, where ) return k == 0 || knownBlock(k) ? k : where == "items" ? mystery() : 0);
		info.market = market;
		// las casillas de mas no se toman: la barra y las pantallas hacian una por casilla (millones: sin memoria)
		function cut( t : Protocol.BlockInventory ) if( t != null && t.length > SLOTS_MAX ) t.splice(SLOTS_MAX, t.length - SLOTS_MAX);
		function charges( l : Protocol.UserCharges ) {
			if( l == null ) return;
			var ok = [for( c in l ) if( netCharge(c.c) ) c];
			l.splice(0, l.length);
			for( c in ok ) if( l.length < CHARGES_MAX ) l.push(c);
		}
		if( info.inv != null ) {
			cut(info.inv.t);
			charges(info.inv.charges);
		}
		if( info.storage != null ) {
			cut(info.storage.t);
			charges(info.storage.charges);
		}
		if( info.chests != null ) for( c in info.chests ) cut(c.t);
		info.upgradeLevels = levels(info.upgradeLevels);
		info.contracts = activeContracts(info.contracts);
		var u = info.uni;
		if( u != null ) {
			if( u.gone != null && u.gone.length > GONE_MAX ) u.gone = [];
			// un planeta negativo no se puede mandar (NetWriter.uint lanza): Liberar, Acceso o Hacer principal cerraban el juego
			if( u.licenses != null ) u.licenses = [for( id in u.licenses ) if( id >= 0 ) id];
			if( u.abandoned != null ) u.abandoned = [for( id in u.abandoned ) if( id >= 0 ) id];
			if( u.main != null && u.main < 0 ) u.main = null;
		}
		// la Base de datos se mira por cada ficha al cargar (Kubindex.state): con listas de millones, decenas de segundos parado
		if( info.kub != null && haxe.Json.stringify(info.kub).length > KUB_MAX ) info.kub = Kubindex.empty();
		// muy arriba, el juego bajaba una a una las alturas hasta la nave (WorldData.inShip): segundos parado y una caida sin fin
		if( !(info.pz >= Z_MIN && info.pz <= Z_MAX) ) {
			info.px = -1;
			info.py = -1;
			info.pz = -1;
		}
		return true;
	}
}
