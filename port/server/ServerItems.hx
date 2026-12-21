import Common;
import Msg;
import Protocol;
import GameServer.Session;
import DeathDrops;

/** Un bloque suelto del servidor (Drops.Drop sin el dibujo): la misma fisica (Dummy.updatePos) */
class ServerDrop {
	public var id : Int;
	public var x : Float;
	public var y : Float;
	public var z : Float;
	public var vx = 0.;
	public var vy = 0.;
	public var vz = 0.;
	public var b : Block;
	public var n = 1;
	/** vida restante en unidades de 30 tmod (180 al soltarlo); un contenedor no caduca */
	public var time = 180.;
	public var active = true;
	public var delay = 0.;
	/** contenedor del equipo dejado al morir (DeathDrops): lo que lleva */
	public var loot : DeathDrops.DeathDropInfo;
	public var rested = false;
	public function new() {}
}

/** Lo que hay suelto y guardado en un planeta cargado: sueltos, cantinas (y quien tiene abierta cada una) y bombas en espera */
class PlanetItems {
	public var drops = new Map<Int, ServerDrop>();
	public var chests = new Map<String, BlockInventory>();
	public var chestVer = new Map<String, Int>();
	public var leases = new Map<String, Session>();
	/** cuando se abrio cada cantina abierta, o se movio algo en ella por ultima vez (MonoClock.now) */
	public var leaseAt = new Map<String, Float>();
	public var dirtyChests = new Map<String, Bool>();
	public var dirtyLoot = new Map<Int, Bool>();
	public var bombs = new Array<{ x : Int, y : Int, z : Int }>();
	/** panneaux en bois (ServerSigns): "x,y,z" -> sus lineas, los cambiados por guardar y los recien puestos que esperan su texto (de quien) */
	public var signs = new Map<String, Array<String>>();
	public var dirtySigns = new Map<String, Bool>();
	public var signWait = new Map<String, Session>();
	public var nextId = 1;
	public function new() {}
}

/**
 * Los objetos del multijugador (anadido del port): el servidor es el unico que crea, mueve y destruye objetos, asi no hay forma de
 * duplicarlos. Lleva el inventario de cada jugador (SInventory, con ack: la ultima peticion suya hecha), los sueltos de cada
 * planeta (los crea al romper, al tirar o al morir, con su propio azar; recoger es atomico: lo coge uno y solo uno), las cantinas
 * (una persona a la vez, contenido con version; un movimiento solo vale si no se crea ni se pierde nada) y los bloques que se
 * activan (puertas, bomba). Todo cambia en memoria y se guarda en la misma transaccion que el terreno (ServerWorlds.commit).
 */
class ServerItems {

	var worlds : ServerWorlds;
	var server : GameServer;
	var db : ServerDb;
	/** distancia maxima para recoger (bloques; en el juego 0.4 tras acercarse desde 1.5) */
	static inline var PICK_REACH = 2.5;
	/** el fundido de la vuelta a la nave (GameView.returnToShip), en las unidades de Drops (1/32 s) */
	static inline var DEATH_DELAY = 100.;
	static inline var USE_REACH = 10.;
	/**
	 * una cantina abierta deja de ser de quien la abrio si se aparta (el juego cierra la ventana a 0.5 de donde la abrio, Chest.far:
	 * esto es USE_REACH con margen) o si otro la pide tras LEASE_IDLE s sin mover nada en ella. Antes era suya sin limite
	 */
	static inline var LEASE_REACH = USE_REACH + 2;
	/** segundos; variable para las pruebas */
	public static var LEASE_IDLE = 120.;
	/**
	 * segundos de un minuto de la regla del chat ChatRules.DEATH_GAP (minutos entre dos muertes contadas de un mismo jugador: died).
	 * Variable para las pruebas
	 */
	public static var GAP_MINUTE = 60.;
	/** cuando se conto la ultima muerte de cada jugador (uid: volver a entrar no lo cambia), MonoClock.now */
	var deathNoticed = new Map<String, Float>();

	public function new( worlds : ServerWorlds, server : GameServer, db : ServerDb ) {
		this.worlds = worlds;
		this.server = server;
		this.db = db;
	}

	// ---------------------------------------------------------------- inventario

	public static function netInv( i : InventoryInfos ) : NetInv {
		return { t : [for( s in i.t ) s == null || s.n <= 0 ? null : { k : s.k, n : s.n }], charges : [for( c in i.charges ) if( c.n > 0 ) { c : c.c, n : c.n }] };
	}

	/** el inventario de s, que acaba de cambiar (o de volver a ser el del servidor): todo cambio pasa por aqui */
	public function sendInv( s : Session ) {
		if( s.record == null || s.record.inv == null ) return;
		// Base de datos ESCorp: lo que hay en el queda recuperado (en el juego, en cada cambio del inventario)
		worlds.kub.inventory(s);
		s.send(SInventory(s.ack, netInv(s.record.inv)));
	}

	inline function inv( s : Session ) return new Inv(s.record.inv);

	/** solo pruebas del anfitrion (Dev: mp give), nunca desde la red: n bloques (o cargas) en el inventario del jugador */
	public function devGive( s : Session, b : Block, n : Int ) {
		if( s.record == null || s.record.inv == null ) return;
		var i = inv(s);
		if( b.charge != null ) i.addCharge(b.charge, n) else i.addBlocks(b, n);
		worlds.markRecord(s);
		sendInv(s);
	}

	/**
	 * CPlace: el bloque sale de la casilla slot (1 = la primera tras el excavador); false si no lo tiene. Una variante (la puerta
	 * blindada en Y, los giros de un tableau) sale de su bloque principal, el que tienen los inventarios (placesFrom)
	 */
	public function consumeForPlace( s : Session, slot : Int, gi : Int ) : Bool {
		if( s.creative ) return true;
		var t = s.record.inv.t;
		var st = slot >= 1 && slot <= t.length ? t[slot - 1] : null;
		if( st == null || st.n <= 0 || !placesFrom(st.k, gi) ) return false;
		st.n--;
		if( st.n == 0 ) t[slot - 1] = null;
		worlds.markRecord(s);
		return true;
	}

	/**
	 * el bloque gi se pone desde una casilla con el bloque k: el mismo, o una variante suya (Block.getMain) como las que pone el
	 * cliente (GameView.placedBlock: getFlip, onWall). Romper la variante suelta lo mismo que romper k (getDrop): no crea nada
	 */
	static function placesFrom( k : Int, gi : Int ) : Bool {
		return gi == k || (gi > 0 && gi < Block.all.length && Block.all[gi].getMain().index == k);
	}

	/**
	 * CBreak: las reglas del laser (GameView.mine) con el inventario del servidor; false = no se rompe. Lo que no se rompe nunca
	 * (requiredPower <= 0, la roca madre; tampoco en creativo) no se rompe. Si no, se gasta la primera carga de matter.quickBreaks
	 * que tenga, la misma que el juego ya ha gastado en su copia (CCharge ya no gasta nada: seria dos veces), y lo que pide una
	 * carga (PRequireCharge) sin ella no se rompe. En creativo, sin cargas
	 */
	public function mineCharge( s : Session, b : Block ) : Bool {
		var m = b; // la dureza y la carga salen de la familia del propio bloque (Block.resolveMining), no de su matter
		var req = b.requiredPower != null ? b.requiredPower : m.requiredPower;
		if( req == null ) req = 1;
		if( req <= 0 ) return false;
		if( s.creative ) return true;
		if( m.quickBreaks != null ) {
			var i = inv(s);
			for( c in m.quickBreaks )
				if( i.hasCharge(c.c) ) {
					i.useCharge(c.c);
					worlds.markRecord(s);
					return true;
				}
		}
		return !m.hasProp(PRequireCharge);
	}

	/** totales por bloque (y por carga, con clave negativa) de un inventario: lo que no puede cambiar al ordenarlo */
	public static function totals( t : Array<Null<{ k : Int, n : Int }>>, charges : Array<{ c : Int, n : Int }>, ?into : Map<Int, Int> ) : Map<Int, Int> {
		var m = into == null ? new Map<Int, Int>() : into;
		for( s in t ) if( s != null && s.n > 0 ) m.set(s.k, (m.exists(s.k) ? m.get(s.k) : 0) + s.n);
		if( charges != null ) for( c in charges ) if( c.n > 0 ) m.set(-1 - c.c, (m.exists(-1 - c.c) ? m.get(-1 - c.c) : 0) + c.n);
		return m;
	}

	public static function sameTotals( a : Map<Int, Int>, b : Map<Int, Int> ) : Bool {
		for( k => v in a ) if( b.get(k) != v ) return false;
		for( k => v in b ) if( a.get(k) != v ) return false;
		return true;
	}

	/**
	 * cada casilla con un bloque que existe y sin pasar de su maximo. Con before (las casillas de antes): una pila que ya pasaba
	 * del maximo en esa casilla (una partida creativa o de antes traida al servidor) puede quedarse o bajar, no crecer; si no,
	 * todo lo que tocara ese inventario se rechazaria por una pila que nadie ha movido.
	 */
	public static function validSlots( t : Array<Null<{ k : Int, n : Int }>>, maxWeight : Int, ?before : Array<Null<{ k : Int, n : Int }>> ) : Bool {
		for( i in 0...t.length ) {
			var s = t[i];
			if( s == null ) continue;
			if( s.k <= 0 || s.k >= Block.all.length || s.n <= 0 ) return false;
			if( s.n > Block.all[s.k].getMax(maxWeight) ) {
				var b = before == null || i >= before.length ? null : before[i];
				if( b == null || b.k != s.k || s.n > b.n ) return false;
			}
		}
		return true;
	}

	/**
	 * cargas que manda el cliente con una entrada por tipo y sin contadores a 0, como las lleva el juego; null si alguna no vale
	 * (tipo que no existe, cantidad negativa). Con varias del mismo tipo, chargesFit miraba cada una sola (5 x 2 rosas en un
	 * stockage de 2) y Inventory.addCharge llena la primera que encuentra: una a 0 delante recibia otras 10 rosas por encima del maximo
	 */
	public static function normCharges( cs : Array<{ c : Int, n : Int }> ) : Array<{ c : Int, n : Int }> {
		var out : Array<{ c : Int, n : Int }> = [];
		var kinds = Type.getEnumConstructs(ChargeKind).length;
		for( c in cs ) {
			if( c.c < 0 || c.c >= kinds || c.n < 0 ) return null;
			if( c.n == 0 ) continue;
			var e = Lambda.find(out, o -> o.c == c.c);
			if( e != null ) e.n += c.n else out.push({ c : c.c, n : c.n });
		}
		return out;
	}

	/**
	 * cargas propuestas (normCharges: una entrada por tipo): cada tipo en su contador hasta max (-1: sin limite). Como las pilas
	 * de validSlots, un contador que ya pasaba del maximo (30 rosas de una partida creativa, con 20 de maximo) puede quedarse o
	 * bajar, no subir.
	 */
	public static function chargesFit( cs : Array<{ c : Int, n : Int }>, before : Array<{ c : Int, n : Int }>, max : Array<Int> ) : Bool {
		for( c in cs ) {
			if( c.c < 0 || c.c >= max.length || c.n < 0 ) return false;
			if( max[c.c] >= 0 && c.n > max[c.c] ) {
				var had = 0;
				if( before != null ) for( b in before ) if( b.c == c.c ) had += b.n;
				if( c.n > had ) return false;
			}
		}
		return true;
	}

	// ---------------------------------------------------------------- sueltos

	function lootOf( d : ServerDrop ) : NetLoot {
		// el retraso acaba por debajo de 0 (tick le resta pasos enteros) y el cliente no acepta uno negativo (Msg.readLoot): el
		// contenedor del equipo, ya caido, cerraba la conexion del que llegaba al planeta o lo pedia sin poder llevarselo entero
		var delay = d.delay > 0 ? d.delay : 0.;
		return { id : d.id, x : d.x, y : d.y, z : d.z, vx : d.vx, vy : d.vy, vz : d.vz, gi : d.b.index, n : d.n, delay : delay, container : d.loot != null };
	}

	/**
	 * un suelto nuevo en el planeta (vx, vy null: la deriva al azar de lo que se suelta, Drop.new). Siempre dentro (anadido del
	 * port): x e y en 0..size, z de la roca madre a la nave. Lejos, mirar sus celdas leia fuera del mundo (WorldData.wrapCoord) y
	 * mas alla de 100000 ningun cliente del planeta podia leer el SAddLoot; un contenedor (loot) guarda ese sitio
	 */
	public function spawn( inst : PlanetInstance, x : Float, y : Float, z : Float, b : Block, n = 1, ?vx : Float, ?vy : Float, ?loot : DeathDrops.DeathDropInfo, delay = 0. ) : ServerDrop {
		var it = inst.items, w = inst.world;
		var d = new ServerDrop();
		d.id = it.nextId++;
		d.x = w.wrapCoord(x);
		d.y = w.wrapCoord(y);
		d.z = Math.isFinite(z) ? Math.max(0, Math.min(z, WorldData.SHIP_Z)) : WorldData.HEIGHT;
		d.b = b;
		d.n = n;
		d.vx = vx != null ? vx : (GameRng.int(2) * 2 - 1) * GameRng.float() * 0.04;
		d.vy = vy != null ? vy : (GameRng.int(2) * 2 - 1) * GameRng.float() * 0.04;
		if( vx != null ) d.active = false;
		d.loot = loot;
		d.delay = delay;
		if( loot != null ) {
			d.time = Math.POSITIVE_INFINITY;
			d.vx = d.vy = 0;
			loot.id = d.id;
			loot.x = d.x;
			loot.y = d.y;
			loot.z = d.z;
			it.dirtyLoot.set(d.id, true);
		}
		it.drops.set(d.id, d);
		for( p in inst.players ) p.send(SAddLoot(lootOf(d)));
		return d;
	}

	function removeDrop( inst : PlanetInstance, d : ServerDrop ) {
		inst.items.drops.remove(d.id);
		if( d.loot != null ) inst.items.dirtyLoot.set(d.id, true);
		for( p in inst.players ) p.send(SDeleteLoot(d.id));
	}

	/** lo que suelta un bloque roto (Game.blockBreak), y lo que tenia si era una cantina */
	public function onBreak( inst : PlanetInstance, x : Int, y : Int, z : Int, b : Block, creative : Bool ) {
		if( b.hasProp(PContainer) ) spillChest(inst, x, y, z);
		if( b.sign >= 0 ) worlds.signs.removed(inst, x, y, z);
		var get = b.getDrop();
		if( get == null || creative ) return;
		var chance = b.getMain().getDropChance();
		for( i in 0...get.count )
			if( GameRng.int(100) < chance ) spawn(inst, x + 0.5, y + 0.5, z + 0.5, get.b);
	}

	/** fisica de los sueltos (Drops.update sin el jugador ni el dibujo); dt en segundos */
	public function tick( inst : PlanetInstance, dt : Float ) {
		var w = inst.world;
		var tm = dt * 32;
		for( d in [for( d in inst.items.drops ) d] ) {
			if( d.loot == null ) {
				d.time -= tm / 30;
				if( d.time <= 0 ) {
					removeDrop(inst, d);
					continue;
				}
			}
			if( d.delay > 0 ) {
				d.delay -= tm;
				continue;
			}
			var ox = d.x, oy = d.y, oz = d.z;
			if( !w.collidePoint(d.x, d.y, d.z - 0.01) ) d.vz -= 0.01 * tm;
			else {
				d.active = true;
				if( d.vz < 0 ) d.vz *= Math.pow(0.3, tm);
				var r = 0;
				while( r < 20 && (w.collidePoint(d.x, d.y, d.z) || w.collidePoint(d.x, d.y, d.z + 0.3)) ) {
					d.z += 0.01 * tm;
					r++;
				}
			}
			d.x += d.vx * tm;
			d.y += d.vy * tm;
			if( w.collidePoint(d.x, d.y, d.z) ) {
				d.x -= d.vx * tm;
				d.y -= d.vy * tm;
				d.vx *= -0.6;
				d.vy *= -0.6;
			}
			d.z += d.vz * tm;
			var p = Math.pow(0.93, tm);
			d.vx *= p;
			d.vy *= p;
			d.vz *= p;
			if( d.x < 0 ) d.x += w.size else if( d.x >= w.size ) d.x -= w.size;
			if( d.y < 0 ) d.y += w.size else if( d.y >= w.size ) d.y -= w.size;
			if( d.z < -50 ) {
				removeDrop(inst, d);
				continue;
			}
			var moved = Math.abs(d.x - ox) + Math.abs(d.y - oy) + Math.abs(d.z - oz) > 0.001;
			if( !moved && !d.rested ) {
				d.rested = true;
				for( pl in inst.players ) pl.send(SLootRest(d.id, d.x, d.y, d.z));
				if( d.loot != null ) {
					d.loot.x = d.x;
					d.loot.y = d.y;
					d.loot.z = d.z;
					inst.items.dirtyLoot.set(d.id, true);
				}
			} else if( moved ) d.rested = false;
		}
		// bombas alcanzadas por una explosion o por la lava: una por paso (Process.onActivateLate)
		var b = inst.items.bombs.shift();
		if( b != null && inst.world.block(b.x, b.y, b.z) != null && inst.world.block(b.x, b.y, b.z).k == BArtiBomb ) explode(inst, b.x, b.y, b.z);
		else if( b != null && inst.world.block(b.x, b.y, b.z) == null ) explode(inst, b.x, b.y, b.z);
	}

	/** al entrar en el planeta: los sueltos que hay */
	public function sendLoots( s : Session, inst : PlanetInstance ) {
		for( d in inst.items.drops ) s.send(SAddLoot(lootOf(d)));
	}

	function dist2( inst : PlanetInstance, p : NetState, x : Float, y : Float, z : Float ) : Float {
		var size = inst.world.size;
		inline function d( a : Float, b : Float ) {
			var v = Math.abs(a - b) % size;
			return v > size * 0.5 ? size - v : v;
		}
		var dx = d(p.x, x), dy = d(p.y, y), dz = p.z + 0.9 - z;
		return dx * dx + dy * dy + dz * dz;
	}

	function pick( s : Session, id : Int ) {
		var inst = s.instance;
		if( inst == null ) return;
		var d = inst.items.drops.get(id);
		if( d == null ) return;
		var ok = !worlds.cometOver(s) && s.rights & RPickup != 0 && s.pos != null && d.delay <= 0 && dist2(inst, s.pos, d.x, d.y, d.z) <= PICK_REACH * PICK_REACH;
		var got = false;
		if( ok ) {
			var i = inv(s);
			if( d.loot != null ) {
				got = DeathDrops.take(i, d.loot);
				if( DeathDrops.isEmpty(d.loot) ) removeDrop(inst, d);
				else if( got ) inst.items.dirtyLoot.set(d.id, true);
			} else if( d.n <= 1 ) {
				got = i.addBlock(d.b) >= 0;
				if( got ) removeDrop(inst, d);
			} else {
				var c = d.b.charge != null ? i.addCharge(d.b.charge, d.n) : i.addBlocks(d.b, d.n);
				got = c > 0;
				d.n -= c;
				if( d.n <= 0 ) removeDrop(inst, d) else if( got ) for( p in inst.players ) p.send(SLootCount(d.id, d.n));
			}
		}
		if( got ) worlds.markRecord(s);
		// no lo ha cogido (otro fue antes, no cabe, demasiado lejos), o era un contenedor y queda algo dentro (no todo cabia): el
		// suelto vuelve a verse en su juego (lo escondio al pedirlo, NetGame.addLoot). Sin esto el contenedor a medias se quedaba
		// escondido para el hasta cambiar de planeta; los demas lo siguen viendo y lo que lleva no lo saben
		if( (!got || d.loot != null) && inst.items.drops.exists(id) ) s.send(SAddLoot(lootOf(d)));
	}

	function throwSlot( s : Session, slot : Int, n : Int ) {
		var t = s.record.inv.t;
		var st = slot >= 1 && slot <= t.length ? t[slot - 1] : null;
		if( st == null || n <= 0 || n > st.n ) return;
		var inst = s.instance, p = s.pos;
		// sin sitio donde caer (en el espacio, sin posicion): no se tira nada (un juego normal no lo pide; asi nada se pierde)
		if( !s.creative && (p == null || (p.z < WorldData.SHIP_Z && inst == null)) ) return;
		// en el planeta, solo quien puede recoger (RPickup, como pick): un visitante, que solo mira, lo dejaba alli para el
		// propietario; acabado el tiempo de una cometa, tampoco. A bordo (su nave) y en creativo (solo vacia la casilla), siempre
		if( !s.creative && p.z < WorldData.SHIP_Z && (s.rights & RPickup == 0 || worlds.cometOver(s)) ) return;
		var b = Block.all[st.k];
		st.n -= n;
		if( st.n <= 0 ) t[slot - 1] = null;
		worlds.markRecord(s);
		// en creativo tirar solo vacia la casilla (GameView.throwStack)
		if( !s.creative && p != null && p.z >= WorldData.SHIP_Z ) {
			// a bordo: en su nave (ServerShip)
			worlds.shipOf(s).throwBlocks(b, n);
			return;
		}
		if( s.creative || inst == null || p == null ) return;
		var d = spawn(inst, p.x + Math.cos(p.yaw), p.y + Math.sin(p.yaw), p.z + 1.2, b, n, Math.cos(p.yaw) * 0.3, Math.sin(p.yaw) * 0.3);
		d.active = false;
	}

	function layout( s : Session, ni : NetInv ) {
		var cur = s.record.inv;
		if( ni.t.length != cur.t.length ) return;
		if( !validSlots(ni.t, cur.maxWeight, cur.t) ) return;
		var a = totals(cur.t, cur.charges), b = totals(ni.t, cur.charges);
		if( !sameTotals(a, b) ) {
			server.files.log("inventory refused from " + s.display + ": does not add up");
			return;
		}
		for( i in 0...cur.t.length ) cur.t[i] = ni.t[i] == null ? null : { k : ni.t[i].k, n : ni.t[i].n };
		worlds.markRecord(s);
	}

	/**
	 * Muerte o Mayus+K: la regla del juego (DeathDrops.fate) con la partida de verdad. A bordo de la nave, exento (creativo, la
	 * opcion del servidor apagada, visitante), en el tutorial o sin nada encima: nada. Con una mejora de la ESCorp que lo guarde
	 * (sauvegarde d'equipement de las cometas o de su planeta principal, bouee, que se gasta): se queda con todo. Si no, todo el
	 * equipo a un contenedor donde esta (DeathDrops.leave). Despues, su inventario y sus mejoras (SPatch "escorp") tal como quedan
	 */
	/** el anti-triche le mata (el juego no lo hacia): lo de morir, como si lo dijera el (CDeath, CDied) */
	public function forceDeath( s : Session, cause : DeathCause ) {
		death(s, false);
		died(s, cause);
		// vuelve a su nave con la vida llena (GameView.returnToShip), y su partida ya le tiene alli
		worlds.life.full(s);
		worlds.backAboard(s);
	}

	function death( s : Session, manual : Bool ) {
		var inst = s.instance, p = s.pos;
		var info = s.record;
		if( inst == null || p == null || info == null || info.inv == null ) return;
		var spot : DeathDrops.GearSpot = {
			aboard : p.z >= WorldData.SHIP_Z,
			exempt : s.creative || !server.files.options.deathDrop || s.rights & RVisitor != 0,
			// su planeta principal es de su galaxia: en el de otro jugador con el mismo numero no vale
			planet : inst.row.galaxy == s.uid ? inst.row.pid : null,
			// el principal de otro jugador con su sauvegarde encendida
			shared : inst.row.galaxy != s.uid && worlds.sharedKeep(inst.row),
		};
		var fate = DeathDrops.decide(info, info.inv, spot);
		if( fate != GNothing ) {
			if( fate != GDropped ) {
				worlds.markRecord(s);
				server.files.log(s.display + (manual ? " goes back to the ship" : " dies") + " and keeps their gear ("
					+ (fate == GKeptComet ? "comet backup" : fate == GKeptMain ? "main planet backup"
					: fate == GKeptShared ? "main planet backup of " + db.displayOf(inst.row.owner) : "life buoy, " + EscorpUpgrades.buoys(info) + " left") + ")");
			} else dropAll(s, inst, p, manual);
		}
		sendInv(s);
		s.send(SPatch("escorp", haxe.Json.stringify(EscorpUpgrades.state(info))));
	}

	/**
	 * Anadido del port: s ha muerto de cause (GameView.die). Todos los jugadores (el tambien, para su chat) lo saben con una de
	 * las frases de los demas, la misma para todos (SNotice "death.<causa>.otherN" con su pseudo). Con las reglas del chat del
	 * servidor (ChatRules): nada si los avisos de muerte estan quitados, y una muerte por jugador cada DEATH_GAP minutos como mucho:
	 * las de en medio no se cuentan a nadie (la muerte es la misma). Va tambien al ritmo del chat (chatRate): si se pasa, no se dice
	 * nada. En creativo no se muere
	 */
	function died( s : Session, cause : DeathCause ) {
		if( s.creative || server.chatLog.rule(ChatRules.DEATHS) == 0 ) return;
		var now = MonoClock.now(), last = deathNoticed.get(s.uid);
		if( last != null && now - last < server.chatLog.rule(ChatRules.DEATH_GAP) * GAP_MINUTE ) return;
		if( !s.chatRate.take() ) return;
		deathNoticed.set(s.uid, now);
		var key = cause.key(true, Std.random(DeathCause.LINES));
		server.files.log(s.display + " dies (" + cause.name() + ")");
		for( o in server.playing() ) o.send(SNotice(key, [s.display]));
	}

	/** todo el equipo de s a un contenedor donde esta (death) */
	function dropAll( s : Session, inst : PlanetInstance, p : NetState, manual : Bool ) {
		var info = s.record;
		var i = info.inv;
		var t = [for( st in i.t ) st == null || st.n <= 0 ? null : { k : st.k, n : st.n }];
		var charges = [for( c in i.charges ) if( c.n > 0 ) { c : c.c, n : c.n }];
		if( charges.length == 0 && !Lambda.exists(t, st -> st != null) ) return;
		var d : DeathDrops.DeathDropInfo = { id : 0, key : "p", x : p.x, y : p.y, z : p.z + 0.5, t : t, charges : charges };
		for( k in 0...i.t.length ) i.t[k] = null;
		i.charges.splice(0, i.charges.length);
		worlds.markRecord(s);
		// como en solo, sale al acabar el fundido de la vuelta a la nave (si no, el que se va lo recogeria al momento)
		spawn(inst, p.x, p.y, p.z + 0.5, DeathDrops.block(), 1, 0, 0, d, DEATH_DELAY);
		server.files.log(s.display + (manual ? " goes back to the ship" : " dies") + " and leaves their gear in " + inst.key);
	}

	function creativeSet( s : Session, slot : Int, gi : Int, n : Int ) {
		if( !s.creative ) return;
		var t = s.record.inv.t;
		if( slot < 1 || slot > t.length || gi >= Block.all.length ) return;
		t[slot - 1] = gi == 0 || n <= 0 ? null : { k : gi, n : Std.int(Math.min(n, Block.all[gi].getMax(s.record.inv.maxWeight))) };
		worlds.markRecord(s);
	}

	// ---------------------------------------------------------------- cantinas

	static inline function chestKey( x : Int, y : Int, z : Int ) return x + "," + y + "," + z;

	/**
	 * celda del planeta que manda el cliente para una cantina o lo que se activa: dentro del mundo. block da la vuelta una vez (x +
	 * size es la misma celda) pero la clave seria otra: una cantina aparte, que no se vacia al romperla y que nadie mas tiene abierta
	 */
	static inline function inWorld( inst : PlanetInstance, x : Int, y : Int ) return x >= 0 && y >= 0 && x < inst.world.size && y < inst.world.size;

	/** slots de una cantina (BFContainer del bloque) */
	public static function chestSlots( b : Block ) : Int {
		for( f in b.flags ) switch( f ) { case BFContainer(n): return n; default: }
		return 4;
	}

	function chestOf( inst : PlanetInstance, x : Int, y : Int, z : Int, b : Block ) : BlockInventory {
		var k = chestKey(x, y, z);
		var c = inst.items.chests.get(k);
		if( c == null ) {
			c = [for( _ in 0...chestSlots(b) ) null];
			inst.items.chests.set(k, c);
		}
		return c;
	}

	function spillChest( inst : PlanetInstance, x : Int, y : Int, z : Int ) {
		var k = chestKey(x, y, z);
		var c = inst.items.chests.get(k);
		if( c == null ) return;
		inst.items.chests.remove(k);
		inst.items.dirtyChests.set(k, true);
		var l = inst.items.leases.get(k);
		if( l != null ) {
			inst.items.leases.remove(k);
			inst.items.leaseAt.remove(k);
			l.chest = null;
			l.send(SChest(x, y, z, -1, [], ""));
		}
		for( s in c ) if( s != null ) spawn(inst, x + 0.5, y + 0.5, z + 0.5, Block.all[s.k], s.n);
	}

	function chestOpen( s : Session, x : Int, y : Int, z : Int ) {
		var inst = s.instance;
		if( inst == null || s.rights & RChests == 0 || s.pos == null || !inst.ready() || !inWorld(inst, x, y) ) return;
		var b = inst.world.block(x, y, z);
		if( b == null || !b.hasProp(PContainer) || dist2(inst, s.pos, x + 0.5, y + 0.5, z + 0.5) > USE_REACH * USE_REACH ) return;
		var k = chestKey(x, y, z);
		var l = inst.items.leases.get(k);
		// se le cierra y la abre este: la tiene abierta un administrador invisible (GameServer.setHidden), que no sabe que esta alli,
		// o alguien que ya no la usa (holds)
		if( l != null && l != s && l.instance == inst && ((l.hidden && !s.hidden) || !holds(inst, l, k, x, y, z)) ) {
			inst.items.leases.remove(k);
			l.chest = null;
			l.send(SChest(x, y, z, -1, [], ""));
			l = null;
		}
		if( l != null && l != s && l.instance == inst ) {
			s.send(SChest(x, y, z, -1, [], l.display));
			return;
		}
		release(s);
		inst.items.leases.set(k, s);
		inst.items.leaseAt.set(k, MonoClock.now());
		s.chest = k;
		var c = chestOf(inst, x, y, z, b);
		var v = inst.items.chestVer.exists(k) ? inst.items.chestVer.get(k) : 0;
		s.send(SChest(x, y, z, v, c, ""));
	}

	function chestMove( s : Session, x : Int, y : Int, z : Int, ver : Int, nc : Array<Null<{ k : Int, n : Int }>>, ni : NetInv ) {
		var inst = s.instance;
		var k = chestKey(x, y, z);
		if( inst == null || s.chest != k || inst.items.leases.get(k) != s || !inWorld(inst, x, y) ) return;
		var b = inst.world.block(x, y, z);
		if( b == null || !b.hasProp(PContainer) ) return;
		// lejos de ella, ya no es suya: se le cierra (el juego cierra la ventana antes, Chest.far)
		if( s.pos == null || dist2(inst, s.pos, x + 0.5, y + 0.5, z + 0.5) > LEASE_REACH * LEASE_REACH ) {
			release(s);
			s.send(SChest(x, y, z, -1, [], ""));
			return;
		}
		var c = chestOf(inst, x, y, z, b);
		var v = inst.items.chestVer.exists(k) ? inst.items.chestVer.get(k) : 0;
		var cur = s.record.inv;
		// las pilas de la cantina hasta el maximo del juego (Chest: el del inventario), las cargas una vez por tipo (normCharges)
		var charges = normCharges(ni.charges);
		var ok = ver == v && charges != null && nc.length == c.length && ni.t.length == cur.t.length && validSlots(nc, cur.maxWeight, c)
			&& validSlots(ni.t, cur.maxWeight, cur.t);
		if( ok ) {
			// nada se crea ni se pierde: los totales de cantina + inventario (bloques y cargas) son los mismos antes y despues
			var before = totals(c, null, totals(cur.t, cur.charges));
			var after = totals(nc, null, totals(ni.t, charges));
			ok = sameTotals(before, after);
		}
		if( ok ) {
			for( i in 0...c.length ) c[i] = nc[i] == null ? null : { k : nc[i].k, n : nc[i].n };
			for( i in 0...cur.t.length ) cur.t[i] = ni.t[i] == null ? null : { k : ni.t[i].k, n : ni.t[i].n };
			cur.charges.splice(0, cur.charges.length);
			for( ch in charges ) cur.charges.push(ch);
			inst.items.chestVer.set(k, v + 1);
			inst.items.leaseAt.set(k, MonoClock.now());
			inst.items.dirtyChests.set(k, true);
			worlds.markRecord(s);
		} else server.files.log("chest refused from " + s.display + " in " + k);
		s.send(SChest(x, y, z, inst.items.chestVer.exists(k) ? inst.items.chestVer.get(k) : 0, c, ""));
	}

	/** suelta la cantina que tenga abierta */
	public function release( s : Session ) {
		var inst = s.instance;
		if( s.chest == null ) return;
		if( inst != null && inst.items.leases.get(s.chest) == s ) {
			inst.items.leases.remove(s.chest);
			inst.items.leaseAt.remove(s.chest);
		}
		s.chest = null;
	}

	/**
	 * l, que tiene abierta la cantina k de (x, y, z), la sigue usando: cerca de ella (LEASE_REACH), en el planeta (no en el hangar ni
	 * en la nave nodriza, CWhere) y habiendo movido algo en ella hace menos de LEASE_IDLE s
	 */
	function holds( inst : PlanetInstance, l : Session, k : String, x : Int, y : Int, z : Int ) : Bool {
		if( l.pos == null || l.clientPlace != WNone || dist2(inst, l.pos, x + 0.5, y + 0.5, z + 0.5) > LEASE_REACH * LEASE_REACH ) return false;
		var at = inst.items.leaseAt.get(k);
		return at == null || MonoClock.now() - at <= LEASE_IDLE;
	}

	// ---------------------------------------------------------------- bloques que se activan

	function activate( s : Session, x : Int, y : Int, z : Int ) {
		var inst = s.instance;
		if( inst == null || s.rights & RActivate == 0 || s.pos == null || !inst.ready() || !inWorld(inst, x, y) ) return;
		if( z >= WorldData.SHIP_Z || dist2(inst, s.pos, x + 0.5, y + 0.5, z + 0.5) > USE_REACH * USE_REACH ) return;
		var w = inst.world;
		var b = w.block(x, y, z);
		if( b == null ) return;
		if( b.activable != null ) {
			// la bomba rompe el terreno: hace falta poder construir
			if( b.k == BArtiBomb && s.rights & RBuild != 0 ) explode(inst, x, y, z);
		} else if( b.toggle != null ) {
			// Process.toggle: toda la columna del mismo bloque (una puerta mide varios bloques de alto)
			while( w.block(x, y, z - 1) == b ) z--;
			while( w.block(x, y, z) == b ) {
				w.setBlock(x, y, z, b.toggle);
				z++;
			}
		}
	}

	/** la lava alcanza una bomba (WorldProcess.lavaBombFn): explota en el paso siguiente */
	public function lavaBomb( inst : PlanetInstance, x : Int, y : Int, z : Int ) inst.items.bombs.push({ x : x, y : y, z : z });

	/**
	 * GameView.explodeBomb en el servidor: vacia una esfera de radio 8 sin soltar nada (las cantinas sueltan lo suyo), las bombas
	 * alcanzadas explotan despues, y cada jugador del planeta recibe su dano (20 en el borde, 150 en el centro) y el efecto.
	 */
	function explode( inst : PlanetInstance, x : Int, y : Int, z : Int ) {
		var ray = 8;
		var w = inst.world;
		var size = w.size;
		for( p in inst.players ) {
			p.send(SBomb(x + 0.5, y + 0.5, z + 0.5));
			if( p.pos == null || p.pos.flags & (FInShip : Int) != 0 ) continue;
			var hx = wd(p.pos.x - x, size), hy = wd(p.pos.y - y, size), hz = p.pos.z - z;
			var pow = 1 - (hx * hx + hy * hy + hz * hz) / (ray * ray);
			var dmg = Math.ceil(130 * pow) + 20;
			if( dmg > 0 ) {
				p.send(SHit(dmg));
				server.cheat.onHurt(p, dmg, DBomb);
				// lo que le quita a su vida (el juego lo dira con CLife; si se corta antes, ya esta)
				worlds.life.hurt(p, dmg);
			}
		}
		for( dx in -ray...ray )
			for( dy in -ray...ray )
				for( dz in -ray...ray ) {
					if( dx * dx + dy * dy + dz * dz > ray * ray ) continue;
					var bx = wi(x + dx, size), by = wi(y + dy, size), bz = z + dz;
					if( bz >= WorldData.SHIP_Z || bz < 1 || bz >= WorldData.HEIGHT - 1 ) continue;
					var old = w.block(bx, by, bz);
					if( old == null ) continue;
					var req = old.requiredPower != null ? old.requiredPower : old.matter.requiredPower;
					if( req != null && req < 0 ) continue;
					if( old.hasProp(PContainer) ) spillChest(inst, bx, by, bz);
					if( old.sign >= 0 ) worlds.signs.removed(inst, bx, by, bz);
					w.setBlock(bx, by, bz, null);
					inst.process.onSet(bx, by, bz, old, null);
					if( old.k == BArtiBomb && (dx != 0 || dy != 0 || dz != 0) ) inst.items.bombs.push({ x : bx, y : by, z : bz });
				}
	}

	static inline function wi( v : Int, s : Int ) return v < 0 ? v + s : (v >= s ? v - s : v);

	static inline function wd( v : Float, s : Int ) : Float {
		var d = v % s;
		if( d < 0 ) d += s;
		return d > s * 0.5 ? d - s : d;
	}

	// ---------------------------------------------------------------- mensajes, carga y guardado

	/** mensajes de objetos; true si era uno de ellos */
	public function handle( s : Session, m : ClientMsg ) : Bool {
		if( s.record == null ) return false;
		// en el hangar o la nave nodriza (ServerWorlds.away) no juega en el planeta: ni recoge, ni tira, ni abre o toca sus cantinas,
		// ni activa nada (el juego no lo manda desde alli); su inventario, el del servidor. Las cantinas de su nave (z de la nave) si:
		// en la nodriza se abren las de la nave aparcada (ServerShip)
		if( ServerWorlds.away(s) )
			switch( m ) {
			case CPick(seq, _), CThrow(seq, _, _):
				s.ack = seq;
				sendInv(s);
				return true;
			case CChestMove(_, _, z, _, _, _) if( z < WorldData.SHIP_Z ):
				sendInv(s);
				return true;
			case CChestOpen(_, _, z) if( z < WorldData.SHIP_Z ):
				return true;
			case CActivate(_, _, _):
				return true;
			default:
			}
		switch( m ) {
		case CCharge(_):
			// la carga del laser la gasta el servidor al romper (CBreak, mineCharge): este aviso del juego, suelto, dejaba romper
			// sin carga a quien no lo mandaba. Se sigue aceptando, sin efecto
		case CPick(seq, id):
			s.ack = seq;
			// muerto por el anti-triche y aun no en su nave: no recoge nada (su equipo, alli)
			if( id >= ServerShip.LOOT_BASE ) worlds.shipOf(s).pick(id) else if( !worlds.server.cheat.dead(s) ) pick(s, id);
			sendInv(s);
		case CThrow(seq, slot, n):
			s.ack = seq;
			throwSlot(s, slot, n);
			sendInv(s);
		case CInvLayout(seq, ni):
			s.ack = seq;
			layout(s, ni);
			sendInv(s);
		case CDeath(manual):
			// al volver a su nave, con la vida llena, como el juego (GameView.returnToShip)
			worlds.life.full(s);
			// false: ya le ha matado el servidor (anti-triche), no otra vez
			if( worlds.server.cheat.onDeath(s) ) death(s, manual);
			// su partida, ya en su nave (despues de death, que deja el equipo donde estaba)
			worlds.backAboard(s);
			sendInv(s);
		case CDied(cause):
			worlds.life.full(s);
			if( worlds.server.cheat.onDeath(s) ) died(s, cause);
			worlds.backAboard(s);
		case CCreative(seq, slot, gi, n):
			s.ack = seq;
			creativeSet(s, slot, gi, n);
			sendInv(s);
		case CChestOpen(x, y, z):
			// z de la nave + SHIP_Z: una cantina de su nave (ServerShip)
			if( z >= WorldData.SHIP_Z ) worlds.shipOf(s).chestOpen(x, y, z - WorldData.SHIP_Z) else if( !worlds.server.cheat.dead(s) ) chestOpen(s, x, y, z);
		case CChestMove(x, y, z, ver, chest, ni):
			if( z >= WorldData.SHIP_Z ) worlds.shipOf(s).chestMove(x, y, z - WorldData.SHIP_Z, ver, chest, ni)
			else if( !worlds.server.cheat.dead(s) ) chestMove(s, x, y, z, ver, chest, ni);
			sendInv(s);
		case CChestClose:
			release(s);
		case CActivate(x, y, z):
			if( !worlds.server.cheat.dead(s) ) activate(s, x, y, z);
		case CShipOffset(dx, dy):
			// una vuelta entera del planeta no cambia nada (ServerShip.throwBlocks usa el modulo): en 0..size-1 del planeta
			var size = s.instance != null ? s.instance.world.size : 0;
			var nx = size > 0 ? ((dx % size) + size) % size : dx;
			var ny = size > 0 ? ((dy % size) + size) % size : dy;
			// anti-triche: una nave que salta se queda donde estaba
			if( worlds.server.cheat.onShipOffset(s, nx, ny) ) {
				s.shipDX = nx;
				s.shipDY = ny;
			}
		case CShipSet(seq, x, y, z, expect, gi, slot):
			worlds.shipOf(s).set(seq, x, y, z, expect, gi, slot);
		case CShipCraft(x, y, z):
			worlds.shipOf(s).craft(x, y, z);
		case CStorage(seq, st, ni):
			worlds.shipOf(s).storage(seq, st, ni);
		case CSaveShip(seq, ship, ni):
			ServerShip.saveShip(s, worlds, seq, ship, ni);
		default:
			return false;
		}
		return true;
	}

	/** al cargar un planeta: sus cantinas y los contenedores que quedaron en el */
	public function load( inst : PlanetInstance ) {
		for( k => j in db.loadChests(inst.key) ) {
			try {
				var a : Array<Dynamic> = haxe.Json.parse(j);
				inst.items.chests.set(k, [for( v in a ) v == null ? null : { k : Std.int(v.k), n : Std.int(v.n) }]);
			} catch( e : Dynamic ) {}
		}
		var loots = DeathDrops.read([for( j in db.loadLoot(inst.key) ) try haxe.Json.parse(j) catch( e : Dynamic ) null]);
		for( l in (loots == null ? [] : loots) ) {
			var old = l.id;
			// uno guardado fuera del planeta (por un servidor de antes) vuelve dentro, y asi se guarda (spawn lo marca)
			var d = spawn(inst, l.x, l.y, l.z, DeathDrops.block(), 1, 0, 0, l);
			// el id cambia al cargar: el viejo se borra de la base
			if( old != d.id ) inst.items.dirtyLoot.set(old, true);
		}
	}

	/** lo cambiado del planeta, dentro de la transaccion de ServerWorlds.commit */
	public function save( inst : PlanetInstance ) {
		var it = inst.items;
		for( k in it.dirtyChests.keys() ) {
			var c = it.chests.get(k);
			db.saveChest(inst.key, k, c == null ? null : haxe.Json.stringify(c));
		}
		it.dirtyChests = new Map();
		for( id in it.dirtyLoot.keys() ) {
			var d = it.drops.get(id);
			db.saveLoot(inst.key, id, d == null || d.loot == null ? null : haxe.Json.stringify(d.loot));
		}
		it.dirtyLoot = new Map();
	}
}
