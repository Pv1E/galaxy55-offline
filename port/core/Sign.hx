import Common;
import Models.ModelData;

/**
 * Panneau en bois (anadido del port, BFSign): una tabla con 3 lineas cortas escritas al ponerlo, que ya no cambian (para cambiar
 * el texto se rompe y se vuelve a poner). Son 8 bloques seguidos (Block.sign), y el inventario solo lleva el primero:
 * - 0..3, colgado de una pared como un tableau (BFOnWall, Painting): su malla es la de Painting, la placa de la casilla [1,45].
 * - 4..7, sobre un pie (model): la tabla de pie en medio de la celda, con la espalda en Block.WALL_DX/WALL_DY[sign - 4] y la
 *   cara hacia el lado contrario, sobre un poste (la casilla de arriba del bloque, texUp). Se pone en un suelo, de cara al
 *   jugador (GameView.placedBlock), y se rompe si se quita el bloque de debajo (BFAnchor(Down), WorldProcess).
 * El texto se pinta en la cara de delante (textQuad, SignTexts); lo llevan SaveInfo.signs en solo y el servidor en multijugador
 * (ServerSigns). Cada linea pasa por clean: SafeText.clean y LINE_MAX caracteres, sin saltos de linea.
 */
class Sign {

	public static inline var LINES = 3;
	public static inline var LINE_MAX = 15;

	static inline var TE = 0.999;
	static inline var P = 1 / 32;
	/** la tabla del panneau de pie en el primer giro (espalda en +y): la cara de delante en y = Y1 */
	static inline var X1 = 1 * P;
	static inline var X2 = 31 * P;
	static inline var Y1 = 15 * P;
	static inline var Y2 = 17 * P;
	static inline var Z1 = 14 * P;
	static inline var Z2 = 30 * P;
	/** el poste, de 4 pixeles de lado, del suelo a la tabla */
	static inline var PX1 = 14 * P;
	static inline var PX2 = 18 * P;
	/** la tabla en la casilla [1,45]: filas 8..24 (la del tableau de pared, z de 8 a 24 pixeles) */
	static inline var ROW_TOP = 8 * P;
	/** el texto va un poco por delante de la cara, para no mezclarse con ella en la profundidad */
	static inline var LIFT = 0.004;

	static var cache = new Map<Int, ModelData>();

	/** el bloque es un panneau (uno de sus 8 giros) */
	public static inline function isSign( b : Block ) : Bool return b != null && b.sign >= 0;

	/** clave de un panneau en una celda, en un planeta (la del servidor, ServerSigns: sin el planeta) */
	public static inline function cellKey( x : Int, y : Int, z : Int ) return x + "," + y + "," + z;

	/** una linea tal como se guarda y se manda (SafeText.clean: sin controles, saltos de linea ni espacios a los lados), LINE_MAX caracteres como mucho */
	public static function cleanLine( s : String ) : String {
		return s == null ? "" : SafeText.clean(s, LINE_MAX);
	}

	/** las LINES lineas limpias (las que faltan, vacias; las de mas, fuera) */
	public static function clean( lines : Array<String> ) : Array<String> {
		return [for( i in 0...LINES ) cleanLine(lines != null && i < lines.length ? lines[i] : null)];
	}

	/** las tres lineas vacias: un panneau sin texto (se cerro la ventana sin escribir) */
	public static function isBlank( lines : Array<String> ) : Bool {
		if( lines != null ) for( l in lines ) if( l != null && l != "" ) return false;
		return true;
	}

	/** un cuarto de vuelta t veces alrededor del centro de la celda, como Painting.turn: (x, y) -> (1 - y, x) */
	static inline function rot( x : Float, y : Float, t : Int ) : { x : Float, y : Float } {
		for( _ in 0...(t & 3) ) {
			var nx = 1 - y;
			y = x;
			x = nx;
		}
		return { x : x, y : y };
	}

	/**
	 * Las 4 esquinas de la cara de delante, un poco por delante (LIFT), en la celda: arriba a la izquierda, arriba a la derecha,
	 * abajo a la izquierda y abajo a la derecha tal como las ve quien lee el panneau (x, y, z seguidos). null si no es un panneau
	 */
	public static function textQuad( b : Block ) : Array<Float> {
		if( !isSign(b) ) return null;
		var t : Int, x1 : Float, x2 : Float, y : Float, z1 : Float, z2 : Float;
		if( b.sign < 4 ) {
			// colgado: la placa del tableau en el primer giro (pared en +y, cara en y1)
			t = b.wall & 3;
			var p = Painting.turn(b.size, 4 - t);
			x1 = p.x1; x2 = p.x2; y = p.y1; z1 = p.z1; z2 = p.z2;
		} else {
			t = (b.sign - 4) & 3;
			x1 = X1; x2 = X2; y = Y1; z1 = Z1; z2 = Z2;
		}
		y -= LIFT;
		// se mira hacia +y con -x a la derecha (camara de Heaps): la izquierda del texto es x2
		var out = [];
		for( c in [[x2, z2], [x1, z2], [x2, z1], [x1, z1]] ) {
			var r = rot(c[0], y, t);
			out.push(r.x);
			out.push(r.y);
			out.push(c[1]);
		}
		return out;
	}

	/** malla del panneau de pie (Models.ModelData, multi: 0 = la tabla, casilla de lado; 1 = el poste, casilla de arriba), una vez por bloque */
	public static function model( b : Block ) : ModelData {
		var d = cache.get(b.index);
		if( d == null ) {
			d = build((b.sign - 4) & 3, b);
			cache.set(b.index, d);
		}
		return d;
	}

	static function build( t : Int, b : Block ) : ModelData {
		var v = new Array<Float>();
		var sx = Math.sqrt(b.shadeX), sy = Math.sqrt(b.shadeY), su = Math.sqrt(b.shadeUp), sd = Math.sqrt(b.shadeDown);
		// las caras de +-y del primer giro pasan a +-x en los giros impares
		var odd = t & 1 == 1;
		var faceY = odd ? sx : sy, faceX = odd ? sy : sx;
		function vert( x : Float, y : Float, z : Float, u : Float, w : Float, tex : Int, shade : Float ) {
			var r = rot(x, y, t);
			v.push(r.x);
			v.push(r.y);
			v.push(z);
			v.push(Math.max(0, Math.min(1, u)) * TE / 64 + tex);
			v.push(Math.max(0, Math.min(1, w)) * TE / 64);
			v.push(shade);
		}
		// la tabla: vista de frente (hacia +y), la columna de la casilla crece hacia -x y la fila hacia abajo, como el tableau de
		// pared, desde la fila ROW_TOP. Por detras, la misma imagen al reves (de izquierda a derecha para quien la mira desde +y)
		inline function col( x : Float ) return 1 - x;
		inline function row( z : Float ) return ROW_TOP + (Z2 - z);
		var half = 0.5 / 32;
		// delante
		vert(X1, Y1, Z1, col(X1), row(Z1), 0, faceY);
		vert(X1, Y1, Z2, col(X1), row(Z2), 0, faceY);
		vert(X2, Y1, Z1, col(X2), row(Z1), 0, faceY);
		vert(X2, Y1, Z2, col(X2), row(Z2), 0, faceY);
		// detras
		vert(X1, Y2, Z1, X1, row(Z1), 0, faceY);
		vert(X1, Y2, Z2, X1, row(Z2), 0, faceY);
		vert(X2, Y2, Z1, X2, row(Z1), 0, faceY);
		vert(X2, Y2, Z2, X2, row(Z2), 0, faceY);
		// cantos: los pixeles del marco
		var r = row(Z2) + half;
		vert(X1, Y1, Z2, col(X1), r, 0, su);
		vert(X1, Y2, Z2, col(X1), r, 0, su);
		vert(X2, Y1, Z2, col(X2), r, 0, su);
		vert(X2, Y2, Z2, col(X2), r, 0, su);
		r = row(Z1) - half;
		vert(X1, Y1, Z1, col(X1), r, 0, sd);
		vert(X1, Y2, Z1, col(X1), r, 0, sd);
		vert(X2, Y1, Z1, col(X2), r, 0, sd);
		vert(X2, Y2, Z1, col(X2), r, 0, sd);
		var k = col(X1) - half;
		vert(X1, Y1, Z1, k, row(Z1), 0, faceX);
		vert(X1, Y1, Z2, k, row(Z2), 0, faceX);
		vert(X1, Y2, Z1, k, row(Z1), 0, faceX);
		vert(X1, Y2, Z2, k, row(Z2), 0, faceX);
		k = col(X2) + half;
		vert(X2, Y1, Z1, k, row(Z1), 0, faceX);
		vert(X2, Y1, Z2, k, row(Z2), 0, faceX);
		vert(X2, Y2, Z1, k, row(Z1), 0, faceX);
		vert(X2, Y2, Z2, k, row(Z2), 0, faceX);
		// el poste: sus 4 lados con la parte de abajo de la casilla del poste (sus columnas del medio); su cabeza queda bajo la tabla
		var u1 = PX1, u2 = PX2, w1 = 1 - Z1, w2 = 1.;
		vert(PX1, PX1, 0, u1, w2, 1, faceY);
		vert(PX1, PX1, Z1, u1, w1, 1, faceY);
		vert(PX2, PX1, 0, u2, w2, 1, faceY);
		vert(PX2, PX1, Z1, u2, w1, 1, faceY);
		vert(PX1, PX2, 0, u2, w2, 1, faceY);
		vert(PX1, PX2, Z1, u2, w1, 1, faceY);
		vert(PX2, PX2, 0, u1, w2, 1, faceY);
		vert(PX2, PX2, Z1, u1, w1, 1, faceY);
		vert(PX1, PX1, 0, u2, w2, 1, faceX);
		vert(PX1, PX1, Z1, u2, w1, 1, faceX);
		vert(PX1, PX2, 0, u1, w2, 1, faceX);
		vert(PX1, PX2, Z1, u1, w1, 1, faceX);
		vert(PX2, PX1, 0, u1, w2, 1, faceX);
		vert(PX2, PX1, Z1, u1, w1, 1, faceX);
		vert(PX2, PX2, 0, u2, w2, 1, faceX);
		vert(PX2, PX2, Z1, u2, w1, 1, faceX);
		return { v : v, multi : true, box : b.size };
	}
}
