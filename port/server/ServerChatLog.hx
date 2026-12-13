import Msg;

/**
 * un mensaje guardado (ServerChatLog): t en segundos desde 1970; el uid y el papel del que habla al decirlo; place y gkey: el bioma
 * y la clave del planeta en CPlanet ("" = el espacio); to, toUid y toRole: a quien va un privado. fName, fTo y fMsg: lo mismo
 * plegado (fold), para buscar, solo en memoria
 */
typedef ChatLogLine = { t : Float, chan : Int, name : String, uid : String, role : Int, place : String, gkey : String, to : String, toUid : String,
	toRole : Int, msg : String, fName : String, fTo : String, fMsg : String };

/**
 * Administracion, Chat (anadido del port): los ultimos mensajes del chat, los publicos (mundo y planeta) y los privados, cada uno en
 * su lista. Los publicos los ven moderadores y administradores, los privados solo los administradores (GameServer.adminQuery, QChat).
 * Como ServerStats, todo va en meta (sin tablas nuevas): cada lista en bloques de BLOCK mensajes que dan la vuelta por SLOTS claves
 * ("chatlog:pub:0".."chatlog:pub:19", lo mismo con "priv"; "chatlog:pub" = el numero del bloque en curso). Lo que cambia se guarda
 * poco despues (SAVE_DELAY sin mensajes nuevos, SAVE_MAX como mucho; un cierre brusco pierde solo eso) y al parar el servidor, solo
 * los bloques tocados (casi siempre el ultimo), en la cola de escritura de la base (PgStore no espera a PostgreSQL; SQLite escribe
 * un bloque, pocos KB); cada lista guarda entre (SLOTS - 1) * BLOCK
 * y SLOTS * BLOCK mensajes y olvida los mas viejos. Al entrar, cada jugador recibe los ultimos del mundo y sus privados; al llegar
 * a un planeta, los ultimos de ese planeta (replay). Tambien las reglas del chat (ChatRules), en "chatrules".
 */
class ServerChatLog {

	public static inline var BLOCK = 250;
	public static inline var SLOTS = 20;
	/** segundos sin mensajes nuevos antes de guardar, y lo mas que se espera con mensajes seguidos */
	public static inline var SAVE_DELAY = 3.;
	public static inline var SAVE_MAX = 10.;
	/** al entrar: los ultimos del mundo y los ultimos privados del jugador; al llegar a un planeta, los ultimos de ese planeta */
	public static inline var REPLAY_WORLD = 20;
	public static inline var REPLAY_PRIVATE = 50;
	public static inline var REPLAY_PLANET = 20;

	var db : ServerDb;
	var pub : ChatRing;
	var priv : ChatRing;
	/** hasta guardar (-1: nada que guardar) y desde cuando hay algo sin guardar */
	var saveIn = -1.;
	var unsaved = 0.;
	var rules = new Map<String, Int>();

	public function new( db : ServerDb ) {
		this.db = db;
		pub = new ChatRing("chatlog:pub");
		priv = new ChatRing("chatlog:priv");
		for( r in [pub, priv] ) r.load(db);
		var raw = db.meta("chatrules");
		var o : Dynamic = raw == null || raw == "" ? null : try haxe.Json.parse(raw) catch( e : Dynamic ) null;
		for( k in ChatRules.KEYS ) {
			var v : Dynamic = o == null ? null : Reflect.field(o, k);
			rules.set(k, Std.isOfType(v, Int) && ChatRules.values(k).indexOf(v) >= 0 ? (v : Int) : ChatRules.defaultOf(k));
		}
	}

	/** el valor de la regla k (ChatRules) */
	public function rule( k : String ) : Int return rules.exists(k) ? rules.get(k) : ChatRules.defaultOf(k);

	/** las reglas como van en SChatRules */
	public function netRules() : Array<NetStat> return [for( k in ChatRules.KEYS ) { k : k, v : rule(k) }];

	/** cambia la regla k (se guarda en el momento); false si no existe o el valor no vale */
	public function setRule( k : String, v : Int ) : Bool {
		if( ChatRules.values(k).indexOf(v) < 0 ) return false;
		rules.set(k, v);
		var o = {};
		for( key => val in rules ) Reflect.setField(o, key, val);
		db.begin();
		db.setMeta("chatrules", haxe.Json.stringify(o));
		db.commit();
		return true;
	}

	/** mensajes guardados de una lista (pruebas) */
	public function size( isPrivate : Bool ) : Int {
		var n = 0;
		for( b in (isPrivate ? priv : pub).blocks ) n += b.length;
		return n;
	}

	/**
	 * un mensaje dicho: de s a todos (CWorld), a los de su planeta (CPlanet, place y gkey = el bioma y la clave del planeta) o en
	 * privado a t (CPrivate)
	 */
	public function add( chan : Int, name : String, uid : String, role : Int, place : String, gkey : String, msg : String, ?to : String, ?toUid : String,
			toRole = 0 ) {
		var l : ChatLogLine = { t : Sys.time(), chan : chan, name : name, uid : uid, role : role, place : place == null ? "" : place,
			gkey : gkey == null ? "" : gkey, to : to == null ? "" : to, toUid : toUid == null ? "" : toUid, toRole : toRole, msg : msg,
			fName : null, fTo : null, fMsg : null };
		folded(l);
		(chan == (CPrivate : Int) ? priv : pub).add(l);
		if( saveIn < 0 ) unsaved = 0;
		saveIn = SAVE_DELAY;
	}

	static function folded( l : ChatLogLine ) {
		l.fName = ServerStats.fold(l.name);
		l.fTo = ServerStats.fold(l.to);
		l.fMsg = ServerStats.fold(l.msg);
	}

	/**
	 * Chat de la Administracion: los mensajes de la lista (privados o publicos) que cumplen el filtro, los primeros ADMIN_CHAT del
	 * mas nuevo o, byPlayer, por el nombre del que habla (y los de cada uno del mas nuevo), de todo lo guardado; total = cuantos lo
	 * cumplen. player: parte del nombre del que habla o, en los privados, del que lo recibe; text: parte del mensaje ("" = todo)
	 */
	public function query( isPrivate : Bool, player : String, text : String, byPlayer = false ) : { total : Int, list : Array<NetChatLine> } {
		var who = ServerStats.fold(StringTools.trim(player)), what = ServerStats.fold(StringTools.trim(text));
		var total = 0, found = new Array<ChatLogLine>();
		var blocks = (isPrivate ? priv : pub).blocks;
		var bi = blocks.length;
		while( --bi >= 0 ) {
			var b = blocks[bi];
			var i = b.length;
			while( --i >= 0 ) {
				var l = b[i];
				if( who != "" && l.fName.indexOf(who) < 0 && (l.fTo == "" || l.fTo.indexOf(who) < 0) ) continue;
				if( what != "" && l.fMsg.indexOf(what) < 0 ) continue;
				total++;
				// por fecha llegan ya en orden: basta con los primeros; por jugador hacen falta todos
				if( byPlayer || found.length < Msg.ADMIN_CHAT ) found.push(l);
			}
		}
		if( byPlayer ) {
			// los de un mismo nombre, como estaban (del mas nuevo): el sort de Haxe no es estable, decide el indice
			var order = [for( k in 0...found.length ) k];
			order.sort(function(a, b) {
				var c = Reflect.compare(found[a].fName, found[b].fName);
				if( c == 0 ) c = Reflect.compare(found[a].name, found[b].name);
				return c != 0 ? c : a - b;
			});
			found = [for( k in order ) found[k]];
		}
		return { total : total, list : [for( k in 0...Std.int(Math.min(found.length, Msg.ADMIN_CHAT)) ) net(found[k])] };
	}

	static function net( l : ChatLogLine ) : NetChatLine {
		return { t : l.t, chan : l.chan, name : l.name, role : l.role, place : l.place, to : l.to, toRole : l.toRole, msg : l.msg };
	}

	/** los ultimos n de la lista que cumplen keep, del mas viejo */
	static function last( blocks : Array<Array<ChatLogLine>>, n : Int, keep : ChatLogLine -> Bool ) : Array<NetChatLine> {
		var out = [];
		var bi = blocks.length;
		while( --bi >= 0 && out.length < n ) {
			var b = blocks[bi];
			var i = b.length;
			while( --i >= 0 && out.length < n ) if( keep(b[i]) ) out.push(net(b[i]));
		}
		out.reverse();
		return out;
	}

	/**
	 * Al entrar (o al llegar a un planeta, gkey): lo que el jugador uid ve otra vez en su chat, del mas viejo. Sin gkey, los ultimos
	 * del mundo y sus privados (los que ha mandado y los que ha recibido, nunca los de otros); con gkey, los ultimos de ese planeta
	 */
	public function replay( uid : String, ?gkey : String ) : Array<NetChatLine> {
		if( gkey != null )
			return gkey == "" ? [] : last(pub.blocks, REPLAY_PLANET, l -> l.chan == (CPlanet : Int) && l.gkey == gkey);
		var out = last(pub.blocks, REPLAY_WORLD, l -> l.chan == (CWorld : Int)).concat(last(priv.blocks, REPLAY_PRIVATE, l -> l.uid == uid || l.toUid == uid));
		out.sort(function(a, b) return a.t < b.t ? -1 : a.t > b.t ? 1 : 0);
		return out;
	}

	/** cada vuelta del servidor: lo cambiado se guarda SAVE_DELAY despues del ultimo mensaje, o pasados SAVE_MAX con mensajes seguidos */
	public function tick( dt : Float ) {
		if( saveIn < 0 ) return;
		saveIn -= dt;
		unsaved += dt;
		if( saveIn <= 0 || unsaved >= SAVE_MAX ) flush();
	}

	/** guarda ya lo cambiado (y al parar el servidor). Si la base falla (ocupada, disco lleno), se vuelve a intentar un poco despues */
	public function flush() {
		if( !pub.changed() && !priv.changed() ) {
			saveIn = -1;
			return;
		}
		saveIn = SAVE_DELAY;
		unsaved = 0;
		db.begin();
		for( r in [pub, priv] ) r.save(db);
		db.commit();
		for( r in [pub, priv] ) r.saved();
		saveIn = -1;
	}

	/**
	 * un mensaje leido de meta ([t, canal, nombre, uid, papel, bioma, a, uid de a, papel de a, texto, clave del planeta]); null si
	 * no cuadra
	 */
	public static function fromJson( a : Dynamic ) : ChatLogLine {
		if( !Std.isOfType(a, Array) ) return null;
		var v : Array<Dynamic> = a;
		if( v.length < 11 ) return null;
		function num( x : Dynamic ) : Float return Std.isOfType(x, Int) || Std.isOfType(x, Float) ? (x : Float) : Math.NaN;
		function str( x : Dynamic ) : String return Std.isOfType(x, String) ? (x : String) : null;
		var t = num(v[0]), chan = num(v[1]), role = num(v[4]), toRole = num(v[8]);
		var name = str(v[2]), uid = str(v[3]), place = str(v[5]), to = str(v[6]), toUid = str(v[7]), msg = str(v[9]), gkey = str(v[10]);
		if( !Math.isFinite(t) || name == null || uid == null || place == null || to == null || toUid == null || msg == null || gkey == null ) return null;
		if( !(chan == (CWorld : Int) || chan == (CPlanet : Int) || chan == (CPrivate : Int)) ) return null;
		if( !(role >= 0 && role <= Role.MAX) || !(toRole >= 0 && toRole <= Role.MAX) ) return null;
		var l : ChatLogLine = { t : t, chan : Std.int(chan), name : name, uid : uid, role : Std.int(role), place : place, gkey : gkey, to : to,
			toUid : toUid, toRole : Std.int(toRole), msg : msg, fName : null, fTo : null, fMsg : null };
		folded(l);
		return l;
	}

	public static function toJson( l : ChatLogLine ) : Array<Dynamic> {
		return [l.t, l.chan, l.name, l.uid, l.role, l.place, l.to, l.toUid, l.toRole, l.msg, l.gkey];
	}
}

/**
 * una lista del chat (ServerChatLog): sus bloques en memoria, del mas viejo (el ultimo es el bloque head, el que se llena) y los
 * numeros de los que han cambiado desde la ultima vez que se guardo. El bloque numero b va en la clave key:(b % SLOTS)
 */
private class ChatRing {

	public var key(default, null) : String;
	public var blocks(default, null) = new Array<Array<ChatLogLine>>();
	/** numero del bloque en curso (-1: ninguno todavia) */
	var head = -1;
	var headChanged = false;
	var dirty = new Map<Int, Bool>();

	public function new( key : String ) {
		this.key = key;
	}

	function slotKey( b : Int ) return key + ":" + (b % ServerChatLog.SLOTS);

	public function load( db : ServerDb ) {
		var h = Std.parseInt(db.meta(key) == null ? "" : db.meta(key));
		if( h == null || h < 0 ) return;
		head = h;
		var b = Std.int(Math.max(0, h - ServerChatLog.SLOTS + 1));
		while( b <= h ) {
			var raw = db.meta(slotKey(b));
			var list : Dynamic = raw == null || raw == "" ? null : try haxe.Json.parse(raw) catch( e : Dynamic ) null;
			var block = [];
			if( Std.isOfType(list, Array) )
				for( a in (list : Array<Dynamic>) ) {
					var l = ServerChatLog.fromJson(a);
					if( l != null ) block.push(l);
				}
			blocks.push(block);
			b++;
		}
	}

	public function add( l : ChatLogLine ) {
		if( head < 0 || blocks.length == 0 || blocks[blocks.length - 1].length >= ServerChatLog.BLOCK ) {
			head++;
			blocks.push([]);
			if( blocks.length > ServerChatLog.SLOTS ) blocks.shift();
			headChanged = true;
		}
		blocks[blocks.length - 1].push(l);
		dirty.set(head, true);
	}

	public function changed() return headChanged || dirty.keys().hasNext();

	/**
	 * los bloques cambiados (los que siguen en memoria: uno olvidado ya tiene su clave en otro mas nuevo) y el numero del en curso.
	 * Siguen marcados hasta saved (tras el commit): si la transaccion falla, se escriben la vez siguiente
	 */
	public function save( db : ServerDb ) {
		var first = head - blocks.length + 1;
		for( b in dirty.keys() )
			if( b >= first ) db.setMeta(slotKey(b), haxe.Json.stringify([for( l in blocks[b - first] ) ServerChatLog.toJson(l)]));
		if( headChanged ) db.setMeta(key, "" + head);
	}

	public function saved() {
		dirty = new Map();
		headChanged = false;
	}
}
