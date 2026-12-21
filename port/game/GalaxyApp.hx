import Ui;
import EscorpUpgrades;
import MultiServers;
import ChatBox;
import Msg;
import SaveData.SaveInfo;

enum State {
	Boot;
	Menu;
	Loading;
	Playing;
	Paused;
	Exploring;
}

/**
 * Fila de la lista de partidas guardadas: miniatura, nombre y datos. Con el foco muestra sus acciones (jugar, modificar, borrar):
 * izquierda/derecha eligen una e Intro (o A) la hace; un clic en un boton hace lo suyo y uno en el resto de la fila juega.
 */
class SaveRow extends Widget {
	public static var ACTIONS = ["play", "edit", "delete"];
	public static inline var W = 1000;
	static inline var BW = 132;
	static inline var BH = 36;
	public var info(default, null) : SaveInfo;
	/** accion elegida (indice de ACTIONS); vuelve a Jugar cuando la fila pierde el foco */
	public var action(default, set) = 0;
	public var onAction : Int -> Void;
	var acts : h2d.Object;
	var actBg : Array<h2d.Graphics>;
	var actText : Array<h2d.Text>;

	public function new( parent : h2d.Object, info : SaveInfo ) {
		super(parent, W, 104);
		this.info = info;
		label.visible = false;
		var tb = SaveData.thumb(info.id);
		var thumb : h2d.Tile = null;
		if( tb != null ) {
			try thumb = hxd.res.Any.fromBytes("t.png", tb).toTile() catch( e : Dynamic ) {}
		}
		if( thumb != null ) {
			var bm = new h2d.Bitmap(thumb, this);
			bm.x = 8;
			bm.y = 7;
			bm.scaleX = 160 / thumb.width;
			bm.scaleY = 90 / thumb.height;
		} else {
			var ph = new h2d.Graphics(this);
			Theme.rect(ph, 8, 7, 160, 90, 0xFFFFFF, 0.07);
		}
		if( info.unreadable != null ) {
			// anadido del port: una partida que no se puede leer (SaveData.list) sale igual, para poder borrarla
			Theme.text(this, Lang.t("save.unreadable"), 2.4, Theme.DANGER, 190, 10);
			Theme.text(this, info.id + ": " + (info.unreadable.length > 70 ? info.unreadable.substr(0, 67) + "..." : info.unreadable), 1.5, Theme.DIM, 190, 48);
			acts = new h2d.Object(this);
			return;
		}
		Theme.text(this, info.name, 2.4, Theme.TEXT, 190, 10);
		var size = Comets.isComet(info.biome) ? Comets.SIZE : 128 * info.sizeChunks;
		var where = info.inSpace == true || (info.uni != null && info.uni.space == true) ? Lang.t("save.space") : Lang.t("biome." + info.biome) + "  ·  " + size + "x" + size;
		Theme.text(this, where + "  ·  " + Lang.t("seed") + " " + info.seed + (info.creative == true ? "  ·  " + Lang.t(info.survival == true ? "mode.creative.survival" : "mode.creative") : "")
			// multijugador: la partida tiene servidor (se juega con el)
			+ (GalaxyApp.hasServer(info) ? "  ·  " + Lang.t("mp.title") : ""), 1.7, Theme.CYAN, 190, 48);
		Theme.text(this, Lang.t("played") + " " + Lang.duration(info.playSeconds) + "   " + Lang.t("saved") + " " + Lang.date(info.saved), 1.5, Theme.DIM, 190, 74);
		var ver = versions(info);
		if( ver != null ) {
			var t = Theme.text(this, ver, 1.5, Theme.DIM, 0, 74);
			t.x = Std.int(w - 14 - t.textWidth * t.scaleX);
		}
		// anadido del port: generada con un generador anterior (SaveData.isOldGeneration), encima de las versiones
		if( info.oldGeneration == true ) {
			var t = Theme.text(this, Lang.t("save.old"), 1.5, Theme.ACCENT, 0, 52);
			t.x = Std.int(w - 14 - t.textWidth * t.scaleX);
		}
		// botones de las acciones, arriba a la derecha (el nombre tiene 24 letras como mucho y no llega a ellos)
		acts = new h2d.Object(this);
		actBg = [];
		actText = [];
		var x0 = w - 14 - ACTIONS.length * (BW + 8) + 8;
		for( i in 0...ACTIONS.length ) {
			var b = new h2d.Object(acts);
			b.x = x0 + i * (BW + 8);
			b.y = 10;
			actBg.push(new h2d.Graphics(b));
			var t = Theme.text(b, Lang.t(ACTIONS[i]), 1.8, Theme.TEXT);
			Theme.center(t, BW, BH);
			actText.push(t);
			var it = new h2d.Interactive(BW, BH, b);
			it.onOver = function(_) if( enabled ) {
				if( onHover != null ) onHover(this);
				action = i;
			};
			it.onClick = function(_) if( enabled ) {
				if( onPress != null ) onPress(this);
				action = i;
				activate();
			};
		}
		acts.visible = false;
		onLeft = function() if( action > 0 ) action--;
		onRight = function() if( action < ACTIONS.length - 1 ) action++;
		onActivate = function() if( onAction != null ) onAction(action);
		inter.onClick = function(_) if( enabled ) {
			if( onPress != null ) onPress(this);
			action = 0;
			activate();
		};
		drawActions();
	}

	/** versiones del juego de la partida (anadido del port), abajo a la derecha de la fila: la que la creo y la que la guardo por
	    ultima vez ("?" si se creo antes de que se apuntaran); null en una partida de antes que aun no se ha vuelto a guardar */
	public static function versions( info : SaveInfo ) : String {
		if( info.savedWith == null ) return null;
		if( info.createdWith == info.savedWith ) return Lang.t("save.version").split("%v%").join(info.savedWith);
		var from = info.createdWith != null ? info.createdWith : "?";
		return Lang.t("save.versions").split("%c%").join(from).split("%v%").join(info.savedWith);
	}

	function set_action( v : Int ) {
		action = v;
		drawActions();
		return v;
	}

	override function set_focused( v : Bool ) {
		if( !v ) action = 0;
		super.set_focused(v);
		if( acts != null ) acts.visible = v;
		return v;
	}

	function drawActions() {
		if( actBg == null ) return;
		for( i in 0...actBg.length ) {
			var g = actBg[i], on = i == action;
			g.clear();
			if( on ) Theme.rect(g, 0, 0, BW, BH, ACTIONS[i] == "delete" ? Theme.DANGER : Theme.ACCENT, 0.9);
			else Theme.rect(g, 0, 0, BW, BH, 0xFFFFFF, 0.08);
			actText[i].textColor = on ? Theme.BG : Theme.TEXT;
		}
	}
}

/**
 * Pantalla de partidas guardadas: se ven VISIBLE filas y la lista se desplaza con la rueda, las flechas, el mando y Re Pag / Av Pag.
 * El foco siempre queda en una fila a la vista.
 */
class LoadScreen extends Screen {
	public var rows = new Array<SaveRow>();
	public var top = 0;
	public static inline var VISIBLE = 4;
	public static inline var STEP = 112;
	public var listX = 130.;
	public var listY = 140.;
	var bar : ScrollBar;

	override function setFocus( i : Int ) {
		super.setFocus(i);
		if( i >= 0 && i < rows.length ) {
			if( i < top ) top = i;
			if( i >= top + VISIBLE ) top = i - VISIBLE + 1;
			layout();
		}
	}

	/** rueda del raton: desplaza la lista una fila; si la fila con el foco sale de la vista, el foco pasa a la mas cercana */
	public function scroll( d : Int ) scrollTo(top + d);

	/** la fila de arriba (la rueda, la barra); si la fila con el foco sale de la vista, el foco pasa a la mas cercana */
	public function scrollTo( t : Int ) {
		var max = rows.length - VISIBLE;
		if( t > max ) t = max;
		if( t < 0 ) t = 0;
		if( t == top ) return;
		top = t;
		if( focus < rows.length ) {
			if( focus < top ) setFocus(top);
			else if( focus >= top + VISIBLE ) setFocus(top + VISIBLE - 1);
		}
		layout();
	}

	override function update( dt : Float, pad : hxd.Pad ) {
		// Re Pag / Av Pag: una pagina de filas (con el foco en Volver no hacen nada)
		var K = hxd.Key;
		var page = K.isPressed(K.PGDOWN) ? 1 : K.isPressed(K.PGUP) ? -1 : 0;
		if( active && page != 0 && focus < rows.length ) {
			var i = focus + page * VISIBLE;
			setFocus(i < 0 ? 0 : i >= rows.length ? rows.length - 1 : i);
		}
		super.update(dt, pad);
	}

	public function layout() {
		for( i in 0...rows.length ) {
			var r = rows[i];
			r.visible = i >= top && i < top + VISIBLE;
			r.x = listX;
			r.y = listY + (i - top) * STEP;
		}
		// barra de desplazamiento a la derecha de las filas, solo si no caben todas
		if( bar == null ) {
			bar = new ScrollBar(this, VISIBLE * STEP - 8);
			bar.onScroll = function( p ) scrollTo(Math.round(p));
		}
		bar.setPosition(listX + SaveRow.W + 12, listY);
		bar.set(rows.length, VISIBLE, top);
	}
}

class GalaxyApp extends hxd.App {

	static inline var W = Theme.W;
	static inline var H = Theme.H;
	static inline var TITLE = "Galaxy 55 (offline)";
	/**
	 * version del juego: la del menu principal y la que se apunta en las partidas guardadas (SaveData). Se cambia en cada release,
	 * en GameVersion (port/core: el servidor multijugador solo deja entrar a la misma version)
	 */
	public static inline var VERSION = GameVersion.VERSION;
	/** el juego corre en pruebas (--script o --shot): no se mueve el cursor del sistema (centerMouse) */
	static var TEST_RUN = Lambda.exists(Sys.args(), a -> StringTools.startsWith(a, "--shot=") || StringTools.startsWith(a, "--script="));
	static var FIXED_DT = { var v = 0.; for( a in Sys.args() ) if( StringTools.startsWith(a, "--fixeddt=") ) v = Std.parseFloat(a.substr(10)); v; };
	/** color de fx.Load */
	static inline var LOAD_COLOR = 0xC93814;
	static var BIOMES = ["BIAutumn", "BIMoon", "BIMars", "BIWinterPeaks", "BIAcidForest"];

	var state : State = Boot;
	var atlas : h3d.mat.Texture;
	var bgWorlds = new Array<World>();
	var bgQueue = new Array<String>();
	var bgBuilding : World;
	var bgIndex = 0;
	var bgTimer = 0.;
	var bgFade = 0;
	var bgFadeT = 0.;
	var bgCamZ = -1.;
	var bgPhase = 0.;
	var bgAlt = new Array<Float>();
	var bgCx = 64.;
	var bgCy = 64.;
	var bgR = 38.;
	var snow : Snow;
	/** Dev: la zona de nieve de la ultima imagen (Snow.area; null = ninguna) */
	public var snowZone(get, never) : { x : Float, y : Float, z : Float, r : Float };
	function get_snowZone() return snow.visible ? snow.area : null;
	var loadWorld : World;
	var loadInfo : SaveInfo;
	var game : GameView;
	/** partida multijugador en curso (anadido del port): su servidor si hospeda y su cliente; null en solo */
	public var mp : MultiSession;
	/** multijugador: partida que espera los datos del planeta pedido al servidor (landOnPlanet) */
	var pendingLand : SaveInfo;
	/** Rejoindre: el sitio a pie junto al jugador (SJoinSpot), que llega antes del terreno (SPlanetData) */
	var joinSpot : { x : Float, y : Float, z : Float, yaw : Float };
	/** multijugador: la clave en el servidor del planeta donde se juega (SPlanetData: galaxia:planeta), para /seed */
	var mpPlanetKey = "";
	/** multijugador: de vuelta en el planeta de otro jugador (SRecord: foreignAt), su galaxia y su numero hasta saber su id en el mapa */
	var mpForeignAt : { info : SaveInfo, pub : String, pid : Int };
	var pad : hxd.Pad;

	var ui : h2d.Object;
	var dim : h2d.Bitmap;
	/** velo del color del liquido con la camara dentro (fades del original) */
	var liquidVeil : h2d.Bitmap;
	/** nombre del bloque al que apuntas (con la mano vacia) */
	var targetName : h2d.Text;
	var screens = new Map<String, Screen>();
	var current : Screen;
	var currentName = "";
	var overlayDecor : h2d.Object;
	/** menu principal y su texto de version: se pegan a los bordes de la ventana en cada fotograma (anchorToWindow) */
	var mainScreen : Screen;
	var versionText : h2d.Text;
	var bar : h2d.Graphics;
	var barText : h2d.Text;
	/** barra de la carga de un planeta (fx.Load del original) y la posicion de su trozo (progress, de 0 a 1) */
	var loadAnim : h2d.Graphics;
	var loadAnimPos = 0.;
	var hud : h2d.Text;
	/** cuenta atras en una cometa (Comets, añadido del port) */
	var cometHud : h2d.Text;
	/** modo en curso de una partida creativa (creativo o supervivencia, anadido del port) */
	var modeHud : h2d.Text;
	/** multijugador: invisible para los demas (administrador en creativo, MultiSession.hidden), bajo el modo */
	var hiddenHud : h2d.Text;
	/** el boton Devenir invisible / Redevenir visible de la paleta abierta (openPalette), y lo ultimo avisado (SHidden) */
	var hideBtn : Button;
	var hiddenToast = false;
	/** F: coordenadas y fps (Game.showFPS del original): ocultos al empezar y sin guardar en settings.json, como en el original */
	var showFps = false;
	var msgText : h2d.Text;
	var jetGlow : h2d.Bitmap;
	var jetBar : h2d.Graphics;
	/** barras de vida y de oxigeno (Interface.lifeMC, oxygenMC): solo se ven si no estan llenas */
	var lifeBar : h2d.Graphics;
	var oxyBar : h2d.Graphics;
	/** icono de estado "power" del turbo minero (Interface.statusMC) */
	var statusIcon : h2d.Bitmap;
	var statusTime = 0.;
	/** fundido de color de los golpes, la curacion y la muerte (Game.fadeFX) */
	var hurtRect : h2d.Bitmap;
	var invBar : InvBar;
	var cross : h2d.Graphics;
	var dot : h2d.Graphics;
	var fadeRect : h2d.Bitmap;
	/** temblor del HUD de este fotograma (Interface.updateShake: ui.y), en unidades de s2d: mueve el inventario, la mira,
	    las barras y el mensaje, no el casco ni el brillo del jetpack (el original los dibuja en la escena 3D) */
	var hudShake = 0.;

	// casco (Game.hudOn, render.hud[H_HELMET]): posicion en pixeles de la imagen de 1024x1024
	var helmet : h2d.Bitmap;
	var helmetOn = true;
	var helmetX = -20.;
	var helmetY = -190.;
	var helmetSeq = new Array<{ wait : Bool, to : Float, dur : Float, easeIn : Bool }>();
	var helmetT = 0.;
	var helmetFrom = 0.;
	var helmetOnDone : Void -> Void;
	/** donde va la ultima linea del aviso si alli no tapa nada (showToast), y cuanto falta para volver a mirarlo (placeToast) */
	var toastBase = 640.;
	var toastCheck = 0.;
	var toast : h2d.Text;
	var toastTime = 0.;
	/** la imagen (hxd.Timer.frameCount) del ultimo showToast: el aviso de una muerte junta el del equipo, del mismo momento */
	var toastFrame = -1;
	/** avisos de la Base de datos ESCorp (arriba a la derecha) */
	public var kubNotify : KubNotify;
	/** multijugador: los regalos recibidos, arriba a la derecha (debajo de los de kubNotify) y en violeta (giftNews) */
	public var giftNotify : KubNotify;
	var orbit = 0.;
	var autosaveTimer = 0.;
	var frames = 0;
	var captured = false;
	#if web
	/** navegador: segundos esperando a que se suelte Echap para capturar el raton (captureMouse); -1 = nada en espera */
	var lockAfterEsc = -1.;
	/** web: el puntero se perdio en el plein ecran (hora); se decide a los 0,3 s si fue la salida del plein ecran o no (update) */
	var lockLostAt = 0.;
	var escapeOwnedLast = false;
	/** "Clic para jugar": el juego quiere el raton y el navegador no se lo ha dado (lockMissing: desde hace cuanto) */
	var lockHint : h2d.Text;
	var lockMissing = 0.;
	/** hora (haxe.Timer.stamp) en que el navegador ha dado el raton (pointerlockchange) y si aun no ha llegado su primer
	    movimiento: ver lookOk */
	var lockedAt = -1.;
	#end

	// pruebas automaticas (captura de pantalla)
	var shotPath : String = null;
	var dev : Dev;
	var shotSeed = 1234;
	var shotLoad : String;
	var shotScreen = "main";
	var shotFrames = 30;
	var demoSaves = false;
	var shotBiome : String = null;
	/** --size=N (anadido del port): tamano en trozos de la partida de prueba (1, 2 o 3) */
	var shotSize = 1;
	/**
	 * --genversion=N y --events=E1,E2 (o none) (anadido del port): la version del generador y los eventos del calendario de la
	 * partida de prueba (por defecto la version de ahora y los eventos de hoy); con --seed, --bgbiome y --size, un planeta del
	 * servidor tal como lo da /seed
	 */
	var shotGenVersion : Null<Int>;
	var shotEvents : Array<String>;
	var shotCont = false;
	var shotN = 20;
	var shotSlot = 2;
	var shotAt : Array<Float> = null; // --at=x,y,yaw[,pitch,z]: coloca al jugador para la captura

	// formulario de nueva partida
	var nName : TextField;
	/** Personalizar (anadido del port): la semilla y la opcion del equipo en el suelo; a la derecha, si se desmarca (refreshCustom) */
	var nCustom : InfoButton;
	var nSeed : String;
	var nDrop = true;
	var nBiome : Selector;
	var nSize : Selector;
	var nMode : Selector;
	var nTutorial : Selector;
	public var palette : Palette;
	var paletteOpen = false;

	/** tutorial de la partida de aventura y lo que se ve de el (objetivo, flecha y aura) */
	var tutorial = new Tutorial();
	var guide : TutoGuide;
	/** guardar en cuanto se abre el mapa (partida nueva o tutorial pasado: empiezan en el espacio) y aviso que se muestra entonces */
	var saveOnMap = false;
	var mapToast : String;

	override function init() {
		var tInit = haxe.Timer.stamp();
		#if (hl || js)
		// el audio se abre ya (Snd.open): en el PC en otro hilo, al primer sonido ya no se para el juego; en el navegador con el
		// primer clic o la primera tecla, el primer sonido ya no espera a que se abra la salida de audio
		Snd.open();
		#end
		// la pasada opaca de cerca a lejos (GameRenderer)
		s3d.renderer = new GameRenderer();
		GameRng.applyArgs();
		CalendarEvents.applyArgs();
		PortRules.apply();
		for( a in Sys.args() ) {
			if( StringTools.startsWith(a, "--shot=") ) shotPath = a.substr(7);
			else if( StringTools.startsWith(a, "--screen=") ) shotScreen = a.substr(9);
			else if( StringTools.startsWith(a, "--frames=") ) shotFrames = Std.parseInt(a.substr(9));
			else if( StringTools.startsWith(a, "--script=") ) {
				dev = new Dev(a.substr(9));
				shotPath = "port/out/dev.png";
				shotScreen = "game";
			}
			else if( StringTools.startsWith(a, "--load=") ) shotLoad = a.substr(7);
			else if( StringTools.startsWith(a, "--seed=") ) shotSeed = Std.parseInt(a.substr(7));
			else if( a == "--demo-saves" ) demoSaves = true;
			else if( StringTools.startsWith(a, "--n=") ) shotN = Std.parseInt(a.substr(4));
			else if( StringTools.startsWith(a, "--slot=") ) shotSlot = Std.parseInt(a.substr(7));
			else if( StringTools.startsWith(a, "--at=") ) shotAt = a.substr(5).split(",").map(Std.parseFloat);
			else if( StringTools.startsWith(a, "--bgbiome=") ) shotBiome = a.substr(10);
			else if( StringTools.startsWith(a, "--size=") ) shotSize = Std.parseInt(a.substr(7));
			else if( StringTools.startsWith(a, "--genversion=") ) shotGenVersion = Std.parseInt(a.substr(13));
			else if( StringTools.startsWith(a, "--events=") ) shotEvents = a.substr(9) == "none" ? [] : CalendarEvents.decode(a.substr(9));
			else if( StringTools.startsWith(a, "--lang=") ) Lang.setCode(a.substr(7));
		}
		Theme.init();
		// lo del juego que usan los datos (port/core) sin depender de la interfaz
		Settings.keysLoad = function( o ) Keys.load(o);
		Settings.keysSave = function() return Keys.save();
		Settings.firstLang = firstLang;
		Settings.load();
		// tarjeta grafica y driver (anadido del port), para los reportes de fallos de dibujo: gpu.txt junto a las partidas
		try sys.io.File.saveContent(Settings.dir() + "/gpu.txt", engine.driver.getDriverName(true) + "\n") catch( e : Dynamic ) {}
		if( shotPath != null ) {
			for( a in Sys.args() ) if( StringTools.startsWith(a, "--lang=") ) { Settings.lang = a.substr(7); Lang.setCode(Settings.lang); }
		}

		var win = hxd.Window.getInstance();
		applyVsync();
		win.onClose = function() {
			saveOnExit();
			// multijugador: lo ultimo que dice el juego y la despedida (CBye) llegan al servidor, que si es el del anfitrion se para
			// guardandolo todo
			closeMulti();
			return true;
		};
		#if web
		// navegador: onClose no llega nunca. Se guarda al ocultar la pagina (otra pestana, cierre), antes de que WebMain escriba
		WebMain.onHide = function() {
			var saved = saveOnExit();
			// multijugador: lo ultimo que dice el juego (el mapa, la vida...: mpSendLast) sale ya; si la pagina se cierra, no hay vuelta
			// siguiente (pump) que lo mande. La partida la guarda el servidor
			mpSendLast();
			if( mp != null ) mp.client.flush();
			return saved;
		};
		js.Lib.global.galaxy55Playing = function() return state == Playing || state == Paused || state == Exploring;
		// Echap suelta el raton en el navegador (el juego no recibe la tecla): pausa, como Echap en el PC
		win.onMouseModeChange = function( from, to ) {
			// con el dedo (TouchPad) no hay captura que perder: captureMouse deja el modo en absoluto, sin pausa
			if( to != Absolute || !captured || state != Playing || TouchPad.active ) return null;
			// plein ecran: Echap (sin menu abierto), F11 o el boton salen de el y sueltan el puntero con el mismo gesto: no es una pausa.
			// El modo se queda en relativo (un clic captura de nuevo); sin salir del plein ecran en 0,3 s, el puntero se perdio por otra
			// cosa y se pausa (update)
			if( WebPage.fullscreenLeaving() ) {
				lockLostAt = haxe.Timer.stamp();
				return Relative(onMouse, true);
			}
			// pilotando la nave, Echap la deja donde esta (como en el PC), sin pausa, y el raton vuelve con un clic: el modo se queda
			// en relativo. Heaps lo pasaba a absoluto, donde un clic no pide la captura: "Clique pour jouer" no se iba nunca
			if( game != null && game.piloting ) {
				game.stopPiloting();
				return Relative(onMouse, true);
			}
			haxe.Timer.delay(function() if( captured && state == Playing ) pause(), 0);
			return null;
		};
		js.Browser.document.addEventListener("pointerlockchange", function( _ ) {
			var d = js.Browser.document;
			if( d.pointerLockElement == null ) return;
			// la captura llega cuando el juego ya no la quiere (pedida al volver al juego y un menu abierto antes de que el navegador
			// contestara): el menu se quedaba sin puntero. Se suelta en cuanto llega
			if( hxd.Window.getInstance().mouseMode.match(Absolute) ) d.exitPointerLock();
			else lockedAt = haxe.Timer.stamp();
		});
		initTouch();
		#else
		if( Settings.fullscreen && shotPath == null ) win.displayMode = Borderless;
		else win.resize(W, H);
		#end

		s2d.scaleMode = LetterBox(W, H);
		engine.backgroundColor = 0xFF05070D;

		var png = Res.bytes("texture.png");
		// atlas con los parches del original (colores planos BFColor, opacidades BFAlpha)
		atlas = Atlas.build(png);

		liquidVeil = new h2d.Bitmap(h2d.Tile.fromColor(0xFFFFFF, W, H), s2d);
		liquidVeil.visible = false;
		dim = new h2d.Bitmap(h2d.Tile.fromColor(0x000000, W, H, 0.0), s2d);
		// nieve (Snow): en la escena 3D del mundo que nieva, por debajo de la interfaz y del casco
		snow = new Snow();
		// orden del original (Render.render): el mundo y el bloque en la mano, los fundidos (golpes, teletransporte y liquido, en
		// Game.getEffects) y el casco con el brillo del jetpack, todo en la escena 3D; encima, la interfaz Flash (la barra de
		// inventario, las barras, la mira) y sus menus. Antes el casco iba encima de los menus y los fundidos encima del casco.
		// Fundido blanco del teletransporte (Hero.enteringShip -> fades)
		fadeRect = new h2d.Bitmap(h2d.Tile.fromColor(0xFFFFFF, W, H), s2d);
		fadeRect.alpha = 0;
		fadeRect.visible = false;
		// golpes, curacion y muerte (Game.fadeFX)
		hurtRect = new h2d.Bitmap(h2d.Tile.fromColor(0xFFFFFF, W, H), s2d);
		hurtRect.visible = false;
		var ht = hxd.res.Any.fromBytes("hud.png", Res.bytes("hud.png")).toTile();
		helmet = new h2d.Bitmap(ht, s2d);
		helmet.visible = false;
		// brillo del jetpack (hud_jetpack.png del original) y barra de combustible
		var jt = hxd.res.Any.fromBytes("hud_jetpack.png", Res.bytes("hud_jetpack.png")).toTile();
		jetGlow = new h2d.Bitmap(jt, s2d);
		jetGlow.visible = false;
		// los menus: la barra de inventario va justo debajo (startGame)
		ui = new h2d.Object(s2d);
		jetBar = new h2d.Graphics(s2d);
		jetBar.x = Std.int(W * 0.5 - 175);
		jetBar.y = H - 25;
		jetBar.alpha = 0.9;
		jetBar.visible = false;
		// mismos colores, tamanos y brillo que el original (Interface: vida 350x5 a 20 px del borde, oxigeno 350x10 a 35)
		oxyBar = new h2d.Graphics(s2d);
		oxyBar.filter = new h2d.filter.Glow(0x2C66D3, 0.8, 4, 1);
		oxyBar.visible = false;
		lifeBar = new h2d.Graphics(s2d);
		lifeBar.filter = new h2d.filter.Glow(0xA6FF00, 0.8, 4, 1);
		lifeBar.alpha = 0.8;
		lifeBar.visible = false;
		// Interface.setStatus("power"): el rayo de icons.png (casilla 1,2) a x2, en modo suma y con brillo cian
		statusIcon = new h2d.Bitmap(hxd.res.Any.fromBytes("icons.png", Res.bytes("icons.png")).toTile().sub(16, 32, 16, 16), s2d);
		statusIcon.blendMode = Add;
		statusIcon.filter = new h2d.filter.Glow(0x04E9FB, 0.8, 8, 2, 1, true);
		statusIcon.visible = false;
		for( b in [liquidVeil, dim, fadeRect, hurtRect] ) Theme.coverWindow(b);
		// mira cian que aparece al excavar (Interface.cross: lineas de 7 px, alfa 0.4)
		cross = new h2d.Graphics(s2d);
		cross.lineStyle(1, 0x00FFFF, 1);
		cross.moveTo(0, -7);
		cross.lineTo(0, 7);
		cross.moveTo(-7, 0);
		cross.lineTo(7, 0);
		cross.x = Std.int(W * 0.5);
		cross.y = Std.int(H * 0.5);
		cross.alpha = 0.4;
		cross.visible = false;
		// punto de mira fijo (anadido del port; el original solo mostraba la mira al excavar): 2x2 blanco con borde oscuro
		dot = new h2d.Graphics(s2d);
		dot.beginFill(0x000000, 0.6);
		dot.drawRect(-2, -2, 4, 4);
		dot.beginFill(0xFFFFFF, 0.9);
		dot.drawRect(-1, -1, 2, 2);
		dot.endFill();
		dot.x = Std.int(W * 0.5);
		dot.y = Std.int(H * 0.5);
		dot.visible = false;
		hxd.Window.getInstance().addEventTarget(onWindowEvent);
		hud = Theme.text(s2d, "", 1.8, 0xFFFFFF, 14, 74);
		hud.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 0.9 };
		hud.visible = false;
		// cuenta atras en una cometa (Comets, añadido del port), arriba a la izquierda, encima de la ayuda
		cometHud = Theme.text(s2d, "", 2.2, 0xFFB050, 14, 24);
		cometHud.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 0.9 };
		cometHud.visible = false;
		// modo en curso de una partida creativa, bajo la cuenta atras de la cometa
		modeHud = Theme.text(s2d, "", 1.6, Theme.CYAN, 14, 50);
		modeHud.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 0.9 };
		modeHud.visible = false;
		hiddenHud = Theme.text(s2d, "", 1.6, 0xC8A8FF, 14, 76);
		hiddenHud.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 0.9 };
		hiddenHud.visible = false;
		#if web
		lockHint = Theme.text(s2d, "", 2.2, 0xFFFFFF, 0, 0);
		lockHint.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 0.9 };
		lockHint.visible = false;
		#end
		msgText = Theme.text(s2d, "", 2.2, 0xFFFFFF, 0, 0);
		msgText.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 0.9 };
		msgText.textAlign = Center;
		msgText.visible = false;
		toast = Theme.text(s2d, "", 2.4, Theme.ACCENT, 0, 640);
		targetName = Theme.text(s2d, "", 1.0, 0xD8D8D8, 0, 0);
		targetName.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 1 };
		targetName.visible = false;
		toast.dropShadow = { dx : 2, dy : 2, color : 0, alpha : 0.9 };
		toast.visible = false;
		guide = new TutoGuide(s2d);
		tutorial.onDone = function() saveGame(false);
		// Base de datos ESCorp: lo nuevo se avisa arriba a la derecha, con un aviso ligero
		kubNotify = new KubNotify(s2d, atlas);
		Kubindex.onNews = function(n) if( state == Playing ) kubNotify.push(n);
		// multijugador: lo que el servidor no ve de la Base de datos (CKub: lo visto, lo mirado y, en el hangar, lo puesto y roto)
		Kubindex.onOp = function( op, key ) if( mp != null ) mp.kub(op, key, game != null && game.hangar != null);
		giftNotify = new KubNotify(s2d, atlas);
		// contrato especial cobrado (desde el panel de contratos): para que sirve el conteneur, al volver al juego
		Contracts.onSpecial = function() kubNotify.later(Contracts.specialNews());

		if( demoSaves ) makeDemoSaves();

		// el planeta que gira de fondo del menu
		bgStart();
		showLoading(Lang.t("loading"));

		hxd.Pad.wait(function(p) pad = p);
		if( frameTime ) Sys.println("init: " + Std.int((haxe.Timer.stamp() - tInit) * 1000) + " ms");
	}

	/**
	 * el idioma de la primera vez (Settings.firstLang), antes de que el jugador elija: --lang= si lo hay; si no, en el navegador
	 * el de la pagina (site.js: el elegido en el sitio o el del navegador) y en el PC el del sistema, o el ingles si el sistema
	 * esta en otro idioma (como el sitio). Las pruebas (--script, --shot) no miran el del sistema, para salir igual en cualquier
	 * PC: --syslang=fr hace como si el sistema estuviera en frances
	 */
	function firstLang() : Null<String> {
		var system : String = null;
		for( a in Sys.args() ) {
			if( StringTools.startsWith(a, "--lang=") ) return a.substr(7);
			if( StringTools.startsWith(a, "--syslang=") ) system = a.substr(10);
		}
		#if web
		return WebMain.lang;
		#else
		if( system == null && !TEST_RUN ) system = hxd.System.lang.toLowerCase();
		return system == null ? null : Lang.CODES.indexOf(system) >= 0 ? system : "en";
		#end
	}

	// ---------------------------------------------------------------- utilidades de pantalla

	function clearUi() {
		ui.removeChildren();
		screens = new Map();
		current = null;
		currentName = "";
	}

	function gradientPanel( parent : h2d.Object, w : Int ) {
		var g = new h2d.Graphics(parent);
		// franjas sin solapar (una por cada 4 px) para que el degradado no muestre rayas
		var n = Std.int(w / 4);
		// de -H a 2H en vertical, como fullRect: cubre tambien una ventana mas alta que 16:9
		for( i in 0...n ) {
			var f = i / n;
			var a = 0.9 * (1 - f * f);
			Theme.rect(g, i * 4, -H, 4, H * 3, Theme.BG, a);
		}
		Theme.rect(g, 0, -H, 4, H * 3, Theme.ACCENT, 0.9);
	}

	function titleBlock( parent : h2d.Object, x : Float, y : Float, scale : Float ) {
		var shadow = Theme.text(parent, "GALAXY", scale, 0x000000, x + 4, y + 4);
		shadow.alpha = 0.5;
		var galaxy = Theme.text(parent, "GALAXY", scale, 0xFFFFFF, x, y);
		// navegador: el nombre va junto, GALAXY55
		var t55 = Theme.text(parent, "55", scale, Theme.ACCENT, #if web x + galaxy.textWidth * galaxy.scaleX #else x + 6 * 8 * scale * 1.04 + 8 #end, y);
		Theme.text(parent, Lang.t(#if web "subtitle.web" #else "subtitle" #end), scale * 0.2, Theme.DIM, x + 6, y + 13 * scale + 8);
	}

	function panelFor( w : Int, h : Int, title : String ) : Screen {
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		drawPanel(bg, Theme.text(s, title, 3.2, Theme.TEXT), w, h);
		return s;
	}

	/** fondo y titulo de un panel centrado de w x h (se vuelve a llamar si cambia su alto, como en Nueva partida) */
	function drawPanel( bg : h2d.Graphics, title : h2d.Text, w : Int, h : Int ) {
		var x = (W - w) * 0.5, y = (H - h) * 0.5;
		bg.clear();
		Theme.fullRect(bg, 0x000000, 0.35);
		Theme.rect(bg, x, y, w, h, Theme.PANEL, 0.94);
		Theme.rect(bg, x, y, w, 4, Theme.ACCENT);
		Theme.rect(bg, x, y + h - 1, w, 1, 0xFFFFFF, 0.1);
		title.x = (W - title.textWidth * title.scaleX) * 0.5;
		title.y = y + 28;
	}

	function show( name : String ) {
		if( current != null ) current.visible = false;
		var s = screens.get(name);
		if( s == null ) {
			s = switch( name ) {
				case "main": buildMain();
				case "new": buildNew();
				case "load": buildLoad();
				case "options": buildOptions();
				case "options.general", "options.controls", "options.graphics", "options.interface", "options.chat": buildOptionsSection(name.substr(8));
				case "options.keys": buildKeys();
				case "firstlang": buildFirstLang();
				case "pause": buildPause();
				case "mappause": buildMapPause();
				case "computer": buildComputer();
				case "mothercomputer": buildMotherComputer();
				case "licenses": buildLicenses();
				case "release": buildRelease();
				case "escorp": buildEscorp();
				case "ship": buildShip();
				case "upgrades": buildUpgrades();
				case "kubes": buildKubes();
				case "multi": buildMulti();
				case "mpoptions": buildMpOptions();
				case "admin": buildAdmin();
				case "adminrights": buildAdminRights();
				case "adminstats": buildAdminStats();
				case "adminhistory": buildAdminHistory();
				case "adminchat": buildAdminChat();
				case "admincheats": buildAdminCheats();
				case "mpaccess": buildMpAccess();
				default: null;
			}
			screens.set(name, s);
		}
		current = s;
		currentName = name;
		s.visible = true;
		s.active = true;
		s.firstEnabled();
	}

	/** Reconstruye todos los menus (al cambiar de idioma). */
	function rebuildScreens( stay : String ) {
		var again = state == Menu || state == Paused || state == Exploring;
		clearUi();
		if( state == Exploring && explorer != null ) {
			// multijugador: los sistemas de otros jugadores, antes que las etiquetas del mapa (que leen los nombres)
			ForeignMap.relabel(explorer.infos);
			explorer.relabel();
		}
		if( again ) show(stay);
	}


	// ---------------------------------------------------------------- pantallas

	function buildMain() : Screen {
		var s = new Screen(ui);
		mainScreen = s;
		gradientPanel(s, 900);
		titleBlock(s, 110, 80, 7.5);
		var saves = SaveData.list();
		var y = 280.;
		#if web
		buildWebMain(s, saves, y);
		#else
		// Continuar abre la lista de partidas, con la mas reciente elegida
		var cont = new Button(s, Lang.t("continue"));
		cont.enabled = saves.length > 0;
		cont.onActivate = function() if( saves.length > 0 ) show("load");
		s.add(cont, 110, y);
		var nw = new Button(s, Lang.t("new"));
		nw.onActivate = function() show("new");
		s.add(nw, 110, y + 64);
		// anadido del port: partidas multijugador (servidores guardados, red local, crear una)
		var mu = new Button(s, Lang.t("mp.title"));
		mu.onActivate = function() show("multi");
		s.add(mu, 110, y + 128);
		// anadido del port: dibujar kubes nuevos para enviarlos (KubeEditor)
		var kb = new Button(s, Lang.t("kubes"));
		kb.onActivate = openKubes;
		s.add(kb, 110, y + 192);
		var op = new Button(s, Lang.t("options"));
		op.onActivate = function() show("options");
		s.add(op, 110, y + 256);
		var q = new Button(s, Lang.t("quit"));
		q.onActivate = function() quit();
		s.add(q, 110, y + 320);
		if( saves.length > 0 ) {
			var l = saves[0];
			Theme.text(s, Lang.t("lastgame") + ": " + l.name + "  ·  " + Lang.duration(l.playSeconds), 1.5, Theme.DIM, 112, y + 390);
		}
		#end
		// la version, abajo a la derecha: clara y con sombra, se lee sobre cualquier fondo (en gris oscuro no se veia)
		versionText = Theme.text(s, "v" + VERSION + #if web " · web" #else " · port nativo" #end, 1.4, Theme.TEXT, 0, 690);
		versionText.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 0.9 };
		anchorToWindow();
		s.onBack = null;
		return s;
	}


	#if web
	/**
	 * Menu principal del navegador: lo normal es jugar en el mundo de Eternaltwin (multijugador, con la cuenta de la pagina):
	 * Jugar (Continuar si ya tiene partida en el servidor, Nueva partida si nunca ha jugado; WebMain.played). El monde solitaire
	 * es un extra: sus partidas (3 como mucho) no pasan nunca al multijugador
	 */
	function buildWebMain( s : Screen, saves : Array<SaveInfo>, y : Float ) {
		var play = new Button(s, Lang.t(WebMain.played == true ? "continue" : WebMain.played == false ? "new" : "web.play"));
		play.onActivate = joinEternaltwin;
		s.add(play, 110, y);
		var solo = new Button(s, Lang.t("web.solo"));
		solo.onActivate = function() show("load");
		s.add(solo, 110, y + 64);
		var kb = new Button(s, Lang.t("kubes"));
		kb.onActivate = openKubes;
		s.add(kb, 110, y + 128);
		var op = new Button(s, Lang.t("options"));
		op.onActivate = function() show("options");
		s.add(op, 110, y + 192);
		// el estado del mundo de Eternaltwin, cuando llega
		var status = Theme.text(s, "", 1.5, Theme.DIM, 112, y + 262);
		WebPage.serverStatus(function( st ) {
			if( st != null ) status.text = Lang.t("web.mp.online").split("%n%").join("" + st.players);
		});
		// Novedades: un recuadro pequeno a la derecha con los grandes temas de las ultimas actualizaciones (site/news.json)
		var box = new h2d.Object(s);
		WebPage.news(Lang.CODES[Lang.cur], function( l ) if( l != null && l.length > 0 ) webNews(box, l));
	}

	/** el recuadro de Novedades del menu principal: las 2 ultimas actualizaciones (version, fecha y sus grandes temas) */
	function webNews( box : h2d.Object, list : Array<{ date : String, version : Null<String>, lines : Array<String> }> ) {
		var w = 440, x = W - w - 60, top = 300., pad = 16;
		// el recuadro acaba encima de la version (abajo a la derecha); si las lineas no caben, la zona de las actualizaciones se
		// desplaza (rueda con el raton encima, o la barra) en vez de cortarlas
		var bottom = H - 44. - pad + 10;
		var bg = new h2d.Graphics(box);
		Theme.text(box, Lang.t("web.news"), 2.0, Theme.ACCENT, x + pad, top + pad);
		var y0 = top + pad + 34;
		var rows = new h2d.Object();
		var y = 0.;
		for( i in 0...Std.int(Math.min(2, list.length)) ) {
			var e = list[i], d = e.date.split("-");
			var day = d.length == 3 ? d[2] + "/" + d[1] + "/" + d[0] : e.date;
			Theme.text(rows, e.version != null ? "v" + e.version + "  ·  " + day : day, 1.35, Theme.DIM, pad, y);
			y += 24;
			for( line in e.lines ) {
				var t = Theme.text(rows, "·  " + line, 1.4, Theme.TEXT, pad, y);
				t.maxWidth = (w - pad * 2 - ScrollBar.W_HOT) / 1.4;
				y += t.textHeight * 1.4 + 3;
			}
			y += 10;
		}
		var h = Std.int(Math.min(y, bottom - y0));
		webNewsList = new KubScroll(box, w - 6, h);
		webNewsList.setPosition(x, y0);
		webNewsList.step = 40;
		for( c in [for( c in rows ) c] ) webNewsList.content.addChild(c);
		webNewsList.contentH = y;
		webNewsList.done();
		var ph = y0 + h - top + pad - 10;
		Theme.rect(bg, x, top, w, ph, Theme.PANEL, 0.82);
		Theme.rect(bg, x, top, 4, ph, Theme.ACCENT, 0.9);
	}

	/** la zona de Novedades del menu principal (web): la rueda la recorre con el raton encima */
	var webNewsList : KubScroll;

	/** al mundo de Eternaltwin: el servidor de la misma pagina, por WebSocket (MultiSession.join) */
	function joinEternaltwin() joinServer({ name : "Eternaltwin", host : js.Browser.location.host, port : 0 });

	/** la nota de los mondes solitaires y cuantos hay de MAX_SAVES (pantalla de la lista) */
	static function soloNote( n : Int ) return Lang.t("web.solo.listnote") + "   " + n + " / " + MAX_SAVES;
	#end

	// ---------------------------------------------------------------- multijugador: pantallas (anadido del port)

	var probe : ServerProbe;
	var probeAcc = 0.;
	/** cuando se hizo la pantalla de Multijugador por ultima vez (haxe.Timer.stamp) */
	var multiBuilt = 0.;
	/** servidor al que se esta entrando (su huella se guarda al entrar; con contrasena se vuelve a intentar) */
	var joining : SavedServer;
	var tutoAsked = false;
	var waitScreen : Screen;
	/** mensajes del chat de la sesion ya mostrados */
	var chatShown = 0;


	/** Multijugador: servidores guardados y partidas de la red local, con su estado; anadir, crear, pseudo */
	function buildMulti() : Screen {
		multiBuilt = haxe.Timer.stamp();
		var s = new ServerListScreen(ui);
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 40, 1060, 640, Theme.PANEL, 0.94);
		Theme.rect(bg, 110, 40, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("mp.title"), 3.2, Theme.TEXT, 0, 56);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		if( probe == null ) probe = new ServerProbe();
		var saved = MultiServers.load();
		var savedKeys = [for( e in saved ) MultiServers.key(e.host, e.port) => true];
		var lanKeys = [for( k in probe.lan.keys() ) if( !savedKeys.exists(k) && probe.fresh(k) != null ) k];
		lanKeys.sort(Reflect.compare);
		var shown = new Array<{ row : ServerRow, key : String }>();
		for( k in lanKeys ) {
			var st = probe.results.get(k);
			var row = new ServerRow(s, st.name, k, ["join", "add"], true);
			s.rows.push(row);
			s.add(row, s.listX, s.listY);
			shown.push({ row : row, key : k });
			var st0 = st;
			row.onAction = function( a ) switch( a ) {
				case "add": askServer(s, null, { name : st0.name, host : st0.host, port : st0.port });
				default: joinServer({ name : st0.name, host : st0.host, port : st0.port });
			};
		}
		for( e in saved ) {
			var k = MultiServers.key(e.host, e.port);
			var row = new ServerRow(s, e.name, k, ["join", "edit", "delete"], false);
			s.rows.push(row);
			s.add(row, s.listX, s.listY);
			shown.push({ row : row, key : k });
			var e0 = e;
			row.onAction = function( a ) switch( a ) {
				case "edit": askServer(s, e0, null);
				case "delete":
					askConfirm(s, Lang.t("mp.delete.ask").split("%name%").join(e0.name), "", Theme.DANGER, function() {
						var l = MultiServers.load().filter(function(x) return !(x.host == e0.host && x.port == e0.port));
						MultiServers.save(l);
						reopenMulti();
					});
				default: joinServer(e0);
			};
		}
		s.layout();
		if( s.rows.length == 0 ) {
			var n = Theme.text(s, Lang.t("mp.none"), 2.0, Theme.DIM, 0, 260);
			n.x = (W - n.textWidth * n.scaleX) * 0.5;
		}
		var add = new Button(s, Lang.t("mp.add"), 300, 48);
		s.add(add, 130, 556);
		add.onActivate = function() askServer(s, null, null);
		var create = new Button(s, Lang.t("mp.create"), 300, 48);
		s.add(create, 450, 556);
		create.onActivate = function() askCreate(s);
		var pseudo = new TextField(s, Lang.t("mp.pseudo"), Settings.myPseudo(), 380, 48, 210);
		pseudo.maxLen = Msg.NAME_MAX;
		s.add(pseudo, 770, 556);
		pseudo.onEnter = function() {
			var p = StringTools.trim(pseudo.text);
			if( p != "" ) {
				Settings.pseudo = p;
				Settings.save();
			}
			pseudo.text = Settings.myPseudo();
		};
		var back = new Button(s, Lang.t("back"), 300, 48);
		s.add(back, (W - 300) * 0.5, 618);
		back.onActivate = function() show("main");
		s.onBack = function() show("main");
		var hint = Theme.text(s, Lang.t("mp.identity"), 1.3, Theme.DIM, 130, 534);
		hint.maxWidth = 1020 / hint.scaleX;
		// sondas: al abrir y cada 3 s; una partida nueva de la red local rehace la lista
		probe.broadcast();
		for( e in saved ) probe.probe(e.host, e.port);
		var opened = haxe.Timer.stamp();
		probeAcc = 0;
		s.onTick = function( dt ) {
			probe.pump();
			for( r in shown ) r.row.setStatus(probe.results.get(r.key), haxe.Timer.stamp() - opened > 2);
			// una vez por segundo como mucho: cada respuesta nueva de la red local la rehacia entera, y alguien en ella que contesta
			// con un puerto distinto cada vez la rehacia en cada imagen
			if( haxe.Timer.stamp() - multiBuilt >= 1 )
				for( k in probe.lan.keys() )
					if( !savedKeys.exists(k) && lanKeys.indexOf(k) < 0 && probe.fresh(k) != null && current == s && s.active ) {
						reopenMulti();
						return;
					}
			probeAcc += dt;
			if( probeAcc > 3 ) {
				probeAcc = 0;
				probe.broadcast();
				for( e in saved ) probe.probe(e.host, e.port);
			}
		};
		return s;
	}

	function reopenMulti() {
		var old = screens.get("multi");
		var at = old != null ? old.focus : 0;
		var top = old != null && Std.isOfType(old, ServerListScreen) ? cast(old, ServerListScreen).top : 0;
		screens.remove("multi");
		if( old != null ) old.remove();
		show("multi");
		var s = cast(current, ServerListScreen);
		keepTop(s, top);
		if( at < s.rows.length ) s.setFocus(at);
	}

	/** una lista de filas reconstruida (sondas, cambios en el servidor) sigue por donde iba, sin pasarse del final */
	function keepTop( s : ServerListScreen, top : Int ) {
		var max = s.rows.length - s.VISIBLE;
		s.top = top < max ? top : max < 0 ? 0 : max;
		s.layout();
	}

	/** anadir (e = null, con from si viene de la red local) o modificar un servidor guardado: nombre y direccion */
	function askServer( parent : Screen, e : SavedServer, from : SavedServer ) {
		if( modal != null && modal.parent != null ) return;
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 290, 190, 700, 340, Theme.PANEL, 1);
		Theme.rect(bg, 290, 190, 700, 4, Theme.ACCENT);
		var t = Theme.text(m, Lang.t(e == null ? "mp.server.add" : "mp.server.edit"), 2.4, Theme.TEXT, 0, 218);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var src = e != null ? e : from;
		var name = new TextField(m, Lang.t("mp.server.name"), src != null ? src.name : "", 620, 54, 380);
		name.maxLen = 32;
		var addr = new TextField(m, Lang.t("mp.server.address"), src != null ? (src.port == MultiServers.PORT ? src.host : src.host + ":" + src.port) : "", 620, 54, 380);
		addr.maxLen = 64;
		var err = Theme.text(m, "", 1.5, Theme.DANGER, 330, 400);
		var cancel = new Button(m, Lang.t("cancel"), 250, 52);
		var ok = new Button(m, Lang.t("accept"), 250, 52);
		m.add(name, 330, 268);
		m.add(addr, 330, 334);
		m.add(cancel, 380, 440);
		m.add(ok, 650, 440);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		var accept = function() {
			var a = MultiServers.parseAddress(addr.text);
			if( a == null ) {
				err.text = Lang.t("mp.server.bad");
				return;
			}
			var n = StringTools.trim(name.text);
			if( n == "" ) n = a.host;
			var l = MultiServers.load();
			if( e != null ) l = l.filter(function(x) return !(x.host == e.host && x.port == e.port));
			var fp = e != null && e.host == a.host && e.port == a.port ? e.fp : null;
			l.push({ name : n, host : a.host, port : a.port, fp : fp });
			MultiServers.save(l);
			m.remove();
			reopenMulti();
		};
		name.onEnter = function() addr.startTyping();
		addr.onEnter = accept;
		ok.onActivate = accept;
		cancel.onActivate = close;
		m.onBack = close;
		m.setFocus(0);
		name.startTyping();
		modal = m;
	}

	/** ventana de espera (conectando...) con Cancelar */
	function showWaiting( text : String ) {
		closeWaiting();
		if( current != null ) current.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 340, 260, 600, 200, Theme.PANEL, 1);
		Theme.rect(bg, 340, 260, 600, 4, Theme.ACCENT);
		var t = Theme.text(m, text, 2.2, Theme.TEXT, 0, 300);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var cancel = new Button(m, Lang.t("cancel"), 250, 52);
		m.add(cancel, (W - 250) * 0.5, 380);
		var stop = function() {
			if( mp != null ) mp.close();
			closeWaiting();
		};
		cancel.onActivate = stop;
		m.onBack = stop;
		m.setFocus(0);
		waitScreen = m;
		modal = m;
	}

	function closeWaiting() {
		if( waitScreen == null ) return;
		waitScreen.remove();
		if( modal == waitScreen ) modal = null;
		waitScreen = null;
		if( current != null ) current.active = true;
	}

	/** unirse a un servidor guardado o de la red local */
	function joinServer( e : SavedServer, password = "" ) {
		if( mp != null ) return;
		joining = e;
		tutoAsked = false;
		// identite.g55 que no se puede leer (MultiSession.identity): el motivo, y se puede volver a intentar
		var m = try MultiSession.join(e.host, e.port, password, e.fp) catch( err : Dynamic ) {
			showToast(Std.string(err), 8);
			return;
		};
		startMulti(m);
		showWaiting(Lang.t("mp.connecting"));
	}

	/** cada imagen con una partida multijugador: el fin de la conexion, la primera vez (tutorial), la huella del servidor */
	function mpWatch() {
		if( mp == null ) return;
		// identidad o clave del servidor recien creada sin el azar del sistema (SecureRandom.keyBytes): se avisa una vez
		if( SecureRandom.takeWeakKey() ) showToast(Lang.t("mp.weakrandom"), 10);
		if( mp.ended != null ) {
			endMulti();
			return;
		}
		if( !mp.isPlaying() ) return;
		mpWhere();
		mpTuto();
		// el mando: un boton o una palanca que cambia (ServerIdle: los inactivos salen)
		if( pad != null && pad.connected )
			for( i in 0...pad.values.length )
				if( Math.abs(pad.values[i] - (i < pad.prevValues.length ? pad.prevValues[i] : 0)) > 0.25 ) {
					mp.noteInput();
					break;
				}
		// donde esta en el mapa de estrellas, si ha cambiado (CMap); en la nodriza llegando de el, donde esta dentro
		mpMap();
		mpMother();
		// la vida que le queda, si ha cambiado (CLife)
		mpLife();
		// avisos del servidor (invitaciones, cesiones...) y las entradas y salidas de los demas: arriba, como los demas avisos
		while( mp.notices.length > 0 ) {
			var n = mp.notices.shift();
			// sin hacer nada, va a salir del servidor (ServerIdle): en el chat y abajo, que se vea tambien en el hangar o en un menu
			if( n.key == "mp.idle.warn" ) {
				var w = Lang.t(n.key).split("%t%").join(idleTime(n.args.length > 0 ? Std.parseInt(n.args[0]) : null));
				if( chatBox != null ) chatBox.notice(w, Theme.DANGER, KTalk);
				showToast(w, 10);
				continue;
			}
			// "de %n%" con elision en frances (Lang.withName: Cadeau d'Alba récupéré)
			var text = Lang.withName(Lang.t(n.key), n.args.length > 0 ? n.args[0] : "").split("%b%").join(n.args.length > 1 ? n.args[1] : "");
			// la muerte de alguien (DeathCause), la propia tambien: solo en el chat, en rojo (sin aviso abajo); Opciones > Chat las
			// esconde, la propia aparte
			if( DeathCause.isNotice(n.key) ) {
				if( chatBox != null ) chatBox.notice(text, Theme.DANGER, n.args.length > 0 && n.args[0] == mp.myName ? KMyDeath : KDeath);
				continue;
			}
			// lo que contesta el servidor a una orden del chat (/join): en el chat, donde se ha escrito
			if( StringTools.startsWith(n.key, "cmd.") && chatBox != null ) {
				chatBox.local(text);
				continue;
			}
			// "Accion prohibida" (el anti-triche del servidor ha corregido algo): un momento
			showToast(text, n.key == "ac.denied" ? 2.5 : 5);
		}
		// regalos recien llegados (los que esperaban al entrar, o uno mandado mientras se juega): el aviso violeta, al volver al juego.
		// Al entrar se espera a tener la partida; en el tutorial (el Stockage no se abre) no se dice nada hasta acabarlo o pasarlo
		var gi = curInfo();
		if( mp.giftNews.length > 0 && gi != null ) {
			if( Tutorial.active(gi) ) giftAfterTuto = true else giftNotify.later(giftNews(mp.giftNews));
			mp.giftNews = [];
		}
		if( giftAfterTuto && gi != null && !Tutorial.active(gi) ) {
			giftAfterTuto = false;
			if( mp.gifts.length > 0 ) giftNotify.later(giftNews(mp.gifts));
		}
		// el historial guarda los ultimos (MultiSession.chatBase): lo quitado sin mostrar se salta
		if( chatShown < mp.chatBase ) chatShown = mp.chatBase;
		while( chatShown < mp.chatBase + mp.chat.length ) {
			var c = mp.chat[chatShown - mp.chatBase];
			// los mensajes, las llegadas y las salidas esperan a que haya chat (al empezar a jugar)
			if( chatBox == null ) break;
			chatShown++;
			chatBox.addTalk(c);
			// lo que dice uno del mismo planeta sale tambien encima de su cabeza (RemotePlayers.say)
			if( (c.chan == CWorld || c.chan == CPlanet) && c.from >= 0 && game != null && game.net != null ) game.net.remotes.say(c.from, c.msg);
		}
		if( joining != null && mp.fingerprint != null && joining.fp != mp.fingerprint ) {
			joining.fp = mp.fingerprint;
			var l = MultiServers.load();
			for( x in l ) if( x.host == joining.host && x.port == joining.port ) x.fp = mp.fingerprint;
			MultiServers.save(l);
		}
		if( mp.firstTime && mp.autoNewGame == null && !tutoAsked && game == null && state == Menu ) {
			tutoAsked = true;
			closeWaiting();
			// el No va en onNo: en onClose (que tambien va antes del Si) mandaba CNewGame(false) primero y el servidor no hacia caso
			// al CNewGame(true) de despues (Si daba una partida sin tutorial). Si la sesion se acaba con la pregunta abierta,
			// endMulti la quita (mpCleanup)
			askConfirm(current, Lang.t("mp.tuto.ask"), Lang.t("mp.tuto.warn"), Theme.ACCENT, function() {
				if( mp != null && mp.isPlaying() ) {
					mp.client.send(CNewGame(true));
					showWaiting(Lang.t("mp.connecting"));
				}
			}, null, null, null, null, function() {
				if( mp != null && mp.isPlaying() && waitScreen == null && game == null && spaceInfo == null ) {
					mp.client.send(CNewGame(false));
					showWaiting(Lang.t("mp.connecting"));
				}
			});
		}
	}


	/** chat y lista de jugadores de la partida multijugador (ChatBox, PlayerList) */
	var chatBox : ChatBox;
	var playerList : PlayerList;
	var tabHeld = 0.;
	var chatWasTyping = false;
	var listStamp = -1.;

	/**
	 * cada imagen: el chat (T o Intro para escribir) y la lista de jugadores (Tab mantenido), jugando y en el mapa. El chat dura
	 * toda la sesion (su historial, a quien contestar y lo ya mandado no se pierden al ir de un planeta a otro): en las cargas
	 * y en el menu no se ve
	 */
	function mpOverlay( dt : Float ) {
		// (el de una sesion anterior se quita: manda por la suya)
		if( mp == null || !mp.isPlaying() || (chatBox != null && chatBox.mp != mp) ) {
			if( chatBox != null ) {
				chatBox.remove();
				chatBox = null;
			}
			if( playerList != null ) {
				playerList.remove();
				playerList = null;
			}
			return;
		}
		if( chatBox == null ) {
			chatBox = new ChatBox(s2d, mp);
			chatBox.onJoin = joinCommand;
			chatBox.onSeed = seedCommand;
			playerList = new PlayerList(s2d);
		}
		if( state != Playing && state != Exploring && state != Paused ) {
			if( chatBox.typing ) chatBox.close();
			chatWasTyping = false;
			chatBox.visible = false;
			playerList.visible = false;
			tabHeld = 0;
			return;
		}
		chatBox.visible = state != Paused;
		// una pantalla o un panel encima (menuOpen): ni el chat ni los nombres de los demas se ven detras, en transparencia
		var menu = menuOpen();
		if( menu ) chatBox.visible = false;
		if( game != null && game.net != null ) game.net.remotes.show(!menu);
		chatBox.inSpace = state == Exploring;
		chatBox.canBrowse = !menu && chatCanOpen();
		chatBox.update(dt);
		// T o Intro (no el Intro que acaba de mandar un mensaje); pilotando, Intro deja la nave (Keys "leave") y solo vale T
		var K = hxd.Key;
		var key = K.isPressed(K.T) || ((K.isPressed(K.ENTER) || K.isPressed(K.NUMPAD_ENTER)) && !K.isDown(K.ALT) && !(state == Playing && game != null && game.piloting));
		if( !chatBox.typing && key && chatCanOpen() && chatBox.stoppedFrame != hxd.Timer.frameCount ) {
			chatBox.open();
			captureMouse(false);
		}
		if( chatWasTyping && !chatBox.typing && state == Playing && game != null && !paletteOpen && chest == null && signEdit == null ) captureMouse(true);
		chatWasTyping = chatBox.typing;
		// Tab mantenido (un toque sigue siendo el excavador): la lista de jugadores
		tabHeld = !chatBox.typing && !menu && hxd.Key.isDown(hxd.Key.TAB) ? tabHeld + dt : 0;
		var show = tabHeld > 0.25;
		if( show && (!playerList.visible || haxe.Timer.stamp() - listStamp > 1) ) {
			playerList.refresh(mp.players, mp.myId);
			listStamp = haxe.Timer.stamp();
		}
		playerList.visible = show;
		if( show ) s2d.addChild(playerList);
	}

	/**
	 * el chat se puede abrir: jugando, sin la paleta (ni sus paneles), la cantina ni una ventana de confirmacion; en el espacio (el
	 * mapa de estrellas), sin su pausa ni una pantalla o una ventana encima (robot comerciante, renunciar a un planeta...)
	 */
	function chatCanOpen() : Bool {
		if( state == Playing ) return game != null && !paletteOpen && chest == null && signEdit == null && signClosedFrame != hxd.Timer.frameCount
			&& (modal == null || modal.parent == null);
		return state == Exploring && explorer != null && !explorer.paused && !menuOpen();
	}

	/** escribiendo en el chat, o el Intro o el Esc que acaba de cerrarlo: no son para el juego ni para el mapa */
	function chatKeys() : Bool {
		return chatBox != null && (chatBox.typing || chatBox.stoppedFrame == hxd.Timer.frameCount);
	}

	/**
	 * hay una pantalla o un panel encima del juego: la pausa y lo que sale de ella (opciones, ordenador de a bordo...), la pausa
	 * del mapa, el inventario, la paleta, la tienda, los contratos, la Base de datos, el almacen o una ventana de confirmacion.
	 * La cantina no: el juego sigue alrededor
	 */
	/**
	 * Echap tiene algo que cerrar: el chat, una pantalla (no el menu principal, que la ignora), una ventana, un panel, la paleta, la
	 * cantina, el pilotaje o una ventana del mapa. Sin nada de eso es del navegador: en el plein ecran sale de el, sin pausa
	 */
	function escapeOwned() : Bool {
		if( state == Boot || state == Loading ) return false;
		if( chatBox != null && chatKeys() ) return true;
		if( (modal != null && modal.parent != null) || paletteOpen || state == Paused || chest != null || signEdit != null ) return true;
		if( current != null && current.visible && current.parent != null && currentName != "main" ) return true;
		if( state == Playing ) return game != null && game.piloting;
		return state == Exploring && explorer != null && (explorer.paused || explorer.hasWindow());
	}

	function menuOpen() : Bool {
		return state == Paused || paletteOpen || signEdit != null || (current != null && current.visible && current.parent != null) || (modal != null && modal.parent != null);
	}

	/** Opciones multijugador: los minutos sin hacer nada antes de salir del servidor que se pueden elegir (0: nunca; ServerIdle) */
	static var IDLE_CHOICES = [0, 5, 10, 15, 20, 30, 60];

	/**
	 * Pausa > Opciones multijugador (anadido del port): los jugadores conectados (papel, derechos y sitio) para todos; para los
	 * gestionnaires, en cada uno nombrar o destituir, sus derechos (los que el gestionnaire tiene), expulsar y prohibir (nunca al
	 * propietario), y las opciones del servidor (nombre, contrasena, red local, equipo al suelo); con el derecho al creativo,
	 * bascular su propio modo. Todo pasa por el servidor (CAdmin, CSetMode).
	 */
	function buildMpOptions() : Screen {
		var s = new ServerListScreen(ui);
		hud.visible = false;
		msgText.visible = false;
		s.listY = 110;
		s.VISIBLE = 3;
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 30, 1060, 660, Theme.PANEL, 0.96);
		Theme.rect(bg, 110, 30, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("mp.options"), 3.0, Theme.TEXT, 0, 44);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		if( mp == null || !mp.isPlaying() ) return s;
		var manager = mp.isManager();
		var admin = mp.role == Owner;
		var l = [for( p in mp.players ) p];
		l.sort(function(a, b) return a.role != b.role ? b.role - a.role : Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
		mpOptionKeys = [for( p in l ) "p" + p.id];
		for( p in l ) {
			var me = p.id == mp.myId;
			var acts = !manager || me || p.role == (Owner : Int) ? [] : ["kick", "ban"];
			// nombrar y destituir, sus derechos (los que tiene el administrador) y sus licencias de mas: solo los administradores
			if( admin && acts.length > 0 ) {
				acts.insert(0, "rights");
				acts.insert(0, p.role == (Manager : Int) ? "demote" : "promote");
			}
			// el equipo va con su nave al planeta donde esta (Rejoindre)
			if( manager && !me && joinable(p.place) ) acts.insert(0, "goto");
			var tags = [p.role == (Owner : Int) ? Lang.t("mp.role.owner") : p.role == (Manager : Int) ? Lang.t("mp.role.manager") : Lang.t("mp.role.player")];
			if( p.grants & (GCreative : Int) != 0 ) tags.push(Lang.t("mp.grant.creative"));
			if( p.grants & (GLicenses : Int) != 0 ) tags.push(Lang.t("mp.grant.licenses"));
			if( p.bonus > 0 ) tags.push(Lang.t("mp.bonus.tag").split("%b%").join("" + p.bonus));
			var row = new ServerRow(s, p.name, tags.join("  ·  "), acts, false);
			row.setTitleColor(ServerRow.playerColor(p.role, me));
			row.clickSelects = true;
			row.setInfo(PlayerList.placeName(p.place), Theme.DIM);
			s.rows.push(row);
			s.add(row, s.listX, s.listY);
			var id = p.id, name = p.name, grants = p.grants, bonus = p.bonus;
			row.onAction = function( a ) {
				if( mp == null || !mp.isPlaying() ) return;
				switch( a ) {
				case "goto":
					askGoto(s, id, name);
				case "rights":
					askRights(s, name, grants, bonus, function( op, arg ) mp.client.send(CAdmin(op, id, arg)), function() haxe.Timer.delay(reopenMpOptions, 300));
				case "promote", "demote":
					askConfirm(s, Lang.t("mp.admin." + a + ".ask").split("%n%").join(name), "", a == "promote" ? Theme.ACCENT : Theme.DANGER, function() {
						if( mp != null ) mp.client.send(CAdmin(a == "promote" ? APromote : ADemote, id, ""));
						haxe.Timer.delay(reopenMpOptions, 400);
					});
				case "kick", "ban":
					askConfirm(s, Lang.t("mp.admin." + a + ".ask").split("%n%").join(name), "", Theme.DANGER, function() {
						if( mp != null ) mp.client.send(CAdmin(a == "kick" ? AKick : ABan, id, ""));
						haxe.Timer.delay(reopenMpOptions, 400);
					});
				default:
				}
			};
		}
		// los prohibidos, al final de la lista (solo los gestionnaires): Readmitir, con confirmacion
		var banned = manager && mp.serverInfo != null ? mp.serverInfo.banned : [];
		for( b in banned ) {
			var row = new ServerRow(s, b.name, Lang.t("mp.role.banned"), ["unban"], false);
			row.clickSelects = true;
			row.setInfo("", Theme.DIM);
			s.rows.push(row);
			s.add(row, s.listX, s.listY);
			mpOptionKeys.push("b" + b.uid);
			var uid = b.uid, name = b.name;
			row.onAction = function( a ) {
				if( mp == null || !mp.isPlaying() || a != "unban" ) return;
				askConfirm(s, Lang.t("mp.admin.unban.ask").split("%n%").join(name), "", Theme.ACCENT, function() {
					if( mp != null ) mp.client.send(CAdmin(AUnban, 0, uid));
					haxe.Timer.delay(reopenMpOptions, 400);
				});
			};
		}
		s.layout();
		// fuera del navegador, las opciones del servidor ocupan cuatro filas: mas juntas, para que quepan encima de Volver
		var compact = #if web false #else manager #end;
		var y = compact ? 414. : 430., step = compact ? 50 : 56, wh = compact ? 44 : 48;
		if( mp.has(GCreative) ) {
			var mode = new Button(s, Lang.t(game != null && game.creative ? "mp.mode.tosurvival" : "mp.mode.tocreative"), 340, wh);
			s.add(mode, 130, y);
			mode.onActivate = function() {
				switchMode();
				haxe.Timer.delay(reopenMpOptions, 400);
			};
		}
		if( manager ) {
			#if !web
			// navegador: el mundo de Eternaltwin tiene su nombre, su deposito a la muerte y su entrada (la cuenta) fijos
			// (GameServer.fixedOptions): no hay opciones del servidor. En el PC las cambia solo el propietario (GameServer.admin):
			// un moderador las ve en gris
			var info = mp.serverInfo, owner = mp.role == Owner;
			var name = new TextField(s, Lang.t("mp.create.name"), info != null ? info.name : mp.serverName, 680, wh, 320);
			name.maxLen = Msg.SERVER_NAME_MAX;
			name.enabled = owner;
			s.add(name, 490, y);
			name.onEnter = function() if( mp != null ) mp.client.send(CAdmin(AServerName, 0, StringTools.trim(name.text)));
			// el anfitrion (su servidor esta en este juego) cambia tambien el puerto: Intro y se escucha en el nuevo
			var host = mp.server;
			var pw = new TextField(s, Lang.t(info != null && info.password ? "mp.password.change" : "mp.password.set"), "", host != null ? 680 : 1040, wh, 300);
			pw.maxLen = 64;
			pw.enabled = owner;
			s.add(pw, 130, y + step);
			pw.onEnter = function() if( mp != null ) mp.client.send(CAdmin(APassword, 0, pw.text));
			if( host != null ) {
				var port = new TextField(s, Lang.t("mp.create.port"), host.listening ? "" + host.port : "", 340, wh, 120);
				port.maxLen = 5;
				s.add(port, 830, y + step);
				port.onEnter = function() changeHostPort(port.text);
			}
			var lan = new CheckBox(s, Lang.t("mp.create.lan"), info == null || info.lan, 510, wh);
			lan.enabled = owner;
			s.add(lan, 130, y + step * 2);
			lan.onChange = function( v ) if( mp != null ) mp.client.send(CAdmin(ALanVisible, 0, v ? "1" : "0"));
			var drop = new CheckBox(s, Lang.t("deathdrop.option"), info == null || info.deathDrop, 510, wh);
			drop.enabled = owner;
			s.add(drop, 660, y + step * 2);
			drop.onChange = function( v ) if( mp != null ) mp.client.send(CAdmin(ADeathDrop, 0, v ? "1" : "0"));
			#end
			// los minutos sin hacer nada antes de salir del servidor (ServerIdle): los cambian los administradores (en el PC, el
			// propietario), los moderadores los ven
			var cur = mp.serverInfo != null ? mp.serverInfo.idle : ServerIdle.MINUTES;
			var vals = IDLE_CHOICES.copy();
			if( vals.indexOf(cur) < 0 ) {
				vals.push(cur);
				vals.sort(Reflect.compare);
			}
			var idle = new Selector(s, Lang.t("mp.idle.option"), [for( v in vals ) v == 0 ? Lang.t("mp.idle.never") : Lang.t("adm.minutes").split("%n%").join("" + v)], 510, wh);
			idle.index = vals.indexOf(cur);
			idle.enabled = mp.role == Owner;
			s.add(idle, 130, y + step * #if web 1 #else 3 #end);
			idle.onChange = function( j ) if( mp != null && mp.isPlaying() ) mp.client.send(CAdmin(AIdle, 0, "" + vals[j]));
		}
		var back = new Button(s, Lang.t("back"), 300, 48);
		s.add(back, (W - 300) * 0.5, 622);
		back.onActivate = function() show(manager ? "admin" : pauseScreen());
		s.onBack = function() show(manager ? "admin" : pauseScreen());
		return s;
	}

	/**
	 * Opciones multijugador, Derechos de un jugador: una casilla por derecho que tiene el gestionnaire (Grant), que lo da o lo quita
	 * al momento (CAdmin ACreative, ALicenses), y sus licencias de mas: un numero (solo cifras, nada negativo) que se manda con Intro
	 * o al volver si ha cambiado (ALicenseBonus, una vez: un solo aviso al jugador); al cerrar, la lista vuelve con lo que dice el
	 * servidor
	 */
	function askRights( parent : Screen, name : String, grants : Int, bonus : Int, send : AdminOp -> String -> Void, after : Void -> Void ) {
		if( (modal != null && modal.parent != null) || mp == null ) return;
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		var rows = (mp.has(GCreative) ? 1 : 0) + (mp.has(GLicenses) ? 1 : 0) + 1;
		var backY = Std.int(Math.max(420, 290 + rows * 56 + 18));
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 290, 200, 700, backY + 80 - 200, Theme.PANEL, 1);
		Theme.rect(bg, 290, 200, 700, 4, Theme.ACCENT);
		var t = Theme.text(m, Lang.t("mp.rights.title").split("%n%").join(name), 2.2, Theme.TEXT, 0, 226);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var y = 290;
		function box( g : Grant, key : String, op : AdminOp ) {
			if( !mp.has(g) ) return;
			var c = new CheckBox(m, Lang.t(key), grants & (g : Int) != 0, 620, 48);
			m.add(c, 330, y);
			y += 56;
			c.onChange = function( v ) if( mp != null ) send(op, v ? "1" : "0");
		}
		box(GCreative, "mp.grant.creative", ACreative);
		box(GLicenses, "mp.grant.licenses", ALicenses);
		var field = new TextField(m, Lang.t("mp.bonus.label"), "" + bonus, 620, 48, 160);
		field.numeric = true;
		field.maxLen = Std.string(Licenses.BONUS_MAX).length;
		// al entrar en el campo, el numero elegido entero: lo que se teclea lo sustituye (si no, "100" tras el "0" daba 1000)
		field.onActivate = field.startTyping;
		m.add(field, 330, y);
		var sent = bonus;
		function apply() {
			var t = StringTools.trim(field.text);
			if( t == "" || mp == null ) return;
			var n = Licenses.clampBonus(Std.parseInt(t));
			field.text = "" + n;
			if( n == sent ) return;
			sent = n;
			send(ALicenseBonus, "" + n);
		}
		field.onEnter = apply;
		var back = new Button(m, Lang.t("back"), 250, 52);
		m.add(back, (W - 250) * 0.5, backY);
		var close = function() {
			apply();
			m.remove();
			parent.active = true;
			after();
		};
		back.onActivate = close;
		m.onBack = close;
		m.setFocus(0);
		modal = m;
	}

	// ---------------------------------------------------------------- Administracion (anadido del port)

	/**
	 * (Re)abre la pantalla name, construida de nuevo, y pide al servidor lo que ensena (query: Gestion de derechos, Estadisticas,
	 * Historial). Las respuestas (SAdminPlayers, SAdminStats, SAdminHistory) la rellenan
	 */
	function openAdmin( name : String, query = true ) {
		var old = screens.get(name);
		screens.remove(name);
		if( old != null ) old.remove();
		show(name);
		if( !query || mp == null || !mp.isPlaying() ) return;
		switch( name ) {
		case "adminrights": adminQueryPlayers();
		case "adminstats": mp.client.send(CAdminQuery(QStats, ""));
		case "adminhistory": adminQueryHistory();
		case "adminchat": adminQueryChat();
		case "admincheats": adminQueryCheats();
		default:
		}
	}

	/**
	 * Pausa > Administracion (administradores y moderadores): Gestion de derechos (todos los que han entrado, conectados o no),
	 * Estadisticas, Historial de las anomalias descubiertas, Chat (los mensajes guardados en el servidor) y los jugadores conectados
	 * (con su modo y, fuera del navegador, las opciones del servidor)
	 */
	function buildAdmin() : Screen {
		var h = 582;
		var s = panelFor(560, h, Lang.t("adm.title"));
		var x = (W - 460) * 0.5, y = (H - h) * 0.5 + 115;
		var items = [["adm.rights", "adminrights"], ["adm.stats", "adminstats"], ["adm.history", "adminhistory"], ["adm.chat", "adminchat"],
			["adm.cheats", "admincheats"], ["adm.players", "mpoptions"]];
		for( i in 0...items.length ) {
			var b = new Button(s, Lang.t(items[i][0]));
			s.add(b, x, y + i * 62);
			var to = items[i][1];
			b.onActivate = function() openAdmin(to);
		}
		var back = new Button(s, Lang.t("back"));
		s.add(back, x, y + items.length * 62);
		back.onActivate = function() show(pauseScreen());
		s.onBack = function() show(pauseScreen());
		return s;
	}

	/** la pausa de donde se viene: la del mapa en el espacio, si no la del planeta */
	function pauseScreen() : String return state == Exploring ? "mappause" : "pause";

	/** Gestion de derechos: lo que se busca (parte del nombre) y el filtro (0 recientes, 1 equipo, 2 prohibidos) */
	var admSearch = "";
	var admFilter = 0;
	var admSeq = 0;
	/** los jugadores (uid) de las filas, en su orden */
	var admRowKeys = new Array<String>();
	var admInfo : h2d.Text;

	function adminQueryPlayers() {
		if( mp == null || !mp.isPlaying() ) return;
		mp.client.send(CAdminQuery(QPlayers, "f=" + ["r", "t", "b"][admFilter] + "|s=" + AdminArgs.value(admSearch)));
	}

	/** fecha y hora (del PC) de un momento en segundos desde 1970 */
	static function admDate( t : Float ) : String return DateTools.format(Date.fromTime(t * 1000), "%d/%m/%Y %H:%M");

	/** un tiempo de juego: en minutes por debajo de la hora, si no en horas */
	static function admTime( secs : Float ) : String {
		return secs < 3600 ? Lang.t("adm.minutes").split("%n%").join("" + Math.floor(secs / 60)) : Lang.t("adm.hours").split("%n%").join(admNum(Math.floor(secs / 3600)));
	}

	/** una cifra entera con sus miles separados */
	static function admNum( v : Float ) : String {
		var s = Std.string(Math.round(Math.abs(v)));
		var out = "";
		while( s.length > 3 ) {
			out = " " + s.substr(s.length - 3) + out;
			s = s.substr(0, s.length - 3);
		}
		return (v < 0 ? "-" : "") + s + out;
	}

	/**
	 * Administracion > Gestion de derechos: la busqueda por nombre, el filtro y los jugadores (los 20 ultimos que han entrado, o
	 * los que se buscan), conectados o no. Las filas llegan del servidor (refreshAdminRights) sin rehacer la pantalla: se sigue
	 * escribiendo en la busqueda mientras llegan
	 */
	function buildAdminRights() : Screen {
		var s = new ServerListScreen(ui);
		s.listY = 196;
		s.VISIBLE = 4;
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 30, 1060, 660, Theme.PANEL, 0.96);
		Theme.rect(bg, 110, 30, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("adm.rights"), 3.0, Theme.TEXT, 0, 44);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var search = new TextField(s, Lang.t("adm.search"), admSearch, 560, 48, 330);
		search.maxLen = Msg.NAME_MAX;
		s.add(search, 130, 104);
		// mientras se escribe: se pide al dejar de teclear un momento
		search.onType = function( v ) {
			admSearch = StringTools.trim(v);
			var seq = ++admSeq;
			haxe.Timer.delay(function() if( seq == admSeq ) adminQueryPlayers(), 250);
		};
		search.onEnter = adminQueryPlayers;
		var filter = new Selector(s, Lang.t("adm.filter"), [Lang.t("adm.filter.recent"), Lang.t("adm.filter.team"), Lang.t("adm.filter.banned")], 450, 48);
		filter.index = admFilter;
		s.add(filter, 700, 104);
		filter.onChange = function( i ) {
			admFilter = i;
			adminQueryPlayers();
		};
		admInfo = Theme.text(s, Lang.t("adm.loading"), 1.5, Theme.DIM, 134, 164);
		var back = new Button(s, Lang.t("back"), 300, 48);
		s.add(back, (W - 300) * 0.5, 622);
		back.onActivate = function() show("admin");
		s.onBack = function() show("admin");
		admRowKeys = [];
		s.layout();
		return s;
	}

	/** Gestion de derechos: las filas con lo que ha contestado el servidor; sigue elegido el mismo jugador (o el mismo control) */
	function refreshAdminRights() {
		var s = Std.downcast(screens.get("adminrights"), ServerListScreen);
		var data = mp == null ? null : mp.adminPlayers;
		if( s == null || data == null ) return;
		var keepRow = s.focus < s.rows.length ? admRowKeys[s.focus] : null;
		var keepWidget = keepRow == null && s.focus < s.widgets.length ? s.widgets[s.focus] : null;
		for( r in s.rows ) {
			r.remove();
			s.widgets.remove(r);
		}
		var admin = mp.role == Owner;
		var rows = [];
		admRowKeys = [];
		for( p in data.list ) {
			var me = p.online && p.name == mp.myName;
			var acts = [];
			// conectado y en un planeta (su sitio en la lista de jugadores, por su pseudo: unico en el servidor): Rejoindre
			var on = p.online && !me ? onlinePlayer(p.name) : null;
			if( on != null && joinable(on.place) ) acts.push("goto");
			// Cadeau: a un jugador conectado (los administradores, ServerGifts.canSend; el servidor mira tambien que no este en el
			// tutorial)
			if( !me && admin && p.online ) acts.push("gift");
			if( !me && p.role != (Owner : Int) ) {
				if( admin ) {
					acts.push(p.role == (Manager : Int) ? "demote" : "promote");
					acts.push("rights");
				}
				if( p.online ) acts.push("kick");
				acts.push(p.banned ? "unban" : "ban");
			}
			var tags = [p.role == (Owner : Int) ? Lang.t("mp.role.owner") : p.role == (Manager : Int) ? Lang.t("mp.role.manager") : Lang.t("mp.role.player")];
			if( p.grants & (GCreative : Int) != 0 ) tags.push(Lang.t("mp.grant.creative"));
			if( p.grants & (GLicenses : Int) != 0 ) tags.push(Lang.t("mp.grant.licenses"));
			if( p.bonus > 0 ) tags.push(Lang.t("mp.bonus.tag").split("%b%").join("" + p.bonus));
			if( p.banned ) tags.push(Lang.t("mp.role.banned"));
			// con seis acciones (Rejoindre y Cadeau ademas de las de siempre) los botones se estrechan solos (ServerRow.layoutActions)
			var row = new ServerRow(s, p.name, tags.join("  ·  "), acts, false);
			row.setTitleColor(ServerRow.playerColor(p.role, me));
			row.clickSelects = true;
			row.setInfo(p.online ? Lang.t("adm.online") : Lang.t("adm.seen").split("%d%").join(admDate(p.last)), p.online ? 0x6EE07A : Theme.DIM);
			s.add(row, s.listX, s.listY);
			rows.push(row);
			admRowKeys.push(p.uid);
			row.onAction = adminRowAction(s, p);
		}
		// las filas al principio de los controles (ServerListScreen las cuenta desde el primero)
		for( r in rows ) s.widgets.remove(r);
		for( i in 0...rows.length ) s.widgets.insert(i, rows[i]);
		s.rows = rows;
		var shown = rows.length;
		admInfo.text = data.total == 0 ? Lang.t("adm.none")
			: shown < data.total ? Lang.t("adm.count.some").split("%n%").join("" + shown).split("%t%").join("" + data.total)
			: data.total == 1 ? Lang.t("adm.count.one")
			: Lang.t("adm.count").split("%n%").join("" + data.total);
		s.top = Std.int(Math.max(0, Math.min(s.top, rows.length - s.VISIBLE)));
		var f = keepRow != null ? admRowKeys.indexOf(keepRow) : keepWidget != null ? s.widgets.indexOf(keepWidget) : -1;
		if( f < 0 && keepRow != null ) f = Std.int(Math.min(rows.length, s.widgets.length - 1));
		if( f >= 0 ) s.setFocus(f);
		s.layout();
		if( currentName == "adminrights" ) s.holdHover();
	}

	/** el jugador conectado con ese pseudo (la lista de jugadores), o null */
	function onlinePlayer( name : String ) : NetPlayer {
		if( mp == null ) return null;
		for( o in mp.players ) if( o.name == name ) return o;
		return null;
	}

	/** Rejoindre con confirmacion: el sitio de la lista puede haber cambiado mientras (el servidor lo mira otra vez) */
	function askGoto( s : Screen, id : Int, name : String ) {
		askConfirm(s, Lang.t("mp.goto.ask").split("%n%").join(name), "", Theme.ACCENT, function() {
			var p = mp == null ? null : mp.players.get(id);
			if( p == null || !joinable(p.place) ) {
				showToast(Lang.t("mp.goto.gone"));
				return;
			}
			staffJoin(id, p.place);
		});
	}

	/** Gestion de derechos: las acciones de la fila del jugador p (con confirmacion, salvo Derechos) */
	function adminRowAction( s : Screen, p : NetAdminPlayer ) : String -> Void {
		return function( a ) {
			if( mp == null || !mp.isPlaying() ) return;
			var uid = p.uid;
			function send( op : AdminOp, arg : String ) {
				if( mp != null ) mp.client.send(CAdminUid(op, uid, arg));
			}
			switch( a ) {
			case "goto":
				var on = onlinePlayer(p.name);
				if( on != null ) askGoto(s, on.id, on.name) else showToast(Lang.t("mp.goto.gone"));
			case "rights":
				askRights(s, p.name, p.grants, p.bonus, send, function() haxe.Timer.delay(adminQueryPlayers, 300));
			case "gift":
				openGift(p);
			case "promote", "demote", "kick", "ban", "unban":
				var op : AdminOp = switch( a ) {
					case "promote": APromote;
					case "demote": ADemote;
					case "kick": AKick;
					case "ban": ABan;
					default: AUnban;
				}
				askConfirm(s, Lang.t("mp.admin." + a + ".ask").split("%n%").join(p.name), "", a == "promote" || a == "unban" ? Theme.ACCENT : Theme.DANGER, function() {
					send(op, "");
					haxe.Timer.delay(adminQueryPlayers, 400);
				});
			default:
			}
		};
	}

	/**
	 * Gestion de derechos > Cadeau: la pantalla para mandar un regalo a p (GiftScreen) desde el inventario de la partida, en un
	 * planeta, a bordo o en el mapa (no en el hangar, que se juega con su inventario aparte). Envoyer pregunta antes y manda
	 * CGiftSend; el servidor contesta con el inventario (SInventory) y el aviso "gift.sent" o por que no
	 */
	function openGift( p : NetAdminPlayer ) {
		// el inventario vivo: el del juego en un planeta y a bordo (GameView trabaja sobre una copia de la partida), si no el de la partida
		var info = curInfo();
		var inv = game != null ? game.inv.inv : info == null ? null : info.inv;
		if( inv == null || (game != null && game.hangar != null) ) {
			showToast(Lang.t("gift.noinv"));
			return;
		}
		closeGift();
		var s = new GiftScreen(ui, atlas, inv, p.name);
		var uid = p.uid, name = p.name;
		s.onCancel = function() {
			closeGift();
			show("adminrights");
		};
		s.onSend = function() askConfirm(s, Lang.t("gift.ask").split("%n%").join(name), "", Theme.VIOLET, function() {
			if( mp != null && mp.isPlaying() ) mp.client.send(CGiftSend(uid, giftSlots(s.gift), giftSlots(s.inv)));
			closeGift();
			show("adminrights");
		});
		screens.set("gift", s);
		show("gift");
	}

	static function giftSlots( t : Protocol.BlockInventory ) return [for( x in t ) x == null || x.n <= 0 ? null : { k : x.k, n : x.n }];

	/** quita la pantalla del regalo (no se guarda: la proxima se hace con el inventario de ese momento) */
	function closeGift() {
		var s = screens.get("gift");
		if( s == null ) return;
		screens.remove("gift");
		s.remove();
	}

	/** regalos que esperan desde el tutorial (el Stockage esta desactivado): se anuncian al acabarlo o pasarlo (mpWatch) */
	var giftAfterTuto = false;

	/** el aviso de regalos recibidos: de quien (o cuantos) y donde se recogen, siempre con el Kube de Noel */
	function giftNews( l : Array<NetGift> ) : Kubindex.KubNews {
		var last = l[l.length - 1];
		var title = l.length == 1 ? Lang.withName(Lang.t("gift.news.from"), last.from) : Lang.t("gift.news.many").split("%n%").join("" + l.length);
		return { title : title, name : Lang.t("gift.news.name"), text : Lang.t("gift.news.text"), block : Block.get(BKubeNoel), time : 9, frame : Theme.VIOLET, bar : Theme.VIOLET };
	}

	/**
	 * Administracion > Estadisticas: tres columnas (jugadores, exploracion, actividad) con lo que manda el servidor
	 * (ServerStats.report); la pantalla se rehace al llegar
	 */
	function buildAdminStats() : Screen {
		var s = new Screen(ui);
		admStatsList = null;
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 30, 1060, 660, Theme.PANEL, 0.96);
		Theme.rect(bg, 110, 30, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("adm.stats"), 3.0, Theme.TEXT, 0, 44);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var list = mp == null ? null : mp.adminStats;
		var back = new Button(s, Lang.t("back"), 300, 48);
		var again = new Button(s, Lang.t("adm.refresh"), 300, 48);
		s.add(again, W * 0.5 - 320, 622);
		s.add(back, W * 0.5 + 20, 622);
		again.onActivate = function() openAdmin("adminstats");
		back.onActivate = function() show("admin");
		s.onBack = function() show("admin");
		if( list == null ) {
			Theme.text(s, Lang.t("adm.loading"), 1.8, Theme.DIM, 134, 120);
			return s;
		}
		var v = new Map<String, Float>();
		var daysL = [], biomesL = [], topPlay = [], topFinds = [];
		for( st in list ) {
			var k = st.k;
			if( StringTools.startsWith(k, "day:") ) daysL.push({ k : k.substr(4), v : st.v });
			else if( StringTools.startsWith(k, "biome:") ) biomesL.push({ k : k.substr(6), v : st.v });
			else if( StringTools.startsWith(k, "top.play:") ) topPlay.push({ k : k.substr(9), v : st.v });
			else if( StringTools.startsWith(k, "top.finds:") ) topFinds.push({ k : k.substr(10), v : st.v });
			else v.set(k, st.v);
		}
		inline function get( k : String ) return v.exists(k) ? v.get(k) : 0.;
		// tres columnas que acaban encima de "Compte depuis": con los diez mejores jugadores (cinco por tiempo de juego y cinco por
		// descubrimientos) o muchos tipos de planeta, la columna bajaba hasta los botones. Si una no cabe, todo un poco mas pequeno
		// (si la mas larga no cabe, la zona se desplaza: antes todo se reducia hasta un 0.7 y de ahi no pasaba)
		admStatsList = new KubScroll(s, 1060, 480);
		admStatsList.setPosition(110, 104);
		var body = admStatsList.content;
		var cols = [24., 374., 724.], ys = [0., 0., 0.];
		function line( c : Int, text : String, col : Int, scale = 1.45 ) {
			var tx = Theme.text(body, text, scale, col, cols[c], ys[c]);
			tx.maxWidth = 320 / scale;
			ys[c] += tx.textHeight * scale + 4;
		}
		function head( c : Int, key : String ) {
			if( ys[c] > 6 ) ys[c] += 10;
			line(c, Lang.t(key), Theme.ACCENT, 1.75);
		}
		function stat( c : Int, key : String, n : String ) line(c, Lang.t(key).split("%n%").join(n), Theme.TEXT);
		function columns() {
			body.removeChildren();
			ys = [0., 0., 0.];
			// jugadores
			head(0, "adm.st.players");
			stat(0, "adm.st.total", admNum(get("players.total")));
			stat(0, "adm.st.online", admNum(get("players.online")));
			stat(0, "adm.st.today", admNum(get("players.today")));
			stat(0, "adm.st.avg7", Std.string(Math.round(get("players.avg7") * 10) / 10));
			stat(0, "adm.st.avg30", Std.string(Math.round(get("players.avg30") * 10) / 10));
			stat(0, "adm.st.peak", admNum(get("players.peak")));
			stat(0, "adm.st.play", admTime(get("players.play")));
			head(0, "adm.st.days");
			for( i in 0...Std.int(Math.min(7, daysL.length)) ) {
				var d = daysL[i].k.split("-");
				line(0, d[2] + "/" + d[1] + "  ·  " + admNum(daysL[i].v), Theme.TEXT, 1.35);
			}
			// exploracion
			head(1, "adm.st.explore");
			stat(1, "adm.st.planets", admNum(get("planets")));
			stat(1, "adm.st.comets", admNum(get("comets")));
			stat(1, "adm.st.generated", admNum(get("anoms.generated")) + "  (" + Lang.t("adm.st.on").split("%n%").join(admNum(get("anoms.counted"))) + ")");
			stat(1, "adm.st.found", admNum(get("anoms.found")));
			stat(1, "adm.st.entries", admNum(get("anoms.entries")));
			var types = [for( a in KubData.get().anomalies ) if( !a.byBlocks ) a].length;
			stat(1, "adm.st.types", admNum(get("anoms.types")) + " / " + types);
			head(1, "adm.st.biomes");
			for( b in biomesL ) line(1, ExpData.ExpOffline.biomeName(b.k) + "  ·  " + admNum(b.v), Theme.TEXT, 1.35);
			// actividad
			head(2, "adm.st.activity");
			stat(2, "adm.st.place", admNum(get("place")));
			stat(2, "adm.st.break", admNum(get("break")));
			stat(2, "adm.st.walk", admNum(get("walk")));
			stat(2, "adm.st.ship", admNum(get("ship")));
			stat(2, "adm.st.buy", admNum(get("buy")));
			stat(2, "adm.st.sell", admNum(get("sell")));
			stat(2, "adm.st.spent", admNum(get("spent")));
			stat(2, "adm.st.earned", admNum(get("earned")));
			head(2, "adm.st.best");
			for( p in topPlay ) line(2, Lang.t("adm.st.bestplay").split("%p%").join(p.k).split("%n%").join(admTime(p.v)), Theme.TEXT, 1.35);
			for( p in topFinds ) line(2, Lang.t("adm.st.bestfinds").split("%p%").join(p.k).split("%n%").join(admNum(p.v)), Theme.TEXT, 1.35);
		}
		columns();
		admStatsList.contentH = Math.max(ys[0], Math.max(ys[1], ys[2]));
		admStatsList.done();
		var since = Theme.text(s, Lang.t("adm.st.since").split("%d%").join(admDate(get("since"))), 1.3, Theme.DIM, 134, 590);
		since.maxWidth = 1000 / 1.3;
		return s;
	}

	var admStatsList : KubScroll;

	/** Historial: los filtros elegidos (indice en sus listas) y el jugador buscado */
	var admHistAnomaly = 0;
	var admHistBiome = 0;
	var admHistPeriod = 0;
	var admHistPlayer = "";
	var admHistSeq = 0;
	var admHistList : KubScroll;
	var admHistInfo : h2d.Text;
	static var ADM_PERIODS = [0, 1, 7, 30];

	/** las anomalias que se pueden elegir en el Historial ("" = todas): las que tienen sitio (no las de bloques sueltos) */
	function admAnomalies() : Array<String> {
		var l = [for( a in KubData.get().anomalies ) if( !a.byBlocks ) a.id];
		l.sort(function(a, b) return Reflect.compare(KubData.get().anomalyName(a).toLowerCase(), KubData.get().anomalyName(b).toLowerCase()));
		l.unshift("");
		return l;
	}

	function admBiomes() : Array<String> {
		var l = gen.Structures.PLANET_BIOMES.copy();
		l.unshift("");
		return l;
	}

	function adminQueryHistory() {
		if( mp == null || !mp.isPlaying() ) return;
		var a = admAnomalies()[admHistAnomaly], b = admBiomes()[admHistBiome];
		mp.client.send(CAdminQuery(QHistory, "a=" + AdminArgs.value(a) + "|b=" + AdminArgs.value(b) + "|d=" + ADM_PERIODS[admHistPeriod]
			+ "|p=" + AdminArgs.value(admHistPlayer)));
	}

	/**
	 * Administracion > Historial: las anomalias descubiertas (la primera vez que cada jugador entra en una), de la mas nueva: las
	 * 100 ultimas que cumplen los filtros (anomalia, tipo de planeta, periodo y jugador)
	 */
	function buildAdminHistory() : Screen {
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 30, 1060, 660, Theme.PANEL, 0.96);
		Theme.rect(bg, 110, 30, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("adm.history"), 3.0, Theme.TEXT, 0, 44);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var anoms = admAnomalies(), biomes = admBiomes();
		var an = new Selector(s, Lang.t("adm.h.anomaly"), [for( a in anoms ) a == "" ? Lang.t("adm.h.all") : KubData.get().anomalyName(a)], 500, 44);
		an.index = admHistAnomaly;
		s.add(an, 134, 100);
		an.onChange = function( i ) { admHistAnomaly = i; adminQueryHistory(); };
		var bi = new Selector(s, Lang.t("adm.h.biome"), [for( b in biomes ) b == "" ? Lang.t("adm.h.all") : ExpData.ExpOffline.biomeName(b)], 500, 44);
		bi.index = admHistBiome;
		s.add(bi, 646, 100);
		bi.onChange = function( i ) { admHistBiome = i; adminQueryHistory(); };
		var pe = new Selector(s, Lang.t("adm.h.period"), [for( k in ["adm.h.always", "adm.h.today", "adm.h.week", "adm.h.month"] ) Lang.t(k)], 500, 44);
		pe.index = admHistPeriod;
		s.add(pe, 134, 150);
		pe.onChange = function( i ) { admHistPeriod = i; adminQueryHistory(); };
		var who = new TextField(s, Lang.t("adm.h.player"), admHistPlayer, 500, 44, 260);
		who.maxLen = Msg.NAME_MAX;
		s.add(who, 646, 150);
		who.onType = function( v ) {
			admHistPlayer = StringTools.trim(v);
			var seq = ++admHistSeq;
			haxe.Timer.delay(function() if( seq == admHistSeq ) adminQueryHistory(), 250);
		};
		who.onEnter = adminQueryHistory;
		admHistInfo = Theme.text(s, Lang.t("adm.loading"), 1.5, Theme.DIM, 134, 204);
		admHistList = new KubScroll(s, 1012, 372);
		admHistList.x = 134;
		admHistList.y = 236;
		var back = new Button(s, Lang.t("back"), 300, 48);
		s.add(back, (W - 300) * 0.5, 622);
		back.onActivate = function() show("admin");
		s.onBack = function() show("admin");
		refreshAdminHistory(s);
		return s;
	}

	/** Historial: las filas con lo que ha contestado el servidor (fecha, jugador, anomalia, tipo de planeta) */
	function refreshAdminHistory( ?s : Screen ) {
		if( s == null && currentName != "adminhistory" ) return;
		var data = mp == null ? null : mp.adminHistory;
		if( admHistList == null || data == null ) return;
		admHistList.clear();
		admHistInfo.text = data.total == 0 ? Lang.t("adm.h.none")
			: data.list.length < data.total ? Lang.t("adm.h.some").split("%n%").join("" + data.list.length).split("%t%").join(admNum(data.total))
			: data.total == 1 ? Lang.t("adm.h.one")
			: Lang.t("adm.h.count").split("%n%").join(admNum(data.total));
		var rowH = 31.;
		admHistList.itemH = rowH;
		for( i in 0...data.list.length ) {
			var f = data.list[i];
			admHistList.lazy(0, i * rowH, function( o ) {
				if( i % 2 == 0 ) {
					var g = new h2d.Graphics(o);
					Theme.rect(g, 0, 0, 990, rowH - 2, 0xFFFFFF, 0.04);
				}
				Theme.text(o, admDate(f.t), 1.35, Theme.DIM, 8, 5);
				Theme.text(o, f.name, 1.35, Theme.TEXT, 230, 5);
				Theme.text(o, KubData.get().anomalyName(f.anomaly), 1.35, Theme.CYAN, 480, 5);
				Theme.text(o, ExpData.ExpOffline.biomeName(f.biome), 1.35, Theme.DIM, 790, 5);
			});
		}
		admHistList.contentH = data.list.length * rowH;
		admHistList.done();
	}

	/** Chat: los privados (solo los administradores), el jugador y el texto buscados, y el orden (por jugador o por fecha) */
	var admChatPrivate = false;
	var admChatByPlayer = false;
	/** las reglas del chat (ChatRules.KEYS, en su orden) en la pantalla */
	var admChatRules = new Array<Selector>();
	var admChatPlayer = "";
	var admChatText = "";
	var admChatSeq = 0;
	var admChatList : KubScroll;
	var admChatInfo : h2d.Text;
	static inline var ADM_CHAT_SCALE = 1.35;
	/** ancho del texto de una fila del Chat */
	static inline var ADM_CHAT_W = 970;

	function adminQueryChat() {
		if( mp == null || !mp.isPlaying() ) return;
		var priv = admChatPrivate && mp.role == Owner;
		// el filtro y el orden, en el servidor: sobre todo lo guardado, no solo sobre los ADMIN_CHAT que llegan
		mp.client.send(CAdminQuery(QChat, "c=" + (priv ? "v" : "p") + "|o=" + (admChatByPlayer ? "p" : "d") + "|p=" + AdminArgs.value(admChatPlayer)
			+ "|s=" + AdminArgs.value(admChatText)));
	}

	/**
	 * Administracion > Chat: los mensajes guardados en el servidor, del mas nuevo (o por jugador): los 100 primeros de todos los que
	 * cumplen los filtros (canal, jugador y texto), ordenados y filtrados en el servidor. Los moderadores ven el chat publico (mundo y planeta); los administradores, tambien los
	 * privados. Debajo, las reglas del chat del servidor (ChatRules): las cambian los administradores, los moderadores las ven
	 */
	function buildAdminChat() : Screen {
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 30, 1060, 660, Theme.PANEL, 0.96);
		Theme.rect(bg, 110, 30, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("adm.chat"), 3.0, Theme.TEXT, 0, 44);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var admin = mp != null && mp.role == Owner;
		if( !admin ) admChatPrivate = false;
		function typed( v : String, set : String -> Void ) {
			set(StringTools.trim(v));
			var seq = ++admChatSeq;
			haxe.Timer.delay(function() if( seq == admChatSeq ) adminQueryChat(), 250);
		}
		var who = new TextField(s, Lang.t("adm.h.player"), admChatPlayer, 500, 44, 260);
		who.maxLen = Msg.NAME_MAX;
		s.add(who, 134, 100);
		who.onType = function( v ) typed(v, function( x ) admChatPlayer = x);
		who.onEnter = adminQueryChat;
		var what = new TextField(s, Lang.t("adm.c.text"), admChatText, 500, 44, 300);
		what.maxLen = Msg.ADMIN_SEARCH;
		s.add(what, 646, 100);
		what.onType = function( v ) typed(v, function( x ) admChatText = x);
		what.onEnter = adminQueryChat;
		var y = 150;
		if( admin ) {
			var ch = new Selector(s, Lang.t("adm.c.channel"), [Lang.t("adm.c.public"), Lang.t("adm.c.private")], 500, 44);
			ch.index = admChatPrivate ? 1 : 0;
			s.add(ch, 134, y);
			ch.onChange = function( i ) { admChatPrivate = i == 1; adminQueryChat(); };
		}
		var sort = new Selector(s, Lang.t("adm.c.sort"), [Lang.t("adm.c.bydate"), Lang.t("adm.c.byplayer")], 500, 44);
		sort.index = admChatByPlayer ? 1 : 0;
		s.add(sort, admin ? 646 : 134, y);
		sort.onChange = function( i ) { admChatByPlayer = i == 1; adminQueryChat(); };
		y += 50;
		// las reglas del chat, de dos en dos
		admChatRules = [];
		var keys = ChatRules.KEYS;
		for( i in 0...keys.length ) {
			var k = keys[i], vals = ChatRules.values(k);
			var names = [for( v in vals ) k == ChatRules.DEATH_GAP ? (v == 0 ? Lang.t("adm.r.nogap") : Lang.t("adm.minutes").split("%n%").join("" + v))
				: Lang.t(v != 0 ? "yes" : "no")];
			var r = new Selector(s, Lang.t("adm.r." + k), names, 500, 44);
			s.add(r, 134 + (i % 2) * 512, y + Std.int(i / 2) * 50);
			r.enabled = admin;
			r.onChange = function( j ) if( mp != null && mp.isPlaying() ) mp.client.send(CAdmin(AChatRule, 0, k + "=" + vals[j]));
			admChatRules.push(r);
		}
		syncChatRules();
		y += Std.int((keys.length + 1) / 2) * 50;
		admChatInfo = Theme.text(s, Lang.t("adm.loading"), 1.5, Theme.DIM, 134, y + 4);
		admChatList = new KubScroll(s, 1012, 608 - (y + 36));
		admChatList.x = 134;
		admChatList.y = y + 36;
		var again = new Button(s, Lang.t("adm.refresh"), 300, 48);
		var back = new Button(s, Lang.t("back"), 300, 48);
		s.add(again, W * 0.5 - 320, 622);
		s.add(back, W * 0.5 + 20, 622);
		again.onActivate = adminQueryChat;
		back.onActivate = function() show("admin");
		s.onBack = function() show("admin");
		refreshAdminChat(s);
		return s;
	}

	/** un trozo de una fila del Chat en un color (HtmlText: el texto de los jugadores, escapado), con lo que la fuente pinta (Theme.shown) */
	static function admSpan( col : Int, text : String ) : String {
		return text == "" ? "" : "<font color=\"#" + StringTools.hex(col, 6) + "\">" + StringTools.htmlEscape(Theme.shown(text)) + "</font>";
	}

	/** Chat: una fila (fecha, canal, quien habla y, en los privados, a quien) como en el chat del juego */
	static function admChatLine( l : NetChatLine ) : String {
		var col = l.chan == (CPrivate : Int) ? ChatBox.COL_PRIVATE : l.chan == (CPlanet : Int) ? Theme.CYAN : Theme.TEXT;
		var tag = l.chan == (CPrivate : Int) ? Lang.t("mp.chat.private")
			: l.chan == (CPlanet : Int) ? Lang.t("mp.chat.planet") + " · " + (l.place == "" ? Lang.t("mp.place.space") : ExpData.ExpOffline.biomeName(l.place))
			: Lang.t("mp.chat.world");
		var who = admSpan(ChatBox.roleColor(l.role, false), l.name);
		if( l.chan == (CPrivate : Int) ) {
			var p = Lang.t("mp.chat.to").split("%n%");
			who += admSpan(col, " " + p[0]) + admSpan(ChatBox.roleColor(l.toRole, false), l.to) + admSpan(col, p.length > 1 ? p[1] : "");
		}
		return admSpan(Theme.DIM, admDate(l.t)) + "  " + admSpan(col, "[" + tag + "] ") + who
			+ admSpan(col, " : " + Theme.breakLong(Theme.shown(l.msg), ADM_CHAT_W / ADM_CHAT_SCALE));
	}

	/** Chat: las reglas como las dice el servidor (SChatRules) */
	function syncChatRules() {
		if( mp == null ) return;
		for( i in 0...admChatRules.length ) {
			var k = ChatRules.KEYS[i];
			var j = ChatRules.values(k).indexOf(ChatRules.get(mp.chatRules, k));
			if( j >= 0 ) admChatRules[i].index = j;
		}
	}

	/** Chat: las filas con lo que ha contestado el servidor (cada una de las lineas que necesita), en su orden (por fecha o por jugador) */
	function refreshAdminChat( ?s : Screen ) {
		if( s == null && currentName != "adminchat" ) return;
		var data = mp == null ? null : mp.adminChat;
		if( admChatList == null || data == null ) return;
		admChatList.clear();
		var list = data.list;
		admChatInfo.text = data.total == 0 ? Lang.t("adm.c.none")
			: data.list.length < data.total ? Lang.t("adm.c.some").split("%n%").join("" + data.list.length).split("%t%").join(admNum(data.total))
			: data.total == 1 ? Lang.t("adm.c.one")
			: Lang.t("adm.c.count").split("%n%").join(admNum(data.total));
		var y = 0., maxH = 0.;
		for( i in 0...list.length ) {
			var row = new h2d.Object(admChatList.content);
			row.y = y;
			var bgRow = new h2d.Graphics(row);
			var tx = new h2d.HtmlText(Theme.font, row);
			tx.condenseWhite = false;
			tx.setScale(ADM_CHAT_SCALE);
			tx.maxWidth = ADM_CHAT_W / ADM_CHAT_SCALE;
			tx.setPosition(8, 4);
			try tx.text = admChatLine(list[i]) catch( e : Dynamic ) tx.text = "";
			var h = Math.ceil(tx.textHeight * ADM_CHAT_SCALE) + 8;
			if( i % 2 == 0 ) Theme.rect(bgRow, 0, 0, 990, h - 2, 0xFFFFFF, 0.04);
			y += h;
			if( h > maxH ) maxH = h;
		}
		admChatList.itemH = maxH;
		admChatList.contentH = y;
		admChatList.done();
	}

	/** Antitrampas: el jugador buscado, el tipo (0 = todos, si no CheatChecks.ALL[tipo - 1]) y el orden (fecha, jugador, tipo) */
	var admCheatPlayer = "";
	var admCheatType = 0;
	var admCheatSort = 0;
	var admCheatSeq = 0;
	var admCheatList : KubScroll;
	var admCheatInfo : h2d.Text;
	static var ADM_CHEAT_ORDER = ["d", "p", "c"];

	function adminQueryCheats() {
		if( mp == null || !mp.isPlaying() ) return;
		var c = admCheatType > 0 ? CheatChecks.ALL[admCheatType - 1] : "";
		// el filtro y el orden, en el servidor: sobre todo lo guardado (ServerCheatLog.query)
		mp.client.send(CAdminQuery(QCheats, "c=" + c + "|p=" + AdminArgs.value(admCheatPlayer) + "|o=" + ADM_CHEAT_ORDER[admCheatSort]));
	}

	/**
	 * Administracion > Antitrampas: lo que ha corregido el anti-triche del servidor (ServerAnticheat), de lo mas nuevo, por jugador o
	 * por tipo; las 100 primeras de todas las que cumplen los filtros (jugador y tipo), ordenadas y filtradas en el servidor.
	 * Moderadores y administradores
	 */
	function buildAdminCheats() : Screen {
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 30, 1060, 660, Theme.PANEL, 0.96);
		Theme.rect(bg, 110, 30, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("adm.cheats"), 3.0, Theme.TEXT, 0, 44);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var who = new TextField(s, Lang.t("adm.h.player"), admCheatPlayer, 500, 44, 260);
		who.maxLen = Msg.NAME_MAX;
		s.add(who, 134, 100);
		who.onType = function( v ) {
			admCheatPlayer = StringTools.trim(v);
			var seq = ++admCheatSeq;
			haxe.Timer.delay(function() if( seq == admCheatSeq ) adminQueryCheats(), 250);
		};
		who.onEnter = adminQueryCheats;
		var types = [Lang.t("adm.ac.all")].concat([for( c in CheatChecks.ALL ) Lang.t("ac.t." + c)]);
		var kind = new Selector(s, Lang.t("adm.ac.type"), types, 500, 44);
		kind.index = admCheatType;
		s.add(kind, 646, 100);
		kind.onChange = function( i ) { admCheatType = i; adminQueryCheats(); };
		var sort = new Selector(s, Lang.t("adm.c.sort"), [Lang.t("adm.c.bydate"), Lang.t("adm.c.byplayer"), Lang.t("adm.ac.bytype")], 500, 44);
		sort.index = admCheatSort;
		s.add(sort, 134, 150);
		sort.onChange = function( i ) { admCheatSort = i; adminQueryCheats(); };
		var y = 200;
		admCheatInfo = Theme.text(s, Lang.t("adm.loading"), 1.5, Theme.DIM, 134, y + 4);
		admCheatList = new KubScroll(s, 1012, 608 - (y + 36));
		admCheatList.x = 134;
		admCheatList.y = y + 36;
		var again = new Button(s, Lang.t("adm.refresh"), 300, 48);
		var back = new Button(s, Lang.t("back"), 300, 48);
		s.add(again, W * 0.5 - 320, 622);
		s.add(back, W * 0.5 + 20, 622);
		again.onActivate = adminQueryCheats;
		back.onActivate = function() show("admin");
		s.onBack = function() show("admin");
		refreshAdminCheats(s);
		return s;
	}

	/** Antitrampas: una fila (fecha, tipo, jugador, cifras y planeta) */
	static function admCheatLine( c : NetCheat ) : String {
		var detail = Lang.t("ac.d." + c.check).split("%a%").join("" + Math.round(c.a)).split("%b%").join("" + Math.round(c.b));
		var place = c.place == "" ? "" : "  · " + ExpData.ExpOffline.biomeName(c.place);
		return admSpan(Theme.DIM, admDate(c.t)) + "  " + admSpan(Theme.DANGER, "[" + Lang.t("ac.t." + c.check) + "] ") + admSpan(Theme.CYAN, c.name)
			+ admSpan(Theme.TEXT, " : " + detail) + admSpan(Theme.DIM, place);
	}

	/** Antitrampas: las filas con lo que ha contestado el servidor, en su orden */
	function refreshAdminCheats( ?s : Screen ) {
		if( s == null && currentName != "admincheats" ) return;
		var data = mp == null ? null : mp.adminCheats;
		if( admCheatList == null || data == null ) return;
		admCheatList.clear();
		var list = data.list;
		admCheatInfo.text = data.total == 0 ? Lang.t("adm.ac.none")
			: list.length < data.total ? Lang.t("adm.ac.some").split("%n%").join("" + list.length).split("%t%").join(admNum(data.total))
			: data.total == 1 ? Lang.t("adm.ac.one")
			: Lang.t("adm.ac.count").split("%n%").join(admNum(data.total));
		var y = 0., maxH = 0.;
		for( i in 0...list.length ) {
			var row = new h2d.Object(admCheatList.content);
			row.y = y;
			var bgRow = new h2d.Graphics(row);
			var tx = new h2d.HtmlText(Theme.font, row);
			tx.condenseWhite = false;
			tx.setScale(ADM_CHAT_SCALE);
			tx.maxWidth = 970 / ADM_CHAT_SCALE;
			tx.setPosition(8, 4);
			try tx.text = admCheatLine(list[i]) catch( e : Dynamic ) tx.text = "";
			var h = Math.ceil(tx.textHeight * ADM_CHAT_SCALE) + 8;
			if( i % 2 == 0 ) Theme.rect(bgRow, 0, 0, 990, h - 2, 0xFFFFFF, 0.04);
			y += h;
			if( h > maxH ) maxH = h;
		}
		admCheatList.itemH = maxH;
		admCheatList.contentH = y;
		admCheatList.done();
	}

	/** Pausa > Opciones del multijugador, campo Puerto del anfitrion: su servidor escucha en el nuevo (GameServer.setPort) */
	function changeHostPort( text : String ) {
		if( mp == null || mp.server == null ) return;
		var p = Std.parseInt(StringTools.trim(text));
		if( p == null || p <= 0 || p > 65535 ) {
			showToast(Lang.t("mp.server.bad"));
			return;
		}
		var err = mp.server.setPort(p);
		if( err != null ) {
			showToast(Lang.t("mp.port.fail").split("%n%").join("" + p).split("%e%").join(err), 6);
			return;
		}
		Settings.hostPort = p;
		Settings.save();
		showToast(Lang.t("mp.port.changed").split("%n%").join("" + p), 4);
	}

	/** las filas de Opciones multijugador, en su orden: "p" + id de un jugador, "b" + uid de un prohibido (reopenMpOptions) */
	var mpOptionKeys = new Array<String>();

	/**
	 * Opciones multijugador otra vez, con lo que dice el servidor (tras una accion). Sigue elegido el mismo jugador (o el mismo
	 * control de debajo) y la lista no se mueve: antes el foco volvia a la primera fila y, al mover el raton, saltaba a la de
	 * debajo del puntero
	 */
	function reopenMpOptions() {
		if( currentName != "mpoptions" ) return;
		var old = Std.downcast(screens.get("mpoptions"), ServerListScreen);
		var oldKeys = mpOptionKeys;
		screens.remove("mpoptions");
		if( old != null ) old.remove();
		show("mpoptions");
		var s = Std.downcast(current, ServerListScreen);
		if( old == null || s == null ) return;
		var f = old.focus < old.rows.length ? mpOptionKeys.indexOf(oldKeys[old.focus]) : s.rows.length + old.focus - old.rows.length;
		// su fila ya no esta (expulsado, readmitido): la que queda en su sitio
		if( f < 0 && old.focus < old.rows.length && s.rows.length > 0 ) f = Std.int(Math.min(old.focus, s.rows.length - 1));
		s.top = Std.int(Math.max(0, Math.min(old.top, s.rows.length - s.VISIBLE)));
		if( f >= 0 && f < s.widgets.length ) s.setFocus(f);
		s.layout();
		s.holdHover();
	}

	/** derechos en el planeta en el que se juega (SPlanetData, SRights): con ROwner, Acceso al planeta en el ordenador de a bordo */
	var mpRights = 0;
	/** en el planeta en el que se juega no se pierde el equipo: el principal de otro jugador con su sauvegarde encendida (SSharedKeep) */
	var mpSharedKeep = false;
	/** accesos del planeta propio que se esta mirando (SAccess) */
	var accessState : { pid : Int, serverVisit : Bool, guests : Array<NetGuest> };
	var accessPid = -1;
	var accessName = "";
	/** Volver de la pantalla de accesos: al ordenador de a bordo, o a Liberar una licencia si se abrio desde alli */
	var accessBack : Void -> Void;
	/** los conectados (ids de sesion) de la pantalla de accesos: si entra o sale alguien se piden otra vez (SAccess dice que
	    invitados estan conectados) */
	var accessShown = "";
	/** SAccess llegado con una pregunta abierta encima de la pantalla: se rehace al cerrarla */
	var accessDirty = false;

	/**
	 * Ordenador de a bordo > Acceso al planeta, o Liberar una licencia > Accesos (anadido del port): pide los accesos del planeta
	 * pid al servidor y los ensena. back: adonde se vuelve (el ordenador si no se dice)
	 */
	function openAccess( pid : Int, name : String, ?back : Void -> Void ) {
		if( mp == null || !mp.isPlaying() ) return;
		accessPid = pid;
		accessName = name;
		accessBack = back != null ? back : showComputer;
		accessState = null;
		mp.client.send(CGetAccess(pid));
		reopenAccess(true);
	}

	/** la pantalla de accesos con lo ultimo que ha llegado (SAccess), con el foco donde estaba */
	function reopenAccess( force = false ) {
		if( !force && currentName != "mpaccess" ) return;
		if( !force && modal != null && modal.parent != null ) {
			accessDirty = true;
			return;
		}
		accessDirty = false;
		var old = screens.get("mpaccess");
		var focus = old != null && !force ? old.focus : 0;
		var top = old != null && !force && Std.isOfType(old, ServerListScreen) ? cast(old, ServerListScreen).top : 0;
		screens.remove("mpaccess");
		if( old != null ) old.remove();
		show("mpaccess");
		if( top > 0 && Std.isOfType(current, ServerListScreen) ) keepTop(cast current, top);
		if( focus > 0 && current != null && current.widgets.length > 0 ) current.setFocus(Std.int(Math.min(focus, current.widgets.length - 1)));
	}

	/** los demas jugadores conectados, por su pseudo */
	function otherPlayers() : Array<NetPlayer> {
		var l = [for( p in mp.players ) if( p.id != mp.myId ) p];
		l.sort((a, b) -> Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
		return l;
	}

	/**
	 * Acceso a un planeta propio (anadido del port; cambio: antes habia que abrirlo, elegir un papel en otra ventana y repartir lo
	 * que podian hacer los visitantes, y una invitacion con el planeta cerrado no servia de nada). Una fila por jugador: los
	 * invitados (tambien los desconectados) y los demas conectados. Un clic en la fila da el acceso, o lo quita con
	 * confirmacion; al lado, ceder el titulo a un conectado (el principal no). Los invitados construyen, rompen y fabrican como el
	 * propietario; un gestionnaire puede dejar que todo el servidor venga a mirar. Abandonar esta en el mapa
	 */
	function buildMpAccess() : Screen {
		var s = new ServerListScreen(ui);
		// el juego sigue detras (multijugador), sin su ayuda encima
		hud.visible = false;
		msgText.visible = false;
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 30, 1060, 660, Theme.PANEL, 0.96);
		Theme.rect(bg, 110, 30, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("mp.access.title").split("%name%").join(accessName), 2.8, Theme.TEXT, 0, 44);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var back = new Button(s, Lang.t("back"), 300, 48);
		var leave = function() accessBack();
		back.onActivate = leave;
		s.onBack = leave;
		var a = accessState;
		if( a == null || a.pid != accessPid || mp == null ) {
			var w = Theme.text(s, Lang.t("mp.status.wait"), 2.0, Theme.DIM, 0, 300);
			w.x = (W - w.textWidth * w.scaleX) * 0.5;
			s.add(back, (W - 300) * 0.5, 620);
			return s;
		}
		var pid = a.pid;
		var main = Licenses.isMain(universe(), pid);
		var manager = mp.isManager();
		s.listY = manager ? 170 : 114;
		s.VISIBLE = 4;
		// las filas son los primeros widgets (ServerListScreen.setFocus las desplaza por su indice)
		var others = otherPlayers();
		accessShown = [for( p in others ) p.id].join(",");
		var rows : Array<{ row : ServerRow, id : Int }> = [];
		function addRow( name : String, guest : Bool, id : Int, pub : String ) {
			var acts = [guest ? "remove" : "give"];
			if( id > 0 && !main ) acts.push("transfer");
			var row = new ServerRow(s, name, Lang.t(guest ? "mp.access.has" : "mp.access.none"), acts, false, 250);
			s.rows.push(row);
			s.add(row, s.listX, s.listY);
			rows.push({ row : row, id : id });
			row.onAction = function( act ) {
				if( mp == null ) return;
				switch( act ) {
				case "give":
					mp.client.send(CInvite(pid, id));
				case "remove":
					askConfirm(s, Lang.t("mp.access.remove.ask").split("%n%").join(name), "", Theme.DANGER, function() if( mp != null ) mp.client.send(CRemoveGuest(pid, pub)));
				case "transfer":
					askConfirm(s, Lang.t("mp.access.transfer.ask").split("%n%").join(name), "", Theme.DANGER, function() {
						if( mp != null ) mp.client.send(CTransfer(pid, id));
						accessBack();
					});
				}
			};
		}
		for( g in a.guests ) addRow(g.name, true, g.id, g.pub);
		for( p in others ) if( !Lambda.exists(a.guests, g -> g.id == p.id) ) addRow(p.name, false, p.id, "");
		s.layout();
		if( rows.length == 0 ) {
			var none = Theme.text(s, Lang.t("mp.access.nobody"), 2.0, Theme.DIM, 0, 330);
			none.x = (W - none.textWidth * none.scaleX) * 0.5;
		}
		if( manager ) {
			var sv = new CheckBox(s, Lang.t("mp.access.servervisit"), a.serverVisit, 510, 48);
			s.add(sv, 130, 104);
			sv.onChange = function( v ) if( mp != null ) mp.client.send(CAccess(pid, v));
		}
		s.add(back, (W - 300) * 0.5, 620);
		// al dia en cada imagen: quien esta en el planeta o desconectado; si entra o sale alguien, la lista se pide otra vez
		var place = mp.myName + "|" + pid;
		function tick( _ : Float ) {
			if( mp == null ) return;
			if( accessDirty && (modal == null || modal.parent == null) ) {
				reopenAccess();
				return;
			}
			var ids = [for( p in otherPlayers() ) p.id].join(",");
			if( ids != accessShown ) {
				accessShown = ids;
				mp.client.send(CGetAccess(pid));
			}
			for( r in rows ) {
				var p = r.id > 0 ? mp.players.get(r.id) : null;
				if( p == null ) r.row.setInfo(Lang.t("mp.access.offline"), Theme.DIM);
				else if( p.place == place ) r.row.setInfo(Lang.t("mp.access.here"), Theme.ACCENT);
				else r.row.setInfo("", Theme.DIM);
			}
		}
		tick(0);
		s.onTick = tick;
		return s;
	}

	/**
	 * Este juego deja la partida multijugador (Menu principal, Salir, cerrar la ventana): lo ultimo que dice (mpSendLast) y
	 * MultiSession.close (CBye; si hospeda, su servidor lee lo ultimo, avisa a los demas con RServerStop y se para guardandolo todo)
	 * y lo de la sesion que queda en el juego. Cambio del port: antes solo endMulti la cerraba, y tras Menu principal seguia viva
	 */
	function closeMulti() {
		if( mp == null ) return;
		// lo ultimo que dice el juego, antes de la despedida (el servidor guarda la partida el mismo)
		mpSendLast();
		var m = mp;
		mp = null;
		m.close();
		mpCleanup();
	}

	/** lo que queda de la sesion ya cerrada (closeMulti, endMulti): lo guardado para el planeta, los derechos, los kubes del
	    servidor, la espera y la pregunta abierta (la del tutorial mandaria con mp nulo) */
	function mpCleanup() {
		mpHeld = [];
		mpRights = 0;
		mpSharedKeep = false;
		foreignStale = false;
		EditorKubes.useLocal();
		closeWaiting();
		if( modal != null ) {
			if( modal.parent != null ) modal.remove();
			modal = null;
			if( current != null ) current.active = true;
		}
	}

	/** la conexion se ha acabado (cerrada, rechazada, expulsado): al menu Multijugador con el motivo; con contrasena se pide */
	function endMulti() {
		var key = mp.ended, reason = mp.endReason, here = mp.closedHere;
		var m = mp;
		mp = null;
		m.close();
		mpCleanup();
		// cargando un planeta (o la nodriza): el mundo a medio hacer se deja (antes quedaba entero en memoria en cada corte)
		if( loadWorld != null || loadShip != null || loadSteps.length > 0 ) {
			if( loadShip != null ) loadShip.dispose();
			if( loadWorld != null ) loadWorld.dispose();
			loadShip = null;
			loadWorld = null;
			loadSteps = [];
		}
		if( game != null || explorer != null || state != Menu ) {
			if( explorer != null ) {
				explorer.dispose();
				explorer = null;
				dim.visible = true;
			}
			spaceInfo = null;
			space = null;
			pendingLand = null;
			// un mapa pedido (startExplorer) que aun no se ha empezado a hacer: ya no hay partida
			pendingExplorer = 0;
			takeoffSave = 0;
			if( game != null ) leaveGame();
			ui.removeChildren();
			screens = new Map();
			bgStart();
			hud.visible = false;
			msgText.visible = false;
			state = Menu;
		}
		// la sesion puede acabar en plena partida (expulsado, servidor parado, la misma identidad en otro sitio): el raton seguia
		// capturado (y los close* de leaveGame lo vuelven a capturar mientras state es Playing), sin cursor en los menus
		if( chatBox != null && chatBox.typing ) chatBox.close();
		captureMouse(false);
		// pruebas: el guion sigue en los menus (como tras su orden menu)
		if( dev != null ) @:privateAccess dev.inMenu = true;
		show(#if web "main" #else "multi" #end);
		if( reason == RPassword && joining != null ) {
			askPassword(joining);
			return;
		}
		// sin hacer nada (ServerIdle): una ventana que espera al jugador (vuelve mas tarde, un aviso abajo ya no estaria) y con que
		// volver a entrar; nunca se vuelve a conectar solo
		if( reason == RIdle && joining != null ) {
			var back = joining;
			askConfirm(current, Lang.t("mp.idle.title"), Lang.t("mp.idle.text").split("%t%").join(idleTime(Std.parseInt(m.endDetail))), Theme.DANGER,
				function() joinServer(back), null, null, Lang.t("mp.idle.rejoin"), Lang.t("back"));
			return;
		}
		// cerrada desde aqui (Cancelar): sin aviso; cortada (servidor apagado, firma, red, anfitrion caido): "Conexion cerrada"
		#if web
		// navegador: el servidor de Eternaltwin solo se para para reiniciarse (una version nueva); cortada sin aviso, seguramente tambien
		if( key == "mp.refuse." + (RServerStop : Int) ) key = "web.restart";
		else if( key == "mp.closed" ) key = "web.closed";
		#end
		if( !here ) showToast(Lang.t(key), 10);
	}

	/** un tiempo de la inactividad (ServerIdle, en segundos) para el jugador: "15 min", o "20 s" si es corto (pruebas) */
	static function idleTime( secs : Null<Int> ) : String {
		if( secs == null || secs <= 0 ) secs = ServerIdle.MINUTES * 60;
		return secs >= 60 ? Lang.t("adm.minutes").split("%n%").join("" + Math.round(secs / 60)) : secs + " s";
	}

	function askPassword( e : SavedServer ) {
		var parent = current;
		if( modal != null && modal.parent != null ) return;
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		// el nombre del servidor (32 letras) en el titulo: mas pequeno si no cabe en el panel y, si aun no, en dos lineas (el panel
		// crece por abajo)
		var t = Theme.text(m, Lang.t("mp.password.title").split("%name%").join(e.name), 2.2, Theme.TEXT, 0, 246);
		var more = Std.int(Theme.fitWidth(t, 640, 1.6));
		t.x = t.maxWidth != null ? (W - 640) * 0.5 : (W - t.textWidth * t.scaleX) * 0.5;
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 290, 220, 700, 260 + more, Theme.PANEL, 1);
		Theme.rect(bg, 290, 220, 700, 4, Theme.ACCENT);
		var pw = new TextField(m, Lang.t("mp.password"), "", 620, 54, 380);
		pw.maxLen = 64;
		var cancel = new Button(m, Lang.t("cancel"), 250, 52);
		var ok = new Button(m, Lang.t("accept"), 250, 52);
		m.add(pw, 330, 300 + more);
		m.add(cancel, 380, 390 + more);
		m.add(ok, 650, 390 + more);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		var accept = function() {
			var p = pw.text;
			m.remove();
			parent.active = true;
			joinServer(e, p);
		};
		pw.onEnter = accept;
		ok.onActivate = accept;
		cancel.onActivate = close;
		m.onBack = close;
		m.setFocus(0);
		pw.startTyping();
		modal = m;
	}

	/** Crear una partida: desde una partida guardada (o una nueva) y las opciones del servidor; se juega en cuanto esta */
	function askCreate( parent : Screen ) {
		if( modal != null && modal.parent != null ) return;
		parent.active = false;
		var saves = SaveData.list();
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 250, 70, 780, 580, Theme.PANEL, 1);
		Theme.rect(bg, 250, 70, 780, 4, Theme.ACCENT);
		var t = Theme.text(m, Lang.t("mp.create.title"), 2.4, Theme.TEXT, 0, 92);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var from = new Selector(m, Lang.t("mp.create.from"), [Lang.t("mp.create.newgame")].concat([for( i in saves ) i.name]), 700, 50);
		if( saves.length > 0 ) from.index = 1;
		var name = new TextField(m, Lang.t("mp.create.name"), Lang.t("mp.create.default").split("%n%").join(Settings.myPseudo()), 700, 50, 330);
		name.maxLen = Msg.SERVER_NAME_MAX;
		var port = new TextField(m, Lang.t("mp.create.port"), "" + hostPortFor(saves.length > 0 ? saves[0] : null), 700, 50, 200);
		port.maxLen = 5;
		// el puerto de la partida elegida (el de su servidor si ya se hospedo), si no el ultimo con el que se hospedo
		from.onChange = function( i ) port.text = "" + hostPortFor(i == 0 ? null : saves[i - 1]);
		var pw = new TextField(m, Lang.t("mp.create.password"), "", 700, 50, 250);
		pw.maxLen = 64;
		var lan = new CheckBox(m, Lang.t("mp.create.lan"), true, 700, 50);
		var upnp = new CheckBox(m, Lang.t("mp.create.upnp"), false, 700, 50);
		var drop = new CheckBox(m, Lang.t("deathdrop.option"), true, 700, 50);
		var err = Theme.text(m, "", 1.5, Theme.DANGER, 290, 548);
		var cancel = new Button(m, Lang.t("cancel"), 250, 52);
		var ok = new Button(m, Lang.t("mp.create.go"), 250, 52);
		var y = 140;
		for( w in ([from, name, port, pw, lan, upnp, drop] : Array<Widget>) ) {
			m.add(w, 290, y);
			y += 56;
		}
		m.add(cancel, 380, 580);
		m.add(ok, 650, 580);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		ok.onActivate = function() {
			var p = Std.parseInt(StringTools.trim(port.text));
			if( p == null || p <= 0 || p > 65535 ) {
				err.text = Lang.t("mp.server.bad");
				return;
			}
			var start = function( info : SaveInfo ) hostSave(info, StringTools.trim(name.text), p, pw.text, lan.checked, upnp.checked, drop.checked);
			var listed = from.index == 0 ? null : saves[from.index - 1];
			if( listed == null ) {
				// partida nueva de aventura, guardada ya para que la partida multijugador sea suya
				var info = TutoSetup.newGame(defaultGameName(), randomSeed(), false);
				info.dropOnDeath = drop.checked;
				SaveData.write(info, null);
				close();
				start(info);
				return;
			}
			// ya tiene servidor: se sigue con la partida del servidor
			if( hasServer(listed) ) {
				close();
				start(listed);
				return;
			}
			// la lista solo tiene meta.json (SaveData.list): la partida entera, la que pasa al servidor
			var info = listed.unreadable != null ? null : SaveData.read(listed.id);
			if( info == null ) {
				err.text = Lang.t("save.unreadable") + ": " + (listed.unreadable != null ? listed.unreadable : SaveData.lastError);
				return;
			}
			// bloques que esta version no conoce (UnknownBlocks): en solo se guardan por su nombre, el servidor no tendria donde
			var unknown = UnknownBlocks.total(UnknownBlocks.count(info));
			if( unknown > 0 ) {
				err.text = Lang.t("mp.create.unknown").split("%n%").join("" + unknown);
				return;
			}
			close();
			// de un generador anterior o mas reciente: los mismos avisos que al abrirla en solo (playSave)
			generatorWarnings(parent, info, function() start(info));
		};
		cancel.onActivate = close;
		m.onBack = close;
		m.setFocus(0);
		modal = m;
	}

	/** una partida guardada que ya tiene servidor (se creo una partida multijugador con ella): su servidor, sin red */
	function playServerSave( info : SaveInfo ) {
		if( mp != null ) return;
		var m = try MultiSession.host(serverDir(info), 0, "127.0.0.1", null, info.creative != true) catch( e : Dynamic ) {
			showToast(Lang.t("mp.create.fail").split("%e%").join(Std.string(e)), 6);
			return;
		};
		joining = null;
		tutoAsked = true;
		m.autoNewGame = false;
		startMulti(m);
		showWaiting(Lang.t("mp.connecting"));
	}

	/** multijugador con otros (o que puede haberlos): el mundo no se para en la pausa ni en los menus; sin red, como en solo */
	function mpLive() return mp != null && (mp.server == null || mp.server.listening);

	/** el servidor de una partida guardada esta a su lado: saves/<id>.serveur */
	static function serverDir( info : SaveInfo ) return SaveData.serverDir(info.id);

	/**
	 * la partida guardada ya tiene servidor: se creo una partida multijugador con ella y alguien entro (ServerFiles.hasPlayers).
	 * Cambio del port: antes contaba la carpeta, y la que dejaba un hospedaje con el puerto ocupado tapaba la partida con un mundo
	 * vacio (al hospedarla otra vez o al continuarla) y avisaba al borrarla de una partida multijugador que no existia; una carpeta
	 * sin jugadores se toma como la primera vez, la partida pasa al servidor
	 */
	public static function hasServer( info : SaveInfo ) return ServerFiles.hasPlayers(serverDir(info));

	/** puerto para hospedar info: el de su servidor (serveur.json) si ya se hospedo, si no el ultimo usado (Settings.hostPort) */
	static function hostPortFor( info : SaveInfo ) : Int {
		if( info != null ) {
			var o : Dynamic = try haxe.Json.parse(sys.io.File.getContent(serverDir(info) + "/serveur.json")) catch( e : Dynamic ) null;
			if( o != null && Std.isOfType(o.port, Int) && o.port > 0 && o.port < 65536 ) return o.port;
		}
		return Settings.hostPort;
	}

	/**
	 * hospedar la partida guardada info (la primera vez su partida pasa al servidor, leida entera; despues sigue la del servidor).
	 * Sus kubes del editor van por su archivo (EditorKubes.encodeForServer), antes de que el servidor cargue los suyos en los mismos
	 * bloques (ServerKubes)
	 */
	function hostSave( info : SaveInfo, name : String, port : Int, password : String, lan : Bool, upnp : Bool, drop : Bool ) {
		if( mp != null ) return;
		var dir = serverDir(info);
		var fresh = !hasServer(info);
		var record = fresh ? EditorKubes.encodeForServer(info) : null;
		sys.FileSystem.createDirectory(dir);
		// las opciones antes de escuchar (la red local se abre o no al empezar)
		var m = try {
			var files = new ServerFiles(dir);
			var o = files.options;
			o.name = name != "" ? name : info.name;
			o.port = port;
			o.lanVisible = lan;
			o.upnp = upnp;
			o.deathDrop = drop;
			files.saveOptions();
			files.setPassword(password);
			Settings.hostPort = port;
			Settings.save();
			MultiSession.host(dir, port, "0.0.0.0", record, info.creative != true);
		} catch( e : Dynamic ) {
			// la primera vez no queda la carpeta de un servidor que no ha empezado (cambio del port)
			if( fresh ) SaveData.deleteServer(info.id);
			if( Std.isOfType(e, MultiSession.PortUnavailable) ) showToast(Lang.t("mp.create.busy").split("%n%").join("" + port), 6);
			else showToast(Lang.t("mp.create.fail").split("%e%").join(Std.string(e)), 6);
			return;
		};
		joining = null;
		tutoAsked = true;
		m.autoNewGame = false;
		startMulti(m);
		showWaiting(Lang.t("mp.connecting"));
	}
	/** Editor de kubes (anadido del port): Esc o Volver regresan al menu principal; al entrar otra vez sigue el mismo kube */
	function buildKubes() : Screen {
		var k = new KubeEditor(ui, atlas);
		k.onClose = function() show("main");
		#if web
		k.onGallery = function() openKubeGallery(k);
		#end
		return k;
	}

	#if web
	/** la galeria de kubes de Eternaltwin desde el editor (KubeGalleryWindow), encima de el como askKubeInvite */
	function openKubeGallery( k : KubeEditor ) {
		if( modal != null && modal.parent != null ) return;
		k.refreshView();
		k.active = false;
		modal = new KubeGallery.KubeGalleryWindow(ui, k, function() k.active = true);
	}
	#end

	/** invitacion del Discord de Galaxy55 (askKubeInvite) */
	static inline var DISCORD = "https://discord.gg/7GG3NT3bQz";

	/** Menu principal > Editor de kubes: el editor y, encima, la primera vez, la invitacion a mandar los kubes al Discord (en la
	    version web con cuenta, a la galeria de Eternaltwin) (Settings.kubeInvited). Los guiones de prueba (Dev) entran sin ella, como sin la eleccion de idioma, salvo despues de la
	    orden kubeinvite */
	function openKubes() {
		show("kubes");
		if( (dev == null || dev.kubeInvite) && !Settings.kubeInvited ) askKubeInvite(current);
	}

	/**
	 * Ventana al entrar en el editor de kubes (como askConfirm): que se hagan muchos y se manden al Discord de Galaxy55, que hacen
	 * falta para las novedades del juego y que se recompensa a quien los manda. A dibujar (con el foco), Esc o Volver la cierran
	 * y dejan el editor; Ir al Discord abre la invitacion (navegador del sistema; en la version web, otra pestana) y la cierra
	 * tambien.
	 */
	function askKubeInvite( parent : Screen ) {
		if( modal != null && modal.parent != null ) return;
		// una sola vez: al volver a entrar en el editor ya no sale
		Settings.kubeInvited = true;
		Settings.save();
		// detras se ve el editor: su lienzo y su vista previa, que update no pinta mientras la ventana esta abierta
		var k = Std.downcast(parent, KubeEditor);
		if( k != null ) k.refreshView();
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		var x = 260, y = 190, w = 760, h = 340;
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, x, y, w, h, Theme.PANEL, 1);
		Theme.rect(bg, x, y, w, 4, Theme.ACCENT);
		// la version web con cuenta manda los kubes a la galeria de Eternaltwin (KubeGallery), no al Discord
		var url = DISCORD, text = "kube.invite.text", go2 = "kube.invite.join";
		#if web
		if( KubeGallery.enabled() ) {
			url = js.Browser.location.origin + KubeGallery.PAGE;
			text = "kube.invite.gallery";
			go2 = "kube.gallery.open";
		}
		#end
		// titulo, texto y la direccion a la vista (por si el navegador no se abre), centrados encima de los botones
		var t = Theme.text(m, Lang.t("kube.invite.title"), 2.6, Theme.ACCENT);
		var n = Theme.text(m, Lang.t(text), 1.8, Theme.TEXT);
		var link = Theme.text(m, url.substr(url.indexOf("//") + 2), 1.6, Theme.CYAN);
		var lines = [t, n, link], gaps = [22, 18, 0], tall = 0.;
		for( i in 0...lines.length ) {
			var l = lines[i];
			l.x = x + 30;
			l.maxWidth = (w - 60) / l.scaleX;
			l.textAlign = Center;
			tall += l.textHeight * l.scaleY + gaps[i];
		}
		var ty = y + 4 + (h - 4 - 96 - tall) * 0.5;
		for( i in 0...lines.length ) {
			lines[i].y = ty;
			ty += lines[i].textHeight * lines[i].scaleY + gaps[i];
		}
		var go = new Button(m, Lang.t("kube.invite.go"), 320, 52);
		var join = new Button(m, Lang.t(go2), 320, 52);
		m.add(go, x + 50, y + h - 80);
		m.add(join, x + w - 370, y + h - 80);
		m.setFocus(0);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		go.onActivate = close;
		m.onBack = close;
		join.onActivate = function() {
			openLink(url);
			close();
		};
		modal = m;
	}

	/** abre una direccion fuera del juego: en el navegador del sistema o, en la version web, en otra pestana (desde el clic o la
	    tecla, que si no el navegador la bloquea) */
	function openLink( url : String ) {
		#if web
		js.Browser.window.open(url, "_blank", "noopener");
		#else
		systemOpen(url);
		#end
	}

	/**
	 * Abre una direccion, un archivo o una carpeta con el programa del sistema, sin consola ni esperar a que se cierre: explorer en
	 * Windows, open en macOS, xdg-open en Linux (openLink, Abrir la carpeta del editor de kubes). Antes la carpeta no tenia el de
	 * macOS (xdg-open no existe alli: no se abria nada)
	 */
	public static function systemOpen( target : String ) {
		var cmd = switch( Sys.systemName() ) {
			case "Windows": "explorer";
			case "Mac": "open";
			default: "xdg-open";
		};
		try new sys.io.Process(cmd, [target]) catch( e : Dynamic ) {}
	}

	function randomSeed() : Int return 1 + Std.random(999999);

	/** nombre por defecto de una partida nueva: "Partida N" con N = partidas + 1, o el siguiente que no tenga ya otra partida */
	function defaultGameName() : String {
		var names = [for( i in SaveData.list() ) i.name];
		var n = names.length + 1;
		inline function name( n : Int ) return StringTools.replace(Lang.t(#if web "web.solo.name" #else "newgame.name" #end), "%n%", "" + n);
		while( names.indexOf(name(n)) >= 0 ) n++;
		return name(n);
	}

	/** Nueva partida: nombre y modo; en creativo tambien bioma y tamano, en aventura si se juega el tutorial; Personalizar abre
	    la semilla y las opciones de la partida (askCustom). Las filas del otro modo se ocultan y se desactivan (el foco las salta) y
	    el panel cambia de alto. */
	function buildNew() : Screen {
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		var title = Theme.text(s, Lang.t(#if web "web.solo.new" #else "newgame.title" #end), 3.2, Theme.TEXT);
		var x = (W - 560) * 0.5;
		#if web
		// navegador: que quede claro que este mundo es solo para uno
		var soloWarn = Theme.text(s, Lang.t("web.solo.note"), 1.4, Theme.ACCENT);
		#end
		var defName = defaultGameName();
		nName = new TextField(s, Lang.t("name"), defName, 560, 54, 340);
		// la semilla ya no esta siempre a la vista: sale al azar y se cambia en Personalizar, con la opcion del equipo
		nSeed = "" + randomSeed();
		nDrop = true;
		nCustom = new InfoButton(s, Lang.t("custom"), 560);
		nCustom.onActivate = function() askCustom(s);
		refreshCustom();
		nMode = new Selector(s, Lang.t("mode"), [Lang.t("mode.adventure"), Lang.t("mode.creative")]);
		var names = [Lang.t("biome.random")];
		for( b in BIOMES ) names.push(Lang.t("biome." + b));
		nBiome = new Selector(s, Lang.t("biome"), names);
		nSize = new Selector(s, Lang.t("size"), [Lang.t("size.small"), Lang.t("size.normal"), Lang.t("size.large")]);
		nSize.index = 0;
		nTutorial = new Selector(s, Lang.t("tutorial"), [Lang.t("yes"), Lang.t("no")]);
		var create = new Button(s, Lang.t(#if web "web.solo.create" #else "create" #end), 560);
		var back = new Button(s, Lang.t("back"), 560);
		var all : Array<Widget> = [nName, nMode, nBiome, nSize, nTutorial, nCustom, create, back];
		for( w in all ) s.add(w, x, 0);
		var layout = function() {
			var creative = nMode.index == 1;
			for( w in [nBiome, nSize] ) w.visible = w.enabled = creative;
			nTutorial.visible = nTutorial.enabled = !creative;
			var rows : Array<Widget> = creative ? [nName, nMode, nBiome, nSize, nCustom] : [nName, nMode, nTutorial, nCustom];
			var h = 290 + rows.length * 66 #if web + 34 #end;
			drawPanel(bg, title, 760, h);
			var y = (H - h) * 0.5 + 120;
			#if web
			soloWarn.x = (W - soloWarn.textWidth * soloWarn.scaleX) * 0.5;
			soloWarn.y = y - 30;
			y += 14;
			#end
			for( i in 0...rows.length ) rows[i].y = y + i * 66;
			create.y = y + rows.length * 66 + 16;
			back.y = create.y + 66;
		};
		nMode.onChange = function(_) layout();
		layout();
		create.onActivate = function() {
			#if web
			if( SaveData.list().length >= MAX_SAVES ) {
				showToast(saveLimitText());
				return;
			}
			#end
			var seed = Std.parseInt(nSeed);
			if( seed == null || seed <= 0 ) seed = randomSeed();
			var biome = nBiome.index == 0 ? BIOMES[seed % BIOMES.length] : BIOMES[nBiome.index - 1];
			var name = StringTools.trim(nName.text);
			if( name == "" ) name = defName;
			var creative = nMode.index == 1;
			startNewGame(name, seed, creative, !creative && nTutorial.index == 0, biome, nSize.index + 1, nDrop);
		};
		back.onActivate = function() show(#if web "load" #else "main" #end);
		s.onBack = function() show(#if web "load" #else "main" #end);
		return s;
	}

	#if web
	/** partidas en solo por cuenta en el juego web (el servidor de Eternaltwin tampoco acepta mas) */
	public static inline var MAX_SAVES = 3;

	static function saveLimitText() return StringTools.replace(Lang.t("web.savelimit"), "%n%", "" + MAX_SAVES);
	#end

	/** a la derecha del boton Personalizar: nada si no se cambia la opcion; desmarcada, que el equipo se conserva (la semilla no) */
	function refreshCustom() {
		nCustom.setValue(nDrop ? "" : Lang.t("custom.kept"));
	}

	/**
	 * Nueva partida > Personalizar (anadido del port): la semilla del mundo (vacia o 0 = otra al azar al crear) y la opcion de dejar
	 * el equipo en el suelo al morir y con Mayus+K (DeathDrops), marcada si no se cambia. Aceptar las deja en el formulario.
	 */
	function askCustom( parent : Screen ) {
		if( modal != null && modal.parent != null ) return;
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 290, 190, 700, 340, Theme.PANEL, 1);
		Theme.rect(bg, 290, 190, 700, 4, Theme.ACCENT);
		var t = Theme.text(m, Lang.t("custom.title"), 2.4, Theme.TEXT, 0, 218);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var seed = new TextField(m, Lang.t("seed"), nSeed, 620, 54, 250);
		seed.numeric = true;
		seed.maxLen = 9;
		var drop = new CheckBox(m, Lang.t("deathdrop.option"), nDrop, 620, 54);
		var cancel = new Button(m, Lang.t("cancel"), 250, 52);
		var ok = new Button(m, Lang.t("accept"), 250, 52);
		m.add(seed, 330, 276);
		m.add(drop, 330, 342);
		m.add(cancel, 380, 440);
		m.add(ok, 650, 440);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		ok.onActivate = function() {
			nSeed = seed.text;
			nDrop = drop.checked;
			refreshCustom();
			close();
		};
		cancel.onActivate = close;
		m.onBack = close;
		m.setFocus(0);
		// el modal se actualiza desde update()
		modal = m;
	}

	/**
	 * Empieza una partida nueva (formulario de Nueva partida). Creativo: en la nave, sobre el planeta del bioma y tamano elegidos.
	 * Aventura: en el espacio, en el sistema 0, con o sin el tutorial (TutoSetup.newGame: con el, su planeta es Terres Rouges
	 * pequeno). La eleccion del tutorial queda en la partida (SaveInfo.tutorial).
	 */
	public function startNewGame( name : String, seed : Int, creative : Bool, tutorial : Bool, biome : String, size : Int, dropOnDeath = true ) {
		// una sesion multijugador aun viva: la partida en solo se jugaria con su servidor (NetGame, writeSave) y no en su archivo
		closeMulti();
		if( !creative ) {
			startAdventure(name, seed, tutorial, dropOnDeath);
			return;
		}
		var info = SaveData.create(name, seed, biome, size, true);
		info.dropOnDeath = dropOnDeath;
		startGame(info);
	}

	/** Partidas guardadas (Continuar): jugar, modificar o borrar cada una */
	function buildLoad() : Screen {
		var s = new LoadScreen(ui);
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 50, 1060, 620, Theme.PANEL, 0.94);
		Theme.rect(bg, 110, 50, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t(#if web "web.solo.title" #else "load.title" #end), 3.2, Theme.TEXT, 0, 72);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var saves = SaveData.list();
		for( info in saves ) {
			var row = new SaveRow(s, info);
			s.rows.push(row);
			s.add(row, s.listX, s.listY);
			var inf = info;
			row.onAction = function( a ) switch( SaveRow.ACTIONS[a] ) {
				case "edit": askEdit(s, inf);
				case "delete": askDelete(s, inf);
				default: playSave(s, inf);
			};
		}
		s.layout();
		var back = new Button(s, Lang.t("back"), 300, 48);
		#if web
		// navegador: los mondes solitaires, con el boton para crear otro (gris con MAX_SAVES) y la nota de que son solo solitarios
		var note = Theme.text(s, soloNote(saves.length), 1.5, Theme.DIM, 0, 560);
		note.x = (W - note.textWidth * note.scaleX) * 0.5;
		var nw = new Button(s, Lang.t("web.solo.new"), 420, 48);
		nw.enabled = saves.length < MAX_SAVES;
		nw.onActivate = function() if( SaveData.list().length < MAX_SAVES ) show("new") else showToast(saveLimitText());
		s.add(nw, W * 0.5 - 370, 604);
		s.add(back, W * 0.5 + 70, 604);
		#else
		s.add(back, (W - 300) * 0.5, 604);
		#end
		back.onActivate = function() show("main");
		s.onBack = function() show("main");
		if( saves.length == 0 ) {
			var n = Theme.text(s, Lang.t(#if web "web.solo.none" #else "nosaves" #end), 2.2, Theme.DIM, 0, 320);
			n.x = (W - n.textWidth * n.scaleX) * 0.5;
		}
		return s;
	}

	/** vuelve a hacer la lista de partidas (tras modificar o borrar) desplazada como estaba y con el foco en la fila `at` (o en la
	    ultima que quede) */
	function reopenLoad( at : Int ) {
		var old = screens.get("load");
		var top = old != null ? cast(old, LoadScreen).top : 0;
		screens.remove("load");
		screens.remove("main");
		if( old != null ) old.remove();
		// navegador: la lista se queda aunque este vacia (tiene el boton de crear un monde solitaire)
		if( SaveData.list().length == 0 #if web && false #end ) {
			show("main");
			return;
		}
		show("load");
		var s = cast(current, LoadScreen);
		var max = s.rows.length - LoadScreen.VISIBLE;
		s.top = top < max ? top : max < 0 ? 0 : max;
		s.setFocus(at < s.rows.length ? at : s.rows.length - 1);
	}

	/**
	 * Jugar una partida de la lista (anadido del port): se lee entera (la lista solo tiene meta.json). Una partida de un
	 * generador anterior (SaveData.isOldGeneration) avisa cada vez que se abre: el terreno alrededor de lo construido puede no
	 * cuadrar. Si tiene bloques que esta version no conoce (UnknownBlocks: la guardo una version mas reciente), antes se avisa:
	 * se veran como bloques de remplazo y se guardan tal cual. Una de antes (.json) solo se migra si se juega (con No o Volver se
	 * queda como estaba). Una que no se puede leer no se abre.
	 */
	function playSave( parent : Screen, listed : SaveInfo ) {
		// una sesion multijugador aun viva: la partida en solo se jugaria con su servidor (NetGame, writeSave) y no en su archivo
		closeMulti();
		// multijugador: una partida que ya tiene servidor se juega con el, sin red (como en solo, el mundo se para en la pausa)
		if( hasServer(listed) ) {
			playServerSave(listed);
			return;
		}
		var info = listed.unreadable != null ? null : SaveData.peek(listed.id);
		function unreadable( why : String ) showToast(Lang.t("save.unreadable") + ": " + why, 6);
		if( info == null ) {
			unreadable(listed.unreadable != null ? listed.unreadable : SaveData.lastError);
			return;
		}
		function play() {
			var full = listed.legacy == true ? SaveData.read(listed.id) : info;
			if( full == null ) unreadable(SaveData.lastError) else startGame(full);
		}
		function unknown() {
			var r = UnknownBlocks.count(info);
			if( UnknownBlocks.total(r) == 0 ) play();
			else {
				// la version que la guardo, si se sabe (las partidas de antes de savedWith no la tienen)
				var by = info.savedWith != null ? Lang.t("unknown.version").split("%v%").join(info.savedWith) : Lang.t("unknown.newer");
				askConfirm(parent, Lang.t("unknown.ask").split("%n%").join("" + UnknownBlocks.total(r)), by + " " + Lang.t("unknown.warn"), Theme.DANGER, play);
			}
		}
		generatorWarnings(parent, info, unknown);
	}

	/**
	 * Avisos del generador cada vez que se abre una partida (Continuar / Volver): de un generador anterior (SaveData.isOldGeneration)
	 * o, anadido del port, de uno mas reciente que este (isNewerGeneration: la guardo una version mas nueva u otra linea del juego;
	 * antes se generaba sin decir nada con el de ahora). next: lo que sigue si se acepta
	 */
	function generatorWarnings( parent : Screen, info : SaveInfo, next : Void -> Void ) {
		function old() {
			if( SaveData.isOldGeneration(info) )
				askConfirm(parent, Lang.t("old.ask"), Lang.t("old.warn"), Theme.ACCENT, next, null, null, Lang.t("continue"), Lang.t("back"));
			else
				next();
		}
		if( SaveData.isNewerGeneration(info) )
			askConfirm(parent, Lang.t("newgen.ask"), Lang.t("newgen.warn"), Theme.DANGER, old, null, null, Lang.t("continue"), Lang.t("back"));
		else
			old();
	}
	/** aviso que se muestra al terminar de cargar la partida (playSave) */
	var loadToast : String;

	/**
	 * Continuar > Modificar (antes Renombrar): el nombre de la partida y sus opciones (dejar el equipo en el suelo, DeathDrops;
	 * marcada en las partidas de antes de la opcion). SaveData.edit no toca la fecha de guardado ni la miniatura. Intro en el nombre
	 * acepta; un nombre vacio deja el que tenia.
	 */
	function askEdit( parent : LoadScreen, info : SaveInfo ) {
		if( modal != null && modal.parent != null ) return;
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 290, 190, 700, 340, Theme.PANEL, 1);
		Theme.rect(bg, 290, 190, 700, 4, Theme.ACCENT);
		var t = Theme.text(m, Lang.t("edit.title"), 2.4, Theme.TEXT, 0, 218);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var field = new TextField(m, Lang.t("name"), info.name, 620, 54, 380);
		var drop = new CheckBox(m, Lang.t("deathdrop.option"), DeathDrops.enabled(info), 620, 54);
		var cancel = new Button(m, Lang.t("cancel"), 250, 52);
		var ok = new Button(m, Lang.t("accept"), 250, 52);
		m.add(field, 330, 276);
		m.add(drop, 330, 342);
		m.add(cancel, 380, 440);
		m.add(ok, 650, 440);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		var accept = function() {
			var name = StringTools.trim(field.text);
			if( name == "" ) name = info.name;
			if( name == info.name && drop.checked == DeathDrops.enabled(info) ) {
				close();
				return;
			}
			var at = parent.focus;
			var ok = SaveData.edit(info.id, name, drop.checked);
			m.remove();
			reopenLoad(at);
			// si no se pudo escribir se dice siempre, con el motivo (como saveGame)
			if( !ok ) showToast(Lang.t("save.edit.error") + ": " + SaveData.lastError, 8);
		};
		field.onEnter = accept;
		ok.onActivate = accept;
		cancel.onActivate = close;
		m.onBack = close;
		m.setFocus(0);
		field.startTyping();
		// el modal se actualiza desde update()
		modal = m;
	}

	/** ventana de confirmacion para borrar una partida */
	function askDelete( parent : LoadScreen, info : SaveInfo ) {
		if( modal != null && modal.parent != null ) return; // ya hay una ventana de confirmacion abierta
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		var t = Theme.text(m, Lang.t("delete.ask"), 2.4, Theme.TEXT, 0, 280);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var n = Theme.text(m, info.name, 2.0, Theme.CYAN, 0, 325);
		n.x = (W - n.textWidth * n.scaleX) * 0.5;
		// con su servidor (se creo una partida multijugador con ella): SaveData.delete lo borra tambien, con lo de los demas
		// jugadores; se avisa debajo del nombre y la ventana crece lo que haga falta
		var by = 390.;
		if( hasServer(info) ) {
			var w = Theme.text(m, Lang.t("delete.server"), 1.6, Theme.DANGER, 410, 365);
			w.maxWidth = 460 / w.scaleX;
			w.textAlign = Center;
			by = Math.max(by, 365 + w.textHeight * w.scaleY + 20);
		}
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 390, 250, 500, by + 80 - 250, Theme.PANEL, 1);
		Theme.rect(bg, 390, 250, 500, 4, Theme.DANGER);
		var no = new Button(m, Lang.t("no"), 210, 52);
		var yes = new Button(m, Lang.t("yes"), 210, 52);
		m.add(no, 410, by);
		m.add(yes, 640 + 10, by);
		m.setFocus(0);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		no.onActivate = close;
		m.onBack = close;
		yes.onActivate = function() {
			var at = parent.focus;
			SaveData.delete(info.id);
			m.remove();
			reopenLoad(at);
		};
		// el modal se actualiza desde update()
		modal = m;
	}
	var modal : Screen;

	/** confirmacion para pasar el tutorial: avisa de que el inventario, la nave y el planeta vuelven a empezar */
	function askSkip( parent : Screen ) {
		if( modal != null && modal.parent != null ) return;
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 340, 240, 600, 240, Theme.PANEL, 1);
		Theme.rect(bg, 340, 240, 600, 4, Theme.DANGER);
		var t = Theme.text(m, TutoText.get("skip.ask"), 2.4, Theme.TEXT, 0, 266);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var n = Theme.text(m, TutoText.get("skip.warn"), 1.8, Theme.DANGER, 360, 316);
		n.maxWidth = 560 / n.scaleX;
		n.textAlign = Center;
		var no = new Button(m, Lang.t("no"), 210, 52);
		var yes = new Button(m, Lang.t("yes"), 210, 52);
		m.add(no, 410, 400);
		m.add(yes, 640 + 10, 400);
		m.setFocus(0);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		no.onActivate = close;
		m.onBack = close;
		yes.onActivate = function() {
			m.remove();
			skipTutorial();
		};
		modal = m;
	}

	/** pasar el tutorial: la partida vuelve al espacio como si hubiera empezado sin el (TutoSetup.skip) */
	public function skipTutorial() {
		var info = game != null ? game.toInfo() : spaceInfo;
		if( !Tutorial.active(info) ) return;
		// multijugador: lo hace el servidor (ServerWorlds.skipTutorial), que manda la partida nueva (SRecord)
		if( mp != null && mp.isPlaying() ) {
			mapToast = TutoText.get("skipped");
			mp.client.send(CEcon(0, ESkipTutorial, "", 0));
			return;
		}
		TutoSetup.skip(info);
		if( explorer != null ) {
			explorer.dispose();
			explorer = null;
			dim.visible = true;
		}
		spaceInfo = null;
		space = null;
		takeoffSave = 0;
		if( game != null ) leaveGame();
		saveOnMap = true;
		mapToast = TutoText.get("skipped");
		startGame(info);
	}

	/** partida de aventura nueva: empieza en el espacio, con o sin tutorial (TutoSetup.newGame) */
	function startAdventure( name : String, seed : Int, tutorial : Bool, dropOnDeath = true ) {
		saveOnMap = true;
		var info = TutoSetup.newGame(name, seed, tutorial);
		info.dropOnDeath = dropOnDeath;
		startGame(info);
	}

	/** pruebas: partida de aventura nueva desde un guion (deja la que haya) */
	public function devNewGame( tutorial : Bool, seed : Int ) {
		if( explorer != null ) {
			explorer.dispose();
			explorer = null;
			dim.visible = true;
		}
		spaceInfo = null;
		space = null;
		takeoffSave = 0;
		if( game != null ) leaveGame();
		startAdventure("Prueba", seed, tutorial);
	}

	/** primera vez: elegir el idioma (cada boton en su propio idioma) */
	function buildFirstLang() : Screen {
		var s = panelFor(640, 420, "Language / Idioma / Langue");
		var x = (W - 540) * 0.5;
		var y = 230.;
		for( i in 0...Lang.CODES.length ) {
			var b = new Button(s, Lang.LABELS[i]);
			s.add(b, x, y + i * 62);
			b.onActivate = function() {
				Settings.lang = Lang.CODES[i];
				Lang.setCode(Settings.lang);
				Settings.firstRun = false;
				Settings.save();
				clearUi();
				show("main");
			};
		}
		s.setFocus(Lang.cur);
		return s;
	}

	static var OPTION_SECTIONS = ["general", "controls", "graphics", "interface", "chat"];

	/** Opciones: una lista de secciones (todo junto ya no cabia en 720 de alto) */
	function buildOptions() : Screen {
		var n = OPTION_SECTIONS.length;
		var s = panelFor(640, 160 + (n + 1) * 64, Lang.t("options.title"));
		var x = (W - 460) * 0.5;
		var y = (H - (160 + (n + 1) * 64)) * 0.5 + 110;
		for( i in 0...n ) {
			var sec = OPTION_SECTIONS[i];
			var b = new Button(s, Lang.t("options." + sec));
			b.onActivate = function() {
				// navegador: el plein ecran puede haber cambiado fuera del juego (Echap): la seccion se rehace con el de ahora
				#if web if( sec == "graphics" ) screens.remove("options.graphics"); #end
				show("options." + sec);
			};
			s.add(b, x, y + i * 64);
		}
		var back = new Button(s, Lang.t("back"));
		s.add(back, x, y + n * 64 + 10);
		var leave = function() {
			Settings.save();
			show(state == Paused ? "pause" : state == Exploring ? "mappause" : "main");
		};
		back.onActivate = leave;
		s.onBack = leave;
		return s;
	}

	/** Una seccion de Opciones: sus filas y Volver (a la lista de secciones) */
	function buildOptionsSection( sec : String ) : Screen {
		var rows : Array<Ui.Widget> = [];
		var onOff = [Lang.t("off"), Lang.t("on")];
		// el panel se dibuja con las filas ya hechas: su alto sale de cuantas son (Interfaz tiene cuatro y el panel se hacia para
		// tres: Volver salia por abajo)
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		var title = Theme.text(s, Lang.t("options." + sec).toUpperCase(), 3.2, Theme.TEXT);
		var x = (W - 660) * 0.5;
		inline function sel( key : String, v : Bool, set : Bool -> Void ) {
			var w = new Selector(s, Lang.t(key), onOff, 660);
			w.index = v ? 1 : 0;
			w.onChange = function(i) set(i == 1);
			rows.push(w);
		}
		switch( sec ) {
		case "general":
			var lang = new Selector(s, Lang.t("language"), Lang.LABELS, 660);
			lang.index = Lang.cur;
			lang.onChange = function(i) {
				Settings.lang = Lang.CODES[i];
				Lang.setCode(Settings.lang);
				Settings.save();
				rebuildScreens("options.general");
			};
			rows.push(lang);
			var vol = new Slider(s, Lang.t("volume"), 0, 100, 5, 660);
			vol.value = Settings.volume;
			vol.onChange = function(v) {
				Settings.volume = Std.int(v);
				Snd.applyVolume();
			};
			rows.push(vol);
		case "controls":
			var sens = new Slider(s, Lang.t("sens"), 0.2, 3.0, 0.1, 660);
			sens.decimals = 1;
			sens.value = Settings.mouseSens;
			sens.onChange = function(v) Settings.mouseSens = v;
			rows.push(sens);
			sel("invert", Settings.invertY, v -> Settings.invertY = v);
			var tk = new Selector(s, Lang.t("turnkeys"), [Lang.t("turnkeys.strafe"), Lang.t("turnkeys.turn")], 660);
			tk.index = Settings.turnKeys ? 1 : 0;
			tk.onChange = function(i) Settings.turnKeys = i == 1;
			rows.push(tk);
			// la rueda da la vuelta a la barra de inventario (anadido del port)
			sel("wheelwrap", Settings.wheelWrap, v -> Settings.wheelWrap = v);
			var keys = new Button(s, Lang.t("options.keys"), 660);
			keys.onActivate = function() {
				Settings.save();
				show("options.keys");
			};
			rows.push(keys);
		case "graphics":
			#if web
			// navegador: el plein ecran de la pagina (el clic del jugador lo permite); la pantalla marca el ritmo (sin VSync ni
			// limite de FPS) y no se guarda (el navegador lo quita al recargar)
			sel("fullscreen", WebPage.isFullscreen(), function(v) if( v != WebPage.isFullscreen() ) WebPage.toggleFullscreen());
			#else
			sel("fullscreen", Settings.fullscreen, function(v) {
				Settings.fullscreen = v;
				hxd.Window.getInstance().displayMode = v ? Borderless : Windowed;
			});
			sel("vsync", Settings.vsync, function(v) {
				Settings.vsync = v;
				applyVsync();
			});
			var fpsNames = [for( v in Settings.FPS_STEPS ) v == 0 ? Lang.t("maxfps.none") : "" + v];
			var mf = new Selector(s, Lang.t("maxfps"), fpsNames, 660);
			mf.index = Std.int(Math.max(0, Settings.FPS_STEPS.indexOf(Settings.maxFps)));
			mf.onChange = function(i) Settings.maxFps = Settings.FPS_STEPS[i];
			rows.push(mf);
			#end
			var fov = new Slider(s, Lang.t("fov"), 60, 110, 5, 660);
			fov.value = Settings.fov;
			fov.onChange = function(v) Settings.fov = Std.int(v);
			rows.push(fov);
			sel("waterwaves", Settings.waterWaves, v -> Settings.waterWaves = v);
		case "chat":
			// las lineas del chat multijugador que se ven (ChatBox.ChatKind): solo aqui, el servidor las manda igual. Mis muertes
			// esconde tambien el aviso de abajo en solo (game.onDeath)
			sel("chat.mydeath", Settings.chatMyDeath, v -> Settings.chatMyDeath = v);
			sel("chat.deaths", Settings.chatDeaths, v -> Settings.chatDeaths = v);
			sel("chat.joins", Settings.chatJoins, v -> Settings.chatJoins = v);
			sel("chat.planet", Settings.chatPlanet, v -> Settings.chatPlanet = v);
		default:
			sel("helptext", Settings.showHelp, v -> Settings.showHelp = v);
			sel("placepreview", Settings.placePreview, v -> Settings.placePreview = v);
			sel("selectbox", Settings.selectBox, v -> Settings.selectBox = v);
			sel("targetname", Settings.targetName, v -> Settings.targetName = v);
		}
		var h = 170 + (rows.length + 1) * 60;
		drawPanel(bg, title, 860, h);
		var y = (H - h) * 0.5 + 105;
		for( i in 0...rows.length ) s.add(rows[i], x, y + i * 60);
		var back = new Button(s, Lang.t("back"), 660);
		s.add(back, x, y + rows.length * 60 + 14);
		var leave = function() {
			Settings.save();
			show("options");
		};
		back.onActivate = leave;
		s.onBack = leave;
		return s;
	}

	/** Opciones > Controles > Configurar las teclas (KeysScreen, anadido del port) */
	function buildKeys() : Screen {
		var w = 1120, h = KeysScreen.TOP + KeysScreen.VISIBLE * KeysScreen.STEP + KeysScreen.BOTTOM;
		var s = new KeysScreen(ui);
		var bg = new h2d.Graphics(s);
		drawPanel(bg, Theme.text(s, Lang.t("keys.title"), 3.2, Theme.TEXT), w, h);
		s.onReset = function() askConfirm(s, Lang.t("keys.reset.ask"), Lang.t("keys.reset.warn"), Theme.ACCENT, function() {
			Keys.reset();
			Settings.save();
			s.resetDone();
		});
		s.build((W - KeysScreen.KeyRow.W) * 0.5 - 8, (H - h) * 0.5 + KeysScreen.TOP, function() {
			Settings.save();
			show("options.controls");
			// de vuelta en el boton Configurar las teclas (el penultimo, antes de Volver)
			current.setFocus(current.widgets.length - 2);
		});
		return s;
	}

	/**
	 * Ordenador de a bordo (Game.openComputerMenu): Despegar, Nave (submenu con Pilotar la nave y Modificar la nave), Stockage,
	 * Contactar con la ESCorp, Base de datos ESCorp, Licencias y, en multijugador, el boton del planeta. Durante el tutorial solo
	 * salen los botones que ya se pueden usar (Despegar, Nave y los de los pasos alcanzados): los demas no se ven, en lugar de salir
	 * desactivados. El menu se guarda y showComputer lo rehace cuando cambia lo que sale (computerLayout)
	 */
	function buildComputer() : Screen {
		// visitar la nave nodriza solo se ofrece al editarla (editar_nodriza.bat); jugando se llega acoplandose al robot en el mapa
		var mother = GameView.editMother;
		// multijugador: Acceso al planeta en uno tuyo, Renunciar a este planeta en el de otro que te ha invitado
		var planetBtn = planetButton();
		computerKey = computerLayout();
		var tuto = Tutorial.active(game.info);
		// botones antes de Cerrar; con muchos se juntan para que el panel quepa, y con todos (solo al editar la nodriza) son mas bajos
		var shown = [!tuto, Tutorial.contractsAllowed(game.info), Tutorial.databaseAllowed(game.info), !tuto];
		var n = 2 + shown.filter(v -> v).length + (mother ? 1 : 0) + (planetBtn != null ? 1 : 0);
		var step = n > 8 ? 44 : n > 7 ? 48 : n > 6 ? 56 : 62;
		var bh = Std.int(Math.min(54, step - 2));
		var h = 312 + n * step;
		var s = panelFor(640, h, Lang.t("computer.title"));
		var x = (W - 540) * 0.5;
		var y = (H - h) * 0.5 + 135;
		var takeoff = new Button(s, Lang.t("computer.takeoff"), 460, bh);
		// Nave (anadido del port): Pilotar la nave y Modificar la nave, que antes estaban aqui; el tutorial pasa por el
		var ship = new Button(s, Lang.t("computer.ship"), 460, bh);
		computerShip = ship;
		// stockage de la nave (ShipStorage, anadido del port): tambien en creativo; en el tutorial no sale
		var storageBtn = new Button(s, Lang.t("computer.storage"), 460, bh);
		storageBtn.enabled = !tuto;
		computerStorage = storageBtn;
		// Contactar con la ESCorp (anadido del port), encima de la Base de datos ESCorp: submenu con Comerciar, los contratos y las
		// mejoras. En el tutorial sale desde el paso de los contratos
		var escorp = new Button(s, Lang.t("computer.escorp"), 460, bh);
		escorp.enabled = Tutorial.contractsAllowed(game.info);
		computerEscorp = escorp;
		// licencias de la ESCorp y planeta principal (Licenses, anadido del port): no salen en el tutorial
		var licenses = new Button(s, Lang.t("computer.licenses"), 460, bh);
		licenses.enabled = !tuto;
		computerLicenses = licenses;
		// Base de datos ESCorp (Kubindex, anadido del port): tambien durante el tutorial, desde el paso que la presenta
		var database = new Button(s, KubText.get("computer.database"), 460, bh);
		database.enabled = Tutorial.databaseAllowed(game.info);
		computerDatabase = database;
		var close = new Button(s, Lang.t("computer.close"));
		var rows : Array<Button> = [takeoff, ship];
		// los que no salen se quitan (los botones siguen existiendo: markTutoButton y Dev los miran)
		var optional = [storageBtn, escorp, database, licenses];
		for( i in 0...optional.length )
			if( shown[i] ) rows.push(optional[i]) else optional[i].remove();
		if( planetBtn != null ) {
			var pb = new Button(s, Lang.t("computer." + planetBtn), 460, bh);
			rows.push(pb);
			pb.onActivate = planetBtn == "access" ? openPlanetAccess : function() {
				var id = game.info.uni.planetId;
				askGiveUp(id, ForeignMap.planetName(id), s);
			};
		}
		if( mother ) {
			var visit = new Button(s, Lang.t("computer.mothership"), 460, bh);
			rows.push(visit);
			visit.onActivate = startMothership;
		}
		for( i in 0...rows.length ) s.add(rows[i], x, y + i * step);
		s.add(close, x, y + n * step + 14);
		var soon = function() {
			resume();
			showToast(Lang.t("computer.soon"));
		};
		// tutorial: la nave esta averiada y no despega hasta tapar los agujeros
		takeoff.onActivate = function() {
			if( !Tutorial.active(game.info) ) {
				startExplorer();
				return;
			}
			resume();
			showToast(TutoText.get("notakeoff"));
		};
		if( Tutorial.active(game.info) ) {
			var skip = new Button(s, TutoText.get("skip"));
			s.add(skip, x, close.y + 62);
			skip.onActivate = function() askSkip(s);
		}
		ship.onActivate = openShip;
		storageBtn.onActivate = openStorage;
		escorp.onActivate = openEscorp;
		licenses.onActivate = openLicenses;
		database.onActivate = openDatabase;
		close.onActivate = function() resume();
		s.onBack = function() resume();
		return s;
	}

	/** boton Nave del ordenador de a bordo (el tutorial lo marca en el paso de Modificar la nave) */
	var computerShip : Button;
	/** Nave desde el ordenador de a bordo: el submenu se rehace cada vez (Pilotar la nave sale o no segun el planeta) */
	function openShip() {
		if( game == null ) return;
		var old = screens.get("ship");
		if( old != null ) old.remove();
		screens.remove("ship");
		show("ship");
	}

	/**
	 * Submenu Nave (anadido del port), como Contactar con la ESCorp: Pilotar la nave (solo donde se puede pilotar: pilotOffered,
	 * fuera del tutorial y, en aventura, sobre el planeta principal) y Modificar la nave (el hangar). Volver o Esc vuelven al
	 * ordenador, con el foco en Nave
	 */
	function buildShip() : Screen {
		var pilotOk = pilotOffered();
		var rows = pilotOk ? 2 : 1;
		var h = 250 + rows * 62;
		var s = panelFor(640, h, Lang.t("ship.title"));
		var x = (W - 540) * 0.5;
		var y = (H - h) * 0.5 + 135;
		var pilot = new Button(s, Lang.t("computer.pilot"));
		var edit = new Button(s, Lang.t("computer.edit"));
		var back = new Button(s, Lang.t("back"));
		if( pilotOk ) s.add(pilot, x, y) else pilot.remove();
		var y0 = pilotOk ? y + 62 : y;
		s.add(edit, x, y0);
		s.add(back, x, y0 + 62 + 14);
		pilot.onActivate = function() {
			resume();
			game.startPiloting();
		};
		edit.onActivate = startHangar;
		// tutorial: en el paso de Modificar la nave se marca (Pilotar la nave no sale en el tutorial: show le da el foco)
		if( Tutorial.active(game.info) && game.info.tuto.step == Tutorial.COMPUTER ) markTutoButton(s, edit);
		var leave = function() {
			showComputer();
			current.setFocus(current.widgets.indexOf(computerShip));
		};
		back.onActivate = leave;
		s.onBack = leave;
		return s;
	}

	/**
	 * ordenador de tu nave aparcada en la nave nodriza (anadido del port): despegar o abrir su stockage. Ya se esta en la nave:
	 * Despegar como en el ordenador de a bordo, y se sale al mapa, donde te acoplaste (backFromMothership)
	 */
	function buildMotherComputer() : Screen {
		var h = 312 + 2 * 62;
		var s = panelFor(640, h, Lang.t("computer.title"));
		var x = (W - 540) * 0.5;
		var y = (H - h) * 0.5 + 135;
		var takeoff = new Button(s, Lang.t("computer.takeoff"));
		var storageBtn = new Button(s, Lang.t("computer.storage"));
		var close = new Button(s, Lang.t("computer.close"));
		s.add(takeoff, x, y);
		s.add(storageBtn, x, y + 62);
		s.add(close, x, y + 2 * 62 + 14);
		takeoff.onActivate = function() {
			current = null;
			ui.removeChildren();
			screens = new Map();
			backFromMothership();
		};
		storageBtn.onActivate = openStorage;
		close.onActivate = function() resume();
		s.onBack = function() resume();
		return s;
	}

	/** boton de las licencias del ordenador de a bordo (desactivado durante el tutorial) */
	var computerLicenses : Button;

	/** licencias desde el ordenador de a bordo: la pantalla se rehace cada vez (creditos, espera, planeta principal) */
	function openLicenses() {
		if( game == null || Tutorial.active(game.info) ) return;
		var old = screens.get("licenses");
		if( old != null ) old.remove();
		screens.remove("licenses");
		show("licenses");
	}

	/**
	 * multijugador: con el derecho a licencias sin limite (Grant GLicenses: el propietario, o dado por un gestionnaire) se escanea
	 * sin limite, tambien en una partida de aventura; el servidor tampoco se lo pone (ServerWorlds.planetRow, cesion de planeta).
	 * Se mira cada vez: los derechos llegan en directo.
	 */
	function grantedLicenses() : Bool return mp != null && mp.isPlaying() && mp.has(GLicenses);

	/**
	 * Licencias de exploracion (Licenses, anadido del port): cuantas hay en uso, el planeta principal y, si el planeta en el que
	 * estas no lo es, el boton para hacerlo principal con su precio (con confirmacion); durante la espera, desactivado.
	 */
	function buildLicenses() : Screen {
		var info = game.info;
		var uni = universe();
		var planets = Licenses.planets(uni);
		function label( id : Int ) return planets.exists(id) ? planets.get(id).name + "  ·  " + ExpData.ExpOffline.biomeName(planets.get(id).biome) : "?";
		var here = uni.planetId;
		var wait = Licenses.cooldown(uni);
		// se compone desde arriba del panel y despues se centra en alto (los textos largos ocupan dos lineas)
		var PW = 860;
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		var title = Theme.text(s, Lang.t("licenses.title"), 3.2, Theme.TEXT);
		var px = (W - PW) * 0.5 + 40, y = 100.;
		function line( str : String, scale : Float, col : Int ) {
			var t = Theme.text(s, str, scale, col, px, y);
			t.maxWidth = (PW - 80) / scale;
			y += t.textHeight * scale + 10;
			return t;
		}
		var count = Licenses.unlimited(info) ? Lang.t("licenses.unlimited")
			: grantedLicenses() ? Lang.t("licenses.unlimited.grant")
			: Lang.t("licenses.count").split("%max%").join("" + Licenses.max(info));
		line(count.split("%n%").join("" + uni.licenses.length), 1.8, Theme.TEXT);
		// licencias de mas dadas en el servidor (multijugador)
		if( Licenses.bonus(uni) > 0 && !Licenses.unlimited(info) && !grantedLicenses() )
			line(Lang.t("licenses.bonus").split("%b%").join("" + Licenses.bonus(uni)), 1.6, Theme.CYAN);
		line(Lang.t("shop.credits") + " " + (info.credits == null ? Market.START_CREDITS : info.credits), 1.8, Theme.ACCENT);
		if( Licenses.isMain(uni, here) )
			line(Lang.t("licenses.here"), 1.8, Theme.CYAN);
		else {
			line(uni.main == null ? Lang.t("licenses.nomain") : Lang.t("licenses.main").split("%name%").join(label(uni.main)), 1.8, Theme.CYAN);
			// solo el planeta en el que estas puede pasar a ser el principal
			if( uni.main != null && Licenses.has(uni, here) ) {
				if( wait > 0 ) line(Lang.t("licenses.wait").split("%t%").join(Lang.duration(wait)), 1.6, Theme.DANGER);
				y += 6;
				var price = Licenses.mainPrice(uni);
				var cost = price == 0 ? Lang.t("licenses.free") : Lang.t("licenses.cost").split("%n%").join("" + price);
				var b = new Button(s, Lang.t("licenses.setmain") + "  ·  " + cost, PW - 80, 54);
				b.enabled = wait <= 0;
				b.onActivate = function() askMainPlanet(s, here, planets.exists(here) ? planets.get(here).name : "?");
				s.add(b, px, y);
				y += 62;
			}
		}
		// las demas licencias se liberan desde aqui, sin ir al planeta (Liberar una licencia; sin ninguna, desactivado)
		y += 6;
		var rb = new Button(s, Lang.t("licenses.release"), PW - 80, 54);
		rb.enabled = Licenses.releasable(uni).length > 0;
		rb.onActivate = openRelease;
		licensesRelease = rb;
		s.add(rb, px, y);
		y += 62;
		var back = new Button(s, Lang.t("back"));
		s.add(back, (W - 460) * 0.5, y + 14);
		var h = Std.int(y + 14 + 54 + 30);
		var top = (H - h) * 0.5;
		for( c in s ) if( c != bg && c != title ) c.y += top;
		drawPanel(bg, title, PW, h);
		var leave = showComputer;
		back.onActivate = leave;
		s.onBack = leave;
		return s;
	}

	/** boton Liberar una licencia de las licencias: al volver de su pantalla, el foco vuelve a el */
	var licensesRelease : Button;

	/** Licencias > Liberar una licencia: la lista se rehace cada vez (las licencias cambian al liberar) */
	function openRelease() {
		if( game == null || Tutorial.active(game.info) ) return;
		var old = screens.get("release");
		if( old != null ) old.remove();
		screens.remove("release");
		show("release");
	}

	/** filas de Liberar una licencia: planeta, nombre y su fila (print menu) */
	var releaseRows : Array<{ pid : Int, name : String, row : ServerRow }> = [];

	/**
	 * Liberar una licencia (anadido del port), compuesta como la pantalla de accesos: los planetas con licencia salvo el principal
	 * y aquel en el que estas (Licenses.releasable), con su bioma y, en multijugador, quien esta en cada uno (al dia en cada
	 * imagen). Liberar pide confirmacion; con alguien dentro no se puede (askRelease) y Accesos abre los del planeta, donde
	 * quitarle el acceso lo expulsa. Volver o Esc vuelven a las licencias, con el foco en Liberar una licencia
	 */
	function buildRelease() : Screen {
		var s = new ServerListScreen(ui);
		s.listY = 200;
		s.VISIBLE = 4;
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 0.4);
		Theme.rect(bg, 110, 30, 1060, 660, Theme.PANEL, 0.96);
		Theme.rect(bg, 110, 30, 1060, 4, Theme.ACCENT);
		var t = Theme.text(s, Lang.t("release.title"), 2.8, Theme.TEXT, 0, 44);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var help = Theme.text(s, Lang.t("release.help"), 1.4, Theme.DIM, 132, 100);
		help.maxWidth = 1016 / help.scaleX;
		var uni = universe();
		var planets = Licenses.planets(uni);
		var multi = mp != null && mp.isPlaying();
		releaseRows = [];
		for( id in Licenses.releasable(uni) ) {
			var pid = id;
			var p = planets.get(pid);
			var name = p != null ? p.name : "?";
			var row = new ServerRow(s, name, p != null ? ExpData.ExpOffline.biomeName(p.biome) : "", multi ? ["release", "access"] : ["release"], false);
			row.setInfo("", Theme.DIM);
			row.onAction = function( act ) {
				if( act == "access" ) openAccess(pid, name, openRelease);
				else askRelease(s, pid, name);
			};
			s.rows.push(row);
			s.add(row, s.listX, s.listY);
			releaseRows.push({ pid : pid, name : name, row : row });
		}
		s.layout();
		if( releaseRows.length == 0 ) {
			var none = Theme.text(s, Lang.t("release.none"), 2.0, Theme.DIM, 0, 330);
			none.x = (W - none.textWidth * none.scaleX) * 0.5;
		}
		// multijugador: quien esta en cada planeta (entran y salen con la pantalla abierta)
		function occupancy( _ : Float ) {
			if( !multi ) return;
			for( r in releaseRows ) {
				var who = playersOn(r.pid);
				if( who.length == 0 ) r.row.setInfo(Lang.t("release.nobody"), Theme.DIM);
				else r.row.setInfo(Lang.t("release.players").split("%n%").join(who.join(", ")), Theme.DANGER);
			}
		}
		occupancy(0);
		s.onTick = occupancy;
		var back = new Button(s, Lang.t("back"), 300, 48);
		s.add(back, (W - 300) * 0.5, 620);
		var leave = function() {
			openLicenses();
			if( licensesRelease != null && licensesRelease.enabled ) current.setFocus(current.widgets.indexOf(licensesRelease));
		};
		back.onActivate = leave;
		s.onBack = leave;
		return s;
	}

	/** multijugador: los demas jugadores que estan ahora en el planeta pid de tu galaxia (NetPlayer.place, "...|planeta") */
	function playersOn( pid : Int ) : Array<String> {
		if( mp == null || !mp.isPlaying() ) return [];
		var out = [for( p in mp.players ) if( p.id != mp.myId && PlayerList.placePid(p.place) == pid ) p.name];
		out.sort(Reflect.compare);
		return out;
	}

	/**
	 * Multijugador: el hangar y la nave nodriza se juegan aqui, el servidor no los lleva. Se le dice al entrar y al salir (CWhere)
	 * para la lista de jugadores de todos. Mirado en cada imagen: vale para todos los caminos (ordenador de a bordo, acoplarse al
	 * robot, partida guardada dentro, guiones)
	 */
	function mpWhere() {
		var w : ClientPlace = game == null ? WNone : game.info.mothership == true ? WMother : game.info.hangar == true ? WHangar : WNone;
		if( w == mp.whereSent ) return;
		// lo puesto y roto en el hangar, antes de salir de el: despues el servidor ya no lo toma
		if( mp.whereSent == WHangar ) mp.kubFlush();
		mp.whereSent = w;
		mp.client.send(CWhere(w));
	}

	/**
	 * Multijugador: donde esta en el mapa de estrellas (CMap): uni.pos, la nave, el robot comerciante y lo recorrido, que solo ve este
	 * juego (Explorer). Con el mapa abierto y listo, si algo ha cambiado desde lo ultimo dicho: cada MultiSession.MAP_EVERY s como mucho
	 * (mirado en cada imagen), y ya al pararse la nave y con force (al entrar en un sistema o salir al sector, antes de acoplarse al
	 * robot, de aterrizar, de Rejoindre y de despedirse: mpSendLast). Un numero que no es finito (un fallo) no se manda: el servidor
	 * cortaria
	 */
	function mpMap( force = false ) {
		if( mp == null || !mp.isPlaying() || explorer == null || !explorer.ready || spaceInfo == null || state != Exploring ) return;
		var moving = explorer.shipMoving();
		var stopped = mp.mapMoving && !moving;
		mp.mapMoving = moving;
		var now = haxe.Timer.stamp();
		if( !force && !stopped && now - mp.mapAt < MultiSession.MAP_EVERY ) return;
		storeMapPos();
		var u = universe();
		var m : Msg.NetMap = { pos : u.pos == null || u.pos.length > 3 ? [] : u.pos.copy(), traveled : u.traveled == null ? 0. : u.traveled,
			ship : u.ship == null ? null : { x : u.ship.x, y : u.ship.y, sys : u.ship.sys == null ? -1 : u.ship.sys },
			robot : u.robot == null ? null : { x : u.robot.x, y : u.robot.y }, mother : null };
		var key = m.pos.join(",") + "|" + (m.ship == null ? "" : m.ship.x + "," + m.ship.y + "," + m.ship.sys) + "|"
			+ (m.robot == null ? "" : m.robot.x + "," + m.robot.y) + "|" + m.traveled;
		if( key == mp.mapSent ) return;
		for( v in [m.traveled, m.ship == null ? 0 : m.ship.x, m.ship == null ? 0 : m.ship.y, m.robot == null ? 0 : m.robot.x, m.robot == null ? 0 : m.robot.y] )
			if( !Math.isFinite(v) ) return;
		if( !mp.client.send(CMap(m)) ) return;
		mp.mapSent = key;
		mp.mapAt = now;
	}

	/**
	 * Multijugador: donde esta dentro de la nave nodriza llegando del mapa (CMap con mother; el servidor lo guarda en SaveInfo.inMother,
	 * ServerMap.moved): solo lo ve este juego, y al volver se aparece alli (GameView). Si ha cambiado desde lo ultimo dicho, cada
	 * MultiSession.MAP_EVERY s como mucho (mirado en cada imagen, despues de mpWhere: el servidor ya sabe que esta dentro), y con force
	 * sin esperar (antes de despedirse: mpSendLast). Desde un planeta (ordenador de a bordo) no: al volver esta en el planeta. Ni en el
	 * editor de la nodriza. Antes iba solo en la partida que mandaba el juego (cada 2 minutos, F5, al salir)
	 */
	function mpMother( force = false ) {
		var g = game;
		if( mp == null || !mp.isPlaying() || g == null || g.info.mothership != true || GameView.editMother || mp.whereSent != WMother ) return;
		var now = haxe.Timer.stamp();
		if( !force && now - mp.motherAt < MultiSession.MAP_EVERY ) return;
		// la partida a la que se vuelve (returnInfo): llegando del mapa, en el espacio
		var back = hangarReturn;
		if( back == null || back.uni == null || back.uni.space != true ) return;
		var at = { x : g.px, y : g.py, z : g.pz, yaw : g.yaw, pitch : g.pitch };
		for( v in [at.x, at.y, at.z, at.yaw, at.pitch] ) if( !Math.isFinite(v) ) return;
		var key = at.x + "," + at.y + "," + at.z + "," + at.yaw + "," + at.pitch;
		if( key == mp.motherSent ) return;
		// solo el sitio dentro: lo demas sin decir (el mapa se queda como estaba), y lo recorrido el mismo
		var m : Msg.NetMap = { pos : [], ship : null, robot : null, traveled : back.uni.traveled == null ? 0. : back.uni.traveled, mother : at };
		if( !mp.client.send(CMap(m)) ) return;
		mp.motherSent = key;
		mp.motherAt = now;
	}

	/**
	 * Multijugador: lo que el juego dice de vez en cuando (donde esta, el mapa, el sitio en la nodriza, la vida, el paso del tutorial, lo
	 * puesto y roto en el hangar), ya: antes de despedirse (closeMulti: CBye) y al ocultar la pagina en el navegador (puede cerrarse sin
	 * vuelta siguiente). Antes iba antes de la partida que mandaba el juego; ahora el servidor la guarda el mismo
	 */
	function mpSendLast() {
		if( mp == null || !mp.isPlaying() ) return;
		mpWhere();
		mpMap(true);
		mpMother(true);
		mpLife(true);
		mpTuto(true);
		if( mp.whereSent == WHangar ) mp.kubFlush();
	}

	/**
	 * Multijugador: la vida que le queda (CLife), entera hacia arriba (con 0,3 sigue vivo), si ha cambiado desde la ultima dicha, en un
	 * planeta: ni en el hangar (no se recibe dano) ni en la nave nodriza, ni mientras vuelve a su nave (al morir esta a 0 y el servidor
	 * ya la pone llena con CDeath). Una cada MultiSession.LIFE_EVERY s como mucho (mirado en cada imagen: la nave cura 1,6 por
	 * segundo); force: sin esperar (antes de despedirse: mpSendLast)
	 */
	function mpLife( force = false ) {
		var g = game;
		if( mp == null || !mp.isPlaying() || g == null || g.net == null || g.hangar != null || g.info.mothership == true || (g.fadeFX != null && g.fadeFX.lock) )
			return;
		var v = Std.int(Math.ceil(g.life));
		if( v == mp.lifeSent || v < 0 ) return;
		var now = haxe.Timer.stamp();
		if( !force && now - mp.lifeAt < MultiSession.LIFE_EVERY ) return;
		if( !mp.client.send(CLife(v)) ) return;
		mp.lifeSent = v;
		mp.lifeAt = now;
	}

	/**
	 * Multijugador: el paso del tutorial de la partida que se juega (CTuto) cuando cambia. Lo cambian Tutorial.update y sus ayudas
	 * (databaseOpened, contractsOpened, repaired, leftHangar), en el planeta, en la copia del hangar y en la partida a la que se vuelve
	 * de el: mirado en cada imagen, como mpWhere, vale para todos. Sin tutorial, o sin partida, nada. force: sin esperar los
	 * MultiSession.TUTO_EVERY s de entre dos (antes de despedirse: mpSendLast)
	 */
	function mpTuto( force = false ) {
		if( game == null ) return;
		var t = game.info.tuto;
		if( t == null ) {
			mp.tutoSent = -1;
			return;
		}
		if( t.step == mp.tutoSent ) return;
		var now = haxe.Timer.stamp();
		if( !force && now - mp.tutoAt < MultiSession.TUTO_EVERY ) return;
		if( !mp.client.send(CTuto(t.step)) ) return;
		mp.tutoSent = t.step;
		mp.tutoAt = now;
	}

	/** con otros jugadores en el planeta pid no se libera su licencia (el servidor tampoco lo deja): el aviso dice quienes */
	function occupiedToast( pid : Int ) : Bool {
		var who = playersOn(pid);
		if( who.length == 0 ) return false;
		showToast(Lang.t("mp.abandon.occupied").split("%n%").join(who.join(", ")), 6);
		return true;
	}

	/** Liberar de una fila de Liberar una licencia: con confirmacion, salvo que haya alguien en el planeta */
	function askRelease( parent : Screen, pid : Int, name : String ) {
		if( occupiedToast(pid) ) return;
		askConfirm(parent, Lang.t("release.ask").split("%name%").join(name), Lang.t("abandon.warn"), Theme.DANGER, function() releaseLicense(pid));
	}

	/** Contactar con la ESCorp desde el ordenador de a bordo: el submenu se rehace cada vez (en el tutorial cambia lo que se abre) */
	function openEscorp() {
		if( game == null || !Tutorial.contractsAllowed(game.info) ) return;
		var old = screens.get("escorp");
		if( old != null ) old.remove();
		screens.remove("escorp");
		show("escorp");
	}

	/** boton Mejoras ESCorp del submenu: al volver de su pantalla, el foco vuelve a el */
	var escorpUpgrades : Button;

	/**
	 * Submenu Contactar con la ESCorp (anadido del port), como el menu del ordenador de a bordo: Comerciar (la tienda, que antes
	 * estaba en el ordenador), los Contratos ESCorp (ContractPanel, como antes desde el ordenador) y las Mejoras ESCorp
	 * (EscorpUpgrades). En el tutorial solo salen los contratos, desde su paso (openEscorp ya lo mira): Comerciar y las mejoras no
	 * salen. Volver o Esc vuelven al ordenador, con el foco en Contactar con la ESCorp
	 */
	function buildEscorp() : Screen {
		// el mundo de Eternaltwin (navegador, multijugador): desde la nave no se comercia, solo con el robot comerciante. En el
		// tutorial no se comercia ni se mejora: esos botones no salen (los contratos si, desde su paso: openEscorp ya lo mira)
		var tuto = Tutorial.active(game.info);
		var withTrade = !tuto;
		#if web if( mp != null && mp.isPlaying() ) withTrade = false; #end
		var withUpgrades = Tutorial.upgradesAllowed(game.info);
		var rows = 1 + (withTrade ? 1 : 0) + (withUpgrades ? 1 : 0);
		var h = 250 + rows * 62;
		var s = panelFor(640, h, Lang.t("escorp.title"));
		var x = (W - 540) * 0.5;
		var y = (H - h) * 0.5 + 135;
		var trade = new Button(s, Lang.t("computer.trade"));
		var contracts = new Button(s, Lang.t("escorp.contracts"));
		contracts.enabled = Tutorial.contractsAllowed(game.info);
		var upgrades = new Button(s, Lang.t("escorp.upgrades"));
		escorpUpgrades = upgrades;
		var back = new Button(s, Lang.t("back"));
		var list = [contracts];
		if( withTrade ) list.unshift(trade) else trade.remove();
		if( withUpgrades ) list.push(upgrades) else upgrades.remove();
		for( i in 0...list.length ) s.add(list[i], x, y + i * 62);
		s.add(back, x, y + rows * 62 + 14);
		trade.onActivate = function() if( !Tutorial.active(game.info) ) openShop();
		contracts.onActivate = openContracts;
		upgrades.onActivate = function() openUpgrades();
		// tutorial: en el paso de los contratos se marcan los Contratos ESCorp
		if( Tutorial.active(game.info) && game.info.tuto.step == Tutorial.CONTRACTS ) markTutoButton(s, contracts);
		var leave = function() {
			showComputer();
			current.setFocus(current.widgets.indexOf(computerEscorp));
		};
		back.onActivate = leave;
		s.onBack = leave;
		return s;
	}

	/** Mejoras ESCorp: la pantalla se rehace cada vez (la hexalita que llevas y lo comprado); focus: la mejora que se queda con
	    el foco (la que se acaba de comprar o de encender, para volver a comprar seguido) */
	function openUpgrades( ?focus : String ) {
		if( game == null || !Tutorial.upgradesAllowed(game.info) ) return;
		var old = screens.get("upgrades");
		if( old != null ) old.remove();
		screens.remove("upgrades");
		show("upgrades");
		if( focus != null ) {
			var b = upgradeButtons.get(focus);
			if( b != null && b.enabled ) current.setFocus(current.widgets.indexOf(b));
		}
	}

	/** botones de la pantalla de mejoras por id (openUpgrades les devuelve el foco) */
	var upgradeButtons = new Map<String, Button>();

	/** donde se miran las mejoras (EscorpUpgrades.UpgradeCtx): el modo de juego y, en multijugador, si tienes licencias sin limite */
	function upgradeCtx() : EscorpUpgrades.UpgradeCtx {
		return { creative : game != null && game.creative, freeLicenses : grantedLicenses() };
	}

	/**
	 * Mejoras ESCorp (EscorpUpgrades, anadido del port): la hexalita que llevas y un boton por mejora (las que no sirven en esta
	 * partida no salen), con su descripcion debajo. A la izquierda del boton, su nombre; a la derecha, segun su clase:
	 *   - por niveles: "nivel 2/8 · 600 hexalita" (sin tope, "nivel 3 · 300 hexalita"), y al final "nivel maximo"
	 *   - interruptor: su precio; comprado, "Activada" o "Desactivada" (el boton lo cambia, gratis y sin confirmacion)
	 *   - contador: "Nombre: 4" y el precio de uno mas
	 *   - de una vez: su precio, o "Desbloqueada"
	 * Comprar pide confirmacion (askUpgrade). Una mejora bloqueada (EscorpUpgrades.blocked) sale desactivada con el motivo en
	 * lugar de la descripcion. Se compone como las licencias (desde arriba y centrada en alto); con las siete mejoras y tres
	 * descripciones en dos lineas cabe en 1280 x 720 (de ahi la hexalita en la linea de la frase de arriba y los botones de 38).
	 * Volver o Esc vuelven al submenu Contactar con la ESCorp, con el foco en Mejoras ESCorp
	 */
	function buildUpgrades() : Screen {
		var PW = 1000;
		var s = new ScrollScreen(ui);
		s.extra = 44;
		var bg = new h2d.Graphics(s);
		var title = Theme.text(s, Lang.t("upgrades.title"), 3.2, Theme.TEXT);
		var px = (W - PW) * 0.5 + 40, y = 84.;
		// la hexalita, a la derecha: el icono de la barra del inventario (InvBar) y cuanta llevas, en su verde
		var inv = game.inv, gi = game.info, ctx = upgradeCtx();
		var have = EscorpUpgrades.hexalite(inv);
		var bal = Theme.text(s, Lang.t("upgrades.balance").split("%n%").join("" + have), 1.8, EscorpUpgrades.COLOR);
		bal.x = Std.int(px + PW - 80 - bal.textWidth * bal.scaleX);
		bal.y = y + 3;
		var icon = new h2d.Bitmap(EscorpIcons.hexalite(), s);
		icon.setScale(2);
		icon.setPosition(bal.x - 42, y);
		// la frase, a la izquierda, en lo que deje la hexalita
		var info = Theme.text(s, Lang.t("upgrades.info"), 1.5, Theme.DIM, px, y + 7);
		info.maxWidth = (icon.x - 24 - px) / info.scaleX;
		y += Math.max(32, 7 + info.textHeight * info.scaleY) + 8;
		var sep = new h2d.Graphics(s);
		Theme.rect(sep, px, y, PW - 80, 1, 0xFFFFFF, 0.12);
		y += 10;
		var list = [for( u in EscorpUpgrades.ALL ) if( EscorpUpgrades.shown(gi, u, ctx) ) u];
		if( list.length == 0 ) {
			var none = Theme.text(s, Lang.t("upgrades.none"), 1.8, Theme.TEXT, px, y + 10);
			none.maxWidth = (PW - 80) / none.scaleX;
			none.textAlign = Center;
			y += none.textHeight * none.scaleY + 34;
		}
		upgradeButtons = new Map();
		// los botones se colocan aqui (x relativa a la zona, y desde 0) y luego pasan a la zona que se desplaza
		var rows = new h2d.Object();
		var ry = 0.;
		for( u in list ) {
			var b = new InfoButton(s, upgradeLabel(gi, u), PW - 80, 38);
			b.setValue(upgradeValue(gi, u));
			var toggle = u.kind == KSwitch && EscorpUpgrades.has(gi, u.id);
			b.enabled = toggle ? EscorpUpgrades.open(gi) : EscorpUpgrades.canBuy(gi, inv, u, ctx);
			b.onActivate = function() if( toggle ) switchUpgrade(u) else askUpgrade(s, u);
			s.add(b, 40, ry);
			rows.addChild(b);
			upgradeButtons.set(u.id, b);
			// la bouee de Kube junto al nombre, como en la barra (InvBar)
			if( u.id == EscorpUpgrades.BUOY ) {
				var l = @:privateAccess b.label;
				var ic = new h2d.Bitmap(EscorpIcons.buoy(), b);
				ic.setScale(2);
				ic.x = Std.int(l.x + l.textWidth * l.scaleX + 12);
				ic.y = Std.int((b.h - 32) * 0.5);
			}
			var why = EscorpUpgrades.blocked(gi, u);
			var d = Theme.text(rows, Lang.t(why != null ? why : "upgrade." + u.id + ".desc"), 1.25, why != null ? Theme.ACCENT : Theme.DIM, 62, ry + 40);
			d.maxWidth = (PW - 80 - 22) / d.scaleX;
			ry += 40 + d.textHeight * d.scaleY + 4;
		}
		// la zona: todo el alto de las mejoras o, si el panel no cabe en la ventana, lo que quede (con barra para el resto)
		var boxH = Std.int(Math.min(ry, H - 40 - y - 74));
		s.box = new KubScroll(s, PW, boxH);
		s.box.setPosition((W - PW) * 0.5, y);
		s.box.step = 80;
		for( c in [for( c in rows ) c] ) s.box.content.addChild(c);
		s.box.contentH = ry;
		s.box.done();
		y += boxH;
		var back = new Button(s, Lang.t("back"), 460, 48);
		s.add(back, (W - 460) * 0.5, y + 6);
		var h = Std.int(y + 6 + 48 + 20);
		var top = (H - h) * 0.5;
		for( c in s ) if( c != bg && c != title ) c.y += top;
		drawPanel(bg, title, PW, h);
		var leave = function() {
			show("escorp");
			current.setFocus(current.widgets.indexOf(escorpUpgrades));
		};
		back.onActivate = leave;
		s.onBack = leave;
		return s;
	}

	/** nombre del boton de una mejora: el suyo; un contador, con lo que queda ("Bouees de sauvetage : 4") */
	function upgradeLabel( info : SaveInfo, u : EscorpUpgrades.EscorpUpgrade ) : String {
		var name = Lang.t("upgrade." + u.id);
		if( u.kind != KCounter ) return name;
		return Lang.t("upgrades.count").split("%name%").join(name).split("%n%").join("" + EscorpUpgrades.level(info, u.id));
	}

	/** lo de la derecha del boton de una mejora: nivel y precio, estado del interruptor... (buildUpgrades) */
	function upgradeValue( info : SaveInfo, u : EscorpUpgrades.EscorpUpgrade ) : String {
		var p = EscorpUpgrades.price(info, u);
		var cost = Lang.t("upgrades.cost").split("%n%").join("" + p);
		return switch( u.kind ) {
		case KLevels:
			var n = EscorpUpgrades.level(info, u.id);
			if( p < 0 ) Lang.t("upgrades.level.top");
			else (u.max == null ? Lang.t("upgrades.level.open") : Lang.t("upgrades.level").split("%max%").join("" + u.max)).split("%n%").join("" + n) + "  ·  " + cost;
		case KSwitch:
			!EscorpUpgrades.has(info, u.id) ? cost : Lang.t(EscorpUpgrades.isOn(info, u.id) ? "upgrades.on" : "upgrades.off");
		case KOnce:
			p < 0 ? Lang.t("upgrades.bought") : cost;
		case KCounter: cost;
		}
	}

	/** comprar una mejora: con confirmacion (y su precio); hecha, la pantalla se rehace con el foco en ella */
	function askUpgrade( parent : Screen, u : EscorpUpgrades.EscorpUpgrade ) {
		if( u.kind == KCounter ) {
			askUpgradeCount(parent, u);
			return;
		}
		var name = Lang.t("upgrade." + u.id), p = EscorpUpgrades.price(game.info, u);
		var ask = u.kind == KLevels ? Lang.t("upgrades.ask.level").split("%n%").join("" + (EscorpUpgrades.level(game.info, u.id) + 1)) : Lang.t("upgrades.ask");
		askConfirm(parent, ask.split("%name%").join(name), Lang.t("upgrades.ask.cost").split("%n%").join("" + p), Theme.ACCENT, function() {
			if( !upgradeAction(u, UBuy) ) {
				showToast(Lang.t("upgrades.missing").split("%n%").join("" + p), 4);
				return;
			}
			openUpgrades(u.id);
		});
	}

	/**
	 * comprar un contador (las bouees) de varios en varios: cuantos con un selector, de 1 a lo que paga la hexalita
	 * (EscorpUpgrades.affordable), y el precio de todos. Si los compra uno a uno, como el boton repetido (en multijugador, un
	 * CEcon cada uno); hechos, la pantalla se rehace con el foco en el
	 */
	function askUpgradeCount( parent : Screen, u : EscorpUpgrades.EscorpUpgrade ) {
		if( modal != null && modal.parent != null ) return;
		var p = EscorpUpgrades.price(game.info, u);
		var max = EscorpUpgrades.affordable(game.info, game.inv, u, upgradeCtx());
		if( max <= 0 ) {
			showToast(Lang.t("upgrades.missing").split("%n%").join("" + p), 4);
			return;
		}
		parent.active = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		var h = 330, y0 = Std.int((H - h) * 0.5);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 260, y0, 760, h, Theme.PANEL, 1);
		Theme.rect(bg, 260, y0, 760, 4, Theme.ACCENT);
		var t = Theme.text(m, Lang.t("upgrade." + u.id + ".ask"), 2.2, Theme.TEXT, 290, y0 + 26);
		t.maxWidth = 700 / t.scaleX;
		t.textAlign = Center;
		var count = new Selector(m, Lang.t("upgrades.quantity"), [for( i in 1...max + 1 ) "" + i], 560, 54);
		var cost = Theme.text(m, "", 1.7, Theme.ACCENT, 290, y0 + 166);
		cost.maxWidth = 700 / cost.scaleX;
		cost.textAlign = Center;
		function showCost() cost.text = Lang.t("upgrades.ask.cost").split("%n%").join("" + p * (count.index + 1));
		count.onChange = function( _ ) showCost();
		showCost();
		var no = new Button(m, Lang.t("no"), 210, 52);
		var yes = new Button(m, Lang.t("yes"), 210, 52);
		m.add(count, 360, y0 + 90);
		m.add(no, 410, y0 + h - 80);
		m.add(yes, 650, y0 + h - 80);
		m.setFocus(0);
		var close = function() {
			m.remove();
			parent.active = true;
		};
		no.onActivate = close;
		m.onBack = close;
		yes.onActivate = function() {
			close();
			var n = count.index + 1, bought = 0;
			while( bought < n && upgradeAction(u, UBuy) ) bought++;
			if( bought == 0 ) {
				showToast(Lang.t("upgrades.missing").split("%n%").join("" + p), 4);
				return;
			}
			openUpgrades(u.id);
		};
		modal = m;
	}

	/** un interruptor comprado: se enciende o se apaga al momento, sin confirmacion */
	function switchUpgrade( u : EscorpUpgrades.EscorpUpgrade ) {
		if( upgradeAction(u, EscorpUpgrades.isOn(game.info, u.id) ? UOff : UOn) ) openUpgrades(u.id);
	}

	/** hace la accion en la partida (EscorpUpgrades.apply); en multijugador el servidor la repite (CEcon EUpgrade) */
	function upgradeAction( u : EscorpUpgrades.EscorpUpgrade, action : EscorpUpgrades.UpgradeAction ) : Bool {
		if( !EscorpUpgrades.apply(game.info, game.inv, u.id, action, upgradeCtx()) ) return false;
		if( game.net != null ) game.net.sentEcon(EUpgrade, u.id, action);
		onUpgradeChanged();
		return true;
	}

	/** algo de las mejoras ha cambiado (compra, interruptor, SPatch del servidor): lo que dependa de ellas se pone al dia */
	function onUpgradeChanged() {
		if( invBar != null ) invBar.refresh();
	}

	static inline var TUTO_MARK = "tutoMark";

	/**
	 * Tutorial: con un menu abierto no se ve el objetivo (updateTutorial), asi que el boton que toca se marca con un marco y la
	 * flecha verdes del tutorial (TutoGuide) y se lleva el foco. Ordenador de a bordo (showComputer): tutoComputerButton;
	 * Contactar con la ESCorp (buildEscorp): Contratos ESCorp; Nave (buildShip): Modificar la nave. Quita la marca que hubiera en
	 * esa pantalla; b null: ninguna
	 */
	function markTutoButton( s : Screen, b : Button ) {
		if( s == null ) return;
		for( w in s.widgets ) {
			var old = w.getObjectByName(TUTO_MARK);
			if( old != null ) old.remove();
		}
		if( b == null || !b.enabled || s.widgets.indexOf(b) < 0 ) return;
		var c = TutoGuide.GREEN;
		var g = new h2d.Graphics(b);
		g.name = TUTO_MARK;
		// por fuera del boton: con los botones juntos (Stockage, Pilotar) apenas pisa el de al lado
		var m = 3, t = 2;
		Theme.rect(g, -m, -m, b.w + 2 * m, t, c);
		Theme.rect(g, -m, b.h + m - t, b.w + 2 * m, t, c);
		Theme.rect(g, -m, -m, t, b.h + 2 * m, c);
		Theme.rect(g, b.w + m - t, -m, t, b.h + 2 * m, c);
		// la flecha de TutoGuide, a la izquierda y hacia el boton
		var ax = -m - 8., ay = b.h * 0.5;
		g.beginFill(c, 0.9);
		g.moveTo(ax, ay);
		g.lineTo(ax - 24, ay - 12);
		g.lineTo(ax - 18, ay);
		g.lineTo(ax - 24, ay + 12);
		g.lineTo(ax, ay);
		g.endFill();
		g.filter = new h2d.filter.Glow(c, 0.6, 6, 1, 1, true);
		s.setFocus(s.widgets.indexOf(b));
	}

	/** tutorial: el boton del ordenador de a bordo que toca: Base de datos ESCorp, Contactar con la ESCorp o Nave (y en su submenu,
	    Modificar la nave: buildShip) */
	function tutoComputerButton() : Button {
		if( game == null || !Tutorial.active(game.info) ) return null;
		return switch( game.info.tuto.step ) {
			case Tutorial.DATABASE: computerDatabase;
			case Tutorial.CONTRACTS: computerEscorp;
			case Tutorial.COMPUTER: computerShip;
			default: null;
		}
	}

	/** confirmar el cambio de planeta principal (gratis la primera vez); hecho, la pantalla de licencias se rehace */
	function askMainPlanet( parent : Screen, id : Int, name : String ) {
		var price = Licenses.mainPrice(universe());
		var warn = price == 0 ? Lang.t("licenses.ask.free") : Lang.t("licenses.ask.paid").split("%n%").join("" + price);
		// la sauvegarde d'equipement del planeta principal es la del de ahora: se pierde (EscorpUpgrades.mainChanged)
		if( EscorpUpgrades.has(game.info, EscorpUpgrades.KEEP_MAIN) ) warn += "\n" + Lang.t("licenses.ask.keepmain");
		askConfirm(parent, Lang.t("licenses.ask").split("%name%").join(name), warn, Theme.ACCENT, function() {
			var err = Licenses.setMain(game.info, id);
			if( err != null ) {
				showToast(err, 4);
				return;
			}
			if( game.net != null ) game.net.sentEcon(EMainPlanet, "", id);
			onUpgradeChanged();
			openLicenses();
		});
	}

	/** boton Abandonar de la ventana de un planeta con licencia: nunca el principal ni con otros jugadores dentro; con confirmacion */
	function askAbandon( p : ExpData.ExpPlanet, s : ExpData.ExpSystem ) {
		if( explorer == null || spaceInfo == null ) return;
		if( Licenses.isMain(universe(), p.id) ) {
			showToast(Lang.t("license.keepmain"), 5);
			return;
		}
		// uno cedido por otro jugador (ForeignMap): con su id de verdad, el del sitio de los que esten en el
		var real = ForeignMap.abandonable(p.id, universe());
		var pid = real >= 0 ? real : p.id;
		if( occupiedToast(pid) ) return;
		explorer.paused = true;
		var t = real >= 0 ? ForeignMap.target(p.id) : null;
		askConfirm(null, Lang.t("abandon.ask").split("%name%").join(p.name), Lang.t("abandon.warn"), Theme.DANGER, function() {
			// el cedido, con su galaxia y su numero (CLeaveAccess de su propietario): CAbandon solo lleva el numero, que puede ser
			// tambien el de una licencia suya o el de otro cedido (el servidor no sabria cual)
			if( t != null ) {
				if( mp != null && mp.isPlaying() ) mp.client.send(CLeaveAccess(t.pub, t.pid));
			} else releaseLicense(pid);
		}, function() {
			if( explorer != null ) explorer.paused = false;
		});
	}

	/**
	 * multijugador: renunciar al planeta de otro jugador que te ha invitado (mapId: su id en el mapa, ForeignMap), desde su ventana
	 * en el mapa (parent null) o desde el ordenador de a bordo estando en el, con confirmacion. El servidor lo quita de sus
	 * invitados (CLeaveAccess), lo devuelve al espacio si esta en el (SPlanetLost) y manda el mapa sin el planeta (SForeign)
	 */
	function askGiveUp( mapId : Int, name : String, parent : Screen, ?onClose : Void -> Void ) {
		var t = mp == null ? null : ForeignMap.guestOf(mapId, mp.foreign);
		// con otra pregunta abierta askConfirm no hace nada: el mapa no se queda parado
		if( t == null || (modal != null && modal.parent != null) ) return;
		if( parent == null && explorer != null ) explorer.paused = true;
		askConfirm(parent, Lang.t("mp.giveup.ask").split("%name%").join(name), "", Theme.DANGER, function() {
			if( mp == null || !mp.isPlaying() ) return;
			// en el mapa, la ventana se cierra (el mapa se rehace sin el planeta cuando llega SForeign, refreshForeign)
			if( parent == null && explorer != null ) @:privateAccess explorer.closeWindow();
			else resume();
			mp.client.send(CLeaveAccess(t.pub, t.pid));
		}, onClose);
	}

	/**
	 * Abandona el planeta pid, ya confirmado (desde el mapa o desde Liberar una licencia). En solo, enseguida (applyRelease); en
	 * multijugador lo decide el servidor (CAbandon: no con otros jugadores dentro) y se hace aqui al llegar su SPatch "licenses"
	 */
	function releaseLicense( pid : Int ) {
		if( mp != null ) {
			if( mp.isPlaying() ) mp.client.send(CAbandon(pid));
			return;
		}
		applyRelease(game != null ? game.info : spaceInfo, pid);
	}

	/** multijugador: los planetas que el servidor acaba de abandonar (SPatch "licenses" con abandonados nuevos) se abandonan aqui */
	function releasedByServer( info : SaveInfo, json : String ) {
		var v : Dynamic = try haxe.Json.parse(json) catch( e : Dynamic ) return;
		var l = NetSanitize.licenses(v);
		var uni = info.uni;
		if( l == null || l.abandoned == null || uni == null ) return;
		var before = new Map<Int, Bool>();
		if( uni.abandoned != null ) for( id in uni.abandoned ) before.set(id, true);
		// solo los planetas del mapa, una vez cada uno: applyRelease rehace el mapa por cada uno, y un servidor roto u hostil podia
		// mandar cientos de miles de numeros (minutos parado)
		var d = ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone);
		for( id in l.abandoned )
			if( !before.exists(id) && ExpData.ExpOffline.planet(d, id) != null ) {
				before.set(id, true);
				applyRelease(info, id);
			}
	}

	/**
	 * abandona el planeta pid de la partida (Licenses.abandon) y lo ensena: en el mapa se apaga o su sistema deja sitio a otro, en
	 * Liberar una licencia se rehace la lista. Se guarda enseguida: no se puede deshacer recargando
	 */
	function applyRelease( info : SaveInfo, pid : Int ) {
		var uni = info.uni;
		if( uni == null ) return;
		var onMap = game == null && explorer != null && info == spaceInfo;
		var d = onMap ? explorer.infos : ExpData.ExpOffline.make(uni.seed, uni.start, null, null, null, uni.gone);
		var f = ExpData.ExpOffline.planet(d, pid);
		if( f == null ) return;
		var gone = Licenses.abandon(info, f.p, f.s);
		if( onMap ) {
			if( gone ) explorer.abandoned(f.p, f.s.id, ExpData.ExpOffline.replaceSystem(explorer.infos, f.s.id, Licenses.newSystem(uni)));
			else explorer.abandoned(f.p);
		}
		showToast(Lang.t(gone ? "abandon.gone" : "abandon.freed"), gone ? 7 : 4);
		saveGame(false);
		if( currentName == "release" && current != null && current.visible ) openRelease();
	}

	/** ventana de confirmacion (como askSkip): titulo, aviso (de color col) y No / Si. parent queda inactivo mientras tanto.
	    host: donde se pone (ui; los paneles que van encima de ui, como los contratos, la ponen en s2d para que se vea) */
	/** la zona de texto de la ventana de confirmacion abierta, si no cabe (askConfirm) */
	var modalScroll : KubScroll;

	function askConfirm( parent : Screen, title : String, warn : String, col : Int, onYes : Void -> Void, ?onClose : Void -> Void, ?host : h2d.Object, ?yesLabel : String, ?noLabel : String, ?onNo : Void -> Void ) {
		if( modal != null && modal.parent != null ) return;
		if( parent != null ) parent.active = false;
		var m = new Screen(host != null ? host : ui);
		var bg = new h2d.Graphics(m);
		var t = Theme.text(m, title, 2.2, Theme.TEXT, 290, 0);
		t.maxWidth = 700 / t.scaleX;
		t.textAlign = Center;
		var n = Theme.text(m, warn, 1.7, col, 290, 0);
		n.maxWidth = 700 / n.scaleX;
		n.textAlign = Center;
		// 300 de alto, o lo que pidan la pregunta y el aviso (en varias lineas llegaban a los botones)
		var textH = t.textHeight * t.scaleY + (StringTools.trim(warn) != "" ? 20 + n.textHeight * n.scaleY : 0);
		var h = Std.int(Math.max(300, 26 + textH + 30 + 52 + 28));
		// con un texto que no cabe en la ventana, el alto se queda en la ventana y el texto se desplaza
		var scrolls = h > H - 40;
		if( scrolls ) h = H - 40;
		var y0 = Std.int((H - h) * 0.5);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 260, y0, 760, h, Theme.PANEL, 1);
		Theme.rect(bg, 260, y0, 760, 4, col);
		t.y = y0 + 26;
		n.y = t.y + t.textHeight * t.scaleY + 20;
		modalScroll = null;
		if( scrolls ) {
			// entre el borde de arriba y los botones: el texto en una zona de 760 de ancho (la barra al borde)
			var box = new KubScroll(m, 760, h - 26 - 108);
			box.setPosition(260, y0 + 22);
			box.step = 40;
			t.maxWidth = (700 - ScrollBar.W_HOT) / t.scaleX;
			n.maxWidth = (700 - ScrollBar.W_HOT) / n.scaleX;
			t.setPosition(30, 4);
			n.setPosition(30, 4 + t.textHeight * t.scaleY + 20);
			box.content.addChild(t);
			box.content.addChild(n);
			box.contentH = n.y + n.textHeight * n.scaleY + 10;
			box.done();
			modalScroll = box;
		}
		// 210 de ancho, o lo que pida su texto (Se reconnecter se salia del boton); los dos juntos, centrados donde estaban
		var noText = noLabel != null ? noLabel : Lang.t("no"), yesText = yesLabel != null ? yesLabel : Lang.t("yes");
		inline function buttonW( s : String ) {
			var l = Theme.text(null, s, 2.2, Theme.TEXT);
			return Std.int(Math.max(210, Math.ceil(l.textWidth * l.scaleX) + 44));
		}
		var noW = buttonW(noText), yesW = buttonW(yesText);
		var bx = Std.int(635 - (noW + 30 + yesW) * 0.5);
		var no = new Button(m, noText, noW, 52);
		var yes = new Button(m, yesText, yesW, 52);
		m.add(no, bx, y0 + h - 80);
		m.add(yes, bx + noW + 30, y0 + h - 80);
		m.setFocus(0);
		var close = function() {
			m.remove();
			if( parent != null ) parent.active = true;
			if( onClose != null ) onClose();
		};
		// onClose va con las dos respuestas (tambien antes de onYes); onNo solo con No o Volver
		var refuse = function() {
			close();
			if( onNo != null ) onNo();
		};
		no.onActivate = refuse;
		m.onBack = refuse;
		yes.onActivate = function() {
			close();
			onYes();
		};
		modal = m;
	}

	// ---------------------------------------------------------------- explorador (mapa de estrellas)

	public var explorer : Explorer;
	var pendingExplorer = 0;
	/** la partida mientras estas en el espacio: el planeta no esta cargado (en el original el mapa era otra pagina) */
	var spaceInfo : SaveInfo;
	/** reglas del viaje espacial (base para lo que se anada al espacio) */
	var space : Space;
	/** imagenes de la nave para el mapa: se hacen con la nave cargada (al despegar) y sirven hasta el siguiente despegue */
	var shipFrames : Array<flash.display.BitmapData>;

	public function startExplorer() {
		if( game != null && (game.hangar != null || game.info.mothership == true) ) return;
		current = null;
		ui.removeChildren();
		screens = new Map();
		state = Loading;
		hud.visible = false; msgText.visible = false;
		showLoading(Lang.t("explore.loading"));
		pendingExplorer = 2; // se deja pintar la pantalla de carga antes de generar el mapa
	}

	/** el universo de la partida (se crea con la primera apertura del mapa si la partida es antigua) */
	function universe() : SaveData.UniInfo {
		var info = game != null ? game.info : spaceInfo;
		// el planeta en el que estas es el inicial: tiene licencia y es el principal (Licenses)
		if( info.uni == null )
			info.uni = { seed : info.seed, planetId : 0, pos : [2, 0], start : { seed : info.seed, biome : info.biome, size : info.sizeChunks }, planets : [],
				licenses : [0], main : 0, mainChanges : 0, abandoned : [], gone : [] };
		return info.uni;
	}

	// ---------------------------------------------------------------- hangar (EditShip)

	var hangarReturn : SaveInfo;
	var hangarOrig : String;
	var hangarSynth : Map<String, Bool>;

	function leaveGame() {
		closeInventory();
		closeStorage();
		closePalette();
		closeShop();
		closeContracts();
		closeDatabase();
		closeChest();
		closeSign(null);
		motherChests = null;
		// una nave del hangar sin respuesta (la partida se ha cerrado antes): no se espera mas
		hangarSave = null;
		game.dispose();
		if( invBar != null ) {
			invBar.remove();
			invBar = null;
		}
		game.world.dispose();
		game = null;
		ui.removeChildren();
		screens = new Map();
	}

	/** nave nodriza: la nave del robot comerciante (al acoplarse desde el mapa; o --script con "mothership") */
	public function startMothership() {
		if( game == null || game.hangar != null ) return;
		var cur = game.toInfo();
		hangarReturn = cur;
		// las cantinas de tu nave aparcada son las de a bordo (ShipChests): la misma lista, tambien si aun no habia ninguna (se creaba
		// solo en la copia y lo dejado en ella se perdia al salir)
		if( cur.chests == null ) cur.chests = [];
		var h : SaveInfo = Reflect.copy(cur);
		h.inv = Inv.copy(cur.inv);
		h.market = Market.copy(cur.market);
		h.mothership = true;
		leaveGame();
		startGame(h);
	}

	public function startHangar() {
		if( game == null || game.hangar != null ) return;
		// las cantinas de las zonas del sintetizador de a bordo, que el hangar no tiene (GameView.setHangarSynth)
		hangarSynth = game.ship == null ? null : ShipChests.inCraftZones(game.ship.world, game.ship.crafts);
		var cur = game.toInfo();
		hangarReturn = cur;
		var h : SaveInfo = Reflect.copy(cur);
		h.inv = Inv.copy(cur.inv);
		// las cantinas de la nave tienen un solo contenido, el de a bordo (ShipChests): en el hangar no se abren ni se quitan con algo
		// dentro, y esta copia solo dice cuales estan llenas (en multijugador, como las tiene el servidor: SPatch "chests")
		h.chests = copyChests(cur.chests);
		h.hangar = true;
		leaveGame();
		startGame(h);
	}

	static function copyChests( l : Array<{ key : String, t : Protocol.BlockInventory }> ) {
		return l == null ? null : [for( c in l ) { key : c.key, t : [for( s in c.t ) s == null ? null : { k : s.k, n : s.n }] }];
	}

	/** EditShip.returnToShip: con cambios validos se guarda la nave (y el inventario); si no son validos, se pregunta */
	function exitHangar() {
		// ya mandada al servidor: se espera su respuesta (hangarSaved)
		if( hangarSave != null ) return;
		var b64 = haxe.crypto.Base64.encode(game.hangarShip());
		if( b64 == hangarOrig ) {
			// la nave no ha cambiado: el inventario de antes (las cantinas no se han tocado)
			backFromHangar();
			return;
		}
		if( game.hangarValid ) {
			// multijugador: el servidor mira la nave y el inventario (ServerShip.saveShip) y se sale con lo que el diga
			// (hangarSaved), como en el original (EditShip.returnToShip: lock). Antes se volvia en el acto con esta nave: si el
			// servidor no la aceptaba, se seguia viendo a bordo hasta volver a cargarla, sin ser la suya
			if( mp != null && mp.isPlaying() ) {
				hangarSave = { seq : ++hangarSeq, ship : b64, refused : false, serverShip : null };
				mp.client.send(CSaveShip(hangarSave.seq, game.hangarShip(), ServerItems.netInv(game.inv.inv)));
				return;
			}
			hangarReturn.inv = Inv.copy(game.inv.inv);
			useHangarShip(b64);
			backFromHangar();
			return;
		}
		state = Paused;
		captureMouse(false);
		hud.visible = false;
		msgText.visible = false;
		var m = new Screen(ui);
		var bg = new h2d.Graphics(m);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, 290, 250, 700, 220, Theme.PANEL, 1);
		Theme.rect(bg, 290, 250, 700, 4, Theme.DANGER);
		var t = Theme.text(m, Lang.t("hangar.exit_ship_no_save"), 1.9, Theme.TEXT, 0, 290);
		t.x = (W - t.textWidth * t.scaleX) * 0.5;
		var no = new Button(m, Lang.t("no"), 210, 52);
		var yes = new Button(m, Lang.t("yes"), 210, 52);
		m.add(no, 410, 390);
		m.add(yes, 650, 390);
		m.setFocus(0);
		var stay = function() {
			m.remove();
			resume();
		};
		no.onActivate = stay;
		m.onBack = stay;
		yes.onActivate = function() {
			m.remove();
			backFromHangar();
		};
		// el modal se actualiza desde update(): antes no estaba ni en modal ni en current y la ventana no hacia caso al teclado ni
		// al mando (Esc no la cerraba, las flechas no movian el foco)
		modal = m;
	}

	/** la nave nueva del hangar (b64) pasa a la partida a la que se vuelve */
	function useHangarShip( b64 : String ) {
		hangarReturn.shipData = b64;
		// las cantinas siguen como a bordo; las vacias que la nave nueva ya no tiene se borran (como ServerShip.saveShip)
		var after = ShipChests.containers(ShipData.load(haxe.crypto.Base64.decode(b64)));
		ShipChests.prune(hangarReturn.chests, k -> after.exists(k));
		hangarReturn.shipEdits = [];
		hangarReturn.px = hangarReturn.py = hangarReturn.pz = -1;
		Tutorial.repaired(hangarReturn);
	}

	/**
	 * multijugador: la nave mandada al salir del hangar (CSaveShip) mientras el servidor no contesta; el jugador espera en las
	 * casillas de salida. seq fuera de los de NetGame (cuentan desde 0 en cada planeta) y de CCreative (0): su SInventory es la
	 * respuesta, con SPatch "ship" delante si no la acepta
	 */
	var hangarSave : { seq : Int, ship : String, refused : Bool, serverShip : String };
	static var hangarSeq = 1 << 24;

	/**
	 * respuesta del servidor a la nave del hangar: se sale con su inventario y, si no la acepto, con su nave (la de antes, con lo
	 * puesto a bordo en las zonas del sintetizador, que el servidor no ha tocado)
	 */
	function hangarSaved( inv : NetInv ) {
		var save = hangarSave;
		hangarSave = null;
		if( game == null || game.hangar == null || hangarReturn == null ) return;
		netToInv(hangarReturn.inv, inv);
		if( save.refused ) {
			hangarReturn.shipData = save.serverShip;
			loadToast = Lang.t("mp.ship.refused");
		} else useHangarShip(save.ship);
		backFromHangar();
	}

	/** el inventario como lo manda el servidor, sin bloques ni cargas que no existan aqui (NetSanitize.netSlot: un servidor roto u hostil) */
	static function netToInv( live : Protocol.InventoryInfos, inv : NetInv ) {
		var t = live.t;
		for( k in 0...t.length ) t[k] = k < inv.t.length ? NetSanitize.netSlot(inv.t[k]) : null;
		live.charges.splice(0, live.charges.length);
		for( c in inv.charges ) if( NetSanitize.netCharge(c.c) ) live.charges.push({ c : c.c, n : c.n });
	}

	/** vuelta de la nave nodriza: lo comprado y vendido al robot (inventario, creditos, mercado) se lleva a la partida */
	function backFromMothership() {
		// modo de edicion: lo cambiado se guarda en mothership.bin y el inventario de la partida no se toca
		if( GameView.editMother && game != null ) {
			var ok = try Mothership.save(game.world) catch( e : Dynamic ) { Sys.stderr().writeString("nodriza: " + e + "\n"); false; }
			Sys.println(ok ? "Nave nodriza guardada" : "No se pudo guardar la nave nodriza");
			backFromHangar();
			return;
		}
		syncMothership();
		if( hangarReturn != null && hangarReturn.uni != null && hangarReturn.uni.space == true && shipFrames != null ) {
			var info = returnInfo();
			hangarReturn = null;
			leaveGame();
			toSpace(info);
			return;
		}
		backFromHangar();
	}

	/** lo comprado y vendido al robot pasa a la partida a la que se vuelve (al salir de la nodriza y al guardar dentro) */
	function syncMothership() {
		if( hangarReturn == null || game == null ) return;
		var m = game.toInfo();
		hangarReturn.inv = Inv.copy(game.inv.inv);
		hangarReturn.credits = m.credits;
		hangarReturn.market = Market.copy(m.market);
		// el stockage abierto aqui por primera vez (StorageData.ensure) se crea en la copia: pasa a la partida
		if( m.storage != null ) hangarReturn.storage = m.storage;
	}

	/** la partida a la que se vuelve del hangar o de la nodriza (o que se guarda estando dentro): el tiempo jugado dentro tambien cuenta */
	function returnInfo() : SaveInfo {
		if( hangarReturn != null ) hangarReturn.playSeconds = game.playSeconds;
		return hangarReturn;
	}

	function backFromHangar() {
		var info = returnInfo();
		hangarReturn = null;
		Tutorial.leftHangar(info);
		leaveGame();
		info.hangar = null;
		startGame(info);
	}

	/**
	 * Abre el mapa: en esta imagen, el despegue y las imagenes de la nave; los fondos del mapa se hacen despues en otro hilo con
	 * la pantalla de carga en marcha (Explorer.prepare) y el mapa se abre en openExplorer. Antes todo iba en una sola imagen:
	 * unos 10 s de juego congelado.
	 */
	function buildExplorer() {
		// cuando todo iba en una sola imagen, en un PC lento pasaba del minuto del vigilante de Heaps, que cerraba el juego con
		// "Program timeout (infinite loop?)"; mientras, se para
		hxd.System.allowTimeout = false;
		// despegue: los cambios del planeta quedan en la partida, que pasa al espacio, y el planeta se descarga
		var takeoff = game != null;
		Explorer.cometStart = null;
		if( takeoff ) {
			universe();
			var info = game.toInfo();
			// despegar de una cometa (Comets, añadido del port): ya no vuelve, y sus cambios se pierden; la nave sale en el mapa
			// donde estaba ella
			var c = info.comet;
			if( c != null && info.uni != null ) Explorer.cometStart = Comets.make(info.uni.seed, c.sys, c.slot);
			Comets.leave(info);
			// sin retocar: el retoque (por software) lo hace el hilo del mapa
			shipFrames = game.ship.captureFrames(engine, s3d, 192, 32, false);
			leaveGame();
			info.uni.space = true;
			info.uni.ship = null;
			spaceInfo = info;
		}
		var uni = universe();
		Explorer.shipBytes = Hangar.currentShip(spaceInfo);
		// activos: los planetas con licencia de la ESCorp (Licenses)
		var infos = ExpData.ExpOffline.make(uni.seed, uni.start, uni.licenses, uni.pos, uni.abandoned, uni.gone);
		// multijugador: los sistemas de otros jugadores donde este tiene planetas abiertos (ForeignMap)
		if( mp != null ) ForeignMap.inject(infos, mp.foreign);
		mapForeign = foreignKey();
		foreignStale = false;
		Explorer.robotStart = uni.robot;
		explorer = new Explorer(s2d, infos, shipFrames, takeoff ? Ship.finishFrame : null);
		hxd.System.allowTimeout = true;
		s2d.under(explorer);
		mapTakeoff = takeoff;
		// al despegar, leaveGame ha quitado la pantalla de carga
		showLoading(Lang.t("explore.loading"));
	}
	/** el mapa que se esta preparando viene de un despegue */
	var mapTakeoff = false;
	/** multijugador: la lista de SForeign con la que se hizo el mapa, y si ha cambiado despues (el mapa se rehace en refreshForeign) */
	var mapForeign = "";
	var foreignStale = false;

	function foreignKey() return mp == null ? "" : haxe.Json.stringify(mp.foreign);

	/**
	 * SForeign distinto del del mapa abierto (anadido del port): el mapa se rehace con los sistemas nuevos, cuando ya esta abierto
	 * y quieto (sin la pausa, una ventana, un salto ni una pregunta), con la nave y el robot donde estaban. Antes se rehacia al
	 * llegar, aunque la lista fuera la misma (el servidor la manda a todos en cada cambio de acceso: todo el mapa a la pantalla de
	 * carga), y mientras se preparaba tras un despegue el segundo mapa ya no era de despegue (sin CTakeoff: el servidor seguia
	 * con el jugador en el planeta)
	 */
	function refreshForeign() {
		if( !foreignStale || state != Exploring || explorer == null || !explorer.ready || current != null || explorer.paused
			|| (modal != null && modal.parent != null) || @:privateAccess (explorer.locked || explorer.serverLock || explorer.win != null) ) return;
		foreignStale = false;
		if( foreignKey() == mapForeign ) return;
		storeMapPos();
		Explorer.shipStart = universe().ship;
		explorer.dispose();
		explorer = null;
		startExplorer();
	}

	/** el mapa ya esta hecho (Explorer.prepare): se conecta con la partida y se muestra */
	function openExplorer() {
		ui.removeChildren();
		bar = null;
		var takeoff = mapTakeoff;
		var uni = universe();
		space = new Space(spaceInfo);
		space.tutorial = Tutorial.active(spaceInfo);
		space.unlimited = grantedLicenses;
		// los avisos largos (licencias) se quedan mas tiempo
		space.onRefuse = function(msg) showToast(msg, Math.max(2.2, msg.length * 0.06));
		explorer.onTravel = space.travel;
		explorer.canLand = space.canLand;
		explorer.canLeave = space.canLeave;
		explorer.canScan = space.canScan;
		explorer.canAbandon = space.canAbandon;
		explorer.isMain = function(p) return Licenses.isMain(uni, p.id);
		// cometas (Comets, añadido del port): no en el tutorial; su ventana dice el tiempo de amarre con la nave de ahora
		var tuto = Tutorial.active(spaceInfo);
		var dock = Comets.dockTime(Hangar.speedOf(Hangar.currentShip(spaceInfo)));
		explorer.cometOf = function(s) return tuto || ForeignMap.isForeign(s.id) ? null : Comets.of(uni, s);
		explorer.cometInfo = function(p) return Lang.t("exp.comet.info").split("%t%").join(Comets.clock(dock));
		explorer.addComet();
		explorer.onAbandon = askAbandon;
		// multijugador: renunciar al planeta de otro que te ha invitado
		explorer.canGiveUp = function(p) return mp != null && ForeignMap.guestOf(p.id, mp.foreign) != null;
		explorer.onGiveUp = function(p) askGiveUp(p.id, p.name, null, function() if( explorer != null ) explorer.paused = false);
		explorer.tutoTarget = space.tutorial ? TutoSetup.PLANET : -1;
		explorer.onUnlock = space.unlock;
		explorer.onPause = openMapPause;
		explorer.onLand = landOnPlanet;
		explorer.onPos = function( pos ) {
			universe().pos = pos;
			space.moved(pos);
			// multijugador: al servidor ya (CMap)
			mpMap(true);
		};
		explorer.onDock = dockRobot;
		state = Exploring;
		dim.visible = false;
		captureMouse(false);
		if( takeoff ) {
			space.takeoff();
			// multijugador: el jugador deja el planeta (los demas dejan de verlo)
			if( mp != null ) mp.client.send(CTakeoff);
			mpHeld = [];
			mpRights = 0;
			mpSharedKeep = false;
			tutorial.takeoff();
			// se guarda en cuanto el mapa se ha dibujado (para la miniatura); si antes se cierra la ventana, se guarda igual
			takeoffSave = 1.0;
		}
		if( saveOnMap ) {
			saveOnMap = false;
			takeoffSave = 1.0;
		}
		if( mapToast != null ) {
			// el aviso de la ESCorp al pasar el tutorial es largo: se deja mas tiempo para leerlo
			showToast(mapToast, 7);
			mapToast = null;
		}
	}
	var takeoffSave = 0.;

	/** la partida en curso: la del planeta cargado o, en el espacio, la del mapa */
	public function curInfo() : SaveInfo return game != null ? game.info : spaceInfo;

	/** pruebas: aterrizar en el planeta del que despegaste */
	/** pruebas (multijugador): aterrizar en el primer planeta abierto de otro jugador del mapa */
	public function devLandForeign() {
		if( explorer == null ) return;
		for( s in explorer.infos.systems )
			if( ForeignMap.isForeign(s.id) )
				for( p in s.planets )
					if( p.status == PInvited || p.status == PVisit ) {
						landOnPlanet(p, s);
						return;
					}
		Sys.println("landforeign: ningun planeta abierto de otro");
	}

	public function devLandHome() {
		if( explorer == null ) return;
		var id = universe().planetId;
		for( s in explorer.infos.systems )
			for( p in s.planets )
				if( p.id == id ) {
					landOnPlanet(p, s);
					return;
				}
	}

	/** pruebas: como Menu principal y Continuar con esta partida */
	public function devReload() {
		var id = curInfo().id;
		toMainMenu();
		startGame(SaveData.read(id));
	}

	/** abre el mapa con la partida en el espacio (al cargarla o al salir de la nave nodriza), con la nave donde estaba */
	function toSpace( info : SaveInfo ) {
		spaceInfo = info;
		Explorer.shipStart = info.uni.ship;
		startExplorer();
	}

	/** la posicion de la nave y del robot en el mapa pasan a la partida (para guardarla) */
	function storeMapPos() {
		// mapa aun sin abrir (Explorer.prepare): nada se ha movido desde lo que dice la partida
		if( explorer == null || !explorer.ready ) return;
		var uni = universe();
		var rp = explorer.robotPos();
		if( rp != null ) uni.robot = rp;
		uni.ship = explorer.shipPos();
	}

	/** aterrizar en un planeta del mapa: se guardan los cambios del planeta actual y se carga el elegido (o se crea si es nuevo) */
	function landOnPlanet( p : ExpData.ExpPlanet, s : ExpData.ExpSystem ) {
		// multijugador: planeta de otro jugador (ForeignMap): sin licencia ni cambios en la galaxia propia; el servidor da el terreno
		var foreign = mp != null ? ForeignMap.target(p.id) : null;
		if( foreign != null ) {
			var old = spaceInfo;
			storeMapPos();
			// donde estaba en el mapa (y lo recorrido), antes de CLand: el servidor lo guarda en su partida (CMap)
			mpMap(true);
			space.land(p);
			space = null;
			takeoffSave = 0;
			old.uni.space = null;
			old.uni.planetId = p.id;
			old.comet = null;
			explorer.dispose();
			explorer = null;
			spaceInfo = null;
			dim.visible = true;
			ui.removeChildren();
			screens = new Map();
			old.px = old.py = old.pz = -1;
			old.yaw = old.pitch = 0;
			pendingLand = old;
			state = Loading;
			showPlanetLoading();
			// lo que llego del planeta anterior despues de CTakeoff no es de este (NetGame.apply lo pondria con su tamano); lo de
			// este (sus sueltos: ServerWorlds.enterRow) llega despues de CLand y antes de SPlanetData
			mpHeld = [];
			mp.client.send(CLand(foreign.pub, foreign.pid));
			return;
		}
		var old = spaceInfo;
		storeMapPos();
		// multijugador: lo recorrido hasta aqui, antes de CLand (el sitio en el mapa lo pone el servidor al aterrizar, como aqui)
		mpMap(true);
		space.land(p);
		space = null;
		takeoffSave = 0;
		var uni = universe();
		uni.pos = [2, p.id];
		uni.space = null;
		uni.ship = null;
		// los cambios del planeta del que despegaste se guardan con su id (si aun tiene licencia: abandonado, se pierden)
		uni.planets = uni.planets.filter(function(q) return q.id != uni.planetId);
		if( Licenses.has(uni, uni.planetId) ) uni.planets.push({ id : uni.planetId, edits : old.edits, shipAt : old.shipAt, genVersion : old.genVersion,
			events : old.events, seed : old.seed, biome : old.biome, size : old.sizeChunks });
		var target : SaveData.UniPlanet = null;
		for( q in uni.planets ) if( q.id == p.id ) target = q;
		uni.planets = uni.planets.filter(function(q) return q.id != p.id);
		uni.planetId = p.id;
		// escanear gasta una licencia; el primer planeta pasa a ser el principal (Licenses). Una cometa no (Comets, añadido del
		// port): se cuenta su tiempo de amarre con la velocidad de la nave
		if( p.comet == null ) Licenses.claim(old, p.id);
		old.comet = p.comet == null ? null : { sys : s.id, slot : p.comet, left : Comets.dockTime(Hangar.speedOf(Hangar.currentShip(old))) };
		explorer.dispose();
		explorer = null;
		spaceInfo = null;
		dim.visible = true;
		ui.removeChildren();
		screens = new Map();
		// misma partida: el inventario, la nave y el universo son de toda la partida; el terreno es el del planeta elegido
		// un planeta ya visitado se genera como entonces (su cabecera en la partida), aunque el mapa dijera otra cosa (anadido del port)
		old.seed = target != null && target.seed != null ? target.seed : p.seed;
		old.biome = target != null && target.biome != null ? target.biome : p.biome;
		old.sizeChunks = target != null && target.size != null ? target.size : p.size;
		old.edits = target != null ? target.edits : [];
		old.shipAt = target != null ? target.shipAt : null; // donde se dejo la nave en ese planeta (anadido del port)
		// el generador con el que se visito por primera vez; un planeta sin cambios guardados sale con el de ahora (anadido del port)
		old.genVersion = target != null ? SaveData.genVersion(target.genVersion) : gen.Generator.VERSION;
		// y los eventos del calendario de entonces (el Sapin de Noel); uno que se pisa por primera vez, los de hoy (anadido del port)
		old.events = target != null ? target.events : CalendarEvents.active();
		old.px = old.py = old.pz = -1;
		old.yaw = old.pitch = 0;
		// multijugador: el terreno es del servidor; se pide y la partida empieza cuando llega (onMpMessage, SPlanetData)
		if( mp != null ) {
			pendingLand = old;
			state = Loading;
			showPlanetLoading();
			// como arriba: nada del planeta anterior en el nuevo
			mpHeld = [];
			mp.client.send(CLand("", p.id));
			return;
		}
		startGame(old);
	}

	/** Rejoindre en un planeta de otra galaxia: no esta en el mapa (planetId sin planeta: ni licencia, ni acceso, ni Renunciar) */
	static inline var JOINED = -1;

	/**
	 * Rejoindre: el jugador esta en un planeta (NetPlayer.place: su bioma) o en el hangar (se va desde su nave: el servidor mira que
	 * este en un planeta), no en el espacio, la nodriza ni una cometa
	 */
	static function joinable( place : String ) : Bool {
		var i = place.indexOf("|");
		var at = i < 0 ? place : place.substr(0, i);
		return at != "" && at != ClientPlace.code(WMother) && !CometRules.isComet(at);
	}

	/**
	 * Rejoindre (moderadores y administradores, anadido del port): ir con la nave al planeta donde esta el jugador id (place: su
	 * sitio en la lista). Se deja donde se estaba (un planeta o el mapa) como al aterrizar, con la pantalla de carga, y el servidor
	 * manda el terreno (SPlanetData), antes el sitio a pie junto al jugador (SJoinSpot; sin el, en la nave), o, si ya no se puede,
	 * devuelve al espacio (SPlanetLost). Al despegar de alli se sale al sector de su galaxia (ExpOffline.joinSector): el sistema del
	 * otro no esta en su mapa
	 */
	function staffJoin( id : Int, place : String ) {
		if( mp == null || !mp.isPlaying() || !mp.isManager() ) return;
		if( !canStaffJoin() ) {
			showToast(Lang.t("mp.goto.notnow"));
			return;
		}
		var onMap = game == null;
		var info : SaveInfo;
		if( onMap ) {
			storeMapPos();
			// donde estaba la nave y lo recorrido, antes de CStaffJoin: el servidor saca de ahi el sitio en el sector (joinSector)
			mpMap(true);
			info = spaceInfo;
			explorer.dispose();
			explorer = null;
			spaceInfo = null;
			space = null;
		} else {
			info = game.toInfo();
			leaveGame();
		}
		// desde una cometa: ya no se vuelve a ella, como al despegar
		Comets.leave(info);
		var uni = info.uni;
		if( uni != null ) {
			// al sector de su galaxia (el servidor hace lo mismo)
			ExpData.ExpOffline.joinSector(uni);
			// de su galaxia (la lista dice cual: "|planeta"), como aterrizar en el; si no, ninguno
			var own = PlayerList.placePid(place);
			uni.planetId = own >= 0 ? own : JOINED;
			uni.space = null;
		}
		takeoffSave = 0;
		mpRights = 0;
		mpSharedKeep = false;
		dim.visible = true;
		hud.visible = false;
		msgText.visible = false;
		captureMouse(false);
		info.px = info.py = info.pz = -1;
		info.yaw = info.pitch = 0;
		pendingLand = info;
		joinSpot = null;
		state = Loading;
		showPlanetLoading();
		// como al aterrizar: nada del sitio de antes en el planeta nuevo
		mpHeld = [];
		mp.client.send(CStaffJoin(id));
	}

	/** Rejoindre se puede desde aqui: el mapa (listo, sin bloquear) o un planeta (no el hangar ni la nodriza), fuera del tutorial */
	function canStaffJoin() : Bool {
		var onMap = game == null && explorer != null && explorer.ready && spaceInfo != null && @:privateAccess !(explorer.locked || explorer.serverLock);
		var onPlanet = game != null && game.net != null && game.hangar == null && game.info.mothership != true;
		return pendingLand == null && (onMap || onPlanet) && !Tutorial.active(curInfo());
	}

	/**
	 * /join pseudo en el chat (administradores, anadido del port): el servidor busca al jugador (CJoinByName) y contesta: junto a el
	 * si esta en el mismo planeta (SJoinSpot), Rejoindre si esta en otro (SJoinGo), o una linea en el chat (SNotice "cmd.*").
	 * Pilotando no (el sitio a pie no se aplica: GameView.netJoinSpot), ni desde donde no se puede ir (canStaffJoin)
	 */
	function joinCommand( name : String ) {
		if( mp == null || !mp.isPlaying() ) return;
		if( !canStaffJoin() || (game != null && game.piloting) ) {
			if( chatBox != null ) chatBox.local(Lang.t("cmd.join.notnow"));
			return;
		}
		mp.client.send(CJoinByName(name));
	}

	/**
	 * /seed en el chat (administradores, anadido del port): en el planeta donde se esta, lo que hace falta para generar otra vez su
	 * terreno en una prueba, solo en tu chat: su clave en el servidor, su bioma, su semilla, su tamano, la version del generador y
	 * los eventos del calendario de su primera generacion (los de SPlanetData), y las opciones de la partida de prueba que lo generan
	 * igual (--seed, --bgbiome, --size, --genversion, --events: devrun.ps1 -Extra), copiadas al portapapeles. Sin los cambios de los
	 * jugadores (estan en la base del servidor, con esa clave). En el espacio, el hangar o la nodriza, una linea que lo dice
	 */
	function seedCommand() {
		if( chatBox == null ) return;
		var g = game;
		if( state != Playing || g == null || g.hangar != null || g.info.mothership == true ) {
			chatBox.local(Lang.t("cmd.seed.noplanet"));
			return;
		}
		var i = g.info, gv = SaveData.genVersion(i.genVersion);
		var ev = i.events == null || i.events.length == 0 ? null : CalendarEvents.encode(i.events);
		var info = Lang.t("cmd.seed.info").split("%k%").join(mpPlanetKey).split("%b%").join(ExpData.ExpOffline.biomeName(i.biome))
			.split("%s%").join("" + i.seed).split("%t%").join("" + i.sizeChunks).split("%v%").join("" + gv)
			.split("%e%").join(ev == null ? Lang.t("cmd.seed.none") : ev);
		var args = "--seed=" + i.seed + " --bgbiome=" + i.biome + " --size=" + i.sizeChunks + " --genversion=" + gv + " --events=" + (ev == null ? "none" : ev);
		var copied = try hxd.System.setClipboardText(args) catch( e : Dynamic ) false;
		chatBox.local(info);
		chatBox.local(Lang.t(copied ? "cmd.seed.copied" : "cmd.seed.test").split("%c%").join(args), Theme.TEXT);
	}

	/** acoplarse al robot comerciante desde el mapa: se entra en su nave (la nodriza, con la tienda y tu nave aparcada).
	    Al salir se vuelve al mapa, donde te acoplaste; si guardas dentro, la partida sigue en el espacio */
	function dockRobot() {
		storeMapPos();
		// multijugador: donde se acopla, antes de entrar en la nodriza (CMap, luego CWhere)
		mpMap(true);
		space.dock();
		space = null;
		takeoffSave = 0;
		var info = spaceInfo;
		explorer.dispose();
		explorer = null;
		spaceInfo = null;
		dim.visible = true;
		hangarReturn = info;
		var h : SaveInfo = Reflect.copy(info);
		h.inv = Inv.copy(info.inv);
		h.market = Market.copy(info.market);
		h.mothership = true;
		startGame(h);
	}

	/** conversacion con el robot comerciante abierta (RobotDialog) */
	var robotDialog : RobotDialog;

	/**
	 * Hablar con el robot comerciante de la nave nodriza (anadido del port): la terminal ambar de la ESCorp abajo de la pantalla
	 * (RobotDialog), con lo que dice y las respuestas Comerciar, Charlar y Adios. La camara se gira hasta mirarlo
	 * (updateRobotDialog) y el mundo sigue (el robot se mueve y habla); el jugador no se mueve mientras tanto.
	 */
	public function openRobotTalk() {
		if( state != Playing || game == null || shop != null || robotDialog != null ) return;
		var r = game.merchantRobot();
		if( r == null ) return;
		game.stopSounds();
		state = Paused;
		captureMouse(false);
		hud.visible = false; msgText.visible = false;
		var d = new RobotDialog(ui, r, !Tutorial.active(game.info));
		d.onTrade = function() {
			closeRobotTalk();
			openShop();
		};
		d.onBye = closeRobotTalk;
		robotDialog = d;
		screens.set("robot", d);
		show("robot");
		centerMouse();
	}

	function closeRobotTalk() {
		if( robotDialog == null ) return;
		robotDialog.close();
		robotDialog = null;
		screens.remove("robot");
		if( currentName == "robot" ) resume();
	}

	/** con la conversacion abierta, la camara se gira despacio hasta mirar la cabeza del robot */
	function updateRobotDialog( dt : Float ) {
		if( robotDialog == null || game == null ) return;
		var h = robotDialog.robot.headPos();
		var dx = h.x - game.px, dy = h.y - game.py, dz = h.z - 0.35 - (game.pz + game.viewZ);
		var yaw = Math.atan2(dy, dx), pitch = Math.atan2(dz, Math.sqrt(dx * dx + dy * dy));
		var d = yaw - game.yaw;
		while( d > Math.PI ) d -= Math.PI * 2;
		while( d < -Math.PI ) d += Math.PI * 2;
		var k = Math.min(1, dt * 5);
		game.yaw += d * k;
		game.pitch += (pitch - game.pitch) * k;
	}

	function openComputer() {
		if( state != Playing ) return;
		game.stopSounds();
		// en la nave nodriza: el ordenador del puesto del robot abre la tienda; el de tu nave aparcada la hace despegar
		if( game != null && game.info.mothership == true ) {
			if( game.isRobotComputer() ) {
				openShop();
				return;
			}
			// el de tu nave aparcada: despegar o abrir su stockage (ShipStorage), en un menu como el del ordenador de a bordo
			state = Paused;
			captureMouse(false);
			hud.visible = false; msgText.visible = false;
			show("mothercomputer");
			centerMouse();
			return;
		}
		// Paused deja los controles al menu, pero el juego sigue (update)
		state = Paused;
		captureMouse(false);
		hud.visible = false; msgText.visible = false;
		showComputer();
		centerMouse();
	}

	/** el submenu Nave del ordenador de a bordo ofrece Pilotar la nave: donde se puede pilotar (GameView.canPilot) y, en aventura,
	    solo sobre el planeta principal (GameView.pilotLicensed) */
	function pilotOffered() return game != null && game.canPilot() && game.pilotLicensed();

	/**
	 * el boton del planeta del ordenador de a bordo (multijugador): "access" en uno tuyo (Acceso al planeta), "giveup" en el de otro
	 * que te ha invitado (Renunciar a este planeta, ForeignMap.guestOf); null fuera del multijugador, en el tutorial o en la nodriza
	 */
	function planetButton() : String {
		if( game == null || game.net == null || mp == null || !mp.isPlaying() || game.info.uni == null || game.info.mothership == true
			|| Tutorial.active(game.info) ) return null;
		var here = game.info.uni.planetId;
		if( mpRights & (ROwner : Int) != 0 && Licenses.has(game.info.uni, here) ) return "access";
		return ForeignMap.guestOf(here, mp.foreign) != null ? "giveup" : null;
	}

	/** Ordenador de a bordo > Acceso al planeta: el tuyo en el que estas */
	function openPlanetAccess() {
		if( game == null || game.info.uni == null ) return;
		var here = game.info.uni.planetId;
		var planets = Licenses.planets(game.info.uni);
		openAccess(here, planets.exists(here) ? planets.get(here).name : "?");
	}

	/** lo que decidia los botones del menu del ordenador guardado (computerLayout) */
	var computerKey : String = null;

	/**
	 * lo que decide los botones del menu del ordenador: el boton del planeta (multijugador) y, en el tutorial, los que ya salen
	 * (Stockage y Licencias no; Contactar con la ESCorp y la Base de datos desde sus pasos)
	 */
	function computerLayout() : String {
		var info = game == null ? null : game.info;
		return planetButton() + "|" + Tutorial.active(info) + "|" + Tutorial.contractsAllowed(info) + "|" + Tutorial.databaseAllowed(info);
	}

	/**
	 * el menu del ordenador se guarda (al volver de las licencias o de un submenu): si ya no salen los mismos botones (otro boton
	 * del planeta, un paso del tutorial que trae el suyo, el tutorial acabado), se rehace. Despues, el boton del paso del tutorial
	 * se marca (tambien al volver de un submenu: el paso puede haber cambiado en el)
	 */
	function showComputer() {
		var old = screens.get("computer");
		var rebuild = old != null && computerKey != computerLayout();
		if( rebuild ) {
			old.remove();
			screens.remove("computer");
		}
		show("computer");
		// como al abrirlo (centerMouse): el boton que queda bajo el puntero no se lleva el foco hasta que se mueva el raton
		if( rebuild ) current.holdHover();
		markTutoButton(current, tutoComputerButton());
	}

	/** boton de la Base de datos ESCorp del ordenador de a bordo (en el tutorial, desde su paso) */
	var computerDatabase : Button;
	/** boton Stockage del ordenador de a bordo (no sale durante el tutorial) */
	var computerStorage : Button;

	/** boton Contactar con la ESCorp del ordenador de a bordo (en el tutorial, desde el paso de los contratos) */
	var computerEscorp : Button;

	/** Esc en el mapa de estrellas: el mapa se para y se abre este menu */
	function openMapPause() {
		if( explorer == null ) return;
		explorer.paused = true;
		pausedThisFrame = true; // el mismo Esc no lo cierra
		show("mappause");
	}

	function closeMapPause() {
		current = null;
		ui.removeChildren();
		screens = new Map();
		if( explorer != null ) explorer.paused = false;
	}

	/** para volver al planeta se aterriza en el; Menu principal guarda la partida en el espacio */
	function buildMapPause() : Screen {
		var tuto = Tutorial.active(spaceInfo);
		// multijugador: la Administracion (o los jugadores conectados) tambien desde el espacio
		var online = mp != null && mp.isPlaying();
		var h = 308 + (tuto ? 62 : 0) + (online ? 62 : 0);
		var s = panelFor(560, h, Lang.t("pause.title"));
		var x = (W - 460) * 0.5;
		var y = (H - h) * 0.5 + 92;
		var res = new Button(s, Lang.t("resume"));
		var op = new Button(s, Lang.t("options"));
		var mm = new Button(s, Lang.t("mainmenu"));
		s.add(res, x, y);
		s.add(op, x, y + 62);
		s.add(mm, x, y + 124);
		var next = y + 186;
		if( tuto ) {
			var skip = new Button(s, TutoText.get("skip"));
			s.add(skip, x, next);
			skip.onActivate = function() askSkip(s);
			next += 62;
		}
		if( online ) {
			var staff = mp.isManager();
			var mo = new Button(s, Lang.t(staff ? "adm.title" : "adm.players"));
			s.add(mo, x, next);
			mo.onActivate = function() openAdmin(staff ? "admin" : "mpoptions");
		}
		res.onActivate = closeMapPause;
		op.onActivate = function() show("options");
		mm.onActivate = function() askMainMenu(s);
		s.onBack = closeMapPause;
		return s;
	}

	function buildPause() : Screen {
		var online = mp != null && mp.isPlaying();
		// el mundo de Eternaltwin (navegador, multijugador): lo guarda el servidor, sin Guardar
		var withSave = #if web !online #else true #end;
		#if web
		// navegador: sin Salir (no hay programa que cerrar: se cierra la pestana); el panel, una fila mas bajo
		var h = online ? 476 : 458;
		var s = panelFor(560, h, Lang.t("pause.title"));
		var y = (H - h) * 0.5 + 115;
		#else
		var s = panelFor(560, online ? 600 : 520, Lang.t("pause.title"));
		var y = 215.;
		#end
		var x = (W - 460) * 0.5;
		var res = new Button(s, Lang.t("resume"));
		var sv = new Button(s, Lang.t("save"));
		var op = new Button(s, Lang.t("options"));
		var mm = new Button(s, Lang.t("mainmenu"));
		var rows = withSave ? [res, sv, op, mm] : [res, op, mm];
		if( !withSave ) sv.remove();
		#if !web
		var q = new Button(s, Lang.t("quit"));
		rows.push(q);
		q.onActivate = function() {
			saveGame(false, true);
			quit();
		};
		#end
		for( i in 0...rows.length ) s.add(rows[i], x, y + i * 62);
		var next = y + rows.length * 62;
		// tutorial: se puede pasar desde el planeta (en el hangar y en la nodriza no)
		if( game != null && game.hangar == null && game.info.mothership != true && Tutorial.active(game.info) ) {
			var skip = new Button(s, TutoText.get("skip"));
			s.add(skip, x, next);
			skip.onActivate = function() askSkip(s);
			next += 62;
		}
		// multijugador: sus opciones (jugadores; para los gestionnaires, la administracion), debajo de lo demas
		if( online ) {
			// los administradores y moderadores: la Administracion; los demas, los jugadores conectados (y su modo)
			var staff = mp.isManager();
			var mo = new Button(s, Lang.t(staff ? "adm.title" : "adm.players"));
			s.add(mo, x, next);
			mo.onActivate = function() openAdmin(staff ? "admin" : "mpoptions");
		}
		res.onActivate = function() resume();
		sv.onActivate = function() saveGame(true, true);
		op.onActivate = function() show("options");
		mm.onActivate = function() askMainMenu(s);
		s.onBack = function() resume();
		return s;
	}

	// ---------------------------------------------------------------- carga con progreso

	function showLoading( msg : String ) {
		ui.removeChildren();
		screens = new Map();
		current = null;
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, Theme.BG, 0.82);
		titleBlock(s, 110, 80, 7.5);
		barText = Theme.text(s, msg, 2.2, Theme.TEXT, 110, 520);
		bar = new h2d.Graphics(s);
		overlayDecor = s;
		anchorToWindow();
		setProgress(0);
	}

	function setProgress( p : Float ) {
		if( bar == null ) return;
		bar.clear();
		Theme.rect(bar, 110, 566, 700, 10, 0xFFFFFF, 0.12);
		Theme.rect(bar, 110, 566, 700 * p, 10, Theme.ACCENT);
	}

	/**
	 * Carga de un planeta como en el original (Game.hx: fx.Load sobre la pantalla en negro, sin texto): una barra naranja
	 * de 300x4 centrada, con brillo (GlowFilter 8, 8), y un trozo de 40 px que la recorre sin parar (no dice cuanto falta).
	 */
	function showPlanetLoading() {
		ui.removeChildren();
		screens = new Map();
		current = null;
		var s = new Screen(ui);
		var bg = new h2d.Graphics(s);
		Theme.fullRect(bg, 0x000000, 1);
		loadAnim = new h2d.Graphics(s);
		// brillo suave como el de Flash (el de Heaps sin smoothColor rellena todo el borde del mismo color)
		loadAnim.filter = new h2d.filter.Glow(LOAD_COLOR, 1, 4, 1, 1, true);
		loadAnim.x = Std.int((W - 300) * 0.5);
		loadAnim.y = Std.int((H - 4) * 0.5);
		loadAnimPos = 0;
		bar = null;
		barText = null;
		overlayDecor = null;
		drawLoadAnim();
	}

	/** fx.Load.set_progress: fondo a 0.25 con borde de 1 px a 0.7, y el trozo de 40 px en progress * 260 */
	function drawLoadAnim() {
		var g = loadAnim;
		g.clear();
		g.beginFill(LOAD_COLOR, 0.25);
		g.lineStyle(1, LOAD_COLOR, 0.7);
		g.drawRect(0, 0, 300, 4);
		g.endFill();
		g.lineStyle();
		g.beginFill(LOAD_COLOR, 1);
		g.drawRect(loadAnimPos * 260, 0, 40, 4);
		g.endFill();
	}

	// ---------------------------------------------------------------- flujo del juego

	function startGame( info : SaveInfo ) {
		loadStarted = haxe.Timer.stamp();
		loadFrames = 0;
		// antes de cualquier copia para el hangar o la nodriza: las copias comparten la Base de datos ESCorp
		Kubindex.ensure(info);
		// kubes del editor de kubes (solo en creativo): sus bloques y su sitio en el atlas antes del mundo y de los iconos
		EditorKubes.attach(info);
		warmIcons(info);
		state = Loading;
		clearUi();
		hud.visible = false; msgText.visible = false;
		loadInfo = info;
		loadWorld = null;
		loadShip = null;
		// la nave nodriza: sus datos (~100 ms la primera vez) y su mundo, cada uno en una imagen de la pantalla de carga
		if( info.mothership == true ) loadSteps = [function() { Mothership.data(); }, function() createWorld(info)];
		else createWorld(info);
		showPlanetLoading();
	}

	/** lo que queda por hacer en la pantalla de carga antes de tener el mundo (uno por imagen) */
	var loadSteps : Array<Void -> Void> = [];
	/** --loadtime (World.LOAD_TIME): cuando empezo la carga en curso (startGame) y cuantas imagenes lleva */
	var loadStarted = 0.;
	var loadFrames = 0;

	function createWorld( info : SaveInfo ) {
		loadWorld = info.mothership == true
			? new World(info.seed, "BIMoon", (Mothership.data() != null ? Mothership.sizeChunks : 1), s3d, atlas, false, null, Mothership.withShip(Hangar.currentShip(info)))
			: info.hangar == true
			? new World(info.seed, "BIShed", 1, s3d, atlas, false, null, TutoSeed.holed(info, Hangar.shedData(Hangar.currentShip(info))))
			: new World(info.seed, info.biome, info.sizeChunks, s3d, atlas, false, info.edits, null, null, SaveData.genVersion(info.genVersion), info.events);
		if( info.mothership == true ) {
			loadWorld.sky.fog.curve = 0.00001;
			loadWorld.lightTop = Mothership.Z0 + Mothership.LZ + 4;
			// la Hades se diseño con la luz de Minecraft (las lamparas pierden 1 por bloque) y alli nunca se ve negro del todo
			// las luces del techo de los hangares estan a ~14 del suelo: con 0.7 por bloque la luz llega al suelo y a las naves
			loadWorld.lampFalloff = 0.7;
			loadWorld.minLight = 4;
			loadWorld.sky.makeSpace();
		}
		if( info.hangar == true ) {
			loadWorld.sky.fog.curve = 0.00001; // EditShip: planet.curve = 0.00001
			loadWorld.lightTop = Hangar.SZ; // y planet.lightHeight: el sol entra bajo el techo
		}
		loadWorld.root.visible = false;
		// la nave del planeta (no en la nodriza ni en el hangar) tambien se construye en la pantalla de carga, despues del planeta
		loadShip = info.mothership == true || info.hangar == true ? null : Ship.prepare(loadWorld, atlas, s3d, info.shipEdits, Hangar.currentShip(info));
	}

	/** el mundo de la nave mientras se carga el planeta (Ship.prepare) */
	var loadShip : World;

	function finishLoading() {
		bgDisposeAll();
		loadWorld.root.visible = true;
		if( shotPath != null ) {
			Sys.println("mundo " + loadWorld.biomeName + ": " + loadWorld.faces + " caras, spawn z=" + loadWorld.spawnPoint().z);
			// el recuento de bloques recorre todas las celdas del planeta: solo con --blockcount. Antes iba en cada prueba, dentro del
			// fotograma que acaba la carga: ~0.1 s en un planeta de tamano 1 y 0.4-1.2 s en uno de tamano 3, la parada que --frametime
			// daba en el primer fotograma jugando (el juego, sin --script ni --shot, nunca lo hizo)
			if( Sys.args().indexOf("--blockcount") >= 0 ) Sys.println(loadWorld.debugStats());
		}
		var tView = haxe.Timer.stamp();
		game = new GameView(s3d, loadWorld, loadInfo, atlas, loadShip);
		// multijugador (anadido del port): lo que hace el jugador va al servidor y lo de los demas llega a este mundo
		if( mp != null && mp.isPlaying() && loadInfo.mothership != true && loadInfo.hangar != true ) {
			var net = game.net = new NetGame(mp, game, s3d, s2d);
			game.netSwitch = mp.has(GCreative);
			game.netSetMode(mp.creative);
			game.netOwner = mpRights & (ROwner : Int) != 0;
			game.netVisitor = mpRights & (RVisitor : Int) != 0;
			game.netSharedKeep = mpSharedKeep;
			net.onToast = function(s) showToast(s);
			net.onCloseChest = closeChest;
			net.onOpenChest = function( box ) openNetChest(box, net.chests);
			net.onWaitChest = function( box ) waitNetChest(box, net.chests);
			// lo del planeta que llego mientras se cargaba (sueltos que ya habia, cambios de los demas...)
			var held = mpHeld;
			mpHeld = [];
			for( m in held ) net.onMessage(m);
		}
		// multijugador, en la nodriza: las cantinas de tu nave aparcada son las del servidor, como a bordo (ShipChests), no la copia de
		// la partida
		if( mp != null && mp.isPlaying() && loadInfo.mothership == true ) {
			var link = motherChests = new NetChest(mp);
			link.onToast = function( t ) showToast(t);
			link.onClose = closeChest;
			link.onOpen = function( box ) openNetChest(box, link);
			link.onWait = function( box ) waitNetChest(box, link);
			game.motherChests = link;
		}
		// en la nodriza de una partida multijugador no se tira nada: no hay servidor que lo lleve (se perderia)
		if( mp != null && mp.isPlaying() && loadInfo.mothership == true ) game.noThrow = true;
		// multijugador, en el hangar y en la nodriza (sin NetGame): el modo y la bascula son los que da el servidor, como en el planeta,
		// y lo que pone la paleta o el clic central se le pide (CCreative: solo lo hace en creativo). Antes salian de la partida
		// (info.creative, la del mundo compartido): un jugador en creativo no copiaba bloques ni tenia la paleta ni la bascula. La nave
		// del hangar la sigue mirando el servidor al salir (ServerShip.saveShip, con el modo que tiene el)
		if( mp != null && mp.isPlaying() && (loadInfo.hangar == true || loadInfo.mothership == true) ) {
			game.serverMode = true;
			game.netSwitch = mp.has(GCreative);
			game.netSetMode(mp.creative);
			game.onCreativeSlot = function( slot, b, n ) {
				if( mp == null || !mp.isPlaying() ) return;
				mp.client.send(CCreative(0, slot, b.index, n));
				// el servidor ya lo tiene: la partida a la que se vuelve del hangar tambien, para salir con la nave sin cambios (exitHangar
				// vuelve entonces con el inventario de antes)
				var back = game != null && game.hangar != null && hangarReturn != null ? hangarReturn.inv : null;
				if( back != null && slot >= 1 && slot <= back.t.length ) back.t[slot - 1] = { k : b.index, n : n };
			};
		}
		if( World.LOAD_TIME ) {
			var t = haxe.Timer.stamp();
			Sys.println("carga total: " + Std.int((t - loadStarted) * 1000) + " ms en " + loadFrames + " imagenes hasta jugar (GameView "
				+ Std.int((t - tView) * 1000) + " ms)");
		}
		loadWorld = null;
		loadShip = null;
		if( loadInfo.uni != null && loadInfo.uni.space == true && loadInfo.hangar != true && loadInfo.mothership != true ) {
			// partida en el espacio: el planeta solo se carga para hacer las imagenes de la nave; luego se abre el mapa
			shipFrames = game.ship.captureFrames(engine, s3d);
			leaveGame();
			if( loadToast != null ) {
				mapToast = loadToast;
				loadToast = null;
			}
			// guardada dentro de la nave nodriza: se vuelve a entrar en ella (como al acoplarse al robot: dockRobot); al salir, al mapa
			if( loadInfo.inMother != null ) {
				var info = loadInfo;
				var at = info.inMother;
				info.inMother = null;
				hangarReturn = info;
				var h : SaveInfo = Reflect.copy(info);
				h.inv = Inv.copy(info.inv);
				h.market = Market.copy(info.market);
				h.mothership = true;
				// donde estaba al guardar (GameView lo usa en vez del teletransportador de su nave)
				h.inMother = at;
				dim.visible = true;
				startGame(h);
				return;
			}
			toSpace(loadInfo);
			return;
		}
		invBar = new InvBar(s2d, game.inv, atlas, W);
		// debajo de los menus (ui), como el resto del juego: encima, sus numeros pisaban el titulo de los paneles altos (Ordenador de
		// a bordo, Liberar una licencia, la Administracion) y el oscurecido de los menus no la tapaba. Y encima del casco y del brillo
		// del jetpack, creados antes que ui: en el original eran de la escena 3D, debajo de la interfaz Flash
		s2d.addChildAt(invBar, s2d.getChildIndex(ui));
		// las bouees de sauvetage, si quedan y la partida pierde el equipo (si no, no sirven)
		invBar.buoys = function() return game != null && DeathDrops.enabled(game.info) ? EscorpUpgrades.buoys(game.info) : 0;
		invBar.refresh();
		// Base de datos ESCorp: los kubes de tu nave se conocen y el planeta o la cometa quedan explorados
		Kubindex.shipKnown(game.info);
		Kubindex.visit(game.info);
		game.onComputer = openComputer;
		game.onTalk = openRobotTalk;
		game.onCometOver = function() showToast(Lang.t("comet.over"), GameView.COMET_OVER_TOAST);
		game.onEquipmentLeft = function() {
			// el inventario se acaba de vaciar: fuera la pantalla de inventario y la cantina
			closeInventory();
			closeChest();
			showToast(Lang.t("deathdrop.left"), 4);
		};
		game.onEquipmentKept = function( fate ) {
			// una mejora de la ESCorp lo ha guardado: el aviso dice cual (con la bouee, cuantas quedan) y la barra las cuenta
			var msg = switch( fate ) {
			case GKeptComet: Lang.t("deathdrop.kept.comet");
			case GKeptMain | GKeptShared: Lang.t("deathdrop.kept.main");
			default: Lang.t("deathdrop.kept.buoy").split("%n%").join("" + EscorpUpgrades.buoys(game.info));
			}
			showToast(msg, 4);
			onUpgradeChanged();
		};
		game.onDeath = function( c : DeathCause ) {
			// en multijugador la dice el chat (el servidor, CDied): aqui nada
			if( game.net != null ) return;
			// Opciones > Chat > Mis muertes en No: tampoco en solo (lo del equipo, si se acaba de avisar, se queda)
			if( !Settings.chatMyDeath ) return;
			// en solo, una de las frases de la causa, al azar; lo del equipo, si se acaba de avisar (onEquipmentLeft, onEquipmentKept),
			// debajo
			var line = Lang.t(c.key(false, Std.random(DeathCause.LINES)));
			showToast(toastFrame == hxd.Timer.frameCount && toast.visible ? line + "\n" + toast.text : line, 6);
		};
		game.onChest = openChest;
		game.onSign = openSign;
		game.onChestBreak = function(t) if( chest != null && chest.box == t ) closeChest();
		if( game.info.mothership == true ) game.onHangarExit = backFromMothership;
		if( game.hangar != null ) {
			game.onHangarExit = exitHangar;
			game.hangarRule = Tutorial.hangarRule(game.info);
			game.setHangarSynth(hangarSynth);
			hangarOrig = haxe.crypto.Base64.encode(game.hangarShip());
		}
		ui.removeChildren();
		bar = null;
		loadAnim = null;
		state = Playing;
		hud.visible = true;
		autosaveTimer = 0;
		captureMouse(true);
		if( loadToast != null ) {
			showToast(loadToast, 10);
			loadToast = null;
		}
		if( loadInfo.px < 0 && loadInfo.hangar != true && loadInfo.mothership != true ) {
			// partida nueva: se crea el archivo enseguida para que aparezca en la lista
			saveGame(false);
		}
	}

	function resume() {
		if( robotDialog != null ) {
			robotDialog.close();
			robotDialog = null;
		}
		current = null;
		ui.removeChildren();
		screens = new Map();
		dim.tile = h2d.Tile.fromColor(0x000000, W, H, 0.0);
		game.releaseAction();
		state = Playing;
		hud.visible = true;
		captureMouse(true);
	}

	var pausedThisFrame = false;

	/** al cerrar (o al ocultar la pagina en el navegador): en el mapa se guarda la partida en el espacio; durante el despegue el
	    planeta aun esta cargado, y mientras se prepara el mapa la partida ya esta en el espacio. Con miniatura, salvo sin imagen
	    (contexto WebGL perdido: saldria negra y pisaria la buena). true si una partida en solo ha quedado escrita */
	function saveOnExit() : Bool {
		if( state == Playing || state == Paused || state == Exploring || (state == Loading && (pendingExplorer > 0 || explorer != null)) )
			return saveGame(false, !engine.driver.isDisposed()) && mp == null;
		return false;
	}

	function pause() {
		if( game != null ) game.stopSounds();
		state = Paused;
		captureMouse(false);
		hud.visible = false; msgText.visible = false;
		show("pause");
		centerMouse();
	}

	/** el puntero, en el centro de la ventana: al soltar la captura, Heaps lo devuelve a donde estaba al capturarlo (donde se
	    cerro el menu anterior). El boton que queda debajo no se lleva el foco hasta que se mueva el raton */
	function centerMouse() {
		var win = hxd.Window.getInstance();
		// en pruebas (--script/--shot) la ventana esta minimizada y sin foco, pero SDL_WarpMouseInWindow movia igual el cursor
		// del escritorio: solo se le dice al juego donde esta el puntero, sin mover el de verdad
		// navegador: no se puede mover el puntero de verdad (setCursorPos solo vale con el raton capturado)
		if( TEST_RUN || !win.isFocused #if web || true #end ) @:privateAccess { win.curMouseX = win.width >> 1; win.curMouseY = win.height >> 1; }
		else win.setCursorPos(win.width >> 1, win.height >> 1);
		current.holdHover();
	}

	/**
	 * Pausa > Menu principal (anadido del port): conectado a un servidor (el mundo de Eternaltwin del navegador o un servidor del
	 * PC) se pregunta antes, porque desconecta; el anfitrion para ademas su servidor para todos (MultiSession.close). En solo,
	 * directo como antes. Si la sesion se acaba con la pregunta abierta, mpCleanup la quita
	 */
	function askMainMenu( parent : Screen ) {
		if( mp == null || !mp.isPlaying() ) {
			toMainMenu();
			return;
		}
		var host = mp.server != null;
		askConfirm(parent, Lang.t("mainmenu.online.ask"), Lang.t(host ? "mainmenu.online.host" : "mainmenu.online.warn"), host ? Theme.DANGER : Theme.ACCENT, toMainMenu);
	}

	function toMainMenu() {
		saveGame(false, true);
		// multijugador: la sesion se acaba aqui (antes seguia viva: una partida en solo continuada despues se jugaba con el servidor, que
		// la tomaba por la suya, y no se guardaba en su archivo)
		closeMulti();
		if( explorer != null ) {
			explorer.dispose();
			explorer = null;
			dim.visible = true;
		}
		spaceInfo = null;
		space = null;
		takeoffSave = 0;
		if( game != null ) leaveGame();
		ui.removeChildren();
		screens = new Map();
		bgStart();
		hud.visible = false; msgText.visible = false;
		state = Menu;
		// pruebas: el guion sigue en los menus (como tras su orden menu), tambien tras el boton Menu principal
		if( dev != null ) @:privateAccess dev.inMenu = true;
		show("main");
	}

	function quit() {
		// multijugador (Pausa > Salir, tras saveGame): despedida y, si hospeda, su servidor guarda y se para (GameServer.stop)
		closeMulti();
		hxd.System.exit();
	}

	function captureMouse( on : Bool ) {
		captured = on;
		if( game != null ) game.mouseLook = on;
		// en pruebas (--script/--shot) no se captura: al soltar la captura Heaps lleva el cursor del escritorio a la ventana
		// (warpMouse), y la ventana de prueba esta minimizada mientras se usa el PC; los guiones no miran con el raton
		if( TEST_RUN ) return;
		#if web
		// con el dedo (TouchPad, en un movil) no hay raton que capturar: se mira deslizando el dedo
		if( TouchPad.active ) {
			lockAfterEsc = -1;
			hxd.Window.getInstance().mouseMode = Absolute;
			return;
		}
		// navegador: Chrome (sin Keyboard Lock) tambien mira Echap al soltarla y, si el raton esta capturado, lo suelta. Echap
		// cierra la pausa o un menu al pulsarla: capturado en ese momento, se perdia al soltarla y volvia la pausa, en bucle. Con
		// Echap abajo, la captura espera a que se suelte (update)
		lockAfterEsc = on && hxd.Key.isDown(hxd.Key.ESCAPE) ? 0 : -1;
		if( lockAfterEsc >= 0 ) return;
		#end
		hxd.Window.getInstance().mouseMode = on ? Relative(onMouse, true) : Absolute;
	}

	/** las teclas pulsadas (onWindowEvent): una mantenida, que el sistema repite, no cuenta como otra entrada del jugador */
	var keysHeld = new Map<Int, Bool>();

	/** rueda del raton: cambia de casilla (en el original, bajar la rueda pasa a la siguiente; con la opcion Rueda del raton en
	    bucle da la vuelta en los extremos); con la paleta abierta, de pagina; en la lista de partidas la desplaza */
	function onWindowEvent( e : hxd.Event ) {
		// el jugador hace algo con el teclado o el raton: su servidor lo sabe (MultiSession.noteInput, ServerIdle: los inactivos salen)
		switch( e.kind ) {
		case EKeyDown:
			if( !keysHeld.exists(e.keyCode) && mp != null ) mp.noteInput();
			keysHeld.set(e.keyCode, true);
		case EKeyUp:
			keysHeld.remove(e.keyCode);
		case EFocusLost:
			keysHeld = new Map();
		case EPush, ERelease, EMove, EWheel, ETextInput:
			if( mp != null ) mp.noteInput();
		default:
		}
		// un paso de rueda de 0 no va ni arriba ni abajo: lo manda el trackpad (sobre todo el de un Mac). SDL3 da la rueda en
		// decimales (0.1, 0.3...) y hlsdl la pasa a entero: entre dos pasos enteros (main: SDL_MOUSE_INTEGER_MODE) llegan eventos de
		// 0, y el "delta > 0 ? abajo : arriba" de cada lista los tomaba por subidas (la Base de datos ESCorp volvia arriba al bajar;
		// la barra cambiaba de casilla). En el navegador los pasos los hace WheelSteps
		if( e.kind != EWheel || e.wheelDelta == 0 ) return;
		// la lista de teclas (Opciones, desde el menu, la pausa o el mapa)
		if( current != null && current.active && Std.isOfType(current, KeysScreen) ) {
			cast(current, KeysScreen).scroll((e.wheelDelta > 0 ? 1 : -1) * ScrollBar.wheelMul());
			return;
		}
		if( state == Menu && current != null && current.active && Std.isOfType(current, LoadScreen) ) {
			cast(current, LoadScreen).scroll((e.wheelDelta > 0 ? 1 : -1) * ScrollBar.wheelMul());
			return;
		}
		// escribiendo en el chat, la rueda sube y baja su historial
		if( chatBox != null && (chatBox.typing || chatBox.browsing) ) {
			chatBox.wheel(e.wheelDelta);
			return;
		}
		// una ventana de confirmacion con un texto que no cabe: la rueda lo recorre (y nada de lo que hay detras)
		if( modal != null && modal.parent != null ) {
			if( modalScroll != null && modalScroll.getScene() != null ) modalScroll.scroll(e.wheelDelta);
			return;
		}
		#if web
		// Novedades del menu principal (web): con el raton encima
		if( webNewsList != null && webNewsList.getScene() != null && state == Menu && current != null && current.active && webNewsList.contentH > webNewsList.h && webNewsList.mouseIn() ) {
			webNewsList.scroll(e.wheelDelta);
			return;
		}
		#end
		// la lista de jugadores (Tab mantenido) cuando no cabe: la rueda la recorre
		if( playerList != null && playerList.canScroll() ) {
			playerList.scroll(e.wheelDelta);
			return;
		}
		// las listas de filas (Multijugador, Acceso al planeta, Liberar una licencia, Opciones multijugador, Administracion) y el Historial
		if( current != null && current.active && Std.isOfType(current, ServerListScreen) ) {
			cast(current, ServerListScreen).scroll((e.wheelDelta > 0 ? 1 : -1) * ScrollBar.wheelMul());
			return;
		}
		if( current != null && current.active && currentName == "upgrades" && Std.isOfType(current, ScrollScreen) && cast(current, ScrollScreen).box != null ) {
			cast(current, ScrollScreen).box.scroll(e.wheelDelta);
			return;
		}
		if( current != null && current.active && currentName == "adminstats" && admStatsList != null ) {
			admStatsList.scroll(e.wheelDelta);
			return;
		}
		if( current != null && current.active && currentName == "adminhistory" && admHistList != null ) {
			admHistList.scroll(e.wheelDelta);
			return;
		}
		if( current != null && current.active && currentName == "adminchat" && admChatList != null ) {
			admChatList.scroll(e.wheelDelta);
			return;
		}
		if( current != null && current.active && currentName == "admincheats" && admCheatList != null ) {
			admCheatList.scroll(e.wheelDelta);
			return;
		}
		if( game == null || state != Playing ) return;
		if( shop != null ) shop.scroll(e.wheelDelta);
		else if( database != null ) database.scroll(e.wheelDelta);
		else if( paletteOpen && palette != null ) palette.scroll(e.wheelDelta);
		// con un panel abierto (Inventario, Stockage, Contratos, la ventana del robot...) la rueda no toca la barra de detras
		else if( !menuOpen() && robotDialog == null ) game.scrollInventory(e.wheelDelta > 0 ? -1 : 1);
	}

	function openPalette() {
		if( paletteOpen || game == null || !(game.creative || game.canSwitchMode()) ) return;
		if( !game.creative ) {
			// supervivencia en una partida creativa: la pantalla de inventario, con el boton para volver a creativo
			openInventory();
			return;
		}
		paletteOpen = true;
		captureMouse(false);
		palette = new Palette(s2d, atlas);
		palette.onPick = function(b) game.setSlot(b);
		palette.onClose = closePalette;
		if( game.canSwitchMode() ) palette.addCornerButton(ModeSwitch.button(null, true, switchMode));
		// multijugador: un administrador se hace invisible para los demas (CHide; el servidor contesta SHidden)
		if( game.net != null && mp != null && mp.isPlaying() && mp.role == Owner ) {
			var labels = [Lang.t("admin.hide.on"), Lang.t("admin.hide.off")];
			hideBtn = ModeSwitch.labeled(null, mp.hidden ? [labels[1], labels[0]] : labels, function() if( mp != null ) mp.client.send(CHide(!mp.hidden)));
			palette.addCornerButton(hideBtn);
		}
	}

	/**
	 * Bascula creativo <-> supervivencia de una partida creativa (GameView.setSurvival): boton de la paleta y de la pantalla
	 * de inventario. Cierra lo que estuviera abierto y vuelve al juego.
	 */
	public function switchMode() {
		// multijugador: lo decide el servidor (SMode), tambien en el hangar y la nodriza
		if( game != null && (game.net != null || game.serverMode) ) {
			if( game.canSwitchMode() ) mp.client.send(CSetMode(!game.creative));
			return;
		}
		if( game == null || !game.setSurvival(game.creative) ) return;
		// en el hangar o la nodriza se juega una copia: el modo pasa tambien a la partida a la que se vuelve
		if( hangarReturn != null ) hangarReturn.survival = game.info.survival;
		closePalette();
		closeInventory();
		showToast(Lang.t(game.creative ? "mode.now.creative" : "mode.now.survival"));
	}

	/** pantalla de inventario (InvScreen, anadido del port): I en el modo aventura y en la supervivencia de una partida creativa
	    (con la bascula arriba a la derecha), a pie. Como la tienda, el juego sigue detras (sin controles): lo que se tira cae y
	    rueda a la vista */
	public var invScreen : InvScreen;

	public function openInventory() {
		if( paletteOpen || game == null || chest != null || game.piloting ) return;
		invScreen = new InvScreen(s2d, atlas, game.inv);
		invScreen.onClose = closeInventory;
		invScreen.onThrow = function(b, n, slot) {
			if( game == null ) return;
			if( game.noThrow ) {
				// en la nodriza multijugador no se tira: vuelve al inventario
				if( b.charge != null ) game.inv.addCharge(b.charge, n) else game.inv.addBlocks(b, n);
				return;
			}
			// multijugador: lo tira el servidor (en el planeta o en la nave)
			if( game.net != null ) game.net.sentThrow(slot + 1, n) else game.throwStack(b, n);
		};
		if( game.net != null ) invScreen.onLayout = game.net.sentLayout;
		// en la nodriza multijugador (sin NetGame) tambien se le manda: el servidor seguia con el orden de antes y lo devolvia con el
		// siguiente inventario (una compra en la tienda) y al salir
		else if( mp != null && mp.isPlaying() && game.hangar == null )
			invScreen.onLayout = function() if( mp != null && mp.isPlaying() && game != null ) mp.client.send(CInvLayout(0, ServerItems.netInv(game.inv.inv)));
		if( game.canSwitchMode() ) invScreen.addCornerButton(ModeSwitch.button(null, game.creative, switchMode));
		paletteOpen = true;
		captureMouse(false);
		// el panel tiene su ayuda: la de las teclas del juego (hud) no se ve detras
		hud.visible = false;
	}

	function closeInventory() {
		if( invScreen == null ) return;
		// la pila del cursor no ha salido nunca del inventario (InvScreen): no hay nada que devolver
		invScreen.remove();
		invScreen = null;
		paletteOpen = false;
		if( game != null && state == Playing ) {
			hud.visible = true;
			captureMouse(true);
			game.releaseAction();
		}
	}

	public var shop : Shop;
	public var chest : Chest;

	/** cantina abierta: se esta mirando con el raton (arrastrar fuera de la ventana) */
	var chestDrag = false;

	/** Cantina de ESCorp (cofre). No es modal (ent/Chest.hx): el juego sigue y se cierra al alejarse (update).
	    El original tenia siempre el cursor libre (se miraba arrastrando): aqui se suelta el raton mientras esta abierta */
	public function openChest( box : Protocol.BlockInventory ) {
		if( game == null || chest != null || shop != null ) return;
		chest = new Chest(s2d, atlas, game.inv, box, { x : game.px, y : game.py, z : game.pz });
		chest.onClose = closeChest;
		game.actionKeys = false;
		captureMouse(false);
	}

	/** multijugador, en la nave nodriza (sin NetGame): la cantina de tu nave aparcada que esta abierta en el servidor */
	var motherChests : NetChest;

	/** la ventana de una cantina del servidor (NetChest: a bordo y en la nodriza); cada cambio se le manda con el inventario */
	function openNetChest( box : Protocol.BlockInventory, link : NetChest ) {
		if( chest != null && chest.waiting ) {
			// la ventana en espera (waitNetChest) pasa a tener lo del servidor, desde donde se abrio (Chest.far cuenta desde alli)
			var at = chest.hpos;
			chest.remove();
			chest = new Chest(s2d, atlas, game.inv, box, at);
			chest.onClose = closeChest;
		} else
			openChest(box);
		if( chest == null || chest.box != box ) {
			// no se ha abierto (la tienda abierta): el servidor la suelta; si no, al pedirla otra vez solo se rehacia su contenido
			link.close();
			return;
		}
		chest.grid.onChange = function() {
			if( game == null ) return;
			game.inv.display();
			link.moved(game.inv.inv);
		};
	}

	/** una de tu nave cuyo contenido aun no ha llegado (NetChest.onWait): sale ya, con lo ultimo que se sabe, gris y sin mover nada */
	function waitNetChest( box : Protocol.BlockInventory, link : NetChest ) {
		openChest(box);
		if( chest == null || chest.box != box ) {
			link.close();
			return;
		}
		chest.setWaiting();
	}

	/** la ventana del panneau en bois recien puesto (SignEdit): se escribe su texto, una vez */
	public var signEdit : SignEdit;
	/** fotograma en el que se cerro: su Intro no abre el chat */
	var signClosedFrame = -1;

	/**
	 * se acaba de poner un panneau en bois en (x, y, z) (GameView.onSign): su ventana. Como un panel: el juego sigue sin controles
	 * (ni andar, ni pausa con Esc, ni chat con T o Intro) y el raton es de la ventana. Con otra ventana abierta se queda sin texto
	 */
	function openSign( x : Int, y : Int, z : Int ) {
		if( game == null ) return;
		if( signEdit != null || chest != null || shop != null || paletteOpen || (modal != null && modal.parent != null) ) {
			game.setSignText(x, y, z, []);
			return;
		}
		if( chatBox != null && chatBox.typing ) chatBox.close();
		signEdit = new SignEdit(s2d, x, y, z);
		captureMouse(false);
		hud.visible = false;
	}

	/** se cierra la ventana del panneau: con lo escrito (vacio: Esc), o sin nada (null: el panneau ya no esta, se sale del juego) */
	function closeSign( lines : Null<Array<String>> ) {
		if( signEdit == null ) return;
		var e = signEdit;
		signEdit = null;
		e.close();
		signClosedFrame = hxd.Timer.frameCount;
		if( game == null ) return;
		if( lines != null ) game.setSignText(e.cx, e.cy, e.cz, lines);
		hud.visible = true;
		if( state == Playing ) {
			captureMouse(true);
			game.releaseAction();
		}
	}

	/** cada imagen con la ventana del panneau: se cierra con lo escrito, o sin nada si el panneau ya no esta o el jugador se ha ido */
	function updateSign( pad : hxd.Pad ) {
		var e = signEdit;
		var w = game.world;
		var dx = game.wrapDist(e.cx + 0.5 - game.px), dy = game.wrapDist(e.cy + 0.5 - game.py), dz = e.cz + 0.5 - game.pz;
		if( !Sign.isSign(w.block(e.cx, e.cy, e.cz)) || dx * dx + dy * dy + dz * dz > 12 * 12 ) {
			closeSign(game.net != null ? [] : null);
			return;
		}
		var lines = e.update(pad);
		if( lines != null ) closeSign(lines);
	}

	function closeChest() {
		if( chest == null ) return;
		if( game != null && game.net != null ) game.net.sentChestClose();
		else if( motherChests != null ) motherChests.close();
		chest.remove();
		chest = null;
		chestDrag = false;
		if( game == null ) return;
		game.actionKeys = true;
		if( state == Playing ) {
			captureMouse(true);
			game.releaseAction();
		}
	}

	/** Game.click/drag del original: con la cantina abierta, pulsar fuera de la ventana y arrastrar mueve la vista.
	    Mientras se arrastra se captura el raton; al soltar, el cursor vuelve a donde estaba */
	function updateChestDrag() {
		var K = hxd.Key;
		if( !chestDrag && K.isPressed(K.MOUSE_LEFT) && !chest.isOver(s2d.mouseX, s2d.mouseY) ) {
			chestDrag = true;
			captureMouse(true);
		} else if( chestDrag && !K.isDown(K.MOUSE_LEFT) ) {
			chestDrag = false;
			captureMouse(false);
		}
	}

	/** tienda del robot comerciante (por ahora desde el ordenador de a bordo; luego estara en la nave nodriza) */
	public function openShop() {
		if( game == null || shop != null ) return;
		if( current != null ) resume();
		var m = game.market;
		shop = new Shop(s2d, atlas, m, game.inv, game.info.credits);
		shop.onCredits = function(c) game.info.credits = c;
		// multijugador: el servidor repite la compra o la venta (ServerEcon) y contesta con los creditos y el inventario de verdad. Con
		// llaves: sin ellas el else de la nodriza era el del if de dentro de la funcion, alli no habia onTrade y lo comprado o vendido
		// solo cambiaba la copia del juego (el servidor no se enteraba: lo vendido volvia y los creditos eran falsos)
		if( game.net != null ) {
			shop.onTrade = function( buy, w, n ) if( game != null && game.net != null ) game.net.sentEcon(buy ? EBuy : ESell, w.key, n);
		} else if( mp != null && mp.isPlaying() ) {
			// en la nodriza (sin NetGame) tambien
			shop.onTrade = function( buy, w, n ) if( mp != null && mp.isPlaying() ) mp.client.send(CEcon(0, buy ? EBuy : ESell, w.key, n));
		}
		shop.onClose = closeShop;
		paletteOpen = true;
		captureMouse(false);
	}

	function closeShop() {
		if( shop == null ) return;
		shop.remove();
		shop = null;
		paletteOpen = false;
		if( game != null && state == Playing ) {
			captureMouse(true);
			game.releaseAction();
		}
	}

	/** contratos de la ESCorp (ContractPanel, anadido del port), desde el ordenador de a bordo */
	public var contracts : ContractPanel;

	public function openContracts() {
		if( game == null || contracts != null || !Tutorial.contractsAllowed(game.info) ) return;
		if( current != null ) resume();
		contracts = new ContractPanel(s2d, atlas, game.info, game.inv);
		contracts.onClose = closeContracts;
		contracts.onAbandon = askAbandonContract;
		if( game.net != null ) contracts.onEcon = function( op, n ) if( game != null && game.net != null ) game.net.sentEcon(op, "", n);
		Tutorial.contractsOpened(game.info);
		paletteOpen = true;
		captureMouse(false);
	}

	/** boton Abandonar de un contrato en curso: con confirmacion, encima del panel (los bloques ya dados se pierden) */
	function askAbandonContract( a : Contracts.ActiveContract ) {
		var p = contracts;
		if( p == null || (modal != null && modal.parent != null) ) return;
		p.paused = true;
		askConfirm(null, Lang.t("contracts.abandon.ask").split("%name%").join(Contracts.blockOf(a).getName()),
			Lang.t("contracts.abandon.warn").split("%n%").join("" + a.given), Theme.DANGER, function() p.abandon(a), function() p.paused = false, s2d);
	}

	/** Base de datos ESCorp (DatabasePanel, anadido del port), desde el ordenador de a bordo; en el tutorial es un paso */
	public var database : DatabasePanel;

	public function openDatabase() {
		if( game == null || database != null || !Tutorial.databaseAllowed(game.info) ) return;
		if( current != null ) resume();
		database = new DatabasePanel(s2d, atlas, game.info);
		database.onClose = closeDatabase;
		Tutorial.databaseOpened(game.info);
		paletteOpen = true;
		captureMouse(false);
		// la base de datos es translucida: la ayuda de las teclas del juego (hud) se veia detras de sus pestanas
		hud.visible = false;
	}

	/**
	 * Los iconos grandes de la Base de datos ESCorp se hacen de reserva en la pantalla de carga (Icons.pump, en update), que no
	 * se acaba hasta tenerlos todos: al abrirla ya estan. Primero las fichas que ya salen en el Kubindex
	 */
	function warmIcons( info : SaveInfo ) {
		if( !Tutorial.databaseAllowed(info) ) return;
		var d = KubData.get();
		var known = [for( e in d.entries ) if( Kubindex.known(info, e) ) e];
		IconMesh.Icons.warm(known.concat(d.charges).concat(d.entries), atlas);
	}

	public function closeDatabase() {
		if( database == null ) return;
		database.remove();
		database = null;
		paletteOpen = false;
		if( game != null && state == Playing ) {
			hud.visible = true;
			captureMouse(true);
			game.releaseAction();
		}
	}

	/** stockage de la nave (ShipStorage, anadido del port), desde el ordenador de a bordo o el de tu nave en la nodriza */
	public var storage : ShipStorage;

	public function openStorage() {
		// en el hangar no (su ordenador no se activa: WInShip): solo a bordo y en la nave nodriza
		if( game == null || storage != null || game.hangar != null || Tutorial.active(game.info) ) return;
		if( current != null ) resume();
		makeStorage();
		paletteOpen = true;
		captureMouse(false);
		// el panel tiene su ayuda: la de las teclas del juego (hud) no se ve detras
		hud.visible = false;
	}

	/** los regalos que esperan han cambiado (SGifts): el panel del stockage abierto se rehace con ellos */
	function refreshStorage() {
		if( storage == null ) return;
		var old = storage;
		makeStorage();
		old.remove();
	}

	/**
	 * el panel del stockage con lo de ahora: en multijugador, con los regalos que esperan (Recevoir le cadeau: CGiftClaim; el
	 * servidor contesta con el inventario, la lista y un aviso)
	 */
	function makeStorage() {
		var gifts = mp != null && mp.isPlaying() ? mp.gifts : null;
		storage = new ShipStorage(s2d, atlas, game.inv, StorageData.ensure(game.info), game.info, gifts);
		storage.onClose = closeStorage;
		storage.onClaim = function( id ) if( mp != null && mp.isPlaying() ) mp.client.send(CGiftClaim(id));
		// multijugador: el stockage es del servidor (ServerShip.storage); cada cambio se le manda con el inventario
		if( game.net != null ) {
			var st = storage;
			st.grid.onChange = function() {
				if( game == null || game.net == null ) return;
				game.inv.display();
				game.net.sentStorage(st.store);
			};
		} else if( mp != null && mp.isPlaying() ) {
			// en la nodriza (sin NetGame)
			var st = storage;
			st.grid.onChange = function() {
				if( game == null || mp == null || !mp.isPlaying() ) return;
				game.inv.display();
				mp.client.send(CStorage(0, ServerItems.netInv({ maxWeight : 0, t : st.store.t, charges : st.store.charges }), ServerItems.netInv(game.inv.inv)));
			};
		}
	}

	public function closeStorage() {
		if( storage == null ) return;
		// la pila del cursor no ha salido nunca de su casilla (SlotGrid): no hay nada que devolver
		storage.remove();
		storage = null;
		paletteOpen = false;
		if( game != null && state == Playing ) {
			hud.visible = true;
			captureMouse(true);
			game.releaseAction();
		}
	}

	public function closeContracts() {
		if( contracts == null ) return;
		contracts.remove();
		contracts = null;
		// la confirmacion de abandonar un contrato en curso (askAbandonContract) se va con el panel
		if( modal != null && modal.parent == s2d ) {
			modal.remove();
			modal = null;
		}
		paletteOpen = false;
		if( game != null && state == Playing ) {
			captureMouse(true);
			game.releaseAction();
		}
	}

	function closePalette() {
		if( palette != null ) {
			palette.remove();
			palette = null;
		}
		hideBtn = null;
		paletteOpen = false;
		if( game != null && state == Playing ) {
			captureMouse(true);
			game.releaseAction();
		}
	}

	function onMouse( e : hxd.Event ) {
		#if web
		if( !lookOk(e) ) return;
		#end
		if( game != null && state == Playing ) game.look(e.relX, e.relY);
	}

	#if web
	/**
	 * navegador: Chrome cuenta a veces en el primer movimiento tras dar el raton el salto del puntero al centro, que el jugador no
	 * ha hecho, y alguno suelto despues: al cerrar una pantalla (la Base de datos, con el raton movido al soltar Cerrar) la vista
	 * daba media vuelta. Se ignoran el primer movimiento tras la captura, lo que llega en sus primeros 0.1 s y un salto que nadie
	 * hace de una vez (400 px entre dos movimientos)
	 */
	function lookOk( e : hxd.Event ) : Bool {
		if( lockedAt >= 0 ) {
			var first = haxe.Timer.stamp() - lockedAt < 0.1;
			if( !first ) lockedAt = -1;
			return false;
		}
		return Math.abs(e.relX) < 400 && Math.abs(e.relY) < 400;
	}
	#end

	// ---------------------------------------------------------------- guardado

	function captureThumb() : haxe.io.Bytes {
		try {
			var w = engine.width, h = engine.height;
			var tex = new h3d.mat.Texture(w, h, [Target]);
			tex.depthBuffer = new h3d.mat.Texture(w, h, [Target], Depth24Stencil8);
			engine.pushTarget(tex);
			if( game != null ) {
				game.updateCamera();
				engine.clear(0xFF6FA8DC, 1, 0);
				s3d.render(engine);
			} else {
				// en el espacio: el mapa de estrellas, sin los menus
				engine.clear(0xFF000000, 1, 0);
				var hidden = [for( o in s2d ) if( o != explorer && o.visible ) o];
				for( o in hidden ) o.visible = false;
				s2d.render(engine);
				for( o in hidden ) o.visible = true;
			}
			engine.popTarget();
			var px = tex.capturePixels();
			var tw = 320, th = 180;
			var out = hxd.Pixels.alloc(tw, th, px.format);
			for( y in 0...th )
				for( x in 0...tw )
					out.setPixel(x, y, px.getPixel(Std.int(x * w / tw), Std.int(y * h / th)));
			var bytes = out.toPNG();
			tex.depthBuffer.dispose();
			tex.dispose();
			return bytes;
		} catch( e : Dynamic ) {
			return null;
		}
	}

	/** empieza una partida multijugador (hospedada o unida): lo que manda el servidor llega a onMpMessage */
	public function startMulti( m : MultiSession ) {
		mp = m;
		chatShown = 0;
		hiddenToast = false;
		giftAfterTuto = false;
		mp.onMessage = onMpMessage;
	}

	/**
	 * de vuelta en el planeta de otro jugador (mpForeignAt): su id en el mapa con la lista de las galaxias de otros (SForeign), como
	 * al aterrizar en el (landOnPlanet): la renuncia del Ordenador de a bordo (planetButton) y el pilotaje lo miran. Sin mapa hecho
	 * (ForeignMap.mapIdOf rehace sus planetas), y solo si se sigue en esa partida
	 */
	function foreignAtResolve() {
		var at = mpForeignAt;
		if( at == null || mp == null || mp.foreign == null || mp.foreign.length == 0 || explorer != null ) return;
		var live = game != null ? game.info == at.info : state == Loading && (pendingLand == at.info || loadInfo == at.info);
		if( !live ) {
			mpForeignAt = null;
			return;
		}
		var id = ForeignMap.mapIdOf(mp.foreign, at.pub, at.pid);
		if( id < 0 ) return;
		at.info.uni.planetId = id;
		mpForeignAt = null;
	}

	/** mensajes del servidor que tocan a la partida: la partida del jugador, el planeta pedido y lo del mundo */
	function onMpMessage( m : ServerMsg ) {
		switch( m ) {
		case SRecord(data):
			closeWaiting();
			var o : Dynamic = try haxe.Json.parse(NetZip.unpackString(data, 64 << 20)) catch( e : Dynamic ) null;
			var info = o == null ? null : try SaveData.parse(o, "multijoueur") catch( e : Dynamic ) null;
			// los contenedores del equipo de los planetas los lleva el servidor (ServerItems): no salen de la partida
			if( info != null ) info.deathDrops = null;
			// solo lo que este juego puede usar (un servidor roto u hostil, o con sus bloques de remplazo): NetSanitize.sanitizeRecord
			if( info == null || !NetSanitize.sanitizeRecord(info) ) {
				showToast(Lang.t("mp.badrecord"));
				return;
			}
			// navegador: ya tiene partida en el mundo de Eternaltwin (el menu dice Continuer)
			#if web WebMain.markPlayed(); #end
			if( explorer != null ) {
				explorer.dispose();
				explorer = null;
			}
			spaceInfo = null;
			space = null;
			if( game != null ) leaveGame();
			saveOnMap = false;
			// en el planeta de otro jugador (ServerWorlds.sendRecord: foreignAt): mientras no llega la lista de sus galaxias (SForeign),
			// en ninguno de los suyos (JOINED, como Rejoindre); luego, su numero en el mapa, como al aterrizar en el (landOnPlanet)
			mpForeignAt = null;
			var fa : Dynamic = o.foreignAt;
			if( o.planetData == true && fa != null && Std.isOfType(fa.pub, String) && Std.isOfType(fa.pid, Int) && info.uni != null ) {
				info.uni.planetId = JOINED;
				mpForeignAt = { info : info, pub : fa.pub, pid : fa.pid };
			}
			// en un planeta: su terreno llega justo detras, empaquetado como al aterrizar (ServerWorlds.sendRecord, SPlanetData); la
			// partida empieza entonces
			if( o.planetData == true ) {
				pendingLand = info;
				state = Loading;
				showPlanetLoading();
				return;
			}
			startGame(info);
		case SPlanetData(key, seed, biome, size, gv, events, shipAt, edits, _, rights):
			mpRights = rights;
			// SSharedKeep llega detras si en este planeta no se pierde el equipo
			mpSharedKeep = false;
			var old = pendingLand;
			if( old == null ) return;
			// un bioma que este juego no tiene (servidor roto u hostil): WorldData lanzaba al crear el mundo. Como un planeta perdido
			if( !NetSanitize.knownBiome(biome) ) {
				onMpMessage(SPlanetLost("mp.land.denied"));
				return;
			}
			pendingLand = null;
			mpPlanetKey = key;
			old.seed = seed;
			old.biome = biome;
			old.sizeChunks = size;
			old.genVersion = gv;
			// los eventos del calendario del planeta los decide el servidor (los de su primera generacion), no la fecha de aqui
			old.events = CalendarEvents.decode(events);
			// sin celdas fuera de este mundo ni bloques que no existen aqui (NetSanitize.netEdits), antes de que WorldData los ponga
			old.edits = NetSanitize.netEdits(try NetZip.unpackInts(edits, Msg.EDITS_MAX >> 2) catch( e : Dynamic ) [], NetSanitize.worldCells(size, biome));
			old.shipAt = null;
			if( shipAt != "" ) try {
				var o : Dynamic = haxe.Json.parse(shipAt);
				old.shipAt = { x : Std.int(o.x), y : Std.int(o.y) };
			} catch( e : Dynamic ) {}
			// Rejoindre: a pie junto al jugador (en este mundo: la vuelta del planeta), mirandole; si no, en la nave (px -1)
			var j = joinSpot;
			joinSpot = null;
			if( j != null ) {
				var s = size << Common.Const.BITS;
				old.px = ((j.x % s) + s) % s;
				old.py = ((j.y % s) + s) % s;
				old.pz = Math.max(1, Math.min(WorldData.HEIGHT - 2, j.z));
				old.yaw = j.yaw;
				old.pitch = 0;
			}
			startGame(old);
			// de vuelta en el de otro jugador: su id en el mapa si ya esta la lista de sus galaxias (si no, al llegar: SForeign)
			foreignAtResolve();
		case SPlanetLost(reason):
			mpHeld = [];
			joinSpot = null;
			// el planeta se ha cerrado, abandonado o ya no se puede entrar (o se ha renunciado a el): de vuelta al espacio, con el
			// aviso cuando el mapa se abre (mapToast). Antes salia enseguida y se iba durante la carga del mapa, sin verse
			// startExplorer: el mapa se prepara con la pantalla de carga (Explorer.prepare) y se abre al acabar (openExplorer)
			if( pendingLand != null ) {
				var old = pendingLand;
				pendingLand = null;
				old.uni.space = true;
				spaceInfo = old;
				mapToast = Lang.t(reason);
				startExplorer();
			} else if( game != null && game.hangar == null && game.info.mothership != true ) {
				game.info.uni.space = true;
				mapToast = Lang.t(reason);
				startExplorer();
			} else showToast(Lang.t(reason));
		case SForeign(_):
			// el mapa (abierto o preparandose) se rehace con los sistemas nuevos de otros jugadores, solo si han cambiado y cuando
			// se pueda (refreshForeign); sin mapa, el proximo ya los tiene (buildExplorer)
			if( explorer != null && game == null && spaceInfo != null && foreignKey() != mapForeign ) foreignStale = true;
			foreignAtResolve();
		case SJoinGo(target):
			// /join: el jugador esta en otro planeta; alli con Rejoindre, como desde la Administracion
			var p = mp == null ? null : mp.players.get(target);
			if( p != null ) staffJoin(target, p.place);
		case SJoinSpot(x, y, z, yaw):
			// Rejoindre: el sitio junto al jugador llega antes del terreno (SPlanetData lo usa); ya en el planeta, el jugador se ha ido
			// mientras cargaba y el servidor lo lleva junto a el
			if( pendingLand != null ) joinSpot = { x : x, y : y, z : z, yaw : yaw };
			else if( game != null && game.net != null && game.hangar == null && game.info.mothership != true ) game.netJoinSpot(x, y, z, yaw);
		case SHidden(on):
			// invisible (o ya no: tambien al dejar el creativo); MultiSession ya lo tiene
			if( hideBtn != null ) hideBtn.setLabel(Lang.t(on ? "admin.hide.off" : "admin.hide.on"));
			if( on != hiddenToast ) {
				hiddenToast = on;
				showToast(Lang.t(on ? "admin.hidden.on" : "admin.hidden.off"));
			}
		case SKubesEnd(n):
			// los kubes del editor del servidor (solo en memoria) en vez de los de la carpeta
			EditorKubes.useServer(mp.kubes, n);
		case SRights(r):
			mpRights = r;
			if( game != null && game.net != null ) {
				game.netOwner = r & (ROwner : Int) != 0;
				game.netVisitor = r & (RVisitor : Int) != 0;
			}
		case SSharedKeep(on):
			mpSharedKeep = on;
			if( game != null && game.net != null ) game.netSharedKeep = on;
		case SAccess(pid, serverV, guests):
			// solo el del planeta que se mira: tambien llega uno de otro (un invitado que renuncia, CLeaveAccess) y dejaba la pantalla
			// esperando
			if( pid != accessPid ) return;
			accessState = { pid : pid, serverVisit : serverV, guests : guests };
			reopenAccess();
		case SPatch("ship", json) if( hangarSave != null ):
			// la nave del hangar no cuadra (ServerShip.saveShip): se sale con la que tiene el servidor (hangarSaved); una que no
			// tiene la forma de una nave (NetSanitize.netShipData) no se toma: la de antes
			var v : Dynamic = try haxe.Json.parse(json) catch( e : Dynamic ) null;
			var ship = Std.isOfType(v, String) ? NetSanitize.netShipData(v) : null;
			hangarSave.refused = true;
			hangarSave.serverShip = v == null ? null : ship != null ? ship : hangarReturn != null ? hangarReturn.shipData : null;
		case SInventory(ack, inv) if( hangarSave != null && ack == hangarSave.seq ):
			hangarSaved(inv);
		case SPatch(key, json):
			// un campo de la partida como lo tiene el servidor, tras una compra, un contrato...
			var info = game != null ? game.info : spaceInfo != null ? spaceInfo : pendingLand != null ? pendingLand : loadInfo;
			// un abandono que el servidor ha hecho (CAbandon): aqui tambien, antes de tomar sus listas
			if( info != null && key == "licenses" ) releasedByServer(info, json);
			if( info != null ) applyPatch(info, key, json);
			if( shop != null && key == "credits" && game != null ) shop.setCredits(game.info.credits);
			if( contracts != null ) contracts.serverChanged();
		case SMode(c):
			if( game != null && (game.net != null || game.serverMode) && game.creative != c ) {
				game.netSetMode(c);
				closePalette();
				closeInventory();
				showToast(Lang.t(c ? "mode.now.creative" : "mode.now.survival"));
			}
		case SUserJoin(p) if( game != null && (game.net != null || game.serverMode) && p.id == mp.myId ):
			game.netSwitch = mp.has(GCreative);
		case SGifts(_):
			// MultiSession ya tiene la lista: el stockage abierto la ensena como queda
			refreshStorage();
		case SAdminPlayers(_, _):
			refreshAdminRights();
		case SAdminStats(_):
			if( currentName == "adminstats" ) openAdmin("adminstats", false);
		case SAdminHistory(_, _):
			refreshAdminHistory();
		case SAdminChat(_, _):
			refreshAdminChat();
		case SAdminCheats(_, _):
			refreshAdminCheats();
		case SChatRules(_):
			if( currentName == "adminchat" ) syncChatRules();
		case SChest(x, y, z, ver, t, busy) if( motherChests != null && game != null && game.net == null ):
			// nave nodriza: la cantina de tu nave aparcada (NetChest), no algo del planeta que espera a NetGame
			motherChests.received(x, y, z, ver, t, busy);
		case SInventory(_, inv) if( game == null || game.net == null ):
			// en el mapa (o cargando) y en la nodriza: el inventario de la partida queda como dice el servidor. En el hangar no: se
			// juega aparte y el servidor mira el resultado al salir (CSaveShip)
			if( game != null && game.hangar != null ) return;
			// con cambios de la cantina abierta aun sin contestar es el de antes de ellos (NetChest.moving)
			if( motherChests != null && motherChests.moving() ) return;
			var info = game != null ? game.info : spaceInfo != null ? spaceInfo : pendingLand != null ? pendingLand : loadInfo;
			// en la nodriza, el inventario que se ve y se usa es el del juego (GameView trabaja sobre una copia de la partida): antes se
			// cambiaba la partida y el juego seguia con el de antes (un regalo recogido alli no aparecia)
			var live = game != null ? game.inv.inv : info != null ? info.inv : null;
			if( live != null ) {
				netToInv(live, inv);
				if( game != null ) game.inv.display();
			}
			// la tienda abierta ensena lo que dice el servidor (llega tras los creditos y el mercado, ServerEcon)
			if( shop != null ) shop.refresh();
		default:
			if( game != null && game.net != null ) {
				game.net.onMessage(m);
				if( shop != null && m.match(SInventory(_, _)) ) shop.refresh();
			}
			// aterrizando o cargando: lo del planeta (sueltos que ya hay, cambios de los demas...) se guarda para NetGame
			else if( planetMsg(m) && mpHeld.length < 200000 ) mpHeld.push(m);
		}
	}

	/** mensajes del planeta que llegan antes de que el juego este listo (al aterrizar, al cargar): se pasan a NetGame al crearlo */
	var mpHeld : Array<ServerMsg> = [];

	static function planetMsg( m : ServerMsg ) : Bool {
		return switch( m ) {
		// no las posiciones de los demas ni las explosiones: viejas no sirven (en el hangar se seguirian juntando)
		case SChanges(_), SSetResult(_, _, _), SReduceWater, SAddLoot(_), SDeleteLoot(_), SLootCount(_, _), SLootRest(_, _, _, _),
			SChest(_, _, _, _, _, _), SShipCells(_), SSigns(_): true;
		default: false;
		}
	}

	/** multijugador: un campo de la partida como lo tiene el servidor (SPatch); lo que no se entiende se deja */
	function applyPatch( info : SaveInfo, key : String, json : String ) {
		var v : Dynamic = try haxe.Json.parse(json) catch( e : Dynamic ) return;
		switch( key ) {
		case "credits":
			if( Std.isOfType(v, Int) ) info.credits = v;
		case "market":
			// con la forma del de una partida (NetSanitize.market); si no, se deja
			var m = NetSanitize.market(v);
			if( m == null && v != null ) return;
			if( game != null && game.info == info ) game.market.load(m) else info.market = m;
		case "contracts":
			// con la forma de los de una partida (SaveData.parseContracts: listas de numeros, bloques que existen) y no mas en curso
			// que lineas tiene un tablero (NetSanitize.contracts); si no, se dejan
			var c = NetSanitize.contracts(v);
			if( c != null || v == null ) info.contracts = c;
		case "special":
			var s = NetSanitize.special(v);
			if( s == null && v != null ) return;
			info.special = s;
		case "escorp":
			// las mejoras de la ESCorp como las tiene el servidor (ServerEcon, tras EUpgrade, EMainPlanet o una muerte), con sus
			// niveles dentro de sus topes (NetSanitize.escorp)
			var e = NetSanitize.escorp(v);
			if( e == null ) return;
			EscorpUpgrades.applyState(info, e);
			if( game != null && game.info == info ) onUpgradeChanged();
		case "dropOnDeath":
			// un gestionnaire ha cambiado la opcion del servidor de perder el equipo (ServerWorlds.syncDropOption)
			if( Std.isOfType(v, Bool) ) info.dropOnDeath = v;
			if( game != null && game.info == info ) onUpgradeChanged();
		case "ship":
			// la nave del hangar no cuadra (ServerShip.saveShip): se queda la de antes (se vera al volver a cargar la nave)
			if( Std.isOfType(v, String) || v == null ) {
				// una que no tiene la forma de una nave (NetSanitize.netShipData): se deja la que habia
				var ship : String = v == null ? null : NetSanitize.netShipData(v);
				if( v != null && ship == null ) return;
				info.shipData = ship;
				info.shipEdits = [];
				showToast(Lang.t("mp.ship.refused"), 5);
			}
		case "tuto":
			// donde puso el servidor los bloques del tutorial (ServerWorlds.seedTutorial); el paso lo lleva el juego. Solo una lista
			// que cabe en este mundo, con bloques que existen (NetSanitize.tutoSpots): si no, sin ellos
			var spots : Dynamic = Reflect.isObject(v) ? Reflect.field(v, "spots") : null;
			if( info.tuto != null && spots != null ) info.tuto.spots = NetSanitize.tutoSpots(spots, NetSanitize.worldCells(info.sizeChunks, info.biome));
		case "chests":
			// las cantinas de la nave como las tiene el servidor (al entrar en el hangar, ShipChests: cuales estan llenas); las del
			// planeta no se tocan. Sin bloques que no existan aqui ni cantinas que no tengan esa forma (NetSanitize.chests)
			var l = NetSanitize.chests(v);
			if( l == null ) return;
			info.chests = ShipChests.replace(info.chests, l);
		case "storage":
			// en su sitio: la pantalla del stockage abierta sigue con las mismas listas
			var st = StorageData.ensure(info);
			// sin bloques ni cargas que no existan aqui (NetSanitize.storage)
			var s = NetSanitize.storage(v);
			if( s != null ) {
				for( i in 0...st.t.length ) st.t[i] = i < s.t.length ? s.t[i] : null;
				st.charges.splice(0, st.charges.length);
				for( c in s.charges ) st.charges.push(c);
			}
		case "main":
			var m = NetSanitize.mainPlanet(v);
			if( info.uni != null && m != null ) {
				info.uni.main = m.main;
				info.uni.mainTime = m.mainTime;
				info.uni.mainChanges = m.mainChanges;
			}
		case "licenses":
			// planetas de 0 en adelante y como mucho NetSanitize.GONE_MAX sistemas desaparecidos (NetSanitize.licenses)
			var l = NetSanitize.licenses(v);
			if( info.uni != null && l != null ) {
				if( l.licenses != null ) info.uni.licenses = l.licenses;
				info.uni.main = l.main;
				if( l.abandoned != null ) info.uni.abandoned = l.abandoned;
				if( l.gone != null ) info.uni.gone = l.gone;
			}
		case "licenseBonus":
			// licencias de mas que le ha puesto un gestor del servidor (GameServer.licenseBonus)
			if( info.uni != null && Std.isOfType(v, Int) ) info.uni.licenseBonus = Licenses.clampBonus(v) == 0 ? null : Licenses.clampBonus(v);
		default:
		}
	}

	/**
	 * guarda la partida: en solo, su archivo (thumb: con miniatura nueva). En multijugador no manda nada: el servidor lleva la partida
	 * y la guarda el mismo (inventario, terreno y economia con cada accion; el sitio con sus estados, CState; el mapa, el sitio en la
	 * nodriza, la vida, el paso del tutorial y lo visto, que solo ve este juego, en cuanto cambian: CMap, CLife, CTuto, CKub). Antes se
	 * la mandaba (cada 2 minutos, F5, al despegar, al salir), y con la conexion cortada se perdia lo de despues. true si sigue
	 * conectado: el aviso de F5 no cambia
	 */
	function writeSave( info : SaveInfo, thumb : Bool ) : Bool {
		if( mp != null ) return mp.isPlaying();
		return SaveData.write(info, thumb ? captureThumb() : null);
	}

	/**
	 * aviso de saveGame: si se pide, y siempre si no se ha podido escribir, con el motivo (SaveData.lastError). En multijugador no
	 * hay archivo: solo si se pide (sin conexion no se manda nada)
	 */
	function savedToast( notify : Bool, ok : Bool ) {
		if( notify || (!ok && mp == null) )
			showToast(ok ? Lang.t("saved.ok") : Lang.t("saved.error") + (mp == null ? ": " + SaveData.lastError : ""), ok ? 2 : 8);
	}

	/**
	 * Guarda la partida. thumb: con miniatura nueva (al guardar a mano, al salir o al volver al menu; las automaticas dejan la que
	 * habia). Si no se puede escribir se avisa siempre, con el motivo (SaveData.lastError). true si ha quedado escrita (en
	 * multijugador: si sigue conectado)
	 */
	function saveGame( notify : Bool, thumb = false ) : Bool {
		if( game == null ) {
			// en el espacio: la partida con la nave y el robot donde estan en el mapa
			if( spaceInfo == null || explorer == null ) return false;
			storeMapPos();
			var ok = writeSave(spaceInfo, thumb);
			savedToast(notify, ok);
			return ok;
		}
		// en el hangar se guarda la partida tal como estaba al entrar (con el tiempo jugado); en la nodriza, con lo comprado y vendido
		if( game.info.mothership == true && !GameView.editMother ) syncMothership();
		var info = game.hangar != null || game.info.mothership == true ? returnInfo() : game.toInfo();
		// dentro de la nodriza (llegando del mapa): se apunta, para que al cargar se aparezca dentro y no en el mapa
		var inMother = game.info.mothership == true && !GameView.editMother && info != null && info.uni != null && info.uni.space == true;
		if( inMother ) info.inMother = { x : game.px, y : game.py, z : game.pz, yaw : game.yaw, pitch : game.pitch };
		var ok = writeSave(info, thumb);
		if( inMother ) info.inMother = null;
		// modo de edicion: guardar (Esc, guardar y salir) tambien escribe la nave nodriza
		if( GameView.editMother && game.info.mothership == true )
			ok = (try Mothership.save(game.world) catch( e : Dynamic ) false) && ok;
		savedToast(notify, ok);
		return ok;
	}

	/** Captura de pantalla (F2): Interface.takeScreen y Render.takeScreenShot del original. Solo la escena, al tamano de la ventana:
	    sin casco, HUD, menus, caja de seleccion ni bloque en la mano; los velos de color (fades del original) y la nieve (del port) si salen.
	    Se dibuja aparte y se vuelve a mostrar todo antes del fotograma: en pantalla no cambia nada.
	    Cambio del port: el original abria el dialogo de Flash para guardar el PNG; aqui va a la carpeta screenshots de los datos
	    del juego, con el nombre del original (G55-fecha.png) */
	function takeScreen() {
		var w = engine.width, h = engine.height;
		var tex = new h3d.mat.Texture(w, h, [Target]);
		tex.depthBuffer = new h3d.mat.Texture(w, h, [Target], Depth24Stencil8);
		var scene : Array<h2d.Object> = [liquidVeil, fadeRect, hurtRect];
		var hidden2d = [for( o in s2d ) if( o.visible && scene.indexOf(o) < 0 ) o];
		var hidden3d = [for( o in game.screenShotHidden() ) if( o.visible ) o];
		for( o in hidden2d ) o.visible = false;
		for( o in hidden3d ) o.visible = false;
		engine.pushTarget(tex);
		engine.clear(engine.backgroundColor, 1, 0);
		s3d.render(engine);
		s2d.render(engine);
		engine.popTarget();
		for( o in hidden2d ) o.visible = true;
		for( o in hidden3d ) o.visible = true;
		try {
			var px = tex.capturePixels();
			// opaca, como la del original (forceAlpha)
			px.convert(BGRA);
			for( i in 0...w * h ) px.bytes.set(px.offset + i * 4 + 3, 0xFF);
			#if web
			// navegador: la captura se descarga (no se guarda con las partidas)
			WebPage.download("G55-" + Date.now().toString().split(":").join("_") + ".png", px.toPNG(1), "image/png");
			showToast(Lang.t("shot.downloaded"));
			#else
			var data = Settings.dir();
			var dir = data + "/screenshots";
			if( !sys.FileSystem.exists(dir) ) sys.FileSystem.createDirectory(dir);
			var base = "G55-" + Date.now().toString().split(":").join("_");
			var name = base + ".png", n = 1;
			// dos capturas en el mismo segundo: la segunda no pisa la primera (anadido del port)
			while( sys.FileSystem.exists(dir + "/" + name) ) name = base + " (" + (++n) + ").png";
			// compresion rapida (nivel 1): la de por defecto tarda el doble y el juego se para ese rato
			sys.io.File.saveBytes(dir + "/" + name, px.toPNG(1));
			if( shotPath != null ) Sys.println("captura F2: " + name + " " + w + "x" + h);
			// aviso de donde ha ido (anadido del port)
			var sep = Sys.systemName() == "Windows" ? "\\" : "/";
			showToast(Lang.t("shot.saved").split("%dir%").join(haxe.io.Path.withoutDirectory(data) + sep + "screenshots"));
			#end
		} catch( e : Dynamic ) {
			showToast("ERROR");
		}
		tex.depthBuffer.dispose();
		tex.dispose();
	}

	/** Quitar o poner el casco (tecla H), con las mismas animaciones que Game.update del original. */
	function toggleHelmet() {
		if( helmetSeq.length > 0 ) return;
		if( helmetOn ) {
			helmetOn = false;
			helmetSeq = [{ wait : false, to : -210, dur : 0.1, easeIn : false }, { wait : true, to : 0, dur : 0.3, easeIn : false }, { wait : false, to : -1024, dur : 0.7, easeIn : true }];
			helmetOnDone = function() helmet.visible = false;
		} else {
			helmet.visible = true;
			helmetSeq = [{ wait : false, to : -250, dur : 0.5, easeIn : true }, { wait : true, to : 0, dur : 0.1, easeIn : false }, { wait : false, to : -190, dur : 0.8, easeIn : true }];
			helmetOnDone = function() helmetOn = true;
		}
		helmetT = 0;
		helmetFrom = helmetY;
	}

	function updateHelmet( dt : Float, p : GameView ) {
		if( helmetSeq.length > 0 ) {
			var s = helmetSeq[0];
			helmetT += dt;
			if( s.wait ) {
				if( helmetT >= s.dur ) {
					helmetSeq.shift();
					helmetT = 0;
					helmetFrom = helmetY;
				}
			} else {
				var f = Math.min(1, helmetT / s.dur);
				var e = s.easeIn ? f * f : 1 - (1 - f) * (1 - f);
				helmetY = helmetFrom + (s.to - helmetFrom) * e;
				if( f >= 1 ) {
					helmetSeq.shift();
					helmetT = 0;
					helmetFrom = helmetY;
				}
			}
			if( helmetSeq.length == 0 && helmetOnDone != null ) {
				var f = helmetOnDone;
				helmetOnDone = null;
				f();
			}
		}
		// casco puesto: sigue el vaiven de la camara
		if( helmetOn && helmetSeq.length == 0 ) {
			helmetX = -20 + p.bobX;
			helmetY = -190 + Math.cos(p.walkBobbing) * 2 + p.bobY;
		}
	}

	/** El menu principal y la pantalla de carga se disenaron pegados al borde izquierdo de la zona W x H: en una ventana mas ancha
	    que 16:9, LetterBox los dejaba separados del borde (con el fondo 3D a la vista a su izquierda). Se mueven al borde real de la
	    ventana, y el texto de version al borde derecho. */
	function anchorToWindow() {
		var left = Theme.visibleArea().x;
		for( o in [mainScreen, overlayDecor] ) if( o != null ) o.x = left;
		// pegada a la derecha por su ancho (con una version mas larga salia de la ventana)
		if( versionText != null ) versionText.x = Std.int(W - 16 - versionText.textWidth * versionText.scaleX - 2 * left);
	}

	/** Coloca el casco y el brillo del jetpack cubriendo toda la ventana (escala del original: ancho/974, alto/624). */
	function layoutHelmet() {
		var a = Theme.visibleArea();
		var scale = engine.width / a.w;
		var visW = a.w, visH = a.h;
		var offX = a.x, offY = a.y;
		var sx = visW / 974, sy = visH / 624;
		for( b in [helmet, jetGlow] ) {
			b.scaleX = sx;
			b.scaleY = sy;
			b.x = offX + helmetX * sx;
			b.y = offY + helmetY * sy;
		}
		jetBar.setScale(1 / scale);
		jetBar.x = offX + (visW - 350 / scale) * 0.5;
		jetBar.y = offY + visH - 25 / scale + hudShake;
		for( b in [lifeBar, oxyBar] ) {
			b.setScale(1 / scale);
			b.x = jetBar.x;
		}
		lifeBar.y = offY + visH - 20 / scale + hudShake;
		oxyBar.y = offY + visH - 35 / scale + hudShake;
	}

	/** parte las lineas del texto de arriba a la izquierda entre dos grupos de teclas (separados por tres espacios) para que no
	    pasen de maxW (medidas sin hud.maxWidth); lo que aun no cabe lo parte hud.maxWidth */
	function fitHud( text : String, maxW : Float ) : String {
		var out = [];
		for( line in text.split("\n") ) {
			var cur = "";
			for( g in line.split("   ") ) {
				var next = cur == "" ? g : cur + "   " + g;
				if( cur != "" && hud.calcTextWidth(next) * hud.scaleX > maxW ) {
					out.push(cur);
					cur = g;
				} else
					cur = next;
			}
			out.push(cur);
		}
		return out.join("\n");
	}

	/** Barra de combustible y brillo del jetpack, como Interface.updateJetpack y el HUD del original. */
	function updateJetHud( p : GameView ) {
		var ratio = 1 - p.jetpack;
		if( ratio <= 0 ) {
			jetBar.visible = false;
		} else {
			if( ratio > 1 ) ratio = 1;
			jetBar.visible = true;
			jetBar.clear();
			jetBar.beginFill(0x000000, 0.3);
			jetBar.drawRect(0, 0, 350, 4);
			var col = ratio >= 0.8 ? 0xFD5C17 : (ratio >= 0.6 ? 0xFFA428 : 0xFFD900);
			jetBar.beginFill(col, 1);
			jetBar.drawRect(0, 0, ratio * 350, 4);
			jetBar.endFill();
		}
		drawBar(oxyBar, p.oxygen / p.hero.oxygenMax, 10, 0x4AA5FF);
		// en creativo la vida no cuenta (ni dano ni curacion): sin barra, aunque la partida venga herida (vuelta de supervivencia, o
		// una de aventura cargada con --creative)
		drawBar(lifeBar, p.creative ? 1 : p.life / p.hero.lifeMax, 5, 0xA3F50A);
		// el brillo solo se ve con el casco puesto (Hero.hx: if game.hudOn)
		jetGlow.visible = p.thrusting && helmetOn;
		if( jetGlow.visible ) jetGlow.alpha = 0.3 + Math.random() * 0.7;
	}

	/**
	 * Icono "power" con un turbo minero cerca (Hero.set_miningPower -> Interface.setStatus). Como Game.updateInterface:
	 * parpadea (|sin(t * 5)|) y va abajo a la izquierda del casco (statusMC.x = helmet.x + 100, y = helmet.y + 650 - alto, en
	 * pixeles de la imagen del casco). Con el casco quitado o poniendose se queda donde va el casco en reposo.
	 */
	function updateStatus( dt : Float, p : GameView ) {
		statusTime += dt;
		statusIcon.visible = p.miningPower > 1;
		if( !statusIcon.visible ) return;
		statusIcon.alpha = Math.abs(Math.sin(statusTime * 5));
		var a = Theme.visibleArea();
		var scale = engine.width / a.w;
		var hx = helmetOn ? helmetX : -20., hy = helmetOn ? helmetY : -190.;
		// x2 en pixeles de pantalla, como las barras
		statusIcon.setScale(2 / scale);
		statusIcon.x = a.x + (hx + 100) * a.w / 974;
		statusIcon.y = a.y + (hy + 650) * a.h / 624 - 32 / scale + hudShake; // tiembla con el HUD (Interface.ui)
	}

	/** Interface.updateLife / updateOxygen: fondo negro y la parte llena; oculta si esta llena */
	static function drawBar( g : h2d.Graphics, ratio : Float, h : Int, col : Int ) {
		g.visible = ratio < 1;
		if( !g.visible ) return;
		if( ratio < 0 ) ratio = 0;
		g.clear();
		g.beginFill(0x000000, 0.3);
		g.drawRect(0, 0, 350, h);
		g.beginFill(col, 1);
		g.drawRect(0, 0, ratio * 350, h);
		g.endFill();
	}

	/** tutorial: objetivo, flecha y aura jugando y en el mapa (no en pausa, en los menus ni con la tienda o la paleta abiertas) */
	function updateTutorial( dt : Float ) {
		var playing = state == Playing && game != null && !paletteOpen;
		var onMap = state == Exploring && explorer != null && !explorer.paused && current == null;
		var info = playing ? game.info : onMap ? spaceInfo : null;
		var g = playing ? game : null;
		// bajo la barra del inventario (con el nombre del bloque elegido debajo, InvBar.showName: unos 70 px, fijo para que el
		// recuadro no se mueva cuando ese nombre aparece y se va) y, si se ve, bajo la ayuda de las teclas
		var top = invBar != null && invBar.visible ? 72. : 0.;
		if( hud.visible && hud.text != "" ) top = Math.max(top, hud.y + hud.textHeight * hud.scaleY + 8);
		guide.update(dt, info == null ? null : tutorial.text(info, g), g, tutorial.targets(g), s3d.camera, top);
	}

	/** aviso abajo de la pantalla durante `time` segundos (el ultimo 0,6 s se desvanece) */
	function showToast( msg : String, time = 2.2 ) {
		// los largos (licencias) pasan a otra linea, hacia arriba: la ultima queda donde siempre; en el mapa, encima de la barra
		// de abajo de la ventana del planeta (sus botones)
		toast.maxWidth = (W - 120) / toast.scaleX;
		toast.textAlign = Center;
		toast.text = msg;
		toast.x = 60;
		toastBase = state == Exploring ? 548 : state == Menu ? 470 : 640;
		toast.visible = true;
		toast.alpha = 1;
		toastTime = time;
		toastFrame = hxd.Timer.frameCount;
		// en los menus, delante de la pantalla abierta (si no, el panel de Multijugador lo tapa)
		if( state == Menu && toast.parent != null ) toast.parent.addChild(toast);
		placeToast();
	}

	/** espacio libre entre el aviso y lo que no debe tapar */
	static inline var TOAST_GAP = 6;

	/**
	 * El aviso de abajo no tapa ningun boton ni control de lo que este abierto (menu, ventana de confirmacion, panel, tienda,
	 * stockage, ventana del planeta del mapa...): se queda en toastBase si alli no hay nada y, si no, sube al sitio libre mas
	 * cercano, justo encima de un control (nunca mas abajo: alli lo tapaba el borde del casco). Antes se quedaba siempre abajo y en
	 * los menus de la pausa caia encima de Retour. Sin sitio libre, donde siempre. Se mira al mostrarlo y cada poco mientras se ve
	 * (la pantalla de debajo puede cambiar)
	 */
	function placeToast() {
		toastCheck = 0.2;
		// delante de lo que este abierto, tambien de lo que se abra mientras se ve (la pausa, el stockage, la tienda)
		var p = toast.parent;
		if( p != null && p.getChildIndex(toast) != p.numChildren - 1 ) p.addChild(toast);
		var sy = toast.scaleY, h = toast.textHeight * sy, tw = toast.textWidth * toast.scaleX;
		// los largos pasan a otra linea, hacia arriba: la ultima queda en toastBase
		var want = toastBase - (toast.textHeight - toast.font.lineHeight) * sy;
		var x0 = W * 0.5 - tw * 0.5 - 10, x1 = W * 0.5 + tw * 0.5 + 10;
		var obs = toastObstacles(x0, x1);
		var top = Theme.visibleArea().y + 4;
		function free( y : Float ) : Bool {
			if( y < top || y > want ) return false;
			for( b in obs ) if( y < b.yMax + TOAST_GAP && y + h > b.yMin - TOAST_GAP ) return false;
			return true;
		}
		var best = want;
		if( !free(want) ) {
			var dist = Math.POSITIVE_INFINITY;
			for( b in obs )
				for( y in [b.yMax + TOAST_GAP, b.yMin - TOAST_GAP - h] )
					if( Math.abs(y - want) < dist && free(y) ) {
						dist = Math.abs(y - want);
						best = y;
					}
		}
		toast.y = Math.round(best);
	}

	/**
	 * lo que el aviso no debe tapar entre x0 y x1: lo que se pulsa (h2d.Interactive: botones, filas, campos, pestanas...) y las
	 * casillas (SlotGrid), lo que se ve de toda la escena 2D. Lo que ocupa media ventana o mas no cuenta: son fondos que se
	 * quedan los clics (la pantalla de detras de una ventana, el mapa)
	 */
	function toastObstacles( x0 : Float, x1 : Float ) : Array<h2d.col.Bounds> {
		var out = [];
		function walk( o : h2d.Object ) {
			if( !o.visible || o == toast ) return;
			var b : h2d.col.Bounds = null;
			var it = Std.downcast(o, h2d.Interactive);
			if( it != null ) {
				// sin color de fondo, getBounds no cuenta su zona (h2d.Interactive.getBoundsRec): sus esquinas en la escena
				var a = it.localToGlobal(new h2d.col.Point(0, 0)), c = it.localToGlobal(new h2d.col.Point(it.width, it.height));
				b = h2d.col.Bounds.fromValues(Math.min(a.x, c.x), Math.min(a.y, c.y), Math.abs(c.x - a.x), Math.abs(c.y - a.y));
			} else if( Std.isOfType(o, SlotGrid) ) b = o.getBounds(s2d);
			if( b != null && !b.isEmpty() && b.width * b.height < W * H * 0.5 && b.xMax > x0 && b.xMin < x1 ) out.push(b);
			for( c in o ) walk(c);
		}
		walk(s2d);
		return out;
	}

	/** partidas de ejemplo para las capturas (--demo-saves: las 3 primeras) y para probar la lista (devsaves N); de la cuarta en
	    adelante, una de cada cuatro es creativa, otra se creo con la 0.7 y otra es de antes de que se apuntaran las versiones */
	function makeDemoSaves( n = 3 ) {
		var names = ["Base Alfa", "Cráter del Norte", "Mundo helado", "Colonia Beta", "Dunas rojas", "Bosque de ácido", "Mina lunar", "Ciudad perdida", "Puesto Gamma", "Valle oculto"];
		var biomes = ["BIAutumn", "BIMoon", "BIWinterPeaks", "BIMars", "BIMars", "BIAcidForest", "BIMoon", "BIAcidForest", "BIAutumn", "BIWinterPeaks"];
		for( i in 0...n ) {
			var k = i % names.length;
			var info = SaveData.create(names[k] + (i < names.length ? "" : " " + (1 + Std.int(i / names.length))), 1000 + i * 77, biomes[k], 1 + (i % 2), i % 4 == 3);
			info.playSeconds = 900 + i * 4100;
			info.saved = Date.now().getTime() - i * 86400000.0 * 1.3;
			if( i >= 3 && i % 4 == 1 ) info.createdWith = "0.7";
			if( i >= 3 && i % 4 == 2 ) info.createdWith = info.savedWith = null;
			SaveData.write(info, null, false);
		}
	}

	/** pruebas (devsaves N): borra las partidas de la carpeta de datos y crea N de ejemplo. Solo con GALAXY55_DATA (devrun.ps1),
	    para no tocar nunca las partidas de verdad */
	public function devSaves( n : Int ) {
		var data = Sys.getEnv("GALAXY55_DATA");
		if( data == null || data == "" ) {
			Sys.println("devsaves: solo con GALAXY55_DATA (devrun.ps1)");
			return;
		}
		var d = SaveData.dir();
		for( f in sys.FileSystem.readDirectory(d) )
			for( ext in [".g55", ".g55.tmp", ".g55.bak", ".json", ".png"] )
				if( StringTools.endsWith(f, ext) ) {
					sys.FileSystem.deleteFile(d + "/" + f);
					break;
				}
		// y las copias de las partidas de antes ya migradas (SaveData.migrate)
		var b = d + "/" + UnknownBlocks.BACKUPS;
		if( sys.FileSystem.exists(b) ) for( f in sys.FileSystem.readDirectory(b) ) sys.FileSystem.deleteFile(b + "/" + f);
		makeDemoSaves(n);
		Sys.println("devsaves: " + n + " partidas de ejemplo en " + d);
	}

	/** pruebas (print saves): las partidas en el orden de la lista, con su modo, tutorial, inventario y miniatura */
	public function devSavesInfo() : String {
		var out = [];
		for( l in SaveData.list() ) {
			var i = SaveData.peek(l.id);
			if( i == null ) {
				out.push("'" + l.name + "' ilegible: " + (l.unreadable != null ? l.unreadable : SaveData.lastError));
				continue;
			}
			var blocks = 0, charges = 0;
			for( s in i.inv.t ) if( s != null ) blocks += s.n;
			for( c in i.inv.charges ) charges += c.n;
			out.push("'" + i.name + "' " + (i.creative == true ? (i.survival == true ? "creativo(supervivencia)" : "creativo") : "aventura") + " tutorial=" + i.tutorial + " " + i.biome + "/" + i.sizeChunks
				+ " bloques=" + blocks + " cargas=" + charges + " miniatura=" + (SaveData.thumb(i.id) != null ? "si" : "no") + " guardado=" + DateTools.format(Date.fromTime(i.saved), "%d/%m %H:%M:%S")
				+ " version=" + i.createdWith + "/" + i.savedWith + " fila='" + SaveRow.versions(i) + "'" + (SaveData.isOldGeneration(i) ? " antigua" : "")
				+ " semilla=" + (i.uni != null ? i.uni.seed : i.seed) + " equipo_suelo=" + (DeathDrops.enabled(i) ? "si" : "no"));
		}
		return out.length + " partidas:\n  " + out.join("\n  ");
	}

	/** pruebas (print menu): la pantalla abierta (o la ventana encima), el control con el foco y, en la lista de partidas o en Nueva
	    partida, lo que se ve */
	public function devMenuInfo() : String {
		var s = modal != null && modal.parent != null ? modal : current;
		if( s == null ) return curInfo() != null ? "jugando '" + curInfo().name + "'" : "ninguna";
		function desc( w : Widget ) : String {
			// pantallas sin controles navegables (el editor de kubes): no hay foco que describir
			if( w == null ) return "-";
			if( Std.isOfType(w, SaveRow) ) {
				var r = cast(w, SaveRow);
				return "fila '" + r.info.name + "' (" + SaveRow.ACTIONS[r.action] + ")";
			}
			if( Std.isOfType(w, Selector) ) {
				var c = cast(w, Selector);
				return c.title + " = " + c.choices[c.index];
			}
			if( Std.isOfType(w, TextField) ) {
				var t = cast(w, TextField);
				return t.title + " = '" + t.text + "'" + (t.typing ? " (escribiendo)" : "");
			}
			if( Std.isOfType(w, CheckBox) ) return "'" + @:privateAccess w.label.text + "' " + (cast(w, CheckBox).checked ? "[x]" : "[ ]");
			if( Std.isOfType(w, InfoButton) ) return "'" + @:privateAccess w.label.text + "' (" + cast(w, InfoButton).getValue() + ")";
			return "'" + @:privateAccess w.label.text + "'";
		}
		var out = "pantalla " + currentName + (s == modal ? " + ventana" : "") + ", foco " + desc(s.widgets[s.focus]);
		if( s == current && Std.isOfType(s, LoadScreen) ) {
			var l = cast(s, LoadScreen);
			out += "; filas " + l.rows.length + ", a la vista " + [for( r in l.rows ) if( r.visible ) r.info.name].join(" | ");
		} else if( s == current && currentName == "new" ) {
			out += "; filas " + [for( w in s.widgets ) if( w.visible ) desc(w)].join(" | ") + "; panel " + Std.int(s.widgets[0].y - 120) + ".." + Std.int(s.widgets[s.widgets.length - 1].y + 88);
		} else if( s == current && (currentName == "computer" || currentName == "ship" || currentName == "escorp" || currentName == "upgrades") ) {
			// ordenador de a bordo, Nave y Contactar con la ESCorp: los botones, entre corchetes los desactivados y con VERDE el que
			// marca el tutorial (markTutoButton)
			out += "; botones " + [for( w in s.widgets ) (w.enabled ? desc(w) : "[" + desc(w) + "]") + (w.getObjectByName(TUTO_MARK) != null ? " VERDE" : "")].join(" | ");
		} else if( s == current && currentName == "release" ) {
			// Liberar una licencia: cada planeta con lo que dice su fila (quien esta en el) y si se ve
			out += "; filas " + [for( r in releaseRows ) r.pid + " " + r.name + " (" + @:privateAccess r.row.status.text + ")" + (r.row.visible ? "" : " oculta")].join(" | ");
		} else if( s == current && currentName == "licenses" ) {
			out += "; botones " + [for( w in s.widgets ) w.enabled ? desc(w) : "[" + desc(w) + "]"].join(" | ");
		}
		return out;
	}

	// ---------------------------------------------------------------- bucle principal

	/** --frametime[=MS]: avisar de los fotogramas de mas de MS milisegundos (250 por defecto) */
	static var frameTime = frameLimit() > 0;
	static var frameMax = frameLimit();
	static function frameLimit() : Float {
		for( a in Sys.args() ) {
			if( a == "--frametime" ) return 0.25;
			if( StringTools.startsWith(a, "--frametime=") ) return Std.parseFloat(a.substr(12)) / 1000;
		}
		return 0;
	}
	var lastStamp = 0.;
	/** --mpprof con --frametime: de que parte era el fotograma lento (update entero, red, avisos, chat; render) */
	var profUpdateStart = 0.;
	var profUpdate = 0.;
	var profMp = 0.;
	var profWatch = 0.;
	var profOverlay = 0.;
	var profRender = 0.;
	var profRenderEnd = 0.;

	override function render( e : h3d.Engine ) {
		var t = haxe.Timer.stamp();
		profUpdate = (t - profUpdateStart) * 1000;
		super.render(e);
		profRender = (haxe.Timer.stamp() - t) * 1000;
		profRenderEnd = haxe.Timer.stamp();
	}

	/** VSync de Opciones (--novsync lo quita siempre, para diagnosticar) */
	function applyVsync() {
		// navegador: la pagina se dibuja siempre al ritmo de la pantalla
		#if web return; #end
		hxd.Window.getInstance().vsync = Settings.vsync && Sys.args().indexOf("--novsync") < 0;
	}

	/** Limite de FPS de Opciones: espera lo que falte hasta el siguiente fotograma */
	var nextFrame = 0.;
	function limitFps() {
		var fps = Settings.maxFps;
		// cambio del port: sin limite, mientras otro hilo genera algo (el planeta que se carga, los fondos del mapa) la pantalla va
		// a BUSY_FPS como mucho. A 400 imagenes por segundo y mas el hilo tardaba mucho mas (se disputan el recolector de memoria de
		// HashLink): los fondos del mapa 8 s en vez de 5,3 s, un sistema hasta 4,5 s en vez de 1,8 s. A 144 o a 10, lo mismo
		if( fps <= 0 && backgroundBusy() ) fps = BUSY_FPS;
		// navegador: no se puede esperar (lo marca la pantalla)
		if( fps <= 0 #if web || true #end ) {
			nextFrame = 0;
			return;
		}
		var now = haxe.Timer.stamp(), step = 1 / fps;
		if( nextFrame > now ) {
			Sys.sleep(nextFrame - now);
			now = nextFrame;
		}
		// si va retrasado (fotograma lento) no se intenta recuperar
		nextFrame = (nextFrame <= 0 || now - nextFrame > step) ? now + step : nextFrame + step;
	}

	/** limite de imagenes por segundo mientras otro hilo genera algo (limitFps) */
	static inline var BUSY_FPS = 144;

	/**
	 * otro hilo puede estar generando algo: al arrancar (el primer planeta del fondo del menu), en una pantalla de carga (el planeta
	 * se genera en otro hilo, el mapa prepara sus fondos) o en el mapa mientras genera un sistema (Explorer.busy)
	 */
	function backgroundBusy() : Bool {
		return state == Boot || state == Loading || (explorer != null && explorer.busy());
	}

	/** distancia hasta la que se busca una anomalia que nieva (snowArea): mas alla de su radio, la red de copos no la alcanza */
	static inline var SNOW_AREA_REACH = 48.;

	/**
	 * Anadido del port: efecto de una anomalia en su entorno. La zona de nieve (Snow.area) de la anomalia mas cercana a la camara
	 * cuya estructura nieva (Structures: snow), si su evento del calendario dura hoy (CalendarEvents: el Sapin de Noel deja de
	 * nevar el 1 de enero aunque el planeta siga cargado); null si no hay ninguna cerca. Su centro es el de su caja (en x, y
	 * respecto a su origen, sin salto en el borde del planeta: lo mas cerca de la camara; en z alturas del mundo), un poco alto
	 */
	function snowArea( w : World ) : { x : Float, y : Float, z : Float, r : Float } {
		var cam = s3d.camera.pos, best = null, bestD = Math.POSITIVE_INFINITY;
		for( a in w.anomalies() ) {
			var def = gen.Structures.get(a.id);
			if( def == null || def.snow == null || (def.event != null && !CalendarEvents.isActive(def.event)) ) continue;
			var dx = a.x + (a.box[0] + a.box[3] + 1) * 0.5 - cam.x, dy = a.y + (a.box[1] + a.box[4] + 1) * 0.5 - cam.y;
			dx -= Math.round(dx / w.size) * w.size;
			dy -= Math.round(dy / w.size) * w.size;
			var d = Math.sqrt(dx * dx + dy * dy);
			if( d > def.snow + SNOW_AREA_REACH || d >= bestD ) continue;
			bestD = d;
			best = snowAreaBuf;
			best.x = cam.x + dx;
			best.y = cam.y + dy;
			best.z = (a.box[2] + a.box[5]) * 0.5 + 3;
			best.r = def.snow * 1.;
		}
		return best;
	}

	/**
	 * la zona que devuelve snowArea (cambio del port): el mismo objeto de una imagen a otra, rehecho en cada una (antes uno nuevo en
	 * cada imagen con una anomalia cerca). Snow.area se vuelve a poner en cada imagen y nadie se lo guarda
	 */
	var snowAreaBuf = { x : 0., y : 0., z : 0., r : 0. };

	/**
	 * Mediciones por imagen (anadido del port, dev `perf start` / `perf stop ETIQUETA`): el intervalo entre imagenes, lo que tardaron
	 * el update y el render de la anterior (profUpdate, profRender) y sus llamadas de dibujo y triangulos (h3d.Engine), para comparar
	 * dos planetas o dos compilaciones sin el VSync (--novsync) escondiendo el coste real
	 */
	var perfT : Array<Float> = null;
	var perfU : Array<Float>;
	var perfR : Array<Float>;
	var perfC : Array<Float>;
	var perfTri : Array<Float>;
	var perfLast = 0.;

	public function perfStart() {
		perfT = [];
		perfU = [];
		perfR = [];
		perfC = [];
		perfTri = [];
		perfLast = 0;
	}

	function perfSample( now : Float ) {
		if( perfLast > 0 ) {
			perfT.push((now - perfLast) * 1000);
			perfU.push(profUpdate);
			perfR.push(profRender);
			perfC.push(engine.drawCalls);
			perfTri.push(engine.drawTriangles);
		}
		perfLast = now;
	}

	/** la linea de resumen de lo medido desde perfStart (media, mediana, percentil 95 y maximo del intervalo entre imagenes en ms) */
	public function perfStop( label : String ) : String {
		if( perfT == null || perfT.length == 0 ) return "perf " + label + ": sin imagenes";
		function avg( l : Array<Float> ) : Float {
			var t = 0.;
			for( v in l ) t += v;
			return t / l.length;
		}
		function r( v : Float, ?d = 100. ) : Float return Math.round(v * d) / d;
		var sorted = perfT.copy();
		sorted.sort(Reflect.compare);
		var n = sorted.length;
		var out = "perf " + label + ": " + n + " imagenes, " + r(avg(perfT)) + " ms de media (" + Std.int(1000 / avg(perfT)) + " fps), mediana " + r(sorted[n >> 1])
			+ ", p95 " + r(sorted[Std.int(n * 0.95)]) + ", max " + r(sorted[n - 1]) + " | update " + r(avg(perfU)) + " ms, render " + r(avg(perfR))
			+ " ms | " + r(avg(perfC), 1) + " llamadas de dibujo, " + Std.int(avg(perfTri)) + " triangulos";
		perfT = null;
		return out;
	}

	override function update( dt : Float ) {
		var tFrame = haxe.Timer.stamp();
		limitFps();
		if( perfT != null ) perfSample(tFrame);
		frames++;
		// diagnostico (--frametime): fotogramas lentos y en que estado estaba el juego
		if( frameTime ) {
			var now = haxe.Timer.stamp();
			if( lastStamp > 0 && now - lastStamp > frameMax ) Sys.println("parada " + Std.int((now - lastStamp) * 1000) + " ms en el fotograma " + frames + ", estado " + state + (bgBuilding != null ? ", construyendo fondo" : "")
				+ (MultiSession.PROF ? " (update " + Std.int(profUpdate) + " ms: red " + Std.int(profMp) + ", avisos " + Std.int(profWatch) + ", chat " + Std.int(profOverlay) + "; render " + Std.int(profRender) + " ms; entre fotogramas " + Std.int((tFrame - profRenderEnd) * 1000) + " ms, limite de FPS " + Std.int((now - tFrame) * 1000) + " ms)" : ""));
			lastStamp = now;
		}
		if( dt > 0.1 ) dt = 0.1;
		// pruebas (--fixeddt=S): cada fotograma avanza lo mismo; asi un guion da lo mismo en un PC lento o cargado (port/dev/baseline.ps1)
		if( FIXED_DT > 0 ) dt = FIXED_DT;
		// multijugador: el servidor del anfitrion y el cliente no se paran nunca (menus, carga, pausa)
		var tp0 = haxe.Timer.stamp();
		profUpdateStart = tp0;
		if( mp != null ) mp.pump(state == Paused && !mpLive() ? 0 : dt);
		#if web
		// la captura que esperaba a que se soltara Echap (captureMouse); pasado 1 s se pide igual (la ventana pudo perder la tecla)
		if( lockAfterEsc >= 0 ) {
			lockAfterEsc += dt;
			if( !captured ) lockAfterEsc = -1;
			else if( !hxd.Key.isDown(hxd.Key.ESCAPE) || lockAfterEsc > 1 ) {
				lockAfterEsc = -1;
				hxd.Window.getInstance().mouseMode = Relative(onMouse, true);
			}
		}
		// puntero perdido en el plein ecran (onMouseModeChange): si el plein ecran sigue, no fue su salida: pausa (o, pilotando, deja la nave)
		if( lockLostAt > 0 && haxe.Timer.stamp() - lockLostAt > 0.3 ) {
			lockLostAt = 0;
			if( captured && state == Playing && game != null && WebPage.isFullscreen() && js.Browser.document.pointerLockElement == null ) {
				if( game.piloting ) game.stopPiloting();
				else pause();
			}
		}
		// Echap llega al juego mientras tiene algo que cerrar (el navegador no sale del plein ecran con ella); si no, es del navegador
		var owned = escapeOwned();
		if( owned != escapeOwnedLast ) {
			escapeOwnedLast = owned;
			WebPage.escapeLock(owned);
		}
		#else
		// F11 o Alt+Intro: el plein ecran, como Opciones > Graficos (Echap nunca lo toca). No al elegir una tecla (KeysScreen)
		if( !choosingKey() && (hxd.Key.isPressed(hxd.Key.F11) || (hxd.Key.isPressed(hxd.Key.ENTER) && hxd.Key.isDown(hxd.Key.ALT))) ) {
			Settings.fullscreen = !Settings.fullscreen;
			hxd.Window.getInstance().displayMode = Settings.fullscreen ? Borderless : Windowed;
			Settings.save();
		}
		#end
		var tp1 = haxe.Timer.stamp();
		mpWatch();
		var tp2 = haxe.Timer.stamp();
		mpOverlay(dt);
		profMp = (tp1 - tp0) * 1000;
		profWatch = (tp2 - tp1) * 1000;
		profOverlay = (haxe.Timer.stamp() - tp2) * 1000;
		// iconos grandes de la Base de datos ESCorp y de la paleta: unos pocos por fotograma (mas con una de ellas abierta); los de
		// reserva, solo en la pantalla de carga del planeta, mas deprisa con el mundo ya hecho. Antes seguian jugando, pasados 2 s
		// de la llegada, dibujando fuera de pantalla en cada imagen: sospechosos del parpadeo que se ve con algunas tarjetas en
		// los primeros segundos (el casco, el cielo y el HUD desaparecen a ratos y solo quedan los cristales; video de Pvie)
		var spareIcons = state == Loading && loadWorld != null;
		if( IconMesh.Icons.busy(spareIcons) )
			IconMesh.Icons.pump(database != null || palette != null ? 8 : spareIcons && loadWorld.isReady() ? 30 : 3, spareIcons);
		if( state != Playing ) {
			jetBar.visible = false;
			lifeBar.visible = false;
			oxyBar.visible = false;
			jetGlow.visible = false;
			statusIcon.visible = false;
		}
		// el casco se ve jugando y en pausa; en los menus no
		if( game == null || (state != Playing && state != Paused) ) {
			helmet.visible = false;
			helmetOn = true;
			helmetSeq = [];
			helmetX = -20;
			helmetY = -190;
		}
		anchorToWindow();

		// planeta de fondo del menu
		if( state == Boot ) {
			// pruebas: las primeras ordenes "boot" del guion, en esta pantalla (Generando el planeta...)
			if( dev != null ) dev.bootFrame(this);
			bgUpdate(dt);
			var p = bgBuilding != null ? bgBuilding.progress : (bgWorlds.length > 0 ? 1.0 : 0.0);
			setProgress(p);
			if( bgWorlds.length > 0 ) {
				state = Menu;
				ui.removeChildren();
				bar = null;
				#if web
				// navegador: la primera vez, el idioma de la pagina, puesto ya al leer los ajustes (Settings.firstLang: la pantalla de
				// arranque sale en el), se guarda sin la pantalla de idiomas (se cambia luego en Opciones)
				if( Settings.firstRun && WebMain.lang != null && Lang.CODES.indexOf(WebMain.lang) >= 0 ) {
					Settings.firstRun = false;
					Settings.save();
				}
				#end
				if( Settings.firstRun && shotPath == null ) show("firstlang") else
				show(shotScreen == "load" || shotScreen == "new" || StringTools.startsWith(shotScreen, "options") ? shotScreen : "main");
			}
		}
		if( state == Menu || state == Loading ) {
			if( state == Menu ) bgUpdate(dt);
			bgCamera(dt);
		}

		if( state == Loading && (loadWorld != null || loadSteps.length > 0) ) {
			var skyDone = false;
			if( loadWorld == null )
				loadSteps.shift()();
			else {
				if( !loadWorld.isReady() ) loadWorld.step(14);
				else if( loadShip != null ) loadShip.step(14);
				// el cielo de espacio de la nodriza (Sky.stepSpace) se pinta a la vez; mas deprisa cuando el mundo ya esta
				skyDone = loadWorld.sky.stepSpace(loadWorld.isReady() ? 30 : 8);
			}
			// Game.update: el trozo avanza 0.1 en cada imagen y vuelve al principio
			loadAnimPos += 0.1;
			if( loadAnimPos > 1 ) loadAnimPos--;
			drawLoadAnim();
			loadFrames++;
			if( dev != null ) dev.loadingFrame(this);
			if( skyDone && loadWorld.isReady() && (loadShip == null || loadShip.isReady()) && !IconMesh.Icons.busy(true) ) finishLoading();
		}

		if( state == Playing && game != null ) {
			var K = hxd.Key;
			if( chatBox != null && (chatBox.typing || chatBox.stoppedFrame == hxd.Timer.frameCount) ) {
				// escribiendo en el chat (o el Intro/Esc que lo cierra): el juego sigue sin controles
				game.update(dt, false, pad);
				if( game == null || state != Playing ) return;
				game.updateCamera();
			} else if( signEdit != null ) {
				// la ventana del panneau en bois: el juego sigue sin controles; Esc e Intro son suyos (ni pausa ni chat)
				game.stopSounds();
				game.update(dt, false, pad);
				if( game == null || state != Playing ) return;
				if( signEdit != null ) updateSign(pad);
				game.updateCamera();
			} else if( paletteOpen ) {
				game.stopSounds();
				if( shop != null ) {
					shop.update(dt, pad);
				} else if( contracts != null ) {
					contracts.update(dt, pad);
				} else if( database != null ) {
					database.update(dt, pad);
				} else if( storage != null ) {
					storage.update(dt, pad);
				} else if( invScreen != null ) {
					// Select del mando: la bascula a creativo (el boton de arriba a la derecha); Y tira, como al jugar
					if( pad != null && pad.isPressed(pad.config.back) && game.canSwitchMode() ) switchMode();
					else invScreen.update(dt, pad);
				} else if( palette != null ) {
					// Y del mando: la bascula a supervivencia (el boton de abajo a la derecha)
					if( pad != null && pad.isPressed(pad.config.Y) && game.canSwitchMode() ) switchMode();
					else palette.update(dt, pad);
				} else if( K.isPressed(K.ESCAPE) || Keys.pressed("palette") ) closePalette();
				// la tienda y los contratos salen del ordenador de a bordo: tampoco paran el juego (ver abajo, state == Paused); la
				// barra de vida se ve bajo el panel
				// en multijugador nada para el mundo: tampoco la paleta (anadido del port)
				if( shop != null || contracts != null || database != null || invScreen != null || storage != null || mpLive() ) {
					game.update(dt, false, pad);
					if( game == null || state != Playing ) return;
					updateJetHud(game);
				}
				game.updateCamera();
			} else if( game.piloting && (K.isPressed(K.ESCAPE) || (pad != null && pad.isPressed(pad.config.start))) ) {
				// anadido del port: Esc o Start dejan la nave donde esta (sin pausar)
				game.stopPiloting();
				pausedThisFrame = true;
			} else if( chest == null && !game.piloting && (Keys.pressed("palette") || (pad != null && pad.isPressed(pad.config.ranalogClick))) ) {
				// I / R3: la paleta en creativo; la pantalla de inventario en aventura y en supervivencia (con la bascula si la partida es creativa)
				if( game.creative ) openPalette() else openInventory();
			} else if( chest == null && (K.isPressed(K.ESCAPE) || (pad != null && pad.isPressed(pad.config.start))) ) { pause(); pausedThisFrame = true; }
			else {
				// con la cantina abierta el juego sigue (Esc o B la cierran, sin pausar)
				if( chest != null ) {
					updateChestDrag();
					chest.update(dt, pad);
				}
				// multijugador: en las casillas de salida del hangar hasta que el servidor contesta (hangarSave)
				game.update(dt, hangarSave == null, pad);
				// salir de la nodriza o del hangar (ordenador, teletransporte) cambia de mundo dentro de update
				if( game == null || state != Playing ) return;
				tutorial.update(dt, game);
				// Process.update del original: la cantina se cierra si el jugador se ha alejado
				if( chest != null && chest.far(game) ) closeChest();
				game.updateCamera();
				// guardar (F5), coordenadas (F), casco (H) y la ayuda: teclas de Keys
				if( Keys.pressed("save") ) saveGame(true, true);
				autosaveTimer += dt;
				if( autosaveTimer > 120 ) {
					autosaveTimer = 0;
					// en multijugador nada: el servidor lleva la partida y la guarda el mismo (writeSave). F5 sigue avisando
					if( mp == null ) saveGame(true);
				}
				var p = game;
				// temblor del HUD (Interface.updateShake): sube o baja al azar hasta 10 px de la ventana * shake;
				// en pausa y en los menus no se recalcula y se queda quieto
				hudShake = p.shake <= 0 ? 0 : Math.random() * 10 * p.shake * (Std.random(2) * 2 - 1) * Theme.visibleArea().w / engine.width;
				// F (Game.checkKeys) muestra u oculta solo la linea de coordenadas y fps; la ayuda en pantalla (anadido del port) va con su opcion
				if( chest == null && Keys.pressed("fps") ) showFps = !showFps; // con la cantina abierta no (actionKeys = false)
				var lines = [];
				if( showFps ) lines.push(Std.int(p.px) + ", " + Std.int(p.py) + ", " + Std.int(p.pz) + "   " + Std.int(engine.fps) + " fps");
				// anadido del port: en creativo, debajo, la anomalia en la que se esta (GameView.anomaliesHere), si hay una
				var here = showFps && p.creative ? p.anomaliesHere() : null;
				if( here != null && here.length > 0 ) lines.push(StringTools.replace(Lang.t("hud.anomaly"), "%n%", [for( n in here ) KubData.get().anomalyName(n)].join(", ")));
				// con la cantina abierta, la ayuda de las teclas del juego no (casi todas estan desactivadas; la ventana tiene la suya)
				if( Settings.showHelp && chest == null ) lines.push(Keys.fill(p.piloting ? Lang.t("hud.pilot") : Lang.t("hud.help")) + (p.piloting ? "" : "\n" + Keys.fill(Lang.t(p.creative ? "hud.creative" : p.canSwitchMode() ? "hud.survival" : "hud.inventory"))));
				// cambio del port: la ayuda no llega a los avisos de arriba a la derecha (KubNotify); antes, sin ancho maximo, su linea
				// larga pasaba por debajo de ellos
				var maxW = kubNotify.leftX() - 16 - hud.x;
				hud.maxWidth = null;
				hud.text = fitHud(lines.join("\n"), maxW);
				hud.maxWidth = maxW / hud.scaleX;
				msgText.visible = game.message != null;
				if( game.message != null ) {
					msgText.text = game.message;
					msgText.textColor = game.messageRed ? 0xFF1C1C : 0xFFFFFF;
					msgText.maxWidth = 600 / msgText.scaleX;
					msgText.setPosition(s2d.width * 0.5 - 300, s2d.height * 0.72 + hudShake);
				}
				if( chest == null && (Keys.pressed("helmet") || (pad != null && pad.isPressed(pad.config.back))) ) toggleHelmet();
				if( !helmet.visible && helmetOn ) helmet.visible = true;
				updateHelmet(dt, p);
				updateJetHud(p);
				updateStatus(dt, p);
				if( invBar != null ) {
					invBar.tutorial = Tutorial.active(game.info);
					invBar.update(dt);
					invBar.y = hudShake;
				}
				// sin la carga que pide el bloque que se mina (GameView.mine): el aviso de siempre, arriba a la derecha
				if( game.lackCharge != null ) kubNotify.push(KubNotify.missingCharge(game.lackCharge));
				game.lackCharge = null;
				cross.y = dot.y = Std.int(H * 0.5) + hudShake;
			}
		} else if( state == Paused && game != null ) {
			// el ordenador de a bordo no es una pausa (Game.openComputerMenu solo quita actionKeys): el juego sigue, se cura en la
			// nave y el mundo no se para. Cambio del port: sin ningun control (ni andar ni mirar), el teclado y el raton son del menu
			// la pantalla de licencias sale del ordenador de a bordo y tampoco para el juego (aviso del PR 77)
			// la conversacion con el robot tampoco: el se mueve y habla mientras la camara lo encuadra
			// en multijugador la pausa no para el mundo (anadido del port): los demas siguen y lo que pasa llega igual
			if( (current != null && (currentName == "computer" || currentName == "ship" || currentName == "licenses" || currentName == "release" || currentName == "robot")) || mpLive() ) {
				if( currentName == "robot" ) updateRobotDialog(dt);
				game.update(dt, false, pad);
				if( game == null || state != Paused ) return;
			}
			game.updateCamera();
		}
		// el casco (y las barras) se recolocan en cada imagen tambien en la pausa, en el ordenador de a bordo y con sus paneles
		// (licencias, contratos, comercio, Base de datos ESCorp), donde siguen a la vista: antes solo jugando, y al cambiar el
		// tamano de la ventana con uno de ellos abierto el casco se quedaba con el de antes (bandas sin filtro a los lados)
		if( (state == Playing || state == Paused) && game != null ) layoutHelmet();

		if( pendingExplorer > 0 && --pendingExplorer == 0 ) buildExplorer();
		else if( state == Loading && explorer != null ) {
			// el mapa se esta preparando (buildExplorer): la barra avanza con los fondos hechos
			if( explorer.prepare() ) openExplorer();
			else setProgress(explorer.progress());
		}
		if( state == Exploring && explorer != null ) {
			// escribiendo en el chat, el mapa sigue sin entrada (ni clics, ni Esc, ni el mando)
			var chatting = chatKeys();
			if( !chatting && !explorer.paused && current == null && pad != null && pad.isPressed(pad.config.start) ) explorer.escape();
			explorer.update(dt, !chatting);
			if( takeoffSave > 0 && (takeoffSave -= dt) <= 0 ) saveGame(false);
			if( foreignStale && explorer != null ) refreshForeign();
		}
		if( invBar != null ) invBar.visible = state == Playing || state == Paused;
		cross.visible = state == Playing && game != null && game.laserActive;
		dot.visible = state == Playing && game != null && !game.piloting && !paletteOpen && signEdit == null && (chest == null || chestDrag) && !cross.visible;
		var fade = (state == Playing || state == Paused) && game != null ? Math.min(0.999, game.enteringShip) : 0.;
		fadeRect.visible = fade > 0;
		fadeRect.alpha = fade;
		var hurt = (state == Playing || state == Paused) && game != null ? game.fadeAlpha() : 0.;
		hurtRect.visible = hurt > 0;
		if( hurtRect.visible ) {
			hurtRect.alpha = Math.min(1, hurt);
			hurtRect.color.setColor(0xFF000000 | game.fadeFX.col);
		}

		if( modal != null && modal.parent != null ) modal.update(dt, pad);
		else {
			modal = null;
			if( current != null && state != Loading && state != Boot && !pausedThisFrame ) current.update(dt, pad);
			pausedThisFrame = false;
		}

		kubNotify.update(dt);
		// ni en los menus ni con un panel abierto (la tienda, los contratos, la propia base de datos)
		kubNotify.visible = state == Playing && !paletteOpen;
		giftNotify.update(dt);
		// jugando o en el mapa, sin menu ni panel encima; arriba a la derecha, debajo de los avisos de la Base de datos ESCorp
		giftNotify.visible = (state == Playing && !paletteOpen) || (state == Exploring && explorer != null && !explorer.paused && current == null);
		giftNotify.top = 12 + (kubNotify.visible ? kubNotify.stackHeight() : 0);
		if( toastTime > 0 ) {
			toastTime -= dt;
			if( toastTime < 0.6 ) toast.alpha = Math.max(0, toastTime / 0.6);
			if( toastTime <= 0 ) toast.visible = false;
			else if( (toastCheck -= dt) <= 0 ) placeToast();
		}
		updateTutorial(dt);

		// nombre del bloque apuntado
		var tn = "";
		if( Settings.targetName && state == Playing && game != null && game.select != null && game.handBlock() == null ) {
			var n = game.select.b.getName();
			if( n != null && n != "-" && n.charAt(0) != "#" ) tn = n;
		}
		targetName.visible = tn != "";
		if( tn != "" && targetName.text != tn ) {
			targetName.text = tn;
			// pequeno, abajo a la derecha (que no tape el centro de la pantalla)
			targetName.x = Std.int(W - 96 - targetName.textWidth);
			targetName.y = H - 72;
		}

		// nieve (bioma de invierno, o sobre una anomalia con efecto snow: snowArea): copos fijos en el mundo
		var snowWorld : World = null;
		if( (state == Playing || state == Paused) && game != null )
			snowWorld = game.world;
		else if( (state == Menu || state == Loading) && bgIndex < bgWorlds.length )
			snowWorld = bgWorlds[bgIndex];
		var winter = snowWorld != null && snowWorld.biomeName == "BIWinterPeaks";
		snow.area = snowWorld == null || winter ? null : snowArea(snowWorld);
		snow.visible = (winter || snow.area != null) && dim.alpha < 0.5;
		// dentro de la nave no nieva (la nave flota sobre el planeta)
		if( snow.visible && (state == Playing || state == Paused) && game != null && game.pz >= World.SHIP_Z - 1 ) snow.visible = false;
		// dentro de un liquido: velo de su color y sin nieve (reporte de Sekhmet: nevaba bajo el agua)
		var lf = (state == Playing || state == Paused) && game != null ? game.liquidFade : null;
		liquidVeil.visible = lf != null;
		if( lf != null ) {
			liquidVeil.color.setColor(0xFF000000 | lf.col);
			liquidVeil.alpha = lf.a;
			snow.visible = false;
		}
		if( snow.visible ) {
			var ww = engine.width, wh = engine.height;
			var scale = Math.min(ww / W, wh / H);
			var visW = ww / scale, visH = wh / scale;
			snow.update(dt, s3d.camera, snowWorld, visW, visH);
		}

		// cuenta atras de la cometa (añadido del port): con el resto del HUD; en rojo el ultimo medio minuto y al acabarse
		var c = game != null && game.hangar == null ? game.info.comet : null;
		cometHud.visible = hud.visible && c != null && (state == Playing || state == Paused);
		if( cometHud.visible ) {
			cometHud.text = Lang.t("comet.timer").split("%t%").join(Comets.clock(c.left));
			cometHud.textColor = c.left <= 30 ? 0xFF4C3C : 0xFFB050;
			cometHud.y = 24 + hudShake;
		}
		modeHud.visible = hud.visible && game != null && game.canSwitchMode() && (state == Playing || state == Paused);
		if( modeHud.visible ) {
			modeHud.text = Lang.t("mode.hud").split("%m%").join(Lang.t(game.creative ? "mode.creative" : "mode.survival"));
			modeHud.textColor = game.creative ? Theme.CYAN : Theme.ACCENT;
			modeHud.y = 50 + hudShake;
		}
		hiddenHud.visible = hud.visible && game != null && game.net != null && mp != null && mp.hidden && (state == Playing || state == Paused);
		if( hiddenHud.visible ) {
			hiddenHud.text = Lang.t("admin.hidden.hud");
			hiddenHud.y = (modeHud.visible ? 76 : 50) + hudShake;
		}
		#if web
		// el navegador no da el raton sin un clic (al entrar en la partida, o al volver con Echap despues de que el navegador lo
		// soltara): un clic en el juego lo captura (hxd.Window, sin que el clic cuente en el juego)
		var noLock = captured && state == Playing && game != null && lockAfterEsc < 0 && js.Browser.document.pointerLockElement == null
			&& !TouchPad.active;
		lockMissing = noLock ? lockMissing + dt : 0;
		lockHint.visible = lockMissing > 0.4;
		if( lockHint.visible ) {
			lockHint.text = Lang.t("web.clicktoplay");
			lockHint.x = Std.int((W - lockHint.textWidth * lockHint.scaleX) * 0.5);
			lockHint.y = Std.int(H * 0.5 + 40);
		}
		#end

		// F2 (Interface.hx del original): en el planeta, la nave, el hangar y la nodriza, tambien con un menu abierto; no en el mapa
		if( game != null && (state == Playing || state == Paused) && Keys.pressed("screenshot") && !choosingKey() ) takeScreen();

		#if web
		TouchPad.update(touchMode(), chatBox != null && chatBox.visible && !chatBox.typing && chatCanOpen());
		#end
		testShot();
	}

	#if web
	/** commandes tactiles (TouchPad, en un movil o una tableta): mirar, la barra de casillas y los campos de texto del juego */
	function initTouch() {
		TouchPad.init();
		TouchPad.pickScroll = touchScroller;
		WebMain.wheelWanted = wheelWanted;
		// un dedo en la pantalla (la palanca, los botones, mirar): el jugador hace algo (ServerIdle); antes que la capa tactil lo pare
		var touched = function( _ ) if( mp != null ) mp.noteInput();
		js.Browser.window.addEventListener("touchstart", touched, { capture : true, passive : true });
		js.Browser.window.addEventListener("touchmove", touched, { capture : true, passive : true });
		TouchPad.onLook = function( dx, dy ) if( game != null && captured && state == Playing ) game.look(dx, dy);
		// un toque en la barra de arriba elige la casilla (con el raton, la rueda y 1-0)
		TouchPad.onTap = function( x, y ) {
			if( game == null || !captured || state != Playing || invBar == null ) return;
			var p = new h2d.col.Point(x, y);
			s2d.camera.screenToCamera(p);
			var i = invBar.slotAt(p.x, p.y);
			if( i >= 0 ) game.inv.select(i);
		};
		// de raton a dedo o al reves con la partida en marcha: la captura se pide o se deja, sin pausa
		TouchPad.onActive = function() if( captured ) captureMouse(true);
		TouchPad.focusedText = function() {
			var f = s2d.getFocus();
			var t = f == null ? null : Std.downcast(f.parent, h2d.TextInput);
			return t == null || !t.canEdit ? null : t.text;
		};
		TouchPad.caretToEnd = function() {
			var f = s2d.getFocus();
			var t = f == null ? null : Std.downcast(f.parent, h2d.TextInput);
			if( t == null || t.cursorIndex == t.text.length ) return;
			t.cursorIndex = t.text.length;
			t.selectionRange = null;
		};
		TouchPad.textAt = function( x, y ) {
			var p = new h2d.col.Point(x, y);
			s2d.camera.screenToCamera(p);
			var i = s2d.getInteractive(p.x, p.y);
			var t = i == null ? null : Std.downcast(i.parent, h2d.TextInput);
			return t == null || !t.canEdit || !t.visible ? null : t.text;
		};
	}

	/**
	 * la rueda es del juego (jugando, o con algo que desplazar) o de la pagina (WebMain.wheel): en el menu principal, un submenu sin
	 * listas largas o la lista de otro tipo de pantalla la deja pasar. Con el raton encima de una zona desplazable, es del juego
	 */
	function wheelWanted() : Bool {
		if( state != Menu ) return true;
		if( modal != null && modal.parent != null ) return modalScroll != null && modalScroll.contentH > modalScroll.h;
		if( current == null || !current.visible || !current.active ) return false;
		function scrolls( b : KubScroll ) return b != null && b.getScene() != null && b.contentH > b.h;
		if( Std.isOfType(current, KeysScreen) || Std.isOfType(current, KubeEditor) ) return true;
		var ls = Std.downcast(current, LoadScreen);
		if( ls != null ) return ls.rows.length > LoadScreen.VISIBLE;
		var ss = Std.downcast(current, ServerListScreen);
		if( ss != null ) return ss.rows.length > ss.VISIBLE;
		var sc = Std.downcast(current, ScrollScreen);
		if( sc != null && scrolls(sc.box) ) return true;
		for( b in [admHistList, admChatList, admCheatList, admStatsList] ) if( scrolls(b) ) return true;
		return scrolls(webNewsList) && webNewsList.mouseIn();
	}

	/**
	 * deslizar con el dedo en un menu (TouchPad.pickScroll): lo desplazable que hay donde empezo el dedo, o null. wx, wy: pixeles de
	 * la ventana; lo que se devuelve recibe dy en pixeles de la ventana (> 0: el dedo baja, el contenido con el)
	 */
	function touchScroller( wx : Float, wy : Float ) : Null<Float -> Void> {
		if( ScrollBar.busy ) return null;
		var p = new h2d.col.Point(wx, wy), q = new h2d.col.Point(wx, wy + 100);
		s2d.camera.screenToCamera(p);
		s2d.camera.screenToCamera(q);
		// pixeles de la escena por pixel de la ventana
		var k = (q.y - p.y) / 100;
		function inBox( b : KubScroll ) : Bool {
			if( b == null || b.getScene() == null || b.contentH <= b.h ) return false;
			var l = b.globalToLocal(new h2d.col.Point(p.x, p.y));
			return l.x >= 0 && l.y >= 0 && l.x < b.w && l.y < b.h;
		}
		function boxScroller( b : KubScroll ) : Float -> Void return function( dy ) b.scrollTo(b.top - dy * k);
		// listas de filas: el dedo recorre una fila entera por cada STEP pixeles
		function rowScroller( step : Float, scroll : Int -> Void ) : Float -> Void {
			var rem = 0.;
			return function( dy ) {
				rem -= dy * k / step;
				var n = Std.int(rem);
				rem -= n;
				if( n != 0 ) scroll(n);
			};
		}
		if( modal != null && modal.parent != null ) return inBox(modalScroll) ? boxScroller(modalScroll) : null;
		if( current != null && current.visible && current.active ) {
			var ks = Std.downcast(current, KeysScreen);
			if( ks != null ) return rowScroller(KeysScreen.STEP, ks.scroll);
			var ls = Std.downcast(current, LoadScreen);
			if( ls != null ) return ls.rows.length > LoadScreen.VISIBLE ? rowScroller(LoadScreen.STEP, ls.scroll) : null;
			var ss = Std.downcast(current, ServerListScreen);
			if( ss != null ) return ss.rows.length > ss.VISIBLE ? rowScroller(ServerListScreen.STEP, ss.scroll) : null;
			var sc = Std.downcast(current, ScrollScreen);
			if( sc != null && inBox(sc.box) ) return boxScroller(sc.box);
			var ke = Std.downcast(current, KubeEditor);
			if( ke != null ) return ke.touchList(p.x, p.y);
			for( b in [admHistList, admChatList, admCheatList, admStatsList, webNewsList] ) if( inBox(b) ) return boxScroller(b);
		}
		if( database != null ) for( b in database.view.zones() ) if( inBox(b) ) return boxScroller(b);
		return null;
	}

	/** lo que ensenan las commandes tactiles: a pie o pilotando con la partida capturada, si no los menus */
	function touchMode() : TouchPad.TouchMode {
		if( state == Boot || state == Loading ) return TouchPad.TouchMode.Hidden;
		if( state == Menu ) return TouchPad.TouchMode.Main;
		if( captured && state == Playing && game != null ) return game.piloting ? TouchPad.TouchMode.Pilot : TouchPad.TouchMode.Play;
		return TouchPad.TouchMode.Menu;
	}
	#end

	/** Configurar las teclas espera una tecla: es para ella, no para el juego */
	function choosingKey() : Bool {
		var k = Std.downcast(current, KeysScreen);
		return k != null && k.capturing;
	}

	// ---------------------------------------------------------------- fondo del menu

	/** Empieza a construir, uno por uno, los planetas que se ven de fondo (cada uno de un bioma distinto). */
	function bgStart() {
		bgDisposeAll();
		bgQueue = BIOMES.copy();
		for( i in 0...bgQueue.length ) {
			var j = Std.random(bgQueue.length);
			var t = bgQueue[i];
			bgQueue[i] = bgQueue[j];
			bgQueue[j] = t;
		}
		if( shotBiome != null ) bgQueue = [shotBiome];
		bgIndex = 0;
		bgTimer = 0;
		bgFade = 0;
		bgCamZ = -1;
		dim.alpha = 0;
	}

	function bgDisposeAll() {
		for( w in bgWorlds ) w.dispose();
		bgWorlds = [];
		if( bgBuilding != null ) bgBuilding.dispose();
		bgBuilding = null;
		bgQueue = [];
		dim.alpha = 0;
	}

	function bgShow( i : Int ) {
		bgIndex = i;
		if( shotPath != null ) Sys.println("fondo del menu: " + bgWorlds[i].biomeName + " (" + bgWorlds.length + " planetas listos)");
		for( k in 0...bgWorlds.length ) bgWorlds[k].root.visible = (k == i);
		bgCamZ = -1;
		bgPhase = Math.random() * 6.28;
		bgComputeAlt(bgWorlds[i]);
	}

	/**
		Altura de la camara a lo largo de la ruta circular, calculada de una vez: maximo del relieve
		(copas incluidas) en una ventana que anticipa los obstaculos, y luego suavizada. Asi la camara
		va siempre por encima de todo, sin subir y bajar al pasar sobre cada arbol.
	**/
	function bgComputeAlt( w : World ) {
		// se prueban varias rutas y se elige la mas baja y llana (menos montanas por encima)
		var s = w.size;
		var cands = [[0.5, 0.5, 0.2], [0.5, 0.5, 0.3], [0.5, 0.5, 0.4], [0.4, 0.4, 0.2], [0.6, 0.4, 0.2], [0.4, 0.6, 0.2], [0.6, 0.6, 0.2], [0.4, 0.4, 0.3], [0.6, 0.4, 0.3], [0.4, 0.6, 0.3], [0.6, 0.6, 0.3]];
		var best : Array<Float> = null;
		var bestScore = 1e18;
		// altura de cada columna, calculada una sola vez: las rutas pasan por las mismas columnas (topCollide ~100 000 veces
		// costaba 100-170 ms en la imagen en que aparece el menu)
		var tops = new haxe.ds.Vector<Int>(s * s);
		for( i in 0...s * s ) tops[i] = -1;
		for( c in cands ) {
			var tab = bgPathAlt(w, s * c[0], s * c[1], s * c[2], tops);
			var total = 0., mx = 0.;
			for( i in 0...tab.length ) {
				total += Math.abs(tab[(i + 1) % tab.length] - tab[i]);
				if( tab[i] > mx ) mx = tab[i];
			}
			var score = 0.5 * mx + 2.5 * total;
			if( score < bestScore ) {
				bestScore = score;
				best = tab;
				bgCx = s * c[0];
				bgCy = s * c[1];
				bgR = s * c[2];
			}
		}
		bgAlt = best;
		if( shotPath != null ) {
			var lo = 1e9, hi = -1e9, maxStep = 0.;
			for( i in 0...bgAlt.length ) {
				if( bgAlt[i] < lo ) lo = bgAlt[i];
				if( bgAlt[i] > hi ) hi = bgAlt[i];
				var d = Math.abs(bgAlt[(i + 1) % bgAlt.length] - bgAlt[i]);
				if( d > maxStep ) maxStep = d;
			}
			var spacing = 2 * Math.PI * bgR / bgAlt.length;
			Sys.println("ruta de camara " + w.biomeName + ": radio " + Std.int(bgR) + ", altura " + Std.int(lo) + "-" + Std.int(hi) + ", pendiente maxima " + (Math.round(maxStep / spacing * 100) / 100));
		}
	}

	/** Tabla de alturas (180 muestras) para una ruta circular. tops: altura de cada columna ya calculada (-1 = aun no) */
	function bgPathAlt( w : World, cx : Float, cy : Float, r : Float, tops : haxe.ds.Vector<Int> ) : Array<Float> {
		var M = 180, s = w.size;
		var raw = new Array<Float>();
		for( i in 0...M ) {
			var a = i / M * Math.PI * 2;
			var x = Std.int(cx + Math.cos(a) * r), y = Std.int(cy + Math.sin(a) * r);
			var top = 0;
			for( dx in -3...4 )
				for( dy in -3...4 ) {
					// la misma columna que lee topCollide (el planeta da la vuelta)
					var col = ((x + dx * 2) % s + s) % s + ((y + dy * 2) % s + s) % s * s;
					var hh = tops[col];
					if( hh < 0 ) hh = tops[col] = w.topCollide(x + dx * 2, y + dy * 2);
					if( hh > top ) top = hh;
				}
			raw.push(top);
		}
		var cur = new Array<Float>();
		for( i in 0...M ) {
			var m = 0.;
			for( k in -24...25 ) {
				var v = raw[(i + k + M * 2) % M];
				if( v > m ) m = v;
			}
			cur.push(m);
		}
		for( pass in 0...3 ) {
			var next = new Array<Float>();
			for( i in 0...M ) {
				var sum = 0.;
				for( k in -12...13 ) sum += cur[(i + k + M * 2) % M];
				next.push(sum / 25);
			}
			cur = next;
		}
		return [for( v in cur ) v + 9];
	}

	function bgUpdate( dt : Float ) {
		// un solo planeta de fondo, pequeno (1 trozo): generar planetas grandes y cambiarlos cada 22 s daba tirones de hasta un
		// segundo en el menu (ERRORES #13). Cada vez que se vuelve al menu sale otro bioma
		if( bgBuilding == null && bgWorlds.length < 1 && bgQueue.length > 0 ) {
			var b = bgQueue.shift();
			// un planeta de paso: con los eventos de hoy (el Sapin de Noel en diciembre)
			bgBuilding = new World(Std.random(100000), b, 1, s3d, atlas, true, null, null, null, null, CalendarEvents.active());
			bgBuilding.root.visible = false;
		}
		if( bgBuilding != null ) {
			bgBuilding.step(state == Boot ? 14 : 6);
			if( bgBuilding.isReady() ) {
				bgWorlds.push(bgBuilding);
				bgBuilding = null;
				if( bgWorlds.length == 1 ) bgShow(0);
			}
		}
		if( bgWorlds.length < 2 ) return;

		// cambio de planeta con fundido a negro
		if( bgFade == 0 ) {
			bgTimer += dt;
			if( bgTimer > 22 ) {
				bgFade = 1;
				bgFadeT = 0;
			}
		} else {
			bgFadeT += dt / 0.8;
			if( bgFade == 1 ) {
				dim.alpha = Math.min(1, bgFadeT);
				if( bgFadeT >= 1 ) {
					bgShow((bgIndex + 1) % bgWorlds.length);
					bgFade = 2;
					bgFadeT = 0;
				}
			} else {
				dim.alpha = Math.max(0, 1 - bgFadeT);
				if( bgFadeT >= 1 ) {
					bgFade = 0;
					bgTimer = 0;
					dim.alpha = 0;
				}
			}
		}
	}

	/** Recorrido lento a baja altura por el terreno, mirando al horizonte, como se ve en el juego. */
	function bgCamera( dt : Float ) {
		if( bgIndex >= bgWorlds.length ) return;
		var w = bgWorlds[bgIndex];
		if( !w.isReady() ) return;
		if( bgAlt.length == 0 ) return;
		// velocidad lenta y constante (unos 2.5 bloques por segundo)
		bgPhase += dt * 0.065;
		var s = w.size;
		var x = bgCx + Math.cos(bgPhase) * bgR, y = bgCy + Math.sin(bgPhase) * bgR;
		// altura interpolada de la tabla precalculada
		var f = bgPhase / (Math.PI * 2);
		f -= Math.floor(f);
		var fi = f * bgAlt.length;
		var i0 = Std.int(fi) % bgAlt.length, i1 = (i0 + 1) % bgAlt.length;
		var t = fi - Std.int(fi);
		bgCamZ = bgAlt[i0] * (1 - t) + bgAlt[i1] * t;
		var yaw = bgPhase + Math.PI * 0.5 + 0.5;
		var pitch = -0.65; // el planeta es redondo: hay que mirar mas abajo para ver el terreno
		var c = s3d.camera;
		c.fovY = 65;
		c.zNear = 0.2;
		c.zFar = 1500;
		c.pos.set(x, y, bgCamZ);
		c.target.set(x + Math.cos(yaw) * Math.cos(pitch), y + Math.sin(yaw) * Math.cos(pitch), bgCamZ + Math.sin(pitch));
		c.up.set(0, 0, 1);
		w.sky.follow(x, y, bgCamZ);
		w.updateWrap(x, y);
		// olas del agua, como en GameView.update (antes solo alli: en el planeta del menu se quedaban quietas)
		if( w.wave != null ) {
			w.wave.time += dt * 0.5;
			w.wave.amp = Settings.waterWaves ? World.WAVE_AMP : 0;
		}
	}

	// ---------------------------------------------------------------- pruebas automaticas

	var shotStage = 0;

	/** Prueba numerica de la fisica: reposo, salto, jetpack, caida libre y caminata (1 fotograma = tmod 1). */
	function physTest() {
		var g = game;
		function run( n : Int, speed : Float, strafe : Float, jet : Bool ) {
			for( i in 0...n ) g.stepPhysics(1.0, speed, strafe, jet);
		}
		function f( v : Float ) return "" + Math.round(v * 1000) / 1000;
		run(80, 0, 0, false);
		var z0 = g.pz;
		Sys.println("reposo: z=" + f(z0) + " gravedad=" + f(g.gravity) + " combustible=" + f(g.jetpack) + " enSuelo=" + g.onGround());

		// salto: una pulsacion de un fotograma
		g.stepPhysics(1.0, 0, 0, true);
		var zmax = g.pz, frames = 1;
		for( i in 0...120 ) {
			g.stepPhysics(1.0, 0, 0, false);
			if( g.pz > zmax ) zmax = g.pz;
			frames++;
			if( g.onGround() ) break;
		}
		Sys.println("salto simple: altura maxima=" + f(zmax - z0) + " bloques, duracion=" + frames + " fotogramas (" + f(frames / 32) + " s). Formula 0.23^2/(2*0.014)=" + f(0.23 * 0.23 / (2 * 0.014)));

		// jetpack: espacio mantenido 90 fotogramas
		run(40, 0, 0, false);
		z0 = g.pz;
		var fuel0 = g.jetpack;
		zmax = z0;
		var fuelEnd = 0., tEmpty = -1;
		for( i in 0...90 ) {
			g.stepPhysics(1.0, 0, 0, true);
			if( g.pz > zmax ) zmax = g.pz;
			if( tEmpty < 0 && g.jetpack <= 0 ) tEmpty = i;
		}
		fuelEnd = g.jetpack;
		Sys.println("jetpack mantenido 90 fotogramas: altura maxima=" + f(zmax - z0) + " combustible " + f(fuel0) + " -> " + f(fuelEnd) + (tEmpty >= 0 ? ", se agota en el fotograma " + tEmpty : ""));
		// caer
		var maxG = 0., n = 0;
		while( !g.onGround() && n < 600 ) {
			g.stepPhysics(1.0, 0, 0, false);
			if( g.gravity > maxG ) maxG = g.gravity;
			n++;
		}
		Sys.println("aterriza tras " + n + " fotogramas, gravedad maxima alcanzada=" + f(maxG));

		// caida libre desde 25 bloques
		run(40, 0, 0, false);
		var zs = g.pz;
		g.pz += 25;
		g.gravity = 0;
		g.standingBlock = null;
		maxG = 0;
		n = 0;
		while( !g.onGround() && n < 600 ) {
			g.stepPhysics(1.0, 0, 0, false);
			if( g.gravity > maxG ) maxG = g.gravity;
			n++;
		}
		Sys.println("caida de 25 bloques: " + n + " fotogramas (" + f(n / 32) + " s), gravedad maxima=" + f(maxG) + " (tope 0.9), aterriza en z=" + f(g.pz) + " (suelo " + f(zs) + ")");

		// caminar: 32 fotogramas = 1 segundo, hacia una direccion libre
		var bestDist = -1., bestMode = "";
		for( mode in ["normal", "despacio"] ) {
			run(30, 0, 0, false);
			var x0 = g.px, y0 = g.py;
			var sp = mode == "normal" ? 0.15 : 0.15 * 0.4;
			run(32, sp, 0, false);
			var d = Math.sqrt((g.px - x0) * (g.px - x0) + (g.py - y0) * (g.py - y0));
			Sys.println("caminar " + mode + " 1 s: recorre " + f(d) + " bloques (esperado " + f(sp * 32) + " si no hay obstaculos)");
		}
		// no atraviesa paredes: empuja 200 fotogramas contra lo que haya delante
		var x1 = g.px, y1 = g.py;
		run(200, 0.15, 0, false);
		var tot = Math.sqrt((g.px - x1) * (g.px - x1) + (g.py - y1) * (g.py - y1));
		Sys.println("200 fotogramas hacia delante: recorre " + f(tot) + " bloques (sin atravesar el terreno: z=" + f(g.pz) + ")");
	}

	function testShot() {
		if( shotPath == null ) return;
		// menus: esperar a que el planeta de fondo este listo y sacar la captura
		if( state == Menu && shotStage == 0 && frames > shotFrames ) {
			if( shotScreen == "game" || shotScreen == "pause" || shotScreen == "phys" || shotScreen == "jet" || shotScreen == "mine" || shotScreen == "place" || shotScreen == "cont" || shotScreen == "palette" ) {
				shotStage = 1;
				if( shotScreen == "cont" ) {
					// carga la partida mas reciente (prueba de guardado)
					shotCont = true;
					shotScreen = "mine";
				}
				var info = shotLoad != null ? SaveData.read(shotLoad) : shotCont ? (SaveData.list().length > 0 ? SaveData.read(SaveData.list()[0].id) : null) : SaveData.create("Prueba", shotSeed, shotBiome != null ? shotBiome : "BIAutumn", shotSize);
				if( info == null ) {
					Sys.println("no se encontro la partida; hay: " + [for( i in SaveData.list() ) i.id].join(", ") + "  carpeta=" + SaveData.dir());
					Sys.exit(1);
				}
				// la partida de prueba nueva es de aventura pero con el inventario inicial del original: los guiones usan sus casillas
				if( shotLoad == null && !shotCont ) {
					info.inv = Inv.defaults();
					if( shotGenVersion != null ) info.genVersion = shotGenVersion;
					if( shotEvents != null ) info.events = shotEvents;
				}
				startGame(info);
				return;
			}
			capture(shotPath);
		}
		if( state == Exploring && explorer != null && shotStage == 1 ) shotStage = 2;
		if( state == Playing && shotStage == 1 ) {
			shotStage = 2;
			if( shotAt != null && shotAt.length >= 3 ) {
				game.px = shotAt[0];
				game.py = shotAt[1];
				game.yaw = shotAt[2];
				if( shotAt.length > 3 ) game.pitch = shotAt[3];
				game.pz = shotAt.length > 4 ? shotAt[4] : game.world.topCollide(Std.int(game.px), Std.int(game.py)) + 0.01;
			}
			if( shotScreen == "phys" ) {
				physTest();
				Sys.exit(0);
			}
			if( shotScreen == "jet" ) {
				game.debugJet = true;
				shotFrames = frames + 45;
				return;
			}
			if( shotScreen == "mine" || shotScreen == "place" ) {
				game.inv.select(shotScreen == "mine" ? 0 : shotSlot);
				game.debugAction = !shotCont && Sys.args().indexOf("--tele") < 0;
				if( Sys.args().indexOf("--tele") >= 0 ) game.debugTele = 1;
				game.debugDeny = Sys.args().indexOf("--deny") >= 0;
				shotFrames = frames + shotN;
				return;
			}
			if( shotScreen == "palette" ) {
				openPalette();
				shotFrames = frames + 8;
				return;
			}
			if( shotScreen == "pause" ) {
				pause();
				shotFrames = frames + 6;
			} else
				shotFrames = frames + 6;
		}
		if( dev != null && shotStage == 2 && ((game != null && (state == Playing || state == Loading || (state == Paused && dev.inPause))) || (state == Exploring && explorer != null) || (state == Menu && dev.inMenu)) ) {
			if( dev.tick(this, game) ) {
				// fin del guion (quit o la ultima orden): la partida multijugador se cierra como al salir (quit)
				closeMulti();
				Sys.exit(0);
			}
			return;
		}
		if( shotStage == 2 && frames > shotFrames && (state == Playing || state == Paused) ) {
			if( Sys.args().indexOf("--listnear") >= 0 ) {
				// solo pruebas: bloques no cubicos a menos de 10 bloques del jugador
				var w = game.world;
				var out = [];
				for( dz in -6...7 )
					for( dy in -10...11 )
						for( dx in -10...11 ) {
							var b = w.block(Std.int(game.px) + dx, Std.int(game.py) + dy, Std.int(game.pz) + dz);
							if( b != null && b.type != BTFull && b.type != BTTransp && b.type != BTWater && b.type != BTModel2Side )
								out.push(b.k + "/" + b.type + "@" + dx + "," + dy + "," + dz);
						}
				Sys.println("cerca: " + out.join("  "));
				var zs = [for( c in game.ship.crafts ) "x=" + (c.x + w.shipDX) + ".." + (c.x + c.w - 1 + w.shipDX) + " y=" + (c.y + w.shipDY) + ".." + (c.y + c.h - 1 + w.shipDY) + " z=" + (c.z + World.SHIP_Z) + " alto=" + c.zSize];
				Sys.println("zonas de sintetizador: " + zs.join("  |  "));
			}
			if( shotScreen == "mine" || shotScreen == "place" ) {
				if( Sys.args().indexOf("--save") >= 0 ) saveGame(false);
				if( Sys.args().indexOf("--click") >= 0 ) Sys.println(game.debugPick());
				var n = 0;
				var cells = [];
				for( k in game.world.editMap.keys() ) {
					n++;
					var col = k >> 7;
					cells.push((col % game.world.size) + "," + Std.int(col / game.world.size) + "," + (k & 127));
				}
				if( cells.length > 0 ) Sys.println("celdas: " + cells.join("  "));
				var items = [for( s in game.inv.inv.t ) s == null ? "-" : Block.all[s.k].k + "x" + s.n];
				Sys.println("ediciones: " + n + "  inventario: " + items.join(" ") + "  select: " + (game.select == null ? "ninguno" : game.select.b.k + " poder=" + game.select.power));
			}
			capture(shotPath);
		}
	}

	public function capture( path : String, exit = true ) {
		// los iconos de la Base de datos ESCorp que aun se estan haciendo salen ya en la captura
		IconMesh.Icons.flush();
		var w = engine.width, h = engine.height;
		var tex = new h3d.mat.Texture(w, h, [Target]);
		tex.depthBuffer = new h3d.mat.Texture(w, h, [Target], Depth24Stencil8);
		engine.pushTarget(tex);
		engine.clear(0xFF05070D, 1, 0);
		s3d.render(engine);
		s2d.render(engine);
		engine.popTarget();
		sys.io.File.saveBytes(path, tex.capturePixels().toPNG());
		Sys.println("captura guardada: " + path);
		tex.depthBuffer.dispose();
		tex.dispose();
		if( exit ) Sys.exit(0);
	}

	/** Pruebas (orden `cover`): dibuja sobre magenta solo lo que este abierto (tienda, cofre, paleta, mapa de estrellas o menu;
	    el casco y el HUD se ocultan un momento) y mira si queda magenta en algun punto de los cuatro bordes de la ventana. Se
	    usa un color y no el alfa porque el mapa de estrellas suma sus capas (blend Add): su alfa es 1 aunque deje ver el fondo. */
	public function devCover( ?name : String ) : String {
		var top : h2d.Object = shop != null ? shop : contracts != null ? contracts : database != null ? database : invScreen != null ? invScreen : storage != null ? storage : chest != null ? chest : signEdit != null ? signEdit : palette != null ? palette : explorer != null ? explorer : current != null ? ui : null;
		if( top == null ) return "nada abierto";
		IconMesh.Icons.flush();
		var hidden = [];
		for( o in s2d )
			if( o != top && o.visible ) {
				o.visible = false;
				hidden.push(o);
			}
		var w = engine.width, h = engine.height;
		var tex = new h3d.mat.Texture(w, h, [Target]);
		engine.pushTarget(tex);
		engine.clear(0xFFFF00FF, 1, 0);
		s2d.render(engine);
		engine.popTarget();
		for( o in hidden ) o.visible = true;
		var px = tex.capturePixels();
		tex.dispose();
		if( name != null ) sys.io.File.saveBytes(Dev.shotPath("cover_" + name), px.toPNG());
		inline function magenta( x : Int, y : Int ) {
			var c = px.getPixel(x, y);
			return ((c >> 16) & 0xFF) >= 200 && ((c >> 8) & 0xFF) <= 80 && (c & 0xFF) >= 200;
		}
		var open = [];
		for( i in 1...6 ) {
			var fx = Std.int(w * i / 6), fy = Std.int(h * i / 6);
			if( magenta(1, fy) && open.indexOf("izquierda") < 0 ) open.push("izquierda");
			if( magenta(w - 2, fy) && open.indexOf("derecha") < 0 ) open.push("derecha");
			if( magenta(fx, 1) && open.indexOf("arriba") < 0 ) open.push("arriba");
			if( magenta(fx, h - 2) && open.indexOf("abajo") < 0 ) open.push("abajo");
		}
		return w + "x" + h + " " + (open.length == 0 ? "OK" : "SIN TAPAR: " + open.join(", "));
	}

	static function main() {
		#if web
		// navegador: WebMain ya ha cargado los recursos y los datos; la ventana es el canvas #webgl de la pagina
		new GalaxyApp();
		return;
		#end
		#if hldx
		// DirectX compila los shaders la primera vez que se usan (segundos con la pantalla congelada): se guardan
		// compilados junto a las partidas y las siguientes veces se leen del disco
		try {
			var cache = new h3d.impl.ShaderCache(Settings.dir() + "/shaders_dx.cache");
			cache.load();
			h3d.impl.Driver.setShaderCache(cache);
		} catch( e : Dynamic ) {}
		#end
		// en pruebas (--shot/--script) el error va a stderr y se cierra, sin ventana encima del escritorio
		#if !web
		if( Lambda.exists(Sys.args(), a -> StringTools.startsWith(a, "--shot=") || StringTools.startsWith(a, "--script=")) )
			hxd.System.reportError = function(e:Dynamic) {
				// un haxe.Exception lleva su pila (exceptionStack ya esta vacia aqui)
				var stack = Std.isOfType(e, haxe.Exception) ? (e : haxe.Exception).stack : haxe.CallStack.exceptionStack();
				Sys.stderr().writeString(Std.string(e) + "\n" + haxe.CallStack.toString(stack) + "\n");
				Sys.exit(1);
			};
		#if hlsdl
		// rueda del raton: SDL3 la da en decimales y hlsdl la pasa a entero (sdl.c: wheelDelta = e.wheel.y), asi que un trackpad,
		// un Magic Mouse o una rueda sin muescas (Mac sobre todo, tambien los touchpads de Windows y las ruedas de alta resolucion)
		// llegaban como pasos de 0 y no movian nada. Con el modo entero de la rueda (bit 2) SDL suma los decimales y da un paso
		// entero cada vez que llegan a 1; una rueda de muescas sigue dando 1 por muesca. Sin efecto con una SDL que no lo conoce
		sdl.Sdl.setHint("SDL_MOUSE_INTEGER_MODE", "2");
		#end
		// cambio del port: Heaps abre la ventana en 800x600 y sin titulo antes de init, que despues la pasaba a W x H: al arrancar
		// se veia un momento una ventana casi cuadrada que crecia de golpe. Se crea ya con su tamano y su titulo
		hxd.System.createWindow = function() {
			var w = new hxd.Window(TITLE, W, H);
			// en pruebas (--script/--shot) la ventana se aparta fuera de la pantalla: devrun la pide minimizada, pero SDL la
			// muestra igual en el centro del escritorio mientras se usa el PC. Se sigue dibujando (las capturas salen bien)
			if( TEST_RUN ) @:privateAccess w.window.setPosition(-10000, -10000);
			return w;
		};
		new GalaxyApp();
		#end
	}
}
