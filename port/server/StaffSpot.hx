import Common;

/**
 * Rejoindre (anadido del port): el sitio a pie junto a un jugador donde aparece el moderador o el administrador que va a verle
 * (ServerWorlds.staffJoin). Una celda a la que se llega desde la del jugador sin atravesar bloques (la misma cueva, la misma sala),
 * con el cuerpo (2 celdas) fuera de los bloques, suelo firme debajo y nada que haga dano (lava, acido, brasas, dryade) ni debajo ni
 * alrededor; sin liquido si se puede, y desde donde se le vea (nada entre los ojos de los dos) si se puede. Un jugador que vuela muy alto: el suelo bajo el. null si no hay ninguna: se llega a la nave,
 * como antes
 */
class StaffSpot {

	/** hasta donde se busca alrededor del jugador: de lado, por encima y por debajo (volando: el suelo bajo el) */
	static inline var SIDE = 5;
	static inline var UP = 3;
	static inline var DOWN = 12;
	static inline var W = SIDE * 2 + 1;
	static inline var H = UP + DOWN + 1;
	/** no encima del jugador: a 1.5 bloques como poco (ni su celda ni las de al lado en diagonal) */
	public static inline var NEAR = 1.5;
	/** a esta distancia se queda, si puede */
	static inline var BEST = 2.;
	/** con liquido en los pies, y otra vez en la cabeza: solo si no hay otro */
	static inline var WET = 100.;
	/** sin verle (un tronco, una pared entre los dos): mejor otro desde el que se le vea, aunque este algo mas lejos */
	static inline var HIDDEN = 4.;
	/** los ojos, sobre los pies (GameView.VIEW_Z) */
	static inline var EYE = 1.5;

	/** el bloque de (x, y, z) del planeta, con la vuelta del planeta; null fuera de la altura (como el aire) */
	static function at( w : WorldData, x : Int, y : Int, z : Int ) : Block {
		if( z < 0 || z >= WorldData.HEIGHT ) return null;
		var s = w.size;
		return w.block(((x % s) + s) % s, ((y % s) + s) % s, z);
	}

	/** se pasa por ella (aire, agua, plantas, bloques a medias: losas, escaleras, puertas, placas) */
	static inline function open( b : Block ) : Bool {
		return b == null || !b.collide || b.size != null || b.stair >= 0 || b.wall >= 0;
	}

	/** cabe el cuerpo: nada con colision */
	static inline function free( b : Block ) : Bool {
		return b == null || !b.collide;
	}

	static inline function hurts( b : Block ) : Bool {
		return b != null && (DeathCause.damageOf(b) > 0 || b.hasFlag(BFIsLava));
	}

	static inline function liquid( b : Block ) : Bool {
		return b != null && (b.hasFlag(BFLiquid) || b.hasFlag(BFIsLava));
	}

	/** se puede estar de pie en (x, y, z) (los pies en esa celda): -1 si no; si no, lo que cuesta (WET con liquido) */
	static function stand( w : WorldData, x : Int, y : Int, z : Int ) : Float {
		if( z < 1 || z + 1 >= WorldData.HEIGHT ) return -1;
		var floor = at(w, x, y, z - 1), feet = at(w, x, y, z), head = at(w, x, y, z + 1);
		if( floor == null || !floor.collide || liquid(floor) || hurts(floor) ) return -1;
		if( !free(feet) || !free(head) || hurts(feet) || hurts(head) ) return -1;
		// lo que toca de lado (GameView.updateLife: un cactus, una dryade urticante en caja)
		for( d in [[1, 0], [-1, 0], [0, 1], [0, -1]] )
			if( hurts(at(w, x + d[0], y + d[1], z)) || hurts(at(w, x + d[0], y + d[1], z + 1)) ) return -1;
		var cost = 0.;
		// en el agua: mejor con la cabeza fuera
		if( liquid(feet) ) cost += WET;
		if( liquid(head) ) cost += WET;
		// sin hueco encima de la cabeza (un tunel de 2): vale, pero mejor con aire
		if( !free(at(w, x, y, z + 2)) ) cost += 0.5;
		return cost;
	}

	/** de los ojos de quien esta en (ax, ay, az) a los de quien esta en (bx, by, bz) (los pies) no hay nada con colision */
	static function sees( w : WorldData, ax : Float, ay : Float, az : Float, bx : Float, by : Float, bz : Float ) : Bool {
		var dx = bx - ax, dy = by - ay, dz = bz - az;
		var n = Math.ceil(Math.sqrt(dx * dx + dy * dy + dz * dz) / 0.25);
		var s = w.size;
		for( i in 1...n ) {
			var t = i / n;
			var x = ax + dx * t, y = ay + dy * t;
			if( w.collidePoint(((x % s) + s) % s, ((y % s) + s) % s, az + dz * t + EYE) ) return false;
		}
		return true;
	}

	/**
	 * el sitio junto al jugador que esta en (x, y, z) (los pies) en el mundo w: el centro de una celda, los pies en su suelo. null si
	 * no hay ninguno
	 */
	public static function find( w : WorldData, x : Float, y : Float, z : Float ) : { x : Float, y : Float, z : Float } {
		var s = w.size;
		if( !Math.isFinite(x) || !Math.isFinite(y) || !Math.isFinite(z) ) return null;
		var cx = Math.floor(x), cy = Math.floor(y), cz = Std.int(Math.max(0, Math.min(WorldData.HEIGHT - 1, z + 0.1)));
		var seen = new haxe.ds.Vector<Bool>(W * W * H);
		inline function key( dx : Int, dy : Int, dz : Int ) return (dx + SIDE) + (dy + SIDE) * W + (dz + DOWN) * W * W;
		var queue : Array<Int> = [];
		// de la celda de sus pies (o la de encima: de pie en una losa, sus pies estan en la celda de la losa)
		for( dz in [0, 1] )
			if( open(at(w, cx, cy, cz + dz)) ) {
				seen[key(0, 0, dz)] = true;
				queue.push(key(0, 0, dz));
				break;
			}
		var best : { x : Float, y : Float, z : Float } = null, bestCost = 1e9;
		function consider( px : Int, py : Int, pz : Int ) {
			var c = stand(w, px, py, pz);
			if( c < 0 ) return;
			var hx = px + 0.5 - x, hy = py + 0.5 - y;
			var h = Math.sqrt(hx * hx + hy * hy);
			if( h < NEAR ) return;
			c += Math.abs(h - BEST) + Math.abs(pz - z) * 0.75;
			if( c < bestCost && !sees(w, px + 0.5, py + 0.5, pz, x, y, z) ) c += HIDDEN;
			if( c < bestCost ) {
				bestCost = c;
				best = { x : (((px % s) + s) % s) + 0.5, y : (((py % s) + s) % s) + 0.5, z : pz + 0.01 };
			}
		}
		var dirs = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
		var i = 0;
		while( i < queue.length ) {
			var k = queue[i++];
			var dx = (k % W) - SIDE, dy = (Std.int(k / W) % W) - SIDE, dz = Std.int(k / (W * W)) - DOWN;
			consider(cx + dx, cy + dy, cz + dz);
			for( d in dirs ) {
				var nx = dx + d[0], ny = dy + d[1], nz = dz + d[2];
				if( nx < -SIDE || nx > SIDE || ny < -SIDE || ny > SIDE || nz < -DOWN || nz > UP ) continue;
				var nk = key(nx, ny, nz);
				if( seen[nk] ) continue;
				seen[nk] = true;
				if( open(at(w, cx + nx, cy + ny, cz + nz)) ) queue.push(nk);
			}
		}
		if( best != null ) return best;
		// volando muy alto (por encima de lo que hay en su columna): el suelo de alrededor, bajo el. Encerrado bajo tierra: nada
		if( cz < w.topCollide(((cx % s) + s) % s, ((cy % s) + s) % s) ) return null;
		for( dy in -SIDE...SIDE + 1 )
			for( dx in -SIDE...SIDE + 1 ) {
				var px = cx + dx, py = cy + dy;
				var top = w.topCollide(((px % s) + s) % s, ((py % s) + s) % s);
				if( top < cz ) consider(px, py, top);
			}
		return best;
	}

	/** hacia donde mira quien esta en (fx, fy) para ver (tx, ty) (GameView.yaw: cos/sin), con la vuelta del planeta */
	public static function yawTo( size : Int, fx : Float, fy : Float, tx : Float, ty : Float ) : Float {
		inline function wrapD( v : Float ) {
			v %= size;
			return v > size * 0.5 ? v - size : v < -size * 0.5 ? v + size : v;
		}
		var dx = wrapD(tx - fx), dy = wrapD(ty - fy);
		return dx == 0 && dy == 0 ? 0. : Math.atan2(dy, dx);
	}
}
