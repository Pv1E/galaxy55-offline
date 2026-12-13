import Common;

/**
 * Causa de una muerte (anadido del port), para el aviso al morir: unas frases por causa, una al azar. En solo, a quien muere, las
 * suyas abajo de la pantalla (Lang "death.<causa>.you1".."youN", GalaxyApp); en multijugador el cliente la dice al servidor
 * (CDied) y el servidor lo cuenta a todos, el tambien, con una de las de los demas (SNotice "death.<causa>.other1".."otherN",
 * %n% = su pseudo), la misma para todos, solo en el chat.
 */
enum abstract DeathCause(Int) to Int from Int {
	/** lo demas (la orden hurt de Dev) */
	var DOther = 0;
	/** caida (GameView.fallImpact) */
	var DFall = 1;
	/** lava (BFIsLava) */
	var DLava = 2;
	/** agua acida (BAcidWater) */
	var DAcid = 3;
	/** sin oxigeno bajo el agua */
	var DDrown = 4;
	/** arena movediza hasta los ojos (BMarsQuickSand) */
	var DSand = 5;
	/** escombros incandescentes (BCoalHot) */
	var DEmbers = 6;
	/** dryades urticantes, tambien en caja (BAcidHerb1, BAcidHerbCeil, BAcidHerbBox) */
	var DDryad = 7;
	/** bomba antigua (GameView.explodeBomb; en multijugador SHit) */
	var DBomb = 8;
	public static inline var MAX = 8;
	/** frases de cada causa, para quien muere y para los demas (Lang) */
	public static inline var LINES = 8;

	static final NAMES = ["other", "fall", "lava", "acid", "drown", "sand", "embers", "dryad", "bomb"];

	/** lo que mata un bloque que hace dano (BFDamage): GameView.updateLife y el anti-triche del servidor */
	public static function ofBlock( b : Block ) : DeathCause {
		if( b.hasFlag(BFIsLava) ) return DLava;
		return switch( b.k ) {
		case BAcidWater: DAcid;
		case BCoalHot: DEmbers;
		case BAcidHerb1, BAcidHerbCeil, BAcidHerbBox: DDryad;
		default: DOther;
		}
	}

	/** el dano de un bloque (BFDamage, el mayor), 0 si no hace */
	public static function damageOf( b : Block ) : Float {
		var max = 0.;
		if( b != null )
			for( f in b.flags )
				switch( f ) {
				case BFDamage(v): if( v > max ) max = v;
				default:
				}
		return max;
	}

	public inline function name() : String return NAMES[this];

	/** clave de Lang de la frase i (0..LINES-1): la de quien muere, o la de los demas (other) */
	public function key( other : Bool, i : Int ) : String return "death." + name() + "." + (other ? "other" : "you") + (i + 1);

	/** la causa de ese nombre ("lava"...), null si no hay */
	public static function byName( n : String ) : Null<DeathCause> {
		var i = NAMES.indexOf(n);
		return i < 0 ? null : i;
	}

	/** las claves de todas las frases (para comprobar que estan en Lang) */
	public static function allKeys() : Array<String> {
		var out = [];
		for( c in 0...MAX + 1 )
			for( i in 0...LINES ) {
				out.push((c : DeathCause).key(false, i));
				out.push((c : DeathCause).key(true, i));
			}
		return out;
	}

	/** un aviso del servidor (SNotice) que dice la muerte de alguien */
	public static function isNotice( key : String ) : Bool return StringTools.startsWith(key, "death.");
}
