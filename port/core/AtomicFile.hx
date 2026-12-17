/**
 * Archivos del jugador escritos sin perderlos si se corta a mitad (anadido del port): settings.json, multijoueur.json y los .kube,
 * como las partidas (SaveArchive.writeFile) y los del servidor (ServerFiles.writeAtomic). El contenido va a <path>.tmp, el de antes
 * pasa a .bak (en Windows renombrar no pisa un archivo que existe), el .tmp a su sitio y fuera el .bak. Antes se escribia encima:
 * el juego cerrado a la fuerza o el PC apagado a mitad lo dejaba vacio o cortado (las opciones volvian a las de serie, el kube no
 * se abria). Tras un corte siempre queda uno entero: el de antes en su sitio, o el nuevo en .tmp y el de antes en .bak (found).
 */
class AtomicFile {

	/** escribe b en path; error si no se pudo (bloqueado, disco lleno): el de antes sigue en su sitio */
	public static function write( path : String, b : haxe.io.Bytes ) {
		#if web
		// en el navegador (WebFs) ya se escribe de una vez, en memoria: un .tmp solo anadia escrituras a IndexedDB
		sys.io.File.saveBytes(path, b);
		#else
		var tmp = path + ".tmp", bak = path + ".bak";
		sys.io.File.saveBytes(tmp, b);
		try {
			if( sys.FileSystem.exists(bak) ) sys.FileSystem.deleteFile(bak);
			if( sys.FileSystem.exists(path) ) sys.FileSystem.rename(path, bak);
			sys.FileSystem.rename(tmp, path);
		} catch( e : Dynamic ) {
			if( !sys.FileSystem.exists(path) && sys.FileSystem.exists(bak) ) try sys.FileSystem.rename(bak, path) catch( _ : Dynamic ) {}
			throw e;
		}
		try sys.FileSystem.deleteFile(bak) catch( e : Dynamic ) {}
		#end
	}

	public static inline function writeText( path : String, s : String ) write(path, haxe.io.Bytes.ofString(s));

	/**
	 * el archivo que leer en lugar de path: el mismo o, si falta, lo que dejo una escritura cortada entre los dos cambios de nombre
	 * (el .bak es el de antes y el .tmp, ya entero, el nuevo). Un .tmp sin .bak se corto mientras se escribia la primera vez: no
	 * vale. null si no hay ninguno
	 */
	public static function found( path : String ) : Null<String> {
		if( sys.FileSystem.exists(path) ) return path;
		if( !sys.FileSystem.exists(path + ".bak") ) return null;
		return sys.FileSystem.exists(path + ".tmp") ? path + ".tmp" : path + ".bak";
	}

	/** si path falta y una escritura cortada dejo su .tmp o su .bak, vuelve a su sitio (para las listas de una carpeta) */
	public static function restore( path : String ) {
		var p = found(path);
		if( p != null && p != path ) try sys.FileSystem.rename(p, path) catch( e : Dynamic ) {}
	}
}
