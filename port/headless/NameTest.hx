import ExpData;

/**
 * Pruebas de los nombres del mapa de estrellas (StarNames), desde la raiz del repo:
 *   haxe port/headless/name_test.hxml   y   hl port/out/name_test.hl            (sale con 1 si algo falla)
 *   hl port/out/name_test.hl --seed 1040 [...]   los nombres de esos universos en los tres idiomas
 *   hl port/out/name_test.hl --list              las tablas y las cuentas
 * - tablas: solo Latin-1, sin vacios ni repetidos, ningun nombre en dos tablas, longitudes maximas, baraja para 10 sistemas
 * - cada semilla (1000 seguidas y 1000 sueltas) en cada idioma: la misma semilla da los mismos nombres, ni sistemas ni planetas
 *   repetidos en el sector, relabel (cambio de idioma) da lo mismo que make, los sistemas que sustituyen a otros tienen
 *   nombre nuevo y no cambian los demas, y entre idiomas solo cambian las letras griegas
 * - los nombres cambian de un universo a otro (tambien entre semillas seguidas, que comparten planetas en ExpOffline.make), y
 *   cada nombre sale mas o menos lo mismo
 * - retocar las tablas: su orden no cambia nada; anadir o quitar un nombre cambia pocos planetas (los que lo llevan o lo sacan)
 * - referencia: los nombres de dos semillas fijas (si se retocan las tablas o las tiradas, cambian: actualizar REF)
 */
class NameTest {

	static var checks = 0;
	static var fails = 0;
	static var LANGS = ["es", "en", "fr"];

	/** nombres de referencia (frances): sector, sistemas 0..2 y sus planetas */
	static var REF : Array<{ seed : Int, names : String }> = [
		{ seed : 1, names : "Secteur Capricornus / Système Sigma Capricorni: Sigma Capricorni I, Nemesis, Sigma Capricorni III / "
			+ "Système Electra: Electra I, Clytie, Electra III, Pandora Silens / Système Omicron Capricorni: Omicron Capricorni I, "
			+ "Omicron Capricorni II" },
		{ seed : 253725, names : "Secteur Dorado / Système Phi Doradus: Phi Doradus I, Empusa, Phi Doradus III / Système Capulus: "
			+ "Nestor, Capulus II, Aphrodite, Isonoe Australis / Système Regulus: Regulus I, Perses" },
	];

	static function main() {
		var args = Sys.args();
		if( args[0] == "--list" ) return list();
		if( args[0] == "--seed" ) {
			for( a in args.slice(1) ) for( l in 0...3 ) show(Std.parseInt(a), l);
			return;
		}
		tables();
		var seeds = [for( s in 1...1001 ) s];
		var r = new mt.Rand(77);
		for( i in 0...1000 ) seeds.push(1 + r.random(999998));
		seeds = seeds.concat([999998, 999999, -5, 0]);
		var long = [0, 0, 0], longest = ["", "", ""];
		for( seed in seeds ) {
			for( l in 0...3 ) {
				Lang.cur = l;
				var d = ExpOffline.make(seed);
				var e = ExpOffline.make(seed);
				same("misma semilla " + seed + " " + LANGS[l], all(d), all(e));
				var sys = [for( s in d.systems ) s.name];
				var pl = [for( s in d.systems ) for( p in s.planets ) p.name];
				check("sistemas distintos " + seed, distinct(sys), sys.join(" | "));
				check("planetas distintos " + seed, distinct(pl), pl.join(" | "));
				// cambio de idioma con el mapa abierto: relabel en otro idioma y de vuelta
				Lang.cur = (l + 1) % 3;
				ExpOffline.relabel(d);
				Lang.cur = l;
				ExpOffline.relabel(d);
				same("relabel " + seed + " " + LANGS[l], all(d), all(e));
				// sistemas desaparecidos (Licenses): los nuevos (10..13) con nombre nuevo, los que quedan como estaban
				var g = ExpOffline.make(seed, null, null, null, null, [2, 0, 5, 10]);
				var gsys = [for( s in g.systems ) s.name], gpl = [for( s in g.systems ) for( p in s.planets ) p.name];
				check("sustitutos distintos " + seed, distinct(gsys) && distinct(gpl), gsys.join(" | "));
				for( s in g.systems ) {
					var o = ExpOffline.system(d, s.id);
					if( o != null ) check("sustituto no renombra " + seed, o.name == s.name && all1(o) == all1(s));
					else check("sustituto nuevo " + seed, s.id >= ExpOffline.SYSTEMS && sys.indexOf(s.name) < 0);
				}
				for( s in d.systems ) {
					long[0] = measure(s.name, long[0], longest, 0);
					for( p in s.planets ) long[1] = measure(p.name, long[1], longest, 1);
				}
				long[2] = measure(d.sector.name, long[2], longest, 2);
			}
			// entre idiomas solo cambian las letras griegas
			Lang.cur = 0;
			var es = names(ExpOffline.make(seed));
			for( l in 1...3 ) {
				Lang.cur = l;
				var o = names(ExpOffline.make(seed));
				for( i in 0...es.length ) check("idiomas " + seed, sameButGreek(es[i], o[i], l), es[i] + " / " + o[i]);
			}
		}
		variety(seeds);
		retouch();
		reference();
		exhausted();
		Sys.println("mas largos (los tres idiomas): sistema " + longest[0] + " (" + long[0] + "), planeta " + longest[1] + " (" + long[1] + "), sector " + longest[2] + " (" + long[2] + ")");
		for( s in [1, 2, 3, 1040] ) show(s, 2);
		Sys.println("NameTest: " + checks + " comprobaciones, " + fails + " fallos");
		Sys.exit(fails > 0 ? 1 : 0);
	}

	/**
	 * Mas sistemas que estrellas y letras (unos 2000, a fuerza de abandonar sistemas enteros: Licenses): la serie vuelve a empezar.
	 * Antes StarNames.starCode buscaba sin fin una letra libre y ExpOffline.make no acababa (el mapa, el servidor)
	 */
	static function exhausted() {
		var codes = StarNames.STARS.length + StarNames.CONSTELLATIONS.length * StarNames.GREEK.length;
		Lang.cur = 2;
		for( seed in [1, 2, 777, 999998] ) {
			var n = new StarNames(seed), t0 = haxe.Timer.stamp();
			var first = [for( id in 0...codes ) n.star(id)];
			var again = [for( id in codes...codes * 2 + 5 ) n.star(id)];
			var ms = Std.int((haxe.Timer.stamp() - t0) * 1000);
			check("estrellas: las " + codes + " una vez " + seed, distinct(first));
			check("estrellas: luego la serie otra vez " + seed, again.join("|") == first.concat(first.slice(0, 5)).join("|"));
			check("estrellas: " + (codes * 2 + 5) + " sistemas deprisa " + seed, ms < 5000, ms + " ms");
		}
		var gone = [for( i in 0...codes + 100 ) i == 0 ? 0 : ExpOffline.SYSTEMS + i - 1];
		var t0 = haxe.Timer.stamp();
		var d = ExpOffline.make(5, null, null, null, null, gone);
		var ms = Std.int((haxe.Timer.stamp() - t0) * 1000);
		check("mapa con " + gone.length + " sistemas desaparecidos: se acaba", d.systems.length == ExpOffline.SYSTEMS && ms < 10000, ms + " ms");
	}

	/** las tablas se pueden retocar a mano: lo que no deben tener */
	static function tables() {
		var seen = new Map<String, String>();
		// group: tablas que pueden compartir un nombre (las letras griegas de los tres idiomas, nominativo y genitivo: Puppis)
		function table( what : String, a : Array<String>, max : Int, ?group : String ) {
			if( group == null ) group = what;
			var own = new Map<String, Bool>();
			for( n in a ) {
				check(what + ": vacio", n != null && StringTools.trim(n) == n && n.length > 0, n);
				check(what + ": Latin-1 " + n, latin1(n));
				check(what + ": largo " + n + " (" + n.length + " > " + max + ")", n.length <= max);
				check(what + ": repetido " + n, !own.exists(n));
				own.set(n, true);
				check(what + ": " + n + " ya esta en otra tabla (" + seen.get(n) + ")", !seen.exists(n) || seen.get(n) == group);
				seen.set(n, group);
			}
		}
		table("STARS", StarNames.STARS, 12);
		table("MYTHS", StarNames.MYTHS, 11);
		table("EPITHETS", StarNames.EPITHETS, 9);
		table("constelaciones", [for( c in StarNames.CONSTELLATIONS ) c[0]], 13, "CONSTELLATIONS");
		table("genitivos", [for( c in StarNames.CONSTELLATIONS ) c[1]], 13, "CONSTELLATIONS");
		for( l in 0...3 ) table("GREEK " + LANGS[l], [for( g in StarNames.GREEK ) g[l]], 7, "GREEK");
		table("ROMAN", StarNames.ROMAN, 4);
		check("GREEK: 24 letras", StarNames.GREEK.length == 24);
		check("MYTHS: hay para 10 sistemas de " + StarNames.SLOTS + " planetas", StarNames.MYTHS.length >= ExpOffline.SYSTEMS * StarNames.SLOTS);
		check("ROMAN: hay para " + StarNames.SLOTS + " orbitas", StarNames.ROMAN.length >= StarNames.SLOTS);
		check("porcentajes", StarNames.ORBITAL + StarNames.MYTH <= 100 && StarNames.BAYER <= 100);
	}

	/** los nombres cambian de un universo a otro: el del sistema 0 y el del planeta de salida casi nunca se repiten */
	static function variety( seeds : Array<Int> ) {
		Lang.cur = 2;
		var first = new Map<String, Int>(), start = new Map<String, Int>(), sectors = new Map<String, Int>();
		var follow = 0, bayer = 0, systems = 0, orbital = 0, myth = 0, epithet = 0, planets = 0;
		var prev : ExpInfos = null;
		var used = new Map<String, Int>(), letters = new Map<String, Int>();
		for( seed in seeds ) {
			var d = ExpOffline.make(seed);
			inc(first, d.systems[0].name);
			inc(start, d.systems[0].planets[0].name);
			inc(sectors, d.sector.name);
			if( prev != null && prev.sector.seed + 1 == d.sector.seed && prev.systems[0].name == d.systems[0].name ) follow++;
			prev = d;
			for( s in d.systems ) {
				systems++;
				var star = s.name.substr(s.name.indexOf(" ") + 1);
				if( StarNames.STARS.indexOf(star) < 0 ) {
					bayer++;
					inc(letters, star.split(" ")[0]);
				} else
					inc(used, star);
				for( p in s.planets ) {
					planets++;
					if( StringTools.startsWith(p.name, star + " ") ) orbital++;
					else if( p.name.indexOf(" ") < 0 ) myth++;
					else epithet++;
					if( !StringTools.startsWith(p.name, star + " ") ) inc(used, p.name.split(" ")[0]);
				}
			}
		}
		var n = seeds.length;
		Sys.println("variedad en " + n + " universos: " + count(first) + " sistemas 0 distintos, " + count(start) + " planetas de salida distintos, "
			+ count(sectors) + " sectores; semillas seguidas con el mismo sistema 0: " + follow);
		Sys.println("reparto: " + pc(bayer, systems) + " sistemas Bayer; planetas " + pc(orbital, planets) + " orbita, " + pc(myth, planets) + " nombre propio, "
			+ pc(epithet, planets) + " con epiteto");
		// cada nombre sale mas o menos lo mismo (las tiradas no prefieren ninguno)
		for( t in [{ what : "STARS", a : StarNames.STARS, m : used }, { what : "MYTHS", a : StarNames.MYTHS, m : used },
			{ what : "GREEK", a : [for( g in StarNames.GREEK ) g[2]], m : letters }] ) {
			var total = 0, lo = 1 << 30, hi = 0, loName = "", hiName = "";
			for( k in t.a ) {
				var c = t.m.exists(k) ? t.m.get(k) : 0;
				total += c;
				if( c < lo ) { lo = c; loName = k; }
				if( c > hi ) { hi = c; hiName = k; }
			}
			var mean = total / t.a.length;
			Sys.println(t.what + ": " + Math.round(mean) + " veces de media, " + loName + " " + lo + ", " + hiName + " " + hi);
			check(t.what + " uniforme", lo > mean * 0.6 && hi < mean * 1.4, loName + " " + lo + " / " + hiName + " " + hi + " / media " + mean);
		}
		check("variedad del sistema 0", count(first) > n / 3);
		check("variedad del planeta de salida", count(start) > n / 3);
		check("todas las constelaciones", count(sectors) == StarNames.CONSTELLATIONS.length);
		check("semillas seguidas", follow < n / 50);
		check("reparto Bayer", Math.abs(bayer / systems * 100 - StarNames.BAYER) < 5);
		check("reparto orbita", Math.abs(orbital / planets * 100 - StarNames.ORBITAL) < 5);
		check("reparto nombre propio", Math.abs(myth / planets * 100 - StarNames.MYTH) < 5);
	}

	/** lo que cambia en 500 universos al retocar una tabla (se deja como estaba) */
	static function retouch() {
		Lang.cur = 2;
		var seeds = [for( s in 1...501 ) s * 1997];
		var before = [for( s in seeds ) names(ExpOffline.make(s))];
		function changed() : Int {
			var n = 0, i = 0;
			for( s in seeds ) {
				var now = names(ExpOffline.make(s)), was = before[i++];
				for( k in 0...was.length ) if( now[k] != was[k] ) n++;
			}
			return n;
		}
		var total = 0;
		for( b in before ) total += b.length;
		for( t in [StarNames.MYTHS, StarNames.STARS, StarNames.EPITHETS] ) {
			t.reverse();
			check("orden de una tabla", changed() == 0);
			t.reverse();
		}
		StarNames.CONSTELLATIONS.reverse();
		check("orden de CONSTELLATIONS", changed() == 0);
		StarNames.CONSTELLATIONS.reverse();
		StarNames.MYTHS.push("Zzyzx");
		var added = changed();
		StarNames.MYTHS.pop();
		var i = StarNames.MYTHS.indexOf("Hyperion");
		StarNames.MYTHS.splice(i, 1);
		var removed = changed();
		StarNames.MYTHS.insert(i, "Hyperion");
		StarNames.STARS.push("Zzyzx");
		var star = changed();
		StarNames.STARS.pop();
		Sys.println("retoques en " + seeds.length + " universos (" + total + " nombres): anadir un nombre propio cambia " + added
			+ ", quitar Hyperion " + removed + ", anadir una estrella " + star);
		check("anadir un nombre propio", added > 0 && added < total / 100, "" + added);
		check("quitar un nombre propio", removed > 0 && removed < total / 100, "" + removed);
		check("anadir una estrella", star > 0 && star < total / 20, "" + star);
		check("tablas como estaban", changed() == 0);
	}

	static function reference() {
		Lang.cur = 2;
		for( r in REF ) same("referencia " + r.seed, ref(r.seed), r.names);
		if( REF.length == 0 ) for( s in [1, 253725] ) Sys.println("REF " + s + " = " + ref(s));
	}

	static function ref( seed : Int ) : String {
		var d = ExpOffline.make(seed);
		return d.sector.name + " / " + [for( s in d.systems.slice(0, 3) ) s.name + ": " + [for( p in s.planets ) p.name].join(", ")].join(" / ");
	}

	static function show( seed : Int, l : Int ) {
		Lang.cur = l;
		var d = ExpOffline.make(seed);
		Sys.println("\n[" + LANGS[l] + "] semilla " + seed + ": " + d.sector.name);
		for( s in d.systems ) Sys.println("  " + StringTools.rpad(s.name, " ", 32) + [for( p in s.planets ) p.name].join(", "));
	}

	static function list() {
		var n = StarNames;
		var stars = n.STARS.length + n.GREEK.length * n.CONSTELLATIONS.length;
		var orbits = stars * n.SLOTS, myths = n.MYTHS.length * (1 + n.EPITHETS.length);
		Sys.println("CONSTELLATIONS " + n.CONSTELLATIONS.length + ": " + [for( c in n.CONSTELLATIONS ) c[0] + " (" + c[1] + ")"].join(", "));
		for( l in 0...3 ) Sys.println("GREEK " + LANGS[l] + ": " + [for( g in n.GREEK ) g[l]].join(", "));
		Sys.println("STARS " + n.STARS.length + ": " + n.STARS.join(", "));
		Sys.println("MYTHS " + n.MYTHS.length + ": " + n.MYTHS.join(", "));
		Sys.println("EPITHETS " + n.EPITHETS.length + ": " + n.EPITHETS.join(", "));
		Sys.println("sistemas posibles: " + n.STARS.length + " + " + n.GREEK.length + " x " + n.CONSTELLATIONS.length + " = " + stars);
		Sys.println("planetas posibles: " + stars + " x " + n.SLOTS + " orbitas = " + orbits + ", " + n.MYTHS.length + " x (1 + " + n.EPITHETS.length
			+ ") = " + myths + ", en total " + (orbits + myths));
	}

	// ---------------------------------------------------------------- utilidades

	static function check( what : String, ok : Bool, ?detail : String ) {
		checks++;
		if( ok ) return;
		fails++;
		if( fails <= 40 ) Sys.println("FALLO " + what + (detail != null ? " (" + detail + ")" : ""));
	}

	static function same( what : String, a : String, b : String ) check(what, a == b, a + " != " + b);

	static function all( d : ExpInfos ) : String return d.sector.name + "|" + [for( s in d.systems ) all1(s)].join("|");

	static function all1( s : ExpSystem ) : String return s.name + ":" + [for( p in s.planets ) p.name].join(",");

	static function names( d : ExpInfos ) : Array<String> {
		var out = [d.sector.name];
		for( s in d.systems ) {
			out.push(s.name);
			for( p in s.planets ) out.push(p.name);
		}
		return out;
	}

	/** el mismo nombre en espanol y en el idioma l: palabra a palabra, igual o la misma letra griega ("Système" por "Sistema") */
	static function sameButGreek( es : String, o : String, l : Int ) : Bool {
		var a = es.split(" "), b = o.split(" ");
		if( a.length != b.length ) return false;
		for( i in 0...a.length ) {
			if( a[i] == b[i] ) continue;
			var g = -1;
			for( k in 0...StarNames.GREEK.length ) if( StarNames.GREEK[k][0] == a[i] ) g = k;
			var word = i == 0 && (a[0] == "Sistema" || a[0] == "Sector");
			if( !word && (g < 0 || StarNames.GREEK[g][l] != b[i]) ) return false;
		}
		return true;
	}

	static function distinct( a : Array<String> ) : Bool {
		var m = new Map<String, Bool>();
		for( s in a ) {
			if( m.exists(s) ) return false;
			m.set(s, true);
		}
		return true;
	}

	static function latin1( s : String ) : Bool {
		for( i in 0...s.length ) {
			var c = s.charCodeAt(i);
			if( c < 32 || (c > 126 && c < 160) || c > 255 ) return false;
		}
		return true;
	}

	static function measure( s : String, max : Int, longest : Array<String>, k : Int ) : Int {
		if( s.length <= max ) return max;
		longest[k] = s;
		return s.length;
	}

	static function inc( m : Map<String, Int>, k : String ) m.set(k, (m.exists(k) ? m.get(k) : 0) + 1);

	static function count( m : Map<String, Int> ) : Int return Lambda.count(m);

	static function pc( a : Int, b : Int ) : String return Math.round(a / b * 1000) / 10 + " %";
}
