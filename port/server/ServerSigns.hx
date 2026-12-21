import Common;
import Msg;
import GameServer.Session;

/**
 * Los panneaux en bois del multijugador (anadido del port, Sign): el servidor guarda el texto de cada uno (planet_signs, en la
 * transaccion del terreno: ServerWorlds.commit) y lo manda a los del planeta (SSigns): todos al llegar, uno al escribirse.
 * - El texto se escribe una sola vez, al ponerlo: CPlace aceptado de un panneau deja la celda esperando el texto de quien lo puso
 *   (waiting); su CSignSet, el primero y unico, vale si sigue alli, cerca, con derecho a construir y sin cometa acabada. Vacio (Esc),
 *   el panneau se queda sin texto. Un jugador espera como mucho un panneau (el ultimo que ha puesto).
 * - Cada linea, limpia (SafeText.clean); una de mas de Sign.LINE_MAX caracteres rechaza el texto entero (el juego no la manda).
 * - Ritmo: Session.signRate. Como mucho PER_PLANET panneaux con texto por planeta (SNotice "mp.sign.full").
 * - Cada texto va al registro del chat (ServerFiles.chat) con quien lo escribio y donde, para la moderacion.
 * - Roto, explotado o cambiado su bloque (ServerItems), el texto se borra: los juegos lo olvidan al ver la celda sin panneau.
 */
class ServerSigns {

	/** panneaux con texto en un planeta como mucho (cada uno, unos 200 bytes en la base y al llegar) */
	public static inline var PER_PLANET = 256;

	var worlds : ServerWorlds;
	var server : GameServer;
	var db : ServerDb;

	public function new( worlds : ServerWorlds, server : GameServer, db : ServerDb ) {
		this.worlds = worlds;
		this.server = server;
		this.db = db;
	}

	static inline function key( x : Int, y : Int, z : Int ) return Sign.cellKey(x, y, z);

	static function cellOf( k : String ) : { x : Int, y : Int, z : Int } {
		var c = k.split(",");
		if( c.length != 3 ) return null;
		var x = Std.parseInt(c[0]), y = Std.parseInt(c[1]), z = Std.parseInt(c[2]);
		return x == null || y == null || z == null ? null : { x : x, y : y, z : z };
	}

	/** al cargar un planeta: sus panneaux con texto (los que no se leen se quedan en la base, sin usar) */
	public function load( inst : PlanetInstance ) {
		for( k => j in db.loadSigns(inst.key) ) {
			if( cellOf(k) == null ) continue;
			var l = try Sign.clean([for( v in (haxe.Json.parse(j) : Array<Dynamic>) ) Std.string(v)]) catch( e : Dynamic ) null;
			if( l != null && !Sign.isBlank(l) ) inst.items.signs.set(k, l);
		}
	}

	/** lo cambiado del planeta, dentro de la transaccion de ServerWorlds.commit */
	public function save( inst : PlanetInstance ) {
		var it = inst.items;
		for( k in it.dirtySigns.keys() ) {
			var l = it.signs.get(k);
			db.saveSign(inst.key, k, l == null ? null : haxe.Json.stringify(l));
		}
		it.dirtySigns = new Map();
	}

	/** s ha puesto un panneau en (x, y, z) (CPlace aceptado): la celda espera su texto, y ya no el panneau de antes de s */
	public function placed( s : Session, inst : PlanetInstance, x : Int, y : Int, z : Int ) {
		var w = inst.items.signWait;
		for( k => o in w ) if( o == s || o.instance != inst ) w.remove(k);
		var k = key(x, y, z);
		forget(inst, k);
		w.set(k, s);
	}

	/** el bloque de (x, y, z) ya no es el panneau que era (roto, explotado, cambiado): su texto se borra */
	public function removed( inst : PlanetInstance, x : Int, y : Int, z : Int ) {
		forget(inst, key(x, y, z));
	}

	function forget( inst : PlanetInstance, k : String ) {
		var it = inst.items;
		it.signWait.remove(k);
		if( !it.signs.exists(k) ) return;
		it.signs.remove(k);
		it.dirtySigns.set(k, true);
	}

	/** CSignSet: el texto del panneau que s acaba de poner (raw: las lineas tal como llegan) */
	public function message( s : Session, x : Int, y : Int, z : Int, raw : Array<String> ) {
		var inst = s.instance;
		if( inst == null || !inst.ready() || ServerWorlds.away(s) ) return;
		var k = key(x, y, z), it = inst.items;
		// una sola vez, de quien lo puso: lo demas no se mira (ni gasta su ritmo)
		if( it.signWait.get(k) != s ) return;
		it.signWait.remove(k);
		var w = inst.world;
		function refuse( why : String ) server.files.log(s.display + " sign refused (" + why + ") at " + inst.key + " " + k);
		if( !s.signRate.take() ) {
			s.send(SNotice("mp.sign.slow", []));
			refuse("rate");
			return;
		}
		if( s.rights & RBuild == 0 || worlds.cometOver(s) ) {
			refuse("rights");
			return;
		}
		if( x >= w.size || y >= w.size || z < 1 || z >= WorldData.HEIGHT - 1 || !Sign.isSign(w.block(x, y, z)) ) {
			refuse("no sign");
			return;
		}
		if( !worlds.near(s, inst, x, y, z) ) {
			refuse("far");
			return;
		}
		var lines = [];
		for( i in 0...Sign.LINES ) {
			var l = SafeText.clean(i < raw.length && raw[i] != null ? raw[i] : "", Msg.SIGN_LINE_READ);
			if( SafeText.length(l) > Sign.LINE_MAX ) {
				refuse("line too long");
				return;
			}
			lines.push(l);
		}
		// vacio (Esc): sin texto, ya no espera ninguno
		if( Sign.isBlank(lines) ) return;
		var n = 0;
		for( _ in it.signs ) n++;
		if( n >= PER_PLANET ) {
			s.send(SNotice("mp.sign.full", ["" + PER_PLANET]));
			refuse("planet full");
			return;
		}
		it.signs.set(k, lines);
		it.dirtySigns.set(k, true);
		server.files.chat("[sign " + inst.key + " " + k + "] " + s.display + " (" + s.uid + "): " + lines.join(" / "));
		var msg = SSigns([{ x : x, y : y, z : z, l : lines }]);
		for( p in inst.players ) p.send(msg);
	}

	/** al llegar s a un planeta (detras de SPlanetData): sus panneaux con texto que siguen en su celda */
	public function sendAll( s : Session, inst : PlanetInstance ) {
		var list = [];
		var w = inst.ready() ? inst.world : null;
		for( k => l in inst.items.signs ) {
			var c = cellOf(k);
			if( c == null || (w != null && !Sign.isSign(w.block(c.x, c.y, c.z))) ) continue;
			list.push({ x : c.x, y : c.y, z : c.z, l : l });
		}
		if( list.length > 0 ) s.send(SSigns(list));
	}

	/** pruebas (NetTest): el texto del panneau de (x, y, z) en el planeta, o null */
	public function textAt( inst : PlanetInstance, x : Int, y : Int, z : Int ) : Array<String> {
		return inst.items.signs.get(key(x, y, z));
	}
}
