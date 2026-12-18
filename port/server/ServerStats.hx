import Msg;
import haxe.DynamicAccess;

/**
 * la primera entrada del jugador uid en la anomalia numero i (WorldData.anomalies) del planeta gkey; first (no se guarda): nadie
 * habia entrado antes en ella (RareFind)
 */
typedef StatFind = { t : Float, uid : String, gkey : String, i : Int, a : String, b : String, ?first : Bool };

/**
 * Administracion (anadido del port): estadisticas del servidor y descubrimientos de anomalias. Todo va en meta (ServerDb), sin
 * tablas nuevas (en el servidor de Eternaltwin no hay nada que crear en PostgreSQL):
 * - "stats": contadores del juego desde "since" (bloques puestos y rotos, distancia a pie y en nave, mercado, pico de conectados);
 * - "days": de cada dia (fecha del servidor), [jugadores distintos, pico de conectados]; "today": los de hoy;
 * - "anoms": anomalias de cada planeta generado en el servidor (las que tienen sitio: WorldData.anomalies);
 * - "finds:<uid>": la primera vez que el jugador entra en cada anomalia (cada jugador cuenta). Se mira en el servidor, con lo que
 *   manda el juego (CState), como Kubindex.encounter en el juego: la caja de la anomalia con MARGIN bloques alrededor;
 * - "operator:<uid>": "1" si entro como operador (se ve administrador sin estar conectado).
 * Lo que cambia espera en memoria y se guarda junto cada minuto (flush) y al parar el servidor.
 */
class ServerStats {

	/** bloques alrededor de la caja de una anomalia desde los que se ha entrado en ella (GameView.ANOMALY_MARGIN) */
	public static inline var MARGIN = 12;
	static inline var FLUSH = 60.;
	/** dias en Estadisticas (los ultimos) */
	static inline var DAYS_SHOWN = 14;
	/** jugadores en cada lista de los mejores */
	static inline var TOP = 5;

	var db : ServerDb;
	var counters : DynamicAccess<Float>;
	var days : DynamicAccess<Array<Int>>;
	var today : { d : String, u : Array<String> };
	var anoms : DynamicAccess<Int>;
	/** los descubrimientos de cada jugador (uid) */
	var finds = new Map<String, Array<StatFind>>();
	var seen = new Map<String, Bool>();
	/** las anomalias en las que alguien ha entrado ya ("gkey|i"), sea quien sea */
	var found = new Map<String, Bool>();
	var operators = new Map<String, Bool>();
	var dirty = new Map<String, Bool>();
	var flushIn = FLUSH;

	public function new( db : ServerDb ) {
		this.db = db;
		counters = readJson("stats");
		if( counters == null ) {
			counters = {};
			counters.set("since", Sys.time());
			dirty.set("stats", true);
		}
		days = readJson("days");
		if( days == null ) days = {};
		today = readJson("today");
		anoms = readJson("anoms");
		if( anoms == null ) anoms = {};
		for( p in db.playerInfos() ) {
			if( db.meta("operator:" + p.uid) == "1" ) operators.set(p.uid, true);
			var l : Array<Array<Dynamic>> = readJson("finds:" + p.uid);
			if( l == null ) continue;
			var a = [for( f in l ) ({ t : f[0], uid : p.uid, gkey : f[1], i : f[2], a : f[3], b : f[4] } : StatFind)];
			finds.set(p.uid, a);
			for( f in a ) {
				seen.set(p.uid + "|" + f.gkey + "|" + f.i, true);
				found.set(f.gkey + "|" + f.i, true);
			}
		}
	}

	function readJson( k : String ) : Dynamic {
		var v = db.meta(k);
		if( v == null || v == "" ) return null;
		return try haxe.Json.parse(v) catch( e : Dynamic ) null;
	}

	public function count( k : String ) : Float return counters.exists(k) ? counters.get(k) : 0;

	/** suma n al contador k */
	public function add( k : String, n : Float ) {
		if( !(n > 0) || !Math.isFinite(n) ) return;
		counters.set(k, count(k) + n);
		dirty.set("stats", true);
	}

	public static function dayKey( t : Float ) : String return DateTools.format(Date.fromTime(t * 1000), "%Y-%m-%d");

	/** entra uid (online: los conectados ahora, el incluido): jugadores de hoy y picos */
	public function login( uid : String, online : Int, isOp : Bool ) {
		var d = dayKey(Sys.time());
		if( today == null || today.d != d ) today = { d : d, u : [] };
		if( today.u.indexOf(uid) < 0 ) today.u.push(uid);
		var e = days.get(d);
		if( e == null ) e = [0, 0];
		e[0] = today.u.length;
		if( online > e[1] ) e[1] = online;
		days.set(d, e);
		if( online > count("peak") ) counters.set("peak", online);
		dirty.set("today", true);
		dirty.set("days", true);
		dirty.set("stats", true);
		if( isOp != operators.exists(uid) ) {
			if( isOp ) operators.set(uid, true) else operators.remove(uid);
			dirty.set("operator:" + uid, true);
		}
	}

	/** entro alguna vez como operador (GALAXY55_OPERATORS) */
	public function wasOperator( uid : String ) return operators.exists(uid);

	/** un planeta generado en el servidor: cuantas anomalias tiene (la primera vez) */
	public function planetReady( gkey : String, n : Int ) {
		if( anoms.exists(gkey) ) return;
		anoms.set(gkey, n);
		dirty.set("anoms", true);
	}

	public function planetCounted( gkey : String ) return anoms.exists(gkey);

	static function wrap( d : Float, size : Int ) : Float {
		d %= size;
		if( (d < 0 ? -d : d) > size * 0.5 ) d += d < 0 ? size : -size;
		return d;
	}

	/**
	 * las anomalias de list (WorldData.anomalies) en las que se esta en (x, y, z) de un planeta de tamano size (que da la vuelta): su
	 * caja con MARGIN bloques alrededor, como GameView.updateAnomalies. Un solo calculo para los descubrimientos (check) y la Base de
	 * datos ESCorp (ServerKub.near)
	 */
	public static function inside( list : Array<{ x : Int, y : Int, z : Int, n : String, box : Array<Int> }>, size : Int, x : Float, y : Float, z : Float ) : Array<Int> {
		var m = MARGIN, out = [];
		for( i in 0...list.length ) {
			var a = list[i], b = a.box, dx = wrap(x - a.x, size), dy = wrap(y - a.y, size);
			if( dx >= b[0] - m && dx <= b[3] + 1 + m && dy >= b[1] - m && dy <= b[4] + 1 + m && z >= b[2] - m && z <= b[5] + 1 + m ) out.push(i);
		}
		return out;
	}

	/**
	 * uid esta en las anomalias hits (inside) de list, las del planeta gkey: la primera vez que entra en una se anota y se devuelve,
	 * con first si es el primero que entra en ella
	 */
	public function check( uid : String, gkey : String, biome : String, list : Array<{ x : Int, y : Int, z : Int, n : String, box : Array<Int> }>, hits : Array<Int> ) : StatFind {
		for( i in hits ) {
			var a = list[i];
			var key = uid + "|" + gkey + "|" + i;
			if( seen.exists(key) ) continue;
			seen.set(key, true);
			var first = !found.exists(gkey + "|" + i);
			found.set(gkey + "|" + i, true);
			var f : StatFind = { t : Sys.time(), uid : uid, gkey : gkey, i : i, a : a.n, b : biome, first : first };
			var l = finds.get(uid);
			if( l == null ) finds.set(uid, l = []);
			l.push(f);
			dirty.set("finds:" + uid, true);
			return f;
		}
		return null;
	}

	/** se ha movido a pie de a a b en un planeta de tamano size: la distancia, sin los saltos (teletransporte, aterrizaje) */
	public function walked( ax : Float, ay : Float, az : Float, bx : Float, by : Float, bz : Float, size : Int ) {
		var dx = wrap(bx - ax, size), dy = wrap(by - ay, size), dz = bz - az;
		var d = Math.sqrt(dx * dx + dy * dy + dz * dz);
		if( d > 0.01 && d < 4 ) add("walk", d);
	}

	/** cada vuelta del servidor: lo cambiado se guarda cada minuto */
	public function tick( dt : Float ) {
		if( (flushIn -= dt) <= 0 ) flush();
	}

	public function flush() {
		flushIn = FLUSH;
		if( !dirty.keys().hasNext() ) return;
		var keys = [for( k in dirty.keys() ) k];
		dirty = new Map();
		db.begin();
		for( k in keys ) {
			var v = switch( k ) {
			case "stats": haxe.Json.stringify(counters);
			case "days": haxe.Json.stringify(days);
			case "today": haxe.Json.stringify(today);
			case "anoms": haxe.Json.stringify(anoms);
			default:
				if( StringTools.startsWith(k, "finds:") ) {
					var l = finds.get(k.substr(6));
					haxe.Json.stringify(l == null ? [] : [for( f in l ) ([f.t, f.gkey, f.i, f.a, f.b] : Array<Dynamic>)]);
				} else if( StringTools.startsWith(k, "operator:") ) operators.exists(k.substr(9)) ? "1" : "0";
				else null;
			}
			if( v != null ) db.setMeta(k, v);
		}
		db.commit();
	}

	/** minusculas y sin acentos: lo que se busca por nombre */
	public static function fold( s : String ) : String {
		var out = new StringBuf();
		s = s.toLowerCase();
		for( k in 0...s.length ) {
			var c = s.charAt(k);
			var i = "àáâãäåçèéêëìíîïñòóôõöùúûüýÿ".indexOf(c);
			out.add(i >= 0 ? "aaaaaaceeeeiiiinooooouuuuyy".charAt(i) : c);
		}
		return out.toString();
	}

	static function stat( k : String, v : Float ) : NetStat return { k : k, v : v };

	function nameOf( uid : String ) : String {
		var n = db.displayOf(uid);
		return n == null ? "?" : n;
	}

	/**
	 * Estadisticas: las cifras (k dice cual: ver el juego, GalaxyApp.buildAdminStats). online = conectados; playTime = segundos de
	 * juego de cada jugador (de su partida)
	 */
	public function report( online : Int, playTime : Map<String, Float> ) : Array<NetStat> {
		var out = [];
		var now = Sys.time();
		out.push(stat("since", count("since")));
		// jugadores
		out.push(stat("players.total", db.playerCount()));
		out.push(stat("players.online", online));
		var d0 = dayKey(now);
		var e = days.get(d0);
		out.push(stat("players.today", e == null ? 0 : e[0]));
		function avg( n : Int ) {
			var sum = 0, k = 0;
			for( i in 0...n ) {
				var e = days.get(dayKey(now - i * 86400));
				if( e != null ) { sum += e[0]; k++; }
			}
			return k == 0 ? 0. : sum / k;
		}
		out.push(stat("players.avg7", avg(7)));
		out.push(stat("players.avg30", avg(30)));
		out.push(stat("players.peak", count("peak")));
		var total = 0.;
		for( t in playTime ) total += t;
		out.push(stat("players.play", total));
		for( i in 0...DAYS_SHOWN ) {
			var d = dayKey(now - i * 86400);
			var e = days.get(d);
			out.push(stat("day:" + d, e == null ? 0 : e[0]));
		}
		// exploracion: planetas distintos (cada uno tiene su fila desde el primer aterrizaje), por tipo
		var biomes = new Map<String, Int>();
		var planets = 0, comets = 0, counted = 0, generated = 0;
		for( p in db.allPlanets() ) {
			if( CometRules.isComet(p.biome) ) comets++ else planets++;
			biomes.set(p.biome, (biomes.exists(p.biome) ? biomes.get(p.biome) : 0) + 1);
			if( anoms.exists(p.gkey) ) {
				counted++;
				generated += anoms.get(p.gkey);
			}
		}
		out.push(stat("planets", planets));
		out.push(stat("comets", comets));
		out.push(stat("anoms.generated", generated));
		out.push(stat("anoms.counted", counted));
		var distinct = new Map<String, Bool>(), types = new Map<String, Bool>(), entries = 0;
		var perPlayer = new Array<{ uid : String, n : Int }>();
		for( uid => l in finds ) {
			for( f in l ) {
				distinct.set(f.gkey + "|" + f.i, true);
				types.set(f.a, true);
			}
			entries += l.length;
			if( l.length > 0 ) perPlayer.push({ uid : uid, n : l.length });
		}
		out.push(stat("anoms.found", Lambda.count(distinct)));
		out.push(stat("anoms.entries", entries));
		out.push(stat("anoms.types", Lambda.count(types)));
		var bl = [for( b => n in biomes ) { b : b, n : n }];
		bl.sort(function(a, b) return b.n - a.n);
		for( b in bl ) out.push(stat("biome:" + b.b, b.n));
		// actividad
		for( k in ["place", "break", "walk", "ship", "buy", "sell", "spent", "earned"] ) out.push(stat(k, count(k)));
		// los mejores
		var pl = [for( uid => t in playTime ) { uid : uid, n : t }];
		pl.sort(function(a, b) return a.n < b.n ? 1 : a.n > b.n ? -1 : 0);
		for( i in 0...Std.int(Math.min(TOP, pl.length)) ) out.push(stat("top.play:" + nameOf(pl[i].uid), pl[i].n));
		perPlayer.sort(function(a, b) return b.n - a.n);
		for( i in 0...Std.int(Math.min(TOP, perPlayer.length)) ) out.push(stat("top.finds:" + nameOf(perPlayer[i].uid), perPlayer[i].n));
		return out;
	}

	/**
	 * Historial: los descubrimientos que cumplen el filtro, del mas nuevo; total = cuantos lo cumplen. anomaly y biome: "" =
	 * cualquiera; daysBack 0 = desde siempre; player: parte del nombre
	 */
	public function history( anomaly : String, biome : String, daysBack : Int, player : String ) : { total : Int, list : Array<NetFind> } {
		var since = daysBack > 0 ? Sys.time() - daysBack * 86400. : 0.;
		var who = fold(player);
		var names = new Map<String, String>();
		var all = [];
		for( uid => l in finds ) {
			var name = names.get(uid);
			if( name == null ) names.set(uid, name = nameOf(uid));
			if( who != "" && fold(name).indexOf(who) < 0 ) continue;
			for( f in l )
				if( f.t >= since && (anomaly == "" || f.a == anomaly) && (biome == "" || f.b == biome) )
					all.push({ t : f.t, name : name, anomaly : f.a, biome : f.b });
		}
		all.sort(function(a, b) return a.t < b.t ? 1 : a.t > b.t ? -1 : 0);
		return { total : all.length, list : all.slice(0, Msg.ADMIN_FINDS) };
	}
}
