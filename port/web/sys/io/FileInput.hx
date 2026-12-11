package sys.io;

/** lectura de un archivo de WebFs (anadido del port): una copia en memoria, con seek */
class FileInput extends haxe.io.Input {

	var data : haxe.io.Bytes;
	var pos = 0;

	@:allow(sys.io.File)
	function new( b : haxe.io.Bytes ) {
		data = b;
	}

	override public function readByte() : Int {
		if( pos >= data.length ) throw new haxe.io.Eof();
		return data.get(pos++);
	}

	override public function readBytes( s : haxe.io.Bytes, p : Int, len : Int ) : Int {
		if( pos >= data.length ) throw new haxe.io.Eof();
		var n = data.length - pos;
		if( n > len ) n = len;
		s.blit(p, data, pos, n);
		pos += n;
		return n;
	}

	public function seek( p : Int, pos : FileSeek ) : Void {
		this.pos = switch( pos ) {
			case SeekBegin: p;
			case SeekCur: this.pos + p;
			case SeekEnd: data.length + p;
		}
		if( this.pos < 0 ) this.pos = 0;
	}

	public function tell() : Int return pos;

	public function eof() : Bool return pos >= data.length;
}
