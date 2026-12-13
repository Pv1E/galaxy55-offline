/**
 * Texto que escribe el jugador o que llega de fuera, contado por caracteres (anadido del port). En HashLink un String es UTF-16:
 * length, charCodeAt y substr van por unidades y un caracter fuera del plano basico (un emoji) ocupa dos, un par de sustitutos.
 * Cortar por unidades podia dejar medio par, y con un sustituto suelto al final Bytes.ofString lee fuera de la cadena (Access
 * violation: el juego o el servidor se cierran sin excepcion); StringBuf.addChar lanza con cualquier sustituto, aunque vaya
 * en su par. Aqui se cuenta por caracteres (puntos de codigo), como NetReader.string(max): lo cortado a max caracteres pasa
 * siempre su limite, y nunca queda un sustituto suelto.
 *
 * Un emoji puede ser de varios caracteres (familia unida con ZWJ, color de piel, bandera de dos letras regionales, selector de
 * variacion, tecla): cut no deja un trozo al final, quita el emoji entero. clean quita ademas lo que no se ve y sirve para enganar
 * (anchura nula, cambio de sentido U+202E, U+FEFF, controles C1, etiquetas) y deja como mucho MARKS marcas seguidas sobre una
 * letra (zalgo); los saltos de linea pasan a un espacio (chat.log y los demas registros: una linea por mensaje). Una letra seguida
 * de su acento (e + U+0301) pasa a ser la letra con acento en un caracter (Accents.compose): la fuente no pinta las marcas.
 */
class SafeText {

	/** marcas seguidas (acentos que se combinan, color de piel, selector de variacion) que clean deja sobre una letra */
	public static inline var MARKS = 4;
	static inline var ZWJ = 0x200D;

	/** caracteres de s: un par de sustitutos cuenta uno (como en UTF-8), un sustituto suelto tambien (fix lo cambia por U+FFFD) */
	public static function length( s : String ) : Int {
		var n = 0, i = 0, len = s.length;
		while( i < len ) {
			var c = StringTools.fastCodeAt(s, i++);
			if( c >= 0xD800 && c <= 0xDBFF && i < len ) {
				var d = StringTools.fastCodeAt(s, i);
				if( d >= 0xDC00 && d <= 0xDFFF ) i++;
			}
			n++;
		}
		return n;
	}

	/**
	 * los max primeros caracteres de s, sin sustitutos sueltos (se quitan): nunca acaba en medio emoji. Si el corte cae dentro de
	 * un emoji de varios caracteres (o de una letra con sus marcas), se quita entero
	 */
	public static function cut( s : String, max : Int ) : String {
		if( s == null ) return null;
		s = scan(s, 0x7FFFFFFF, -1);
		var len = s.length, i = 0, n = 0;
		while( i < len && n < max ) {
			i += high(StringTools.fastCodeAt(s, i)) ? 2 : 1;
			n++;
		}
		return i >= len ? s : s.substr(0, clusterStart(s, i));
	}

	/** s con cada sustituto suelto cambiado por U+FFFD y sin NUL: lo que se pasa a bytes (NetWriter) no puede reventar
	    Bytes.ofString, y en HashLink un NUL cortaba ahi la cadena */
	public static function fix( s : String ) : String {
		if( s == null ) return "";
		s = scan(s, 0x7FFFFFFF, 0xFFFD);
		// (un "\x00" escrito en el codigo de HashLink es una cadena vacia: se busca por su codigo)
		var nul = -1, len = s.length;
		for( i in 0...len )
			if( StringTools.fastCodeAt(s, i) == 0 ) {
				nul = i;
				break;
			}
		if( nul < 0 ) return s;
		var out = new StringBuf();
		out.addSub(s, 0, nul);
		for( i in nul + 1...len ) if( StringTools.fastCodeAt(s, i) != 0 ) out.addSub(s, i, 1);
		return out.toString();
	}

	/**
	 * s sin caracteres de control ni invisibles (invisible), sin sustitutos sueltos ni el caracter skip, con los saltos de linea y
	 * tabulaciones en un espacio, los espacios de otros tipos en espacios normales, como mucho MARKS marcas seguidas, ZWJ solo entre
	 * dos caracteres, sin espacios a los lados y con max caracteres como mucho (pseudos, chat, nombres del servidor y de los kubes).
	 * Cada letra con las marcas que la siguen, en un caracter si Unicode lo tiene (Accents.compose)
	 */
	public static function clean( s : String, max : Int, skip = -1 ) : String {
		if( s == null ) return "";
		s = Accents.compose(s);
		var out = new StringBuf(), i = 0, len = s.length;
		// el ultimo caracter puesto (-1: ninguno), las marcas seguidas desde la ultima letra y un ZWJ que espera: solo se pone entre
		// dos caracteres (ni al principio, ni al final, ni junto a un espacio o una marca)
		var prev = -1, marks = 0, zwj = false;
		while( i < len ) {
			var c = StringTools.fastCodeAt(s, i++), at = i - 1, units = 1;
			if( c >= 0xD800 && c <= 0xDFFF ) {
				// el par entero (addChar no acepta un sustituto); uno suelto se quita
				if( c > 0xDBFF || i >= len ) continue;
				var d = StringTools.fastCodeAt(s, i);
				if( d < 0xDC00 || d > 0xDFFF ) continue;
				c = (((c - 0xD800) << 10) | (d - 0xDC00)) + 0x10000;
				i++;
				units = 2;
			}
			if( c == skip ) continue;
			if( lineBreak(c) ) {
				// un salto de linea o una tabulacion: un espacio (varios seguidos, uno)
				if( prev != " ".code ) {
					out.addChar(" ".code);
					prev = " ".code;
				}
				marks = 0;
				zwj = false;
				continue;
			}
			if( c < 32 || c == 127 || invisible(c) ) continue;
			if( space(c) ) c = " ".code;
			if( c == ZWJ ) {
				zwj = prev >= 0 && prev != " ".code;
				continue;
			}
			if( mark(c) ) {
				if( prev < 0 || prev == " ".code || ++marks > MARKS ) continue;
				zwj = false;
			} else {
				marks = 0;
				if( zwj && c != " ".code ) out.addChar(ZWJ);
				zwj = false;
			}
			if( units == 2 ) out.addSub(s, at, 2) else out.addChar(c);
			prev = c;
		}
		return cut(StringTools.trim(out.toString()), max);
	}

	/**
	 * s para una fuente de mapa de bits (has: los caracteres que tiene): cada emoji o letra que no tiene, con todas sus piezas (ZWJ,
	 * color de piel, la otra letra de una bandera), un solo repl; las marcas que se combinan se quitan (la fuente las pinta como una
	 * letra mas). Un emoji ya no sale como "??" ni una letra con marcas apiladas como una fila de "?". Una letra y su acento van
	 * juntos (Accents.compose: e + U+0301 ya no sale "e"), y una letra con acento que la fuente no tiene sale con la mas parecida
	 * que tenga (Accents.base: la c con caron como c, no como "?")
	 */
	public static function shown( s : String, has : Int -> Bool, repl : Int ) : String {
		if( s == null ) return "";
		s = Accents.compose(s);
		var out = new StringBuf(), i = 0, len = s.length;
		// joined: lo que sigue a un ZWJ es del mismo emoji; flag: la letra regional de antes empieza una bandera
		var joined = false, flag = false;
		while( i < len ) {
			var c = StringTools.fastCodeAt(s, i++), at = i - 1, units = 1;
			if( c >= 0xD800 && c <= 0xDFFF ) {
				var d = c <= 0xDBFF && i < len ? StringTools.fastCodeAt(s, i) : -1;
				if( d >= 0xDC00 && d <= 0xDFFF ) {
					c = (((c - 0xD800) << 10) | (d - 0xDC00)) + 0x10000;
					i++;
					units = 2;
				} else c = 0xFFFD;
			}
			if( c == ZWJ ) {
				joined = true;
				continue;
			}
			if( joined || mark(c) ) {
				joined = false;
				continue;
			}
			if( regional(c) && flag ) {
				flag = false;
				continue;
			}
			flag = regional(c);
			if( !has(c) ) out.addChar(like(c, has, repl));
			else if( units == 2 ) out.addSub(s, at, 2);
			else out.addChar(c);
		}
		return out.toString();
	}

	/** lo que se pinta en lugar de c, que la fuente no tiene: la letra sin sus acentos que tenga (Accents.base), si no repl */
	static function like( c : Int, has : Int -> Bool, repl : Int ) : Int {
		var b = Accents.base(c);
		while( b >= 0 && !has(b) ) b = Accents.base(b);
		return b >= 0 ? b : repl;
	}

	/** s con max caracteres como mucho; repl: el caracter que va en lugar de un sustituto suelto (-1: ninguno) */
	static function scan( s : String, max : Int, repl : Int ) : String {
		var len = s.length, i = 0, n = 0, from = 0;
		var out : StringBuf = null;
		while( i < len && n < max ) {
			var c = StringTools.fastCodeAt(s, i);
			if( c < 0xD800 || c > 0xDFFF ) {
				i++;
				n++;
				continue;
			}
			if( c <= 0xDBFF && i + 1 < len ) {
				var d = StringTools.fastCodeAt(s, i + 1);
				if( d >= 0xDC00 && d <= 0xDFFF ) {
					i += 2;
					n++;
					continue;
				}
			}
			if( out == null ) out = new StringBuf();
			out.addSub(s, from, i - from);
			if( repl >= 0 ) {
				out.addChar(repl);
				n++;
			}
			from = ++i;
		}
		if( out == null ) return i == len ? s : s.substr(0, i);
		out.addSub(s, from, i - from);
		return out.toString();
	}

	static inline function high( c : Int ) return c >= 0xD800 && c <= 0xDBFF;

	/** el caracter que empieza en i (s sin sustitutos sueltos) */
	static function codeAt( s : String, i : Int ) : Int {
		var c = StringTools.fastCodeAt(s, i);
		return high(c) ? (((c - 0xD800) << 10) | (StringTools.fastCodeAt(s, i + 1) - 0xDC00)) + 0x10000 : c;
	}

	/** donde empieza el caracter que acaba justo antes de i (s sin sustitutos sueltos) */
	static function before( s : String, i : Int ) : Int {
		var c = StringTools.fastCodeAt(s, i - 1);
		return c >= 0xDC00 && c <= 0xDFFF && i >= 2 ? i - 2 : i - 1;
	}

	/**
	 * un corte en i (s sin sustitutos sueltos): si cae dentro de un emoji de varios caracteres o de una letra con sus marcas, donde
	 * empieza; si no, i. Dentro: lo que sigue es una marca o va detras de un ZWJ, o parte una bandera (las letras regionales van de
	 * dos en dos desde la primera)
	 */
	static function clusterStart( s : String, i : Int ) : Int {
		while( i > 0 ) {
			var c = codeAt(s, i), p = before(s, i), pc = codeAt(s, p);
			if( mark(c) || c == ZWJ || pc == ZWJ ) {
				i = p;
				continue;
			}
			if( regional(c) && regional(pc) ) {
				var k = p, run = 1;
				while( k > 0 ) {
					var q = before(s, k);
					if( !regional(codeAt(s, q)) ) break;
					k = q;
					run++;
				}
				if( run % 2 == 1 ) {
					i = p;
					continue;
				}
			}
			break;
		}
		return i;
	}

	/** letras regionales: dos seguidas son una bandera */
	static inline function regional( c : Int ) return c >= 0x1F1E6 && c <= 0x1F1FF;

	/**
	 * lo que va encima de la letra de antes o la cambia: marcas que se combinan (las de los alfabetos latino, cirilico, hebreo,
	 * arabe, tailandes, los bloques de simbolos y de medio signo), selectores de variacion y color de piel. No es la lista entera de
	 * Unicode: una marca de otro alfabeto cuenta como una letra (y sigue dentro del limite de caracteres)
	 */
	static function mark( c : Int ) : Bool {
		if( c < 0x300 ) return false;
		return c <= 0x36F || (c >= 0x483 && c <= 0x489) || (c >= 0x591 && c <= 0x5BD) || c == 0x5BF || c == 0x5C1 || c == 0x5C2 || c == 0x5C4
			|| c == 0x5C5 || c == 0x5C7 || (c >= 0x610 && c <= 0x61A) || (c >= 0x64B && c <= 0x65F) || c == 0x670 || (c >= 0x6D6 && c <= 0x6DC)
			|| (c >= 0x6DF && c <= 0x6E4) || c == 0x6E7 || c == 0x6E8 || (c >= 0x6EA && c <= 0x6ED) || c == 0xE31 || (c >= 0xE34 && c <= 0xE3A)
			|| (c >= 0xE47 && c <= 0xE4E) || (c >= 0x1AB0 && c <= 0x1AFF) || (c >= 0x1DC0 && c <= 0x1DFF) || (c >= 0x20D0 && c <= 0x20FF)
			|| (c >= 0xFE00 && c <= 0xFE0F) || (c >= 0xFE20 && c <= 0xFE2F) || (c >= 0x1F3FB && c <= 0x1F3FF);
	}

	/** salto de linea o tabulacion (con los de Unicode: NEL, separadores de linea y de parrafo) */
	static inline function lineBreak( c : Int ) return (c >= 9 && c <= 12) || c == 0x85 || c == 0x2028 || c == 0x2029;

	/** un espacio de otro tipo (sin corte, de ancho fijo, ideografico...) */
	static inline function space( c : Int ) {
		return c == 0xA0 || c == 0x1680 || (c >= 0x2000 && c <= 0x200A) || c == 0x202F || c == 0x205F || c == 0x3000;
	}

	/**
	 * lo que no se ve: controles C1, guion opcional, anchura nula (U+200B, U+200C, U+2060...), marcas y cambios de sentido (U+200E,
	 * U+200F, U+202A a U+202E, U+2066 a U+2069), U+FEFF, rellenos de hangul (pseudos que parecen vacios), no caracteres, etiquetas y
	 * selectores del plano 14 (texto escondido)
	 */
	static function invisible( c : Int ) : Bool {
		return (c >= 0x80 && c <= 0x9F) || c == 0xAD || c == 0x34F || c == 0x61C || c == 0x115F || c == 0x1160 || c == 0x17B4 || c == 0x17B5
			|| c == 0x180E || c == 0x200B || c == 0x200C || c == 0x200E || c == 0x200F || (c >= 0x202A && c <= 0x202E) || (c >= 0x2060 && c <= 0x206F)
			|| c == 0x3164 || (c >= 0xFDD0 && c <= 0xFDEF) || c == 0xFEFF || c == 0xFFA0 || (c >= 0xFFF0 && c <= 0xFFFB) || c == 0xFFFE || c == 0xFFFF
			|| (c >= 0x1D173 && c <= 0x1D17A) || (c >= 0xE0000 && c <= 0xE0FFF);
	}
}
