import Common;

/**
 * Cantinas de la nave (anadido del port): los Conteneurs ESCorp puestos en la nave, claves "s:x,y,z" de SaveInfo.chests con la
 * celda de la nave en vuelo (la de ShipData.parse, la de ServerShip y la de GameView.chestKey a bordo, en el hangar y en la nave
 * nodriza). Cada una tiene un solo contenido, el de a bordo: el hangar no lo abre ni lo copia y la nodriza abre el mismo (en
 * multijugador, el del servidor). Una nave nueva del hangar no puede quitar una cantina con algo dentro: ni una del plano (alli no
 * se rompe llena) ni una puesta a bordo en una zona del sintetizador (una nave nueva quita esas zonas, SaveInfo.shipEdits = []).
 * El servidor mira lo mismo (ServerShip.saveShip), y lo que se quedo sin cantina con versiones de antes vuelve como regalo
 * (ServerGifts.recoverShipChests).
 */
class ShipChests {

	public static inline var PREFIX = "s:";

	public static inline function key( x : Int, y : Int, z : Int ) return PREFIX + x + "," + y + "," + z;

	public static inline function isShip( k : String ) return StringTools.startsWith(k, PREFIX);

	/** la celda de una clave de la nave (null si no lo es) */
	public static function cell( k : String ) : { x : Int, y : Int, z : Int } {
		if( !isShip(k) ) return null;
		var p = k.substr(PREFIX.length).split(",");
		if( p.length != 3 ) return null;
		var x = Std.parseInt(p[0]), y = Std.parseInt(p[1]), z = Std.parseInt(p[2]);
		return x == null || y == null || z == null ? null : { x : x, y : y, z : z };
	}

	/** sin nada dentro */
	public static function isEmpty( t : Protocol.BlockInventory ) : Bool {
		if( t != null ) for( s in t ) if( s != null && s.n > 0 ) return false;
		return true;
	}

	/** el contenido de la cantina de clave k (null si no hay) */
	public static function find( chests : Array<{ key : String, t : Protocol.BlockInventory }>, k : String ) : Protocol.BlockInventory {
		if( chests != null ) for( c in chests ) if( c.key == k ) return c.t;
		return null;
	}

	/** las claves de las celdas con una cantina (PContainer) del plano de una nave */
	public static function containers( plan : ShipData.ShipDataInfo ) : Map<String, Bool> {
		var out = new Map<String, Bool>();
		for( c in plan.cells ) {
			var b = c.id < Block.all.length ? Block.all[c.id] : null;
			if( b != null && b.hasProp(PContainer) ) out.set(key(c.x, c.y, c.z), true);
		}
		return out;
	}

	/** hay una cantina en la celda de la clave k de la nave w (la de a bordo, con sus cambios: ServerShip.world, Ship.world) */
	public static function inWorld( w : WorldData, k : String ) : Bool {
		var c = cell(k);
		var b = c == null ? null : w.block(c.x, c.y, c.z);
		return b != null && b.hasProp(PContainer);
	}

	/**
	 * las cantinas puestas a bordo en las zonas del sintetizador (w: la nave con sus cambios): no son del plano, el hangar no las
	 * tiene y una nave nueva las quita
	 */
	public static function inCraftZones( w : WorldData, crafts : Array<ShipData.CraftArea> ) : Map<String, Bool> {
		var out = new Map<String, Bool>();
		for( c in crafts )
			for( dx in 0...c.w )
				for( dy in 0...c.h )
					for( dz in 0...c.heights[dx][dy] ) {
						var b = w.block(c.x + dx, c.y + dy, c.z + dz);
						if( b != null && b.hasProp(PContainer) ) out.set(key(c.x + dx, c.y + dy, c.z + dz), true);
					}
		return out;
	}

	/** las cantinas de la nave con algo dentro cuya celda no tiene una cantina segun has */
	public static function lost( chests : Array<{ key : String, t : Protocol.BlockInventory }>, has : String -> Bool ) {
		if( chests == null ) return [];
		return [for( c in chests ) if( isShip(c.key) && !has(c.key) && !isEmpty(c.t) ) c];
	}

	/** las cantinas de la nave vacias cuya celda no tiene una cantina segun has: no guardan nada, se borran */
	public static function prune( chests : Array<{ key : String, t : Protocol.BlockInventory }>, has : String -> Bool ) {
		if( chests == null ) return;
		for( c in chests.copy() ) if( isShip(c.key) && !has(c.key) && isEmpty(c.t) ) chests.remove(c);
	}

	/** las cantinas de la nave en JSON (SPatch "chests"): [{ key, t }] */
	public static function toJson( chests : Array<{ key : String, t : Protocol.BlockInventory }> ) : String {
		var l = chests == null ? [] : [for( c in chests ) if( isShip(c.key) ) { key : c.key, t : [for( s in c.t ) s == null ? null : { k : s.k, n : s.n }] }];
		return haxe.Json.stringify(l);
	}

	/**
	 * Las cantinas de la nave de chests pasan a ser las de l (SPatch "chests", ya leido y limpio); las del planeta no se tocan.
	 * Devuelve la lista nueva.
	 */
	public static function replace( chests : Array<{ key : String, t : Protocol.BlockInventory }>, l : Array<{ key : String, t : Protocol.BlockInventory }> ) {
		var out = chests == null ? [] : [for( c in chests ) if( !isShip(c.key) ) c];
		for( c in l ) if( isShip(c.key) ) out.push(c);
		return out;
	}
}
