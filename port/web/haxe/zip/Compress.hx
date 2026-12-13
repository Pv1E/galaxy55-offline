package haxe.zip;

/**
 * Compress del navegador (anadido del port, solo en port/web.hxml): zlib de fflate. run da un flujo zlib (cabecera y Adler-32)
 * como en HashLink y Node, que Tools.compress recorta para los zip. La version por trozos (execute) lo hace todo de una vez.
 */
class Compress {

	var level : Int;
	var out : haxe.io.Bytes;
	var outPos = 0;

	public function new( level : Int ) {
		this.level = level;
	}

	public function execute( src : haxe.io.Bytes, srcPos : Int, dst : haxe.io.Bytes, dstPos : Int ) : { done : Bool, read : Int, write : Int } {
		var read = 0;
		if( out == null ) {
			out = Fflate.bytes(Fflate.FflateLib.zlibSync(Fflate.view(src, srcPos), { level : level }));
			read = src.length - srcPos;
		}
		var n = out.length - outPos;
		if( n > dst.length - dstPos ) n = dst.length - dstPos;
		dst.blit(dstPos, out, outPos, n);
		outPos += n;
		return { done : outPos >= out.length, read : read, write : n };
	}

	public function setFlushMode( f : FlushMode ) {}

	public function close() {}

	public static function run( s : haxe.io.Bytes, level : Int ) : haxe.io.Bytes
		return Fflate.bytes(Fflate.FflateLib.zlibSync(Fflate.view(s), { level : level }));
}
