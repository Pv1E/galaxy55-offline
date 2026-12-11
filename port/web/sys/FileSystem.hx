package sys;

/** sys.FileSystem del navegador (anadido del port, solo en port/web.hxml): todo pasa por WebFs */
class FileSystem {

	public static function exists( path : String ) : Bool return WebFs.exists(path);

	public static function rename( path : String, newPath : String ) : Void WebFs.rename(path, newPath);

	public static function stat( path : String ) : FileStat {
		var size = WebFs.isFile(path) ? WebFs.read(path).length : 0;
		if( size == 0 && !WebFs.exists(path) ) throw "no such file: " + path;
		var t = Date.fromTime(WebFs.mtime(path));
		return { gid : 0, uid : 0, atime : t, mtime : t, ctime : t, size : size, dev : 0, ino : 0, nlink : 1, rdev : 0, mode : WebFs.isDirectory(path) ? 0x4000 : 0x8000 };
	}

	public static function fullPath( relPath : String ) : String return WebFs.norm(relPath);

	public static function absolutePath( relPath : String ) : String return WebFs.norm(relPath);

	public static function isDirectory( path : String ) : Bool return WebFs.isDirectory(path);

	public static function createDirectory( path : String ) : Void WebFs.createDirectory(path);

	public static function deleteFile( path : String ) : Void WebFs.deleteFile(path);

	public static function deleteDirectory( path : String ) : Void WebFs.deleteDirectory(path);

	public static function readDirectory( path : String ) : Array<String> return WebFs.readDirectory(path);
}
