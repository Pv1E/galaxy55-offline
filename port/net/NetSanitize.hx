import Common;

/**
 * Lo que manda el servidor, antes de que el juego lo use (anadido del port, multijugador). Msg acota los numeros pero no sabe
 * cuantos bloques tiene este juego ni el tamano de cada mundo: un servidor roto u hostil, o uno con sus propios bloques de
 * remplazo (nombres que solo conoce el, detras de su Block.all), dejaba indices fuera del Block.all de aqui (Block.all[k] nulo
 * en la barra, la nave o las pantallas) y celdas fuera del mundo (WorldData.setCell). Un bloque que no existe pasa a un Kube
 * misterioso en las casillas (se ve que hay algo) y a aire en las celdas, como NetGame.apply. Sin nada del juego: lo prueban
 * SaveTest y NetTest (con lo que manda un servidor de verdad, que debe quedar igual)
 */
class NetSanitize {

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

	/**
	 * La partida del servidor (SRecord, SaveData.parse: numeros de bloque tal cual) con lo que este juego puede usar: bloques que
	 * existen (casillas: Kube misterioso; celdas: aire), cambios dentro de su mundo, una nave valida (si no, la de serie), los
	 * bloques del tutorial en su mundo (tutoSpots) y cargas de ChargeKind. false si no se puede jugar: un bioma que no existe o un
	 * tamano que no es de planeta (como en Msg, 1 a 8)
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
		function charges( l : Protocol.UserCharges ) {
			if( l == null ) return;
			var ok = [for( c in l ) if( netCharge(c.c) ) c];
			l.splice(0, l.length);
			for( c in ok ) l.push(c);
		}
		if( info.inv != null ) charges(info.inv.charges);
		if( info.storage != null ) charges(info.storage.charges);
		return true;
	}
}
