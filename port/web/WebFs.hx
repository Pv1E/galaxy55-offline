import haxe.io.Bytes;

enum WebFsChange {
	FWrite( path : String );
	FDelete( path : String );
}

/**
 * Sistema de archivos del navegador (anadido del port, solo en el build web): sys.FileSystem y sys.io.File de port/web
 * leen y escriben aqui, en memoria, con las mismas rutas que en el PC. /res son los recursos del juego (solo lectura,
 * cargados por WebMain antes de arrancar); /data es la carpeta de datos (GALAXY55_DATA), que guardan los WebStore: cada
 * cambio sale por onChange y el almacen que tiene esa ruta lo escribe despues (el juego no espera a nada).
 */
class WebFs {

	static var files = new Map<String, Bytes>();
	static var times = new Map<String, Float>();
	static var dirs = ["/" => true];
	/** carpetas de solo lectura */
	static var readOnly = ["/res"];
	/** cada archivo escrito o borrado (ruta normalizada), para los almacenes */
	public static var onChange = new Array<WebFsChange -> Void>();

	/** ruta absoluta sin "." ni ".." ni barras dobles; las relativas cuelgan de "/" */
	public static function norm( p : String ) : String {
		p = StringTools.replace(p, "\\", "/");
		var out = [];
		for( part in p.split("/") ) {
			if( part == "" || part == "." ) continue;
			if( part == ".." ) {
				out.pop();
				continue;
			}
			out.push(part);
		}
		return "/" + out.join("/");
	}

	static function parent( p : String ) : String {
		var i = p.lastIndexOf("/");
		return i <= 0 ? "/" : p.substr(0, i);
	}

	static function checkWritable( p : String ) {
		for( r in readOnly )
			if( p == r || StringTools.startsWith(p, r + "/") ) throw "read-only: " + p;
	}

	static function addDirs( p : String ) {
		while( p != "/" && !dirs.exists(p) ) {
			dirs.set(p, true);
			p = parent(p);
		}
	}

	public static function exists( path : String ) : Bool {
		var p = norm(path);
		return files.exists(p) || dirs.exists(p);
	}

	public static function isFile( path : String ) : Bool return files.exists(norm(path));

	public static function isDirectory( path : String ) : Bool return dirs.exists(norm(path));

	public static function createDirectory( path : String ) {
		var p = norm(path);
		if( files.exists(p) ) throw "not a directory: " + p;
		addDirs(p);
	}

	public static function readDirectory( path : String ) : Array<String> {
		var p = norm(path);
		if( !dirs.exists(p) ) throw "no such directory: " + p;
		var pre = p == "/" ? "/" : p + "/";
		var out = [];
		for( m in [files.keys(), dirs.keys()] )
			for( k in m )
				if( k != p && StringTools.startsWith(k, pre) && k.indexOf("/", pre.length) < 0 ) out.push(k.substr(pre.length));
		out.sort(Reflect.compare);
		return out;
	}

	public static function read( path : String ) : Bytes {
		var p = norm(path);
		var b = files.get(p);
		if( b == null ) throw "no such file: " + p;
		return b;
	}

	public static function mtime( path : String ) : Float {
		var t = times.get(norm(path));
		return t == null ? 0. : t;
	}

	public static function write( path : String, b : Bytes, ?time : Float ) {
		var p = norm(path);
		checkWritable(p);
		if( dirs.exists(p) ) throw "is a directory: " + p;
		addDirs(parent(p));
		files.set(p, b);
		times.set(p, time != null ? time : Date.now().getTime());
		changed(FWrite(p));
	}

	/** para WebMain y los almacenes: pone un archivo sin avisar a onChange (lo que se carga no se vuelve a guardar) */
	public static function load( path : String, b : Bytes, ?time : Float ) {
		var p = norm(path);
		addDirs(parent(p));
		files.set(p, b);
		times.set(p, time != null ? time : Date.now().getTime());
	}

	public static function deleteFile( path : String ) {
		var p = norm(path);
		checkWritable(p);
		if( !files.exists(p) ) throw "no such file: " + p;
		files.remove(p);
		times.remove(p);
		changed(FDelete(p));
	}

	public static function deleteDirectory( path : String ) {
		var p = norm(path);
		checkWritable(p);
		if( !dirs.exists(p) ) throw "no such directory: " + p;
		if( readDirectory(p).length > 0 ) throw "directory not empty: " + p;
		dirs.remove(p);
	}

	public static function rename( path : String, newPath : String ) {
		var a = norm(path), b = norm(newPath);
		checkWritable(a);
		checkWritable(b);
		if( files.exists(a) ) {
			var data = files.get(a), t = times.get(a);
			files.remove(a);
			times.remove(a);
			changed(FDelete(a));
			if( files.exists(b) ) {
				files.remove(b);
				times.remove(b);
			}
			addDirs(parent(b));
			files.set(b, data);
			times.set(b, t);
			changed(FWrite(b));
			return;
		}
		if( !dirs.exists(a) ) throw "no such file: " + a;
		// una carpeta: todo lo de dentro cambia de ruta
		for( k in [for( k in files.keys() ) k] )
			if( StringTools.startsWith(k, a + "/") ) rename(k, b + k.substr(a.length));
		for( k in [for( k in dirs.keys() ) k] )
			if( k == a || StringTools.startsWith(k, a + "/") ) {
				dirs.remove(k);
				addDirs(b + k.substr(a.length));
			}
	}

	/** archivos bajo una carpeta (rutas completas), para los almacenes */
	public static function list( prefix : String ) : Array<String> {
		var pre = norm(prefix) + "/";
		return [for( k in files.keys() ) if( StringTools.startsWith(k, pre) ) k];
	}

	static function changed( c : WebFsChange ) {
		for( f in onChange ) f(c);
	}
}
