package sys.io;

/** sys.io.File del navegador (anadido del port, solo en port/web.hxml): todo pasa por WebFs */
class File {

	public static function getContent( path : String ) : String return WebFs.read(path).toString();

	public static function saveContent( path : String, content : String ) : Void WebFs.write(path, haxe.io.Bytes.ofString(content));

	public static function getBytes( path : String ) : haxe.io.Bytes {
		var b = WebFs.read(path);
		return b.sub(0, b.length);
	}

	public static function saveBytes( path : String, bytes : haxe.io.Bytes ) : Void WebFs.write(path, bytes.sub(0, bytes.length));

	public static function read( path : String, binary = true ) : FileInput return new FileInput(WebFs.read(path));

	public static function write( path : String, binary = true ) : FileOutput return new FileOutput(path, null);

	public static function append( path : String, binary = true ) : FileOutput
		return new FileOutput(path, WebFs.isFile(path) ? WebFs.read(path) : null);

	public static function update( path : String, binary = true ) : FileOutput
		return new FileOutput(path, WebFs.isFile(path) ? WebFs.read(path) : null);

	public static function copy( srcPath : String, dstPath : String ) : Void saveBytes(dstPath, WebFs.read(srcPath));
}
