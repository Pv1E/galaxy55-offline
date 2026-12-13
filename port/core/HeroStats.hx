import SaveData.SaveInfo;

/** lo que cambia en el aire (GameView: gravity > 0 cae, jetpack de 0 a 1) */
typedef HeroAir = { var gravity : Float; var jetpack : Float; }

/**
 * El cuerpo del jugador (anadido del port): con lo que el juego lo mueve (GameView: doMove, el salto, el jetpack, la vida, el
 * oxigeno, el laser, el pilotaje) y con lo que el anti-triche del servidor (ServerAnticheat) calcula lo posible. Unidades del
 * original: bloques y ticks (1 tick = 1/32 s). Los valores son los del original.
 * Una mejora del cuerpo (un jetpack que dura mas, mas vida u oxigeno, andar o excavar mas deprisa: EscorpUpgrades,
 * SaveInfo.upgradeLevels) solo cambia `of`: el juego la usa y los limites del servidor la siguen solos. Las formulas que dependen
 * de estos valores (en el aire, el dano de una caida, la potencia del laser) estan aqui por lo mismo: el servidor simula
 * exactamente lo que hace el juego. Al cambiar una, se cambia aqui.
 */
class HeroStats {

	/** ticks por segundo */
	public static inline var FPS = 32;

	/** andar: bloques por tick a toda velocidad (avanzar, de lado o en diagonal; el teclado y el mando juntos no suman) */
	public var walk = 0.15;
	/** impulso del salto (gravity = -jump) */
	public var jump = 0.23;
	/** gravedad por tick y velocidad de caida maxima (bloques por tick) */
	public var gravity = 0.014;
	public var maxFall = 0.9;
	/** jetpack (combustible de 0 a 1): gasto por tick empujando; empuje cayendo (dividido por (1 + |g|)^2) y subiendo */
	public var jetUse = 0.02;
	public var jetFall = 0.025;
	public var jetRise = 0.005;
	/** lo que se recupera por tick sin empujar, en veces jetUse: en el aire, nadando y en el suelo; y de golpe al aterrizar */
	public var jetAir = 0.2;
	public var jetSwim = 0.7;
	public var jetGround = 7.;
	public var jetLand = 0.3;
	/** vida y oxigeno maximos; oxigeno gastado por tick nadando y recuperado fuera del agua */
	public var lifeMax = 100.;
	public var oxygenMax = 100.;
	public var oxygenUse = 0.1;
	public var oxygenBack = 0.5;
	/** sin oxigeno: drownHit de dano cada drownEvery ticks */
	public var drownHit = 1.;
	public var drownEvery = 4.;
	/** caida: sin dano hasta safeFall de maxFall; despues 1 + (x * fallHurt)^2, con x de 0 a 1 entre safeFall y maxFall */
	public var safeFall = 0.4;
	public var fallHurt = 15.;
	/** multiplicador del laser (1 = el del original) */
	public var laser = 1.;
	/** pilotando la nave: bloques por segundo a toda velocidad */
	public var pilot = 18.;

	public function new() {}

	static var BASE = new HeroStats();

	/**
	 * el cuerpo de una partida (info null: el del original). Hoy el mismo para todos; una mejora del cuerpo se lee aqui
	 * (EscorpUpgrades.level(info, ...)) en una copia de BASE. El juego lo vuelve a pedir en cada imagen y el servidor en cada
	 * comprobacion: una mejora comprada vale enseguida en los dos
	 */
	public static function of( info : SaveInfo ) : HeroStats {
		return BASE;
	}

	/** lo que distingue un cuerpo de otro (ServerAnticheat guarda sus limites con esta clave) */
	public function key() : String {
		return [walk, jump, gravity, maxFall, jetUse, jetFall, jetRise, jetAir, jetSwim, jetGround, jetLand, lifeMax, oxygenMax, oxygenUse,
			oxygenBack, drownHit, drownEvery, safeFall, fallHurt, laser, pilot].join(",");
	}

	/**
	 * en el aire, un paso de dt ticks (GameView.doMove sin los pies en el suelo): el jetpack y la gravedad de a. Devuelve true si
	 * el jetpack empuja
	 */
	public function airStep( a : HeroAir, dt : Float, useJetpack : Bool, swimming : Bool ) : Bool {
		var thrust = false;
		if( useJetpack ) {
			if( a.jetpack > 0 ) {
				thrust = true;
				a.jetpack -= jetUse * dt;
				if( a.gravity > -0.05 )
					a.gravity += -(jetFall / Math.pow(1 + Math.abs(a.gravity), 2)) * dt; // cayendo
				else
					a.gravity += -jetRise * dt; // subiendo
			}
		} else
			a.jetpack += jetUse * (swimming ? jetSwim : jetAir) * dt;
		if( swimming ) {
			a.gravity += 0.005 * dt;
			if( a.gravity > 0.07 ) a.gravity *= Math.pow(0.95, dt);
		} else {
			a.gravity += gravity * dt;
			if( a.gravity > maxFall ) a.gravity = maxFall;
		}
		return thrust;
	}

	/** lo fuerte que es aterrizar cayendo a g: 0 sin dano, 1 a la velocidad maxima (GameView.fallImpact) */
	public function fallPower( g : Float ) : Float {
		var p = g / maxFall;
		return p <= safeFall ? 0 : (p - safeFall) / (1 - safeFall);
	}

	/** el dano de aterrizar cayendo a g (0: ninguno) */
	public function fallDamage( g : Float ) : Float {
		var p = fallPower(g);
		return p <= 0 ? 0 : 1 + Math.pow(p * fallHurt, 2);
	}

	/**
	 * lo que avanza el laser en un tick sobre un bloque de dureza req (GameView.mine; se rompe al llegar a 1): miningPower 3 cerca
	 * de un turbo minero, charge el multiplicador de la carga usada (quickBreaks) y 4 en una zona de sintetizador
	 */
	public function minePower( miningPower : Float, charge : Float, req : Float ) : Float {
		return laser * miningPower * charge / (req * MINE_TICKS);
	}

	/**
	 * La unica conversion dureza <-> segundos: un bloque de dureza req (el power de DataGen.FAMILIES) se rompe en
	 * req x MINE_TICKS / FPS = 1.25 x req segundos sin bonus (turbo minero: / 3, sintetizador y hangar: / 4)
	 */
	public static inline var MINE_TICKS = 40;
	public static inline function mineSeconds( req : Float ) : Float return req * MINE_TICKS / FPS;
	public static inline function minePowerOfSeconds( seconds : Float ) : Float return seconds * FPS / MINE_TICKS;
}
