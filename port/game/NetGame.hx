import Common;
import Msg;

/**
 * La partida multijugador dentro de GameView (anadido del port): manda donde esta el jugador y su laser 20 veces por segundo,
 * anuncia al servidor lo que rompe y pone (el jugador lo ve al momento; si el servidor dice que no, la celda vuelve a lo que
 * hay de verdad), aplica los cambios que manda el servidor (los de los demas y los del proceso del mundo, que solo corre alli)
 * y dibuja a los demas (RemotePlayers).
 * Los objetos son del servidor (ServerItems): el inventario llega en SInventory y encima se rehace lo que el jugador ha hecho y
 * el servidor aun no ha visto (poner, tirar); los sueltos los crea el; recoger, tirar, ordenar, morir, la paleta, las cantinas y
 * lo que se activa son peticiones.
 */
class NetGame {

	var mp : MultiSession;
	var g : GameView;
	public var remotes(default, null) : RemotePlayers;
	/** aplicando un cambio del servidor: no se vuelve a mandar */
	public var applying(default, null) = false;
	var seq = 0;
	/** celda de cada peticion sin respuesta (para deshacerla si el servidor dice que no) */
	var pending = new Map<Int, Int>();
	/** pruebas (print remotes): cambios aceptados y rechazados por el servidor; con un terreno distinto del suyo (otro sistema
	    con otras cuentas de coma flotante), los rechazados suben */
	var accepted = 0;
	var refused = 0;
	/** pruebas (print remotes): recogidas pedidas (un suelto rechazado no se vuelve a pedir sin parar, Drops.update) */
	var picks = 0;
	/**
	 * recogidas por segundo como mucho (Drops.update): el servidor acepta 60 mensajes por segundo (GameServer msgRate) y la posicion
	 * ya manda 20 (STATE_RATE). Con 30, queda sitio para romper, poner y la nave; los sueltos de mas esperan a sus pies
	 */
	static inline var PICK_RATE = 30.;
	var pickRate = new Handshake.TokenBucket(PICK_RATE, PICK_RATE);
	/** lo que el jugador ha quitado de sus casillas sin respuesta aun (poner, tirar): se rehace sobre cada SInventory */
	var predicted = new Array<{ seq : Int, slot : Int, n : Int }>();
	/** sueltos del servidor en este mundo */
	var loots = new Map<Int, Drops.Drop>();
	/** cantina abierta del servidor (NetChest: tambien la usa la nave nodriza) */
	public var chests(default, null) : NetChest;
	var stateAcc = 0.;
	static inline var STATE_RATE = 0.05;
	/** abrir y cerrar la ventana de una cantina (GalaxyApp); onWaitChest: la de tu nave en espera de su contenido (NetChest.onWait) */
	public var onOpenChest : Protocol.BlockInventory -> Void;
	public var onWaitChest : Protocol.BlockInventory -> Void;
	public var onCloseChest : Void -> Void;
	public var onToast : String -> Void;
	/** el jugador es el propietario o un gestionnaire del servidor (operador: PortRules.operatorBreaks) */
	public var manager(get, never) : Bool;

	inline function get_manager() return mp.isManager();

	public function new( mp : MultiSession, g : GameView, root3d : h3d.scene.Object, s2d : h2d.Object ) {
		this.mp = mp;
		this.g = g;
		remotes = new RemotePlayers(g, root3d, s2d);
		remotes.names = function( id ) {
			var p = mp.players.get(id);
			return p == null ? null : p.name;
		};
		chests = new NetChest(mp);
		chests.onOpen = function( box ) if( onOpenChest != null ) onOpenChest(box);
		chests.onWait = function( box ) if( onWaitChest != null ) onWaitChest(box);
		chests.onClose = function() if( onCloseChest != null ) onCloseChest();
		chests.onToast = function( t ) if( onToast != null ) onToast(t);
	}

	public function dispose() {
		remotes.dispose();
	}

	public function update( dt : Float ) {
		stateAcc += dt;
		if( stateAcc >= STATE_RATE ) {
			stateAcc = 0;
			sendState();
		}
		// donde esta su nave en el planeta (al llegar y despues de pilotarla): el servidor pasa con ello los sueltos de a bordo
		// en 0..size-1: pilotando, Ship.slide no da la vuelta al planeta y unos minutos de vuelo recto pasaban del limite del
		// servidor (que cerraba la conexion); una vuelta entera no cambia nada (todo usa el modulo, shipLocal)
		// pilotando, como mucho 10 veces por segundo: cambia casi en cada fotograma y con CState pasaba de 40 mensajes por segundo,
		// cerca del limite del servidor (el servidor solo lo usa para lo tirado a bordo, que pilotando no se puede). Quieta, al
		// momento: el ultimo (al aterrizar) siempre llega
		offsetAcc += dt;
		var w = g.world, s = w.size;
		var dx = ((w.shipDX % s) + s) % s, dy = ((w.shipDY % s) + s) % s;
		if( (dx != sentDX || dy != sentDY) && (offsetAcc >= OFFSET_RATE || !g.piloting) ) {
			offsetAcc = 0;
			sentDX = dx;
			sentDY = dy;
			offsets++;
			mp.client.send(CShipOffset(sentDX, sentDY));
		}
		remotes.update(dt);
	}

	var sentDX = -1;
	var sentDY = -1;
	var offsetAcc = 0.;
	/** pruebas (print remotes): desplazamientos mandados */
	var offsets = 0;
	static inline var OFFSET_RATE = 0.1;

	// ---------------------------------------------------------------- su nave (ServerShip)

	/** coordenadas de la nave de una celda del planeta (z >= SHIP_Z) */
	function shipCoords( x : Int, y : Int, z : Int ) : { x : Int, y : Int, z : Int } {
		var w = g.world;
		return { x : Std.int(@:privateAccess w.shipLocal(x, w.shipDX)), y : Std.int(@:privateAccess w.shipLocal(y, w.shipDY)), z : z - WorldData.SHIP_Z };
	}

	/** celda del planeta de unas coordenadas de la nave */
	function planetCoords( lx : Float, ly : Float ) : { x : Float, y : Float } {
		var w = g.world, s = w.size;
		var x = (lx + w.shipDX) % s, y = (ly + w.shipDY) % s;
		if( x < 0 ) x += s;
		if( y < 0 ) y += s;
		return { x : x, y : y };
	}

	/** seq de cada peticion de la nave sin respuesta y su celda (del planeta) */
	var pendingShip = new Map<Int, { x : Int, y : Int, z : Int }>();

	/** ha puesto (put) o quitado (old) un bloque de una zona del sintetizador; el bloque salio de la casilla slot */
	public function sentShipSet( x : Int, y : Int, z : Int, old : Block, put : Block, slot : Int ) {
		var c = shipCoords(x, y, z);
		pendingShip.set(++seq, { x : x, y : y, z : z });
		if( put != null && !g.creative ) predicted.push({ seq : seq, slot : slot, n : 1 });
		mp.client.send(CShipSet(seq, c.x, c.y, c.z, old == null ? 0 : old.index, put == null ? 0 : put.index, slot));
	}

	/** el ordenador del sintetizador: fabrica el servidor */
	/** el propietario ha aterrizado su nave: el nuevo punto de aterrizaje del planeta */
	public function sentShipMove( x : Int, y : Int ) mp.client.send(CShipMove(x, y));

	public function sentShipCraft( x : Int, y : Int, z : Int ) {
		var c = shipCoords(x, y, z);
		mp.client.send(CShipCraft(c.x, c.y, c.z));
	}

	/** el stockage ha cambiado (pantalla ShipStorage): stockage e inventario tal como quedan */
	public function sentStorage( store : StorageData.StorageInfo ) {
		predicted = [];
		mp.client.send(CStorage(++seq, ServerItems.netInv({ maxWeight : 0, t : store.t, charges : store.charges }), ServerItems.netInv(g.inv.inv)));
	}

	/** celdas de la nave cambiadas por el servidor (receta hecha con los bloques de la zona) */
	function applyShipCells( list : Array<NetChange> ) {
		var ss = 1 << Const.BITS;
		for( c in list ) {
			var lz = c.key & (WorldData.HEIGHT - 1), col = c.key >> WorldData.ZBITS;
			// fuera de la nave (r.uint sin limite): con un planeta mayor salia del volumen de la nave (OutsideBounds)
			if( col >= ss * ss ) continue;
			var p = planetCoords(col % ss, Std.int(col / ss));
			var x = Std.int(p.x), y = Std.int(p.y), z = lz + WorldData.SHIP_Z;
			var gi = c.v & 0xFFFF;
			var b = gi == 0 || gi >= Block.all.length ? null : Block.all[gi];
			var old = g.world.block(x, y, z);
			if( old == b ) continue;
			applying = true;
			g.world.setBlock(x, y, z, b);
			applying = false;
			if( g.ship != null ) g.ship.craft(x, y, z, b, g);
			if( b == null && old != null ) @:privateAccess g.parts.doBreak(x, y, z, old);
		}
	}

	function sendState() {
		var sel = g.select;
		var laser = g.laserActive && sel != null;
		var flags = (laser ? (FLaser : Int) : 0) | (g.pz >= WorldData.SHIP_Z - 1 ? (FInShip : Int) : 0);
		// yaw en -PI..PI: un servidor de antes cerraba la conexion con uno fuera de -1000..1000 (Msg.readState)
		mp.client.send(CState({ id : 0, x : g.px, y : g.py, z : g.pz, yaw : Msg.wrapAngle(g.yaw), pitch : g.pitch, flags : flags,
			charge : g.laserCharge == null ? -1 : Type.enumIndex(g.laserCharge),
			hx : laser ? sel.hx : 0, hy : laser ? sel.hy : 0, hz : laser ? sel.hz : 0 }));
	}

	// ---------------------------------------------------------------- lo que hace el jugador

	/** el jugador ha roto un bloque del planeta */
	public function sentBreak( x : Int, y : Int, z : Int, b : Block ) {
		pending.set(++seq, cellKey(x, y, z));
		mp.client.send(CBreak(seq, x, y, z, b.index));
	}

	/** el jugador ha puesto un bloque del planeta (level: nivel del agua puesta) desde la casilla slot (1 = tras el excavador) */
	public function sentPlace( x : Int, y : Int, z : Int, b : Block, level : Int, slot : Int ) {
		pending.set(++seq, cellKey(x, y, z));
		if( !g.creative ) predicted.push({ seq : seq, slot : slot, n : 1 });
		mp.client.send(CPlace(seq, x, y, z, b.index, level, slot));
	}

	public function sentCharge( c : ChargeKind ) mp.client.send(CCharge(Type.enumIndex(c)));

	/** se puede pedir otra recogida ahora (gasta una de PICK_RATE) */
	public function canPick() : Bool return pickRate.take();

	public function sentPick( id : Int ) {
		picks++;
		mp.client.send(CPick(++seq, id));
	}

	/** ha tirado n de la casilla slot (ya quitados de su inventario) */
	public function sentThrow( slot : Int, n : Int ) {
		predicted.push({ seq : ++seq, slot : slot, n : n });
		mp.client.send(CThrow(seq, slot, n));
	}

	/** nuevo orden de su inventario (pantalla de inventario) */
	public function sentLayout() {
		predicted = [];
		mp.client.send(CInvLayout(++seq, ServerItems.netInv(g.inv.inv)));
	}

	/** muerte o Mayus+K: el servidor decide (DeathDrops.fate) y deja el contenedor; aqui, si se adelanta que cae (drop), el
	    inventario queda vacio. Lo que diga el servidor llega despues (SInventory, SPatch "escorp") */
	public function sentDeath( manual : Bool, drop : Bool ) {
		mp.client.send(CDeath(manual));
		if( !drop ) return;
		var i = g.inv.inv;
		for( k in 0...i.t.length ) i.t[k] = null;
		i.charges.splice(0, i.charges.length);
		predicted = [];
		g.inv.select(0);
		g.inv.display();
	}

	/** ha muerto de cause (GameView.die): el servidor lo cuenta a todos */
	public function sentDied( cause : DeathCause ) mp.client.send(CDied(cause));

	public function sentCreative( slot : Int, b : Block, n : Int ) mp.client.send(CCreative(++seq, slot, b.index, n));

	public function sentActivate( x : Int, y : Int, z : Int ) mp.client.send(CActivate(x, y, z));

	/** el texto del panneau en bois recien puesto (GameView.setSignText): el servidor lo acepta una vez y lo manda a todos (SSigns) */
	public function sentSign( x : Int, y : Int, z : Int, l : Array<String> ) mp.client.send(CSignSet(x, y, z, l[0], l[1], l[2]));

	/** progresion (tienda, contratos, planeta principal): ya hecha en la partida; el servidor la repite (ServerEcon) */
	public function sentEcon( op : EconOp, a : String, n : Int ) mp.client.send(CEcon(++seq, op, a, n));

	/** coordenadas del servidor de una cantina (NetChest): las del planeta; las de la nave, las suyas (con z + SHIP_Z) */
	public function chestCoords( x : Int, y : Int, z : Int ) : { x : Int, y : Int, z : Int } {
		if( z < WorldData.SHIP_Z ) return { x : x, y : y, z : z };
		var c = shipCoords(x, y, z);
		return { x : c.x, y : c.y, z : z };
	}

	/** la cantina abierta ha cambiado (SlotGrid.onChange): cantina e inventario tal como quedan */
	public function sentChestMove() chests.moved(g.inv.inv);

	public function sentChestClose() chests.close();

	// ---------------------------------------------------------------- lo que manda el servidor

	public function onMessage( m : ServerMsg ) {
		switch( m ) {
		case SChanges(list):
			for( c in list ) apply(c.key, c.v, true);
		case SSetResult(s, ok, current) if( pendingShip.exists(s) ):
			// en la nave: si el servidor no lo acepta, la celda vuelve a lo que tiene el
			var c = pendingShip.get(s);
			pendingShip.remove(s);
			if( !ok ) {
				var cc = shipCoords(c.x, c.y, c.z);
				applyShipCells([{ key : ((cc.x + cc.y * (1 << Const.BITS)) << WorldData.ZBITS) | cc.z, v : current }]);
			}
		case SShipCells(list):
			applyShipCells(list);
		case SSetResult(s, ok, current):
			var key = pending.get(s);
			pending.remove(s);
			if( ok ) accepted++ else refused++;
			// el servidor manda tambien el cambio real (SChanges) si lo habia; aqui solo hace falta deshacer lo que no se acepto
			if( !ok && key != null ) apply(key, current, false);
		case SStates(list):
			remotes.setStates(list);
		case SGone(id):
			remotes.remove(id);
		case SReduceWater:
			applying = true;
			g.world.reduceWater();
			applying = false;
		case SInventory(ack, inv):
			// con cambios de la cantina abierta aun sin contestar es el de antes de ellos: el de la ultima respuesta llega despues
			if( !chests.moving() ) applyInv(ack, inv);
		case SAddLoot(l):
			addLoot(l);
		case SDeleteLoot(id):
			var d = loots.get(id);
			if( d != null ) {
				loots.remove(id);
				if( d.pending ) Snd.play("pickupBlock", 0.3);
				g.drops.remove(d);
			}
		case SLootCount(id, n):
			var d = loots.get(id);
			if( d != null ) {
				d.n = n;
				// pedido y no cogido entero (no cabe): vuelve a verse
				if( d.pending ) {
					d.pending = false;
					if( d.obj != null ) d.obj.visible = true;
				}
			}
		case SLootRest(id, x, y, z):
			var d = loots.get(id);
			if( d != null ) {
				d.x = x;
				d.y = y;
				d.z = z;
				d.vx = d.vy = d.vz = 0;
			}
		case SChest(x, y, z, ver, t, busy):
			chests.received(x, y, z, ver, t, busy);
		case SShipMove(x, y):
			g.netShipMoved(x, y);
		case SHit(dmg):
			g.netHit(dmg);
		case SCorrect(kind, x, y, z):
			g.netCorrect(kind, x, y, z);
		case SBomb(x, y, z):
			g.netBomb(x, y, z);
		case SSigns(list):
			// textos de panneaux (ServerSigns), limpios otra vez por si el servidor es de otro; fuera del planeta, nada
			var size = g.world.size;
			for( n in list ) if( n.x < size && n.y < size && n.z < WorldData.SHIP_Z ) g.signs.set(n.x, n.y, n.z, Sign.clean(n.l));
		default:
		}
	}

	/** el inventario del servidor, y encima lo que el jugador ha hecho despues (peticiones posteriores a ack) */
	function applyInv( ack : Int, ni : NetInv ) {
		var i = g.inv.inv;
		for( k in 0...i.t.length ) i.t[k] = k < ni.t.length ? NetSanitize.netSlot(ni.t[k]) : null;
		i.charges.splice(0, i.charges.length);
		for( c in ni.charges ) if( NetSanitize.netCharge(c.c) ) i.charges.push({ c : c.c, n : c.n });
		predicted = predicted.filter(p -> p.seq > ack);
		for( p in predicted ) {
			var s = p.slot >= 1 && p.slot <= i.t.length ? i.t[p.slot - 1] : null;
			if( s == null ) continue;
			s.n -= p.n;
			if( s.n <= 0 ) i.t[p.slot - 1] = null;
		}
		g.inv.display();
	}

	function addLoot( l : NetLoot ) {
		// los de la nave llegan en sus coordenadas (ServerShip): a las del planeta, donde esta la nave
		if( l.z >= WorldData.SHIP_Z ) {
			var p = planetCoords(l.x, l.y);
			l.x = p.x;
			l.y = p.y;
		}
		var old = loots.get(l.id);
		if( old != null ) {
			// rechazada la recogida, o un contenedor del que no cabia todo: el suelto vuelve a verse, y no se pide otra vez hasta que
			// cambie lo que lleva el jugador, se aleje o pase un rato (Drops.update)
			if( old.pending ) {
				old.refused = Drops.invKey(g.inv);
				old.refusedTime = 0;
			}
			old.pending = false;
			if( old.obj != null ) old.obj.visible = true;
			old.x = l.x;
			old.y = l.y;
			old.z = l.z;
			return;
		}
		var b = l.gi > 0 && l.gi < Block.all.length ? Block.all[l.gi] : DeathDrops.block();
		var d = g.drops.add(l.x, l.y, l.z, b);
		d.netId = l.id;
		d.vx = l.vx;
		d.vy = l.vy;
		d.vz = l.vz;
		d.n = l.n;
		d.container = l.container;
		d.delay = l.delay;
		// caduca en el servidor, no aqui
		d.time = Math.POSITIVE_INFINITY;
		loots.set(l.id, d);
	}

	/** pone la celda key como dice el servidor (valor de editMap: bloque global | nivel << 16) si no lo esta ya */
	function apply( key : Int, v : Int, effects : Bool ) {
		var w = g.world;
		var z = key & (WorldData.HEIGHT - 1), col = key >> WorldData.ZBITS;
		// fuera del planeta (r.uint sin limite; o de uno mas grande): y salia del mundo (OutsideBounds)
		if( col >= w.size * w.size ) return;
		var x = col % w.size, y = Std.int(col / w.size);
		var gi = v & 0xFFFF, lvl = v >> 16;
		var b = gi == 0 || gi >= Block.all.length ? null : Block.all[gi];
		var old = w.block(x, y, z);
		if( old == b && w.waterLevelAt(x, y, z) == lvl ) return;
		applying = true;
		if( b != null && b.type == BTWater ) w.setWater(x, y, z, b, lvl) else w.setBlock(x, y, z, b);
		applying = false;
		// un turbo minero puesto o quitado por otro (o rechazado por el servidor) cuenta para la potencia de excavacion
		g.process.trackSet(x, y, z, old, b);
		// lo que rompen los demas se ve romperse, junto al que lo rompe: los trozos van en su copia del planeta (a casi medio planeta,
		// el bloque puede caer al otro lado de la vuelta y salian lejos de el y de su laser)
		if( effects && b == null && old != null && old.type != BTWater ) {
			var who = remotes.breaker(x + 0.5, y + 0.5);
			@:privateAccess g.parts.doBreak(x, y, z, old, 75, who == null ? null : who.x, who == null ? null : who.y);
		}
	}

	inline function cellKey( x : Int, y : Int, z : Int ) return ((x + y * g.world.size) << WorldData.ZBITS) | z;

	public function devInfo() return remotes.devInfo() + " pendientes " + Lambda.count(pending) + " aceptados " + accepted + " rechazados " + refused + " sueltos " + Lambda.count(loots) + " recogidas " + picks + " nave " + sentDX + "," + sentDY + " (" + offsets + " mandados)";
}
