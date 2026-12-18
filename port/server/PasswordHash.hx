import haxe.ds.Vector;
import haxe.io.Bytes;

/**
 * La contrasena de un servidor hospedado (anadido del port): PBKDF2-HMAC-SHA256 (RFC 8018) con sal, lento a proposito, para que
 * quien lea serveur.json no pueda probar millones de contrasenas por segundo (antes era un solo SHA-256 de sal + contrasena).
 * serveur.json la guarda como "pbkdf2-sha256$<vueltas>$<hex>" en passwordHash (la sal sigue en passwordSalt). HMAC con los
 * estados de dentro y de fuera calculados una vez: cada vuelta son dos bloques de SHA-256, sin crear nada. ITERATIONS: ~0,1 s en
 * HashLink, en el hilo del servidor, como unas pocas firmas Ed25519 de la entrada (GameServer.passwordRate: una por segundo). Enteros
 * de 32 bits con | 0: el mismo resultado en HashLink y en Node.
 */
class PasswordHash {

	/** vueltas de un hash nuevo */
	public static inline var ITERATIONS = 20000;
	/** las que se aceptan al leer serveur.json (editado a mano: ni casi nada ni tanto que pare el servidor) */
	public static inline var MIN_ITERATIONS = 1000;
	public static inline var MAX_ITERATIONS = 2000000;
	public static inline var PREFIX = "pbkdf2-sha256$";
	static var FORMAT = ~/^pbkdf2-sha256\$([0-9]{1,7})\$([0-9a-f]{64})$/;

	static var K = Vector.fromArrayCopy([
		0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
		0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
		0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
		0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
		0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
		0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
		0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
		0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
	]);
	static var IV = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];

	/** lo que se guarda en passwordHash para la contrasena pwd con la sal salt (hexadecimal) */
	public static function make( pwd : String, salt : String, iterations = ITERATIONS ) : String {
		return PREFIX + iterations + "$" + derive(Bytes.ofString(pwd), Bytes.ofString(salt), iterations, 32).toHex();
	}

	/** passwordHash es de este formato (si no, es el SHA-256 de antes) */
	public static function isCurrent( stored : String ) : Bool {
		return stored != null && FORMAT.match(stored);
	}

	/** la contrasena pwd da passwordHash stored (de este formato), comparando en tiempo constante */
	public static function check( pwd : String, salt : String, stored : String ) : Bool {
		if( stored == null || !FORMAT.match(stored) ) return false;
		var n = Std.parseInt(FORMAT.matched(1)), want = FORMAT.matched(2);
		if( n == null || n < MIN_ITERATIONS || n > MAX_ITERATIONS ) return false;
		var got = derive(Bytes.ofString(pwd == null ? "" : pwd), Bytes.ofString(salt), n, 32).toHex();
		return Nacl.equals(Bytes.ofString(got), 0, Bytes.ofString(want), 0, got.length) && got.length == want.length;
	}

	/** PBKDF2-HMAC-SHA256 (RFC 8018, seccion 5.2): len bytes */
	public static function derive( password : Bytes, salt : Bytes, iterations : Int, len : Int ) : Bytes {
		// la clave de HMAC: la contrasena (su SHA-256 si pasa de un bloque), con ipad y opad
		var key = password.length > 64 ? haxe.crypto.Sha256.make(password) : password;
		var ipad = Bytes.alloc(64), opad = Bytes.alloc(64);
		for( i in 0...64 ) {
			var k = i < key.length ? key.get(i) : 0;
			ipad.set(i, k ^ 0x36);
			opad.set(i, k ^ 0x5c);
		}
		var inner = Vector.fromArrayCopy(IV), outer = Vector.fromArrayCopy(IV);
		var w = new Vector<Int>(64);
		blockOf(ipad, 0, w);
		compress(inner, w);
		blockOf(opad, 0, w);
		compress(outer, w);
		var out = Bytes.alloc(len);
		var u = new Vector<Int>(8), t = new Vector<Int>(8), st = new Vector<Int>(8);
		var block = 1, pos = 0;
		while( pos < len ) {
			// U1 = HMAC(P, sal || INT(i)), con la clave en una sola llamada a la vez (la sal puede ser larga)
			var first = haxe.io.Bytes.alloc(64 + salt.length + 4);
			first.blit(0, ipad, 0, 64);
			first.blit(64, salt, 0, salt.length);
			first.set(64 + salt.length, block >>> 24);
			first.set(65 + salt.length, (block >> 16) & 0xff);
			first.set(66 + salt.length, (block >> 8) & 0xff);
			first.set(67 + salt.length, block & 0xff);
			var h = haxe.crypto.Sha256.make(first);
			var second = Bytes.alloc(96);
			second.blit(0, opad, 0, 64);
			second.blit(64, h, 0, 32);
			var u1 = haxe.crypto.Sha256.make(second);
			blockOf(u1, 0, w, 8);
			for( i in 0...8 ) {
				u[i] = w[i];
				t[i] = w[i];
			}
			// U2..Uc: dos bloques por vuelta desde los estados guardados
			for( _ in 1...iterations ) {
				hmac32(inner, outer, u, w, st);
				for( i in 0...8 ) t[i] = t[i] ^ u[i];
			}
			for( i in 0...8 ) {
				if( pos >= len ) break;
				for( b in 0...4 ) {
					if( pos >= len ) break;
					out.set(pos++, (t[i] >>> (24 - b * 8)) & 0xff);
				}
			}
			block++;
		}
		return out;
	}

	/** u = HMAC(clave, u) para un u de 32 bytes, con los estados de la clave ya calculados */
	static function hmac32( inner : Vector<Int>, outer : Vector<Int>, u : Vector<Int>, w : Vector<Int>, st : Vector<Int> ) {
		// dentro: 64 bytes de ipad (ya en inner) + 32 de u: un bloque con el relleno de un mensaje de 96 bytes (768 bits)
		for( i in 0...8 ) {
			st[i] = inner[i];
			w[i] = u[i];
		}
		w[8] = 0x80000000;
		for( i in 9...15 ) w[i] = 0;
		w[15] = 768;
		compress(st, w);
		// fuera: igual con opad y el resultado de dentro
		for( i in 0...8 ) {
			w[i] = st[i];
			st[i] = outer[i];
		}
		w[8] = 0x80000000;
		for( i in 9...15 ) w[i] = 0;
		w[15] = 768;
		compress(st, w);
		for( i in 0...8 ) u[i] = st[i];
	}

	/** n palabras de 32 bits (big endian) de b en w */
	static function blockOf( b : Bytes, pos : Int, w : Vector<Int>, n = 16 ) {
		for( i in 0...n ) {
			var p = pos + i * 4;
			w[i] = (b.get(p) << 24) | (b.get(p + 1) << 16) | (b.get(p + 2) << 8) | b.get(p + 3);
		}
	}

	/** un bloque de SHA-256: w[0..15] es el bloque (w se usa entero), h el estado */
	static function compress( h : Vector<Int>, w : Vector<Int> ) {
		for( i in 16...64 ) {
			var a = w[i - 15], b = w[i - 2];
			var s0 = ((a >>> 7) | (a << 25)) ^ ((a >>> 18) | (a << 14)) ^ (a >>> 3);
			var s1 = ((b >>> 17) | (b << 15)) ^ ((b >>> 19) | (b << 13)) ^ (b >>> 10);
			w[i] = (w[i - 16] + s0 + w[i - 7] + s1) | 0;
		}
		var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
		for( i in 0...64 ) {
			var S1 = ((e >>> 6) | (e << 26)) ^ ((e >>> 11) | (e << 21)) ^ ((e >>> 25) | (e << 7));
			var ch = (e & f) ^ (~e & g);
			var t1 = (hh + S1 + ch + K[i] + w[i]) | 0;
			var S0 = ((a >>> 2) | (a << 30)) ^ ((a >>> 13) | (a << 19)) ^ ((a >>> 22) | (a << 10));
			var maj = (a & b) ^ (a & c) ^ (b & c);
			var t2 = (S0 + maj) | 0;
			hh = g;
			g = f;
			f = e;
			e = (d + t1) | 0;
			d = c;
			c = b;
			b = a;
			a = (t1 + t2) | 0;
		}
		h[0] = (h[0] + a) | 0;
		h[1] = (h[1] + b) | 0;
		h[2] = (h[2] + c) | 0;
		h[3] = (h[3] + d) | 0;
		h[4] = (h[4] + e) | 0;
		h[5] = (h[5] + f) | 0;
		h[6] = (h[6] + g) | 0;
		h[7] = (h[7] + hh) | 0;
	}
}
