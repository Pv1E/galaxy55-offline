import Common;

typedef KubeShape = {
	var id : String;
	var type : BlockType;
	var model : Null<BlockModel>;
	var faces : Array<Int>;
	/** caja parcial (BFSize) que se puede cambiar */
	var box : Bool;
}

/**
 * Un kube del editor tal como lo manda el servidor a los jugadores (anadido del port, multijugador): solo datos brutos de tamano
 * fijo y acotado (forma por su numero en KubeCore.SHAPES, caja, luz, nombre corto y los pixeles ARGB de las 8 caras de 32x32).
 * Ni zip, ni PNG, ni JSON, ni nombre de archivo: no hay nada que descomprimir, interpretar ni escribir en disco.
 */
typedef NetKube = {
	/** su archivo en el servidor (minusculas, letras, cifras, - _ .): solo para reconocerlo */
	var id : String;
	var name : String;
	/** su nombre en cada idioma, en el orden de Lang.CODES ("" = el nombre principal, name) */
	var names : Array<String>;
	/** la receta del sintetizador si se fabrica (null: no se fabrica) */
	var recipe : KubeRecipe;
	var shape : Int;
	/** cubo: 0 opaco, 1 calado, 2 translucido */
	var render : Int;
	/** x1 y1 z1 x2 y2 z2 en pixeles (0..32) */
	var box : Array<Int>;
	/** potencia de la luz (0 = sin luz) y caida */
	var light : Float;
	var reach : Float;
	var noCollide : Bool;
	/** 8 caras x 32 x 32 pixeles ARGB (FACE_BYTES cada una), en el orden de FACES */
	var faces : haxe.io.Bytes;
}

/**
 * Capa de la receta de un kube del editor (anadido del port), como las de las recetas del juego (CraftSchema): forma
 * (KubeCore.SINGLE, LINE, SQUARE), su lado (1 para un bloque solo) y el bloque, por el constructor de su BlockKind ("BRock") o
 * por el archivo de otro kube del editor ("kube:<archivo>", KubeCore.KUBE_REF).
 */
typedef KubeLayer = {
	var shape : Int;
	var size : Int;
	var ref : String;
}

/** Receta de un kube del editor: sus capas en el sintetizador, de abajo arriba, y cuantos da. La pasa a CraftRule KubeRecipes. */
typedef KubeRecipe = {
	var count : Int;
	var layers : Array<KubeLayer>;
}

/**
 * Lo de los kubes del editor que no dibuja (anadido del port para el multijugador, sacado de KubeData y EditorKubes): sus formas,
 * los bloques de Block.all de cada kube y como se configuran, y el formato que manda el servidor. El juego y el servidor usan los
 * mismos bloques para el kube numero i (blocksFor): asi un numero de bloque significa lo mismo en los dos.
 */
class KubeCore {

	public static inline var SIZE = 32;
	public static inline var SIDE = 0;
	public static inline var UP = 1;
	public static inline var DOWN = 2;
	public static inline var FRONT = 3;
	public static inline var BACK = 4;
	public static inline var LEFT = 5;
	public static inline var RIGHT = 6;
	public static inline var OPEN = 7;
	/** bloques de Block.all por kube */
	public static inline var PER = 4;
	/** kubes como mucho (EditorKubes.MAX) */
	public static inline var MAX = 128;
	public static inline var NAME_MAX = 24;
	public static inline var ID_MAX = 40;
	public static inline var FACE_BYTES = SIZE * SIZE * 4;
	/** nombre del png de cada cara dentro del .kube */
	public static var FACES = ["side", "up", "down", "front", "back", "left", "right", "open"];
	/** un .kube (fromKubeFile): entradas del zip como mucho (el editor pone 11), y lo descomprimido de kube.json y las caras */
	public static inline var ZIP_ENTRIES = 16;
	public static inline var ZIP_BYTES = 1 << 20;
	/** lado de un png de cara como mucho (el editor los hace de SIZE; uno mas grande se lee por su esquina) */
	public static inline var PNG_SIDE = 256;
	/**
	 * Version de los .kube (kube.json "format"). 2: cada cara como va en el atlas, que es como se ve en el bloque. En la 1, el
	 * editor guardaba dadas la vuelta (izquierda y derecha) las caras de los lados de un cubo entero (cube, cube6): el bloque las
	 * ensenaba al reves hasta que World.addQuad4 tomo el sentido del original. Al leer una de la version 1 se les vuelve a dar la
	 * vuelta (oldMirrored) y el kube se ve como cuando se dibujo. Sin "format" es un .kube hecho a mano: como en el atlas.
	 */
	public static inline var FORMAT = 2;

	/** la cara f de un .kube de la forma shapeId, guardado en la version format, esta dada la vuelta (ver FORMAT) */
	public static function oldMirrored( format : Int, shapeId : String, f : Int ) : Bool {
		if( format != 1 ) return false;
		return switch( shapeId ) {
			case "cube": f == SIDE;
			case "cube6": f == FRONT || f == BACK || f == LEFT || f == RIGHT;
			default: false;
		}
	}

	/** idiomas de los nombres (los de Lang.CODES, en su orden: kube.json los guarda por su codigo) */
	public static var LANGS = ["es", "en", "fr"];

	// receta: formas de las capas (las de CraftSchema), sus lados y sus limites
	public static inline var SINGLE = 0;
	public static inline var LINE = 1;
	public static inline var SQUARE = 2;
	public static var LAYER_SHAPES = ["single", "line", "square"];
	/** lados que se pueden elegir: una linea de 2 a 4, un cuadrado de 2 a 3 */
	public static var LINE_SIZES = [2, 3, 4];
	public static var SQUARE_SIZES = [2, 3];
	public static inline var LAYERS_MAX = 4;
	public static inline var COUNT_MAX = 16;
	/** prefijo de un ingrediente que es otro kube del editor (KubeLayer.ref) */
	public static inline var KUBE_REF = "kube:";
	public static inline var REF_MAX = ID_MAX + 5;

	/** las formas del juego: las de los bloques de DataGen y los modelos de Models.hx que el original tenia sin usar */
	public static var SHAPES : Array<KubeShape> = [
		{ id : "cube", type : BTFull, model : null, faces : [SIDE, UP, DOWN], box : false },
		{ id : "cube6", type : BTExtended, model : null, faces : [FRONT, BACK, LEFT, RIGHT, UP, DOWN], box : false },
		{ id : "box", type : BTReduced, model : null, faces : [SIDE, UP, DOWN], box : true },
		{ id : "door", type : BTReduced, model : null, faces : [SIDE, UP, DOWN, OPEN], box : true },
		{ id : "cross", type : BTModel2Side, model : MCross, faces : [SIDE], box : false },
		{ id : "crosssquare", type : BTModel2Side, model : MCrossSquare, faces : [SIDE], box : false },
		{ id : "plane", type : BTModel2Side, model : MPlanX, faces : [SIDE], box : false },
		{ id : "pyramid", type : BTModel2Side, model : MCrossPyramid, faces : [SIDE], box : false },
		{ id : "column", type : BTModel, model : MColumn, faces : [SIDE, UP, DOWN], box : false },
		{ id : "bigcolumn", type : BTModel, model : MBigColumn, faces : [SIDE, UP, DOWN], box : false },
		{ id : "hanging", type : BTModel, model : MMiniTop, faces : [SIDE, UP, DOWN], box : false },
		{ id : "pipe", type : BTModel, model : MPipeX, faces : [SIDE, UP, DOWN], box : false },
		{ id : "cage", type : BTModel, model : MCrossBox, faces : [SIDE, UP], box : false },
		// anadido del port: tableau colgado de una pared (Painting, BFOnWall); su caja va en pixeles de la imagen vista de frente
		{ id : "painting", type : BTModel, model : null, faces : [SIDE], box : true },
		// anadido del port: escalera (Stair, BFStair), como las del juego: una dalle abajo y la mitad alta del lado del respaldo
		{ id : "stairs", type : BTReduced, model : null, faces : [SIDE, UP, DOWN], box : false },
	];
	/** rendu del cubo: opaco (BTFull), calado como las hojas (BTTransp) o translucido como el cristal (BTAlpha) */
	public static var RENDERS = [BTFull, BTTransp, BTAlpha];

	public static function shapeIndex( id : String ) : Int {
		for( i in 0...SHAPES.length ) if( SHAPES[i].id == id ) return i;
		return 0;
	}

	// ---------------------------------------------------------------- un bloque del juego copiado en el editor

	/** forma del editor que corresponde a un bloque del juego (KubeData.fromBlock) */
	public static function shapeOfBlock( b : Block ) : KubeShape {
		if( b.wall >= 0 ) return SHAPES[shapeIndex("painting")];
		// antes que BTReduced: una escalera salia como una caja entera (su BFSize no existe, ocupa la celda)
		if( b.stair >= 0 ) return SHAPES[shapeIndex("stairs")];
		return SHAPES[shapeIndex(switch( b.type ) {
			case BTExtended: "cube6";
			case BTReduced: b.toggle != null && b.toggle.model != null ? "door" : "box";
			case BTModel, BTModel2Side, BTModelMultiTex, BTSprite:
				switch( b.model != null ? b.model : MCross ) {
					case MCross: "cross";
					case MCrossSquare: "crosssquare";
					case MPlanX, MPlanY, MPlanZ: "plane";
					case MCrossPyramid: "pyramid";
					case MColumn: "column";
					case MBigColumn: "bigcolumn";
					case MMiniTop: "hanging";
					case MPipeX, MPipeY: "pipe";
					case MCrossBox: "cage";
					case MHalf, MMini: "box";
					case MDoorOpenX, MDoorOpenY: "door";
				}
			default: "cube";
		})];
	}

	/** la casilla del atlas de cada cara (FACES) de un bloque del juego, la que copia el editor (KubeData.fromBlock); -1: ninguna */
	public static function blockTiles( b : Block ) : Array<Int> {
		var tiles = [for( _ in FACES ) -1];
		tiles[SIDE] = b.tlr;
		tiles[UP] = b.tu;
		tiles[DOWN] = b.td;
		switch( b.type ) {
		case BTExtended:
			tiles[FRONT] = b.tlr >> 12;
			tiles[BACK] = b.tlr & 0xFFF;
			tiles[LEFT] = b.tu >> 12;
			tiles[UP] = b.tu & 0xFFF;
			tiles[RIGHT] = b.td >> 12;
			tiles[DOWN] = b.td & 0xFFF;
		case BTReduced:
			if( shapeOfBlock(b).id == "door" ) tiles[OPEN] = b.toggle.tlr;
		case BTModel, BTModel2Side, BTModelMultiTex, BTSprite:
			switch( b.model != null ? b.model : MCross ) {
			case MDoorOpenX, MDoorOpenY:
				// la puerta abierta: sus caras cerradas son las del bloque con el que alterna
				tiles[OPEN] = b.tlr;
				if( b.toggle != null ) {
					tiles[SIDE] = b.toggle.tlr;
					tiles[UP] = b.toggle.tu;
					tiles[DOWN] = b.toggle.td;
				}
			default:
			}
		default:
		}
		return tiles;
	}

	// ---------------------------------------------------------------- bloques de cada kube

	static var slots : Array<Array<Block>> = [];
	/** los nombres de cada kube en los idiomas de LANGS (con el principal en los vacios), por el indice de su primer bloque */
	static var langNames = new Map<Int, { blocks : Array<Block>, names : Array<String> }>();

	/** los PER bloques del kube numero i: se crean al final de Block.all la primera vez y son siempre los mismos */
	public static function blocksFor( i : Int ) : Array<Block> {
		while( slots.length <= i ) slots.push([for( _ in 0...PER ) newBlock()]);
		return slots[i];
	}

	/**
	 * Los bloques de los MAX kubes, ya: los que se anadan despues a Block.all (bloques de remplazo de SaveNames) van detras y el
	 * kube numero i sigue teniendo los mismos indices que en el servidor (que no tiene bloques de remplazo)
	 */
	public static function reserveAll() blocksFor(MAX - 1);

	/** un bloque mas al final de Block.all, con el BlockKind de los kubes del editor */
	static function newBlock() : Block {
		var b = new Block(BKubeEditor);
		b.index = Block.all.length;
		b.flags = [];
		b.type = BTFull;
		b.tlr = b.tu = b.td = 0xFFF;
		b.matter = b;
		Block.setFamily(b, FKube);
		Block.all.push(b);
		return b;
	}

	/** un bloque del kube sin forma: lo que Block.new y Block.initBlocks dejan antes de leer las banderas */
	public static function reset( b : Block, name : String ) {
		b.type = BTFull;
		b.flags = [];
		b.special = null;
		b.model = null;
		b.size = null;
		b.flip = null;
		b.toggle = null;
		b.covered = null;
		b.uncover = null;
		b.propagate = null;
		b.anchors = 0;
		b.magnets = 7;
		b.wall = -1;
		b.stair = -1;
		b.props = new haxe.EnumFlags<Block.BlockProp>();
		b.props.set(PCanPick);
		b.props.set(PCollide);
		b.tlr = b.tu = b.td = 0xFFF;
		b.basePrice = null;
		b.weight = 1;
		b.matter = b;
		Block.setFamily(b, FKube);
		@:privateAccess b.name = name;
	}

	/**
	 * Los bloques de un kube: los mismos campos que Block.initBlocks deja con las lineas de KubeData.dataGen. tile(cara) es la
	 * casilla del atlas de esa cara (0xFFF sin dibujo: el servidor). light: [potencia, caida] o null.
	 */
	public static function setup( blocks : Array<Block>, name : String, shape : KubeShape, render : Int, box : Array<Int>, light : Array<Float>,
		noCollide : Bool, tile : Int -> Int ) {
		for( b in blocks ) reset(b, name);
		var b = blocks[0];
		var flags = [];
		if( light != null ) {
			var l = light[1] > 0 ? BFLight(light[0], light[1]) : BFLight(light[0]);
			flags.push(l);
			flags.push(BFNoShade);
		}
		if( noCollide ) flags.push(BFNoCollide);
		function common( x : Block, f : Array<BlockFlag> ) {
			x.flags = flags.concat(f);
			for( fl in x.flags )
				switch( fl ) {
				case BFLight(_): x.special = fl;
				case BFNoCollide: x.props.unset(PCollide);
				case BFMagnet(m):
					if( x.magnets == 7 ) x.magnets = 0;
					x.magnets |= Type.enumIndex(m);
				case BFAnchor(a): x.anchors |= Type.enumIndex(a);
				default:
				}
		}
		var sz = { x1 : box[0] / SIZE, y1 : box[1] / SIZE, z1 : box[2] / SIZE, x2 : box[3] / SIZE, y2 : box[4] / SIZE, z2 : box[5] / SIZE };
		b.tlr = tile(SIDE);
		b.tu = tile(UP);
		b.td = tile(DOWN);
		switch( shape.id ) {
		case "cube":
			b.type = RENDERS[render < 0 || render >= RENDERS.length ? 0 : render];
			common(b, []);
		case "cube6":
			b.type = BTExtended;
			b.tlr = (tile(FRONT) << 12) | tile(BACK);
			b.tu = (tile(LEFT) << 12) | tile(UP);
			b.td = (tile(RIGHT) << 12) | tile(DOWN);
			common(b, []);
		case "box":
			b.type = BTReduced;
			b.size = sz;
			common(b, [BFSize(sz.x1, sz.y1, sz.z1, sz.x2, sz.y2, sz.z2)]);
		case "door":
			// como BShipDoor: cerrada X (gira a Y), cerrada Y y las dos abiertas; cada cerrada alterna con su abierta
			var y = blocks[1], ox = blocks[2], oy = blocks[3];
			var hold = [BFMagnet(UpDown), BFAnchor(Up), BFAnchor(Down)];
			var szY = { x1 : sz.y1, y1 : sz.x1, z1 : sz.z1, x2 : sz.y2, y2 : sz.x2, z2 : sz.z2 };
			for( c in [b, y] ) {
				c.type = BTReduced;
				c.tlr = b.tlr;
				c.tu = b.tu;
				c.td = b.td;
			}
			b.size = sz;
			y.size = szY;
			// la pareja de BFFlip y BFToggle va en flip y toggle (BFToggle nombra un BlockKind: el de todos estos es el mismo)
			common(b, hold.concat([BFSize(sz.x1, sz.y1, sz.z1, sz.x2, sz.y2, sz.z2), BFFlip]));
			common(y, hold.concat([BFSize(szY.x1, szY.y1, szY.z1, szY.x2, szY.y2, szY.z2)]));
			for( o in [ox, oy] ) {
				o.type = BTModel;
				o.tlr = o.tu = o.td = tile(OPEN);
				o.props.unset(PCollide);
			}
			ox.model = MDoorOpenX;
			oy.model = MDoorOpenY;
			common(ox, hold.concat([BFModel(MDoorOpenX), BFNoCollide]));
			common(oy, hold.concat([BFModel(MDoorOpenY), BFNoCollide]));
			b.flip = y;
			y.flip = b;
			b.toggle = ox;
			ox.toggle = b;
			y.toggle = oy;
			oy.toggle = y;
		case "painting":
			// 4 bloques, uno por pared (Painting, BFOnWall): el primero con la pared en +y, cada uno girado un cuarto de vuelta
			var sizes = Painting.sizes(box);
			for( t in 0...PER ) {
				var c = blocks[t], z = sizes[t];
				c.type = BTModel;
				c.tlr = c.tu = c.td = b.tlr;
				c.size = z;
				c.wall = t;
				common(c, [BFOnWall(t), BFSize(z.x1, z.y1, z.z1, z.x2, z.y2, z.z2), BFMagnet(None)]);
			}
		case "stairs":
			// 4 bloques seguidos, uno por giro (Stair, BFStair), como las escaleras del juego: el primero con el respaldo en +y
			for( t in 0...PER ) {
				var c = blocks[t];
				c.type = BTReduced;
				c.tlr = b.tlr;
				c.tu = b.tu;
				c.td = b.td;
				c.stair = t;
				common(c, [BFStair(t)]);
			}
		case "plane":
			// como BWoodWindow: la X gira a la Y con BFFlip
			var y = blocks[1];
			for( c in [b, y] ) {
				c.type = BTModel2Side;
				c.tu = c.td = c.tlr = b.tlr;
			}
			b.model = MPlanX;
			y.model = MPlanY;
			common(b, [BFModel(MPlanX), BFFlip]);
			common(y, [BFModel(MPlanY)]);
			b.flip = y;
			y.flip = b;
		default:
			b.type = shape.type;
			b.model = shape.model;
			if( shape.faces.length == 1 ) b.tu = b.td = b.tlr;
			else if( shape.faces.indexOf(DOWN) < 0 ) b.td = b.tlr;
			common(b, [BFModel(shape.model)]);
		}
		// las colisiones de los modelos sin BFSize usan su propia caja (como hace World al crearse, Builder.init)
		for( x in blocks )
			if( x.model != null && x.size == null ) x.size = Models.get(x.model).box;
	}

	/** los bloques de un kube que llega del servidor (o que el servidor ha leido de un .kube) */
	public static function setupNet( blocks : Array<Block>, k : NetKube, tile : Int -> Int ) {
		setup(blocks, k.name, SHAPES[k.shape], k.render, k.box, k.light > 0 ? [k.light, k.reach] : null, k.noCollide, tile);
		setNames(blocks, k.name, k.names);
	}

	// ---------------------------------------------------------------- nombres en cada idioma

	/** el nombre del kube en el idioma lang (indice de LANGS): el suyo, o el principal si no tiene */
	public static function localName( main : String, names : Array<String>, lang : Int ) : String {
		var n = names == null || lang < 0 || lang >= names.length ? null : names[lang];
		return n == null || StringTools.trim(n) == "" ? main : n;
	}

	/**
	 * Los bloques del kube toman su nombre en el idioma del juego (Block.getName da el de un kube del editor, que no esta en
	 * Names.NAMES) y lo cambian con el (Lang.setCode: relabel). names null: el principal en todos.
	 */
	public static function setNames( blocks : Array<Block>, main : String, names : Array<String> ) {
		var l = [for( i in 0...LANGS.length ) localName(main, names, i)];
		langNames.set(blocks[0].index, { blocks : blocks, names : l });
		label(blocks, l);
	}

	/** un kube que ya no esta: sus bloques se quedan con el nombre que les dio reset */
	public static function forgetNames( blocks : Array<Block> ) langNames.remove(blocks[0].index);

	/** cambio de idioma (Lang.setCode): cada kube toma su nombre en el nuevo */
	public static function relabel() {
		for( e in langNames ) label(e.blocks, e.names);
	}

	static function label( blocks : Array<Block>, names : Array<String> ) {
		var n = names[Lang.cur < names.length ? Lang.cur : 0];
		for( b in blocks ) @:privateAccess b.name = n;
	}

	/** nombres para kube.json: { "fr" : ..., ... } solo con los que tiene (null si ninguno) */
	public static function namesToJson( names : Array<String> ) : Dynamic {
		if( names == null ) return null;
		var o = {}, any = false;
		for( i in 0...LANGS.length )
			if( i < names.length && names[i] != null && StringTools.trim(names[i]) != "" ) {
				Reflect.setField(o, LANGS[i], names[i]);
				any = true;
			}
		return any ? o : null;
	}

	/** los nombres de kube.json en el orden de LANGS ("" los que no tiene), limpios y cortos (max caracteres) */
	public static function namesFromJson( o : Dynamic, max : Int ) : Array<String> {
		return [for( c in LANGS ) {
			var v : Dynamic = o == null ? null : Reflect.field(o, c);
			v == null ? "" : SafeText.clean(Std.string(v), max);
		}];
	}

	// ---------------------------------------------------------------- receta

	/** la capa pide un kube del editor: su archivo (null si pide un bloque del juego) */
	public static function refKube( ref : String ) : String {
		return ref != null && StringTools.startsWith(ref, KUBE_REF) ? ref.substr(KUBE_REF.length) : null;
	}

	/** bloques que pide la capa */
	public static function layerCount( l : KubeLayer ) : Int return l.shape == SQUARE ? l.size * l.size : l.shape == LINE ? l.size : 1;

	/** lados que puede tener una capa de esa forma */
	public static function layerSizes( shape : Int ) : Array<Int> return shape == SQUARE ? SQUARE_SIZES : shape == LINE ? LINE_SIZES : [1];

	/** la receta esta bien hecha (formas, lados, cuantos y como se nombra cada bloque); que existan sus bloques lo mira KubeRecipes */
	public static function validRecipe( r : KubeRecipe ) : Bool {
		if( r == null || r.layers == null || r.layers.length < 1 || r.layers.length > LAYERS_MAX ) return false;
		if( !(r.count >= 1 && r.count <= COUNT_MAX) ) return false;
		for( l in r.layers ) {
			if( l == null || l.ref == null || l.ref.length == 0 || l.ref.length > REF_MAX ) return false;
			if( l.shape < SINGLE || l.shape > SQUARE || layerSizes(l.shape).indexOf(l.size) < 0 ) return false;
			var k = refKube(l.ref);
			if( k != null ? !~/^[a-z0-9_.\-]{1,40}$/.match(k) : !~/^B[A-Za-z0-9]+$/.match(l.ref) ) return false;
		}
		return true;
	}

	public static function copyRecipe( r : KubeRecipe ) : KubeRecipe {
		return r == null ? null : { count : r.count, layers : [for( l in r.layers ) { shape : l.shape, size : l.size, ref : l.ref }] };
	}

	/** receta para kube.json: { count, layers : [{ shape : "line", size : 2, block : "BRock" } o { ..., kube : "<archivo>" }] } */
	public static function recipeToJson( r : KubeRecipe ) : Dynamic {
		if( r == null ) return null;
		return { count : r.count, layers : [for( l in r.layers ) {
			var o : Dynamic = { shape : LAYER_SHAPES[l.shape], size : l.size };
			var k = refKube(l.ref);
			if( k != null ) o.kube = k else o.block = l.ref;
			o;
		}] };
	}

	/** la receta de kube.json; null si no tiene o no esta bien hecha */
	public static function recipeFromJson( o : Dynamic ) : KubeRecipe {
		try {
			if( o == null || o.layers == null ) return null;
			var count : Null<Int> = o.count == null ? 1 : Std.parseInt(Std.string(o.count));
			var r : KubeRecipe = { count : count == null ? 0 : count, layers : [] };
			for( l in (o.layers : Array<Dynamic>) ) {
				var shape = LAYER_SHAPES.indexOf(Std.string(l.shape));
				var size : Null<Int> = shape == SINGLE ? 1 : Std.parseInt(Std.string(l.size));
				var ref = l.kube != null ? KUBE_REF + Std.string(l.kube).toLowerCase() : Std.string(l.block);
				r.layers.push({ shape : shape, size : size == null ? 0 : size, ref : ref });
			}
			return validRecipe(r) ? r : null;
		} catch( e : Dynamic ) {
			return null;
		}
	}

	// ---------------------------------------------------------------- formato del servidor

	/** un kube que llega por la red vale: todo dentro de sus limites y las caras del tamano exacto */
	public static function valid( k : NetKube ) : Bool {
		if( k == null || k.id == null || k.name == null || k.box == null || k.faces == null ) return false;
		if( k.id.length == 0 || k.id.length > ID_MAX || !~/^[a-z0-9_.\-]+$/.match(k.id) ) return false;
		if( SafeText.length(k.name) > NAME_MAX ) return false;
		if( k.shape < 0 || k.shape >= SHAPES.length || k.render < 0 || k.render >= RENDERS.length ) return false;
		if( k.box.length != 6 ) return false;
		for( v in k.box ) if( v < 0 || v > SIZE ) return false;
		if( !(k.light >= 0 && k.light <= 15) || !(k.reach >= 0 && k.reach <= 15) ) return false;
		if( k.names == null || k.names.length != LANGS.length ) return false;
		for( n in k.names ) if( n == null || SafeText.length(n) > NAME_MAX ) return false;
		if( k.recipe != null && !validRecipe(k.recipe) ) return false;
		return k.faces.length == FACES.length * FACE_BYTES;
	}

	/**
	 * el nombre, sin lo que no se puede ensenar (caracteres de control) y corto: por caracteres (SafeText), copiar unidad a
	 * unidad lanzaba con cualquier emoji y cortar por unidades dejaba medio par
	 */
	public static function cleanName( s : String ) : String {
		return SafeText.clean(s, NAME_MAX);
	}

	/**
	 * Un .kube (zip con kube.json y un png de 32x32 por cara, KubeData.save) leido sin el juego: el servidor manda asi los kubes
	 * de su carpeta, y asi se lee lo que se manda a la galeria (KubeGalleryHttp). null si no se puede leer. Lo leido se acota
	 * (kubeFiles, readPng): nada se descomprime mas alla de lo que dicen el zip y las cabeceras de los png.
	 */
	public static function fromKubeFile( bytes : haxe.io.Bytes, id : String ) : NetKube {
		try {
			var files = kubeFiles(bytes);
			var j : Dynamic = haxe.Json.parse(files.get("kube.json").toString());
			var shape = shapeIndex(Std.string(j.shape));
			var r : String = j.render;
			var box = [0, 0, 0, SIZE, SIZE, SIZE];
			var bx : Array<Dynamic> = j.box;
			if( bx != null && bx.length == 6 ) box = [for( v in bx ) Std.int(Math.max(0, Math.min(SIZE, Std.parseInt("" + v))))];
			if( SHAPES[shape].id == "painting" ) {
				box[1] = 0;
				if( box[4] < 1 ) box[4] = 1;
			}
			var l : Array<Dynamic> = j.light;
			var version = Std.parseInt("" + j.format);
			if( version == null ) version = 0;
			var faces = haxe.io.Bytes.alloc(FACES.length * FACE_BYTES);
			var got = [for( _ in FACES ) false];
			for( f in 0...FACES.length ) {
				var png = files.get(FACES[f] + ".png");
				if( png == null ) continue;
				var p = readPng(png, 1, PNG_SIDE);
				var flip = oldMirrored(version, SHAPES[shape].id, f);
				// un png que no es de 32x32 (retocado a mano) se lee por su esquina de arriba a la izquierda
				for( y in 0...Std.int(Math.min(SIZE, p.height)) )
					for( x in 0...Std.int(Math.min(SIZE, p.width)) )
						faces.setInt32(f * FACE_BYTES + (y * SIZE + (flip ? SIZE - 1 - x : x)) * 4, p.pixels.getInt32((y * p.width + x) * 4));
				got[f] = true;
			}
			// las caras que la forma usa y no estan toman la de los lados (KubeData.fillMissingFaces)
			for( f in SHAPES[shape].faces )
				if( !got[f] && got[SIDE] ) faces.blit(f * FACE_BYTES, faces, SIDE * FACE_BYTES, FACE_BYTES);
			var name = cleanName(j.name != null ? "" + j.name : id);
			// la receta solo si se fabrica (craftable): si no, se guarda en el .kube pero no vale en el juego
			var recipe = j.craftable == true ? recipeFromJson(j.recipe) : null;
			var k : NetKube = { id : id, name : name, names : namesFromJson(j.names, NAME_MAX), recipe : recipe, shape : shape, render : r == "cutout" ? 1 : r == "blend" ? 2 : 0, box : box,
				light : l != null && l.length >= 1 ? Math.max(0, Math.min(15, Std.parseFloat("" + l[0]))) : 0.,
				reach : l != null && l.length > 1 ? Math.max(0, Math.min(15, Std.parseFloat("" + l[1]))) : 0.,
				noCollide : j.noCollide == true, faces : faces };
			if( Math.isNaN(k.light) ) k.light = 0;
			if( Math.isNaN(k.reach) ) k.reach = 0;
			return valid(k) ? k : null;
		} catch( e : Dynamic ) {
			return null;
		}
	}

	/**
	 * Los archivos de un .kube que usa fromKubeFile (kube.json y el png de cada cara), descomprimidos con tope (inflate): ni mas de
	 * lo que dice el zip de cada uno, ni mas de ZIP_BYTES entre todos. Los demas (apercu.png, datagen.txt) ni se descomprimen,
	 * salvo los de also (KubeData.peek: la miniatura). Lanza con mas de ZIP_ENTRIES entradas o con una entrada con "data
	 * descriptor" (bit 3: el tamano va detras de los datos, y haxe.zip.Reader la descomprimia entera para saberlo: un .kube de
	 * 1 Mo daba 1 Go de ceros). El editor no escribe ninguna. Tambien lee asi el editor (KubeData) lo que importa el jugador.
	 */
	public static function kubeFiles( bytes : haxe.io.Bytes, ?also : Array<String> ) : Map<String, haxe.io.Bytes> {
		var input = new haxe.io.BytesInput(bytes);
		var reader = new haxe.zip.Reader(input);
		var files = new Map<String, haxe.io.Bytes>();
		var entries = 0, total = 0;
		while( true ) {
			var e = reader.readEntryHeader();
			if( e == null ) break;
			if( ++entries > ZIP_ENTRIES ) throw "too many files in the kube";
			// readEntryHeader deja crc32 a null cuando hay data descriptor
			if( e.crc32 == null ) throw "zip entry with a data descriptor";
			if( e.dataSize < 0 || e.dataSize > bytes.length - input.position || e.fileSize < 0 ) throw "invalid zip entry";
			// carpetas dentro del zip (si el .kube se volvio a comprimir a mano): cuenta el nombre del archivo
			var n = e.fileName.split("/").pop().split("\\").pop().toLowerCase();
			if( n != "kube.json" && !(StringTools.endsWith(n, ".png") && FACES.indexOf(n.substr(0, n.length - 4)) >= 0) && (also == null || also.indexOf(n) < 0) ) {
				input.position += e.dataSize;
				continue;
			}
			total += e.compressed ? e.fileSize : e.dataSize;
			if( total > ZIP_BYTES ) throw "kube too large";
			var data = input.read(e.dataSize);
			if( e.compressed ) {
				data = inflate(data, e.fileSize, true);
				if( data.length != e.fileSize ) throw "invalid compressed data";
			}
			files.set(n, data);
		}
		return files;
	}

	/**
	 * Un png leido con tope: su lado entre minSide y maxSide, y lo comprimido (IDAT) descomprimido sin pasar del tamano que da su
	 * cabecera (una fila de pixeles y un byte de filtro por linea) antes de que format.png.Tools.extract32 lo descomprima del todo
	 * (sin tope: un png de 16x16 con un IDAT de 400 Mo de ceros se descomprimia entero). Ni entrelazado (extract32 no lo lee: sus
	 * filas no van en orden). Los pixeles en BGRA, como extract32. Lanza si no se puede leer.
	 */
	public static function readPng( bytes : haxe.io.Bytes, minSide : Int, maxSide : Int ) : { width : Int, height : Int, pixels : haxe.io.Bytes } {
		var d = new format.png.Reader(new haxe.io.BytesInput(bytes)).read();
		var h = format.png.Tools.getHeader(d);
		if( h.width < minSide || h.height < minSide || h.width > maxSide || h.height > maxSide || h.interlaced ) throw "unsupported png";
		var bits = h.colbits * switch( h.color ) {
			case ColGrey(alpha): alpha ? 2 : 1;
			case ColTrue(alpha): alpha ? 4 : 3;
			case ColIndexed: 1;
		}
		var idat = new haxe.io.BytesBuffer();
		for( c in d )
			switch( c ) {
				case CData(b): idat.add(b);
				default:
			}
		inflate(idat.getBytes(), h.height * (((h.width * bits + 7) >> 3) + 1), false);
		return { width : h.width, height : h.height, pixels : format.png.Tools.extract32(d) };
	}

	/**
	 * Descomprime deflate (raw: sin cabecera zlib, como en un zip; si no, con ella, como en un png) y lanza en cuanto pasa de max,
	 * sin descomprimir el resto (como NetZip.inflate): unos Ko que dan gigas de ceros no llenan la memoria ni paran el servidor.
	 */
	static function inflate( b : haxe.io.Bytes, max : Int, raw : Bool ) : haxe.io.Bytes {
		#if nodejs
		// en Node, zlib de Node: el haxe.zip.Uncompress de hxnodejs lo descomprime todo antes de mirar si cabe
		var src = js.node.Buffer.hxFromBytes(b);
		var out : js.node.Buffer = null;
		try {
			out = raw ? js.node.Zlib.inflateRawSync(src, cast { maxOutputLength : max + 1 }) : js.node.Zlib.inflateSync(src, cast { maxOutputLength : max + 1 });
		} catch( e : Dynamic ) {
			throw "invalid compressed data";
		}
		if( out.length > max ) throw "compressed data too large";
		return js.node.Buffer.from(out).hxToBytes();
		#else
		var u = new haxe.zip.Uncompress(raw ? -15 : null);
		var out = new haxe.io.BytesBuffer();
		var buf = haxe.io.Bytes.alloc(1 << 16);
		var pos = 0;
		try {
			while( true ) {
				var r = u.execute(b, pos, buf, 0);
				pos += r.read;
				if( out.length + r.write > max ) throw "compressed data too large";
				out.addBytes(buf, 0, r.write);
				if( r.done ) break;
				if( r.read == 0 && r.write == 0 ) throw "compressed data cut off";
			}
		} catch( e : Dynamic ) {
			u.close();
			throw e;
		}
		u.close();
		return out.getBytes();
		#end
	}
}
