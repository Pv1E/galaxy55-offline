import Common;

/**
 * Nombres de los bloques y de las cargas de la base del servidor (anadido del port, multijugador). La base guarda los bloques por
 * su numero de Block.all (planet_edits, las casillas de las partidas, de las cantinas y de los contenedores, la nave) y las cargas
 * por su numero de ChargeKind, y esos numeros cambian de una version a otra: cada BlockKind nuevo corre todos los kubes del editor
 * (KubeCore los pone detras del ultimo). Por eso guarda tambien la tabla con la que se escribio (ServerDb.syncNames, meta "blocks":
 * el nombre de cada numero como en las partidas solo, SaveNames: el constructor de BlockKind o "editor:<archivo>#<variante>" con el
 * archivo del kube del servidor, ServerKubes.ids; y meta "charges") y, si al abrirla no es la de este servidor, todo pasa a los
 * numeros de ahora. Un nombre que esta version no conoce pasa a un bloque de remplazo de SaveNames (el aspecto de BKubeMystery),
 * que vuelve a escribirse con su nombre.
 */
class ServerNames {

	/** el archivo de cada kube del editor del servidor por su numero (ServerKubes.ids) */
	public var kubeIds : Array<String>;

	public function new( kubeIds : Array<String> ) {
		this.kubeIds = kubeIds == null ? [] : kubeIds;
	}

	/** el nombre de cada numero de Block.all ("" = un numero de kube del editor que no es de ningun archivo) */
	public function table() : Array<String> {
		var kinds = Type.getEnumConstructs(BlockKind);
		var out = [];
		for( i in 0...Block.all.length ) {
			var p = SaveNames.placeholderName(Block.all[i]);
			if( p != null ) out.push(p);
			else if( i < kinds.length ) out.push(kinds[i]);
			else {
				// los bloques de los kubes del editor van justo detras de los de BlockKind (KubeCore.newBlock; SaveNames los reserva
				// todos antes del primer bloque de remplazo)
				var n = Std.int((i - kinds.length) / KubeCore.PER);
				var id = n < kubeIds.length ? kubeIds[n] : null;
				out.push(id == null || id == "" ? "" : SaveNames.EDITOR + id + "#" + ((i - kinds.length) % KubeCore.PER));
			}
		}
		return out;
	}

	/** el numero de ahora de un nombre de la tabla */
	public function resolve( name : String ) : Int {
		if( name == null || name == "" ) return 0;
		// los kubes del editor por el archivo del servidor (no los de SaveNames.editorKubes, que en el anfitrion son los del juego)
		if( StringTools.startsWith(name, SaveNames.EDITOR) ) {
			var e = SaveNames.parseEditor(name);
			var n = e == null ? -1 : kubeIds.indexOf(e.id);
			// un kube que ya no tiene numero (kubes.json perdido y sin su archivo): de remplazo, con su nombre
			if( n < 0 ) return SaveNames.placeholderFor(name).index;
			return KubeCore.blocksFor(n)[e.variant < KubeCore.PER ? e.variant : 0].index;
		}
		return SaveNames.resolve(name).index;
	}

	/**
	 * numero viejo -> numero de ahora de lo escrito con la tabla old; null si es el mismo para todos (nada que cambiar). Los numeros
	 * sin nombre ("") no los usa nada: no cuentan para decidirlo
	 */
	public function remap( old : Array<String> ) : Array<Int> {
		var map = [for( n in old ) resolve(n)];
		for( i in 0...map.length ) if( map[i] != i && old[i] != "" ) return map;
		return null;
	}

	/** el nombre de cada carga (ChargeKind) */
	public static function chargeTable() : Array<String> return Type.getEnumConstructs(ChargeKind);

	/** numero viejo -> numero de ahora de las cargas (-1: esta version no la conoce); null si son los mismos */
	public static function chargeRemap( old : Array<String> ) : Array<Int> {
		var map = [for( n in old ) SaveNames.resolveCharge(n)];
		for( i in 0...map.length ) if( map[i] != i ) return map;
		return null;
	}

	// ---------------------------------------------------------------- lo guardado, a los numeros de ahora (null: no cambian)

	/** un numero fuera de la tabla vieja no era de ningun bloque: aire */
	static inline function block( map : Array<Int>, k : Int ) : Int return map == null ? k : (k >= 0 && k < map.length ? map[k] : 0);

	static inline function charge( map : Array<Int>, c : Int ) : Int return map == null ? c : (c >= 0 && c < map.length ? map[c] : -1);

	/** pares [celda, bloque | nivel del agua << 16] de planet_edits; las claves negativas son del mar (nivel, contador), no bloques */
	public static function mapPairs( pairs : Array<Int>, map : Array<Int> ) {
		var i = 0;
		while( i + 1 < pairs.length ) {
			if( pairs[i] >= 0 ) {
				var k = block(map, pairs[i + 1] & 0xFFFF);
				pairs[i + 1] = k == 0 ? 0 : (pairs[i + 1] & ~0xFFFF) | k;
			}
			i += 2;
		}
	}

	/** casillas en JSON ({ k, n } o null, cada una en su sitio); la que queda sin bloque, vacia */
	static function mapSlots( a : Array<Dynamic>, map : Array<Int> ) : Array<Dynamic> {
		if( a == null || map == null ) return a;
		var out : Array<Dynamic> = [];
		for( s in a ) {
			var k = s == null ? 0 : block(map, Std.int(s.k));
			out.push(k == 0 ? null : { k : k, n : Std.int(s.n) });
		}
		return out;
	}

	/** cargas en JSON ({ c, n }); las que esta version no conoce se quitan (como al leer una partida solo, SaveArchive.decode) */
	static function mapCharges( a : Array<Dynamic>, map : Array<Int> ) : Array<Dynamic> {
		if( a == null || map == null ) return a;
		var out : Array<Dynamic> = [];
		for( c in a ) {
			var k = c == null ? -1 : charge(map, Std.int(c.c));
			if( k >= 0 ) out.push({ c : k, n : Std.int(c.n) });
		}
		return out;
	}

	/** una cantina de planet_chests (Protocol.BlockInventory en JSON) */
	public static function mapChest( json : String, map : Array<Int> ) : String {
		var a : Array<Dynamic> = haxe.Json.parse(json);
		return haxe.Json.stringify(mapSlots(a, map));
	}

	/** los regalos que esperan a un jugador (meta "gifts:<uid>", ServerGifts.GiftBox en JSON): las casillas de cada uno */
	public static function mapGifts( json : String, map : Array<Int> ) : String {
		var o : Dynamic = haxe.Json.parse(json);
		if( o == null || !Std.isOfType(o.l, Array) ) return json;
		var l : Array<Dynamic> = o.l;
		for( g in l ) if( g != null ) g.items = mapSlots(g.items, map);
		return haxe.Json.stringify(o);
	}

	/** un contenedor de planet_loot (DeathDrops.DeathDropInfo en JSON) */
	public static function mapLoot( json : String, map : Array<Int>, cmap : Array<Int> ) : String {
		var o : Dynamic = haxe.Json.parse(json);
		if( o == null ) return json;
		o.t = mapSlots(o.t, map);
		o.charges = mapCharges(o.charges, cmap);
		return haxe.Json.stringify(o);
	}

	/**
	 * La partida de un jugador (players.record, SaveInfo en JSON): cada bloque (SaveNames.mapBlocks: casillas, cantinas de la nave,
	 * stockage, celdas de la nave y del planeta, la nave del hangar, el tutorial, el robot) y cada carga. Se lee y se escribe como al
	 * entrar (SaveData.parse, ServerWorlds.onLogin). null si no se puede leer (se queda como esta)
	 */
	public static function mapRecord( json : String, uid : String, map : Array<Int>, cmap : Array<Int> ) : String {
		var info = SaveData.parse(haxe.Json.parse(json), uid);
		if( info == null ) return null;
		function slots( t : Protocol.BlockInventory ) {
			if( t != null ) for( i in 0...t.length ) if( t[i] != null && t[i].k == 0 ) t[i] = null;
		}
		function charges( c : Protocol.UserCharges ) : Protocol.UserCharges {
			if( c == null || cmap == null ) return c;
			return [for( x in c ) if( charge(cmap, x.c) >= 0 ) { c : charge(cmap, x.c), n : x.n }];
		}
		if( map != null ) {
			SaveNames.mapBlocks(info, function( k, _ ) return block(map, k));
			if( info.inv != null ) slots(info.inv.t);
			if( info.chests != null ) for( c in info.chests ) slots(c.t);
			if( info.storage != null ) slots(info.storage.t);
			if( info.deathDrops != null ) for( d in info.deathDrops ) slots(d.t);
		}
		if( info.inv != null ) info.inv.charges = charges(info.inv.charges);
		if( info.storage != null ) info.storage.charges = charges(info.storage.charges);
		if( info.deathDrops != null ) for( d in info.deathDrops ) d.charges = charges(d.charges);
		// el robot comerciante: "b<bloque>" (ya cambiado) y "c<carga>"; lo que se queda sin bloque o sin carga se quita
		if( info.market != null && info.market.items != null ) {
			var items = [];
			for( it in info.market.items ) {
				var n = it.key != null && it.key.length > 1 ? Std.parseInt(it.key.substr(1)) : null;
				if( n != null && it.key.charAt(0) == "b" && n == 0 ) continue;
				if( n != null && it.key.charAt(0) == "c" ) {
					var c = charge(cmap, n);
					if( c < 0 ) continue;
					it.key = "c" + c;
				}
				items.push(it);
			}
			info.market.items = items;
		}
		return haxe.Json.stringify(info);
	}
}
