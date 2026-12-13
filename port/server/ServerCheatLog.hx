import Msg;

/**
 * una deteccion guardada (ServerCheatLog): t en segundos desde 1970; check (CheatChecks), el jugador (nombre y uid), sus cifras
 * a y b, el bioma y la clave del planeta. fName: el nombre plegado (fold), para buscar, solo en memoria
 */
typedef CheatLogLine = { t : Float, check : String, name : String, uid : String, a : Float, b : Float, place : String, gkey : String, fName : String };

/**
 * Administracion, Antitrampas (anadido del port): las ultimas detecciones del anti-triche (ServerAnticheat), para moderadores y
 * administradores (GameServer.adminQuery, QCheats), con su filtro (jugador, tipo) y su orden (fecha, jugador, tipo) sobre todo lo
 * guardado. Como ServerChatLog, en meta (sin tablas nuevas): bloques de BLOCK detecciones que dan la vuelta por SLOTS claves
 * ("cheatlog:0".."cheatlog:19"; "cheatlog" = el numero del bloque en curso), guardados poco despues (SAVE_DELAY sin nada nuevo,
 * SAVE_MAX como mucho) y al parar el servidor. Se guardan entre (SLOTS - 1) * BLOCK y SLOTS * BLOCK y se olvidan las mas viejas
 */
class ServerCheatLog {

	public static inline var BLOCK = 250;
	public static inline var SLOTS = 20;
	public static inline var SAVE_DELAY = 3.;
	public static inline var SAVE_MAX = 10.;
	static inline var KEY = "cheatlog";

	var db : ServerDb;
	/** los bloques en memoria, del mas viejo (el ultimo es el que se llena) */
	var blocks = new Array<Array<CheatLogLine>>();
	/** numero del bloque en curso (-1: ninguno todavia), y los bloques cambiados desde la ultima vez que se guardo */
	var head = -1;
	var headChanged = false;
	var dirty = new Map<Int, Bool>();
	var saveIn = -1.;
	var unsaved = 0.;

	public function new( db : ServerDb ) {
		this.db = db;
		var h = Std.parseInt(db.meta(KEY) == null ? "" : db.meta(KEY));
		if( h == null || h < 0 ) return;
		head = h;
		var b = Std.int(Math.max(0, h - SLOTS + 1));
		while( b <= h ) {
			var raw = db.meta(slotKey(b));
			var list : Dynamic = raw == null || raw == "" ? null : try haxe.Json.parse(raw) catch( e : Dynamic ) null;
			var block = [];
			if( Std.isOfType(list, Array) )
				for( a in (list : Array<Dynamic>) ) {
					var l = fromJson(a);
					if( l != null ) block.push(l);
				}
			blocks.push(block);
			b++;
		}
	}

	static function slotKey( b : Int ) return KEY + ":" + (b % SLOTS);

	/** detecciones guardadas (pruebas) */
	public function size() : Int {
		var n = 0;
		for( b in blocks ) n += b.length;
		return n;
	}

	/** una deteccion de ahora */
	public function add( check : String, name : String, uid : String, a : Float, b : Float, place : String, gkey : String ) {
		var l : CheatLogLine = { t : Sys.time(), check : check, name : name, uid : uid, a : a, b : b, place : place == null ? "" : place,
			gkey : gkey == null ? "" : gkey, fName : ServerStats.fold(name) };
		if( head < 0 || blocks.length == 0 || blocks[blocks.length - 1].length >= BLOCK ) {
			head++;
			blocks.push([]);
			if( blocks.length > SLOTS ) blocks.shift();
			headChanged = true;
		}
		blocks[blocks.length - 1].push(l);
		dirty.set(head, true);
		if( saveIn < 0 ) unsaved = 0;
		saveIn = SAVE_DELAY;
	}

	/**
	 * Antitrampas de la Administracion: las detecciones de un tipo (check, "" = todos) de un jugador (parte del nombre, "" = todos),
	 * las primeras ADMIN_CHEATS de la mas nueva, o por jugador (order "p") o por tipo (order "c", en el orden de CheatChecks.ALL) y
	 * dentro de cada uno de la mas nueva; total = cuantas lo cumplen
	 */
	public function query( player : String, check : String, order : String ) : { total : Int, list : Array<NetCheat> } {
		var who = ServerStats.fold(StringTools.trim(player));
		var total = 0, found = new Array<CheatLogLine>();
		var sorted = order == "p" || order == "c";
		var bi = blocks.length;
		while( --bi >= 0 ) {
			var b = blocks[bi];
			var i = b.length;
			while( --i >= 0 ) {
				var l = b[i];
				if( check != "" && l.check != check ) continue;
				if( who != "" && l.fName.indexOf(who) < 0 ) continue;
				total++;
				// por fecha llegan ya en orden: basta con las primeras; ordenadas de otro modo hacen falta todas
				if( sorted || found.length < Msg.ADMIN_CHEATS ) found.push(l);
			}
		}
		if( sorted ) {
			// los de un mismo jugador o tipo, como estaban (de la mas nueva): el sort de Haxe no es estable, decide el indice
			var idx = [for( k in 0...found.length ) k];
			var kinds = CheatChecks.ALL;
			idx.sort(function(a, b) {
				var la = found[a], lb = found[b];
				var c = order == "p" ? Reflect.compare(la.fName, lb.fName) : kinds.indexOf(la.check) - kinds.indexOf(lb.check);
				if( c == 0 && order == "p" ) c = Reflect.compare(la.name, lb.name);
				return c != 0 ? c : a - b;
			});
			found = [for( k in idx ) found[k]];
		}
		return { total : total, list : [for( k in 0...Std.int(Math.min(found.length, Msg.ADMIN_CHEATS)) ) net(found[k])] };
	}

	static function net( l : CheatLogLine ) : NetCheat {
		return { t : l.t, check : l.check, name : l.name, a : l.a, b : l.b, place : l.place };
	}

	/** cada vuelta del servidor: lo nuevo se guarda SAVE_DELAY despues de la ultima deteccion, o pasados SAVE_MAX si siguen llegando */
	public function tick( dt : Float ) {
		if( saveIn < 0 ) return;
		saveIn -= dt;
		unsaved += dt;
		if( saveIn <= 0 || unsaved >= SAVE_MAX ) flush();
	}

	/**
	 * guarda ya lo cambiado (y al parar el servidor): los bloques que siguen en memoria y el numero del en curso. Siguen marcados
	 * hasta el commit: si la base falla (ocupada, disco lleno), se vuelve a intentar un poco despues
	 */
	public function flush() {
		if( !headChanged && !dirty.keys().hasNext() ) {
			saveIn = -1;
			return;
		}
		saveIn = SAVE_DELAY;
		unsaved = 0;
		db.begin();
		var first = head - blocks.length + 1;
		for( b in dirty.keys() )
			if( b >= first ) db.setMeta(slotKey(b), haxe.Json.stringify([for( l in blocks[b - first] ) toJson(l)]));
		if( headChanged ) db.setMeta(KEY, "" + head);
		db.commit();
		dirty = new Map();
		headChanged = false;
		saveIn = -1;
	}

	/** una deteccion leida de meta ([t, comprobacion, nombre, uid, a, b, bioma, clave del planeta]); null si no cuadra */
	static function fromJson( v : Dynamic ) : CheatLogLine {
		if( !Std.isOfType(v, Array) ) return null;
		var a : Array<Dynamic> = v;
		if( a.length < 8 ) return null;
		function num( x : Dynamic ) : Float return Std.isOfType(x, Int) || Std.isOfType(x, Float) ? (x : Float) : Math.NaN;
		function str( x : Dynamic ) : String return Std.isOfType(x, String) ? (x : String) : null;
		var t = num(a[0]), va = num(a[4]), vb = num(a[5]);
		var check = str(a[1]), name = str(a[2]), uid = str(a[3]), place = str(a[6]), gkey = str(a[7]);
		if( !Math.isFinite(t) || !Math.isFinite(va) || !Math.isFinite(vb) || check == null || name == null || uid == null || place == null
			|| gkey == null || CheatChecks.ALL.indexOf(check) < 0 ) return null;
		return { t : t, check : check, name : name, uid : uid, a : va, b : vb, place : place, gkey : gkey, fName : ServerStats.fold(name) };
	}

	static function toJson( l : CheatLogLine ) : Array<Dynamic> {
		return [l.t, l.check, l.name, l.uid, l.a, l.b, l.place, l.gkey];
	}
}
