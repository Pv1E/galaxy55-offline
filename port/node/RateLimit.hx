/**
 * Limite de peticiones por clave (una IP, una cuenta), anadido del port: un cubo de fichas. Cada clave empieza con `burst` fichas,
 * cada peticion gasta las suyas y vuelven `perMinute` por minuto, hasta `burst`. Sin fichas se rechaza la peticion y se dice
 * cuantos segundos esperar (Retry-After). Las claves con el cubo ya lleno se olvidan (no cambian nada); con mas de MAX_KEYS, las
 * mas antiguas tambien: la memoria no crece con las IP que pasan.
 */
class RateLimit {

	static inline var MAX_KEYS = 50000;
	/** cada cuanto se olvidan las claves llenas (s) */
	static inline var SWEEP_S = 60;

	var burst : Float;
	var perSecond : Float;
	/** clave -> fichas y cuando se contaron (s); un Map de JS recorre en el orden de llegada (para olvidar las mas antiguas) */
	var keys = new js.lib.Map<String, { tokens : Float, at : Float }>();
	var swept = 0.;

	public function new( burst : Int, perMinute : Int ) {
		this.burst = burst;
		perSecond = perMinute / 60;
	}

	/** gasta cost fichas de key: 0 si la peticion pasa; si no, los segundos que faltan para que pase (al menos 1) */
	public function take( key : String, cost = 1 ) : Int {
		var now = haxe.Timer.stamp();
		if( now - swept > SWEEP_S ) sweep(now);
		var b = keys.get(key);
		if( b == null ) {
			if( keys.size >= MAX_KEYS ) forgetOldest();
			b = { tokens : burst, at : now };
			keys.set(key, b);
		} else {
			b.tokens = Math.min(burst, b.tokens + (now - b.at) * perSecond);
			b.at = now;
		}
		if( b.tokens >= cost ) {
			b.tokens -= cost;
			return 0;
		}
		return Std.int(Math.max(1, Math.ceil((cost - b.tokens) / perSecond)));
	}

	function sweep( now : Float ) {
		swept = now;
		var full = [];
		keys.forEach(function( b, k, _ ) if( b.tokens + (now - b.at) * perSecond >= burst ) full.push(k));
		for( k in full ) keys.delete(k);
	}

	/** la decima parte mas antigua (solo con MAX_KEYS claves: muchas IP a la vez) */
	function forgetOldest() {
		var n = Std.int(MAX_KEYS / 10);
		var old = [];
		var it = keys.keys();
		while( old.length < n ) {
			var r = it.next();
			if( r.done ) break;
			old.push(r.value);
		}
		for( k in old ) keys.delete(k);
	}

	/**
	 * la clave de una IP: la IPv4 tal cual; de una IPv6, su /64 (la red de una casa o de un servidor: quien tiene una tiene 2^64
	 * direcciones)
	 */
	public static function ipKey( ip : String ) : String {
		if( ip.indexOf(":") < 0 ) return ip;
		var zone = ip.indexOf("%");
		if( zone >= 0 ) ip = ip.substr(0, zone);
		var halves = ip.split("::");
		if( halves.length > 2 ) return ip;
		var head = halves[0] == "" ? [] : halves[0].split(":");
		var groups = head.copy();
		if( halves.length == 2 ) {
			var tail = halves[1] == "" ? [] : halves[1].split(":");
			for( _ in 0...8 - head.length - tail.length ) groups.push("0");
			for( g in tail ) groups.push(g);
		}
		var out = [];
		for( i in 0...4 ) {
			var g = i < groups.length ? groups[i] : "0";
			var v = ~/^[0-9a-fA-F]{1,4}$/.match(g) ? Std.parseInt("0x" + g) : null;
			if( v == null ) return ip;
			out.push(StringTools.hex(v).toLowerCase());
		}
		return out.join(":") + "::/64";
	}
}
