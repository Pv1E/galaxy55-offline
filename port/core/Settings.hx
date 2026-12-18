/** Ajustes del jugador, guardados en %APPDATA%\Galaxy55\settings.json */
class Settings {

	public static var lang = "es";
	public static var mouseSens = 1.0;
	public static var fov = 70;
	public static var volume = 80;
	public static var fullscreen = false;
	public static var invertY = false;
	/** true: A/D y flechas izquierda/derecha giran al personaje (como el original); false: se desplaza de lado */
	public static var turnKeys = false;
	/** la rueda del raton da la vuelta a la barra de inventario (tras el ultimo bloque, el excavador, y al reves); false: se para en
	    los extremos, como el original. Los ajustes de antes no lo tienen: activada */
	public static var wheelWrap = true;
	/**
	 * ayuda de controles en pantalla (arriba a la izquierda). Desactivada por defecto: tres lineas de teclas encima del juego todo
	 * el rato. Se guarda como helpText: los ajustes de antes guardaban siempre showHelp, true por defecto aunque nadie lo hubiera
	 * elegido, y se ignora (la ayuda se apaga una vez para todos; quien la vuelva a activar la conserva)
	 */
	public static var showHelp = false;
	/** sombra del bloque de la mano en la celda donde se pondra */
	public static var placePreview = true;
	/** marco de seleccion: el bloque apuntado (mano vacia) o la celda donde se pondra el de la mano */
	public static var selectBox = true;
	/** olas del agua (animWater del original, que las quitaba sin aceleracion grafica): se aplica al momento */
	public static var waterWaves = true;
	/** nombre del bloque apuntado, pequeno en una esquina */
	public static var targetName = true;
	/**
	 * Opciones > Chat (anadido del port): las lineas del chat multijugador que se ven, solo para este jugador (ChatBox: se
	 * esconden, el servidor las manda igual). Su propia muerte, la de los demas, las llegadas y salidas de la partida y las del
	 * planeta donde esta
	 */
	public static var chatMyDeath = true;
	public static var chatDeaths = true;
	public static var chatJoins = true;
	public static var chatPlanet = true;
	/** sincronizacion vertical (sin ella los FPS solo los limita maxFps) */
	public static var vsync = true;
	/** limite de fotogramas por segundo (0 = sin limite) */
	public static var maxFps = 0;
	public static var FPS_STEPS = [0, 30, 60, 120, 144, 240];
	/**
	 * lo que se toma de settings.json: lo que dejan elegir Opciones (sensibilidad 0,2 a 3, volumen 0 a 100, un limite de FPS_STEPS)
	 * y un campo de vision de 30 a 120. Antes se tomaba cualquier numero: un settings.json roto o editado a mano dejaba la camara
	 * del reves, el raton sin control o el sonido a mil veces su volumen
	 */
	public static inline var FOV_MIN = 30;
	public static inline var FOV_MAX = 120;
	public static inline var SENS_MIN = 0.2;
	public static inline var SENS_MAX = 3.0;
	/** pseudo del multijugador (anadido del port): por defecto "User" y 6 cifras al azar, se cambia en Multijugador > Opciones */
	public static var pseudo : String = null;
	/** puerto con el que se hospedo la ultima vez (Crear una partida, Pausa > Opciones del multijugador): el de la proxima */
	public static var hostPort = 55055;
	/**
	 * el ultimo /clear del chat del multijugador (segundos desde 1970, hora del servidor: Clock.now): lo de antes ya no vuelve
	 * con los mensajes de antes al entrar (MultiSession, SChatReplay)
	 */
	public static var chatCleared = 0.;
	/** primera vez que se abre el juego (no habia settings.json): se pregunta el idioma */
	public static var firstRun = false;
	/** la invitacion del Discord del editor de kubes ya se ha visto (GalaxyApp.askKubeInvite): solo sale la primera vez */
	public static var kubeInvited = false;
	/** los consejos para mandar un kube a la galeria ya se han visto (KubeGalleryWindow, version web): solo salen solos la primera vez */
	public static var kubeGuided = false;

	/** teclas cambiadas (Keys, en el juego): las pone GalaxyApp antes de load; el servidor no tiene teclas */
	public static var keysLoad : Dynamic -> Void;
	public static var keysSave : Void -> Dynamic;
	/**
	 * el idioma de la primera vez (sin settings.json), hasta que el jugador elija uno: lo pone GalaxyApp antes de load (el de la
	 * pagina en el navegador, el del sistema en el PC). Sin el, o si devuelve null, el espanol de siempre. La primera pantalla
	 * (Generando el planeta...) sale antes de la eleccion: salia en espanol para todos
	 */
	public static var firstLang : Void -> Null<String>;

	/**
	 * los ajustes tal como estan en settings.json (leidos o escritos por ultima vez), con el formato de save: save no vuelve a
	 * escribir el archivo si nada ha cambiado. Antes, entrar en Opciones y salir sin tocar nada lo escribia cada vez (en el
	 * navegador, cada vez subia a la cuenta con el aviso "sauvegarde..."). null: sin archivo o sin leer
	 */
	static var stored : String = null;

	public static function dir() : String {
		var base = Sys.getEnv("GALAXY55_DATA");
		if( base == null || base == "" ) base = Sys.getEnv("APPDATA");
		if( base == null || base == "" ) base = Sys.getEnv("HOME");
		if( base == null || base == "" ) base = ".";
		var d = base + "/Galaxy55";
		if( !sys.FileSystem.exists(d) ) sys.FileSystem.createDirectory(d);
		return d;
	}

	public static function load() {
		// o lo que dejo un guardado cortado (AtomicFile)
		var path = AtomicFile.found(dir() + "/settings.json");
		if( path == null ) {
			firstRun = true;
			var l = firstLang != null ? firstLang() : null;
			if( l != null && Lang.CODES.indexOf(l) >= 0 ) {
				lang = l;
				Lang.setCode(lang);
			}
			return;
		}
		try {
			var o : Dynamic = haxe.Json.parse(sys.io.File.getContent(path));
			if( o.lang != null ) lang = o.lang;
			var sens = number(o.mouseSens, SENS_MIN, SENS_MAX), f = number(o.fov, FOV_MIN, FOV_MAX), vol = number(o.volume, 0, 100);
			if( sens != null ) mouseSens = sens;
			if( f != null ) fov = Std.int(f);
			if( vol != null ) volume = Std.int(vol);
			if( o.fullscreen != null ) fullscreen = o.fullscreen;
			if( o.invertY != null ) invertY = o.invertY;
			if( o.turnKeys != null ) turnKeys = o.turnKeys;
			if( o.wheelWrap != null ) wheelWrap = o.wheelWrap;
			if( o.helpText != null ) showHelp = o.helpText;
			if( o.placePreview != null ) placePreview = o.placePreview;
			if( o.selectBox != null ) selectBox = o.selectBox;
			if( o.waterWaves != null ) waterWaves = o.waterWaves;
			if( o.targetName != null ) targetName = o.targetName;
			if( o.chatMyDeath != null ) chatMyDeath = o.chatMyDeath;
			if( o.chatDeaths != null ) chatDeaths = o.chatDeaths;
			if( o.chatJoins != null ) chatJoins = o.chatJoins;
			if( o.chatPlanet != null ) chatPlanet = o.chatPlanet;
			if( o.vsync != null ) vsync = o.vsync;
			// uno de los de Opciones; otro, sin limite
			if( o.maxFps != null ) maxFps = Std.isOfType(o.maxFps, Int) && FPS_STEPS.indexOf(o.maxFps) >= 0 ? o.maxFps : 0;
			if( Std.isOfType(o.pseudo, String) && o.pseudo != "" ) pseudo = o.pseudo;
			if( Std.isOfType(o.hostPort, Int) && o.hostPort > 0 && o.hostPort < 65536 ) hostPort = o.hostPort;
			if( (Std.isOfType(o.chatCleared, Float) || Std.isOfType(o.chatCleared, Int)) && Math.isFinite(o.chatCleared) ) chatCleared = o.chatCleared;
			if( o.kubeInvited == true ) kubeInvited = true;
			if( o.kubeGuided == true ) kubeGuided = true;
			// teclas cambiadas en Opciones > Controles (Keys): solo las que no son las de por defecto
			if( keysLoad != null ) keysLoad(o.keys);
			// lo que se ha leido, como lo escribiria save (un archivo de una version anterior no se reescribe hasta un cambio)
			stored = json();
		} catch( e : Dynamic ) {}
		Lang.setCode(lang);
	}

	/** un numero de settings.json llevado a min..max; null si no es un numero (se queda el de antes) */
	static function number( v : Dynamic, min : Float, max : Float ) : Null<Float> {
		if( !Std.isOfType(v, Float) && !Std.isOfType(v, Int) ) return null;
		var f : Float = v;
		if( !Math.isFinite(f) ) return null;
		return f < min ? min : f > max ? max : f;
	}

	/** el pseudo del multijugador; la primera vez se elige "User" y 6 cifras al azar y se guarda */
	public static function myPseudo() : String {
		if( pseudo == null || pseudo == "" ) {
			pseudo = "User" + StringTools.lpad(Std.string(Std.random(1000000)), "0", 6);
			save();
		}
		return pseudo;
	}

	static function json() : String {
		var o = { lang : lang, mouseSens : mouseSens, fov : fov, volume : volume, fullscreen : fullscreen, invertY : invertY, turnKeys : turnKeys, wheelWrap : wheelWrap, helpText : showHelp, placePreview : placePreview, selectBox : selectBox, waterWaves : waterWaves, targetName : targetName, vsync : vsync, maxFps : maxFps, pseudo : pseudo, hostPort : hostPort, kubeInvited : kubeInvited, kubeGuided : kubeGuided, chatMyDeath : chatMyDeath, chatDeaths : chatDeaths, chatJoins : chatJoins, chatPlanet : chatPlanet, chatCleared : chatCleared, keys : keysSave != null ? keysSave() : null };
		return haxe.Json.stringify(o, null, "  ");
	}

	/** escribe settings.json (sin perderlo si se corta a mitad, AtomicFile), solo si algo ha cambiado desde que se leyo o se escribio */
	public static function save() {
		var s = json();
		if( s == stored ) return;
		try {
			AtomicFile.writeText(dir() + "/settings.json", s);
			stored = s;
		} catch( e : Dynamic ) {}
	}
}
