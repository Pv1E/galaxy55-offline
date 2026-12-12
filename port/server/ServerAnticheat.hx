import Common;
import Msg;
import GameServer.Session;

/** lo que el anti-triche sabe de un jugador (ServerAnticheat): su ultima posicion buena, el aire, el agua, el laser y lo corregido */
class CheatTrack {
	/** hay una posicion de este planeta con la que comparar: la ultima buena */
	public var has = false;
	public var x = 0.;
	public var y = 0.;
	public var z = 0.;
	/** en la capa de su nave (z >= SHIP_Z - 1, como FInShip) */
	public var ship = false;
	/** hora del ultimo estado (CState) */
	public var at = 0.;
	/** bloques que aun puede recorrer sin pasarse de la velocidad (se llena con el tiempo, hasta BURST segundos) */
	public var budget = 0.;
	/** donde estaba antes de dejar de contar (hangar, nave nodriza): al volver puede aparecer alli */
	public var anchorX = -1.;
	public var anchorY = -1.;
	/** venia del creativo (alli va donde quiere): su primer sitio despues vale */
	public var fromCreative = false;
	/** el ultimo sitio con los pies en algo (alli vuelve quien vuela) y el ultimo con el cuerpo fuera de los bloques */
	public var groundX = 0.;
	public var groundY = 0.;
	public var groundZ = 0.;
	public var freeX = 0.;
	public var freeY = 0.;
	public var freeZ = 0.;
	// en el aire: lo mas alto y las alturas cada medio segundo (hora, z)
	public var air = false;
	public var peakZ = 0.;
	public var airLog : Array<Float> = [];
	/** lo andado con el cuerpo dentro de bloques solidos */
	public var embedded = 0.;
	/** con los ojos bajo un liquido desde (-1: no), y si habia algo que cura cerca */
	public var underSince = -1.;
	public var healNear = false;
	/** una caida que mata (aunque se use bien el jetpack) desde (-1: no), y su altura */
	public var lethalAt = -1.;
	public var lethalFall = 0.;
	/** ultima muerte o vuelta a la nave (CDeath, CDied) */
	public var deathAt = -100.;
	/** su nave en el planeta (CShipOffset) */
	public var hasShip = false;
	public var shipX = 0.;
	public var shipY = 0.;
	public var shipAt = 0.;
	public var shipBudget = 0.;
	/** el laser: segundos de minado que le quedan (se llenan con el tiempo) y el ultimo bloque roto */
	public var mine = 0.;
	public var mineAt = 0.;
	public var lastBreak = -100.;
	/** devuelto a (x, y, z) (SCorrect) y esperando a que el juego lo aplique: desde cuando, y lo que era */
	public var correcting = false;
	public var correctAt = 0.;
	public var fixCheck = "";
	public var fixPoints = 0.;
	public var fixA = 0.;
	public var fixB = 0.;
	/** ultimo "Accion prohibida" */
	public var deniedAt = -100.;

	public function new() {}

	/** deja de contar (otro planeta, el hangar, la nave nodriza, el creativo): recuerda donde estaba en el planeta */
	public function forget() {
		if( has && !ship ) {
			anchorX = x;
			anchorY = y;
		}
		has = false;
		air = false;
		airLog = [];
		embedded = 0;
		underSince = -1;
		lethalAt = -1;
		correcting = false;
	}
}

/** una altura y lo que cambia en el aire, para las simulaciones de CheatLimits */
private class SimAir {
	public var gravity : Float;
	public var jetpack : Float;
	public var z : Float;

	public function new( g : Float, z : Float ) {
		gravity = g;
		jetpack = 1;
		this.z = z;
	}
}

/**
 * lo que permite un cuerpo (HeroStats), con margen: se calcula una vez por cuerpo simulando el juego (HeroStats.airStep, como
 * GameView.doMove a 32 imagenes/s) con todas las maneras de usar el jetpack (empujar mientras se cae mas deprisa que un umbral,
 * para cada umbral). Un jetpack que dura mas, mas vida u oxigeno, andar o excavar mas deprisa cambian estos limites solos
 */
class CheatLimits {

	/** bloques por segundo andando, y en su nave (pilotando o andando dentro) */
	public var walk(default, null) : Float;
	public var ship(default, null) : Float;
	/** subida maxima sobre el ultimo suelo */
	public var rise(default, null) : Float;
	/** bloques que se bajan como poco en ServerAnticheat.HOVER_TIME s en el aire (0: se puede flotar, no se mira) */
	public var hoverDrop(default, null) : Float;
	/** caida que mata siempre, se use como se use el jetpack (infinito: ninguna) */
	public var lethal(default, null) : Float;
	/** segundos bajo el agua que matan siempre (oxigeno y luego la vida) */
	public var drown(default, null) : Float;
	public var hero(default, null) : HeroStats;

	/** margenes: velocidades, subida, bajada en el aire, caida, agua */
	static inline var SPEED_MARGIN = 1.35;
	static inline var SHIP_MARGIN = 1.45;
	static inline var RISE_MARGIN = 1.45;
	static inline var HOVER_MARGIN = 0.45;
	static inline var LETHAL_MARGIN = 1.25;
	static inline var DROWN_MARGIN = 1.4;

	/** topJump: el salto mas fuerte de los bloques (BFJump, el inversor de gravedad) */
	public function new( h : HeroStats, topJump : Float ) {
		hero = h;
		walk = h.walk * HeroStats.FPS * SPEED_MARGIN;
		ship = Math.max(h.pilot, h.walk * HeroStats.FPS) * SHIP_MARGIN;
		var up = Math.max(h.jump, topJump);
		rise = maxRise(h, up) * RISE_MARGIN + 1;
		hoverDrop = Math.max(0, Math.min(minDrop(h, h.jump), minDrop(h, up)) * HOVER_MARGIN);
		lethal = lethalFall(h) * LETHAL_MARGIN;
		drown = (h.oxygenMax / h.oxygenUse + h.lifeMax / h.drownHit * h.drownEvery) / HeroStats.FPS * DROWN_MARGIN;
	}

	/** un tick en el aire en 10 pasos (GameView.stepPhysics): baja gravity y despues el jetpack y la gravedad */
	static function tick( h : HeroStats, a : SimAir, thrust : Bool ) {
		for( _ in 0...10 ) {
			a.z -= a.gravity * 0.1;
			h.airStep(a, 0.1, thrust, false);
			if( a.jetpack > 1 ) a.jetpack = 1;
		}
	}

	/** los umbrales de las estrategias: se empuja mientras gravity > umbral */
	static var THRESHOLDS = [for( k in 0...39 ) -0.6 + k * 0.04];

	/** lo mas alto que se llega desde el suelo con un impulso v0 (salto o inversor) y el jetpack lleno */
	static function maxRise( h : HeroStats, v0 : Float ) : Float {
		var best = 0.;
		for( vt in THRESHOLDS ) {
			var a = new SimAir(-v0, 0);
			for( _ in 0...4000 ) {
				tick(h, a, a.gravity > vt);
				if( a.z > best ) best = a.z;
				if( a.z < 0 ) break;
			}
		}
		return best;
	}

	/** lo menos que se baja en HOVER_TIME s en el aire, tras un impulso v0 (0 o menos: se puede flotar) */
	static function minDrop( h : HeroStats, v0 : Float ) : Float {
		var n = Std.int(ServerAnticheat.HOVER_TIME * HeroStats.FPS);
		var worst = -1e9;
		for( vt in THRESHOLDS ) {
			var a = new SimAir(-v0, 1000);
			var zs = [a.z];
			for( _ in 0...60 * HeroStats.FPS ) {
				tick(h, a, a.gravity > vt);
				zs.push(a.z);
				if( a.z < 0 ) break;
			}
			for( i in 0...zs.length - n ) if( zs[i + n] - zs[i] > worst ) worst = zs[i + n] - zs[i];
		}
		return -worst;
	}

	/** el dano mas pequeno al caer de H bloques desde lo alto (sin velocidad), con el jetpack lleno usado lo mejor posible */
	static function bestLanding( h : HeroStats, H : Float ) : Float {
		var best = 1e9;
		for( vt in THRESHOLDS ) {
			if( vt < -0.1 ) continue;
			// empujando todo el rato por encima del umbral, o solo al final (el ultimo 30 %)
			for( late in [false, true] ) {
				var a = new SimAir(0, H);
				var n = 0;
				while( a.z > 0 && n++ < 20000 ) tick(h, a, a.gravity > vt && (!late || a.z < H * 0.3));
				var d = h.fallDamage(a.gravity);
				if( d < best ) best = d;
			}
		}
		return best;
	}

	/** la caida mas baja que mata siempre con la vida llena (infinito: ninguna, el jetpack siempre la frena) */
	static function lethalFall( h : HeroStats ) : Float {
		var lo = 2., hi = 600.;
		if( bestLanding(h, hi) < h.lifeMax ) return Math.POSITIVE_INFINITY;
		while( hi - lo > 0.5 ) {
			var mid = (lo + hi) * 0.5;
			if( bestLanding(h, mid) >= h.lifeMax ) hi = mid else lo = mid;
		}
		return hi;
	}
}

/**
 * Anti-triche del servidor (anadido del port, servidor de Eternaltwin: NodeServer lo enciende; GALAXY55_ANTICHEAT=1 en
 * cualquier otro). El juego lleva el movimiento del jugador y lo cuenta 20 veces por segundo (CState); el inventario, la
 * economia, los contratos y los bloques ya los lleva el servidor. Aqui se comprueba lo que solo dice el cliente, con el cuerpo
 * del jugador (HeroStats: lo que usa el juego, mejoras incluidas; CheatLimits) y margenes que un jugador normal nunca alcanza: la
 * caida libre, el jetpack bien usado y los inversores de gravedad no cuentan nunca (port/headless/NetTest.hx, anticheatTest).
 * En creativo no se mira nada.
 *
 * Nada se bloquea: lo imposible se corrige. Teletransporte, velocidad, vuelo o atravesar bloques: vuelve a donde estaba bien
 * (SCorrect; los demas le ven alli) y lo que manda hasta llegar no cuenta; romper mas deprisa que el laser no rompe ese bloque
 * (nunca suelta nada); una caida que mata o el agua sin aire le matan; su nave no salta; su partida guarda el sitio que ha visto
 * el servidor. Al jugador, "Accion prohibida" abajo. Cada cosa queda en el registro (serveur.log, "anticheat: ...") y en la
 * Administracion (ServerCheatLog); con WARN puntos (se olvidan con el tiempo) se avisa a los moderadores conectados.
 *
 * No se puede impedir ver a traves de las paredes: el juego genera el planeta entero con su semilla.
 */
class ServerAnticheat {

	/** segundos de recorrido que se pueden juntar (lag, mensajes que llegan de golpe) */
	public static inline var BURST = 6.;
	/** un estado que salta mas de esto por encima de lo que podia andar: teletransporte */
	public static inline var TELEPORT = 24.;
	/** margen del recorrido (redondeos, empujones de las paredes) */
	static inline var SLACK = 1.5;
	/** entrar o salir de su nave (teletransportador): como mucho esto de lado */
	public static inline var SHIP_SPAN = 64.;
	/** al volver (reconexion, hangar): cerca de donde estaba */
	static inline var ARRIVAL = 16.;
	/** en el aire durante HOVER_TIME s sin bajar al menos CheatLimits.hoverDrop: vuela */
	public static inline var HOVER_TIME = 8.;
	/** tiempo para que llegue la muerte (CDied) tras lo que mata */
	public static inline var LETHAL_GRACE = 5.;
	/** lo andado dentro de bloques solidos que ya no es quedarse atascado */
	public static inline var NOCLIP = 3.;
	/** el laser: turbo minero (x3) siempre, y un 30 % de margen */
	static inline var TURBO = 3.;
	static inline var MINE_MARGIN = 0.7;
	/** segundos de minado que se pueden juntar (y un bloque entero, si tarda mas) */
	static inline var MINE_BURST = 2.5;
	/** una correccion que el juego no aplica se vuelve a mandar cada RESEND s; llega al estar a BACK bloques de alli */
	static inline var RESEND = 1.5;
	static inline var BACK = 3.;
	/** una misma comprobacion cuenta como mucho una vez cada COOLDOWN s (lo que dura no se suma en cada estado) */
	static inline var COOLDOWN = 3.;
	/** "Accion prohibida" como mucho cada DENIED s */
	static inline var DENIED = 2.;
	/** puntos para avisar a los moderadores; se olvida DECAY por minuto */
	public static inline var WARN = 5.;
	static inline var DECAY = 1.;

	/** la hora (s); las pruebas la llevan ellas (NetTest.anticheatTest: minutos de juego en un momento) */
	public static var clock : Void -> Float = haxe.Timer.stamp;

	public var enabled = false;
	var server : GameServer;
	var scores = new Map<String, { v : Float, at : Float, warned : Float }>();
	/** ultima vez que cada jugador y comprobacion ha contado (COOLDOWN) */
	var pointed = new Map<String, Float>();
	/** el salto mas fuerte de los bloques (BFJump) y de cuantos bloques sale */
	var topJump = 0.;
	var topJumpOf = -1;
	var limitCache = new Map<String, CheatLimits>();
	/** pruebas: lo que se ha contado (comprobacion -> veces) */
	public var counts = new Map<String, Int>();

	public function new( server : GameServer ) {
		this.server = server;
	}

	/** se le mira: no en creativo (lo da el servidor), ni el anfitrion (en el mismo proceso) */
	public inline function watched( s : Session ) : Bool {
		return enabled && !s.local && !s.creative && s.record != null;
	}

	public function track( s : Session ) : CheatTrack {
		if( s.cheat == null ) s.cheat = new CheatTrack();
		return s.cheat;
	}

	/** los limites del cuerpo h (HeroStats.of de la partida): calculados la primera vez (unas decimas de segundo) */
	public function limitsOf( h : HeroStats ) : CheatLimits {
		if( topJumpOf != Block.all.length ) {
			topJumpOf = Block.all.length;
			topJump = 0;
			for( b in Block.all )
				if( b != null )
					for( f in b.flags )
						switch( f ) {
						case BFJump(p): if( p > topJump ) topJump = p;
						default:
						}
		}
		var key = h.key() + "|" + topJump;
		var l = limitCache.get(key);
		if( l == null ) {
			l = new CheatLimits(h, topJump);
			limitCache.set(key, l);
		}
		return l;
	}

	inline function limits( s : Session ) : CheatLimits return limitsOf(HeroStats.of(s.record));

	// ---------------------------------------------------------------- movimiento

	/** distancia en el plano, con la vuelta del planeta */
	static function dist( ax : Float, ay : Float, bx : Float, by : Float, size : Int ) : Float {
		inline function d( a : Float, b : Float ) {
			var v = Math.abs(a - b) % size;
			return v > size * 0.5 ? size - v : v;
		}
		var dx = d(ax, bx), dy = d(ay, by);
		return Math.sqrt(dx * dx + dy * dy);
	}

	static inline function liquid( b : Block ) return b != null && b.hasFlag(BFLiquid);

	/** liquido en el que no se golpea al caer (la arena movediza si) */
	static inline function softLiquid( b : Block ) return liquid(b) && b.k != BMarsQuickSand;

	static inline function cellAt( w : WorldData, x : Float, y : Float, z : Float ) : Block {
		return z < 0 || z >= WorldData.HEIGHT ? null : w.block(Math.floor(x), Math.floor(y), Std.int(z));
	}

	/** puntos bajo los pies: los del juego (a 0.1 del centro) con margen, y mas lejos (0.35) */
	static var FEET = [for( r in [0., 0.12, 0.35] ) for( k in 0...(r == 0 ? 1 : 8) ) { x : Math.cos(k * Math.PI / 4) * r, y : Math.sin(k * Math.PI / 4) * r }];

	/**
	 * pisa algo (o nada en un liquido): un bloque bajo los pies en un radio mayor que el del juego (0.1) y hasta 0.6 por debajo
	 * (la posicion llega con retraso al aterrizar)
	 */
	static function supported( w : WorldData, x : Float, y : Float, z : Float ) : Bool {
		if( liquid(cellAt(w, x, y, z + 0.1)) || liquid(cellAt(w, x, y, z + 0.6)) ) return true;
		for( dz in [0.05, 0.35, 0.6] )
			for( f in FEET )
				if( w.collidePoint(x + f.x, y + f.y, z - dz) ) return true;
		return z < 1;
	}

	/**
	 * sobre un bloque resbaladizo (BFSlippy): alli el juego va mas deprisa cuantas mas imagenes por segundo (GameView.doMove mueve
	 * sin dt), asi que no se mira la velocidad (si los saltos)
	 */
	static function slippy( w : WorldData, x : Float, y : Float, z : Float ) : Bool {
		for( dz in [0.05, 0.35] )
			for( f in FEET ) {
				var b = cellAt(w, x + f.x, y + f.y, z - dz);
				if( b != null && b.hasFlag(BFSlippy) ) return true;
			}
		return false;
	}

	/** algo que cura (BFHeal) alrededor: bajo el agua se puede aguantar mas */
	static function healAround( w : WorldData, x : Float, y : Float, z : Float ) : Bool {
		for( dx in -1...2 ) for( dy in -1...2 ) for( dz in -1...3 ) {
			var b = cellAt(w, x + dx, y + dy, z + dz);
			if( b != null ) for( f in b.flags ) switch( f ) {
				case BFHeal(_): return true;
				default:
			}
		}
		return false;
	}

	/**
	 * un estado nuevo (CState): el que vale. p si es posible; si no, el de donde se le devuelve (los demas le ven alli); null si
	 * no cuenta (lo que manda antes de aplicar una correccion)
	 */
	public function onState( s : Session, p : NetState ) : NetState {
		if( !enabled ) return p;
		var tr = track(s);
		var inst = s.instance;
		if( !watched(s) || inst == null || !inst.ready() || CometRules.isComet(inst.row.biome) || s.clientPlace != WNone ) {
			tr.forget();
			if( s.creative ) tr.fromCreative = true;
			return p;
		}
		var now = clock();
		var w = inst.world, size = w.size;
		var lim = limits(s);
		var ship = p.z >= WorldData.SHIP_Z - 1;
		if( !tr.has ) return arrive(s, tr, p, ship, now, size, lim);
		if( tr.correcting ) {
			// lo que llega antes de que el juego aplique la correccion no cuenta: hasta que vuelve alli (o a su nave, que siempre vale)
			if( ship || (dist(p.x, p.y, tr.x, tr.y, size) <= BACK && Math.abs(p.z - tr.z) <= BACK + 1) ) {
				tr.correcting = false;
				place(tr, p.x, p.y, p.z, now, lim);
				return p;
			}
			if( now - tr.correctAt > RESEND ) {
				// sigue sin aplicarla: otra vez, y vuelve a contar
				tr.correctAt = now;
				flag(s, tr.fixCheck, tr.fixPoints, tr.fixA, tr.fixB);
				s.send(SCorrect(KPlace, tr.x, tr.y, tr.z));
				denied(s);
			}
			return null;
		}
		var dt = now - tr.at;
		if( dt < 0 ) dt = 0;
		var d = dist(tr.x, tr.y, p.x, p.y, size);
		var cap = ship || tr.ship ? lim.ship : lim.walk;
		tr.budget = Math.min(tr.budget + cap * dt, cap * BURST);
		if( ship != tr.ship ) {
			// a su nave se vuelve desde donde sea (al morir, con Mayus+K; en el tutorial sin CDeath); de ella se sale por el
			// teletransportador, justo debajo
			if( !ship && d > SHIP_SPAN ) return correct(s, tr, p, CheatChecks.TELEPORT, 3, d, dt * 1000, tr.x, tr.y, tr.z);
			place(tr, p.x, p.y, p.z, now, lim);
			tr.underSince = -1;
			return p;
		}
		if( d - cap * dt > TELEPORT ) {
			// un solo estado no salta: el juego no recupera el tiempo perdido (0.1 s por imagen como mucho), y lo que llega tarde
			// (lag) llega en tandas de pasos cortos. Lo ahorrado quieto no vale para un salto. En su nave solo cuenta (su capa no
			// se corrige: CShipOffset mueve su mundo)
			if( !ship ) return correct(s, tr, p, CheatChecks.TELEPORT, 3, d, dt * 1000, tr.x, tr.y, tr.z);
			flag(s, CheatChecks.TELEPORT, 3, d, dt * 1000);
			tr.budget = 0;
		} else if( ship || !(slippy(w, p.x, p.y, p.z) || slippy(w, tr.x, tr.y, tr.z)) ) {
			// lo andado sale del presupuesto, que puede quedar en -SLACK (redondeos); pasado eso, demasiado rapido
			tr.budget -= d;
			if( tr.budget < -SLACK ) {
				tr.budget = 0;
				if( !ship ) return correct(s, tr, p, CheatChecks.SPEED, 1, d, dt * 1000, tr.x, tr.y, tr.z);
				flag(s, CheatChecks.SPEED, 1, d, dt * 1000);
			}
		}
		if( !ship ) {
			var fix = body(s, tr, w, p, d, now, lim);
			if( fix != null ) return fix;
		}
		tr.x = p.x;
		tr.y = p.y;
		tr.z = p.z;
		tr.at = now;
		return p;
	}

	/** esta en (x, y, z) de nuevo (llega, sale de su nave, se le devuelve): de pie alli, sin nada pendiente en el aire */
	function place( tr : CheatTrack, x : Float, y : Float, z : Float, now : Float, lim : CheatLimits ) {
		tr.has = true;
		tr.x = tr.groundX = tr.freeX = x;
		tr.y = tr.groundY = tr.freeY = y;
		tr.z = tr.groundZ = tr.freeZ = tr.peakZ = z;
		tr.ship = z >= WorldData.SHIP_Z - 1;
		tr.at = now;
		tr.budget = lim.walk;
		tr.air = false;
		tr.airLog = [];
		tr.embedded = 0;
	}

	/**
	 * lo imposible: cuenta, "Accion prohibida", y vuelve a (x, y, z) (SCorrect); hasta que el juego lo aplica, lo que manda no cuenta.
	 * Devuelve el estado de alli (lo que ven los demas)
	 */
	function correct( s : Session, tr : CheatTrack, p : NetState, check : String, points : Float, a : Float, b : Float, x : Float, y : Float,
			z : Float ) : NetState {
		var now = clock();
		flag(s, check, points, a, b);
		place(tr, x, y, z, now, limits(s));
		tr.correcting = true;
		tr.correctAt = now;
		tr.fixCheck = check;
		tr.fixPoints = points;
		tr.fixA = a;
		tr.fixB = b;
		s.send(SCorrect(KPlace, x, y, z));
		denied(s);
		return { id : p.id, x : x, y : y, z : z, yaw : p.yaw, pitch : p.pitch, flags : p.flags, charge : p.charge, hx : p.hx, hy : p.hy, hz : p.hz };
	}

	/**
	 * primer estado en el planeta: en su nave (al aterrizar), o donde estaba (reconexion: la partida, que guarda lo del servidor).
	 * Si no, vuelve al sitio de su partida (si lo hay en el planeta)
	 */
	function arrive( s : Session, tr : CheatTrack, p : NetState, ship : Bool, now : Float, size : Int, lim : CheatLimits ) : NetState {
		var r = s.record;
		var near = ship || tr.fromCreative;
		tr.fromCreative = false;
		if( !near && tr.anchorX >= 0 && dist(p.x, p.y, tr.anchorX, tr.anchorY, size) <= ARRIVAL ) near = true;
		if( !near && r.px >= 0 && dist(p.x, p.y, r.px, r.py, size) <= ARRIVAL ) near = true;
		if( !near ) {
			if( r.px >= 0 && r.pz < WorldData.SHIP_Z - 1 )
				return correct(s, tr, p, CheatChecks.ARRIVE, 3, dist(p.x, p.y, r.px, r.py, size), 0, r.px, r.py, r.pz);
			flag(s, CheatChecks.ARRIVE, 3, 0, 0);
		}
		place(tr, p.x, p.y, p.z, now, lim);
		tr.underSince = -1;
		return p;
	}

	/** en el planeta (no en su nave): dentro de bloques, en el aire, bajo el agua. Una correccion, o null */
	function body( s : Session, tr : CheatTrack, w : WorldData, p : NetState, d : Float, now : Float, lim : CheatLimits ) : NetState {
		// el cuerpo dentro de algo solido (las paredes del juego lo apartan a 0.45): quedarse atascado no, atravesar si. Vuelve al
		// ultimo sitio fuera
		if( w.collidePoint(p.x, p.y, p.z + 0.6) && w.collidePoint(p.x, p.y, p.z + 1.2) ) {
			tr.embedded += d + Math.abs(p.z - tr.z);
			if( tr.embedded > NOCLIP ) return correct(s, tr, p, CheatChecks.NOCLIP, 2, tr.embedded, 0, tr.freeX, tr.freeY, tr.freeZ);
		} else {
			tr.embedded = 0;
			tr.freeX = p.x;
			tr.freeY = p.y;
			tr.freeZ = p.z;
		}
		var tuto = s.record.tuto != null;
		if( supported(w, p.x, p.y, p.z) ) {
			// aterriza: tras una caida que mata, la muerte debe llegar (no en un liquido; si en la arena movediza)
			if( tr.air && !tuto && tr.peakZ - p.z >= lim.lethal && !softLiquid(cellAt(w, p.x, p.y, p.z + 0.1)) && now - tr.deathAt > 2 ) {
				tr.lethalAt = now;
				tr.lethalFall = tr.peakZ - p.z;
			}
			tr.air = false;
			tr.airLog = [];
			tr.groundX = p.x;
			tr.groundY = p.y;
			tr.groundZ = p.z;
			tr.peakZ = p.z;
		} else {
			if( !tr.air ) {
				tr.air = true;
				tr.peakZ = Math.max(tr.z, p.z);
				tr.airLog = [now, p.z];
			}
			if( p.z > tr.peakZ ) tr.peakZ = p.z;
			// vuela: mas alto de lo que dejan el salto, los inversores y el jetpack lleno, o demasiado tiempo sin caer. Vuelve al suelo
			if( tr.peakZ - tr.groundZ > lim.rise )
				return correct(s, tr, p, CheatChecks.FLY, 2, tr.peakZ - tr.groundZ, 0, tr.groundX, tr.groundY, tr.groundZ);
			var log = tr.airLog;
			if( now - log[log.length - 2] >= 0.5 ) {
				log.push(now);
				log.push(p.z);
			}
			// la altura de hace HOVER_TIME s (o mas): la mas reciente de las de antes
			var i = log.length - 2;
			var old : Null<Float> = null;
			while( i >= 0 ) {
				if( now - log[i] >= HOVER_TIME ) {
					old = log[i + 1];
					break;
				}
				i -= 2;
			}
			if( i > 0 ) log.splice(0, i);
			if( lim.hoverDrop > 0 && old != null && p.z > old - lim.hoverDrop )
				return correct(s, tr, p, CheatChecks.HOVER, 2, HOVER_TIME, old - p.z, tr.groundX, tr.groundY, tr.groundZ);
		}
		// los ojos (1.5, con margen) bajo un liquido
		if( !tuto && liquid(cellAt(w, p.x, p.y, p.z + 1.3)) && liquid(cellAt(w, p.x, p.y, p.z + 1.6)) ) {
			if( tr.underSince < 0 ) {
				tr.underSince = now;
				tr.healNear = false;
			}
			if( !tr.healNear && healAround(w, p.x, p.y, p.z) ) tr.healNear = true;
		} else
			tr.underSince = -1;
		return null;
	}

	/**
	 * su nave se mueve en el planeta (CShipOffset): pilotando, como mucho CheatLimits.ship. false: salta, se queda donde estaba
	 * (ServerItems no la mueve)
	 */
	public function onShipOffset( s : Session, dx : Int, dy : Int ) : Bool {
		if( !enabled ) return true;
		var tr = track(s);
		var inst = s.instance;
		var now = clock();
		if( watched(s) && tr.hasShip && inst != null && inst.ready() && !CometRules.isComet(inst.row.biome) ) {
			var size = inst.world.size;
			var cap = limits(s).ship;
			var dt = Math.max(0, now - tr.shipAt);
			tr.shipBudget = Math.min(tr.shipBudget + cap * dt, cap * BURST);
			var d = dist(tr.shipX, tr.shipY, dx, dy, size);
			if( d - tr.shipBudget - SLACK * 4 > TELEPORT * 2 ) {
				flag(s, CheatChecks.SHIP, 2, d, 0);
				denied(s);
				tr.shipAt = now;
				return false;
			}
			tr.shipBudget = Math.max(0, tr.shipBudget - d);
		} else
			tr.shipBudget = limits(s).ship;
		tr.hasShip = true;
		tr.shipX = dx;
		tr.shipY = dy;
		tr.shipAt = now;
		return true;
	}

	/** otro planeta (enterRow, leaveInstance): todo de nuevo */
	public function onPlanet( s : Session ) {
		if( s.cheat == null ) return;
		s.cheat.forget();
		s.cheat.anchorX = -1;
		s.cheat.hasShip = false;
		s.cheat.fromCreative = false;
	}

	/** las naves del planeta van a otro sitio (SShipMove): la de cada uno, y quien este dentro, con ella */
	public function onShipMoved( s : Session ) {
		if( s.cheat == null ) return;
		s.cheat.forget();
		s.cheat.hasShip = false;
	}

	/** ha muerto o vuelve a la nave (CDeath, CDied): aparece en su nave, sin nada pendiente */
	public function onDeath( s : Session ) {
		if( s.cheat == null ) return;
		var tr = s.cheat;
		tr.deathAt = clock();
		tr.lethalAt = -1;
		tr.air = false;
		tr.underSince = -1;
		tr.correcting = false;
	}

	// ---------------------------------------------------------------- acciones

	/**
	 * el laser rompe b (CBreak): como mucho al ritmo del juego (HeroStats.minePower), con el turbo minero siempre y la carga que
	 * gastara el servidor (ServerItems.mineCharge). false: demasiado rapido, ese bloque no se rompe (ni suelta nada)
	 */
	public function mine( s : Session, b : Block ) : Bool {
		if( !watched(s) ) return true;
		var tr = track(s);
		var m = b.matter != null ? b.matter : b;
		var req : Null<Float> = b.requiredPower != null ? b.requiredPower : m.requiredPower;
		if( req == null ) req = 1;
		if( req <= 0 ) return true;
		var mult = 1.;
		if( m.quickBreaks != null && s.record.inv != null ) {
			var inv = new Inv(s.record.inv);
			for( c in m.quickBreaks )
				if( inv.hasCharge(c.c) ) {
					mult = c.v;
					break;
				}
		}
		// segundos que tarda como poco (con el margen)
		var least = 1 / HeroStats.of(s.record).minePower(TURBO, mult, req) / HeroStats.FPS;
		var cost = least * MINE_MARGIN;
		var now = clock();
		tr.mine = Math.min(tr.mine + (now - tr.mineAt), Math.max(MINE_BURST, cost));
		tr.mineAt = now;
		if( tr.mine >= cost ) {
			tr.mine -= cost;
			tr.lastBreak = now;
			return true;
		}
		flag(s, CheatChecks.FASTMINE, 1, Math.round((now - tr.lastBreak) * 1000), Math.round(least * 1000));
		denied(s);
		return false;
	}

	/**
	 * la partida que manda (CSaveRecord), antes de tomar su sitio: en el planeta, el que ha visto el servidor (no uno inventado
	 * para aparecer alli al volver; lo de un momento antes se deja, la partida sale con unas decimas de retraso); en el espacio o
	 * en el hangar, el de antes. Empezar en su nave (-1) o estar en ella vale siempre (se aparece dentro)
	 */
	public function recordPlace( s : Session, info : SaveData.SaveInfo, old : SaveData.SaveInfo ) {
		info.fly = false;
		if( !watched(s) || info.px < 0 || info.pz >= WorldData.SHIP_Z - 1 ) return;
		var tr = s.cheat;
		if( s.instance == null || s.clientPlace != WNone ) {
			info.px = old.px;
			info.py = old.py;
			info.pz = old.pz;
			return;
		}
		var p = s.pos;
		if( tr == null || !tr.has || tr.ship || p == null ) return;
		var off = dist(info.px, info.py, p.x, p.y, s.instance.world.size);
		if( off <= 4 && Math.abs(info.pz - p.z) <= 4 ) return;
		// lejos de verdad (no unas decimas de retraso deprisa): inventado
		if( off > TELEPORT * 2 ) flag(s, CheatChecks.SAVE, 1, off, 0);
		info.px = p.x;
		info.py = p.y;
		info.pz = p.z;
	}

	// ---------------------------------------------------------------- cada tick

	public function tick() {
		if( !enabled ) return;
		var now = clock();
		for( s in server.playing() ) {
			var tr = s.cheat;
			if( tr == null || !watched(s) ) continue;
			// lo que mata sin que llegue la muerte (vida u oxigeno sin fin): muere
			if( tr.lethalAt >= 0 && now - tr.lethalAt > LETHAL_GRACE ) {
				tr.lethalAt = -1;
				flag(s, CheatChecks.NOFALL, 4, tr.lethalFall, 0);
				s.send(SCorrect(KFall, 0, 0, 0));
				denied(s);
			}
			if( tr.underSince >= 0 && !tr.healNear && now - tr.underSince > limits(s).drown + LETHAL_GRACE ) {
				var t = now - tr.underSince;
				tr.underSince = now;
				flag(s, CheatChecks.NOAIR, 4, t, 0);
				s.send(SCorrect(KDrown, 0, 0, 0));
				denied(s);
			}
		}
	}

	// ---------------------------------------------------------------- lo que cuenta

	/** los puntos de uid ahora (se olvidan DECAY por minuto) */
	public function score( uid : String ) : Float {
		var sc = scores.get(uid);
		if( sc == null ) return 0;
		var now = clock();
		sc.v = Math.max(0, sc.v - (now - sc.at) / 60 * DECAY);
		sc.at = now;
		return sc.v;
	}

	/** "Accion prohibida", abajo (como mucho cada DENIED s) */
	function denied( s : Session ) {
		var tr = track(s);
		var now = clock();
		if( now - tr.deniedAt < DENIED ) return;
		tr.deniedAt = now;
		s.send(SNotice("ac.denied", []));
	}

	/** algo imposible: puntos, el registro, la Administracion (ServerCheatLog) y, con WARN puntos, los moderadores */
	function flag( s : Session, check : String, points : Float, a : Float, b : Float ) {
		var now = clock();
		var key = s.uid + " " + check;
		var last = pointed.get(key);
		if( last != null && now - last < COOLDOWN ) return;
		pointed.set(key, now);
		counts.set(check, (counts.exists(check) ? counts.get(check) : 0) + 1);
		var sc = scores.get(s.uid);
		if( sc == null ) {
			sc = { v : 0., at : now, warned : -1e9 };
			scores.set(s.uid, sc);
		}
		var v = score(s.uid) + points;
		sc.v = v;
		var inst = s.instance;
		server.files.log("anticheat: " + s.display + " " + check + " (" + english(check, a, b) + (inst != null ? " on " + inst.key : "") + "), "
			+ Std.int(v * 10) / 10 + " points");
		server.cheatLog.add(check, s.display, s.uid, a, b, inst != null ? inst.row.biome : "", inst != null ? inst.key : "");
		if( v >= WARN && now - sc.warned > 600 ) {
			sc.warned = now;
			staffNotice(s, "ac.flag");
		}
	}

	/** las cifras de una deteccion, para serveur.log (en la Administracion: Lang "ac.d.<check>") */
	static function english( check : String, a : Float, b : Float ) : String {
		var na = "" + Math.round(a), nb = "" + Math.round(b);
		if( check == CheatChecks.TELEPORT || check == CheatChecks.SPEED ) return na + " blocks in " + nb + " ms";
		if( check == CheatChecks.ARRIVE ) return na + " blocks from their place";
		if( check == CheatChecks.FLY ) return "rises " + na + " blocks";
		if( check == CheatChecks.HOVER ) return na + " s in the air, " + nb + " blocks down";
		if( check == CheatChecks.NOCLIP ) return na + " blocks inside blocks";
		if( check == CheatChecks.NOFALL ) return "survives a " + na + "-block fall";
		if( check == CheatChecks.NOAIR ) return na + " s under water";
		if( check == CheatChecks.FASTMINE ) return "a block in " + na + " ms (at least " + nb + ")";
		if( check == CheatChecks.SHIP ) return "the ship jumps " + na + " blocks";
		if( check == CheatChecks.SAVE ) return "saved place " + na + " blocks away";
		return na + " " + nb;
	}

	/** a los moderadores y administradores conectados (no al propio jugador) */
	function staffNotice( s : Session, key : String ) {
		for( o in server.playing() ) if( o != s && o.isManager() ) o.send(SNotice(key, [s.display]));
	}
}
