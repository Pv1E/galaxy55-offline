import Common;
import Msg;
import GameServer.Session;

/** lo que el anti-triche sabe de un jugador (ServerAnticheat): su ultima posicion, el aire, el agua, el laser y las esperas */
class CheatTrack {
	/** hay una posicion de este planeta con la que comparar */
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
	/** pequenos excesos de velocidad (lag): se olvidan solos; solo muchos seguidos cuentan */
	public var strikes = 0.;
	/** donde estaba antes de dejar de contar (hangar, nave nodriza): al volver puede aparecer alli */
	public var anchorX = -1.;
	public var anchorY = -1.;
	/** venia del creativo (alli va donde quiere): su primer sitio despues vale */
	public var fromCreative = false;
	// en el aire: a que altura dejo el suelo (o la ultima vez contada), lo mas alto y las alturas cada medio segundo (hora, z)
	public var air = false;
	public var groundZ = 0.;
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
	/** el laser: segundos de minado que le quedan (se llenan con el tiempo) y bloques rechazados por ir demasiado rapido */
	public var mine = 0.;
	public var mineAt = 0.;
	public var mineRefused = 0;
	/** sin romper, poner, recoger ni usar nada hasta esta hora (tras un movimiento imposible) */
	public var holdUntil = 0.;

	public function new() {}

	/** otro planeta, o vuelve tras el hangar o el creativo: nada que comparar con lo de antes */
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
		strikes = 0;
	}
}

/**
 * Anti-triche del servidor (anadido del port, servidor de Eternaltwin: NodeServer lo enciende; GALAXY55_ANTICHEAT=1 en
 * cualquier otro). El juego lleva el movimiento del jugador y lo cuenta 20 veces por segundo (CState); el inventario, la
 * economia, los contratos y los bloques ya los lleva el servidor. Aqui se comprueba lo que solo dice el cliente, con la fisica
 * del juego (GameView.doMove) y margenes que un jugador normal nunca alcanza: la caida libre, el jetpack bien usado y los
 * inversores de gravedad no cuentan nunca (port/headless/NetTest.hx, anticheatTest, los prueba con la misma fisica).
 *
 * Nunca se le devuelve a un sitio (sin rollback): un movimiento imposible da puntos y, unos segundos, no se rompe, pone, recoge
 * ni usa nada; romper demasiado rapido no rompe ese bloque. Los puntos se olvidan con el tiempo; con KICK, fuera (se puede
 * volver: prohibir es cosa de los moderadores, que lo ven en el chat). Todo queda en serveur.log ("anticheat: ...").
 *
 * No se puede impedir ver a traves de las paredes: el juego genera el planeta entero con su semilla.
 */
class ServerAnticheat {

	/** andando: 0.15 bloques por tick de 1/32 s (4.8 bloques/s); se deja 6.5 */
	public static inline var WALK_SPEED = 6.5;
	/** en su nave, pilotando: 18 bloques/s y andar dentro; se deja 26 */
	public static inline var SHIP_SPEED = 26.;
	/** segundos de recorrido que se pueden juntar (lag, mensajes que llegan de golpe) */
	public static inline var BURST = 6.;
	/** un salto de mas de esto por encima de lo que podia andar: teletransporte */
	public static inline var TELEPORT = 24.;
	/** margen de cada estado (redondeos, empujones de las paredes) */
	static inline var SLACK = 1.5;
	/** entrar o salir de su nave (teletransportador): como mucho esto de lado */
	public static inline var SHIP_SPAN = 64.;
	/** al volver (reconexion, hangar): cerca de donde estaba */
	static inline var ARRIVAL = 16.;
	/**
	 * subida maxima desde el ultimo suelo: el inversor de gravedad (0.6) y el jetpack lleno dan 19.3 bloques (NetTest); se deja
	 * 28. maxRise lo recalcula con los saltos de los bloques del servidor
	 */
	public static inline var MAX_RISE = 28.;
	/** en el aire durante HOVER_TIME s sin bajar al menos HOVER_DROP: vuela (con el jetpack se baja 55 bloques en 8 s como poco) */
	public static inline var HOVER_TIME = 8.;
	public static inline var HOVER_DROP = 25.;
	/** caida desde lo mas alto que mata siempre, se use como se use el jetpack (40 bloques: 112 de dano con la vida a 100) */
	public static inline var LETHAL_FALL = 50.;
	/** con los ojos bajo el agua: 31 s de oxigeno y 12.5 s para perder la vida; se deja 60 */
	public static inline var DROWN = 60.;
	/** tiempo para que llegue la muerte (CDeath) tras lo que mata */
	static inline var LETHAL_GRACE = 5.;
	/** lo andado dentro de bloques solidos que ya no es quedarse atascado */
	public static inline var NOCLIP = 3.;
	/** el laser: turbo minero (x3) siempre, y un 30 % de margen */
	static inline var TURBO = 3.;
	static inline var MINE_MARGIN = 0.7;
	/** segundos de minado que se pueden juntar */
	static inline var MINE_BURST = 2.5;
	/** sin acciones tras un movimiento imposible */
	public static inline var HOLD = 5.;
	/** una misma comprobacion da puntos como mucho una vez cada COOLDOWN s (lo que dura no se suma en cada estado) */
	static inline var COOLDOWN = 3.;
	/** puntos: aviso a los moderadores, fuera; se olvida DECAY por minuto */
	public static inline var WARN = 5.;
	public static inline var KICK = 10.;
	static inline var DECAY = 1.;

	/** la hora (s); las pruebas la llevan ellas (NetTest.anticheatTest: minutos de juego en un momento) */
	public static var clock : Void -> Float = haxe.Timer.stamp;

	public var enabled = false;
	var server : GameServer;
	var scores = new Map<String, { v : Float, at : Float, warned : Float }>();
	/** ultima linea del registro de cada jugador y comprobacion (una cada 10 s como mucho), y ultimos puntos (COOLDOWN) */
	var logged = new Map<String, Float>();
	var pointed = new Map<String, Float>();
	var maxRise = MAX_RISE;
	/** pruebas: lo que se ha contado (comprobacion -> veces) */
	public var counts = new Map<String, Int>();

	public function new( server : GameServer ) {
		this.server = server;
		// el salto mas fuerte de los bloques (BFJump): v^2 / (2 * 0.009) con el jetpack, y el mismo margen
		var top = 0.23;
		for( b in Block.all )
			if( b != null )
				for( f in b.flags )
					switch( f ) {
					case BFJump(p): if( p > top ) top = p;
					default:
					}
		maxRise = Math.max(MAX_RISE, top * top / 0.018 * 1.45);
	}

	/** se le mira: no en creativo (lo da el servidor), ni el anfitrion (en el mismo proceso) */
	public inline function watched( s : Session ) : Bool {
		return enabled && !s.local && !s.creative && s.record != null;
	}

	public function track( s : Session ) : CheatTrack {
		if( s.cheat == null ) s.cheat = new CheatTrack();
		return s.cheat;
	}

	/** puede romper, poner, recoger o usar (no justo tras un movimiento imposible) */
	public function canAct( s : Session ) : Bool {
		return !watched(s) || s.cheat == null || clock() >= s.cheat.holdUntil;
	}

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

	/** un estado nuevo (CState) en un planeta: se compara con el anterior; nunca se cambia */
	public function onState( s : Session, p : NetState ) {
		if( !enabled ) return;
		var tr = track(s);
		var inst = s.instance;
		if( !watched(s) || inst == null || !inst.ready() || CometRules.isComet(inst.row.biome) || s.clientPlace != WNone ) {
			tr.forget();
			if( s.creative ) tr.fromCreative = true;
			return;
		}
		var now = clock();
		var w = inst.world, size = w.size;
		var ship = p.z >= WorldData.SHIP_Z - 1;
		if( !tr.has ) {
			arrive(s, tr, p, ship, now, size);
			return;
		}
		var dt = now - tr.at;
		if( dt < 0 ) dt = 0;
		var d = dist(tr.x, tr.y, p.x, p.y, size);
		var cap = ship || tr.ship ? SHIP_SPEED : WALK_SPEED;
		tr.budget = Math.min(tr.budget + cap * dt, cap * BURST);
		tr.strikes = Math.max(0, tr.strikes - dt / 5);
		if( ship != tr.ship ) {
			// a su nave se vuelve desde donde sea (al morir, con Mayus+K; en el tutorial sin CDeath); de ella se sale por el
			// teletransportador, justo debajo
			if( !ship && d > SHIP_SPAN ) flag(s, "teleport", 3, Std.int(d) + " blocks out of the ship");
			tr.air = false;
			tr.embedded = 0;
			tr.underSince = -1;
		} else if( d - cap * dt > TELEPORT ) {
			// un solo estado no salta: el juego no recupera el tiempo perdido (0.1 s por imagen como mucho), y lo que llega tarde
			// (lag) llega en tandas de pasos cortos. Lo ahorrado quieto no vale para un salto
			flag(s, "teleport", 3, Std.int(d) + " blocks in " + Std.int(dt * 1000) + " ms");
			tr.budget = 0;
		} else {
			// lo andado sale del presupuesto, que puede quedar en -SLACK (redondeos); pasado eso, demasiado rapido
			tr.budget -= d;
			if( tr.budget < -SLACK ) {
				var over = -tr.budget - SLACK;
				if( over > TELEPORT ) flag(s, "teleport", 3, Std.int(d) + " blocks in " + Std.int(dt * 1000) + " ms");
				else if( ++tr.strikes >= 4 ) {
					tr.strikes = 0;
					flag(s, "speed", 1, "faster than " + WALK_SPEED + " blocks/s for several seconds");
				}
				tr.budget = 0;
			}
		}
		// en su nave solo cuenta la velocidad (pilotando) y por donde sale; CShipOffset es el origen de su mundo, no donde esta
		if( !ship && !tr.ship ) body(s, tr, w, p, d, now);
		tr.x = p.x;
		tr.y = p.y;
		tr.z = p.z;
		tr.ship = ship;
		tr.at = now;
	}

	/** primer estado en el planeta: en su nave (al aterrizar), o donde estaba (reconexion: la partida, que guarda lo del servidor) */
	function arrive( s : Session, tr : CheatTrack, p : NetState, ship : Bool, now : Float, size : Int ) {
		var r = s.record;
		var near = ship || tr.fromCreative;
		tr.fromCreative = false;
		if( !near && tr.anchorX >= 0 && dist(p.x, p.y, tr.anchorX, tr.anchorY, size) <= ARRIVAL ) near = true;
		if( !near && r.px >= 0 && dist(p.x, p.y, r.px, r.py, size) <= ARRIVAL ) near = true;
		if( !near ) flag(s, "teleport", 3, "arrives " + Std.int(p.x) + "," + Std.int(p.y) + " instead of the ship or the saved place");
		tr.has = true;
		tr.x = p.x;
		tr.y = p.y;
		tr.z = p.z;
		tr.ship = ship;
		tr.at = now;
		tr.budget = WALK_SPEED;
		tr.air = false;
		tr.embedded = 0;
		tr.underSince = -1;
	}

	/** en el planeta (no en su nave): dentro de bloques, en el aire, bajo el agua */
	function body( s : Session, tr : CheatTrack, w : WorldData, p : NetState, d : Float, now : Float ) {
		// el cuerpo dentro de algo solido (las paredes del juego lo apartan a 0.45): quedarse atascado no, atravesar si
		if( w.collidePoint(p.x, p.y, p.z + 0.6) && w.collidePoint(p.x, p.y, p.z + 1.2) ) {
			tr.embedded += d + Math.abs(p.z - tr.z);
			if( tr.embedded > NOCLIP ) {
				flag(s, "noclip", 2, "walks " + Std.int(tr.embedded) + " blocks inside solid blocks");
				tr.embedded = 0;
			}
		} else
			tr.embedded = 0;
		var tuto = s.record.tuto != null;
		if( supported(w, p.x, p.y, p.z) ) {
			// aterriza: tras una caida que mata, la muerte debe llegar (no en un liquido; si en la arena movediza)
			if( tr.air && !tuto && tr.peakZ - p.z >= LETHAL_FALL && !softLiquid(cellAt(w, p.x, p.y, p.z + 0.1))
				&& now - tr.deathAt > 2 ) {
				tr.lethalAt = now;
				tr.lethalFall = tr.peakZ - p.z;
			}
			tr.air = false;
			tr.airLog = [];
			tr.groundZ = p.z;
			tr.peakZ = p.z;
		} else {
			if( !tr.air ) {
				tr.air = true;
				tr.groundZ = tr.z;
				tr.peakZ = Math.max(tr.z, p.z);
				tr.airLog = [now, p.z];
			}
			if( p.z > tr.peakZ ) tr.peakZ = p.z;
			// contado, se vuelve a contar si sigue (otro tanto mas arriba, otros HOVER_TIME s en el aire)
			if( tr.peakZ - tr.groundZ > maxRise ) {
				flag(s, "fly", 2, "rises " + Std.int(tr.peakZ - tr.groundZ) + " blocks above the last ground");
				tr.groundZ = tr.peakZ;
			}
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
			if( old != null && p.z > old - HOVER_DROP ) {
				flag(s, "fly", 2, "stays " + Std.int(HOVER_TIME) + " s in the air without falling");
				tr.airLog = [now, p.z];
			}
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
	}

	/** su nave se mueve en el planeta (CShipOffset): pilotando, como mucho SHIP_SPEED */
	public function onShipOffset( s : Session, dx : Int, dy : Int ) {
		if( !enabled ) return;
		var tr = track(s);
		var inst = s.instance;
		var now = clock();
		if( watched(s) && tr.hasShip && inst != null && inst.ready() && !CometRules.isComet(inst.row.biome) ) {
			var size = inst.world.size;
			var dt = Math.max(0, now - tr.shipAt);
			tr.shipBudget = Math.min(tr.shipBudget + SHIP_SPEED * dt, SHIP_SPEED * BURST);
			var d = dist(tr.shipX, tr.shipY, dx, dy, size);
			tr.shipBudget -= d;
			if( tr.shipBudget < -SLACK * 4 ) {
				if( -tr.shipBudget - SLACK * 4 > TELEPORT * 2 ) flag(s, "ship", 2, "the ship jumps " + Std.int(d) + " blocks");
				tr.shipBudget = 0;
			}
		} else
			tr.shipBudget = SHIP_SPEED;
		tr.hasShip = true;
		tr.shipX = dx;
		tr.shipY = dy;
		tr.shipAt = now;
	}

	/** otro planeta (enterRow, leaveInstance), o el punto de aterrizaje ha cambiado (SShipMove): todo de nuevo */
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

	/** ha muerto o vuelve a la nave (CDeath, CDied) */
	public function onDeath( s : Session ) {
		if( s.cheat == null ) return;
		var tr = s.cheat;
		tr.deathAt = clock();
		tr.lethalAt = -1;
		tr.air = false;
		tr.underSince = -1;
	}

	// ---------------------------------------------------------------- acciones

	/**
	 * el laser rompe b (CBreak): como mucho al ritmo del juego (GameView.mine: req * 40 / potencia ticks de 1/32 s), con el turbo
	 * minero siempre y la carga que gastara el servidor (ServerItems.mineCharge). false: demasiado rapido, ese bloque no se rompe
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
		var cost = req * 40 / (TURBO * mult) / 32 * MINE_MARGIN;
		var now = clock();
		tr.mine = Math.min(tr.mine + (now - tr.mineAt), MINE_BURST);
		tr.mineAt = now;
		if( tr.mine >= cost ) {
			tr.mine -= cost;
			return true;
		}
		if( ++tr.mineRefused >= 5 ) {
			tr.mineRefused = 0;
			flag(s, "fastmine", 1, "breaks blocks faster than the laser", false);
		}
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
		if( dist(info.px, info.py, p.x, p.y, s.instance.world.size) <= 4 && Math.abs(info.pz - p.z) <= 4 ) return;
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
			// lo que mata sin que llegue la muerte: vida u oxigeno sin fin
			if( tr.lethalAt >= 0 && now - tr.lethalAt > LETHAL_GRACE ) {
				tr.lethalAt = -1;
				if( tr.deathAt < now - LETHAL_GRACE - 2 ) flag(s, "nofall", 4, "survives a fall of " + Std.int(tr.lethalFall) + " blocks");
			}
			if( tr.underSince >= 0 && !tr.healNear && now - tr.underSince > DROWN + LETHAL_GRACE ) {
				tr.underSince = now;
				flag(s, "noair", 4, "stays more than " + Std.int(DROWN) + " s under water");
			}
		}
	}

	// ---------------------------------------------------------------- puntos

	/** los puntos de uid ahora (se olvidan DECAY por minuto) */
	public function score( uid : String ) : Float {
		var sc = scores.get(uid);
		if( sc == null ) return 0;
		var now = clock();
		sc.v = Math.max(0, sc.v - (now - sc.at) / 60 * DECAY);
		sc.at = now;
		return sc.v;
	}

	/** algo imposible: puntos, unos segundos sin acciones (hold), el registro, los moderadores y, con KICK, fuera */
	function flag( s : Session, check : String, points : Float, detail : String, hold = true ) {
		var now = clock();
		if( hold ) track(s).holdUntil = now + HOLD;
		var key = s.uid + " " + check;
		var lastPoints = pointed.get(key);
		if( lastPoints != null && now - lastPoints < COOLDOWN ) return;
		pointed.set(key, now);
		counts.set(check, (counts.exists(check) ? counts.get(check) : 0) + 1);
		var sc = scores.get(s.uid);
		if( sc == null ) {
			sc = { v : 0., at : now, warned : -1e9 };
			scores.set(s.uid, sc);
		}
		var v = score(s.uid) + points;
		sc.v = v;
		var last = logged.get(key);
		var where = s.instance != null ? " on " + s.instance.key : "";
		if( last == null || now - last >= 10 || v >= KICK ) {
			logged.set(key, now);
			server.files.log("anticheat: " + s.display + " " + check + " (" + detail + where + "), " + Std.int(v * 10) / 10 + " points");
		}
		if( v >= KICK ) {
			// al volver empieza con la mitad: otra vez lo mismo y fuera antes
			sc.v = KICK / 2;
			server.files.log("anticheat: " + s.display + " kicked (" + check + ")");
			staffNotice(s, "ac.kick");
			server.cheatKick(s, check);
		} else if( v >= WARN && now - sc.warned > 600 ) {
			sc.warned = now;
			staffNotice(s, "ac.flag");
		}
	}

	/** a los moderadores y administradores conectados (no al propio jugador) */
	function staffNotice( s : Session, key : String ) {
		for( o in server.playing() ) if( o != s && o.isManager() ) o.send(SNotice(key, [s.display]));
	}
}
