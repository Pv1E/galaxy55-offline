import Common;

typedef ShipCell = { var x : Int; var y : Int; var z : Int; var id : Int; }

/**
 * Zona de un sintetizador (CraftPoint): el hueco libre sobre un grupo de losas de ensamblaje (BCrafter). Es la unica parte de la nave
 * donde se pueden poner y quitar bloques. (x, y, z) es la esquina de abajo (encima de la losa), w x h su base y heights la altura libre
 * de cada columna. Cambio del port: el grupo son las losas que se tocan por un lado y no siempre llena el rectangulo (w x h lo
 * abarca): una columna sin losa tiene altura -1.
 */
class CraftArea {
	public var x : Int;
	public var y : Int;
	public var z : Int;
	public var w = 1;
	public var h = 1;
	public var zSize = 0;
	public var heights : Array<Array<Int>>;
	/** cuantas losas tiene */
	public var slabs = 1;
	/** celda del ordenador del sintetizador (BCrafterComputer) que le toca */
	public var out : { x : Int, y : Int, z : Int };
	/** estado del sintetizador (CraftPoint): receta reconocida, texto de la lista y bloque de vista previa */
	public var engine = new CraftEngine();
	public var curCraft : CraftRule;
	public var curText : String;
	/** bloque suelto de vista previa (Drops.Drop del juego; Dynamic para que los datos no dependan del dibujo) */
	public var preview : Dynamic;

	public function new( x : Int, y : Int, z : Int ) {
		this.x = x;
		this.y = y;
		this.z = z;
	}

	public function inside( rx : Int, ry : Int, rz : Int ) : Bool {
		return rx >= x && ry >= y && rz >= z && rx < x + w && ry < y + h && rz < z + heights[rx - x][ry - y];
	}

	/** tiene 2x2 losas juntas, como la nave de serie: caben las recetas de 2x2 de base (DataGen: CSBase(_, 2)) */
	public function hasSquare() : Bool {
		for( i in 0...w - 1 )
			for( j in 0...h - 1 )
				if( heights[i][j] >= 0 && heights[i + 1][j] >= 0 && heights[i][j + 1] >= 0 && heights[i + 1][j + 1] >= 0 ) return true;
		return false;
	}
}

typedef ShipDataInfo = {
	var crafts : Array<CraftArea>;
	/** tamano de la nave en bloques */
	var sx : Int;
	var sy : Int;
	var sz : Int;
	/** bloques ya colocados dentro del volumen de 128x128x128 de la nave (centrados, 1 de margen abajo), como ShipLogic.init */
	var cells : Array<ShipCell>;
	/** celda del teletransportador (BShipEntry) en ese volumen; el jugador aparece encima */
	var entry : { x : Int, y : Int, z : Int };
}

/** Datos de una nave: bytes comprimidos con zlib = sx, sy, sz y, por cada y, x, z, el indice del bloque en 2 bytes. */
class ShipData {

	/** plano de la nave de la partida (SaveInfo.shipData, editado en el hangar) o la de siempre (antes Hangar.currentShip) */
	public static function current( info : SaveData.SaveInfo ) : haxe.io.Bytes {
		if( info != null && info.shipData != null )
			try return haxe.crypto.Base64.decode(info.shipData) catch( e : Dynamic ) {}
		return Const.DEFAULT_SHIP;
	}

	public static function load( compressed : haxe.io.Bytes ) : ShipDataInfo return parse(haxe.zip.Uncompress.run(compressed));

	/** la nave ya descomprimida (load; tambien Hangar.check, que mira las zonas de sintetizador como quedaran en vuelo) */
	public static function parse( raw : haxe.io.Bytes ) : ShipDataInfo {
		var sx = raw.get(0), sy = raw.get(1), sz = raw.get(2);
		var dx = (Const.SIZE - sx) >> 1, dy = (Const.SIZE - sy) >> 1, dz = 1;
		var cells = [];
		var entry = null;
		var cinfos = new Array<CraftArea>();
		var cout = [];
		var pos = 3;
		for( y in 0...sy )
			for( x in 0...sx )
				for( z in 0...sz ) {
					var bid = raw.get(pos) | (raw.get(pos + 1) << 8);
					if( bid != 0 ) {
						var c = { x : x + dx, y : y + dy, z : z + dz, id : bid };
						cells.push(c);
						if( bid == Type.enumIndex(BShipEntry) ) entry = { x : c.x, y : c.y, z : c.z };
						else if( bid == Type.enumIndex(BCrafter) ) {
							// losa de ensamblaje: la zona libre que tiene encima (hasta chocar con algo o con el techo de la nave)
							var ca = new CraftArea(x + dx, y + dy, z + dz + 1);
							var pp = pos + 2;
							while( z + ca.zSize + 1 < sz && raw.get(pp) == 0 && raw.get(pp + 1) == 0 ) {
								ca.zSize++;
								pp += 2;
							}
							cinfos[x + y * sx + z * sx * sy] = ca;
						} else if( bid == Type.enumIndex(BCrafterComputer) )
							cout.push({ x : x + dx, y : y + dy, z : z + dz });
					}
					pos += 2;
				}
		var crafts = groupCrafts(cinfos, sx, sy, sz);
		// cada zona toma el ordenador de sintetizador mas cercano (ShipLogic.init)
		for( c in crafts ) {
			var dm = -1., best = null;
			for( o in cout ) {
				var ddx = Math.abs(c.x + c.w * 0.5 - o.x), ddy = Math.abs(c.y + c.h * 0.5 - o.y), ddz = Math.abs(c.z + 0.5 - o.z) * 0.5;
				var d = Math.sqrt(ddx * ddx + ddy * ddy + ddz * ddz);
				if( d < dm || best == null ) {
					dm = d;
					best = o;
				}
			}
			if( best == null ) continue;
			cout.remove(best);
			c.out = best;
		}
		return { sx : sx, sy : sy, sz : sz, cells : cells, entry : entry, crafts : crafts };
	}

	/**
	 * Une las losas en zonas (ShipLogic.init: "calculate craft points sizes"). Cambio del port: el original hacia rectangulos que
	 * crecian desde la primera losa, y una losa de mas pegada a un cuadrado de 2x2 lo partia en tiras (1x3 + 1x2) sin sitio para
	 * las recetas de 2x2, o se quedaba en una zona suya sin sintetizador. Ahora una zona son todas las losas de un piso que se tocan
	 * por un lado (Hangar.check pide una sola en la nave). Las zonas con 2x2 losas juntas van delante, las de mas losas primero:
	 * se llevan antes su sintetizador (load: el mas cercano que quede, zona por zona).
	 */
	static function groupCrafts( cinfos : Array<CraftArea>, sx : Int, sy : Int, sz : Int ) : Array<CraftArea> {
		var crafts = [];
		for( z in 0...sz ) {
			var base = z * sx * sy;
			for( y in 0...sy )
				for( x in 0...sx ) {
					var first = cinfos[base + x + y * sx];
					if( first == null ) continue;
					// las losas que se tocan con esta (se quitan de cinfos al tomarlas)
					cinfos[base + x + y * sx] = null;
					var group = [{ x : x, y : y, zs : first.zSize }];
					var x0 = x, x1 = x, y0 = y, y1 = y;
					var i = 0;
					while( i < group.length ) {
						var p = group[i++];
						for( d in [[1, 0], [-1, 0], [0, 1], [0, -1]] ) {
							var nx = p.x + d[0], ny = p.y + d[1];
							if( nx < 0 || ny < 0 || nx >= sx || ny >= sy ) continue;
							var n = cinfos[base + nx + ny * sx];
							if( n == null ) continue;
							cinfos[base + nx + ny * sx] = null;
							group.push({ x : nx, y : ny, zs : n.zSize });
							if( nx < x0 ) x0 = nx;
							if( nx > x1 ) x1 = nx;
							if( ny < y0 ) y0 = ny;
							if( ny > y1 ) y1 = ny;
						}
					}
					var c = new CraftArea(first.x + x0 - x, first.y + y0 - y, first.z);
					c.w = x1 - x0 + 1;
					c.h = y1 - y0 + 1;
					c.heights = [for( dx in 0...c.w ) [for( dy in 0...c.h ) -1]];
					c.zSize = first.zSize;
					c.slabs = group.length;
					for( g in group ) {
						c.heights[g.x - x0][g.y - y0] = g.zs;
						if( g.zs < c.zSize ) c.zSize = g.zs;
					}
					crafts.push(c);
				}
		}
		// estable: a igualdad, el orden de antes (piso, y, x de la primera losa)
		inline function key( c : CraftArea ) return (c.hasSquare() ? 1 << 16 : 0) + c.slabs;
		haxe.ds.ArraySort.sort(crafts, function(a, b) return key(b) - key(a));
		return crafts;
	}

	/** bloque de la nave tal como se guarda: una puerta abierta vuelve cerrada al rehacer la nave (Hangar.shipId; tambien ServerShip) */
	public static function shipId( b : Block ) : Int {
		if( b == null ) return 0;
		return switch( b.k ) {
			case BShipDoorOpen, BShipDoorYOpen: b.toggle.index;
			default: b.index;
		}
	}
}
