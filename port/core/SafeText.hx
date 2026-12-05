/**
 * Texto que escribe el jugador o que llega de fuera, contado por caracteres (anadido del port). En HashLink un String es UTF-16:
 * length, charCodeAt y substr van por unidades y un caracter fuera del plano basico (un emoji) ocupa dos, un par de sustitutos.
 * Cortar por unidades podia dejar medio par, y con un sustituto suelto al final Bytes.ofString lee fuera de la cadena (Access
 * violation: el juego o el servidor se cierran sin excepcion); StringBuf.addChar lanza con cualquier sustituto, aunque vaya
 * en su par. Aqui se cuenta por caracteres (puntos de codigo), como NetReader.string(max): lo cortado a max caracteres pasa
 * siempre su limite, y nunca queda un sustituto suelto.
 */
class SafeText {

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

	/** los max primeros caracteres de s, sin sustitutos sueltos (se quitan): nunca acaba en medio emoji */
	public static function cut( s : String, max : Int ) : String {
		return s == null ? null : scan(s, max, -1);
	}

	/** s con cada sustituto suelto cambiado por U+FFFD: lo que se pasa a bytes (NetWriter) no puede reventar Bytes.ofString */
	public static function fix( s : String ) : String {
		return s == null ? "" : scan(s, 0x7FFFFFFF, 0xFFFD);
	}

	/**
	 * s sin caracteres de control (menos de 32 y 127), sin sustitutos sueltos ni el caracter skip, sin espacios a los lados y con
	 * max caracteres como mucho (pseudos, chat, nombres del servidor y de los kubes)
	 */
	public static function clean( s : String, max : Int, skip = -1 ) : String {
		if( s == null ) return "";
		var out = new StringBuf(), i = 0, len = s.length;
		while( i < len ) {
			var c = StringTools.fastCodeAt(s, i++);
			if( c >= 0xD800 && c <= 0xDFFF ) {
				// el par entero (addChar no acepta un sustituto); uno suelto se quita
				if( c <= 0xDBFF && i < len ) {
					var d = StringTools.fastCodeAt(s, i);
					if( d >= 0xDC00 && d <= 0xDFFF ) {
						out.addSub(s, i - 1, 2);
						i++;
					}
				}
				continue;
			}
			if( c >= 32 && c != 127 && c != skip ) out.addChar(c);
		}
		return cut(StringTools.trim(out.toString()), max);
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
}
