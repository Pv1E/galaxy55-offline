import Common;
import KubeCore.KubeRecipe;

/** Un kube del editor cargado, para sus recetas: su numero (KubeCore.blocksFor), su archivo y su receta (null: no se fabrica). */
typedef RecipeKube = {
	var i : Int;
	var id : String;
	var recipe : KubeRecipe;
}

/**
 * Recetas de los kubes del editor (anadido del port): la receta de cada kube cargado (KubeCore.KubeRecipe, del .kube o del
 * servidor) pasa a una CraftRule de Data.EDITOR_CRAFT, que el sintetizador (CraftEngine.checkAll) prueba tras las del juego y la
 * base de datos ESCorp ensena como las demas. Los kubes del editor llevan todos el BlockKind BKubeEditor: las capas y el resultado
 * van por el indice de su bloque (CraftRule.layerBlocks, outBlock).
 * - El numero de la receta es ID_BASE + el numero del kube: no choca con las del juego (DataGen.CRAFT, de 1 a unas 110) y es el
 *   mismo en el servidor y en sus jugadores (el kube numero i tiene los mismos bloques en los dos).
 * - Una receta que pide un kube que no esta cargado (borrado, o de mas: EditorKubes.MAX) o un bloque que no puede ir en el
 *   sintetizador no vale: se queda en su .kube y vuelve cuando su kube vuelve.
 * Lo usan el juego (EditorKubes, con los de la carpeta o los del servidor) y el servidor (ServerKubes).
 */
class KubeRecipes {

	public static inline var ID_BASE = 100000;

	/** los kubes cargados de la ultima vez (el editor de kubes avisa de los ingredientes que no estan) */
	static var loaded = new Array<RecipeKube>();

	/** los kubes cargados cambian: sus recetas pasan al sintetizador y sus fichas a la base de datos (KubData) */
	public static function apply( kubes : Array<RecipeKube> ) {
		loaded = kubes.copy();
		var rules = [];
		for( k in kubes ) {
			var r = toRule(k, kubes);
			if( r != null ) rules.push(r);
		}
		Data.EDITOR_CRAFT = rules;
		CraftEngine.forgetRules();
		KubData.setEditor([for( k in kubes ) KubeCore.blocksFor(k.i)[0]]);
	}

	/** ningun kube del editor (aventura en solo, fin de una partida multijugador) */
	public static inline function clear() apply([]);

	/** el bloque del juego que puede ser ingrediente: se recoge, va en el sintetizador (ni cargas ni liquidos) y es el principal */
	public static function ingredientOk( b : Block ) : Bool {
		if( b == null || b.index == 0 || b.k == BKubeEditor ) return false;
		if( !b.hasProp(PCanPick) || b.charge != null || b.hasProp(PLiquid) || b.hasProp(PLava) || b.propagate != null ) return false;
		return b.getMain() == b;
	}

	/** el bloque de un ingrediente (KubeLayer.ref) entre esos kubes; null si no esta o no puede ir en el sintetizador */
	public static function resolve( ref : String, kubes : Array<RecipeKube> ) : Block {
		var id = KubeCore.refKube(ref);
		if( id != null ) {
			for( k in kubes ) if( k.id == id ) return KubeCore.blocksFor(k.i)[0];
			return null;
		}
		var kind = try Type.createEnum(BlockKind, ref) catch( e : Dynamic ) null;
		var b = kind == null ? null : Block.get(kind);
		return ingredientOk(b) ? b : null;
	}

	/** el ingrediente esta entre los kubes cargados de la ultima vez (o es un bloque del juego que vale) */
	public static function available( ref : String ) : Bool return resolve(ref, loaded) != null;

	/**
	 * Donde van los bloques de la receta en el sintetizador, con las reglas de CraftEngine.checkSchema: la primera capa fija el
	 * marco; un bloque solo va en su centro; una linea, de lado a lado del marco (tan larga como su ancho o su alto); un cuadrado,
	 * centrado, si le sobra lo mismo por cada lado (si no, no cuadra nunca: el motor no admite asimetria) y pasa a ser el marco.
	 * Devuelve las celdas (x, y desde 0, z = capa) o, si una capa no puede ir sobre las de debajo, su numero en bad.
	 */
	public static function layout( r : KubeRecipe ) : { cells : Array<{ x : Int, y : Int, z : Int }>, bad : Int } {
		var cells = [], c = null;
		function rect( x : Int, y : Int, w : Int, h : Int, z : Int ) {
			for( dx in 0...w ) for( dy in 0...h ) cells.push({ x : x + dx, y : y + dy, z : z });
		}
		for( z in 0...r.layers.length ) {
			var l = r.layers[z], n = l.size;
			switch( l.shape ) {
			case KubeCore.SQUARE:
				if( c == null ) c = { x : 0, y : 0, w : n, h : n };
				else {
					var dx = c.w - n, dy = c.h - n;
					if( dx & 1 != 0 || dy & 1 != 0 ) return { cells : null, bad : z };
					c = { x : c.x + (dx >> 1), y : c.y + (dy >> 1), w : n, h : n };
				}
				rect(c.x, c.y, n, n, z);
			case KubeCore.LINE:
				if( c == null ) {
					c = { x : 0, y : 0, w : n, h : 1 };
					rect(0, 0, n, 1, z);
				} else if( c.w == n ) rect(c.x, c.y + (c.h >> 1), n, 1, z);
				else if( c.h == n ) rect(c.x + (c.w >> 1), c.y, 1, n, z);
				else return { cells : null, bad : z };
			default:
				if( c == null ) c = { x : 0, y : 0, w : 1, h : 1 };
				rect(c.x + (c.w >> 1), c.y + (c.h >> 1), 1, 1, z);
			}
		}
		// un cuadrado mas grande encima se sale por arriba a la izquierda: todo desde 0
		var mx = 0, my = 0;
		for( p in cells ) {
			if( p.x < mx ) mx = p.x;
			if( p.y < my ) my = p.y;
		}
		for( p in cells ) {
			p.x -= mx;
			p.y -= my;
		}
		return { cells : cells, bad : -1 };
	}

	/** la CraftRule de la receta del kube (null: no tiene, le falta un ingrediente o sus capas no pueden ir unas sobre otras) */
	static function toRule( k : RecipeKube, kubes : Array<RecipeKube> ) : CraftRule {
		var r = k.recipe;
		if( r == null || !KubeCore.validRecipe(r) || layout(r).bad >= 0 ) return null;
		var schema = [], blocks = [];
		for( l in r.layers ) {
			var b = resolve(l.ref, kubes);
			if( b == null ) return null;
			schema.push(switch( l.shape ) {
				case KubeCore.LINE: CSLine(b.k, l.size);
				case KubeCore.SQUARE: CSBase(b.k, l.size);
				default: CSSingle(b.k);
			});
			blocks.push(b.index);
		}
		var out = KubeCore.blocksFor(k.i)[0];
		return { id : ID_BASE + k.i, schema : schema, out : out.k, count : r.count, layerBlocks : blocks, outBlock : out.index };
	}

	/** la receta es de un kube del editor */
	public static inline function isEditor( r : CraftRule ) : Bool return r.id >= ID_BASE;
}
