import haxe.io.Bytes;

/**
 * Azar para las claves del multijugador (anadido del port). HashLink no da el azar del sistema (Std.random se siembra con la hora
 * y el proceso: se adivina), asi que se mezclan en SHA-512:
 * - una semilla guardada (alea.bin en la carpeta de datos, 64 bytes), que se renueva en cada arranque;
 * - la variacion de los tiempos de la CPU (QueryPerformanceCounter, miles de medidas);
 * - el azar del sistema: /dev/urandom en Linux y macOS, siempre; en Windows (PowerShell, ventana oculta, ~0,5 s) cuando no hay
 *   semilla valida y antes de crear una clave de siempre (keyBytes). Si no se puede, solo lo anterior, y una clave de siempre
 *   creada asi se avisa (takeWeakKey).
 * De la mezcla sale un flujo XSalsa20 que cambia de clave tras cada peticion (lo ya dado no se puede recalcular).
 */
class SecureRandom {

	static inline var SEED = 64;
	static var key : Bytes;
	static var counter = 0;
	/** el azar del sistema ya esta en la mezcla (en este proceso) */
	static var osMixed = false;
	/** de donde salio el azar del sistema ("system", "seed" o "timings only"), para el registro */
	public static var source(default, null) = "";
	/** la ultima clave de siempre (keyBytes) se creo sin el azar del sistema */
	public static var lastKeyWeak(default, null) = false;
	static var weakPending = false;

	/** dir: carpeta donde guardar la semilla (la de las partidas o la del servidor) */
	public static function init( dir : String ) {
		var pool = new haxe.io.BytesBuffer();
		// lo ya mezclado (otra carpeta: el juego y luego su servidor) sigue en la mezcla
		if( key != null ) pool.add(key);
		// en Node (servidor de Eternaltwin) sin archivo: el azar del sistema esta siempre (crypto.randomBytes)
		// en el navegador tampoco: crypto.getRandomValues esta siempre
		var seedFile = #if (nodejs || web) null #else dir == null ? null : dir + "/alea.bin" #end;
		var hadSeed = false;
		if( seedFile != null && sys.FileSystem.exists(seedFile) ) {
			try {
				// vacia o cortada no cuenta como semilla: antes cualquier archivo valia y Windows ya no pedia nunca el azar del sistema
				var seed = sys.io.File.getBytes(seedFile);
				if( seed.length == SEED ) {
					pool.add(seed);
					hadSeed = true;
				}
			} catch( e : Dynamic ) {}
		}
		// sin semilla valida, el azar del sistema (en Windows no hace falta si ya esta en la mezcla de este proceso)
		var os = osEntropy(!hadSeed && !osMixed);
		if( os != null ) {
			pool.add(os);
			osMixed = true;
		}
		pool.add(jitter(4096));
		pool.addDouble(Sys.time());
		pool.addDouble(Sys.cpuTime());
		pool.addDouble(haxe.Timer.stamp());
		for( _ in 0...8 ) pool.addInt32(Std.random(0x3FFFFFFF));
		var h = Nacl.sha512(pool.getBytes());
		key = h.sub(0, 32);
		counter = 0;
		source = osMixed ? "system" : (hadSeed ? "seed" : "timings only");
		if( seedFile != null ) {
			var next = new haxe.io.BytesBuffer();
			next.add(h);
			next.add(Bytes.ofString("g55-semilla-siguiente"));
			// aparte y renombrada: cortada a medias no deja una semilla corta
			try {
				sys.FileSystem.createDirectory(dir);
				sys.io.File.saveBytes(seedFile + ".tmp", Nacl.sha512(next.getBytes()));
				if( sys.FileSystem.exists(seedFile) ) sys.FileSystem.deleteFile(seedFile);
				sys.FileSystem.rename(seedFile + ".tmp", seedFile);
			} catch( e : Dynamic ) {}
		}
	}

	/**
	 * n bytes para una clave de siempre (identidad del jugador, clave del servidor): antes se mezcla azar del sistema si aun no lo
	 * hay en este proceso (la semilla sola puede venir de un primer arranque sin el). Sin el la clave se crea igual, con la semilla y
	 * los tiempos (miles de medidas: no se conoce como adivinarla, pero nada lo asegura), y queda el aviso para el jugador
	 * (takeWeakKey): negarse dejaria sin multijugador, ni en la red local, a un PC con PowerShell bloqueado
	 */
	public static function keyBytes( n : Int ) : Bytes {
		if( key == null ) init(null);
		if( !osMixed ) {
			var os = osEntropy(true);
			if( os != null ) {
				var pool = new haxe.io.BytesBuffer();
				pool.add(key);
				pool.add(os);
				pool.add(jitter(256));
				key = Nacl.sha512(pool.getBytes()).sub(0, 32);
				counter = 0;
				osMixed = true;
				source = "system";
			}
		}
		lastKeyWeak = !osMixed;
		if( lastKeyWeak ) {
			weakPending = true;
			Sys.stderr().writeString("SecureRandom: long-term key made without system randomness (seed and timings only)\n");
		}
		return bytes(n);
	}

	/** true (una vez) si desde la ultima llamada se ha creado una clave de siempre sin el azar del sistema: para avisar al jugador */
	public static function takeWeakKey() : Bool {
		var w = weakPending;
		weakPending = false;
		return w;
	}

	/** n bytes al azar */
	public static function bytes( n : Int ) : Bytes {
		if( key == null ) init(null);
		var nonce = Bytes.alloc(24);
		nonce.fill(0, 24, 0);
		nonce.setInt32(0, counter++);
		nonce.setInt32(4, 0x47353521);
		var out = Bytes.alloc(n + 32);
		Nacl.xsalsa20Xor(out, 0, null, 0, n + 32, nonce, key);
		key = out.sub(n, 32);
		return out.sub(0, n);
	}

	/** entero al azar de 0 a max - 1 (sin sesgo) */
	public static function int( max : Int ) : Int {
		if( max <= 1 ) return 0;
		var limit = 0x7FFFFFFF - (0x7FFFFFFF % max);
		while( true ) {
			var v = bytes(4).getInt32(0) & 0x7FFFFFFF;
			if( v < limit ) return v % max;
		}
	}

	/** diferencias de tiempo de un trabajo que varia con la memoria y las interrupciones */
	static function jitter( n : Int ) : Bytes {
		var out = Bytes.alloc(n * 2);
		var work = new Array<Int>();
		var acc = 0;
		for( i in 0...n ) {
			var t0 = haxe.Timer.stamp();
			var k = 1 + (acc & 31);
			for( j in 0...k ) {
				work.push(acc + j);
				acc = (acc * 31 + work[(acc & 0x7FFFFFFF) % work.length]) | 0;
			}
			if( work.length > 4096 ) work = [];
			var dt = haxe.Timer.stamp() - t0;
			var v = Std.int((dt * 1e9) % 65536);
			out.setUInt16(i * 2, v ^ (acc & 0xFFFF));
		}
		return out;
	}

	/** azar del sistema (64 bytes): siempre en Linux y macOS (/dev/urandom); en Windows solo si force (lanza PowerShell, ~0,5 s) */
	static function osEntropy( force : Bool ) : Null<Bytes> {
		#if nodejs
		return js.node.Crypto.randomBytes(SEED).hxToBytes();
		#elseif web
		// navegador: el azar del sistema de la Web Crypto API
		var a = new js.lib.Uint8Array(SEED);
		js.Lib.global.crypto.getRandomValues(a);
		return Bytes.ofData(a.buffer);
		#else
		if( Sys.systemName() != "Windows" ) {
			try {
				var f = sys.io.File.read("/dev/urandom", true);
				var b = f.read(SEED);
				f.close();
				return b.length == SEED ? b : null;
			} catch( e : Dynamic ) return null;
		}
		if( !force ) return null;
		try {
			// RandomNumberGenerator; con PowerShell en modo restringido (ConstrainedLanguage, PCs gestionados) no se puede llamar: GUID
			// al azar, que salen del mismo azar del sistema (122 bits cada uno)
			var cmd = "try{$b=New-Object byte[] 64;[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b);'r'+[Convert]::ToBase64String($b)}"
				+ "catch{'g'+(-join(1..4|%{[guid]::NewGuid().ToString('N')}))}";
			var p = new sys.io.Process("powershell", ["-NoProfile", "-NonInteractive", "-Command", cmd]);
			var s = StringTools.trim(p.stdout.readAll().toString());
			p.close();
			var v = s.substr(1);
			var b = StringTools.startsWith(s, "r") ? haxe.crypto.Base64.decode(v)
				: StringTools.startsWith(s, "g") && ~/^[0-9a-f]{128}$/.match(v) ? Bytes.ofHex(v) : null;
			return b != null && b.length == SEED ? b : null;
		} catch( e : Dynamic ) return null;
		#end
	}
}
