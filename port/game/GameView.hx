import Common;
import SaveData.SaveInfo;
import DeathDrops;
import DeathCause;

/** Bloque apuntado: (x,y,z) el bloque que se golpea, (tx,ty,tz) la celda libre delante de el, (hx,hy,hz) el punto de impacto. */
typedef Select = {
	var x : Int;
	var y : Int;
	var z : Int;
	var b : Block;
	var tx : Int;
	var ty : Int;
	var tz : Int;
	var hx : Float;
	var hy : Float;
	var hz : Float;
	var power : Float;
}

/** fundido de color de pantalla (GameView.fadeFX) */
typedef FadeFX = { t : Float, col : Int, speed : Float, alpha : Null<Float -> Float>, done : Void -> Void, lock : Bool, dz : Float };

/**
	Una partida en curso: el jugador en primera persona sobre un World.

	La fisica es una copia fiel de ent/Hero.hx y Game.moveHero del juego original: misma gravedad,
	salto, jetpack, sondas de colision de pies, cabeza y paredes, velocidades y unidad de tiempo
	(tmod: 1 unidad = 1/32 s). No hay boton de correr: en el original solo existe caminar despacio (X).
**/
class GameView {

	/** unidades de tiempo del juego (mt.Timer.wantedFPS) */
	static inline var FPS = 32.;
	/** altura normal de los ojos (Hero.viewZ = 1.5); la de ahora es viewZ */
	public static inline var VIEW_Z = 1.5;
	/** colision de cabeza (cambio del port): puntos alrededor del centro y su radio, que cubre el plano cercano de la camara
	    (llega a unos 0.18 del ojo a 70 grados) */
	static inline var HEAD_POINTS = 8;
	static inline var HEAD_RADIUS = 0.2;
	/** hueco minimo entre la camara y el bloque de encima: algo mas que su plano cercano (zNear = 0.1) */
	static inline var CAMERA_GAP = 0.12;
	/** con los pies en la arena movediza todo va a 0.3 (Hero.doMove: dt *= 0.3) */
	static inline var SAND_SLOW = 0.3;
	/** escalon mas alto que se sube andando (cambio del port, canStepOn): media altura, la de una dalle */
	static inline var STEP_UP = 0.5;

	public var world(default, null) : World;
	public var info(default, null) : SaveInfo;

	// posicion y vista (Hero.x/y/z, angle, angleZ)
	public var px = 0.;
	public var py = 0.;
	public var pz = 0.;
	public var yaw = 0.;
	public var pitch = 0.;
	/** altura de los ojos sobre los pies (Hero.viewZ): baja y sube con los fundidos y el teletransportador (updateViewZ) */
	public var viewZ = VIEW_Z;
	public var playSeconds = 0.;

	// excavar y colocar (Game.checkAction)
	public var inv(default, null) : Inv;
	public var select : Select;
	public var laserActive = false;
	public var canBreak = true;
	public var laserCharge : Null<ChargeKind>;
	/** Hero.miningPower: 3 cerca de un turbo minero (WorldProcess.updateTrack), si no 1 */
	public var miningPower(get, never) : Float;
	inline function get_miningPower() return process.miningPower;
	/** modo creativo (anadido nuestro): bloques sin limite, rotura instantanea y jetpack infinito. Es el modo en curso: una
	    partida creada en creativo puede pasar a supervivencia y volver (setSurvival); lo de la partida va con info.creative */
	public var creative(default, null) = false;
	/** --editnodriza: la nave nodriza se puede editar (en creativo) y al salir se guarda en mothership.bin */
	public static var editMother = Sys.args().indexOf("--editnodriza") >= 0;
	var actionPause = 0.;
	var activatePending : Select;
	/** se apunta al ordenador del sintetizador: el clic lo usa aunque haya un bloque en la mano (Fx lo resalta como con la mano vacia) */
	public var synthAimed(default, null) = false;
	var actionWait = false;
	var armed = false;
	/** casilla con la que se excava con la mano vacia mientras el boton sigue pulsado (-1: ninguna); ver handBlock */
	var digSlot = -1;
	/** tmod acumulado para los trozos del laser (laserParts) */
	var laserPartsTime = 0.;
	public var drops : Drops;
	var fx : Fx;
	var parts : Parts;
	var hand : Hand;
	/** Process.hx del original: agua y lava que fluyen, hierba, anclas... */
	public var process : WorldProcess;
	/** partida multijugador (anadido del port): manda lo que hace el jugador y aplica lo que llega; null en solo */
	public var net : NetGame;
	/** la nave: el jugador empieza dentro y baja al planeta por el teletransportador (Game.placeShip) */
	public var ship(default, null) : Ship;
	/** progreso del teletransporte (Hero.enteringShip): -1 = recien llegado, 0..1.5 = entrando; a 1.5 se transporta */
	public var enteringShip = -1.;

	// estado fisico (Hero)
	public var gravity = 0.;
	/** el cuerpo (HeroStats.of: velocidades, jetpack, vida, oxigeno, laser), el de la partida en cada imagen */
	public var hero(default, null) : HeroStats = HeroStats.of(null);
	/** combustible del jetpack, de 0 a 1 (Hero.jetpack) */
	public var jetpack = 0.;
	public var swimming = false;
	public var standingBlock : Block;
	/** true mientras el jetpack empuja (para el brillo del casco) */
	public var thrusting(default, null) = false;
	/** true si el raton gobierna la vista; si no, los cursores giran (Game.drag.active) */
	public var mouseLook = true;
	/** Game.actionKeys: false con la cantina abierta (Chest.onOpen): se anda y se mira, pero no se salta ni se usa el jetpack,
	    el laser, la activacion ni las teclas de casilla. Cambio del port: las flechas tampoco mueven, son de la ventana */
	public var actionKeys = true;

	// vaiven del casco y de la camara (Game.walkBobbing, bobbingX, bobbingY)
	public var walking = false;
	public var walkBobbing = 0.;
	public var bobX = 0.;
	public var bobY = 0.;
	public var turnSpeed = 0.;
	/** temblor de la camara y del HUD (Game.shake): sube al romper un bloque y al caer, baja 0.01 por tmod, maximo 1.5.
	    La bomba antigua lo pone a 1 (Process.onActivate: game.shake = 1) */
	public var shake = 0.;
	/** subida o bajada de la camara de este fotograma por el temblor */
	public var shakeZ(default, null) = 0.;

	var pushPower = 0.;
	var walkingSlow = false;
	var oldSpeedX = 0.;
	var oldSpeedY = 0.;
	var stun = 0.;
	/** los pies estaban en la arena movediza en el paso anterior de doMove */
	var inSand = false;

	// vida y oxigeno (Hero.life, Hero.oxygen): de 0 a hero.lifeMax y hero.oxygenMax (100). En creativo no se recibe dano ni se
	// gasta oxigeno
	public var life = 100.;
	public var oxygen = 100.;
	var damageRecover = 0.;
	var healRecover = 0.;
	/** fundido de color de pantalla (Game.fadeFX): golpe en rojo, curacion en azul, muerte en rojo y Mayus+K en blanco hasta
	    volver a la nave. t va de 0 a 1 (+ tmod * speed / 200); alpha(t) da la opacidad (null = t); lock: sin controles mientras dura;
	    dz: cuanto bajan los ojos al acabar (negativo: suben) */
	public var fadeFX : FadeFX;

	public inline function onGround() return standingBlock != null;
	var s3d : h3d.scene.Scene;

	/** shipWorld: el mundo de la nave ya construido en la pantalla de carga (Ship.prepare) */
	public function new( s3d : h3d.scene.Scene, world : World, info : SaveInfo, atlas : h3d.mat.Texture, ?shipWorld : World ) {
		this.s3d = s3d;
		this.world = world;
		this.info = info;
		hero = HeroStats.of(info);
		playSeconds = info.playSeconds;
		// Game.init: con la vida a 0 se vuelve a la nave (hero.hit(0)); aqui directamente con la vida llena
		life = info.life != null && info.life > 0 ? info.life : hero.lifeMax;
		creative = (info.creative == true && info.survival != true) || Sys.args().indexOf("--creative") >= 0 || (editMother && info.mothership == true);
		inv = new Inv(info.inv != null ? Inv.copy(info.inv) : Inv.defaults());
		// solo pruebas: --inv=BIron,BGlass,... llena el inventario con esos bloques
		for( a in Sys.args() )
			if( StringTools.startsWith(a, "--inv=") ) {
				inv.inv.t = [];
				for( nm in a.substr(6).split(",") )
					inv.inv.t.push({ k : Type.enumIndex(Type.createEnum(BlockKind, nm)), n : 5 });
				while( inv.inv.t.length < 10 ) inv.inv.t.push(null);
			}
		// Base de datos ESCorp: lo que tienes o te llega queda recuperado (Kubindex)
		inv.onContent = function() Kubindex.scan(info, inv.inv);
		Kubindex.scan(info, inv.inv);
		drops = new Drops(world, atlas);
		signs = new SignTexts(world);
		signs.onStale = forgetSign;
		loadSigns();
		process = new WorldProcess(world, (x, y, z, b) -> breakBlock(x, y, z, b, true));
		process.lavaBombFn = lavaBomb;
		fx = new Fx(world, atlas);
		parts = new Parts(world, atlas);
		hand = new Hand(world, atlas);
		if( info.mothership == true ) {
			// nave nodriza del robot comerciante: se aparece en la primera bahia
			Mothership.data();
			var b = Mothership.spawnAt != null ? Mothership.spawnAt : Mothership.bay(0);
			px = b.x + 0.5;
			py = b.y + 0.5;
			pz = b.z;
			// sobre el teletransportador de tu nave, aparcada en tu plaza
			var s = Mothership.shipSpawn;
			if( s != null ) {
				px = s.x;
				py = s.y;
				pz = s.z;
			}
			yaw = Math.PI / 2;
			pitch = 0;
			// partida guardada dentro de la nodriza: donde estaba (GalaxyApp.finishLoading). Solo dentro de este mundo (un servidor roto
			// u hostil): fuera, voxel solo da una vuelta y se leia fuera de las celdas en cada imagen (en el navegador el juego se paraba)
			var at = info.inMother;
			if( at != null && !(at.x >= 0 && at.x < world.size && at.y >= 0 && at.y < world.size && at.z >= 0 && at.z < WorldData.HEIGHT) )
				at = info.inMother = null;
			if( at != null ) {
				px = at.x;
				py = at.y;
				pz = at.z;
				yaw = angleDiff(at.yaw);
				pitch = at.pitch;
				clampPitch();
				info.inMother = null;
			}
			// robots (añadido del port): el comerciante del puesto y los drones
			for( r in Mothership.robots ) {
				var drone = r.k >= 4;
				robots.push(new Robot(world, atlas, drone ? Robot.DRONE : Robot.MERCHANT, r.x + 0.5, r.y + 0.5, r.z, drone ? 0 : r.k * Math.PI / 2));
			}
			return;
		}
		if( info.hangar == true ) {
			// hangar (EditShip): el cobertizo con la nave; sin la nave colgada encima
			hangar = new Hangar(world);
			// el proceso del mundo sigue (soportes, detalles, hierba) sin transformaciones (EditShip: process.allowTransforms = false)
			// y, cambio del port, sin mover liquidos
			process.allowTransforms = false;
			process.allowFlow = false;
			hangarCheck();
			var sp = Hangar.spawn();
			px = sp.x;
			py = sp.y;
			pz = sp.z;
			yaw = 0;
			pitch = -0.1;
			enteringShip = -1;
			return;
		}
		ship = new Ship(world, atlas, s3d, info.shipEdits, Hangar.currentShip(info), info.shipAt, shipWorld);
		ship.initCrafts(this);
		if( info.px < 0 ) {
			// partida nueva: se empieza dentro de la nave, encima del teletransportador
			gotoShip(true);
			pitch = -0.25;
		} else if( info.life != null && info.life <= 0 ) {
			// guardada con la vida a 0 (durante el fundido de la muerte): de vuelta en la nave, como hero.hit(0) en Game.init
			gotoShip(true);
		} else if( !Math.isFinite(info.px) || !Math.isFinite(info.py) || !Math.isFinite(info.pz) ) {
			// anadido del port: un sitio que no es un numero: en la nave
			gotoShip(true);
		} else {
			// anadido del port: el sitio dentro de este mundo. El planeta da la vuelta, pero voxel solo una vez: una partida del
			// servidor en el espacio carga su planeta con el sitio de otro mas grande (el de otro jugador, antes de que el servidor
			// dejara de guardarlo) y leia fuera de las celdas en cada imagen: la carga se quedaba parada
			var s = world.size;
			px = ((info.px % s) + s) % s;
			py = ((info.py % s) + s) % s;
			pz = info.pz;
			// cambio del port: -PI..PI (las partidas de antes lo guardaban sin limite; en multijugador un yaw muy grande cerraba la
			// conexion, Msg.readState)
			yaw = angleDiff(info.yaw);
			pitch = info.pitch;
			clampPitch();
			// anadido del port: si el sitio guardado ha quedado dentro de algo solido (una partida migrada con la tabla que no era, un
			// planeta que ahora se genera distinto), el jugador sube a la superficie
			var ix = Math.floor(px), iy = Math.floor(py), iz = Math.floor(pz);
			var stuck = world.solid(ix, iy, iz) || world.solid(ix, iy, iz + 1);
			// anadido del port: guardada dentro de la nave (en multijugador el servidor guarda el ultimo estado, tambien a bordo:
			// ServerWorlds.keepPlace), que ya no esta alli: el propietario del planeta la ha movido pilotando, o se piloto sin guardar
			// despues. Se vuelve a ella, encima del teletransportador, en su planeta o en el de otro; antes aparecia en el aire de su
			// sitio viejo y caia al suelo
			if( pz >= World.SHIP_Z - 1 && (stuck || !world.inShip(px, py, pz)) ) gotoShip(true);
			else if( stuck ) pz = world.topCollide(ix, iy) + 0.01;
		}
		// el equipo dejado aqui al morir o con Mayus+K, en el planeta o la cometa y en la nave
		DeathDropsPlay.spawnAll(this);
	}

	/** mercado del robot comerciante (se crea al abrir la tienda por primera vez) */
	public var market(get, null) : Market;
	function get_market() {
		if( market == null ) {
			if( info.credits == null ) info.credits = Market.START_CREDITS;
			market = new Market(info.market);
			info.market = market.info;
		}
		market.advance(playSeconds);
		return market;
	}

	/** hangar (null fuera de el) y lo que se avisa al salir */
	public var hangar(default, null) : Hangar;
	public var hangarValid(default, null) = false;
	public var hangarChanged(default, null) = false;
	public var onHangarExit : Void -> Void;
	var hangarTime = 0.;
	var hangarNext = 0.;

	/** EditShip.checkShip: valida la nave y lo dice en el mensaje de abajo */
	function hangarCheck() {
		hangarValid = hangar.check();
		hangarMsg = hangarValid ? Lang.t("hangar.ship_valid").split("%speed%").join("" + hangar.speed) : Lang.t("hangar." + hangar.error);
		// una cantina con algo dentro en una zona del sintetizador de a bordo: una nave nueva la quitaria con su contenido (ShipChests)
		if( hangarValid && hangarSynth != null )
			for( k in hangarSynth.keys() )
				if( !ShipChests.isEmpty(ShipChests.find(info.chests, k)) ) {
					hangarValid = false;
					hangarMsg = Lang.t("hangar.chest_synth");
					break;
				}
	}

	/**
	 * cantinas puestas a bordo en las zonas del sintetizador (ShipChests.inCraftZones, al entrar en el hangar): el hangar no las
	 * tiene y una nave nueva las quitaria. Con algo dentro, la nave no se guarda
	 */
	var hangarSynth : Map<String, Bool>;

	public function setHangarSynth( m : Map<String, Bool> ) {
		hangarSynth = m;
		if( hangar != null ) hangarCheck();
	}
	var hangarMsg = "";
	/**
	 * aviso (ya traducido) de un bloque que no se puede poner (Hangar.forbidden, hangarRule; en la nave, Tutorial.synthRule) y
	 * cuanto le queda en pantalla
	 */
	var hangarRefused : String;
	/** reglas del hangar durante el tutorial (Tutorial.hangarRule): (poner, x, y, z, bloque) -> aviso, o null si se puede */
	public var hangarRule : Bool -> Int -> Int -> Int -> Block -> String;
	var hangarRefusedTime = 0.;
	/** se acaba de poner un bloque y el boton sigue pulsado: lo siguiente que se apunte no avisa (la celda de al lado no es un error) */
	var placedHold = false;

	function hangarUpdate( tmod : Float ) {
		hangarTime += tmod;
		if( hangarTime >= hangarNext ) {
			hangarNext = hangarTime + 15;
			hangarCheck();
		}
		if( hangarValid && hangar.spawnCell != null && world.lightAt(hangar.spawnCell.x, hangar.spawnCell.y, hangar.spawnCell.z + 1) == 0 ) {
			hangarValid = false;
			hangarMsg = Lang.t("hangar.no_spawn_light");
		}
		// lo que no se puede poner (cambio del port): se avisa en rojo un momento, como los errores del hangar del original
		if( hangarRefusedTime > 0 ) hangarRefusedTime -= tmod;
		messageRed = hangarRefusedTime > 0;
		message = messageRed ? hangarRefused : (hangarTime < 400 ? Lang.t("hangar.help") : hangarMsg);
		// salir por las casillas de teletransporte (EditShip.update)
		if( standingBlock != null && standingBlock.k == BShipEntry ) {
			if( enteringShip >= 0 ) {
				enteringShip += tmod * 0.03;
				if( enteringShip > 1 ) {
					enteringShip = -1;
					if( onHangarExit != null ) onHangarExit();
				}
			}
		} else {
			if( enteringShip > 0 ) enteringShip -= tmod * .1;
			if( enteringShip < 0 ) enteringShip = 0;
		}
	}

	/** la nave editada (comprimida) */
	public function hangarShip() return Hangar.shipBytes(world);

	/** Estado actual para guardar. */
	public function toInfo() : SaveInfo {
		info.px = px;
		info.py = py;
		info.pz = pz;
		info.yaw = angleDiff(yaw);
		info.pitch = pitch;
		info.life = life;
		info.fly = false;
		info.playSeconds = playSeconds;
		info.inv = Inv.copy(inv.inv);
		info.edits = world.editsFlat();
		if( ship != null ) info.shipEdits = ship.world.editsFlat();
		// anadido del port: el sitio donde se dejo la nave pilotandola; a mitad de vuelo, el sitio en que aterrizaria ahora, con el
		// jugador movido lo mismo (asi no aparece dentro de una pared ni fuera de la nave al cargar). Sin sitio guardado, el del
		// aterrizaje (World.shipPlace): asi ya no depende del terreno de despues (las partidas de antes lo guardan la primera vez)
		if( ship != null && (ship.moved || info.shipAt == null) ) info.shipAt = { x : ship.x, y : ship.y };
		if( ship != null && piloting ) {
			var d = ship.snapDelta();
			info.shipAt = ship.landingSpot();
			info.px = px + d.dx;
			info.py = py + d.dy;
			info.pitch = pilotPitch;
		}
		return info;
	}

	/** Mirar con el raton: mismos divisores que Game (lookLock: 260 en horizontal, 360 en vertical). */
	public function look( dx : Float, dy : Float ) {
		yaw = angleDiff(yaw + dx * Settings.mouseSens / 260.0);
		pitch -= dy * Settings.mouseSens / 360.0 * (Settings.invertY ? -1 : 1);
		clampPitch();
	}

	inline function clampPitch() {
		var amax = Math.PI / 2.01;
		if( pitch < -amax ) pitch = -amax;
		else if( pitch > amax ) pitch = amax;
	}

	inline function collide( x : Float, y : Float, z : Float ) : Bool {
		return world.collidePoint(x, y, z);
	}

	inline function clampPos( v : Float ) : Float {
		var s = world.size;
		// el planeta da la vuelta (AbstractGame.real del original)
		return v < 0 ? v + s : (v >= s ? v - s : v);
	}

	inline function onWater() return inWater(0.01);

	/** Hero.inWater: isRealWater = solo agua (BTWater), no cascadas ni arena movediza */
	function inWater( ?dz : Float, isRealWater = false ) : Bool {
		if( dz == null ) dz = viewZ;
		var b = world.block(Math.floor(px), Math.floor(py), Std.int(pz + dz));
		return b != null && b.hasFlag(BFLiquid) && (!isRealWater || b.type == BTWater);
	}

	// ---------------------------------------------------------------- bucle de entrada (Game.moveHero)

	public function update( realDt : Float, controls : Bool, pad : hxd.Pad ) {
		hero = HeroStats.of(info);
		if( realDt > 0.1 ) realDt = 0.1;
		playSeconds += realDt;
		var tmod = realDt * FPS;
		if( fadeFX != null && fadeFX.lock ) controls = false; // hero.lock del original mientras se vuelve a la nave
		// pilotando (anadido del port): los controles mueven la nave, no al jugador
		if( piloting ) {
			if( fadeFX != null && fadeFX.lock ) finishPiloting();
			else pilotStep(tmod, controls && !pilotLanding ? pilotInput(tmod, pad) : { x : 0., y : 0. });
			controls = false;
		}

		var speed = 0., strafe = 0.;
		var useJetpack = false;
		walkingSlow = false;
		walking = false;
		if( controls ) {
			// A/D y flechas izquierda/derecha: en el original giran al personaje, con aceleracion
			// (Settings.turnKeys); por defecto se desplazan de lado. Las teclas son las de Keys (configurables)
			var move = false;
			var turnMode = Settings.turnKeys;
			var arrows = actionKeys;
			if( Keys.down("right", arrows) ) {
				if( turnSpeed < 0 ) turnSpeed = 0;
				if( turnMode ) turnSpeed += 0.008 * tmod;
				else strafe += hero.walk;
				move = true;
			}
			if( Keys.down("left", arrows) ) {
				if( turnSpeed > 0 ) turnSpeed = 0;
				if( turnMode ) turnSpeed -= 0.008 * tmod;
				else strafe -= hero.walk;
				move = true;
			}
			if( !move ) turnSpeed *= Math.pow(0.6, tmod);
			var tmax = 0.06;
			if( turnSpeed < -tmax ) turnSpeed = -tmax;
			if( turnSpeed > tmax ) turnSpeed = tmax;
			var turn = turnSpeed;

			// caminar despacio (X) tambien hace avanzar
			walkingSlow = Keys.down("slow", arrows);
			if( Keys.down("forward", arrows) || walkingSlow ) {
				speed += hero.walk;
				walking = true;
			} else pushPower = 0.0;
			if( Keys.down("back", arrows) ) {
				speed -= hero.walk;
				walking = true;
			}

			// mando: palanca izquierda mueve, derecha mira, A salta/jetpack, B camina despacio
			if( pad != null ) {
				var dead = 0.2;
				var lx = pad.xAxis, ly = pad.yAxis;
				if( Math.abs(lx) > dead ) { strafe += hero.walk * lx; walking = true; }
				if( Math.abs(ly) > dead ) { speed += -hero.walk * ly; walking = true; }
				walkingSlow = walkingSlow || pad.isDown(pad.config.B);
				if( actionKeys && pad.isDown(pad.config.A) ) useJetpack = true;
				var rx = pad.rxAxis, ry = pad.ryAxis;
				if( Math.abs(rx) > dead ) yaw += rx * 0.054 * Settings.mouseSens * tmod;
				if( Math.abs(ry) > dead ) pitch -= ry * 0.036 * Settings.mouseSens * tmod * (Settings.invertY ? -1 : 1);
			}

			if( speed != 0 && strafe != 0 ) {
				var diag = 1 / Math.sqrt(2);
				speed *= diag;
				strafe *= diag;
			}
			// cambio del port: el teclado y el mando a la vez no suman (como al pilotar): nunca mas deprisa que andar
			var len = Math.sqrt(speed * speed + strafe * strafe);
			if( len > hero.walk ) {
				speed *= hero.walk / len;
				strafe *= hero.walk / len;
			}
			if( swimming || onWater() ) {
				speed *= 0.6;
				strafe *= 0.6;
				turn *= 0.6;
			} else if( walkingSlow ) {
				speed *= 0.4;
				strafe *= 0.4;
				turn *= 0.4;
			}
			if( actionKeys && Keys.down("jump") ) useJetpack = true;
			yaw += turn;
			clampPitch();
		} else
			turnSpeed = 0;
		// cambio del port: el yaw se queda en -PI..PI (el raton, el mando, las teclas de giro y pilotando lo suman sin limite)
		yaw = angleDiff(yaw);

		if( debugJet && actionKeys ) useJetpack = true;
		if( debugSpeed != 0 || debugStrafe != 0 ) {
			speed = debugSpeed;
			strafe = debugStrafe;
			walking = true;
		}
		// pilotando, el jugador va quieto junto al ordenador y la nave lo lleva (pilotInput)
		if( !piloting ) stepPhysics(tmod, speed, strafe, useJetpack);
		updateViewZ(tmod);
		updateLife(tmod);
		// temblor (Game.update): baja con el tiempo y la camara sube o baja al azar hasta 0.4 * shake
		if( shake > 0 ) {
			shake -= 0.01 * tmod;
			if( shake > 1.5 ) shake = 1.5;
			if( shake < 0 ) shake = 0;
		}
		shakeZ = Math.random() * 0.4 * shake * (Std.random(2) * 2 - 1);
		// olas: fx.time * animWater.speed (tiempo en segundos * 0.5)
		if( world.wave != null ) {
			world.wave.time += realDt * 0.5;
			world.wave.amp = Settings.waterWaves ? World.WAVE_AMP : 0; // la opcion se aplica al momento
		}
		updateBobbing(realDt * 60);
		if( hangar != null ) hangarUpdate(tmod);
		else if( ship != null ) {
			ship.update(this, tmod);
			if( piloting ) enteringShip = -1; // sin teletransporte mientras se pilota (ship.update lo pondria a 0 lejos del rayo viejo)
			message = ship.message(this);
			// lo que no se puede poner en la zona del sintetizador (tutorial, place): en rojo un momento, como en el hangar
			if( hangarRefusedTime > 0 ) {
				hangarRefusedTime -= tmod;
				message = hangarRefused;
				messageRed = true;
			}
			// cometa (añadido del port): sobre el teletransportador, por que ya no baja
			if( message == null && cometOver() && cometBeamWait <= 0 && pz >= World.SHIP_Z && standingBlock != null && standingBlock.k == BShipEntry ) {
				message = Lang.t("comet.beamoff");
				messageRed = true;
			}
		}
		// despues del teletransportador (el original sale de Game.update al acabar el fundido): la muerte lleva a la nave y
		// ship.update, con el standingBlock del suelo, pondria enteringShip a 0 y el teletransportador lo bajaria
		updateFade(tmod);
		updateComet(realDt);
		updateAnomalies(realDt);
		if( debugDoorFrames > 0 && ++debugDoorFrames == 12 ) {
			// solo pruebas: abre la puerta de la nave que hay cerca del teletransportador
			if( Sys.args().indexOf("--computer") >= 0 ) onComputer();
			var dz = Std.int(ship.start.z);
			var db =world.block(ship.x - 3, ship.y + 3, dz);
			Sys.println("puerta: " + (db == null ? "ninguna" : db.k + " toggle=" + (db.toggle == null ? "null" : "" + db.toggle.k)));
			activateBlock(ship.x - 3, ship.y + 3, dz, db);
			var da = world.block(ship.x - 3, ship.y + 3, dz);
			Sys.println("despues: " + (da == null ? "ninguna" : "" + da.k));
		}
		if( debugCraft > 0 ) {
			// solo pruebas: pone bloques de madera en la primera zona de sintetizador y, con --craftgo, usa el ordenador
			debugCraft++;
			var c = ship.crafts[0];
			var bx = c.x + world.shipDX, by = c.y + world.shipDY, bz = c.z + World.SHIP_Z;
			if( debugCraft == 5 ) {
				world.setBlock(bx, by, bz, Block.get(BWood));
				ship.craft(bx, by, bz, Block.get(BWood), this);
				Sys.println("zona: " + c.curText + " receta=" + (c.curCraft != null));
			}
			if( debugCraft == 12 && Sys.args().indexOf("--craftgo") >= 0 ) {
				ship.activateCraft(c.out.x + world.shipDX, c.out.y + world.shipDY, c.out.z + World.SHIP_Z, this);
				Sys.println("fabricado; sueltos=" + drops.count() + " madera en inv=" + inv.hasBlocks(Block.get(BWood), 1));
			}
			if( debugCraft == 30 ) Sys.println("tras 60 frames: sueltos=" + drops.count() + " tablas en inv=" + inv.hasBlocks(Block.get(BWoodPlank), 1) + " zona=" + c.curText);
		}
		if( debugTele > 0 ) {
			// solo pruebas: se aparta del teletransportador y vuelve a el para probar el teletransporte
			debugTele++;
			if( debugTele == 6 ) enteringShip = 0; // como si se hubiera apartado y vuelto a pisar la plataforma
		}
		updateAction(tmod, controls, pad);
		if( bombQueue.length > 0 ) {
			var c = bombQueue.shift();
			explodeBomb(c.x, c.y, c.z);
		}
		// en multijugador el proceso del mundo corre en el servidor: aqui llegan sus cambios (NetGame); aqui solo los turbos mineros
		if( net == null ) process.update(realDt, px, py, pz + viewZ * 0.5);
		else {
			process.updateTracks(realDt, px, py, pz + viewZ * 0.5);
			net.update(realDt);
		}
		world.flush();
		if( !piloting ) drops.update(this, tmod); // pilotando, los sueltos de la nave van con ella (pilotMove)
		fx.update(this, realDt, tmod);
		parts.update(tmod, s3d.camera, px, py);
	}

	/** solo pruebas: recorre el rayo de la mira y cuenta la primera celda ocupada y por que se descarta */
	public function debugPick() : String {
		var cp = Math.cos(pitch);
		var dx = Math.cos(yaw) * cp, dy = Math.sin(yaw) * cp, dz = Math.sin(pitch);
		var ex = px, ey = py, ez = pz + viewZ + Math.sin(walkBobbing) * 0.05;
		var curve = World.curve(world.size);
		var out = [];
		var t = 0.;
		var last = "";
		while( t < 7.0 ) {
			t += 0.02;
			var hx = dx * t, hy = dy * t;
			var x = ex + hx, y = ey + hy, z = ez + dz * t + (hx * hx + hy * hy) * curve;
			var ix = Math.floor(x), iy = Math.floor(y), iz = Math.floor(z);
			var b = world.block(ix, iy, iz);
			var s = b == null ? "" : "" + b.k;
			if( s != last && s != "" ) {
				out.push(s + "@" + ix + "," + iy + "," + iz + " t=" + Std.int(t * 100) / 100 + (blocking(b) ? "" : "(no bloquea)"));
			}
			last = s;
		}
		return "ojos=" + Std.int(ex * 100) / 100 + "," + Std.int(ey * 100) / 100 + "," + Std.int(ez * 100) / 100 + " yaw=" + yaw + " pitch=" + pitch + "  rayo: " + out.join("  ");
	}

	/** vuelve a exigir soltar el boton antes de actuar (al volver de un menu) */
	public function releaseAction() {
		armed = false;
		laserActive = false;
	}

	/** lo que no sale en la captura de F2 (Render.render(screenShot) del original): la caja de seleccion y el bloque de la mano */
	public function screenShotHidden() : Array<h3d.scene.Object> {
		return fx.screenShotHidden().concat([hand.frame]);
	}

	/** corta los sonidos en bucle (menus abiertos, pausa, salir) */
	public function stopSounds() {
		if( jetSound != null ) jetSound.stop();
		if( laserSound != null ) laserSound.stop();
		jetSound = laserSound = null;
	}

	public function dispose() {
		stopSounds();
		if( net != null ) net.dispose();
		if( ship != null ) ship.dispose();
		fx.dispose();
		parts.dispose();
		hand.dispose();
		drops.dispose();
		signs.dispose();
	}

	/** solo para pruebas automaticas: mantiene el jetpack pulsado */
	public var debugJet = false;
	/** solo para pruebas automaticas: mantiene pulsado el boton de excavar/colocar */
	public var debugAction = false;
	/** banco de pruebas (Dev): mantiene pulsado excavar/colocar */
	public var debugKey : String;
	public var debugSpeed = 0.;
	public var debugStrafe = 0.;
	public var debugTele = 0;
	public var debugCraft = Sys.args().indexOf("--craft") >= 0 ? 1 : 0;
	public var debugClick = Sys.args().indexOf("--click") >= 0 ? 1 : 0;
	public var debugDoorFrames = Sys.args().indexOf("--door") >= 0 || Sys.args().indexOf("--computer") >= 0 ? 1 : 0;
	/** solo para pruebas: finge que el bloque no se puede romper (para ver el efecto) */
	public var debugDeny = false;

	/** Un fotograma de fisica con varios pasos pequenos, como el original (tmod: 1 = 1/32 s). */
	public function stepPhysics( tmod : Float, speed : Float, strafe : Float, useJetpack : Bool ) {
		var k = Math.ceil(tmod * 10);
		var dt = tmod / k;
		thrusting = false;
		for( i in 0...k ) doMove(dt, speed, strafe, useJetpack);
		if( creative ) jetpack = 1;
		if( footCD > 0 ) footCD -= tmod;
		updateSounds();
	}

	/** sonidos de bucle del original: jetpack (Hero.update) y laser (Game.update) */
	var footCD = 0.;
	var jetSound : hxd.snd.Channel;
	var laserSound : hxd.snd.Channel;
	function updateSounds() {
		if( thrusting ) {
			if( jetSound == null ) {
				Snd.play("jetpackStart", 0.2);
				jetSound = Snd.play("jetpack", 0.07, true);
			}
		} else if( jetSound != null ) {
			jetSound.stop();
			jetSound = null;
		}
		if( laserActive && select != null ) {
			if( laserSound == null ) {
				Snd.play("lazerStart", 0.3);
				laserSound = Snd.play("lazer", 0.25, true);
			}
		} else if( laserSound != null ) {
			laserSound.stop();
			laserSound = null;
		}
	}

	/** Game.updateInterface: el original lo ejecuta una vez por fotograma (60 por segundo). */
	function updateBobbing( frames : Float ) {
		if( walking && onGround() && !stunnedLock() )
			walkBobbing += (inWater() ? 0.05 : 0.2) * frames;
		else
			walkBobbing = 0;
		if( !onGround() ) bobY = -gravity * 30;
		bobX += -turnSpeed * 300 * frames;
		if( bobX < -20 ) bobX = -20;
		if( bobX > 20 ) bobX = 20;
		if( bobY < -15 ) bobY = -15;
		if( bobY > 15 ) bobY = 15;
		var decay = Math.pow(0.92, frames);
		bobX *= decay;
		bobY *= decay;
	}

	inline function stunnedLock() return false;

	var fallBob = 0.;

	// ---------------------------------------------------------------- modo creativo / supervivencia (anadido del port)

	/** solo una partida creada en creativo pasa a supervivencia y vuelve; una de aventura nunca */
	/** multijugador: puede bascular su modo (gestionnaire; el modo lo decide el servidor, SMode) */
	public var netSwitch = false;
	/**
	 * multijugador sin NetGame (el hangar y la nave nodriza se juegan en el cliente): el modo y la bascula son los del servidor,
	 * como en el planeta (GalaxyApp.startGame), y lo que da la paleta se le pide con onCreativeSlot
	 */
	public var serverMode = false;
	/** serverMode: la paleta o el clic central han puesto un bloque en una casilla (el servidor lo hace solo en creativo, CCreative) */
	public var onCreativeSlot : Int -> Block -> Int -> Void;

	public function canSwitchMode() : Bool return net != null || serverMode ? netSwitch : info.creative == true;

	/** multijugador: el modo que dice el servidor (SWelcome, SMode), como setSurvival pero sin tocar la partida */
	public function netSetMode( c : Bool ) {
		if( creative == c ) return;
		creative = c;
		if( !c ) {
			life = hero.lifeMax;
			oxygen = hero.oxygenMax;
			jetpack = 1;
		}
		laserCharge = null;
	}

	/**
	 * Partida creativa: pasa a supervivencia (on) o vuelve a creativo. Sigue al modo lo que mira `creative`: dano, oxigeno,
	 * jetpack, rotura y botin, bloques gastados al ponerlos, paleta. La partida sigue siendo creativa (info.creative): licencias,
	 * Base de datos ESCorp completa. Mismo inventario en los dos modos; al pasar a supervivencia, vida y oxigeno llenos. El modo
	 * queda en info.survival y se guarda con la partida. Devuelve false si no ha cambiado nada.
	 */
	public function setSurvival( on : Bool ) : Bool {
		if( !canSwitchMode() || creative != on ) return false;
		creative = !on;
		info.survival = on ? true : null;
		if( on ) {
			life = hero.lifeMax;
			oxygen = hero.oxygenMax;
			jetpack = 1;
		}
		laserCharge = null;
		return true;
	}

	// ---------------------------------------------------------------- vida (Hero.hit, Hero.heal, Hero.update)

	/** Hero.hit: quita vida y aturde; a 0, fundido rojo y vuelta a la nave con la vida y el oxigeno llenos (Game.returnToShip, modo local).
	    cause (anadido del port): lo que hace el dano, para el aviso si mata (die) */
	public function hit( dmg : Float, cause : DeathCause = DOther ) {
		// en el hangar no se recibe dano (EditShip.init: hero.invincible = true)
		if( creative || hangar != null || (fadeFX != null && fadeFX.lock) ) return;
		life -= dmg;
		stun = 10;
		if( life <= 0 ) {
			life = 0;
			die(cause);
		} else if( fadeFX == null ) {
			var pow = dmg / 100;
			fadeFX = { t : 0., col : 0xFF0000, speed : 3 + 10 * (1 - pow), alpha : t -> (1 - t) * (0.5 + pow * 0.5), lock : false, dz : 0.1, done : function() {} };
		}
	}

	/** Game.returnToShip (modo local): fundido sin controles, rojo al morir y blanco con Mayus+K; al acabar, de vuelta en la
	    nave con la vida y el oxigeno llenos; los ojos bajan 0.8 al morir y suben 0.5 con Mayus+K. Sustituye a un fundido de
	    golpe o de curacion. Como en el juego en linea (CReturnShip), el equipo se queda en el sitio (DeathDrops), salvo que una
	    mejora de la ESCorp lo guarde (DeathDrops.fate: sauvegarde d'equipement, bouee); lose = false para la vuelta de emergencia
	    de la cometa. heal = false: llega con la vida que tenia (la nave la cura despues) y solo el oxigeno lleno: el fin del tiempo
	    en la cometa, que no es una muerte ni un viaje que cure */
	public function returnToShip( manual : Bool, lose = true, heal = true ) {
		if( fadeFX != null && fadeFX.lock ) return; // hero.lock: ya se esta volviendo
		var fate = lose ? DeathDrops.decide(info, inv.inv, DeathDropsPlay.spot(this)) : GNothing;
		var left = null;
		// multijugador: en el planeta decide el servidor con su partida (la misma regla, ServerItems.death) y deja el contenedor;
		// aqui se adelanta lo que dira (NetGame.sentDeath vacia el inventario si cae)
		if( net != null ) {
			if( lose && pz < World.SHIP_Z && !creative && info.tuto == null ) net.sentDeath(manual, fate == GDropped);
		} else if( fate == GDropped )
			left = DeathDropsPlay.leave(this, manual);
		if( left != null ) onEquipmentLeft();
		else if( fate == GKeptComet || fate == GKeptMain || fate == GKeptShared || fate == GKeptBuoy ) onEquipmentKept(fate);
		fadeFX = { t : 0., col : manual ? 0xFFFFFF : 0xFF0000, speed : 2., alpha : null, lock : true, dz : manual ? -0.5 : 0.8, done : function() {
			// sin soin: la vida de ahora (siempre mas de 0: con 0 se vuelve a cargar llena, como al iniciar), nunca redondeada
			life = heal || life <= 0 ? hero.lifeMax : Math.min(life, hero.lifeMax);
			oxygen = hero.oxygenMax;
			gravity = 0;
			gotoShip(true);
			if( left != null ) DeathDropsPlay.spawn(this, left);
		} };
	}

	/**
	 * Anadido del port: la vida ha llegado a 0 por cause. Vuelta a la nave (returnToShip, que avisa de lo del equipo) y el aviso
	 * de la muerte (onDeath, solo en solo); en multijugador el servidor lo cuenta a todos en el chat (CDied)
	 */
	function die( cause : DeathCause ) {
		returnToShip(false);
		onDeath(cause);
		if( net != null ) net.sentDied(cause);
	}

	/** la vida ha llegado a 0 (die), despues de onEquipmentLeft u onEquipmentKept si los ha habido */
	public dynamic function onDeath( cause : DeathCause ) {}

	/** el equipo se acaba de quedar en el sitio (DeathDrops.leave), al empezar el fundido */
	public dynamic function onEquipmentLeft() {}

	/** el equipo se ha quedado con el jugador gracias a una mejora de la ESCorp (DeathDrops.fate: cometa, planeta principal o
	    bouee, ya gastada), al empezar el fundido */
	public dynamic function onEquipmentKept( fate : DeathDrops.GearFate ) {}

	// ---------------------------------------------------------------- cometa (Comets, añadido del port)

	/** el tiempo en la cometa se ha acabado: el teletransportador de a bordo ya no baja */
	public function cometOver() : Bool return info.comet != null && info.comet.left <= 0 && hangar == null;

	/** al acabarse el tiempo en la cometa (GalaxyApp lo avisa COMET_OVER_TOAST segundos) */
	public dynamic function onCometOver() {}

	/** segundos del aviso de fin de la cometa: el mensaje rojo del teletransportador espera a que se vaya */
	public static inline var COMET_OVER_TOAST = 5.;
	var cometBeamWait = 0.;

	/**
	 * Cuenta atras de la cometa, en tiempo de juego (se para con Esc) y solo abajo, en la cometa: a bordo de la nave no corre.
	 * Al acabarse, el jugador vuelve a la nave como con Mayus+K y, si baja otra vez de la altura de la nave por otro camino
	 * (una puerta, el jetpack), se le devuelve.
	 */
	var anomalyCheck = 0.;

	/**
	 * Base de datos ESCorp: una anomalia queda identificada al pasar cerca de ella (16 bloques; en las cuevas, a su altura). La
	 * Invisible, que flota, desde el suelo de debajo hasta su altura (h)
	 */
	/** cuantos bloques alrededor de la caja de una anomalia se identifica (Base de datos ESCorp) */
	static inline var ANOMALY_MARGIN = 12;

	function updateAnomalies( dt : Float ) {
		if( (anomalyCheck -= dt) > 0 || hangar != null || info.mothership == true || pz >= World.SHIP_Z ) return;
		anomalyCheck = 0.5;
		// en la caja de la anomalia (lo que cambio el generador al ponerla, respecto a su origen), con un margen alrededor
		var m = ANOMALY_MARGIN;
		var l = world.anomalies();
		for( i in 0...l.length ) {
			var a = l[i], b = a.box, dx = wrapDist(px - a.x), dy = wrapDist(py - a.y);
			if( dx >= b[0] - m && dx <= b[3] + 1 + m && dy >= b[1] - m && dy <= b[4] + 1 + m && pz >= b[2] - m && pz <= b[5] + 1 + m )
				Kubindex.approach(info, i, a.n);
		}
	}

	/** sobre una anomalia: hasta cuantos bloques por encima de lo alto de su caja (de pie en lo alto, o saltando) */
	static inline var ANOMALY_ABOVE = 2;

	/**
	 * Anadido del port: los tipos de anomalia (kubindex.json) en los que esta el jugador: dentro de la caja de la anomalia, sin
	 * margen alrededor, o de pie encima (ANOMALY_ABOVE). Sin repetir un tipo; ninguno en el hangar, en la nodriza ni a la altura
	 * de la nave. La tecla F los muestra en creativo, debajo de las coordenadas (GalaxyApp)
	 */
	public function anomaliesHere() : Array<String> {
		var out = [];
		if( hangar != null || info.mothership == true || pz >= World.SHIP_Z ) return out;
		for( a in world.anomalies() ) {
			var b = a.box, dx = wrapDist(px - a.x), dy = wrapDist(py - a.y);
			if( dx >= b[0] && dx < b[3] + 1 && dy >= b[1] && dy < b[4] + 1 && pz >= b[2] && pz < b[5] + 1 + ANOMALY_ABOVE && out.indexOf(a.n) < 0 )
				out.push(a.n);
		}
		return out;
	}

	function updateComet( dt : Float ) {
		var c = info.comet;
		if( c == null || hangar != null || ship == null ) return;
		if( cometBeamWait > 0 ) cometBeamWait -= dt;
		if( c.left > 0 ) {
			if( pz >= World.SHIP_Z ) return;
			c.left -= dt;
			if( c.left > 0 ) return;
			c.left = 0;
			cometBeamWait = COMET_OVER_TOAST;
			onCometOver();
		}
		// el tiempo se ha acabado: sin perder el equipo ni curarse (no es una muerte), solo el oxigeno lleno al llegar a bordo
		if( pz < World.SHIP_Z ) returnToShip(true, false, false);
	}

	/** Hero.heal */
	public function heal( v : Float ) {
		// cambio del port: en creativo no se cura (ni se hiere: hit), y sobre una planta de curacion no parpadea en azul
		if( life <= 0 || creative ) return;
		life += v;
		if( life > hero.lifeMax ) life = hero.lifeMax;
		if( fadeFX == null )
			fadeFX = { t : 0., col : 0x00C5E8, speed : 10., alpha : t -> Math.sin(t * 3.14) * 0.35, lock : false, dz : 0., done : function() {} };
	}

	/** Hero.update: bloques que hacen dano (lava, agua acida, carbon ardiente, hierbas acidas, dryade en caja) o que curan (planta
	    y caja de curacion), y ahogarse sin oxigeno. Cambio del port: las cajas de plantas tambien de lado (touched) */
	function updateLife( dt : Float ) {
		inline function at( z : Float ) return world.block(Math.floor(px), Math.floor(py), Std.int(z));
		// cambio del port: sin listas nuevas en cada imagen (touched rellena touchedBuf y los bloques se miran uno a uno, en el
		// mismo orden que antes)
		var side = touchedBuf;
		side.resize(0);
		if( !(damageRecover > 0 && healRecover > 0) ) touched(side);
		if( damageRecover > 0 )
			damageRecover -= dt;
		else {
			var maxHit = damageOf(standingBlock, 0.);
			maxHit = damageOf(at(pz + 0.1), maxHit);
			maxHit = damageOf(at(pz + viewZ + 0.15), maxHit);
			for( b in side ) maxHit = damageOf(b, maxHit);
			if( maxHit > 0 ) {
				hit(maxHit, damageCause(maxHit, side));
				damageRecover = 10.;
			}
			if( swimming && oxygen <= 0 ) {
				damageRecover = hero.drownEvery;
				// sin aire en la arena movediza (tambien es BFLiquid): es la arena
				var eyes = at(pz + viewZ);
				hit(hero.drownHit, eyes != null && eyes.k == BMarsQuickSand ? DSand : DDrown);
			}
		}
		if( healRecover > 0 )
			healRecover -= dt;
		else {
			healFrom(standingBlock);
			healFrom(at(pz + 0.1));
			for( b in side ) healFrom(b);
		}
	}

	/** el mayor de max y del dano de b (BFDamage), para updateLife */
	static function damageOf( b : Block, max : Float ) : Float {
		if( b != null )
			for( f in b.flags )
				switch( f ) {
				case BFDamage(v): if( v > max ) max = v;
				default:
				}
		return max;
	}

	/** anadido del port: la causa (para el aviso si mata) del bloque que hace el dano dmg en updateLife, el primero en su orden */
	function damageCause( dmg : Float, side : Array<Block> ) : DeathCause {
		var feet = world.block(Math.floor(px), Math.floor(py), Std.int(pz + 0.1));
		var head = world.block(Math.floor(px), Math.floor(py), Std.int(pz + viewZ + 0.15));
		for( b in [standingBlock, feet, head] ) if( damageOf(b, 0.) == dmg ) return blockCause(b);
		for( b in side ) if( damageOf(b, 0.) == dmg ) return blockCause(b);
		return DOther;
	}

	/** lo que mata un bloque que hace dano (BFDamage) */
	static inline function blockCause( b : Block ) : DeathCause return DeathCause.ofBlock(b);

	/** las curas de b (BFHeal), cada una con la suya, para updateLife */
	function healFrom( b : Block ) {
		if( b == null ) return;
		for( f in b.flags )
			switch( f ) {
			case BFHeal(v):
				heal(v);
				healRecover = 20.;
			default:
			}
	}

	/** distancia del centro del jugador a la que una caja de plantas se toca de lado: doMove lo deja a 0.45 de una pared (sus
	    sondas), y de pie en el centro de la celda de al lado (a 0.5) no se toca */
	static inline var TOUCH = 0.47;

	/** lo que rellena touched (la misma lista en cada imagen) */
	var touchedBuf : Array<Block> = [];

	/**
	 * Cambio del port: las cajas de plantas (PortRules.sideContact) pegadas al jugador por un lado, en 8 direcciones, a la altura
	 * de los pies y de la cabeza (las sondas de doMove llegan a 1.3), sin repetir ninguna, en out. En el original solo se notaban al
	 * pisarlas.
	 */
	function touched( out : Array<Block> ) {
		for( k in 0...8 ) {
			var a = k * Math.PI / 4;
			var x = Math.floor(px + Math.cos(a) * TOUCH), y = Math.floor(py + Math.sin(a) * TOUCH);
			for( i in 0...2 ) {
				var b = world.block(x, y, Std.int(pz + (i == 0 ? 0.1 : 1.3)));
				if( b != null && PortRules.sideContact(b) && out.indexOf(b) < 0 ) out.push(b);
			}
		}
	}

	/** Hero.updateAngleView: los ojos van hacia 1.5 - t * dz del fundido (bajan al morir o con un golpe, suben con Mayus+K) o,
	    sin fundido, hacia 1.5 + 0.2 por unidad del teletransporte (suben en el planeta, bajan en la nave); suben mas deprisa
	    (0.8 por tmod) de lo que bajan (0.9) */
	function updateViewZ( tmod : Float ) {
		var target = VIEW_Z;
		if( fadeFX != null )
			target -= fadeFX.t * fadeFX.dz;
		else if( enteringShip > 0 )
			target += enteringShip * 0.2 * (pz > Const.SIZE ? -1 : 1);
		if( viewZ != target ) {
			var p = Math.pow(viewZ < target ? 0.8 : 0.9, tmod);
			viewZ = viewZ * p + target * (1 - p);
			if( Math.abs(viewZ - target) < 0.01 ) viewZ = target;
		}
		// cambio del port: por encima de 1.5 los ojos dejan de subir cuando la cabeza (0.13 mas arriba, como en doMove) toca un
		// bloque; si no, bajo un techo bajo la camara se metia en el
		while( viewZ > VIEW_Z && headCollide(pz + viewZ + 0.13) )
			viewZ = Math.max(VIEW_Z, viewZ - 0.01);
	}

	/** algun punto de la cabeza (HEAD_POINTS a HEAD_RADIUS del centro, como en doMove) dentro de un bloque a esa altura */
	function headCollide( z : Float ) {
		for( i in 0...HEAD_POINTS ) {
			var ha = yaw + i * Math.PI * 2 / HEAD_POINTS;
			if( collide(px + Math.cos(ha) * HEAD_RADIUS, py + Math.sin(ha) * HEAD_RADIUS, z) ) return true;
		}
		return false;
	}

	function updateFade( tmod : Float ) {
		if( fadeFX == null ) return;
		fadeFX.t += tmod * fadeFX.speed / 200;
		if( fadeFX.t > 1 || fadeFX.t < 0 ) {
			var done = fadeFX.done;
			fadeFX = null;
			done();
		}
	}

	/** opacidad del fundido de color ahora mismo (0 si no hay) */
	public function fadeAlpha() return fadeFX == null ? 0. : fadeFX.alpha != null ? fadeFX.alpha(fadeFX.t) : fadeFX.t;

	// ---------------------------------------------------------------- fisica (Hero.doMove)

	/** golpe de una caida a esa velocidad, al aterrizar o al tocar la arena movediza: caida fuerte, dano y temblor segun la
	    velocidad; caida suave, solo temblor (Hero.doMove). Devuelve el dano (-1 si es una caida suave) */
	function fallImpact( fall : Float ) : Float {
		// el dano, el de HeroStats (el servidor lo calcula igual: ServerAnticheat)
		var hitPow = hero.fallPower(fall);
		if( hitPow > 0 && !creative ) {
			Snd.play("landHard", 1.5);
			Snd.play("hit", 0.7);
			shake += 0.4 * hitPow;
			var dmg = hero.fallDamage(fall);
			if( dmg > life ) dmg = life;
			hit(dmg, DFall);
			return dmg;
		}
		// cambio del port: en creativo una caida fuerte tiembla como la caida suave mas fuerte (g = 0.4: 0.112). Si no,
		// 0.7 * g^2 llegaba a 0.7, mas que el temblor de una caida con dano (0.4 como mucho) y parecia un golpe. El
		// original solo se saltaba el dano con cheating (vuelo de depuracion)
		hitPow = Math.min(fall / hero.maxFall, hero.safeFall);
		shake += 0.7 * hitPow * hitPow;
		return -1;
	}

	/**
	 * Escalon (cambio del port): lo que una sonda de las paredes toca en (x, y) a la altura de los pies se sube andando si acaba
	 * como mucho STEP_UP mas arriba y deja sitio encima para el cuerpo (las otras sondas) y la cabeza. El original paraba contra
	 * cualquier bloque, tambien uno de media altura, y habia que saltar. Una dalle y luego un bloque entero, medio bloque mas alto
	 * cada uno, se suben seguidos; un bloque entero desde el suelo no.
	 */
	function canStepOn( x : Float, y : Float ) : Bool {
		var top = pz + STEP_UP + 0.01;
		for( dz in [0., 0.5, 1., 1.3, VIEW_Z + 0.13] )
			if( collide(x, y, top + dz) ) return false;
		return true;
	}

	/** cuanto bajan los pies (fx, fy) hasta el primer suelo, de 1/32 en 1/32 y como mucho STEP_UP; 0 si no hay suelo tan cerca */
	function stepDown( fx : Array<Float>, fy : Array<Float> ) : Float {
		for( k in 1...Std.int(STEP_UP * 32) + 1 ) {
			var d = k / 32;
			for( i in 0...3 )
				if( collide(fx[i], fy[i], pz - d - 0.01) ) return d;
		}
		return 0;
	}

	function doMove( dt : Float, speed : Float, strafe : Float, useJetpack : Bool ) {
		if( stun > 0 ) stun -= dt;

		var waterBlock = world.block(Math.floor(px), Math.floor(py), Std.int(pz + 0.1));
		if( waterBlock != null && !waterBlock.hasFlag(BFLiquid) ) waterBlock = null;
		var sand = waterBlock != null && waterBlock.k == BMarsQuickSand;
		if( sand ) {
			// cambio del port: tocar la arena movediza cayendo es como aterrizar: el dano de la caida hasta ella y se para; luego
			// se hunde despacio desde quieto. El original solo ralentizaba el tiempo (dt) y la gravedad seguia creciendo dentro:
			// al salir se volvia de golpe (casi) a la velocidad de una caida sin arena y el dano era el de toda la caida
			if( !inSand && gravity > 0 ) {
				fallImpact(gravity);
				gravity = 0;
			}
			// hundido hasta los ojos: se ahoga poco a poco. Es del original y se queda a proposito
			if( world.block(Math.floor(px), Math.floor(py), Std.int(pz + viewZ)) == waterBlock && Std.random(20) == 0 )
				hit(dt * 5, DSand);
			dt *= SAND_SLOW;
			speed *= 0.6;
			strafe *= 0.6;
		} else if( inSand && gravity > 0 )
			// cambio del port: al salir de la arena cayendo se sigue a la velocidad que se veia dentro (la caida se cuenta desde la
			// salida); en el original se volvia a la de sin frenar
			gravity *= SAND_SLOW;
		inSand = sand;

		swimming = inWater();
		if( creative ) {
			oxygen = hero.oxygenMax;
		} else if( swimming ) {
			if( oxygen > 0 ) oxygen -= dt * hero.oxygenUse;
			if( oxygen < 0 ) oxygen = 0;
		} else {
			if( oxygen < hero.oxygenMax ) oxygen += dt * hero.oxygenBack;
			if( oxygen > hero.oxygenMax ) oxygen = hero.oxygenMax;
		}

		pz -= gravity * dt;

		// angulo con el desplazamiento lateral
		var a = yaw;
		if( speed != 0 || strafe != 0 ) {
			var s = Math.sqrt(speed * speed + strafe * strafe);
			a += Math.atan2(strafe / s, speed / s);
			speed = s;
		}

		// puntos de los pies
		var fx = new Array<Float>(), fy = new Array<Float>();
		for( da in [0., Math.PI * 2 / 3, -Math.PI * 2 / 3] ) {
			fx.push(px + Math.cos(a + da) * 0.1);
			fy.push(py + Math.sin(a + da) * 0.1);
		}

		// colision de pies
		var col = false;
		for( i in 0...3 )
			if( collide(fx[i], fy[i], pz - 0.01) ) {
				col = true;
				break;
			}
		// cambio del port: andando, un escalon de bajada (como mucho STEP_UP) se baja sin caer: los pies pasan al suelo de abajo y los
		// ojos bajan despacio (updateViewZ), como al subir. Si no, el medio bloque de caida dejaba al jugador en el aire y, sin los
		// pies en el suelo, no se sube el escalon siguiente (canStepOn): entre dos escaleras seguidas se quedaba atascado
		if( !col && standingBlock != null && gravity >= 0 && !useJetpack && !swimming ) {
			var d = stepDown(fx, fy);
			if( d > 0 ) {
				pz -= d;
				viewZ += d;
				col = true;
			}
		}

		// colision de cabeza
		// cambio del port: tambien al caer o flotar con el jetpack (el original solo al subir) y con HEAD_POINTS puntos a HEAD_RADIUS
		// del centro (el original usaba los 3 de los pies, a 0.1). Si no, bajando de un salto o flotando junto al borde de un saliente,
		// la cabeza y la camara se metian de lado en el bloque: las sondas de las paredes no pasan de 1.3. Se empuja hacia abajo,
		// como al chocar subiendo, en vez de frenar el avance (frenarlo impedia saltar a un escalon bajo un techo bajo).
		if( !col ) {
			var d = viewZ + 0.13;
			var recal = 0.;
			for( i in 0...HEAD_POINTS ) {
				var ha = a + i * Math.PI * 2 / HEAD_POINTS;
				var hx = px + Math.cos(ha) * HEAD_RADIUS, hy = py + Math.sin(ha) * HEAD_RADIUS;
				while( recal < 0.5 && collide(hx, hy, pz + d) ) {
					pz -= 0.01;
					recal += 0.01;
				}
			}
			if( gravity < 0 && recal > 0 && recal < 0.5 ) gravity = 0;
		}

		if( useJetpack && swimming ) {
			if( gravity > -0.1 ) gravity -= 0.03 * dt;
			useJetpack = false;
		}

		if( !col ) {
			standingBlock = null;
			// el jetpack y la gravedad: HeroStats.airStep (el anti-triche del servidor simula lo mismo)
			if( hero.airStep(this, dt, useJetpack, swimming) ) thrusting = true;
		} else {
			// recolocar los pies sobre el suelo (resolucion de 1/32)
			if( gravity >= 0 ) {
				var h = Std.int(pz * 32) / 32;
				while( true ) {
					var found = false;
					for( i in 0...3 )
						if( collide(fx[i], fy[i], h) ) {
							found = true;
							break;
						}
					if( !found ) break;
					h += 1 / 32;
				}
				// cambio del port: al subir un escalon andando (canStepOn) los ojos se quedan a la misma altura y luego suben despacio
				// hasta la de siempre (updateViewZ), en vez de saltar de golpe con los pies. Al aterrizar (sin suelo antes) no
				if( standingBlock != null && h > pz ) viewZ -= h - pz;
				pz = h;
			}
			if( jetpack < 1 ) jetpack += hero.jetUse * hero.jetGround * dt;
			var feet : Block;
			if( collide(px, py, pz - 0.02) )
				feet = world.block(Math.floor(px), Math.floor(py), Std.int(pz - 0.02));
			else
				feet = null;
			if( feet == null )
				for( i in 0...3 )
					if( collide(fx[i], fy[i], pz - 0.02) ) {
						feet = world.block(Math.floor(fx[i]), Math.floor(fy[i]), Std.int(pz - 0.02));
						break;
					}
			if( feet != standingBlock ) {
				standingBlock = feet;
				var dmg = fallImpact(gravity);
				if( dmg >= 0 ) fallBob = dmg + 20; // game.bobbingY
			}
			if( speed > 0 && footCD <= 0 && !swimming ) {
				footCD = 9;
				Snd.play(Std.random(100) < 70 ? "footstep1" : "footstep2", 0.3);
			}
			if( gravity > 0 ) {
				Snd.play("land");
				pushPower = 0;
				if( jetpack < 1 ) jetpack += hero.jetLand;
				else if( gravity >= 0.25 ) bobY = 15; // aterrizaje fuerte
				else bobY = 5;
				if( fallBob > 0 ) bobY = fallBob; // game.bobbingY = dmg + 20
				fallBob = 0;
				gravity = 0;
			}
			if( useJetpack && stun <= 0 ) {
				gravity = -hero.jump; // salto
				Snd.play("jump", 0.5);
			}
		}

		if( jetpack > 1 ) jetpack = 1;

		// movimiento
		var dist = speed * dt;
		var ox = px, oy = py;

		if( standingBlock != null )
			for( f in standingBlock.flags )
				switch( f ) {
				case BFJump(p):
					if( gravity >= 0 ) gravity = -p;
				default:
				}

		if( standingBlock != null && standingBlock.hasFlag(BFSlippy) ) {
			var p = Math.pow(0.96, dt);
			dist *= 0.005;
			oldSpeedX *= p;
			oldSpeedY *= p;
			oldSpeedX += dist * Math.cos(a);
			oldSpeedY += dist * Math.sin(a);
			dist = Math.sqrt(oldSpeedX * oldSpeedX + oldSpeedY * oldSpeedY);
			a = Math.atan2(oldSpeedY, oldSpeedX);
		} else {
			oldSpeedX = dist * Math.cos(a);
			oldSpeedY = dist * Math.sin(a);
		}
		px += oldSpeedX;
		py += oldSpeedY;

		// permitir pequenas correcciones
		if( dist == 0 ) dist = 0.01;

		// recolocar contra las paredes
		var old = pushPower;
		var dzs = swimming ? [0., 0.5, 0.9] : (walkingSlow ? [-0.2, 0., 0.5, 1., 1.3] : [0., 0.5, 1., 1.3]);
		for( dz in dzs ) {
			var qz = pz + dz;
			var recal = 20;
			while( --recal > 0 ) {
				var r = false;
				for( k in 0...16 ) {
					var a2 = a + ((k & 1) * 2 - 0.99) * (k >> 1) * Math.PI / 8;
					var px2 = px + Math.cos(a2) * 0.45, py2 = py + Math.sin(a2) * 0.45;
					if( collide(px2, py2, qz) == (dz < 0) ) continue;
					// cambio del port: con los pies en el suelo, un escalon no frena; el cuerpo pasa por encima hasta que los pies lo
					// pisan y suben (recolocar los pies sobre el suelo). Cayendo (no subiendo de un salto) tampoco: si no, al bajar de
					// una escalera a un hueco, la siguiente empujaba hacia atras hasta tocar el suelo y el jugador se paraba
					if( dz == 0 && (col || gravity >= 0) && canStepOn(px2, py2) ) continue;
					px -= Math.cos(a2) * dist / 20;
					py -= Math.sin(a2) * dist / 20;
					pushPower += dist / 20;
					r = true;
				}
				if( !r ) break;
			}
		}

		ox -= px;
		oy -= py;
		dist = Math.sqrt(ox * ox + oy * oy);

		px = clampPos(px);
		py = clampPos(py);

		if( walkingSlow || pushPower == old || dist > speed * dt * 0.5 ) pushPower = 0;
	}

	// ---------------------------------------------------------------- la nave

	/** distancia con signo en un planeta que da la vuelta (AbstractGame.realDist) */
	public function wrapDist( d : Float ) : Float {
		var s = world.size;
		d %= s;
		if( (d < 0 ? -d : d) > s * 0.5 ) d += d < 0 ? s : -s;
		return d;
	}

	// ---------------------------------------------------------------- pilotar la nave (anadido del port)

	/** true mientras se pilota la nave sobre el planeta (desde el ordenador de a bordo) */
	public var piloting(default, null) = false;
	/** se ha pedido dejar la nave: frena, vuelve a su orientacion y se centra en su celda antes de bajar el rayo */
	var pilotLanding = false;
	/** inclinacion de la vista al empezar a pilotar: se recupera al acabar */
	var pilotPitch = 0.;
	/** velocidad actual de la nave pilotada (bloques por segundo) */
	var pilotVX = 0.;
	var pilotVY = 0.;
	/** rapidez con que acelera y frena (1/s: cuanto mayor, mas brusco) */
	static inline var PILOT_ACCEL = 1.8;
	/** frenado al dejar la nave (1/s): mas firme, para que aterrice en un par de segundos */
	static inline var PILOT_BRAKE = 3.5;
	/** rapidez con que gira hacia donde va (1/s) e inclinacion lateral maxima al girar (rad) */
	static inline var PILOT_TURN = 2.2;
	static inline var PILOT_BANK = 0.3;
	/** camara de pilotar: distancia por detras de la nave y altura sobre ella */
	static inline var PILOT_CAM_DIST = 22.;
	static inline var PILOT_CAM_UP = 30.;

	/** solo en los planetas jugables: no en la nave nodriza, el hangar ni el tutorial, y no durante un fundido */
	public function canPilot() : Bool {
		return ship != null && hangar == null && info.mothership != true && !Tutorial.active(info) && (fadeFX == null || !fadeFX.lock)
			&& life > 0 && pz >= World.SHIP_Z && (net == null || netOwner);
	}

	/** licencias (Licenses, anadido del port): en aventura solo se pilota sobre el planeta principal; en creativo, sobre todos
	    (tambien en supervivencia en una partida creativa: las licencias son de la partida) */
	public function pilotLicensed() : Bool {
		return creative || info.creative == true || info.uni == null || Licenses.isMain(info.uni, info.uni.planetId);
	}

	public function startPiloting() {
		if( piloting || !canPilot() || !pilotLicensed() ) return;
		piloting = true;
		pilotLanding = false;
		pilotVX = pilotVY = 0;
		ship.slide(0, 0); // el rayo pasa a marcar donde aterrizaria
		drops.setShipVisible(false); // la nave gira al volar y los sueltos de dentro no: se ocultan hasta aterrizar
		world.sky.setPilotFog(true);
		pilotPitch = pitch;
		pitch = -0.35;
		laserActive = false;
		releaseAction();
		stopSounds();
	}

	/** pide dejar la nave (E, B, Esc, Start): frena y aterriza sola en unos instantes (pilotStep) */
	public function stopPiloting() {
		if( piloting ) pilotLanding = true;
	}

	/** deja la nave ya mismo (en una celda entera, con su orientacion de siempre) y baja el rayo alli: al acabar el aterrizaje
	    suave, en un fundido y en las pruebas */
	public function finishPiloting() {
		if( !piloting ) return;
		var d = ship.land();
		moveRiders(d.dx, d.dy);
		drops.setShipVisible(true);
		world.sky.setPilotFog(false);
		piloting = false;
		pilotLanding = false;
		pilotVX = pilotVY = 0;
		pilotBeam = 1;
		ship.setBeamFade(1);
		pitch = pilotPitch;
		// de pie sobre el teletransportador: como al aparecer en la nave (gotoShip), no transporta hasta que te apartas y vuelves
		enteringShip = -1;
		releaseAction();
		// multijugador: el punto de aterrizaje del planeta (los invitados llevan alli su nave)
		if( net != null ) net.sentShipMove(ship.x, ship.y);
	}

	/** multijugador: solo el propietario del planeta pilota (mueve el punto de aterrizaje de todos) */
	public var netOwner = true;
	/** multijugador: visitante en este planeta (Rights.RVisitor): no pierde el equipo al morir aqui (DeathDropsPlay.spot) */
	public var netVisitor = false;
	/** multijugador: el planeta es el principal de su propietario, con su sauvegarde encendida (SSharedKeep): aqui tampoco se pierde */
	public var netSharedKeep = false;

	/** multijugador: el propietario ha llevado su nave a (x, y) (SShipMove): la nuestra va alli, y con ella quien vaya dentro */
	/**
	 * el anti-triche del servidor corrige (SCorrect, Msg.CorrectKind): vuelve a (x, y, z), donde estaba bien (0), o muere de la
	 * caida (1) o ahogado (2) que ha sobrevivido. En creativo el servidor no mira nada
	 */
	public function netCorrect( kind : Int, x : Float, y : Float, z : Float ) {
		if( creative ) return;
		if( kind == 0 ) {
			if( piloting ) return;
			px = x;
			py = y;
			pz = z;
			gravity = 0;
			oldSpeedX = oldSpeedY = 0;
			standingBlock = null;
		} else if( life > 0 && (fadeFX == null || !fadeFX.lock) ) {
			var c = Std.int(x);
			hit(life, kind == 1 ? DFall : kind == 2 ? DDrown : c >= 0 && c <= DeathCause.MAX ? (c : DeathCause) : DOther);
		}
	}

	/**
	 * Rejoindre: el servidor lo pone a pie en (x, y, z), mirando a yaw (SJoinSpot: el jugador al que ha ido a ver se ha ido mientras
	 * cargaba el planeta). Tambien en creativo; no pilotando (acaba de llegar: no deberia)
	 */
	public function netJoinSpot( x : Float, y : Float, z : Float, yaw : Float ) {
		if( piloting ) return;
		var s = world.size;
		px = ((x % s) + s) % s;
		py = ((y % s) + s) % s;
		pz = Math.max(1, Math.min(World.HEIGHT - 2, z));
		this.yaw = angleDiff(yaw);
		pitch = 0;
		gravity = 0;
		oldSpeedX = oldSpeedY = 0;
		standingBlock = null;
		enteringShip = -1;
	}

	public function netShipMoved( x : Int, y : Int ) {
		if( ship == null || piloting ) return;
		var s = world.size;
		inline function wrapD( v : Int ) { v = ((v % s) + s) % s; return v > s >> 1 ? v - s : v; }
		var dx = wrapD(x - ship.x), dy = wrapD(y - ship.y);
		if( dx == 0 && dy == 0 ) return;
		var aboard = pz >= World.SHIP_Z;
		ship.slide(dx, dy);
		var d = ship.land();
		if( aboard ) moveRiders(dx + d.dx, dy + d.dy);
	}

	/** lo que va dentro de la nave se mueve con ella: el jugador y los bloques sueltos (las vistas previas de los sintetizadores) */
	function moveRiders( dx : Float, dy : Float ) {
		px += dx;
		py += dy;
		drops.shiftShip(dx, dy);
	}

	/**
	 * WASD / flechas / palanca izquierda: hacia donde acelera la nave, segun la camara (raton y palanca derecha la giran).
	 * Devuelve la velocidad buscada; Dejar la nave (E, Keys) o B la dejan (Esc y Start, en GalaxyApp).
	 */
	function pilotInput( tmod : Float, pad : hxd.Pad ) : { x : Float, y : Float } {
		if( Keys.pressed("leave") || (pad != null && pad.isPressed(pad.config.B)) ) {
			stopPiloting();
			return { x : 0., y : 0. };
		}
		var speed = 0., strafe = 0.;
		var arrows = actionKeys;
		if( Keys.down("forward", arrows) ) speed += 1;
		if( Keys.down("back", arrows) ) speed -= 1;
		if( Keys.down("right", arrows) ) strafe += 1;
		if( Keys.down("left", arrows) ) strafe -= 1;
		if( pad != null ) {
			var dead = 0.2;
			if( Math.abs(pad.xAxis) > dead ) strafe += pad.xAxis;
			if( Math.abs(pad.yAxis) > dead ) speed -= pad.yAxis;
			if( Math.abs(pad.rxAxis) > dead ) yaw += pad.rxAxis * 0.054 * Settings.mouseSens * tmod;
		}
		if( debugPilot != null ) {
			speed = debugPilot.speed;
			strafe = debugPilot.strafe;
		}
		var s = Math.sqrt(speed * speed + strafe * strafe);
		if( s == 0 ) return { x : 0., y : 0. };
		if( s > 1 ) s = 1;
		// mismo angulo que doMove: yaw + atan2(strafe, speed)
		var a = yaw + Math.atan2(strafe, speed);
		return { x : Math.cos(a) * s * hero.pilot, y : Math.sin(a) * s * hero.pilot };
	}

	/** banco de pruebas: mantiene pulsado avanzar (speed) y de lado (strafe) mientras se pilota, de -1 a 1 */
	public var debugPilot : { speed : Float, strafe : Float };

	/**
	 * Un paso del vuelo: la velocidad se acerca poco a poco a la buscada (acelera y frena con suavidad), la nave gira hacia donde
	 * va y se inclina un poco al girar. Al dejarla, frena, vuelve a su orientacion y se centra en su celda; entonces aterriza.
	 */
	function pilotStep( tmod : Float, want : { x : Float, y : Float } ) {
		var dt = tmod / FPS;
		var k = 1 - Math.exp(-dt * (pilotLanding ? PILOT_BRAKE : PILOT_ACCEL));
		pilotVX += (want.x - pilotVX) * k;
		pilotVY += (want.y - pilotVY) * k;
		var v = Math.sqrt(pilotVX * pilotVX + pilotVY * pilotVY);
		if( pilotLanding && v < 0.3 ) pilotVX = pilotVY = v = 0;
		if( v > 0 ) pilotSlide(pilotVX * dt, pilotVY * dt);
		// rumbo: hacia donde va (si va lo bastante rapido) o, al aterrizar, el de siempre (0)
		var h = ship.heading;
		var target = pilotLanding && v < 2 ? 0. : (v > 1 ? Math.atan2(pilotVY, pilotVX) : h);
		var diff = angleDiff(target - h);
		var turn = diff * (1 - Math.exp(-dt * PILOT_TURN * (pilotLanding ? 2 : 1)));
		var bank = dt > 0 ? -turn / dt * 0.25 : 0.;
		if( bank > PILOT_BANK ) bank = PILOT_BANK;
		if( bank < -PILOT_BANK ) bank = -PILOT_BANK;
		var roll = pilotRoll + (bank - pilotRoll) * (1 - Math.exp(-dt * 3));
		pilotRoll = roll;
		ship.setPose(h + turn, roll);
		// el rayo: entero hasta 3 bloques/s, nada desde 9
		var bt = pilotLanding ? 1. : Math.max(0, Math.min(1, 1 - (v - 3) / 6));
		pilotBeam += (bt - pilotBeam) * (1 - Math.exp(-dt * 4));
		ship.setBeamFade(pilotBeam);
		if( !pilotLanding ) return;
		// ya casi parada: se centra en su celda (sin dar saltos) y aterriza cuando esta derecha y en su sitio
		if( v < 2 ) {
			var c = ship.cellDelta();
			var kc = 1 - Math.exp(-dt * 6);
			if( Math.abs(c.dx) > 0.01 || Math.abs(c.dy) > 0.01 ) pilotSlide(c.dx * kc, c.dy * kc);
			// lo que queda (menos de 3 grados y 0.05 bloques) lo quita land sin que se note
			if( v == 0 && Math.abs(c.dx) < 0.05 && Math.abs(c.dy) < 0.05 && Math.abs(angleDiff(ship.heading)) < 0.05 && Math.abs(pilotRoll) < 0.05 )
				finishPiloting();
		}
	}
	var pilotRoll = 0.;
	/** fuerza del rayo en vuelo: a toda velocidad no se ve y aparece al ir despacio, al pararse y al aterrizar, cuando se elige el sitio */
	var pilotBeam = 1.;

	/** angulo llevado a -PI..PI */
	static function angleDiff( a : Float ) : Float {
		a %= Math.PI * 2;
		if( a > Math.PI ) a -= Math.PI * 2;
		if( a < -Math.PI ) a += Math.PI * 2;
		return a;
	}

	/** mueve la nave pilotada (dx, dy) con lo que lleva dentro */
	public function pilotSlide( dx : Float, dy : Float ) {
		if( !piloting ) return;
		ship.slide(dx, dy);
		moveRiders(dx, dy);
	}

	/** Hero.gotoShip: aparece en la nave (encima del teletransportador) o en el suelo, bajo ella */
	public function gotoShip( inside : Bool ) {
		enteringShip = -1;
		if( ship == null ) {
			// en la nave nodriza (o el hangar) Mayus+K vuelve a tu nave
			if( onHangarExit != null && hangar == null ) onHangarExit();
			return;
		}
		px = ship.x + 0.5;
		py = ship.y + 0.5;
		pz = inside ? ship.start.z : ship.z;
		gravity = 0;
		oldSpeedX = oldSpeedY = 0;
		// se mira hacia donde no haya pared
		for( i in 0...4 ) {
			var a = i * Math.PI / 2;
			if( !collide(px + Math.cos(a), py + Math.sin(a), pz + 1.5) ) {
				yaw = a;
				break;
			}
		}
	}

	/** se llama al activar el ordenador de a bordo */
	public dynamic function onComputer() {}
	/** se llama al hacer clic sobre el robot comerciante de la nave nodriza (GalaxyApp.openRobotTalk) */
	public dynamic function onTalk() {}

	/**
	 * el puntero esta sobre un robot comerciante cercano (anadido del port): el rayo de la vista pasa por su cuerpo (un cilindro
	 * de 0.6 de radio y 2 de alto sobre su celda) antes de tocar un bloque al que se apunte. La pared invisible de la tienda
	 * (BShopBarrier) no se apunta y no lo tapa.
	 */
	public function aimedMerchant() : Bool {
		var cp = Math.cos(pitch);
		var dx = Math.cos(yaw) * cp, dy = Math.sin(yaw) * cp, dz = Math.sin(pitch);
		var ex = px, ey = py, ez = pz + viewZ;
		var t = 0.;
		while( t < 6.0 ) {
			t += 0.05;
			var x = ex + dx * t, y = ey + dy * t, z = ez + dz * t;
			for( r in Mothership.robots ) {
				if( r.k >= 4 ) continue;
				var rx = x - (r.x + 0.5), ry = y - (r.y + 0.5);
				if( rx * rx + ry * ry < 0.36 && z >= r.z && z < r.z + 2 ) return true;
			}
			var b = world.block(Math.floor(x), Math.floor(y), Math.floor(z));
			if( b != null && b.hasProp(PCanPick) ) return false;
		}
		return false;
	}
	/** celda del ultimo ordenador activado (en la nave nodriza decide si es el del robot o el de tu nave) */
	public var lastComputer : { x : Int, y : Int, z : Int };

	/** en la nave nodriza: el ordenador del puesto del robot comerciante (cerca del robot), no el de tu nave */
	public function isRobotComputer() : Bool {
		var c = lastComputer;
		if( c == null ) return false;
		for( r in Mothership.robots )
			if( r.k < 4 && Math.abs(r.x - c.x) <= 4 && Math.abs(r.y - c.y) <= 4 && Math.abs(r.z - c.z) <= 2 ) return true;
		return false;
	}

	/** texto de recetas del sintetizador cercano (se muestra en pantalla) */
	public var message : String;
	public var messageRed = false;
	/** se ha minado un bloque que pide esta carga y no se tiene (mine); GalaxyApp lo lee, lo avisa y lo vuelve a poner a null */
	public var lackCharge : Null<ChargeKind>;

	/** ShipLogic.activateBlock, Process.onActivate y Process.toggle: ordenador de a bordo, cantinas, bomba antigua y bloques
	    que se abren o cierran (puertas) */
	public function activateBlock( x : Int, y : Int, z : Int, b : Block ) {
		if( b.activable != null ) {
			var ok = switch( b.activable ) {
				case WEverywhere: true;
				case WInShip: z >= World.SHIP_Z || info.mothership == true; // la nave nodriza cuenta como nave
				case WOnPlanet: z < World.SHIP_Z;
			};
			if( !ok ) return;
			switch( b.k ) {
			case BShipComputer: lastComputer = { x : x, y : y, z : z }; onComputer();
			// multijugador: fabrica el servidor (ServerShip.craft); el resultado llega como sueltos de la nave. La Base de datos de aqui
			// lo cuenta tambien, para verlo ya (sin lo que da una receta al azar: lo sabe el servidor, que manda la suya al volver a entrar)
			case BCrafterComputer:
				if( ship != null ) {
					if( net != null ) {
						Kubindex.crafted(info, ship.craftRule(x, y, z, this));
						net.sentShipCraft(x, y, z);
					} else ship.activateCraft(x, y, z, this);
				}
			// cambio del port: en el hangar (EditShip) y en la nave nodriza no explota, para no romper la nave
			case BArtiBomb: if( net != null && z < World.SHIP_Z ) net.sentActivate(x, y, z) else if( hangar == null && info.mothership != true ) explodeBomb(x, y, z);
			default:
				if( b.hasProp(PContainer) ) openContainer(x, y, z, b);
			}
		} else if( b.toggle != null && net != null && z < World.SHIP_Z ) {
			// multijugador: la puerta del planeta la cambia el servidor (todos la ven)
			net.sentActivate(x, y, z);
		} else if( b.toggle != null ) {
			// Process.toggle: se cambia toda la columna del mismo bloque (una puerta mide varios bloques de alto)
			while( world.block(x, y, z - 1) == b ) z--;
			while( world.block(x, y, z) == b ) {
				world.setBlock(x, y, z, b.toggle);
				z++;
			}
		}
	}

	/** bombas alcanzadas por una explosion: explotan despues, una por fotograma (Process.onActivateLate) */
	var bombQueue : Array<{ x : Int, y : Int, z : Int }> = [];

	/**
	 * Cambio del port: la bomba antigua que alcanza la lava explota como al activarla (en el hangar y en la nave nodriza,
	 * donde no se activa, se rompe y se suelta). Va a bombQueue y explota en el siguiente fotograma, no en medio del paso de
	 * los liquidos. El original la rompia y la soltaba, como sigue haciendo el agua (del mar, puesta o de cascada).
	 */
	function lavaBomb( x : Int, y : Int, z : Int, b : Block ) {
		if( hangar == null && info.mothership != true ) bombQueue.push({ x : x, y : y, z : z }) else breakBlock(x, y, z, b, true);
	}

	/**
	 * Cambio del port (epilepsia, WCAG 2.3.1: no mas de 3 destellos por segundo): fundido de la bomba antigua. En el original
	 * cada explosion empezaba otro fundido casi opaco, rojo cerca y blanco lejos, con un parpadeo al azar en cada imagen; en
	 * una cadena (una bomba por imagen) la pantalla pasaba de rojo a blanco y vuelta en cada imagen. Ahora no
	 * parpadea, y una explosion con el fundido de otra en curso no lo relanza: lo alarga desde la opacidad que tiene, con el
	 * mismo color (2.5 s mas de bajada, sin subir). Solo vuelve a subir si hace BOMB_FLASH_GAP que subio, y entonces se
	 * queda con el color mas rojo de los dos: como mucho un destello por segundo, sea cual sea el numero de bombas.
	 */
	static inline var BOMB_FLASH_GAP = 1.;
	/** opacidad al subir: la media del parpadeo del original (0.9 a 1) */
	static inline var BOMB_FLASH_PEAK = 0.95;
	/** fundido de la ultima explosion (es fadeFX mientras dura) y cuando subio por ultima vez (playSeconds) */
	var bombFade : FadeFX;
	var bombFlashTime = -1000.;

	/** prev: el fundido de bomba en curso antes del golpe de esta explosion (null si no lo habia) */
	function bombFlash( pow : Float, prev : FadeFX ) {
		// tras hit(): el fundido de antes, el del golpe o el de la muerte, del que se conservan el bloqueo, los ojos (dz) y
		// la vuelta a la nave del final
		var cur = fadeFX;
		var gb = Std.int(255 * (1 - (pow < 0 ? 0 : pow)));
		var col = 0xFF0000 | (gb << 8) | gb, peak = BOMB_FLASH_PEAK;
		// sin fundido de bomba en curso, la ultima subida fue hace 2.5 s o mas (lo que dura, y cada explosion lo alarga): sube
		var rise = prev == null || playSeconds - bombFlashTime >= BOMB_FLASH_GAP;
		if( rise ) {
			bombFlashTime = playSeconds;
			if( prev != null && (prev.col & 0xFF) < gb ) col = prev.col;
		} else {
			peak = prev.alpha(prev.t);
			col = prev.col;
		}
		bombFade = fadeFX = { t : 0., col : col, speed : 2.5, alpha : t -> peak * (1 - t),
			lock : cur != null && cur.lock, dz : cur != null ? cur.dz : 0., done : cur != null ? cur.done : function() {} };
	}

	/**
	 * Process.onActivate (BArtiBomb): dano de 20 (en el borde) a 150 (en el centro), temblor a 1, fundido de blanco (en el
	 * borde) a rojo (en el centro; ver bombFlash), y vacia una esfera de radio 8 sin soltar nada. Al activarla se explota; si
	 * se excava hasta el final se recoge, como cualquier bloque (Game.checkToggle / checkAction).
	 */
	/** multijugador: el servidor ha hecho explotar una bomba aqui (los bloques llegan aparte): temblor y particulas */
	public function netBomb( x : Float, y : Float, z : Float ) {
		shake = 1;
		Snd.play("destroyBlock", 0.6);
	}

	/** multijugador: dano de una bomba calculado por el servidor, con su fundido como en explodeBomb */
	public function netHit( dmg : Float ) {
		if( dmg <= 0 ) return;
		var prev = fadeFX != null && fadeFX == bombFade ? fadeFX : null;
		var dying = fadeFX != null && fadeFX.lock;
		hit(dmg, DBomb);
		var pow = Math.max(0, Math.min(1, (dmg - 20) / 130));
		if( !dying ) bombFlash(pow, prev);
	}

	function explodeBomb( x : Int, y : Int, z : Int ) {
		var ray = 8;
		var hx = wrapDist(px - x), hy = wrapDist(py - y), hz = pz - z;
		var pow = 1 - (hx * hx + hy * hy + hz * hz) / (ray * ray);
		var dmg = Math.ceil(130 * pow) + 20;
		// fuera de su alcance (solo en cadena) ni golpe ni fundido: con el dano negativo el original curaria
		if( dmg > 0 ) {
			var prev = fadeFX != null && fadeFX == bombFade ? fadeFX : null;
			// cambio del port: si ya se esta volviendo a la nave (muerto), el fundido de la muerte sigue sin relanzarse
			var dying = fadeFX != null && fadeFX.lock;
			hit(dmg, DBomb);
			if( !dying ) bombFlash(pow, prev);
		}
		shake = 1;
		for( dx in -ray...ray )
			for( dy in -ray...ray )
				for( dz in -ray...ray ) {
					if( dx * dx + dy * dy + dz * dz > ray * ray ) continue;
					var bx = wrapI(x + dx), by = wrapI(y + dy), bz = z + dz;
					// la nave no se toca; la capa 0 y la de arriba del todo tampoco (World.setBlock no las cambia)
					if( bz >= World.SHIP_Z || bz < 1 || bz >= World.HEIGHT - 1 ) continue;
					var old = world.block(bx, by, bz);
					if( old == null ) continue;
					// cambio del port: lo que no se rompe (power -1, la roca madre) se queda; el original miraba la potencia
					// de la bomba y no la del bloque
					var req = old.requiredPower != null ? old.requiredPower : old.matter.requiredPower;
					if( req != null && req < 0 ) continue;
					if( old.hasProp(PContainer) ) breakChest(bx, by, bz);
					world.setBlock(bx, by, bz, null);
					// cambio del port: 8 trozos por bloque en vez de 75; con unos 1000 bloques salian hasta 70000 y el juego se
					// quedaba a pocos fotogramas por segundo
					parts.doBreak(bx, by, bz, old, 8);
					process.onSet(bx, by, bz, old, null);
					// cambio del port: en el original onActivateLate comprobaba que la bomba alcanzada seguia ahi, pero ya
					// se habia quitado y nunca explotaba; aqui explota, como pretendia el codigo
					if( old.k == BArtiBomb && (dx != 0 || dy != 0 || dz != 0) ) bombQueue.push({ x : bx, y : by, z : bz });
				}
	}

	// ---------------------------------------------------------------- excavar y colocar

	inline function wrapI( v : Int ) : Int {
		var s = world.size;
		return v < 0 ? v + s : (v >= s ? v - s : v);
	}

	/** Render.doPick del original: se apunta a todo lo que tiene PCanPick (no lo quitan BFDetail ni BFNoPick: el agua no, la fuente de cascada si) */
	inline function blocking( b : Block ) : Bool {
		return b.hasProp(PCanPick);
	}

	static var pickBoxes = new Map<Int, { x1 : Float, y1 : Float, z1 : Float, x2 : Float, y2 : Float, z2 : Float }>();

	/**
	 * Caja con la que se apunta a un bloque: la suya (BFSize) o, en las plantas y demas modelos, la de su dibujo.
	 * Cambio del port: el original apuntaba a los modelos como a un bloque entero y, con varias plantas juntas, costaba
	 * romper la que se miraba. Las plantas en cruz ocupan la celda en diagonal: se apuntan por su parte central.
	 */
	/**
	 * Cambio del port: plantas y demas modelos se apuntan por lo que se ve. El tramo del rayo de (ax,ay,az) a (bx,by,bz),
	 * en coordenadas de la celda, cruza alguna cara del modelo en un pixel no transparente de su textura.
	 */
	static function modelHit( b : Block, ax : Float, ay : Float, az : Float, bx : Float, by : Float, bz : Float ) : Bool {
		var md = Models.of(b);
		var v = md.v, pix = Atlas.pixels;
		var n = Std.int(v.length / 24);
		for( q in 0...n ) {
			var o = q * 24;
			var sel = Std.int(v[o + 3]);
			var tile = !md.multi || sel == 0 ? b.tlr : (sel == 1 ? b.tu : b.td);
			if( tile < 0 || tile >= 0xFFF ) continue;
			// plano de la cara (vertices 0, 1, 2)
			var x0 = v[o], y0 = v[o + 1], z0 = v[o + 2];
			var e1x = v[o + 6] - x0, e1y = v[o + 7] - y0, e1z = v[o + 8] - z0;
			var e2x = v[o + 12] - x0, e2y = v[o + 13] - y0, e2z = v[o + 14] - z0;
			var nx = e1y * e2z - e1z * e2y, ny = e1z * e2x - e1x * e2z, nz = e1x * e2y - e1y * e2x;
			var da = nx * (ax - x0) + ny * (ay - y0) + nz * (az - z0);
			var db = nx * (bx - x0) + ny * (by - y0) + nz * (bz - z0);
			if( (da > 0 && db > 0) || (da < 0 && db < 0) || da == db ) continue;
			var t = da / (da - db);
			var px = ax + (bx - ax) * t, py = ay + (by - ay) * t, pz = az + (bz - az) * t;
			// triangulos (0,1,2) y (2,1,3), como World.addModel
			for( tri in 0...2 ) {
				var i0 = tri == 0 ? 0 : 2, i1 = 1, i2 = tri == 0 ? 2 : 3;
				var a0 = o + i0 * 6, a1 = o + i1 * 6, a2 = o + i2 * 6;
				var ux = v[a1] - v[a0], uy = v[a1 + 1] - v[a0 + 1], uz = v[a1 + 2] - v[a0 + 2];
				var wx = v[a2] - v[a0], wy = v[a2 + 1] - v[a0 + 1], wz = v[a2 + 2] - v[a0 + 2];
				var rx = px - v[a0], ry = py - v[a0 + 1], rz = pz - v[a0 + 2];
				var uu = ux * ux + uy * uy + uz * uz, uw = ux * wx + uy * wy + uz * wz, ww = wx * wx + wy * wy + wz * wz;
				var ru = rx * ux + ry * uy + rz * uz, rw = rx * wx + ry * wy + rz * wz;
				var den = uu * ww - uw * uw;
				if( den == 0 ) continue;
				var s1 = (ww * ru - uw * rw) / den, s2 = (uu * rw - uw * ru) / den;
				if( s1 < 0 || s2 < 0 || s1 + s2 > 1 ) continue;
				inline function fu( k : Int ) return v[k + 3] - Std.int(v[k + 3]);
				var u = fu(a0) + (fu(a1) - fu(a0)) * s1 + (fu(a2) - fu(a0)) * s2;
				var w = v[a0 + 4] + (v[a1 + 4] - v[a0 + 4]) * s1 + (v[a2 + 4] - v[a0 + 4]) * s2;
				// con un margen de 3 pixeles (1/10 de bloque) alrededor: los huecos entre hojas no dejan pasar el rayo al suelo
				var ts = Std.int(pix.width / 64);
				var t0x = (tile & 63) * ts, t0y = (tile >> 6) * ts;
				var tx = Std.int(((tile & 63) / 64 + u) * pix.width), ty = Std.int(((tile >> 6) / 64 + w) * pix.height);
				for( ddy in -3...4 )
					for( ddx in -3...4 ) {
						var sx = tx + ddx, sy = ty + ddy;
						if( sx < t0x || sy < t0y || sx >= t0x + ts || sy >= t0y + ts ) continue;
						if( (pix.getPixel(sx, sy) >>> 24) >= 128 ) return true;
					}
			}
		}
		return false;
	}

	public static function pickBox( b : Block ) {
		if( b.size != null ) return b.size;
		if( b.type != BTModel && b.type != BTModel2Side && b.type != BTSprite ) return null;
		var c = pickBoxes.get(b.index);
		if( c != null ) return c;
		var v = Models.of(b).v;
		var x1 = 1., y1 = 1., z1 = 1., x2 = 0., y2 = 0., z2 = 0.;
		var i = 0;
		while( i < v.length ) {
			x1 = Math.min(x1, v[i]); x2 = Math.max(x2, v[i]);
			y1 = Math.min(y1, v[i + 1]); y2 = Math.max(y2, v[i + 1]);
			z1 = Math.min(z1, v[i + 2]); z2 = Math.max(z2, v[i + 2]);
			i += 6;
		}
		if( x2 < x1 ) return null;
		if( x2 - x1 > 0.9 && y2 - y1 > 0.9 ) {
			x1 = y1 = 0.2;
			x2 = y2 = 0.8;
		}
		// planos (enredaderas): un poco de grosor para poder apuntarlos
		if( x2 - x1 < 0.16 ) { var cx = (x1 + x2) * 0.5; x1 = cx - 0.08; x2 = cx + 0.08; }
		if( y2 - y1 < 0.16 ) { var cy = (y1 + y2) * 0.5; y1 = cy - 0.08; y2 = cy + 0.08; }
		c = { x1 : x1, y1 : y1, z1 : Math.max(0, z1), x2 : x2, y2 : y2, z2 : Math.max(Math.min(1, z2), 0.25) };
		pickBoxes.set(b.index, c);
		return c;
	}

	/**
	 * Primer bloque que toca el rayo del centro de la pantalla (alcance 7). Igual que Render.pick del original, la altura
	 * se corrige con la curvatura del planeta (z + r2 * curve), porque lo que se ve esta curvado.
	 */
	function pick( hand : Block ) : Select {
		var cp = Math.cos(pitch);
		var dx = Math.cos(yaw) * cp, dy = Math.sin(yaw) * cp, dz = Math.sin(pitch);
		// con el temblor de la camara: el original apunta desde ella (Render.pick)
		var ex = px, ey = py, ez = pz + viewZ + Math.sin(walkBobbing) * 0.05 + shakeZ;
		var curve = hangar != null ? 0. : World.curve(world.size);
		var lx = Math.floor(ex), ly = Math.floor(ey), lz = Math.floor(ez), have = false;
		var cx = lx, cy = ly, cz = lz; // celda en la que esta el rayo
		var sx = lx, sy = ly, sz = lz; // celda de la camara
		var t = 0.;
		var ox = ex, oy = ey, oz = ez; // punto anterior del rayo
		while( t < 7.0 ) {
			t += 0.02;
			var hx = dx * t, hy = dy * t;
			var x = ex + hx, y = ey + hy, z = ez + dz * t + (hx * hx + hy * hy) * curve;
			var px0 = ox, py0 = oy, pz0 = oz;
			ox = x; oy = y; oz = z;
			var ix = Math.floor(x), iy = Math.floor(y), iz = Math.floor(z);
			// se pone en la celda por la que el rayo llega a la del bloque tocado (su cara del lado del jugador, Render.pick), no en
			// la del bloque: en los modelos y los bloques con caja el rayo cruza parte de su celda antes de tocarlos
			if( ix != cx || iy != cy || iz != cz ) {
				lx = cx; ly = cy; lz = cz;
				cx = ix; cy = iy; cz = iz;
			}
			// (no se salta la misma celda: los bloques parciales solo cuentan si el rayo pasa por su caja)
			// el agua que no se apunta (mar, cascada que cae, agua puesta) no para el rayo: se pone bajo el agua; la fuente de
			// cascada y la arena movediza si lo paran: se pone contra ellas (Render.pick del original)
			// la celda de la camara no cuenta: el original empieza el rayo en su borde (Render.pick), asi con la cabeza dentro de
			// una fuente de cascada o de arena movediza se apunta a lo de delante
			// cambio del port: salvo un tableau (BFOnWall), una placa contra la pared: se puede estar en su celda, pegado a el, y apuntarlo
			var b = world.block(ix, iy, iz);
			if( ix == sx && iy == sy && iz == sz && (b == null || b.wall < 0) ) b = null;
			// con un bloque en la mano tampoco lo paran las hierbas ni las estalactitas: se pisan al poner (Block.canOverride), como
			// en el original, donde BFDetail les quita PCanPick (aqui se apuntan para romperlas, PortRules)
			if( b != null && hand != null && b.canOverride() ) b = null;
			var bx = b != null ? pickBox(b) : null;
			var model = b != null && b.size == null && bx != null && Atlas.pixels != null;
			// una escalera (Stair) se apunta por sus dos cajas: por encima del escalon el rayo sigue hasta el respaldo o lo de detras
			if( b != null && blocking(b) && (model ? modelHit(b, px0 - ix, py0 - iy, pz0 - iz, x - ix, y - iy, z - iz)
				: b.stair >= 0 ? Stair.inside(b.stair, x - ix, y - iy, z - iz)
				: (bx == null || (x - ix >= bx.x1 && x - ix <= bx.x2 && y - iy >= bx.y1 && y - iy <= bx.y2 && z - iz >= bx.z1 && z - iz <= bx.z2))) ) {
				if( Dev.trace && iz >= World.SHIP_Z ) Sys.println("pick: toca " + b.k + "@" + ix + "," + iy + "," + iz + " antes=" + lx + "," + ly + "," + lz + " mano=" + (hand != null) + " enZona=" + ship.inCraft(lx, ly, lz));
				// la capa 0 (roca madre) se apunta como en el original (Render.doPick: solo z < 0 queda fuera): se pone encima,
				// pero no se rompe (power -1)
				if( !have || iz < 0 ) return null;
				// cambio del port: con un bloque en la mano, la hierba alta apuntada se pisa (PortRules.placeOver): se pone en su celda
				if( hand != null && PortRules.placeOver(b) ) {
					lx = ix;
					ly = iy;
					lz = iz;
				}
				// hangar: solo dentro de la zona construible (EditShip.checkSelect); para poner basta con que el sitio lo este
				if( hangar != null && !Hangar.inZone(ix, iy, iz) && (hand == null || !Hangar.inZone(lx, ly, lz)) ) return null;
				// nave nodriza: no se rompe ni se construye; como en tu nave (ShipLogic.checkSelect), solo se apunta a lo que se activa
				if( info.mothership == true && !editMother && (hand != null || (b.activable == null && b.toggle == null && !b.hasProp(PContainer))) ) return null;
				if( iz >= World.SHIP_Z ) {
					// en la nave solo se puede apuntar a lo que se activa (puertas, ordenador); el casco no se toca (ShipLogic.checkSelect)
					if( hand == null ) {
						// mano vacia: se apunta a lo que se activa o a lo que se puso en una zona de sintetizador
						if( b.activable == null && b.toggle == null && !ship.inCraft(ix, iy, iz) ) return null;
					} else if( !ship.inCraft(lx, ly, lz) )
						return null; // con un bloque en la mano solo se puede poner dentro de esas zonas
				} else if( iz >= World.HEIGHT - 1 || (hand != null && lz >= World.HEIGHT - 1) )
					return null; // con un bloque en la mano cuenta la celda donde iria (Game.update: select.z >= ZSIZE - 1)
				// con un bloque en la mano no se apunta si donde iria hay algo que no se pisa (Render.pick: "it might be a block which
				// we can't pick"), p. ej. un modelo por cuyo hueco ha pasado el rayo
				var old = hand != null ? world.block(lx, ly, lz) : null;
				if( old != null && !overridable(old) ) return null;
				return { x : wrapI(ix), y : wrapI(iy), z : iz, b : b, tx : wrapI(lx), ty : wrapI(ly), tz : lz, hx : x, hy : y, hz : z, power : 0. };
			}
			have = true;
		}
		return null;
	}

	/** ordenador de un sintetizador de tu nave (fuera de su zona: no se rompe). En el hangar y en la nave nodriza no hay ship */
	function isSynth( s : Select ) : Bool {
		return s != null && ship != null && s.z >= World.SHIP_Z && s.b.k == BCrafterComputer && !ship.inCraft(s.x, s.y, s.z);
	}

	/**
	 * El bloque de la mano (Game.handBlock): el de la casilla elegida. Cambio del port: si se excava con una casilla vacia, lo
	 * que se recoge entra en ella (Inventory.addBlock: la primera libre) y el original lo volvia a poner al momento, con el boton
	 * aun pulsado. La mano sigue vacia hasta soltar el boton o cambiar de casilla; al volver a pulsar, se pone (como el original
	 * con el ultimo bloque puesto, que espera a que se suelte el boton)
	 */
	public function handBlock() : Block {
		return inv.blockIndex == digSlot ? null : inv.getCurrentBlock();
	}

	function updateAction( tmod : Float, controls : Bool, pad : hxd.Pad ) {
		var held = false, forceEmpty = false;
		if( controls && actionKeys ) {
			// teclas de Keys (por defecto clic / E / Mayus, clic central = copiar, 1-0 casillas, Tab excavador, R / Supr tirar)
			held = Keys.down("action");
			if( pad != null ) {
				var rt = pad.isDown(pad.config.RT), lt = pad.isDown(pad.config.LT);
				if( rt || lt ) held = true;
				forceEmpty = rt && !lt;
				// como el mando de la version Flash (input/Pad.hx): RB / cruceta derecha = casilla siguiente,
				// LB / cruceta izquierda = anterior, Y = tirar el bloque elegido
				if( pad.isPressed(pad.config.RB) || pad.isPressed(pad.config.dpadRight) ) inv.scroll(-1);
				if( pad.isPressed(pad.config.LB) || pad.isPressed(pad.config.dpadLeft) ) inv.scroll(1);
				if( pad.isPressed(pad.config.Y) && inv.getCurrentBlock() != null ) dropCurrent();
				if( pad.isPressed(pad.config.analogClick) ) copyTarget();
			}
			if( Keys.pressed("copy") ) copyTarget();
			// casillas: TAB = excavador, 1..9 y 0 = los 10 bloques. El original (Game.checkKeys) ponia el excavador tambien en 1
			// y dejaba la ultima casilla sin atajo; aqui se corrige a peticion de los jugadores
			for( i in 1...11 )
				if( Keys.pressed(Keys.SLOT_IDS[i - 1]) && inv.inv.t.length >= i ) inv.select(i);
			if( Keys.pressed("digger") ) inv.select(0);
			// Mayus + K: volver a la nave (Game.checkKeys); sin nave (nave nodriza) gotoShip sale de ella al momento
			if( Keys.pressed("ship") ) {
				if( ship != null ) returnToShip(true);
				else gotoShip(true);
			}
			if( Keys.pressed("drop") && inv.getCurrentBlock() != null ) dropCurrent();
		}
		if( debugAction || (debugKey != null && actionKeys) ) {
			held = true;
			armed = true;
		}
		if( debugClick > 0 ) {
			// solo pruebas: un clic completo (se pulsa 10 fotogramas y se suelta)
			debugClick++;
			held = debugClick > 8 && debugClick < 20;
		}
		if( !held ) digSlot = -1;
		var hand = forceEmpty ? null : handBlock();
		if( !held ) {
			armed = true;
			actionWait = false;
			// cambio del port: la pausa tras poner (15, Game.checkAction) solo marca el ritmo con el boton mantenido; al soltarlo se
			// quita, si no un clic rapido justo despues (p. ej. una segunda tabla encima de la primera) no ponia nada
			if( placedHold ) actionPause = 0;
			placedHold = false;
		}
		// robot comerciante de la nave nodriza: un clic sobre el le habla (onTalk) en vez de usar el laser
		if( controls && held && armed && !actionWait && info.mothership == true && aimedMerchant() ) {
			armed = false;
			onTalk();
		}
		laserActive = controls && held && armed && !actionWait;
		if( laserActive && hand == null && !forceEmpty ) digSlot = inv.blockIndex;
		if( actionPause > 0 ) actionPause -= tmod;

		// seleccion (Game.update: no se puede apuntar a la propia celda ni a la de encima). Con los pies en la arena movediza el
		// rayo para en ella (Render.pick) y mirando abajo no se apunta nada: es del original y se queda a proposito
		var prev = select;
		var s : Select = null;
		if( controls || select != null || debugAction ) {
			// cambio del port: con un bloque en la mano, el ordenador del sintetizador se usa como con la mano vacia (antes habia que
			// pasar a la casilla del excavador: con la mano llena el rayo solo apunta a las zonas de sintetizador)
			if( hand != null && isSynth(s = pick(null)) ) hand = null;
			else s = pick(hand);
		}
		if( s != null ) {
			var cx = hand == null ? s.x : s.tx, cy = hand == null ? s.y : s.ty, cz = hand == null ? s.z : s.tz;
			// cambio del port: un tableau en la celda del jugador se puede romper (no se pone nada en ella)
			if( cx == Std.int(px) && cy == Std.int(py) && (cz == Std.int(pz) || cz == Std.int(pz) + 1) && (hand != null || s.b.wall < 0) ) s = null;
		}
		if( s != null && prev != null && prev.x == s.x && prev.y == s.y && prev.z == s.z && prev.b == s.b ) {
			// misma celda: se conserva lo acumulado
			prev.hx = s.hx;
			prev.hy = s.hy;
			prev.hz = s.hz;
			prev.tx = s.tx;
			prev.ty = s.ty;
			prev.tz = s.tz;
			s = prev;
		}
		select = s;
		synthAimed = hand == null && isSynth(s);
		// cambio del port: el clic derecho (no hacia nada) tambien usa el ordenador del sintetizador, con o sin bloque en la mano
		if( synthAimed && controls && actionKeys && Keys.pressed("synth") ) activateBlock(s.x, s.y, s.z, s.b);

		if( !laserActive ) {
			if( activatePending != null ) {
				var a = activatePending;
				activatePending = null;
				if( a == select ) activateBlock(a.x, a.y, a.z, a.b);
				// la pedida al pulsar y no abierta (openContainer la ha tomado si era esta)
				cancelChestAim();
			}
			if( select != null ) select.power = 0;
			return;
		}
		if( select == null ) return;
		if( hand == null ) {
			mine(tmod);
			laserParts(tmod);
		} else
			place(hand);
	}

	/** Game.checkAction con la mano vacia: acumula potencia segun la dureza del bloque (requiredPower) y las cargas. */
	function mine( tmod : Float ) {
		var s = select;
		var b = s.b;
		// Base de datos ESCorp: lo que toca el laser queda localizado, aunque no se pueda romper (Kubindex)
		Kubindex.see(info, b);
		// bloques que se activan (ordenador, puertas, cofres): al soltar el boton se activan (Game.checkToggle); si se
		// mantiene el laser hasta el final se rompen, como en el original (checkAction no los distingue)
		if( b.activable != null || b.toggle != null ) {
			if( s.power == 0 ) s.power = 1e-8;
			if( activatePending != s ) aimActivable(s);
			activatePending = s;
		}
		// en una zona de sintetizador se excava x4 y sin necesitar cargas (ShipLogic.checkSelect)
		// cambio del port: en el hangar tambien, a proposito, para editar la nave con comodidad (alli la velocidad y las cargas
		// no importan). En el original (EditShip) se excava x1 y con las cargas, como en el planeta
		var inCraft = inCraftZone(s.x, s.y, s.z);
		var matter = b; // la dureza y la carga salen de la familia del propio bloque (Block.resolveMining), no de su matter
		var req = b.requiredPower != null ? b.requiredPower : matter.requiredPower;
		if( req == null ) req = 1;
		// cambio del port: un operador en creativo rompe la roca madre puesta por un jugador, como cualquier bloque en creativo
		if( req <= 0 && PortRules.operatorBreaks(world, s.x, s.y, s.z, b, creative && (net == null || net.manager)) ) req = 1;
		// en creativo los bloques que se activan (ordenador, puertas, cofres) no se rompen de golpe: hay que mantener el laser
		var instant = creative && req > 0 && b.activable == null && b.toggle == null;
		var power = inCraft ? 4.0 : 1.0;
		laserCharge = null;
		if( !inCraft && matter.quickBreaks != null )
			for( c in matter.quickBreaks )
				if( inv.hasCharge(c.c) ) {
					power *= c.v;
					laserCharge = c.c;
					break;
				}
		if( creative ) laserCharge = null;
		var noCharge = req > 0 && matter.hasProp(PRequireCharge) && laserCharge == null && !creative && !inCraft;
		if( req > 0 && !noCharge ) {
			canBreak = true;
			if( actionPause > 0 ) {
				if( s.power == 0 ) s.power = 1e-8;
				return;
			}
			// cambio del port: minePower es lo que avanza un tick (1/32 s); se suma en cada fotograma en proporcion a tmod. El original
			// sumaba un tick entero cada vez que acababa actionPause = 1, y esa pausa se redondeaba al fotograma: la duracion dependia
			// de los FPS (+7 % a 60, +11 % a 144, +33 % a 24, hasta x1,5 en torno a 32)
			s.power += instant ? 1 : hero.minePower(miningPower, power, req) * tmod;
		} else
			canBreak = false;
		if( debugDeny || (info.mothership == true && !editMother) ) canBreak = false;
		// sin la carga que pide (cambio del port: el original no decia nada): GalaxyApp lo avisa (KubNotify.missingCharge)
		else if( noCharge && matter.quickBreaks != null ) lackCharge = matter.quickBreaks[0].c;
		// en tu nave, ordenador y puertas solo se usan, no se rompen (ShipLogic.checkSelect: allowBreak = false)
		if( s.z >= World.SHIP_Z && !inCraft && (b.activable != null || b.toggle != null) ) canBreak = false; // la nave nodriza no se rompe
		// tutorial: en el hangar no se rompe nada; lo que se activa (puertas, ordenador) se sigue usando, sin aviso
		if( canBreak && hangar != null && hangarRule != null ) {
			var why = hangarRule(false, s.x, s.y, s.z, b);
			if( why != null ) {
				canBreak = false;
				if( b.activable == null && b.toggle == null ) {
					hangarRefused = why;
					hangarRefusedTime = 90;
				}
			}
		}
		// hangar: una cantina de la nave con algo dentro no se quita (su contenido es el de a bordo, ShipChests). Se avisa cuando el
		// laser ya hace efecto, no con un toque (que la activa: openContainer)
		if( canBreak && hangar != null && b.hasProp(PContainer) && !ShipChests.isEmpty(ShipChests.find(info.chests, chestKey(s.x, s.y, s.z))) ) {
			canBreak = false;
			if( s.power >= 0.15 ) {
				hangarRefused = Lang.t("hangar.chest_full");
				hangarRefusedTime = 90;
			}
		}
		// 1e-9 de tolerancia: n sumas de 1 / (req * 40) dan 0.99999... (dureza 0.7: 29 ticks en vez de 28, dureza 2: 81 en vez de 80), y
		// segun los FPS el redondeo cae a un lado u otro
		if( s.power < 1 - 1e-9 || !canBreak ) return;
		if( laserCharge != null ) {
			inv.useCharge(laserCharge);
			if( net != null ) net.sentCharge(laserCharge);
		}
		activatePending = null;
		// una cantina pedida al pulsar (aimActivable) que se rompe no se abre: el servidor la suelta
		cancelChestAim();
		breakBlock(s.x, s.y, s.z, b);
		Kubindex.broke(info, b);
		if( creative ) actionPause = 8;
		select = null;
	}

	/**
	 * Game.update: mientras el laser toca un bloque que se puede romper, salta un trozo de su textura en el punto de impacto
	 * 1 vez de cada 2 (1 de cada 6 sin potencia acumulada). Nada si no se puede romper (roca madre, sin la carga, puertas y
	 * ordenador de la nave) ni, en lo que se activa (puertas, ordenadores, cofres), por debajo de 0.15.
	 * Cambio del port: el original tira el dado en cada fotograma dibujado; aqui una vez por tmod (1/32 s,
	 * mt.Timer.wantedFPS), para que no dependa de los FPS.
	 */
	function laserParts( tmod : Float ) {
		var s = select;
		if( s == null || !canBreak || ((s.b.activable != null || s.b.toggle != null) && s.power < 0.15) ) return;
		laserPartsTime += tmod;
		if( laserPartsTime < 1 ) return;
		// punto de impacto en la cara del bloque (Selection.pt de Render.pick): el punto del rayo ya esta dentro de la celda,
		// se vuelve atras por el rayo hasta su borde
		var cp = Math.cos(pitch);
		var dx = Math.cos(yaw) * cp, dy = Math.sin(yaw) * cp, dz = Math.sin(pitch);
		var fx = wrapDist(s.hx - s.x), fy = wrapDist(s.hy - s.y), fz = s.hz - s.z;
		inline function back( f : Float, d : Float ) return d > 0 ? f / d : (d < 0 ? (f - 1) / d : 1e9);
		var tx = back(fx, dx), ty = back(fy, dy), tz = back(fz, dz);
		var t = Math.min(tx, Math.min(ty, tz));
		fx -= dx * t;
		fy -= dy * t;
		fz -= dz * t;
		if( t == tx ) fx = dx > 0 ? 0 : 1;
		else if( t == ty ) fy = dy > 0 ? 0 : 1;
		else fz = dz > 0 ? 0 : 1;
		while( laserPartsTime >= 1 ) {
			laserPartsTime -= 1;
			if( Std.random(s.power > 0 ? 2 : 6) == 0 ) parts.doLaser(s.x + fx, s.y + fy, s.z + fz, s.b, s.x, s.y, s.z);
		}
	}

	/** se pisa al poner: Block.canOverride del original (hierbas, estalactitas, liquido que no se apunta) y la hierba alta (PortRules) */
	static inline function overridable( b : Block ) : Bool {
		return b.canOverride() || PortRules.placeOver(b);
	}

	/**
	 * Lo que place exige a la celda elegida: sitio libre (o que se pisa) y algo que sujete el bloque (anclas e imanes); en la nave,
	 * una zona de sintetizador. La sombra del bloque (Fx) usa lo mismo: no se ve donde el clic no pondria nada.
	 */
	public function canPlace( s : Select, hand : Block ) : Bool {
		var x = s.tx, y = s.ty, z = s.tz;
		// un tableau solo va contra una pared apuntada, que lo sujeta (y en la nave, contra lo que sea)
		var put = placedBlock(s, hand);
		if( put == null ) return false;
		// en la nave solo se coloca dentro de las zonas de sintetizador (el casco se edita en el hangar) y alli no hace falta apoyo
		var inShip = z >= World.SHIP_Z;
		if( inShip && !ship.inCraft(x, y, z) ) return false;
		// fuera del rango del planeta World.setBlock no pone nada: tampoco se gasta el bloque
		if( !inShip && (z < 1 || z >= World.HEIGHT - 1) ) return false;
		// celda ocupada (p. ej. por lo que se acaba de poner): no se gasta nada
		var here = world.block(x, y, z);
		if( here != null && !overridable(here) ) return false;
		if( inShip ) return true; // select.ignoreMagnets del original
		if( heatRefused(x, y, z, put) ) return false;
		var tmp : Block;
		if( put.wall >= 0 ) return (tmp = world.block(s.x, s.y, s.z)) != null && tmp.hasMagnet(LeftRight);
		// un panneau de pie (Sign), sobre el bloque de debajo
		if( put.sign >= 4 ) return (tmp = world.block(x, y, z - 1)) != null && tmp.hasMagnet(Up);
		if( hand.canPut(Up) && (tmp = world.block(x, y, z + 1)) != null && tmp.hasMagnet(Down) ) return true;
		if( hand.canPut(Down) && (tmp = world.block(x, y, z - 1)) != null && tmp.hasMagnet(Up) ) return true;
		if( hand.canPut(LeftRight) ) {
			if( (tmp = world.block(x + 1, y, z)) != null && tmp.hasMagnet(LeftRight) ) return true;
			if( (tmp = world.block(x - 1, y, z)) != null && tmp.hasMagnet(LeftRight) ) return true;
			if( (tmp = world.block(x, y - 1, z)) != null && tmp.hasMagnet(LeftRight) ) return true;
			if( (tmp = world.block(x, y + 1, z)) != null && tmp.hasMagnet(LeftRight) ) return true;
		}
		return false;
	}

	/** agua o fuente de cascada en la esfera de una braise solidificada (WorldProcess.repelled): no se pone (en el hangar no hay braise que valga) */
	function heatRefused( x : Int, y : Int, z : Int, b : Block ) : Bool {
		return hangar == null && z < World.SHIP_Z && WorldProcess.repelled(b) && WorldProcess.heatNear(world, x, y, z);
	}

	/**
	 * El bloque que pondria place: el de la mano, girado segun hacia donde mira el jugador si tiene BFFlip. Un tableau (BFOnWall)
	 * cuelga de la cara apuntada: el de sus 4 bloques que tiene la pared en ese lado, o null si no es la de una pared (el suelo,
	 * un techo o el rayo que llega en diagonal por una esquina). Una escalera (Stair) mira al jugador: el respaldo contra el bloque
	 * apuntado de lado (como un tableau) y, apuntando a un suelo, a un techo o en diagonal, del lado al que mira el jugador.
	 */
	public function placedBlock( s : Select, hand : Block ) : Block {
		if( hand.sign >= 0 ) {
			// panneau en bois (Sign): apuntando al lado de un bloque, colgado de el como un tableau; apuntando a un suelo, de pie y de
			// cara al jugador (la espalda hacia donde mira, como el respaldo de una escalera). Ni en un techo ni en diagonal
			var dx = Std.int(wrapDist(s.x - s.tx)), dy = Std.int(wrapDist(s.y - s.ty));
			if( s.z == s.tz ) return hand.onWall(dx, dy);
			if( s.tz == s.z + 1 && dx == 0 && dy == 0 ) return hand.signPost(Stair.turnFromYaw(yaw));
			return null;
		}
		if( hand.stair >= 0 ) {
			var dx = Std.int(wrapDist(s.x - s.tx)), dy = Std.int(wrapDist(s.y - s.ty));
			var t = s.z == s.tz ? Stair.turnFor(dx, dy) : -1;
			return hand.stairTurn(t >= 0 ? t : Stair.turnFromYaw(yaw));
		}
		if( hand.wall < 0 ) return hand.getFlip(yaw);
		if( s.z != s.tz ) return null;
		return hand.onWall(Std.int(wrapDist(s.x - s.tx)), Std.int(wrapDist(s.y - s.ty)));
	}

	/** Game.checkAction con un bloque en la mano: se coloca si algo lo sujeta (anclas e imanes). */
	function place( hand : Block ) {
		var s = select;
		// hangar: ni liquidos ni la bomba exotica a bordo (cambio del port); no se pone y se dice por que
		var refused = hangar != null ? Hangar.forbidden(hand) : null;
		var why = refused != null ? Lang.t("hangar." + refused) : (hangar != null && hangarRule != null ? hangarRule(true, s.tx, s.ty, s.tz, hand) : null);
		// tutorial: en la zona del sintetizador, solo la bauxita y el aluminio (Tutorial.synthRule)
		if( why == null && hangar == null && s.tz >= World.SHIP_Z && ship.inCraft(s.tx, s.ty, s.tz) ) why = Tutorial.synthRule(info, hand);
		// el agua (y la fuente de cascada) no se pone en la esfera de una braise solidificada: se queda en la mano
		if( why == null && heatRefused(s.tx, s.ty, s.tz, hand) ) why = Lang.t("place.heat_water");
		// el panneau en bois solo en un planeta: su texto no viaja con la nave (en el hangar lo dice Hangar.forbidden)
		if( why == null && hand.sign >= 0 && (s.tz >= World.SHIP_Z || info.mothership == true) ) why = Lang.t("hangar.no_sign");
		if( why != null ) {
			if( !placedHold ) {
				hangarRefused = why;
				hangarRefusedTime = 180;
			}
			return;
		}
		if( !canPlace(s, hand) || actionPause > 0 ) return;
		var put = placedBlock(s, hand);
		var x = s.tx, y = s.ty, z = s.tz;
		var inShip = z >= World.SHIP_Z;
		var here = world.block(x, y, z);
		actionPause = creative ? 6 : 15;
		if( !creative && !inv.useCurrentBlock() ) return;
		// bien puesto: se quita el aviso que hubiera y no se avisa de nada hasta soltar el boton
		placedHold = true;
		hangarRefusedTime = 0;
		// si era el ultimo bloque, hay que soltar el boton antes de seguir (evita excavar sin querer)
		if( inv.getCurrentBlock() == null ) actionWait = true;
		if( Dev.trace ) Sys.println("place en " + x + "," + y + "," + z + " sobre " + s.b.k + "@" + s.x + "," + s.y + "," + s.z + " antes=" + world.block(x, y, z));
		// la hierba alta pisada (PortRules.placeOver) se rompe antes y suelta lo suyo; las hierbas de Block.canOverride desaparecen.
		// Cuenta como rota en la Base de datos, como en el servidor (CBreak)
		if( here != null && !here.canOverride() ) {
			breakBlock(x, y, z, here);
			Kubindex.broke(info, here);
			here = null;
		}
		// el agua puesta por el jugador se extiende como la cascada (si no, inundaria como el mar)
		if( put.type == BTWater && !inShip && hangar == null ) world.setWater(x, y, z, put, WorldProcess.PLACED);
		else world.setBlock(x, y, z, put);
		if( !inShip ) {
			if( net != null ) {
				net.sentPlace(x, y, z, put, put.type == BTWater && hangar == null ? WorldProcess.PLACED : 0, @:privateAccess inv.blockIndex);
				process.trackSet(x, y, z, here, put);
			} else process.onSet(x, y, z, here, put);
		}
		if( inShip ) {
			ship.craft(x, y, z, put, this);
			if( net != null ) net.sentShipSet(x, y, z, null, put, @:privateAccess inv.blockIndex);
		}
		Kubindex.placed(info, put);
		select = null;
		// panneau en bois: la ventana para escribir su texto (GalaxyApp), una sola vez
		if( put.sign >= 0 && !inShip && hangar == null && onSign != null ) onSign(wrapI(x), wrapI(y), z);
	}

	/** Game.blockBreak: suelta lo que corresponda (con su probabilidad) y quita el bloque. */
	/** clave de una cantina: en la nave, coordenadas de la nave (se mueve de planeta en planeta); si no, planeta y celda */
	function chestKey( x : Int, y : Int, z : Int ) : String {
		if( z >= World.SHIP_Z )
			return "s:" + Std.int(@:privateAccess world.shipLocal(x, world.shipDX)) + "," + Std.int(@:privateAccess world.shipLocal(y, world.shipDY)) + "," + (z - World.SHIP_Z);
		// cambio del port: la nave del hangar y la aparcada en la nave nodriza son la de vuelo, con sus cantinas. Antes llevaban la
		// clave del planeta con las coordenadas de alli: la cantina salia vacia y lo dejado en ella no llegaba a la nave
		var l = hangar != null ? (Hangar.inZone(x, y, z) ? Hangar.flightCell(x, y, z, Hangar.currentShip(info)) : null)
			: info.mothership == true ? Mothership.shipLocal(wrapI(x), wrapI(y), z) : null;
		if( l != null ) return "s:" + l.x + "," + l.y + "," + l.z;
		return "p" + (info.uni != null ? info.uni.planetId : 0) + ":" + wrapI(x) + "," + wrapI(y) + "," + z;
	}

	/**
	 * Abrir una cantina. Multijugador: las del planeta y las de tu nave son del servidor (NetGame; las del planeta, una persona a la
	 * vez), y en la nave nodriza las de tu nave aparcada tambien (motherChests: alli no hay NetGame). En el hangar no se abre
	 * ninguna: las de la nave tienen un solo contenido, el de a bordo (ShipChests), y alli el inventario se juega aparte
	 */
	function openContainer( x : Int, y : Int, z : Int, b : Block ) {
		var c = serverChest(x, y, z);
		if( c != null ) {
			// una de tu nave sale ya, en espera, si su contenido aun no ha llegado (NetChest.onWait): el de la partida, que es el del
			// servidor al entrar (sin entrada: vacia, como la crea el servidor)
			var guess : Protocol.BlockInventory = null;
			if( c.z >= World.SHIP_Z ) {
				guess = ShipChests.find(info.chests, ShipChests.key(c.x, c.y, c.z - World.SHIP_Z));
				if( guess == null ) guess = [for( _ in 0...ServerItems.chestSlots(b) ) null];
			}
			c.link.request(c.x, c.y, c.z, guess);
			return;
		}
		if( hangar != null ) {
			// sin tapar el aviso de una cantina llena que no se quita (mine): al soltar el laser tambien se activa
			if( hangarRefusedTime <= 0 ) {
				hangarRefused = Lang.t("hangar.chest_closed");
				hangarRefusedTime = 120;
			}
			return;
		}
		// nodriza en multijugador: una que no es de tu nave aparcada no la guardaria nadie
		if( motherChests != null ) return;
		if( onChest != null ) onChest(chestBox(x, y, z, b));
	}

	/** nave nodriza en multijugador (GalaxyApp): las cantinas de tu nave aparcada, las del servidor (alli no hay NetGame) */
	public var motherChests : NetChest;

	/**
	 * La cantina del servidor de una celda: con quien se pide (NetChest) y sus coordenadas alli. null en solo, en el hangar (no se
	 * abren) y en la nodriza fuera de tu nave aparcada
	 */
	function serverChest( x : Int, y : Int, z : Int ) : { link : NetChest, x : Int, y : Int, z : Int } {
		if( net != null ) {
			var c = net.chestCoords(x, y, z);
			return { link : net.chests, x : c.x, y : c.y, z : c.z };
		}
		if( hangar != null || motherChests == null || info.mothership != true ) return null;
		var l = Mothership.shipLocal(wrapI(x), wrapI(y), z);
		return l == null ? null : { link : motherChests, x : l.x, y : l.y, z : l.z + World.SHIP_Z };
	}

	/**
	 * Boton pulsado sobre lo que se activa (mine): una cantina del servidor se pide ya (NetChest.prefetch) y se abre al soltar
	 * (openContainer). Un clic dura mas o menos lo que la ida y vuelta al servidor: al soltar, su contenido suele estar aqui
	 */
	function aimActivable( s : Select ) {
		var c = s.b.hasProp(PContainer) ? serverChest(s.x, s.y, s.z) : null;
		if( c != null ) c.link.prefetch(c.x, c.y, c.z) else cancelChestAim();
	}

	/** la cantina pedida al pulsar no se ha abierto al soltar (se miraba a otra cosa, se rompio): el servidor la suelta */
	function cancelChestAim() {
		if( net != null ) net.chests.cancel();
		if( motherChests != null ) motherChests.cancel();
	}

	/** contenido de la cantina (se crea vacia con las casillas de BFContainer) */
	public function chestBox( x : Int, y : Int, z : Int, b : Block ) : Protocol.BlockInventory {
		if( info.chests == null ) info.chests = [];
		var k = chestKey(x, y, z);
		for( c in info.chests ) if( c.key == k ) return c.t;
		var size = 4;
		for( f in b.flags ) switch( f ) { case BFContainer(s): size = s; default: }
		var c = { key : k, t : [for( i in 0...size ) null] };
		info.chests.push(c);
		return c.t;
	}

	/** al romper una cantina, lo que tenia sale suelto (cambio del port: el original no lo resolvia) */
	function breakChest( x : Int, y : Int, z : Int ) {
		if( info.chests == null ) return;
		var k = chestKey(x, y, z);
		for( c in info.chests )
			if( c.key == k ) {
				// si esta abierta, la ventana se cierra antes de soltar lo que tiene (ya no se puede sacar nada de ella)
				if( onChestBreak != null ) onChestBreak(c.t);
				for( s in c.t ) if( s != null ) {
					var d = drops.add(x + 0.5, y + 0.5, z + 0.5, Block.all[s.k]);
					d.n = s.n;
					Snd.play("destroyBlock", 0.25); // como cada objeto que cae al romper un bloque
				}
				info.chests.remove(c);
				return;
			}
	}

	public var onChest : Protocol.BlockInventory -> Void;
	public var onChestBreak : Protocol.BlockInventory -> Void;

	// ---------------------------------------------------------------- panneaux en bois (Sign)

	/** el texto de los panneaux del mundo (SignTexts): en solo, los de SaveInfo.signs; en multijugador, los del servidor (NetGame) */
	public var signs(default, null) : SignTexts;
	/** se acaba de poner un panneau en (x, y, z): la ventana para escribir su texto (GalaxyApp.openSign) */
	public var onSign : Int -> Int -> Int -> Void;

	/** clave de un panneau en SaveInfo.signs: planeta y celda, como la de una cantina (chestKey) */
	function signKey( x : Int, y : Int, z : Int ) : String {
		return "p" + (info.uni != null ? info.uni.planetId : 0) + ":" + Sign.cellKey(wrapI(x), wrapI(y), z);
	}

	/** solo: los panneaux con texto de este planeta (los de la partida); ni en el hangar ni en la nave nodriza */
	function loadSigns() {
		if( info.signs == null || hangar != null || info.mothership == true || info.hangar == true ) return;
		var prefix = "p" + (info.uni != null ? info.uni.planetId : 0) + ":";
		for( e in info.signs ) {
			if( !StringTools.startsWith(e.key, prefix) ) continue;
			var c = e.key.substr(prefix.length).split(",");
			var x = Std.parseInt(c[0]), y = Std.parseInt(c[1]), z = Std.parseInt(c[2]);
			if( c.length != 3 || x == null || y == null || z == null || x < 0 || y < 0 || x >= world.size || y >= world.size || z < 0 || z >= World.SHIP_Z ) continue;
			signs.set(x, y, z, e.l);
		}
	}

	/** el panneau de (x, y, z) ya no esta (roto, explotado): su texto se va con el; en solo, tambien de la partida */
	function forgetSign( x : Int, y : Int, z : Int ) {
		signs.remove(x, y, z);
		if( net != null || info.signs == null ) return;
		var k = signKey(x, y, z);
		for( e in info.signs ) if( e.key == k ) {
			info.signs.remove(e);
			break;
		}
	}

	/**
	 * el texto del panneau recien puesto en (x, y, z), al cerrar su ventana (vacio: Esc). En multijugador lo guarda el servidor, que
	 * lo manda a todos, tambien a este juego (ServerSigns: una sola vez, del que lo puso; si lo rechaza, no se ve), y se le manda
	 * tambien vacio (ya no espera texto). En solo, a la partida si sigue alli
	 */
	public function setSignText( x : Int, y : Int, z : Int, lines : Array<String> ) {
		lines = Sign.clean(lines);
		x = wrapI(x);
		y = wrapI(y);
		if( net != null ) {
			net.sentSign(x, y, z, lines);
			return;
		}
		if( !Sign.isSign(world.block(x, y, z)) || Sign.isBlank(lines) ) return;
		if( info.signs == null ) info.signs = [];
		var k = signKey(x, y, z);
		for( e in info.signs ) if( e.key == k ) {
			info.signs.remove(e);
			break;
		}
		info.signs.push({ key : k, l : lines });
		signs.set(x, y, z, lines);
	}

	/** zona de sintetizador de la nave o hangar: alli se excava x4 y sin cargas (mine) y lo que se rompe se recupera siempre */
	function inCraftZone( x : Int, y : Int, z : Int ) : Bool {
		return hangar != null || (z >= World.SHIP_Z && ship.inCraft(x, y, z));
	}

	public function breakBlock( x : Int, y : Int, z : Int, b : Block, isProcess = false ) {
		shake += 0.05 * Math.random(); // temblor (Game.blockBreak)
		if( b.hasProp(PContainer) && net == null ) breakChest(x, y, z);
		if( b.sign >= 0 ) forgetSign(wrapI(x), wrapI(y), z);
		var get = b.getDrop();
		// multijugador: lo que se suelta lo crea el servidor (en el planeta, ServerItems; en la nave, ServerShip)
		if( get != null && !creative && net == null ) {
			// cambio del port: lo que suelta con probabilidad (BFDropChance: BCoal, BBlackIce, hierbas...) se recupera
			// siempre en una zona de sintetizador y en el hangar; si no, puesto alli para fabricar o rehacer la nave, se perdia al quitarlo
			var chance = inCraftZone(x, y, z) ? 100 : b.getMain().getDropChance();
			for( i in 0...get.count ) {
				if( Std.random(100) >= chance ) continue;
				drops.add(x + 0.5, y + 0.5, z + 0.5, get.b);
				// un sonido por cada objeto que cae, tambien en las roturas en cadena; si no cae nada, no suena
				Snd.play("destroyBlock", 0.25);
			}
		}
		world.setBlock(x, y, z, null);
		parts.doBreak(x, y, z, b);
		if( z >= World.SHIP_Z ) {
			ship.craft(x, y, z, null, this);
			if( net != null ) net.sentShipSet(x, y, z, b, null, 0);
		} else if( net != null ) {
			if( !isProcess ) net.sentBreak(x, y, z, b);
			process.trackSet(x, y, z, b, null);
		} else process.onSet(x, y, z, b, null);
	}

	/** bloque de una zona de sintetizador gastado en una receta: desaparece con su efecto de rotura */
	public function removeShipBlock( x : Int, y : Int, z : Int, b : Block ) {
		world.setBlock(x, y, z, null);
		parts.doBreak(x, y, z, b);
	}

	/** Game.dropCurrent: tira la pila de la casilla elegida delante del jugador. */
	/** multijugador, en la nodriza: no se tira nada (no hay servidor que lleve lo tirado: se perderia) */
	public var noThrow = false;

	function dropCurrent() {
		if( noThrow ) return;
		var index = inv.blockIndex - 1;
		var s = inv.drop(index);
		// multijugador: en el planeta lo tira el servidor (el suelto es suyo)
		// multijugador: lo tira el servidor (en el planeta o en la nave)
		if( s != null && net != null ) net.sentThrow(index + 1, s.n);
		else if( s != null ) throwStack(Block.all[s.k], s.n);
	}

	/** tira n bloques b delante del jugador, como R (dropCurrent; tambien la pantalla de inventario): un solo suelto con todos,
	    que se recoge entero. En creativo no cae nada: tirar solo vacia la casilla */
	public function throwStack( b : Block, n : Int ) {
		if( creative || n <= 0 ) return;
		var d = drops.add(px + Math.cos(yaw), py + Math.sin(yaw), pz + 1.2, b);
		d.n = n;
		d.vx = Math.cos(yaw) * 0.3;
		d.vy = Math.sin(yaw) * 0.3;
		d.active = false;
	}

	/** creativo: L3 o clic central copian el bloque apuntado a la casilla elegida (anadido del port) */
	function copyTarget() {
		if( !creative ) return;
		var s = pick(null);
		// un tableau se copia como el de la paleta (el primero de sus 4 bloques), que se cuelga de la pared que se apunte
		if( s != null && s.b != null ) setSlot(s.b.wall > 0 || s.b.stair > 0 ? s.b.getMain() : s.b);
	}

	/** Paleta creativa: pone el bloque en la casilla elegida (o en la primera libre si esta el excavador). */
	public function setSlot( b : Block ) {
		var idx = inv.blockIndex - 1;
		if( idx < 0 ) {
			idx = 0;
			for( i in 0...inv.inv.t.length )
				if( inv.inv.t[i] == null ) {
					idx = i;
					break;
				}
			inv.blockIndex = idx + 1;
		}
		inv.inv.t[idx] = { k : b.index, n : inv.maxBlock(b) };
		// multijugador: la paleta la aplica el servidor (que mira que este en creativo); en el hangar y la nodriza tambien
		if( net != null ) net.sentCreative(idx + 1, b, inv.maxBlock(b));
		else if( serverMode && onCreativeSlot != null ) onCreativeSlot(idx + 1, b, inv.maxBlock(b));
		inv.display();
	}

	/** rueda del raton: da la vuelta en los extremos si la opcion Rueda del raton en bucle (Settings.wheelWrap) esta activada */
	public function scrollInventory( delta : Int ) {
		inv.scroll(delta, Settings.wheelWrap);
	}

	// ---------------------------------------------------------------- camara

	/** robots de la nave nodriza (Robot.hx) */
	var robots : Array<Robot> = [];

	/** el robot comerciante mas cercano al jugador (null si no hay) */
	public function merchantRobot() : Robot {
		var best : Robot = null, bd = 1e9;
		for( r in robots )
			if( r.isMerchant() ) {
				var h = r.headPos(), dx = h.x - px, dy = h.y - py, d = dx * dx + dy * dy;
				if( d < bd ) {
					bd = d;
					best = r;
				}
			}
		return best;
	}

	/** color y opacidad del velo de pantalla dentro de un liquido (Game.getEffects: fades), null fuera */
	public var liquidFade(default, null) : { a : Float, col : Int } = null;
	var liquidTime = 0.;

	/** Game.getEffects + Hero.inWaterBlock del original: el bloque en los ojos, si es liquido con BFColor(c, alpha), tine la pantalla y la niebla */
	function updateLiquidView( ez : Float ) {
		liquidTime += 1 / 60;
		liquidFade = null;
		var b = world.block(Math.floor(px), Math.floor(py), Std.int(ez));
		if( b != null && b.hasFlag(BFLiquid) )
			for( f in b.flags )
				switch( f ) {
				case BFColor(c, alpha):
					if( alpha == null ) alpha = 0.65;
					// el original suma ruido de Perlin a la densidad; aqui una oscilacion suave equivalente
					var power = 60 * alpha + Math.sin(liquidTime * 0.7 + px * 0.3) * 10;
					world.sky.setLiquid(c, power);
					var a = alpha + Math.sin(Math.PI * 2 * (liquidTime % 2.5) / 2.5) * 0.08;
					if( a > 0.999 ) a = 0.999;
					if( a < 0.3 ) a = 0.3;
					liquidFade = { a : a, col : c };
					return;
				default:
				}
		world.sky.setLiquid(null, 0);
	}

	public function updateCamera() {
		// cambio del port: la nave, en la copia del planeta mas cercana al jugador (antes de que la camara de pilotar mire a su centro)
		if( ship != null ) ship.updateWrap(px, py);
		if( piloting ) {
			pilotCamera();
			return;
		}
		var cp = Math.cos(pitch);
		var c = s3d.camera;
		var ez = pz + viewZ + Math.sin(walkBobbing) * 0.05;
		// en el agua la vista sube y baja con las olas (Game.hx, planet.animWater)
		var wv = world.wave;
		if( wv != null && (onWater() || inWater()) )
			ez -= Math.sin(px * wv.width + wv.time) * Math.cos(py * wv.width + wv.time) * wv.amp;
		// cambio del port: la camara no entra en el bloque de encima. Las olas (+-0.15) y el balanceo (+-0.05) la suben por encima de
		// los ojos y la cabeza solo guarda 0.13 hasta el techo: con la cabeza contra un bloque (al subir por una cascada con el jetpack
		// hasta su fuente, p. ej.) el plano cercano (0.1) lo cortaba y se veia a traves, como en el original
		var lowered = 0.;
		while( lowered < 0.3 && headCollide(ez + CAMERA_GAP) ) {
			ez -= 0.01;
			lowered += 0.01;
		}
		// con los ojos en el agua el campo de vision se cierra al momento (Game.hx: hero.inWater(true), fov * 0.8)
		c.fovY = inWater(null, true) ? Settings.fov * 0.8 : Settings.fov;
		c.zNear = 0.1;
		c.zFar = 1500;
		// temblor (Game.update: pz + random * 0.4 * shake); en pausa y en los menus se queda como estaba
		c.pos.set(px, py, ez + shakeZ);
		c.target.set(px + Math.cos(yaw) * cp, py + Math.sin(yaw) * cp, ez + shakeZ + Math.sin(pitch));
		c.up.set(0, 0, 1);
		world.sky.follow(px, py, ez);
		world.sky.update(1 / 60);
		updateLiquidView(ez);
		for( r in robots ) r.update(1 / 60, px, py, pz);
		world.updateWrap(px, py);
		// la mano va pegada a la camara de este fotograma (antes usaba la del anterior y temblaba al andar)
		hand.update(handBlock(), c, bobX, bobY);
		signs.update(c.pos.x, c.pos.y, c.pos.z);
	}

	/** camara de pilotar (anadido del port): fuera de la nave, detras y arriba, mirando a su centro; el raton la gira.
	    El planeta es redondo (Sky.FogShader: cada vertice baja con el cuadrado de su distancia a la camara): se apunta a donde
	    se dibuja la nave, no a donde esta */
	function pilotCamera() {
		var c = s3d.camera;
		var m = ship.center();
		var dist = PILOT_CAM_DIST, up = PILOT_CAM_UP;
		c.fovY = Settings.fov;
		c.zNear = 0.1;
		c.zFar = 1500;
		c.pos.set(m.x - Math.cos(yaw) * dist, m.y - Math.sin(yaw) * dist, m.z + up);
		c.target.set(m.x, m.y, m.z - dist * dist * World.curve(world.size));
		c.up.set(0, 0, 1);
		world.sky.follow(c.pos.x, c.pos.y, c.pos.z);
		world.sky.update(1 / 60);
		world.sky.setLiquid(null, 0);
		for( r in robots ) r.update(1 / 60, px, py, pz);
		world.updateWrap(px, py);
		hand.update(null, c, 0, 0);
		signs.update(c.pos.x, c.pos.y, c.pos.z);
	}
}
