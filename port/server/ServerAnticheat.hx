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
	// en el aire: lo mas alto, el tiempo de juego en el aire (de los estados, como gameTime) y las alturas cada medio segundo de
	// ese tiempo (tiempo, z)
	public var air = false;
	public var peakZ = 0.;
	public var airTime = 0.;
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
	public var correctAt = -100.;
	public var fixCheck = "";
	public var fixPoints = 0.;
	public var fixA = 0.;
	public var fixB = 0.;
	/** adonde se le devolvio la ultima vez (correctAt: la ultima vez que se le mando) */
	public var backX = 0.;
	public var backY = 0.;
	public var backZ = 0.;
	/** ultimo "Accion prohibida" */
	public var deniedAt = -100.;
	/** dano que ha tenido que recibir como poco (caidas, lava, acido, bombas) desde la vida llena, y de que (DeathCause) */
	public var hurt = 0.;
	public var hurtCause = 0;
	/** con los pies en un bloque que hace dano (BFDamage): estados seguidos, su tiempo (gameTime) y los golpes ya contados */
	public var burnRun = 0;
	public var burnTime = 0.;
	public var burnHits = 0;
	/** bajo el agua: estados y su tiempo (gameTime) */
	public var underRun = 0;
	public var underTime = 0.;
	/** lo que se ha movido en el ultimo estado (deprisa, la posicion del servidor no vale para ver: mine) */
	public var lastStep = 0.;
	/** mas dano del que aguanta desde (-1: no) */
	public var hurtAt = -1.;
	/** la muerte pedida (SCorrect de una caida, del agua o del dano) desde (-1: no), y su causa (DeathCause) */
	public var dieAt = -1.;
	public var dieCause = 0;
	/** el servidor le ha matado (el juego no lo hacia): hasta que aparece en su nave, lo que manda no cuenta y no toca nada */
	public var dead = false;
	/** ultima vez con un turbo minero cerca, y ultimo bloque roto que no se veia */
	public var turboAt = -100.;
	public var sightAt = -100.;
	/** ultimo bloque que no se le ha dejado romper: el juego lo ha quitado de su copia un momento y puede haber entrado en el */
	public var refusedAt = -100.;

	public function new() {}

	/** deja de contar (otro planeta, una cometa, el creativo): recuerda donde estaba en el planeta */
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
		correctAt = -100;
		hurt = 0;
		burnRun = burnHits = 0;
		hurtAt = -1;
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
	/** el dano mas pequeno de una caida de FALL_STEP * i bloques o mas (hasta la que mata), para fallHurt */
	var falls : Array<Float> = [];

	/** margenes: velocidades, subida, bajada en el aire, caida, agua */
	static inline var SPEED_MARGIN = 1.35;
	static inline var SHIP_MARGIN = 1.45;
	static inline var RISE_MARGIN = 1.45;
	static inline var HOVER_MARGIN = 0.45;
	static inline var LETHAL_MARGIN = 1.25;
	static inline var DROWN_MARGIN = 1.4;
	/** caidas que no matan: de FALL_STEP en FALL_STEP bloques, y se cuenta FALL_SHARE del dano (con la altura entre LETHAL_MARGIN) */
	static inline var FALL_STEP = 2;
	static inline var FALL_SHARE = 0.6;

	/** topJump: el salto mas fuerte de los bloques (BFJump, el inversor de gravedad) */
	public function new( h : HeroStats, topJump : Float ) {
		hero = h;
		walk = h.walk * HeroStats.FPS * SPEED_MARGIN;
		ship = Math.max(h.pilot, h.walk * HeroStats.FPS) * SHIP_MARGIN;
		var up = Math.max(h.jump, topJump);
		rise = maxRise(h, up) * RISE_MARGIN + 1;
		hoverDrop = Math.max(0, Math.min(minDrop(h, h.jump), minDrop(h, up)) * HOVER_MARGIN);
		var lf = lethalFall(h);
		lethal = lf * LETHAL_MARGIN;
		var i = 1;
		while( i * FALL_STEP < Math.min(lf, 200) ) falls.push(bestLanding(h, i++ * FALL_STEP));
		// de cada altura, lo menos de las de encima (mas alto no hace menos dano)
		var k = falls.length - 2;
		while( k >= 0 ) {
			if( falls[k + 1] < falls[k] ) falls[k] = falls[k + 1];
			k--;
		}
		drown = (h.oxygenMax / h.oxygenUse + h.lifeMax / h.drownHit * h.drownEvery) / HeroStats.FPS * DROWN_MARGIN;
	}

	/**
	 * el dano que hace como poco una caida de fall bloques que no mata, con margen: la de una altura LETHAL_MARGIN veces menor
	 * (la posicion llega con retraso), con el jetpack usado lo mejor posible, y solo FALL_SHARE de el
	 */
	public function fallHurt( fall : Float ) : Float {
		var i = Std.int(fall / LETHAL_MARGIN / FALL_STEP) - 1;
		if( i < 0 || falls.length == 0 ) return 0;
		return falls[i < falls.length ? i : falls.length - 1] * FALL_SHARE;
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
 * (SCorrect; los demas le ven alli) y lo que manda hasta llegar no cuenta; romper mas deprisa que el laser, o un bloque que no
 * se ve, no rompe ese bloque (nunca suelta nada); una caida que mata, el agua sin aire o mas dano del que se aguanta le matan (si
 * el juego no lo hace, el servidor: su equipo, y a su nave); su nave no salta; su partida guarda el sitio que ha visto el
 * servidor. Ante la duda, nada: los margenes son los de un jugador normal en el peor caso, y algo mas. Al jugador, "Accion prohibida" abajo. Cada cosa queda en el registro (serveur.log, "anticheat: ...") y en la
 * Administracion (ServerCheatLog); con WARN puntos (se olvidan con el tiempo) se avisa a los moderadores conectados.
 *
 * No se puede impedir ver a traves de las paredes: el juego genera el planeta entero con su semilla.
 */
class ServerAnticheat {

	/** segundos de recorrido que se pueden juntar (lag, mensajes que llegan de golpe) */
	public static inline var BURST = 6.;
	/** un estado que salta mas de esto por encima de lo que podia andar: teletransporte */
	public static inline var TELEPORT = 24.;
	/**
	 * a pie (fuera del hielo), un estado no se mueve mas de esto de lado: el juego manda uno cada 0.05 s y una imagen mueve 0.1 s
	 * como mucho (menos de un bloque andando); lo que llega tarde llega en pasos cortos
	 */
	public static inline var STEP = 4.;
	/**
	 * de un estado al siguiente (o desde el ultimo sitio fuera de los bloques), el cuerpo no recorre mas de esto dentro de bloques
	 * solidos: un bloque (una puerta que se cierra justo detras, uno que alguien pone alli) no cuenta
	 */
	public static inline var PASS = 1.5;
	/** margen del recorrido (redondeos, empujones de las paredes) */
	static inline var SLACK = 1.5;
	/** entrar o salir de su nave (teletransportador): como mucho esto de lado */
	public static inline var SHIP_SPAN = 64.;
	/** al volver (reconexion, hangar): cerca de donde estaba */
	static inline var ARRIVAL = 16.;
	/**
	 * en el aire durante HOVER_TIME s de juego sin bajar al menos CheatLimits.hoverDrop: vuela. Tiempo de juego, de los estados
	 * (cada uno, como mucho GAP_MAX): no la hora a la que llegan. Con imagenes lentas, la pestana parada o la red que retiene los
	 * estados y los entrega de golpe, el juego corre menos que el reloj y se cae menos en ese rato
	 */
	public static inline var HOVER_TIME = 8.;
	/** tiempo para que llegue la muerte (CDied) tras lo que mata */
	public static inline var LETHAL_GRACE = 5.;
	/** lo andado dentro de bloques solidos que ya no es quedarse atascado */
	public static inline var NOCLIP = 3.;
	/** el laser: turbo minero (x3) si hay uno cerca, y un 30 % de margen */
	static inline var TURBO = 3.;
	/** el turbo vale a su radio y TURBO_EXTRA bloques mas de su posicion, y TURBO_KEEP s despues (el juego lo mira con la suya) */
	static inline var TURBO_EXTRA = 3.;
	static inline var TURBO_KEEP = 5.;
	/** tras un bloque que no se le deja romper, REFUSED_GRACE s sin mirar el camino (el juego lo ha quitado un momento) */
	static inline var REFUSED_GRACE = 3.;
	/** un bloque que no se ve cuenta si ya habia otro hace menos de SIGHT_AGAIN s (uno suelto puede ser uno recien puesto) */
	static inline var SIGHT_AGAIN = 10.;
	/** mas dano que su vida por HURT_MARGIN: tiene que haber muerto */
	static inline var HURT_MARGIN = 1.5;
	/** un bloque que hace dano golpea cada BURN_EVERY s (GameView.updateLife: 10 ticks); el juego manda un estado cada 0.05 s o mas */
	static inline var BURN_EVERY = 10. / 32;
	static inline var STATE_EVERY = 0.05;
	/**
	 * el tiempo de juego que cuenta un estado: lo que ha pasado desde el anterior, como mucho GAP_MAX, lo que el juego avanza como
	 * mucho en una imagen (GalaxyApp.update y GameView.update: una imagen lenta, la pestana de fondo o la red que retiene los estados
	 * no hacen correr el juego); seguidos, lo mayor de eso y de STATE_EVERY por estado (lo que llega de golpe tras el lag)
	 */
	static inline var GAP_MAX = 0.1;
	/** tras un paso de mas de esto, no se mira si ve el bloque que rompe (no se sabe bien desde donde) */
	static inline var SIGHT_STEP = 0.8;
	static inline var MINE_MARGIN = 0.7;
	/**
	 * segundos de minado que se pueden juntar (y un bloque entero, si tarda mas). Lo minado durante un corte de la red llega de
	 * golpe: con 2.5, a partir de ~3.6 s a su ritmo (2.5 / MINE_MARGIN) se rechazaban bloques que el juego ya habia quitado; con 4,
	 * hasta ~5.7 s
	 */
	static inline var MINE_BURST = 4.;
	/** una correccion que el juego no aplica se vuelve a mandar cada RESEND s; llega al estar a BACK bloques de alli */
	static inline var RESEND = 1.5;
	static inline var BACK = 3.;
	/**
	 * una correccion puede llegar tarde (lag): un estado de antes de aplicarla, cerca de alli, ya contaba como vuelto, o la que se
	 * le volvio a mandar llega cuando ya habia vuelto y se habia ido. Hasta LATE s despues de mandarla, saltar alli (a LATE_NEAR
	 * bloques como mucho: lo que anda o salta en una imagen antes de mandar el estado) no cuenta
	 */
	public static inline var LATE = 10.;
	static inline var LATE_NEAR = 1.2;
	/** una misma comprobacion cuenta como mucho una vez cada COOLDOWN s (lo que dura no se suma en cada estado) */
	static inline var COOLDOWN = 3.;
	/** "Accion prohibida" como mucho cada DENIED s */
	static inline var DENIED = 2.;
	/** puntos para avisar a los moderadores; se olvida DECAY por minuto */
	public static inline var WARN = 5.;
	static inline var DECAY = 1.;

	/** la hora (s, MonoClock: no salta con la del sistema); las pruebas la llevan ellas (NetTest.anticheatTest: minutos de juego en un momento) */
	public static var clock : Void -> Float = MonoClock.now;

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

	/** de a a b, con la vuelta del planeta */
	static inline function wrapD( v : Float, size : Int ) : Float {
		v %= size;
		return v > size * 0.5 ? v - size : v < -size * 0.5 ? v + size : v;
	}

	static inline function wrapF( v : Float, size : Int ) : Float {
		v %= size;
		return v < 0 ? v + size : v;
	}

	/** lo que recorre el cuerpo (a 0.6 y a 1.2 sobre los pies, los dos) dentro de bloques solidos en linea recta de a a b */
	static function solidRun( w : WorldData, ax : Float, ay : Float, az : Float, bx : Float, by : Float, bz : Float ) : Float {
		var size = w.size;
		var dx = wrapD(bx - ax, size), dy = wrapD(by - ay, size), dz = bz - az;
		var len = Math.sqrt(dx * dx + dy * dy + dz * dz);
		if( len < 0.1 ) return 0;
		var n = Math.ceil(len / 0.1), run = 0.;
		for( i in 1...n ) {
			var t = i / n;
			var x = wrapF(ax + dx * t, size), y = wrapF(ay + dy * t, size), z = az + dz * t;
			if( w.collidePoint(x, y, z + 0.6) && w.collidePoint(x, y, z + 1.2) ) run += len / n;
		}
		return run;
	}

	/** un bloque entero que para el laser (GameView.pick: lo que se apunta, sin caja propia ni dibujo). El agua, las plantas, los
	    bloques a medias (su caja), las escaleras, las placas y los modelos no: el rayo puede pasar por su hueco */
	static function stopsLaser( b : Block ) : Bool {
		return b != null && b.hasProp(PCanPick) && b.size == null && b.type != BTModel && b.type != BTModel2Side && b.type != BTSprite
			&& b.stair < 0 && b.wall < 0 && !b.hasFlag(BFLiquid);
	}

	/** ojos posibles: la posicion llega con retraso (0.3 de lado) y los ojos suben y bajan (1.5, el temblor, los fundidos) */
	static var EYES = [for( o in [[0., 0.], [0.3, 0.], [-0.3, 0.], [0., 0.3], [0., -0.3]] ) for( h in [1.5, 1.3, 1.7] ) { x : o[0], y : o[1], z : h }];
	/** puntos del bloque: su centro, el de cada cara y cerca de cada esquina */
	static var AIMS = [{ x : 0.5, y : 0.5, z : 0.5 }].concat([for( a in 0...3 ) for( v in [0.03, 0.97] ) { x : a == 0 ? v : 0.5, y : a == 1 ? v : 0.5, z : a == 2 ? v : 0.5 }])
		.concat([for( cx in [0.08, 0.92] ) for( cy in [0.08, 0.92] ) for( cz in [0.08, 0.92] ) { x : cx, y : cy, z : cz }]);

	/**
	 * el bloque (x, y, z) se ve desde un jugador en (px, py, pz): algun rayo de alguno de sus ojos posibles (EYES) a algun punto
	 * del bloque (AIMS), recto o con la curvatura del planeta (GameView.pick: World.curve), sin cruzar un bloque que pare el
	 * laser. Ante la duda, se ve
	 */
	static function sees( w : WorldData, px : Float, py : Float, pz : Float, x : Int, y : Int, z : Int ) : Bool {
		var size = w.size;
		var curve = 1.2 / size;
		for( e in EYES ) {
			var ex = px + e.x, ey = py + e.y, ez = pz + e.z;
			var sx = Math.floor(ex), sy = Math.floor(ey), sz = Math.floor(ez);
			for( a in AIMS ) {
				var dx = wrapD(x + a.x - ex, size), dy = wrapD(y + a.y - ey, size), dz = z + a.z - ez;
				var r2 = dx * dx + dy * dy;
				var n = Math.ceil(Math.sqrt(r2 + dz * dz) / 0.1);
				for( c in [0., curve] ) {
					// z(t) = ez + slope * t + r2 * t^2 * c, de los ojos (t = 0) al punto (t = 1)
					var slope = dz - r2 * c;
					var clear = true;
					for( i in 1...n ) {
						var t = i / n;
						var cx = Math.floor(ex + dx * t), cy = Math.floor(ey + dy * t), cz = Math.floor(ez + slope * t + r2 * t * t * c);
						if( cx == sx && cy == sy && cz == sz ) continue;
						var wx = ((cx % size) + size) % size, wy = ((cy % size) + size) % size;
						if( wx == x && wy == y && cz == z ) break;
						if( cz < 0 || cz >= WorldData.HEIGHT ) continue;
						if( stopsLaser(w.block(wx, wy, cz)) ) {
							clear = false;
							break;
						}
					}
					if( clear ) return true;
				}
			}
		}
		return false;
	}

	/**
	 * tiempo de juego de run estados seguidos que han tardado time (cada uno, como mucho GAP_MAX): lo mayor de los dos. El juego
	 * manda un estado cada STATE_EVERY s o mas de su tiempo, aunque lleguen de golpe; parado, no manda nada
	 */
	static inline function gameTime( run : Int, time : Float ) : Float {
		return Math.max((run - 1) * STATE_EVERY, time);
	}

	/** dano que ha tenido que recibir; con mas que su vida por HURT_MARGIN, tiene que morir (tick) */
	function hurt( tr : CheatTrack, dmg : Float, cause : DeathCause, now : Float, lim : CheatLimits ) {
		tr.hurt += dmg;
		tr.hurtCause = cause;
		if( tr.hurtAt < 0 && tr.hurt >= lim.hero.lifeMax * HURT_MARGIN ) tr.hurtAt = now;
	}

	/** el servidor le hace dano (una bomba: ServerItems, SHit) */
	public function onHurt( s : Session, dmg : Float, cause : DeathCause ) {
		if( !watched(s) || s.cheat == null || !s.cheat.has || s.cheat.ship || dmg <= 0 ) return;
		hurt(s.cheat, dmg, cause, clock(), limits(s));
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
	 * no cuenta (lo que manda antes de aplicar una correccion). Del hangar y de la nave nodriza no llega ninguno (ServerWorlds.away):
	 * no se olvida donde estaba, y al volver se sigue desde alli
	 */
	public function onState( s : Session, p : NetState ) : NetState {
		if( !enabled ) return p;
		var tr = track(s);
		var inst = s.instance;
		if( !watched(s) || inst == null || !inst.ready() || CometRules.isComet(inst.row.biome) ) {
			tr.forget();
			if( s.creative ) tr.fromCreative = true;
			return p;
		}
		var now = clock();
		var w = inst.world, size = w.size;
		var lim = limits(s);
		var ship = p.z >= WorldData.SHIP_Z - 1;
		if( tr.dead ) {
			// muerto por el servidor: hasta que aparece en su nave, lo que manda no cuenta
			if( !ship ) return null;
			tr.dead = false;
			place(tr, p.x, p.y, p.z, now, lim);
			return p;
		}
		if( !tr.has ) return arrive(s, tr, p, ship, now, size, lim);
		if( tr.correcting ) {
			// lo que llega antes de que el juego aplique la correccion no cuenta: hasta que vuelve alli (o a su nave, que siempre vale)
			if( ship || (dist(p.x, p.y, tr.x, tr.y, size) <= BACK && Math.abs(p.z - tr.z) <= BACK + 1) ) {
				// lo que debia de su presupuesto (demasiado deprisa) lo sigue debiendo, y paga lo que se aparta de alli
				var owed = Math.min(tr.budget + lim.walk * (now - tr.at), lim.walk * BURST) - dist(p.x, p.y, tr.x, tr.y, size);
				tr.correcting = false;
				place(tr, p.x, p.y, p.z, now, lim);
				if( !ship ) tr.budget = owed;
				return p;
			}
			if( now - tr.correctAt > RESEND ) {
				// Rejoindre (joinMoved): lo ha llevado el servidor, no era trampa; si el juego tarda en aplicarlo, vale donde este
				if( tr.fixCheck == "" ) {
					tr.correcting = false;
					place(tr, p.x, p.y, p.z, now, lim);
					return p;
				}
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
		if( !ship && d > SLACK && now - tr.correctAt <= LATE && dist(p.x, p.y, tr.backX, tr.backY, size) <= LATE_NEAR
				&& Math.abs(p.z - tr.backZ) <= LATE_NEAR ) {
			// la correccion que llega tarde (LATE): el juego salta adonde se le devolvio. Ni teletransporte ni lo andado
			var owed = tr.budget;
			place(tr, p.x, p.y, p.z, now, lim);
			tr.budget = owed;
			return p;
		}
		if( ship != tr.ship ) {
			// a su nave se vuelve desde donde sea (al morir, con Mayus+K; en el tutorial sin CDeath); de ella se sale por el
			// teletransportador, justo debajo
			if( !ship && d > SHIP_SPAN ) return correct(s, tr, p, CheatChecks.TELEPORT, 3, d, dt * 1000, tr.x, tr.y, tr.z);
			place(tr, p.x, p.y, p.z, now, lim);
			tr.underSince = -1;
			return p;
		}
		var slip = !ship && (slippy(w, p.x, p.y, p.z) || slippy(w, tr.x, tr.y, tr.z));
		// a pie un estado no salta; en el hielo el juego va mas deprisa cuantas mas imagenes por segundo: alli solo TELEPORT
		if( !ship && !slip && d > Math.max(STEP, lim.walk * 0.5) ) return correct(s, tr, p, CheatChecks.TELEPORT, 3, d, dt * 1000, tr.x, tr.y, tr.z);
		if( d - cap * dt > TELEPORT ) {
			// un solo estado no salta: el juego no recupera el tiempo perdido (0.1 s por imagen como mucho), y lo que llega tarde
			// (lag) llega en tandas de pasos cortos. Lo ahorrado quieto no vale para un salto. En su nave solo cuenta (su capa no
			// se corrige: CShipOffset mueve su mundo)
			if( !ship ) return correct(s, tr, p, CheatChecks.TELEPORT, 3, d, dt * 1000, tr.x, tr.y, tr.z);
			flag(s, CheatChecks.TELEPORT, 3, d, dt * 1000);
			tr.budget = 0;
		} else if( !slip ) {
			// lo andado sale del presupuesto, que puede quedar en -SLACK (redondeos); pasado eso, demasiado rapido: ese paso no se da
			// (vuelve a donde estaba) y lo que debe se queda (la correccion no le da mas: no va mas deprisa que el limite)
			tr.budget -= d;
			if( tr.budget < -SLACK ) {
				var owed = tr.budget + d;
				if( !ship ) {
					var fix = correct(s, tr, p, CheatChecks.SPEED, 1, d, dt * 1000, tr.x, tr.y, tr.z);
					tr.budget = owed;
					return fix;
				}
				tr.budget = owed;
				flag(s, CheatChecks.SPEED, 1, d, dt * 1000);
			}
		}
		if( !ship ) {
			var fix = body(s, tr, w, p, d, Math.min(dt, GAP_MAX), now, lim);
			if( fix != null ) return fix;
		}
		tr.lastStep = d + Math.abs(p.z - tr.z);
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
		tr.lastStep = 0;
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
		tr.backX = x;
		tr.backY = y;
		tr.backZ = z;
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
	function body( s : Session, tr : CheatTrack, w : WorldData, p : NetState, d : Float, gap : Float, now : Float, lim : CheatLimits ) : NetState {
		// el cuerpo dentro de algo solido (las paredes del juego lo apartan a 0.45): quedarse atascado no, atravesar si. Vuelve al
		// ultimo sitio fuera
		if( w.collidePoint(p.x, p.y, p.z + 0.6) && w.collidePoint(p.x, p.y, p.z + 1.2) ) {
			tr.embedded += d + Math.abs(p.z - tr.z);
			if( tr.embedded > NOCLIP ) return correct(s, tr, p, CheatChecks.NOCLIP, 2, tr.embedded, 0, tr.freeX, tr.freeY, tr.freeZ);
		} else {
			// el camino desde el ultimo sitio fuera de los bloques: una pared o un suelo atravesados de un paso, o de varios cortos
			// (no justo despues de un bloque que no se le ha dejado romper: el juego lo ha quitado de su copia hasta saberlo)
			var from = tr.embedded > 0;
			var fx = from ? tr.freeX : tr.x, fy = from ? tr.freeY : tr.y, fz = from ? tr.freeZ : tr.z;
			var run = now - tr.refusedAt < REFUSED_GRACE ? 0 : solidRun(w, fx, fy, fz, p.x, p.y, p.z);
			if( run > PASS ) return correct(s, tr, p, CheatChecks.NOCLIP, 2, run, 0, fx, fy, fz);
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
			} else if( tr.air && !tuto && !softLiquid(cellAt(w, p.x, p.y, p.z + 0.1)) && now - tr.deathAt > 2 ) {
				// una caida que no mata tambien hace dano (GameView.fallImpact)
				var dmg = lim.fallHurt(tr.peakZ - p.z);
				if( dmg > 0 ) hurt(tr, dmg, DFall, now, lim);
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
				tr.airTime = 0;
				tr.airLog = [0, p.z];
			} else
				tr.airTime += gap;
			if( p.z > tr.peakZ ) tr.peakZ = p.z;
			// vuela: mas alto de lo que dejan el salto, los inversores y el jetpack lleno, o demasiado tiempo sin caer. Vuelve al suelo
			if( tr.peakZ - tr.groundZ > lim.rise )
				return correct(s, tr, p, CheatChecks.FLY, 2, tr.peakZ - tr.groundZ, 0, tr.groundX, tr.groundY, tr.groundZ);
			var log = tr.airLog, t = tr.airTime;
			if( t - log[log.length - 2] >= 0.5 ) {
				log.push(t);
				log.push(p.z);
			}
			// la altura de hace HOVER_TIME s de juego (o mas): la mas reciente de las de antes
			var i = log.length - 2;
			var old : Null<Float> = null;
			while( i >= 0 ) {
				if( t - log[i] >= HOVER_TIME ) {
					old = log[i + 1];
					break;
				}
				i -= 2;
			}
			if( i > 0 ) log.splice(0, i);
			if( lim.hoverDrop > 0 && old != null && p.z > old - lim.hoverDrop )
				return correct(s, tr, p, CheatChecks.HOVER, 2, HOVER_TIME, old - p.z, tr.groundX, tr.groundY, tr.groundZ);
		}
		// los pies en un bloque que hace dano (lava, agua acida...): un golpe cada BURN_EVERY s seguidos de tiempo de juego (gameTime);
		// algo que cura cerca lo borra todo
		var feet = cellAt(w, p.x, p.y, p.z + 0.1);
		var burn = DeathCause.damageOf(feet);
		if( burn > 0 && !tuto ) {
			if( tr.burnRun++ == 0 ) tr.burnTime = 0 else tr.burnTime += gap;
			var hits = Std.int(gameTime(tr.burnRun, tr.burnTime) / BURN_EVERY);
			if( hits > tr.burnHits ) {
				hurt(tr, burn * (hits - tr.burnHits), DeathCause.ofBlock(feet), now, lim);
				tr.burnHits = hits;
			}
		} else {
			tr.burnRun = tr.burnHits = 0;
			tr.burnTime = 0;
		}
		if( tr.hurt > 0 && healAround(w, p.x, p.y, p.z) ) {
			tr.hurt = 0;
			tr.hurtAt = -1;
		}
		// los ojos (1.5, con margen) bajo un liquido
		if( !tuto && liquid(cellAt(w, p.x, p.y, p.z + 1.3)) && liquid(cellAt(w, p.x, p.y, p.z + 1.6)) ) {
			if( tr.underSince < 0 ) {
				tr.underSince = now;
				tr.healNear = false;
				tr.underRun = 0;
				tr.underTime = 0;
			} else
				tr.underTime += gap;
			tr.underRun++;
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

	/**
	 * Rejoindre (ServerWorlds.staffJoin): llega a pie a (x, y) junto al jugador (SJoinSpot), no en su nave: su primer estado alli
	 * vale (arrive, como cerca de donde estaba). Despues de enterRow (onPlanet lo olvida)
	 */
	public function joinAt( s : Session, x : Float, y : Float ) {
		var tr = track(s);
		tr.anchorX = x;
		tr.anchorY = y;
	}

	/**
	 * Rejoindre (ServerWorlds.joinArrived): el servidor lo lleva a (x, y, z) junto al jugador, que se ha ido mientras llegaba
	 * (SJoinSpot otra vez). No es trampa: hasta que el juego lo aplica lo que manda no cuenta, como tras una correccion pero sin
	 * contarla ni avisar ("Accion prohibida"); si tarda mas de RESEND, vale donde este, y saltar alli despues tampoco cuenta (LATE)
	 */
	public function joinMoved( s : Session, x : Float, y : Float, z : Float ) {
		var tr = track(s);
		if( !enabled || !watched(s) || !tr.has ) {
			joinAt(s, x, y);
			return;
		}
		var now = clock();
		place(tr, x, y, z, now, limits(s));
		tr.correcting = true;
		tr.correctAt = now;
		tr.fixCheck = "";
		tr.fixPoints = 0;
		tr.backX = x;
		tr.backY = y;
		tr.backZ = z;
	}

	/** otro planeta (enterRow, leaveInstance): todo de nuevo */
	public function onPlanet( s : Session ) {
		if( s.cheat == null ) return;
		s.cheat.forget();
		s.cheat.anchorX = -1;
		s.cheat.hasShip = false;
		s.cheat.fromCreative = false;
		s.cheat.dead = false;
		s.cheat.dieAt = -1;
	}

	/** las naves del planeta van a otro sitio (SShipMove): la de cada uno, y quien este dentro, con ella */
	public function onShipMoved( s : Session ) {
		if( s.cheat == null ) return;
		s.cheat.forget();
		s.cheat.hasShip = false;
	}

	/**
	 * ha muerto o vuelve a la nave (CDeath, CDied): aparece en su nave, sin nada pendiente. false: ya le ha matado el servidor
	 * (su muerte llega tarde), no otra vez
	 */
	public function onDeath( s : Session ) : Bool {
		if( s.cheat == null ) return true;
		var tr = s.cheat;
		if( tr.dead ) return false;
		tr.deathAt = clock();
		tr.lethalAt = -1;
		tr.air = false;
		tr.underSince = -1;
		tr.correcting = false;
		tr.dieAt = -1;
		tr.hurt = 0;
		tr.hurtAt = -1;
		tr.burnRun = tr.burnHits = 0;
		return true;
	}

	/** muerto por el servidor y aun no en su nave: no toca nada (ServerWorlds.near, ServerItems) */
	public inline function dead( s : Session ) : Bool {
		return s.cheat != null && s.cheat.dead;
	}

	// ---------------------------------------------------------------- acciones

	/**
	 * el laser rompe b en (x, y, z) (CBreak): como mucho al ritmo del juego (HeroStats.minePower), con el turbo minero si hay
	 * uno cerca y la carga que gastara el servidor (ServerItems.mineCharge), y un bloque que se ve (sees). false: ese bloque no se
	 * rompe (ni suelta nada)
	 */
	public function mine( s : Session, b : Block, x : Int, y : Int, z : Int ) : Bool {
		if( !watched(s) ) return true;
		var tr = track(s);
		var m = b; // la dureza y la carga salen de la familia del propio bloque (Block.resolveMining), no de su matter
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
		var now = clock();
		var inst = s.instance, p = s.pos;
		if( inst != null && p != null && inst.process.turboNear(p.x, p.y, p.z + 0.75, TURBO_EXTRA) ) tr.turboAt = now;
		// segundos que tarda como poco (con el margen)
		var least = 1 / HeroStats.of(s.record).minePower(now - tr.turboAt <= TURBO_KEEP ? TURBO : 1, mult, req) / HeroStats.FPS;
		var cost = least * MINE_MARGIN;
		tr.mine = Math.min(tr.mine + (now - tr.mineAt), Math.max(MINE_BURST, cost));
		tr.mineAt = now;
		if( tr.mine >= cost ) {
			tr.mine -= cost;
			// no se sabe bien donde esta mientras se le corrige: alli no se mira
			if( !tr.correcting && tr.lastStep <= SIGHT_STEP && inst != null && p != null && !sees(inst.world, p.x, p.y, p.z, x, y, z) ) {
				if( now - tr.sightAt < SIGHT_AGAIN )
					flag(s, CheatChecks.SIGHT, 1, dist(p.x, p.y, x + 0.5, y + 0.5, inst.world.size), 0);
				tr.sightAt = now;
				tr.refusedAt = now;
				denied(s);
				return false;
			}
			tr.lastBreak = now;
			return true;
		}
		flag(s, CheatChecks.FASTMINE, 1, Math.round((now - tr.lastBreak) * 1000), Math.round(least * 1000));
		tr.refusedAt = now;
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
			if( tr.dead ) continue;
			if( tr.dieAt >= 0 ) {
				// la muerte pedida no llega (el juego no la aplica): la aplica el servidor
				if( now - tr.dieAt > LETHAL_GRACE ) kill(s, tr, now);
				continue;
			}
			// lo que mata sin que llegue la muerte (vida u oxigeno sin fin): muere
			if( tr.lethalAt >= 0 && now - tr.lethalAt > LETHAL_GRACE ) {
				tr.lethalAt = -1;
				flag(s, CheatChecks.NOFALL, 4, tr.lethalFall, 0);
				orderDeath(s, tr, KFall, DFall, now);
			} else if( tr.hurtAt >= 0 && now - tr.hurtAt > LETHAL_GRACE ) {
				tr.hurtAt = -1;
				flag(s, CheatChecks.NOHURT, 4, tr.hurt, limits(s).hero.lifeMax);
				orderDeath(s, tr, KHurt, tr.hurtCause, now);
			} else if( tr.underSince >= 0 && !tr.healNear && gameTime(tr.underRun, tr.underTime) > limits(s).drown + LETHAL_GRACE ) {
				// el tiempo bajo el agua es el del juego (estados): con el juego parado no se ahoga
				var t = gameTime(tr.underRun, tr.underTime);
				tr.underSince = now;
				tr.underRun = 0;
				tr.underTime = 0;
				flag(s, CheatChecks.NOAIR, 4, t, 0);
				orderDeath(s, tr, KDrown, DDrown, now);
			}
		}
	}

	/** que muera (SCorrect): el juego lo hace y lo dice (CDied, CDeath); si no, el servidor tras LETHAL_GRACE s (kill) */
	function orderDeath( s : Session, tr : CheatTrack, kind : CorrectKind, cause : DeathCause, now : Float ) {
		tr.dieAt = now;
		tr.dieCause = cause;
		s.send(SCorrect(kind, kind == KHurt ? (cause : Int) : 0, 0, 0));
		denied(s);
	}

	/**
	 * el juego no aplica la muerte: la aplica el servidor (ServerItems.forceDeath: su equipo como al morir, el aviso). Hasta que
	 * aparece en su nave, lo que manda no cuenta y no toca nada (dead)
	 */
	function kill( s : Session, tr : CheatTrack, now : Float ) {
		var cause : DeathCause = tr.dieCause;
		tr.dieAt = -1;
		server.files.log("anticheat: " + s.display + " dies by the server (the game did not apply it)");
		server.worlds.items.forceDeath(s, cause);
		tr.dead = true;
		tr.correcting = false;
		tr.deathAt = now;
		tr.lethalAt = -1;
		tr.underSince = -1;
		tr.air = false;
		tr.hurt = 0;
		tr.hurtAt = -1;
		tr.burnRun = tr.burnHits = 0;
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
		if( check == CheatChecks.NOHURT ) return na + " damage with " + nb + " life";
		if( check == CheatChecks.SIGHT ) return "a hidden block " + na + " blocks away";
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
