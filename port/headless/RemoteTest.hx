import haxe.io.Bytes;
import Msg;
import NetTest.TestClient;

/**
 * Prueba de un servidor que ya esta en marcha, por TCP (anadido del port: el servidor de Eternaltwin en Node, o uno de HashLink):
 * dos jugadores entran, se ven y se hablan; el primero empieza una partida, aterriza, comprueba que el servidor tiene el mismo
 * terreno que el (lo rompe y pone un bloque comprado donde el lo calcula) y lo guarda. El de Node, con GALAXY55_PORT (el TCP es
 * solo para pruebas) y GALAXY55_REQUIRE_ETWIN=0 (estos jugadores no tienen cuenta de Eternaltwin). Despues de parar y arrancar el servidor, `check`
 * comprueba que todo sigue (su partida y la roca, por la base de datos).
 *   hl port/out/remote_test.hl HOST PUERTO setup ESTADO.json   (ESTADO: lo que check tiene que encontrar)
 *   hl port/out/remote_test.hl HOST PUERTO check ESTADO.json
 * Sale con 1 si algo falla. Los jugadores son siempre los mismos (identidades fijas): setup en una base vacia.
 */
class RemoteTest {

	static var fails = 0;
	static var clients = new Array<TestClient>();

	static function check( name : String, ok : Bool, ?info : String ) {
		if( ok ) Sys.println("ok   " + name) else {
			fails++;
			Sys.println("MAL  " + name + (info == null ? "" : " (" + info + ")"));
		}
	}

	static function until( cond : Void -> Bool, secs = 10. ) : Bool {
		var t0 = haxe.Timer.stamp();
		while( haxe.Timer.stamp() - t0 < secs ) {
			for( c in clients ) c.pump();
			if( cond() ) return true;
			Sys.sleep(0.005);
		}
		return false;
	}

	static function secret( n : Int ) : Bytes {
		var b = Bytes.alloc(32);
		b.fill(0, 32, n);
		return b;
	}

	static function connect( host : String, port : Int, pseudo : String, n : Int ) : TestClient {
		var c = new TestClient(pseudo, secret(n));
		clients.push(c);
		c.client.connectTcp(host, port);
		check(pseudo + " entra", until(() -> c.welcome != null), c.lastEvent());
		return c;
	}

	static function record( c : TestClient ) : Dynamic {
		var rec : Dynamic = null;
		until(() -> {
			for( m in c.msgs ) switch( m ) { case SRecord(d): rec = haxe.Json.parse(NetZip.unpackString(d, 1 << 24)); default: }
			rec != null;
		});
		return rec;
	}

	static function land( c : TestClient, pid : Int ) {
		c.client.send(CLand("", pid));
		var pd = null;
		until(() -> {
			for( m in c.msgs ) switch( m ) {
			case SPlanetData(k, seed, biome, size, gv, ev, _, edits, owner, _):
				pd = { k : k, seed : seed, biome : biome, size : size, gv : gv, events : ev, owner : owner, edits : NetZip.unpackInts(edits, 1 << 24) };
			default:
			}
			pd != null;
		}, 30);
		return pd;
	}

	static function main() {
		var a = Sys.args();
		if( a.length < 4 ) {
			Sys.println("usage: remote_test.hl HOST PORT setup|check STATE.json");
			Sys.exit(2);
		}
		var host = a[0], port = Std.parseInt(a[1]), mode = a[2], state = a[3];
		PortRules.apply();
		if( mode == "setup" ) setup(host, port, state) else check2(host, port, state);
		for( c in clients ) c.client.close();
		until(() -> false, 0.3);
		Sys.println(fails == 0 ? "FIN OK" : "FIN CON " + fails + " FALLOS");
		Sys.exit(fails == 0 ? 0 : 1);
	}

	static function setup( host : String, port : Int, state : String ) {
		var alice = connect(host, port, "Alice", 101);
		check("alice: primera vez", alice.firstTime == true);
		var bob = connect(host, port, "Bob", 102);
		check("bob ve a alice", until(() -> bob.has(m -> switch( m ) { case SPlayers(l): Lambda.exists(l, p -> p.name == "Alice"); default: false; })));
		check("alice ve llegar a bob", until(() -> alice.has(m -> switch( m ) { case SUserJoin(p): p.name == "Bob"; default: false; })));
		alice.client.send(CTalk(CWorld, 0, "bonjour depuis le serveur"));
		check("bob oye a alice", until(() -> bob.heard("bonjour depuis le serveur")));
		alice.client.send(CNewGame(false));
		var rec = record(alice);
		check("alice: partida nueva en el espacio", rec != null && rec.uni.space == true && rec.credits == Market.START_CREDITS);
		var pid = TutoSetup.PLANET;
		var pd = land(alice, pid);
		var exp = ExpData.ExpOffline.planet(ExpData.ExpOffline.make(rec.uni.seed, rec.uni.start), pid).p;
		check("alice: datos del planeta", pd != null && pd.seed == exp.seed && pd.biome == exp.biome && pd.size == exp.size && pd.owner == "Alice", Std.string(pd));
		// el terreno del cliente (HashLink): el servidor tiene que tener el mismo para aceptar lo que se rompe donde el lo ve
		var local = new WorldData(pd.seed, pd.biome, pd.size, null, null, pd.gv, CalendarEvents.decode(pd.events));
		while( !local.genStep(haxe.Timer.stamp(), 1000) ) {}
		var sp = local.spawnPoint();
		var bx = Std.int(sp.x), by = Std.int(sp.y), bz = Std.int(sp.z) - 1;
		var b = local.block(bx, by, bz);
		var key = ((bx + by * local.size) << WorldData.ZBITS) | bz;
		// como el juego: aparece en su nave y baja por el teletransportador (el anti-triche del servidor, ServerAnticheat.arrive)
		alice.client.send(CState({ id : 0, x : sp.x, y : sp.y, z : WorldData.SHIP_Z + 2., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		alice.client.send(CState({ id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		// lo que el servidor tiene en esa celda es lo mismo que el cliente: lo rompe, y una segunda vez no (ya no esta)
		alice.client.send(CBreak(1, bx, by, bz, b.index));
		check("romper el bloque de debajo (mismo terreno en los dos)", until(() -> alice.has(m -> m.match(SSetResult(1, true, _))), 30), alice.lastEvent());
		alice.client.send(CBreak(2, bx, by, bz, b.index));
		check("romper dos veces: no", until(() -> alice.has(m -> m.match(SSetResult(2, false, 0)))));
		// se pone lo que se ha comprado (en el servidor de Eternaltwin no hay creativo para nadie, ni para el dueno)
		var w = firstWare();
		alice.client.send(CEcon(9, EBuy, w.key, 1));
		until(() -> alice.has(m -> m.match(SInventory(9, _))));
		var rock = w.block;
		alice.client.send(CPlace(3, bx, by, bz, rock.index, 0, 1));
		check("poner " + rock.k + " (comprado)", until(() -> alice.has(m -> m.match(SSetResult(3, true, _)))), alice.lastEvent());
		check("el cambio llega", until(() -> alice.has(m -> switch( m ) { case SChanges(l): Lambda.exists(l, c -> c.key == key && (c.v & 0xFFFF) == rock.index); default: false; })));
		// en otra celda que el cliente calcula: el servidor dice lo mismo
		var ox = (bx + 5) % local.size, oy = (by + 3) % local.size;
		var oz = WorldData.HEIGHT - 1;
		while( oz > 0 && local.block(ox, oy, oz) == null ) oz--;
		var other = local.block(ox, oy, oz);
		alice.client.send(CState({ id : 0, x : ox + 0.5, y : oy + 0.5, z : oz + 1., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
		alice.client.send(CBreak(4, ox, oy, oz, other == null ? 0 : other.index));
		check("otra celda: mismo bloque en el servidor (" + (other == null ? "aire" : "" + other.k) + ")", until(() -> alice.has(m -> switch( m ) { case SSetResult(4, ok, cur): ok || cur == (other == null ? 0 : other.index); default: false; })));
		alice.client.send(CTakeoff);
		var bobCredits = bobGame(bob);
		// prohibir: fuera, y no vuelve a entrar (bannis.txt; en Node, la fila de server_files)
		var carol = connect(host, port, "Carol", 103);
		alice.client.send(CAdmin(ABan, carol.id, ""));
		check("carol prohibida: fuera", until(() -> carol.kicked != null || carol.closed), carol.lastEvent());
		check("carol prohibida: no entra", refused(host, port, "Carol", 103) == RBanned);
		until(() -> false, 1);
		sys.io.File.saveContent(state, haxe.Json.stringify({ seed : rec.uni.seed, pid : pid, key : key, rock : rock.index, planet : pd.k, bobCredits : bobCredits }));
	}

	/** un jugador que no entra: por que (null si entra o no contesta) */
	static function refused( host : String, port : Int, pseudo : String, n : Int ) : Null<RefuseReason> {
		var c = new TestClient(pseudo, secret(n));
		clients.push(c);
		c.client.connectTcp(host, port);
		until(() -> c.refused != null || c.kicked != null || c.welcome != null || c.closed);
		return c.refused != null ? c.refused : c.kicked;
	}

	static function lastInv( c : TestClient ) : NetInv {
		var r : NetInv = null;
		for( m in c.msgs ) switch( m ) { case SInventory(_, i): r = i; default: }
		return r;
	}

	static function count( i : NetInv, gi : Int ) : Int {
		var n = 0;
		if( i != null ) for( s in i.t ) if( s != null && s.k == gi ) n += s.n;
		return n;
	}

	static function patched( c : TestClient, key : String ) : Dynamic {
		var r : Dynamic = null;
		for( m in c.msgs ) switch( m ) { case SPatch(k, j) if( k == key ): r = haxe.Json.parse(j); default: }
		return r;
	}

	static function hasContainer( c : TestClient ) : Bool {
		var m = new Map<Int, NetLoot>();
		for( x in c.msgs ) switch( x ) {
			case SAddLoot(l): m.set(l.id, l);
			case SDeleteLoot(id): m.remove(id);
			default:
		}
		for( l in m ) if( l.container ) return true;
		return false;
	}

	/** lo primero que vende el robot (un bloque, no una carga) */
	static function firstWare() : Market.Ware {
		var w : Market.Ware = null;
		for( x in Market.wares ) if( w == null && x.onSale && x.charge == null && x.base > 0 ) w = x;
		return w;
	}

	/** reglas del servidor con Bob: comprar y vender al robot (creditos e inventario), y morir en su planeta (contenedor) */
	static function bobGame( bob : TestClient ) : Int {
		bob.client.send(CNewGame(false));
		var rec = record(bob);
		check("bob: partida nueva", rec != null);
		var w = firstWare();
		var start : Int = rec.credits == null ? Market.START_CREDITS : rec.credits;
		bob.client.send(CEcon(1, EBuy, w.key, 3));
		until(() -> bob.has(m -> m.match(SInventory(1, _))));
		var c1 : Null<Int> = patched(bob, "credits");
		check("bob compra 3 " + w.key, count(lastInv(bob), w.block.index) == 3 && c1 != null && c1 < start, start + " -> " + c1);
		bob.client.send(CEcon(2, ESell, w.key, 1));
		until(() -> bob.has(m -> m.match(SInventory(2, _))));
		var c2 : Null<Int> = patched(bob, "credits");
		check("bob vende 1", count(lastInv(bob), w.block.index) == 2 && c2 != null && c2 > c1, c1 + " -> " + c2);
		var pd = land(bob, TutoSetup.PLANET);
		check("bob aterriza en su planeta", pd != null && pd.owner == "Bob");
		if( pd != null ) {
			var local = new WorldData(pd.seed, pd.biome, pd.size, null, null, pd.gv, CalendarEvents.decode(pd.events));
			while( !local.genStep(haxe.Timer.stamp(), 1000) ) {}
			var sp = local.spawnPoint();
			bob.client.send(CState({ id : 0, x : sp.x, y : sp.y, z : WorldData.SHIP_Z + 2., yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
			bob.client.send(CState({ id : 0, x : sp.x, y : sp.y, z : sp.z, yaw : 0., pitch : 0., flags : 0, charge : -1, hx : 0., hy : 0., hz : 0. }));
			until(() -> false, 0.3);
			bob.client.send(CDeath(false));
			check("bob muere: su inventario va a un contenedor", until(() -> count(lastInv(bob), w.block.index) == 0 && hasContainer(bob)), "" + count(lastInv(bob), w.block.index));
		}
		bob.client.send(CTakeoff);
		return c2 == null ? -1 : c2;
	}

	static function check2( host : String, port : Int, state : String ) {
		var st : Dynamic = haxe.Json.parse(sys.io.File.getContent(state));
		var seed : Int = st.seed, pid : Int = st.pid, key : Int = st.key, rock : Int = st.rock;
		var alice = connect(host, port, "Alice", 101);
		check("alice vuelve: ya no es la primera vez", alice.firstTime == false);
		var rec = record(alice);
		var got : Null<Int> = rec == null ? null : rec.uni.seed;
		check("alice vuelve: su partida", got == seed, Std.string(got));
		var pd = land(alice, pid);
		var found = false;
		if( pd != null ) {
			var i = 0;
			while( i + 1 < pd.edits.length ) {
				if( pd.edits[i] == key && (pd.edits[i + 1] & 0xFFFF) == rock ) found = true;
				i += 2;
			}
		}
		check("el bloque puesto sigue en su planeta (base de datos)", found, pd == null ? "sin planeta" : pd.edits.length + " valores");
		var bob = connect(host, port, "Bob", 102);
		var brec = record(bob);
		var credits : Int = st.bobCredits;
		var bc : Null<Int> = brec == null ? null : brec.credits;
		check("bob vuelve con sus creditos", bc == credits, credits + " / " + bc);
		var bpd = land(bob, TutoSetup.PLANET);
		check("el contenedor de bob sigue en su planeta", bpd != null && until(() -> hasContainer(bob)));
		check("carol sigue prohibida", refused(host, port, "Carol", 103) == RBanned);
		kubesCheck(alice);
	}

	/**
	 * Los kubes del editor que manda el servidor (SKubeDef) son los de port/kubes leidos aqui (KubeCore.fromKubeFile), con un
	 * servidor de HashLink que tenga esos kubes; el de Eternaltwin (Node) no manda ninguno: solo los bloques oficiales
	 */
	static function kubesCheck( c : TestClient ) {
		var got = [for( m in c.msgs ) switch( m ) { case SKubeDef(_, k): k; default: null; }].filter(k -> k != null);
		if( got.length == 0 ) {
			Sys.println("(sin kubes del editor en el servidor)");
			return;
		}
		var same = 0, diff = [];
		for( k in got ) {
			var path = "port/kubes/" + k.id + ".kube";
			if( !sys.FileSystem.exists(path) ) continue;
			var mine = KubeCore.fromKubeFile(sys.io.File.getBytes(path), k.id);
			// el cliente limpia otra vez el nombre que llega (cortado a NAME_MAX puede acabar en espacio, que se quita)
			var ok = KubeCore.cleanName(mine.name) == k.name && mine.shape == k.shape && mine.render == k.render && mine.box.join(",") == k.box.join(",")
				&& mine.light == k.light && mine.reach == k.reach && mine.noCollide == k.noCollide && mine.faces.compare(k.faces) == 0;
			if( ok ) same++ else diff.push(k.id);
		}
		check("kubes del editor: " + same + " iguales a los de port/kubes", diff.length == 0 && same > 0, diff.join(", "));
	}
}
