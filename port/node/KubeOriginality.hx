import Common;
import KubeCore.NetKube;

/**
 * Lo que ya esta en el juego, para la galeria de kubes (anadido del port): un jugador no puede mandar un kube igual a un bloque del
 * juego (un bloque copiado en el editor sin cambiarlo, o el kube nuevo del editor tal cual) ni con el nombre de un bloque o de un
 * kube del servidor. El staff si puede (KubeGalleryHttp). Las caras de los bloques son las del atlas del juego: texture.png (dentro
 * de server.js, port/server_node.hxml) con los parches de AtlasPatch, como las copia el editor (KubeData.fromBlock). Se calculan la
 * primera vez que hacen falta.
 */
class KubeOriginality {

	static inline var S = KubeCore.SIZE;

	/** las caras de cada bloque del juego y del kube nuevo del editor: la huella de cada una (FACES), null si no la tiene */
	static var refs : Array<Array<Null<String>>>;
	/** los nombres de los bloques del juego en los tres idiomas (nameKey) */
	static var blockNames : Map<String, Bool>;

	/** las caras que la forma del kube usa son las de un bloque del juego o las del kube nuevo del editor (o dadas la vuelta) */
	public static function isCopy( k : NetKube ) : Bool {
		load();
		var used = KubeCore.SHAPES[k.shape].faces;
		var mine = [for( f in used ) [faceHash(k.faces, f * KubeCore.FACE_BYTES, S, false), faceHash(k.faces, f * KubeCore.FACE_BYTES, S, true)]];
		for( r in refs ) {
			var same = true;
			for( i in 0...used.length ) {
				// las caras que el bloque no tiene son las de los lados, como al cambiar de forma en el editor (KubeData.fillMissingFaces)
				var want = r[used[i]] != null ? r[used[i]] : r[KubeCore.SIDE];
				if( want == null || (want != mine[i][0] && want != mine[i][1]) ) {
					same = false;
					break;
				}
			}
			if( same ) return true;
		}
		return false;
	}

	/** un nombre del kube (el principal o el de un idioma) es el de un bloque del juego o el de un kube del servidor */
	public static function nameTaken( k : NetKube, serverKubes : Array<NetKube> ) : Bool {
		load();
		var taken = blockNames.copy();
		for( s in serverKubes ) for( n in [s.name].concat(s.names) ) taken.set(nameKey(n), true);
		taken.remove("");
		for( n in [k.name].concat(k.names) ) if( taken.exists(nameKey(n)) ) return true;
		return false;
	}

	/** un nombre sin mayusculas, acentos, espacios ni signos: "Roca lunar" es "Roca-Lunar" */
	public static function nameKey( n : String ) : String {
		if( n == null ) return "";
		var s : String = (cast n.toLowerCase()).normalize("NFD");
		s = new EReg("[̀-ͯ]", "g").replace(s, "");
		return new EReg("[\\s!-/:-@\\[-`{-~ -¿‐-⁯]", "g").replace(s, "");
	}

	static function load() {
		if( refs != null ) return;
		var png = new format.png.Reader(new haxe.io.BytesInput(Res.bytes("texture.png"))).read();
		var w = format.png.Tools.getHeader(png).width;
		var px = format.png.Tools.extract32(png);
		// AtlasPatch da su casilla de color a los bloques sin textura (BFColor): solo para leer sus caras, el servidor no cambia sus bloques
		var tiles = [for( b in Block.all ) [b.tlr, b.tu, b.td]];
		AtlasPatch.apply({ get : (x, y) -> px.getInt32((y * w + x) << 2), set : (x, y, c) -> px.setInt32((y * w + x) << 2, c) });
		refs = [];
		for( b in Block.all ) {
			if( b.index == 0 || b.type == BTInvisible || b.k == BKubeEditor ) continue;
			refs.push([for( t in KubeCore.blockTiles(b) ) t < 0 || t >= 0xFFF ? null : faceHash(px, ((t >> 6) * S * w + (t & 63) * S) << 2, w, false)]);
		}
		for( i in 0...tiles.length ) {
			var b = Block.all[i];
			b.tlr = tiles[i][0];
			b.tu = tiles[i][1];
			b.td = tiles[i][2];
		}
		// el kube nuevo del editor (KubeEditor.blank): gris claro con el borde oscuro en los lados, y lo mismo en las demas caras
		var blank = haxe.io.Bytes.alloc(KubeCore.FACE_BYTES);
		for( y in 0...S ) for( x in 0...S )
			blank.setInt32((y * S + x) << 2, x == 0 || y == 0 || x == S - 1 || y == S - 1 ? 0xFF696A6A : 0xFF9BADB7);
		refs.push([for( f in KubeCore.FACES ) f == "side" ? faceHash(blank, 0, S, false) : null]);
		blockNames = new Map();
		for( lang in 0...KubeCore.LANGS.length )
			for( d in BlockNames.table(lang) )
				if( d != null && d.name != null && d.name != "-" && d.name.charAt(0) != "#" ) blockNames.set(nameKey(d.name), true);
	}

	/**
	 * La huella de una cara de S x S (sus pixeles ARGB, por getInt32 desde pos, stride pixeles por fila; mirror: dada la vuelta).
	 * Un pixel transparente es transparente, sea cual sea su color. null: la cara esta vacia
	 */
	static function faceHash( src : haxe.io.Bytes, pos : Int, stride : Int, mirror : Bool ) : Null<String> {
		var out = haxe.io.Bytes.alloc(KubeCore.FACE_BYTES), empty = true;
		for( y in 0...S ) for( x in 0...S ) {
			var c = src.getInt32(pos + ((y * stride + (mirror ? S - 1 - x : x)) << 2));
			if( c >>> 24 == 0 ) c = 0;
			else empty = false;
			out.setInt32((y * S + x) << 2, c);
		}
		return empty ? null : js.node.Crypto.createHash("sha1").update(js.node.Buffer.hxFromBytes(out)).digest("hex");
	}
}
