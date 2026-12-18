import Msg;
import GameServer.Session;

/** un regalo guardado: su numero, quien lo manda (uid y pseudo de entonces), cuando (segundos desde 1970) y los bloques */
typedef StoredGift = { id : Int, from : String, name : String, t : Float, items : Array<Null<{ k : Int, n : Int }>> };

/** los regalos que esperan a un jugador (meta "gifts:<uid>"): next = el numero del siguiente (no se repite nunca) */
typedef GiftBox = { next : Int, l : Array<StoredGift> };

/**
 * Regalos de bloques (anadido del port): un administrador manda hasta Msg.GIFT_SLOTS pilas de su inventario a un jugador conectado
 * que ya ha acabado el tutorial (en el tutorial no puede abrir el Stockage); el jugador las recoge en el Stockage del ordenador de
 * a bordo cuando le caben todas. Lo que no recoge le sigue esperando en las sesiones siguientes.
 * Todo va en meta (ServerDb), como ServerStats: "gifts:<uid>" son los del jugador uid (GiftBox en JSON), sin tablas nuevas.
 * Nada se crea ni se pierde: al mandar, el inventario del que manda (su partida) y el regalo se guardan en la misma transaccion,
 * y al recoger, el inventario del que lo recibe y su lista sin el regalo, tambien. Si la base no puede, todo queda como estaba.
 * Lo de los jugadores (canSend) se abrira con ALL_PLAYERS. Lo que se quedo en una cantina de la nave sin su bloque llega
 * tambien asi, de la ESCorp (recoverShipChests).
 */
class ServerGifts {

	public static inline var KEY = ServerDb.GIFTS_KEY;
	/** que todos los jugadores puedan mandar regalos, no solo los administradores (aun no) */
	public static var ALL_PLAYERS = false;

	var server : GameServer;
	var db : ServerDb;

	public function new( server : GameServer, db : ServerDb ) {
		this.server = server;
		this.db = db;
	}

	public function canSend( s : Session ) : Bool return ALL_PLAYERS || s.role == Owner;

	/** los regalos de uid como estan en la base; lo que no se puede leer, vacio (casillas con bloques que no existen, vacias) */
	public function load( uid : String ) : GiftBox {
		var v = db.meta(KEY + uid);
		var o : Dynamic = v == null || v == "" ? null : try haxe.Json.parse(v) catch( e : Dynamic ) null;
		var box : GiftBox = { next : 1, l : [] };
		if( o == null ) return box;
		var next : Dynamic = o.next;
		if( Std.isOfType(next, Int) && next > 0 ) box.next = next;
		var l : Array<Dynamic> = Std.isOfType(o.l, Array) ? o.l : [];
		for( g in l ) {
			if( g == null || !Std.isOfType(g.id, Int) ) continue;
			var a : Array<Dynamic> = Std.isOfType(g.items, Array) ? g.items : [];
			var items = [for( i in 0...Msg.GIFT_SLOTS ) slot(i < a.length ? a[i] : null)];
			box.l.push({ id : g.id, from : Std.string(g.from), name : g.name == null ? "?" : Std.string(g.name), t : Std.isOfType(g.t, Float) ? g.t : 0., items : items });
			if( g.id >= box.next ) box.next = g.id + 1;
		}
		return box;
	}

	static function slot( s : Dynamic ) : Null<{ k : Int, n : Int }> {
		if( s == null || !Std.isOfType(s.k, Int) || !Std.isOfType(s.n, Int) ) return null;
		var k : Int = s.k, n : Int = s.n;
		return k <= 0 || k >= Block.all.length || n <= 0 ? null : { k : k, n : n };
	}

	/** SGifts: lo que espera al jugador, con el pseudo de ahora de quien lo manda */
	public function netList( uid : String ) : Array<NetGift> {
		return [for( g in load(uid).l ) {
			var name = db.displayOf(g.from);
			{ id : g.id, from : SafeText.cut(name != null ? name : g.name, Msg.NAME_MAX + 8), t : g.t, items : g.items };
		}];
	}

	public function sendList( s : Session ) {
		if( s.uid != null ) s.send(SGifts(netList(s.uid)));
	}

	/** para el registro: "64 BRock, 3 BIron" */
	static function describe( items : Array<Null<{ k : Int, n : Int }>> ) : String {
		return [for( x in items ) if( x != null ) x.n + " " + Std.string(Block.all[x.k].k)].join(", ");
	}

	/**
	 * Guarda en una transaccion la partida de s (su inventario ya cambiado) y los regalos de uid; false si la base no puede (se
	 * deshace y quien llama deja el inventario como estaba)
	 */
	function write( s : Session, uid : String, box : GiftBox ) : Bool {
		try {
			db.begin();
			db.setRecord(s.uid, haxe.Json.stringify(s.record));
			db.setMeta(KEY + uid, haxe.Json.stringify(box));
			db.commit();
			return true;
		} catch( e : Dynamic ) {
			db.rollback();
			server.files.log("cannot save a gift (" + e + ")");
			return false;
		}
	}

	static function copySlots( t : Array<Null<{ k : Int, n : Int }>> ) return [for( x in t ) x == null || x.n <= 0 ? null : { k : x.k, n : x.n }];

	/**
	 * CGiftSend: s (en supervivencia) manda las casillas gift al jugador uid; inv es su inventario sin ellas. Vale si los totales de
	 * gift + inv son los del inventario que tiene (como el Stockage: nada se crea), con pilas que existen y sin pasar de su maximo, sin
	 * cargas y con algo dentro, a un jugador conectado y fuera del tutorial. Contesta siempre con su inventario (SInventory) y un
	 * aviso; al destinatario le llega la lista (SGifts)
	 */
	public function send( s : Session, uid : String, gift : Array<Null<{ k : Int, n : Int }>>, inv : Array<Null<{ k : Int, n : Int }>> ) {
		var info = s.record;
		if( info == null || info.inv == null ) return;
		if( !canSend(s) ) {
			s.send(SNotice("mp.admin.adminonly", []));
			return;
		}
		function refuse( key : String, ?args : Array<String> ) {
			s.send(SNotice(key, args == null ? [] : args));
			server.worlds.items.sendInv(s);
		}
		// en el hangar el inventario se juega aparte (lo mira CSaveShip al salir)
		if( s.clientPlace == WHangar ) {
			refuse("gift.refused");
			return;
		}
		// en creativo el inventario se llena con lo que se quiera (CCreative): nada sale de alli, tampoco cuando los jugadores puedan
		// mandar (ALL_PLAYERS)
		if( s.creative ) {
			refuse("gift.creative");
			return;
		}
		if( uid == s.uid ) {
			refuse("gift.self");
			return;
		}
		var name = db.displayOf(uid);
		if( name == null ) {
			refuse("gift.nobody");
			return;
		}
		// solo a un jugador conectado que ya tiene partida y ha acabado el tutorial
		var to = Lambda.find(server.playing(), o -> o.uid == uid);
		if( to == null ) {
			refuse("gift.offline", [name]);
			return;
		}
		if( to.record == null || to.record.tuto != null ) {
			refuse("gift.tuto", [name]);
			return;
		}
		var cur = info.inv;
		if( !Lambda.exists(gift, g -> g != null && g.n > 0) ) {
			refuse("gift.empty");
			return;
		}
		var ok = gift.length == Msg.GIFT_SLOTS && inv.length == cur.t.length && ServerItems.validSlots(gift, cur.maxWeight)
			&& ServerItems.validSlots(inv, cur.maxWeight, cur.t) && !Lambda.exists(gift, g -> g != null && Block.all[g.k].charge != null);
		if( ok ) ok = ServerItems.sameTotals(ServerItems.totals(cur.t, null), ServerItems.totals(gift, null, ServerItems.totals(inv, null)));
		if( !ok ) {
			server.files.log("gift refused from " + s.display + ": does not add up");
			refuse("gift.refused");
			return;
		}
		var box = load(uid);
		if( box.l.length >= Msg.GIFTS_MAX ) {
			refuse("gift.toomany", [name]);
			return;
		}
		var before = copySlots(cur.t);
		for( i in 0...cur.t.length ) cur.t[i] = inv[i] == null ? null : { k : inv[i].k, n : inv[i].n };
		var g : StoredGift = { id : box.next++, from : s.uid, name : s.display, t : Sys.time(), items : copySlots(gift) };
		box.l.push(g);
		if( !write(s, uid, box) ) {
			for( i in 0...cur.t.length ) cur.t[i] = before[i];
			refuse("gift.error");
			return;
		}
		server.worlds.markRecord(s);
		server.worlds.items.sendInv(s);
		s.send(SNotice("gift.sent", [name]));
		server.files.log(s.display + " sends a gift to " + name + " (" + uid + "): " + describe(g.items));
		sendList(to);
	}

	/** quien manda lo que vuelve de las cantinas de la nave perdidas (recoverShipChests): la ESCorp, no un jugador */
	public static inline var ESCORP = "escorp";

	/**
	 * Al entrar: lo que se quedo en una cantina de la nave que ya no esta en ella vuelve al jugador como regalo de la ESCorp, que
	 * le espera en el Stockage (Recevoir le cadeau). Pasaba antes de ShipChests: el hangar abria una copia de las cantinas de la
	 * nave tomada al entrar en el servidor, y quitar alli una que la copia creia vacia dejaba sin cantina lo guardado a bordo
	 * despues (sin verse ya en ningun sitio). Una cantina, un regalo (4 casillas, Msg.GIFT_SLOTS); con la lista llena
	 * (GIFTS_MAX) lo que no cabe se queda como estaba hasta la siguiente vez. La partida y los regalos se guardan juntos (write):
	 * nada se pierde ni sale dos veces.
	 */
	public function recoverShipChests( s : Session ) {
		var info = s.record;
		if( info == null || info.chests == null || s.uid == null ) return;
		var plan = try ShipData.load(ShipData.current(info)) catch( e : Dynamic ) null;
		if( plan == null ) return;
		// primero con el plano (sin generar la nave); las que no estan en el pueden estar en una zona del sintetizador (sus cambios,
		// shipEdits): se mira en la nave de a bordo
		var inPlan = ShipChests.containers(plan);
		if( ShipChests.lost(info.chests, k -> inPlan.exists(k)).length == 0 ) return;
		var w = server.worlds.shipOf(s).world;
		var aboard = k -> inPlan.exists(k) || ShipChests.inWorld(w, k);
		// las vacias sin su bloque no guardan nada: fuera (se guarda con lo siguiente que cambie)
		ShipChests.prune(info.chests, aboard);
		var lost = ShipChests.lost(info.chests, aboard);
		if( lost.length == 0 ) return;
		var box = load(s.uid);
		var moved = [];
		for( c in lost ) {
			var stacks = [for( x in c.t ) if( x != null && x.n > 0 && x.k > 0 && x.k < Block.all.length ) { k : x.k, n : x.n }];
			if( box.l.length + Math.ceil(stacks.length / Msg.GIFT_SLOTS) > Msg.GIFTS_MAX ) break;
			var i = 0;
			while( i < stacks.length ) {
				var items = [for( j in 0...Msg.GIFT_SLOTS ) i + j < stacks.length ? stacks[i + j] : null];
				box.l.push({ id : box.next++, from : ESCORP, name : "ESCorp", t : Sys.time(), items : items });
				i += Msg.GIFT_SLOTS;
			}
			moved.push(c);
		}
		if( moved.length == 0 ) return;
		for( c in moved ) info.chests.remove(c);
		if( !write(s, s.uid, box) ) {
			for( c in moved ) info.chests.push(c);
			return;
		}
		for( c in moved ) server.files.log(s.display + " gets back as a gift the ship canteen " + c.key + " left without its block: " + describe(c.t));
	}

	/**
	 * CGiftClaim: el regalo id pasa entero al inventario de s, o nada si no cabe todo (aviso "gift.full"; el regalo sigue
	 * esperando). Despues, su inventario y su lista
	 */
	public function claim( s : Session, id : Int ) {
		var info = s.record;
		if( info == null || info.inv == null ) return;
		var box = load(s.uid);
		var g = Lambda.find(box.l, x -> x.id == id);
		if( g == null || s.clientPlace == WHangar ) {
			sendList(s);
			return;
		}
		// todo o nada: primero en una copia del inventario
		var test = new Inv(Inv.copy(info.inv));
		for( x in g.items )
			if( x != null && test.addBlocks(Block.all[x.k], x.n) != x.n ) {
				s.send(SNotice("gift.full", []));
				return;
			}
		var before = copySlots(info.inv.t);
		var inv = new Inv(info.inv);
		for( x in g.items ) if( x != null ) inv.addBlocks(Block.all[x.k], x.n);
		box.l.remove(g);
		if( !write(s, s.uid, box) ) {
			for( i in 0...info.inv.t.length ) info.inv.t[i] = before[i];
			s.send(SNotice("gift.error", []));
			server.worlds.items.sendInv(s);
			return;
		}
		server.worlds.markRecord(s);
		server.worlds.items.sendInv(s);
		sendList(s);
		var from = db.displayOf(g.from);
		s.send(SNotice("gift.got", [from != null ? from : g.name]));
		server.files.log(s.display + " receives the gift of " + g.name + ": " + describe(g.items));
	}
}
