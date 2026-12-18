package haxe.zip;

/**
 * Uncompress del navegador (anadido del port, solo en port/web.hxml): fflate. windowBits negativo es deflate sin cabecera
 * (entradas de zip), si no zlib, como en HashLink. execute va por trozos como zlib: mete lo comprimido en fflate de CHUNK en
 * CHUNK mientras no tiene salida que dar, llena dst y lo que sobra se queda para la llamada siguiente. Asi el tope de quien lo
 * llama (NetZip.inflate, KubeCore.inflate: lanzan en cuanto pasa de max) corta a tiempo. Antes la primera llamada lo
 * descomprimia todo: unos Ko de un servidor o de un .kube daban gigas de ceros y la pestana se quedaba sin memoria. Por trozo
 * sale como mucho unas 1000 veces CHUNK (lo maximo de deflate).
 */
class Uncompress {

	static inline var CHUNK = 16384;

	var raw : Bool;
	var inf : Dynamic;
	/** lo descomprimido que aun no ha salido por dst (parts[0] desde partPos) */
	var parts = new Array<js.lib.Uint8Array>();
	var partPos = 0;
	/** ya se ha metido el final de src */
	var ended = false;

	public function new( ?windowBits : Int ) {
		raw = windowBits != null && windowBits < 0;
	}

	public function execute( src : haxe.io.Bytes, srcPos : Int, dst : haxe.io.Bytes, dstPos : Int ) : { done : Bool, read : Int, write : Int } {
		if( inf == null ) {
			inf = raw ? new Fflate.FflateInflate() : new Fflate.FflateUnzlib();
			inf.ondata = function( d : js.lib.Uint8Array, _ ) if( d.length > 0 ) parts.push(d);
		}
		var out = Fflate.view(dst);
		var read = 0, write = 0;
		while( true ) {
			while( parts.length > 0 && dstPos + write < dst.length ) {
				var p = parts[0];
				var n = p.length - partPos;
				if( n > dst.length - dstPos - write ) n = dst.length - dstPos - write;
				out.set(p.subarray(partPos, partPos + n), dstPos + write);
				write += n;
				partPos += n;
				if( partPos >= p.length ) {
					parts.shift();
					partPos = 0;
				}
			}
			// dst lleno y aun queda salida, o ya no queda nada que meter
			if( parts.length > 0 || ended ) break;
			var left = src.length - srcPos - read;
			if( left <= 0 ) break;
			var n = left < CHUNK ? left : CHUNK;
			ended = n == left;
			inf.push(Fflate.view(src, srcPos + read, n), ended);
			read += n;
		}
		return { done : ended && parts.length == 0, read : read, write : write };
	}

	public function setFlushMode( f : FlushMode ) {}

	public function close() {}

	public static function run( src : haxe.io.Bytes, ?bufsize : Int ) : haxe.io.Bytes
		return Fflate.bytes(Fflate.FflateLib.unzlibSync(Fflate.view(src)));
}
