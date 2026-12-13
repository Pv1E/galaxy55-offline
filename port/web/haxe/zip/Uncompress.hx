package haxe.zip;

/**
 * Uncompress del navegador (anadido del port, solo en port/web.hxml): fflate. windowBits negativo es deflate sin cabecera
 * (entradas de zip), si no zlib, como en HashLink. La version por trozos (execute) descomprime todo en la primera llamada,
 * se queda con todo lo que queda de src (read) y va dando la salida en los trozos que caben en dst.
 */
class Uncompress {

	var raw : Bool;
	var out : haxe.io.Bytes;
	var outPos = 0;

	public function new( ?windowBits : Int ) {
		raw = windowBits != null && windowBits < 0;
	}

	public function execute( src : haxe.io.Bytes, srcPos : Int, dst : haxe.io.Bytes, dstPos : Int ) : { done : Bool, read : Int, write : Int } {
		var read = 0;
		if( out == null ) {
			var v = Fflate.view(src, srcPos);
			out = Fflate.bytes(raw ? Fflate.FflateLib.inflateSync(v) : Fflate.FflateLib.unzlibSync(v));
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

	public static function run( src : haxe.io.Bytes, ?bufsize : Int ) : haxe.io.Bytes
		return Fflate.bytes(Fflate.FflateLib.unzlibSync(Fflate.view(src)));
}
