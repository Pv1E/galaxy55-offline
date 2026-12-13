/**
 * Anomalias muy raras (anadido del port): la primera vez que alguien entra en una (ServerStats.check, que no mira en creativo),
 * el servidor lo anuncia a todos los conectados en el chat, en dorado (GameServer.rareFind: STalk del canal CServer con talk()),
 * con una de sus frases al azar (Lang "find.<anomalia>.1".."N", %n% = el pseudo), la misma para todos. Una sola vez por
 * anomalia, la descubra quien la descubra, y sin espera entre dos anuncios.
 */
class RareFind {

	/** los tipos de anomalia (kubindex.json) que se anuncian: las mas raras de la superficie (Structures: p de 50 a 250) */
	public static final IDS = ["capsule", "bigmush", "bigcrater", "pillars", "pyramid", "robot"];
	/** frases de cada una (Lang) */
	public static inline var LINES = 4;
	/** el texto de un STalk del canal CServer que anuncia una: "find:<anomalia>:<frase>" (un cliente de antes no lo pinta) */
	static inline var PREFIX = "find:";

	public static inline function isRare( id : String ) : Bool return IDS.indexOf(id) >= 0;

	/** clave de Lang de la frase i (0..LINES-1) de la anomalia id */
	public static function key( id : String, i : Int ) : String return "find." + id + "." + (i + 1);

	/** el texto del STalk que anuncia la anomalia id con su frase i */
	public static function talk( id : String, i : Int ) : String return PREFIX + id + ":" + i;

	/** lo que anuncia un texto del canal CServer (talk), o null si no es un anuncio (o uno que no se conoce) */
	public static function parse( msg : String ) : { id : String, line : Int } {
		if( msg == null || !StringTools.startsWith(msg, PREFIX) ) return null;
		var p = msg.substr(PREFIX.length).split(":");
		var line = p.length == 2 ? Std.parseInt(p[1]) : null;
		if( !isRare(p[0]) || line == null || line < 0 || line >= LINES ) return null;
		return { id : p[0], line : line };
	}

	/** las claves de todas las frases (para comprobar que estan en Lang) */
	public static function allKeys() : Array<String> {
		return [for( id in IDS ) for( i in 0...LINES ) key(id, i)];
	}
}
