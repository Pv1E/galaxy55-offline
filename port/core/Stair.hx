import Common;

/** una cara de la escalera: su caja en la celda (0..1) y su lado (World: 0 arriba, 1 abajo, 2 -x, 3 +x, 4 -y, 5 +y) */
typedef StairFace = {
	var x1 : Float;
	var y1 : Float;
	var z1 : Float;
	var x2 : Float;
	var y2 : Float;
	var z2 : Float;
	var f : Int;
	/** en el borde de la celda: solo se ve si el vecino de ese lado deja verla (World.open); si no, por dentro (siempre) */
	var edge : Bool;
	/**
	 * altura de arriba de su pieza (0.5 la dalle de abajo, 1 la mitad alta): las caras de los lados muestran la casilla desde su
	 * borde de arriba, como una dalle, y no la mitad de abajo de la del bloque entero (oscura en muchas texturas)
	 */
	var top : Float;
}

/**
 * Escalera (anadido del port, BFStair): una dalle entera abajo y, encima, la mitad de la celda del lado del respaldo. Son 4
 * bloques seguidos, uno por giro (Block.stair): el respaldo esta en Block.WALL_DX/WALL_DY[giro] desde el centro de la celda.
 * - Se dibuja con sus caras (faces): dos piezas, la dalle de abajo y la mitad alta, y las caras de los lados de cada una
 *   muestran la casilla desde su borde de arriba (como la dalle). Arriba y abajo, el trozo de la casilla del bloque entero.
 *   Ninguna cara tiene un vertice en medio de un borde de otra: con la curvatura del planeta, esas uniones en T se abrian y
 *   se veia a traves de la escalera.
 * - Choca, se apunta y se pisa por sus dos cajas (inside): se sube andando en dos medios pasos (GameView.canStepOn), como una
 *   dalle y luego un bloque entero; de lado, contra el respaldo, no.
 * - Al ponerla, el respaldo va contra el bloque apuntado de lado o, apuntando a un suelo o a un techo, del lado al que mira el
 *   jugador: el escalon queda siempre hacia el (GameView.placedBlock).
 */
class Stair {

	/** normal de cada lado (como los indices de StairFace.f) */
	public static var FACE_DX = [0, 0, -1, 1, 0, 0];
	public static var FACE_DY = [0, 0, 0, 0, -1, 1];
	public static var FACE_DZ = [1, -1, 0, 0, 0, 0];

	/** un cuarto de vuelta (de +y hacia -x, como Block.WALL_DX/WALL_DY): lado de una cara tras girarla */
	static var TURN_FACE = [0, 1, 4, 5, 3, 2];

	static var cache : Array<Array<StairFace>> = [];

	/**
	 * Cuanto se meten hacia dentro las coordenadas de la casilla de cada cara (en casillas, 0.064 pixeles): sus bordes caen en medio
	 * de la casilla (y = 0.5, z = 0.5) y, sin esto, el pixel de al lado (la ranura oscura entre dos planchas, en la huella de
	 * la escalera de madera girada) salia en punteado a lo largo del borde
	 */
	public static inline var UV_INSET = 0.002;

	/** mete los 4 valores (u o v de los vertices de una cara) d hacia dentro de su intervalo, sin pasar de su centro */
	public static function inset( a : Array<Float>, d : Float ) {
		var lo = a[0], hi = a[0];
		for( k in 1...4 ) {
			if( a[k] < lo ) lo = a[k];
			if( a[k] > hi ) hi = a[k];
		}
		if( hi - lo <= d * 2 ) return;
		var k = (hi - lo - d * 2) / (hi - lo);
		for( i in 0...4 ) a[i] = lo + d + (a[i] - lo) * k;
	}

	/** las caras de la escalera con el respaldo en el giro turn */
	public static function faces( turn : Int ) : Array<StairFace> {
		turn &= 3;
		var c = cache[turn];
		if( c != null ) return c;
		// giro 0: respaldo en +y, escalon en -y. Tres cajas: la parte de delante y la de detras de la dalle y la mitad alta, partidas en
		// y = 0.5 y z = 0.5 para que todas las caras compartan sus esquinas
		var front = [0., 0., 0., 1., 0.5, 0.5], back = [0., 0.5, 0., 1., 1., 0.5], high = [0., 0.5, 0.5, 1., 1., 1.];
		var list = [
			face(front, 1, true, 0.5), face(back, 1, true, 0.5),
			face(front, 0, false, 0.5), // la huella del escalon
			face(high, 0, true, 1),
			face(high, 4, false, 1), // la contrahuella
			face(front, 4, true, 0.5),
			face(back, 5, true, 0.5), face(high, 5, true, 1), // el respaldo
			face(front, 2, true, 0.5), face(back, 2, true, 0.5), face(high, 2, true, 1),
			face(front, 3, true, 0.5), face(back, 3, true, 0.5), face(high, 3, true, 1),
		];
		for( t in 0...turn ) list = [for( f in list ) rotate(f)];
		cache[turn] = list;
		return list;
	}

	static function face( b : Array<Float>, f : Int, edge : Bool, top : Float ) : StairFace {
		return { x1 : b[0], y1 : b[1], z1 : b[2], x2 : b[3], y2 : b[4], z2 : b[5], f : f, edge : edge, top : top };
	}

	/** un cuarto de vuelta alrededor del centro de la celda: (x, y) -> (1 - y, x) */
	static function rotate( f : StairFace ) : StairFace {
		return { x1 : 1 - f.y2, y1 : f.x1, z1 : f.z1, x2 : 1 - f.y1, y2 : f.x2, z2 : f.z2, f : TURN_FACE[f.f], edge : f.edge, top : f.top };
	}

	/** true si el punto (fx, fy, fz) de la celda (0..1) esta dentro de la escalera con el respaldo en el giro turn */
	public static function inside( turn : Int, fx : Float, fy : Float, fz : Float ) : Bool {
		if( fz < 0 || fz >= 1 || fx < 0 || fx >= 1 || fy < 0 || fy >= 1 ) return false;
		if( fz < 0.5 ) return true;
		return switch( turn & 3 ) {
			case 0: fy >= 0.5;
			case 1: fx < 0.5;
			case 2: fy < 0.5;
			default: fx >= 0.5;
		}
	}

	/** giro con el respaldo en (dx, dy) desde la celda (un solo eje); -1 si no es un lado */
	public static function turnFor( dx : Int, dy : Int ) : Int {
		for( t in 0...4 )
			if( Block.WALL_DX[t] == dx && Block.WALL_DY[t] == dy ) return t;
		return -1;
	}

	/** giro con el respaldo hacia donde mira el jugador (su eje mas cercano): el escalon queda de su lado */
	public static function turnFromYaw( yaw : Float ) : Int {
		var cx = Math.cos(yaw), cy = Math.sin(yaw);
		if( Math.abs(cx) >= Math.abs(cy) ) return turnFor(cx > 0 ? 1 : -1, 0);
		return turnFor(0, cy > 0 ? 1 : -1);
	}
}
