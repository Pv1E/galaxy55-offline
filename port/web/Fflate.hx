import haxe.io.Bytes;
import js.lib.Uint8Array;

/** fflate (port/web/vendor/fflate.js, MIT), incluido al principio de galaxy55.js por port/web.hxml: zlib y deflate sincronos */
@:native("fflate")
extern class FflateLib {
	static function zlibSync( data : Uint8Array, ?opts : Dynamic ) : Uint8Array;
	static function unzlibSync( data : Uint8Array, ?opts : Dynamic ) : Uint8Array;
	static function deflateSync( data : Uint8Array, ?opts : Dynamic ) : Uint8Array;
	static function inflateSync( data : Uint8Array, ?opts : Dynamic ) : Uint8Array;
}

/** paso de Bytes de Haxe a Uint8Array y vuelta (anadido del port) */
class Fflate {

	public static inline function view( b : Bytes, pos = 0, ?len : Int ) : Uint8Array
		return new Uint8Array(b.getData(), pos, len == null ? b.length - pos : len);

	public static function bytes( a : Uint8Array ) : Bytes {
		if( a.byteOffset == 0 && a.byteLength == a.buffer.byteLength ) return Bytes.ofData(a.buffer);
		return Bytes.ofData(a.buffer.slice(a.byteOffset, a.byteOffset + a.byteLength));
	}
}
