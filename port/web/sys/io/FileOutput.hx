package sys.io;

/** escritura de un archivo de WebFs (anadido del port): se junta en memoria y se guarda al cerrar (o con flush) */
class FileOutput extends haxe.io.Output {

	var path : String;
	var buf : haxe.io.BytesBuffer;

	@:allow(sys.io.File)
	function new( path : String, start : Null<haxe.io.Bytes> ) {
		this.path = path;
		buf = new haxe.io.BytesBuffer();
		if( start != null ) buf.add(start);
		WebFs.write(path, haxe.io.Bytes.alloc(0));
		if( start != null ) WebFs.write(path, start);
	}

	override public function writeByte( c : Int ) : Void buf.addByte(c);

	override public function writeBytes( s : haxe.io.Bytes, p : Int, len : Int ) : Int {
		buf.addBytes(s, p, len);
		return len;
	}

	override public function flush() : Void {
		var b = buf.getBytes();
		buf = new haxe.io.BytesBuffer();
		buf.add(b);
		WebFs.write(path, b);
	}

	override public function close() : Void flush();

	public function seek( p : Int, pos : FileSeek ) : Void throw "seek not supported on a web file";

	public function tell() : Int return buf.length;
}
