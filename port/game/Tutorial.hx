import Common;
import SaveData.SaveInfo;

typedef TutoTarget = { x : Int, y : Int, z : Int };

/**
 * Tutorial de la partida de aventura (anadido del port). La nave tiene el casco agujereado (TutoSetup.HOLES):
 * SPACE    aterrizar de urgencia en el planeta 0 (los demas planetas y la salida del sistema estan cerrados: Space)
 * EXIT     bajar al planeta por el teletransportador
 * HULL     explicacion: hace falta bauxita y, para minarla, cargas
 * CITRONOX 3 citronox viejos (cargas amarillas)   ETHERIUM 2 fragmentos de etherium (cargas azules)
 * BAUXITE  minar 2 bauxitas                        RETURN   volver a la nave por el rayo
 * ALU      bauxita -> aluminio en el sintetizador  PLATES   aluminio -> blindaje
 * DATABASE ordenador de a bordo, Base de datos ESCorp (Kubindex: lo que ya has localizado y recuperado)
 * CONTRACTS ordenador de a bordo, Contactar con la ESCorp, Contratos ESCorp: basta con abrirlos (encargos de la ESCorp, y el
 *          contrato especial)
 * COMPUTER ordenador de a bordo, Modificar la nave HANGAR   tapar los agujeros (solo ahi y solo blindaje)
 * LEAVE    salir del hangar con la nave estanca    DONE     la ESCorp envia cargas y creditos, el planeta pasa a ser el
 *                                                           principal (Licenses) y se acaba
 * Mientras dura no se despega (GalaxyApp.buildComputer). El paso se guarda en SaveInfo.tuto. DATABASE y CONTRACTS van entre
 * PLATES y COMPUTER pero llevan los numeros siguientes a DONE: las partidas guardadas con el tutorial a medias conservan su paso.
 */
class Tutorial {

	public static inline var SPACE = 0;
	public static inline var EXIT = 1;
	public static inline var HULL = 2;
	public static inline var CITRONOX = 3;
	public static inline var ETHERIUM = 4;
	public static inline var BAUXITE = 5;
	public static inline var RETURN = 6;
	public static inline var ALU = 7;
	public static inline var PLATES = 8;
	public static inline var COMPUTER = 9;
	public static inline var HANGAR = 10;
	public static inline var LEAVE = 11;
	public static inline var DONE = 12;
	public static inline var DATABASE = 13;
	/** el ultimo paso: su numero es el tope que acepta el servidor (TutoSetup.STEP_MAX). Un paso nuevo se numera despues: este vuelve a su 14 (las partidas lo guardan) y sube el tope */
	public static inline var CONTRACTS = TutoSetup.STEP_MAX;

	static inline var NEED_CITRONOX = 3;
	static inline var NEED_ETHERIUM = 2;
	/**
	 * segundos de la explicacion de HULL y de la felicitacion final; despues, la del planeta principal (Licenses). Las dos
	 * ultimas solo en el planeta: se quitan al despegar (takeoff)
	 */
	static inline var HULL_TIME = 9.;
	static inline var DONE_TIME = 12.;
	static inline var MAIN_TIME = 10.;

	var hullTime = 0.;
	var doneTime = 0.;
	/** al acabar (GalaxyApp guarda la partida) */
	public var onDone : Void -> Void;

	public function new() {}

	public static inline function active( info : SaveInfo ) return info != null && info.tuto != null;

	static inline function holes() return TutoSetup.HOLES.length;

	public function update( dt : Float, g : GameView ) {
		if( doneTime > 0 ) doneTime -= dt;
		var t = g.info.tuto;
		if( t == null || g.info.mothership == true ) return;
		if( g.hangar != null ) {
			// sin pasar por la base de datos ni por los contratos tambien vale: esos pasos solo los presentan
			if( t.step == COMPUTER || t.step == DATABASE || t.step == CONTRACTS ) t.step = HANGAR;
			if( t.step == HANGAR && holesFilled(g) && g.hangarValid ) t.step = LEAVE;
			else if( t.step == LEAVE && !holesFilled(g) ) t.step = HANGAR;
			return;
		}
		if( t.spots == null && g.ship != null ) TutoSeed.seedPlanet(g);
		// posado en el planeta: el paso no espera a sus bloques. En multijugador los pone el servidor (SPatch "tuto") y pueden
		// llegar antes que la primera imagen en el planeta (servidor de Eternaltwin): el tutorial se quedaba en "baja"
		if( t.step == SPACE && g.ship != null ) t.step = EXIT;
		switch( t.step ) {
		case EXIT: if( g.pz < World.SHIP_Z ) { t.step = HULL; hullTime = 0; }
		case HULL: if( (hullTime += dt) > HULL_TIME ) t.step = CITRONOX;
		case CITRONOX: if( broken(g, BYellowCrystalLight) >= NEED_CITRONOX ) t.step = ETHERIUM;
		case ETHERIUM: if( broken(g, BBlueCrystalLight) >= NEED_ETHERIUM ) t.step = BAUXITE;
		case BAUXITE: if( count(g, [BMinAluminium, BAluminium, BShipHull]) >= holes() ) t.step = RETURN;
		case RETURN: if( g.pz >= World.SHIP_Z ) t.step = ALU;
		case ALU: if( count(g, [BAluminium, BShipHull]) >= holes() ) t.step = PLATES;
		case PLATES: if( count(g, [BShipHull]) >= holes() ) t.step = DATABASE;
		// guardada en el hangar: se vuelve a la nave sin el
		case HANGAR, LEAVE: t.step = COMPUTER;
		case DONE: finish(g);
		default:
		}
	}

	function finish( g : GameView ) {
		// multijugador: el envio lo da el servidor (ServerEcon, EEndTutorial); aqui se hace igual en la copia para verlo ya
		if( g.net != null ) g.net.sentEcon(EEndTutorial, "", 0);
		g.inv.addCharge(CBlue, TutoSetup.GIFT);
		g.inv.addCharge(CYellow, TutoSetup.GIFT);
		g.info.credits = (g.info.credits == null ? 0 : g.info.credits) + Market.START_CREDITS;
		g.info.tuto = null;
		// el planeta del tutorial, el primero que se explora, pasa a ser el principal (anadido del port)
		Licenses.tutorialDone(g.info);
		doneTime = DONE_TIME + MAIN_TIME;
		if( onDone != null ) onDone();
	}

	/**
	 * al despegar: fuera la felicitacion y el mensaje del planeta principal. El tiempo solo corre jugando (update), asi que la
	 * felicitacion se quedaba en el mapa y el mensaje del planeta principal ("aqui") salia despues, al aterrizar en otro
	 */
	public function takeoff() doneTime = 0;

	/**
	 * Mientras dura, el sintetizador solo fabrica lo que el tutorial pide: aluminio (de la bauxita, ALU) y blindaje (del aluminio,
	 * PLATES). Si no, el aluminio se podia gastar en otra receta (tubos, malla, dalle blindados...) y el tutorial se quedaba sin
	 * salida: no hay mas bauxita que la que pone.
	 */
	public static function craftAllowed( info : SaveInfo, r : CraftRule ) : Bool return TutoSetup.craftAllowed(info, r);

	/**
	 * Mientras dura, en la zona del sintetizador solo se ponen los ingredientes de lo que fabrica (craftAllowed): la bauxita (ALU)
	 * y el aluminio (PLATES). Con otro bloque no se fabricaba nada y el jugador no sabia que hacer. Devuelve el aviso (GameView.place
	 * lo pone en rojo), o null si se puede.
	 */
	public static function synthRule( info : SaveInfo, b : Block ) : String {
		if( !active(info) ) return null;
		for( r in Data.CRAFT )
			if( craftAllowed(info, r) )
				for( s in r.schema )
					switch( s ) {
					case CSSingle(k), CSBase(k, _), CSLine(k, _): if( k == b.k ) return null;
					}
		return TutoText.get("synthonly");
	}

	/**
	 * La Base de datos ESCorp se abre desde su paso (DATABASE, tras fabricar el blindaje) hasta el final: COMPUTER y los numeros
	 * de despues (HANGAR, LEAVE, DONE y DATABASE) son todos posteriores a PLATES. Antes, el boton sale desactivado.
	 */
	public static function databaseAllowed( info : SaveInfo ) return !active(info) || info.tuto.step >= COMPUTER;

	/** se abre la Base de datos ESCorp: el paso DATABASE esta hecho, toca CONTRACTS */
	public static function databaseOpened( info : SaveInfo ) if( active(info) && info.tuto.step == DATABASE ) info.tuto.step = CONTRACTS;

	/**
	 * Los Contratos ESCorp, y el boton Contactar con la ESCorp que lleva a ellos, se abren desde su paso (CONTRACTS, tras la Base
	 * de datos ESCorp) hasta el final: COMPUTER y los numeros de despues menos DATABASE. Antes, los botones salen desactivados.
	 * No hace falta cumplir ninguno: el paso solo los presenta.
	 */
	public static function contractsAllowed( info : SaveInfo ) return !active(info) || (info.tuto.step >= COMPUTER && info.tuto.step != DATABASE);

	/** se abren los Contratos ESCorp: el paso CONTRACTS esta hecho (abrir solo Contactar con la ESCorp no basta) */
	public static function contractsOpened( info : SaveInfo ) if( active(info) && info.tuto.step == CONTRACTS ) info.tuto.step = COMPUTER;

	/** las Mejoras ESCorp (EscorpUpgrades.open) no se abren durante el tutorial: el boton se ve, desactivado */
	public static function upgradesAllowed( info : SaveInfo ) return !active(info);

	/** al salir del hangar con la nave guardada (valida y cambiada): se acaba en la siguiente actualizacion */
	public static function repaired( info : SaveInfo ) if( active(info) ) info.tuto.step = DONE;

	/** al salir del hangar sin guardar: hay que volver a entrar */
	public static function leftHangar( info : SaveInfo ) {
		if( active(info) && (info.tuto.step == HANGAR || info.tuto.step == LEAVE) ) info.tuto.step = COMPUTER;
	}

	/** reglas del hangar durante el tutorial (GameView.hangarRule): no se rompe nada y solo se pone blindaje en los agujeros */
	public static function hangarRule( info : SaveInfo ) : Bool -> Int -> Int -> Int -> Block -> String {
		if( !active(info) ) return null;
		var cells = TutoSeed.hangarCells();
		return function( place : Bool, x : Int, y : Int, z : Int, b : Block ) : String {
			if( !place ) return TutoText.get("nobreak");
			for( c in cells )
				if( c.x == x && c.y == y && c.z == z ) return b.k == BShipHull ? null : TutoText.get("onlyhull");
			return TutoText.get("onlyholes");
		};
	}

	// ---------------------------------------------------------------- texto y objetivos

	/** texto del objetivo (null = nada que mostrar); g es null en el espacio */
	public function text( info : SaveInfo, g : GameView ) : String {
		if( !active(info) ) return doneTime > MAIN_TIME ? TutoText.get("done") : doneTime > 0 ? TutoText.get("main") : null;
		var s = info.tuto.step;
		if( g == null ) return TutoText.get("space");
		if( g.hangar != null ) return s == HANGAR ? TutoText.get("hangar", filled(g), holes()) : TutoText.get(s == LEAVE ? "leave" : "hangarearly");
		return switch( s ) {
			case EXIT, SPACE: TutoText.get("exit");
			case HULL: TutoText.get("hull");
			case CITRONOX: TutoText.get("citronox", broken(g, BYellowCrystalLight), NEED_CITRONOX);
			case ETHERIUM: TutoText.get("etherium", broken(g, BBlueCrystalLight), NEED_ETHERIUM);
			case BAUXITE: TutoText.get("bauxite", count(g, [BMinAluminium, BAluminium, BShipHull]), holes());
			case RETURN: TutoText.get("return");
			case ALU: TutoText.get(g.pz < World.SHIP_Z ? "return" : "alu", count(g, [BAluminium, BShipHull]), holes());
			case PLATES: TutoText.get(g.pz < World.SHIP_Z ? "return" : "plates", count(g, [BShipHull]), holes());
			case DATABASE: TutoText.get(g.pz < World.SHIP_Z ? "return" : "database");
			case CONTRACTS: TutoText.get(g.pz < World.SHIP_Z ? "return" : "contracts");
			default: TutoText.get(g.pz < World.SHIP_Z ? "return" : "computer");
		}
	}

	/** celdas marcadas con el aura (la flecha apunta a la primera) */
	public function targets( g : GameView ) return TutoTargets.of(g);

	// ---------------------------------------------------------------- recuentos

	function filled( g : GameView ) return [for( c in TutoSeed.hangarCells() ) if( TutoTargets.isHull(g.world.block(c.x, c.y, c.z)) ) c].length;

	function holesFilled( g : GameView ) return filled(g) >= holes();

	/** bloques de ese tipo puestos por el tutorial que ya no estan (recogidos) */
	static function broken( g : GameView, k : BlockKind ) : Int {
		var n = 0;
		for( s in TutoTargets.spots(g, k) ) {
			var b = g.world.block(s.x, s.y, s.z);
			if( b == null || b.k != k ) n++;
		}
		return n;
	}

	static function count( g : GameView, ks : Array<BlockKind> ) : Int {
		var n = 0;
		for( s in g.inv.inv.t )
			if( s != null )
				for( k in ks )
					if( s.k == Type.enumIndex(k) ) n += s.n;
		return n;
	}
}
