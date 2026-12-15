import Ui;
import Msg;

/**
 * Chat del multijugador (anadido del port): los ultimos mensajes abajo a la izquierda, con su hora y el pseudo de cada uno en
 * el color de su papel (el tuyo en verde), cada uno sobre una franja oscura (se lee sobre el cielo o la nieve), que se apagan
 * solos, y con T o Intro una linea para escribir, en un planeta y en el espacio (el mapa de estrellas). Escribiendo se ve mas
 * historial, que sube con la rueda o con RePag/AvPag. Se escribe al canal del mundo o al del planeta (Tab mientras se escribe
 * cambia de uno a otro); "/m pseudo texto" es un mensaje privado, "/r texto" contesta al ultimo que te ha escrito en privado y
 * "/clear" vacia el chat (solo para ti, y lo de antes ya no vuelve al entrar) y "/help" lista todo esto (solo para ti; otra orden
 * con "/" tampoco se manda). Los administradores tienen ademas "/join pseudo" (ir junto a ese jugador: GalaxyApp.joinCommand) y
 * "/seed" (como generar otra vez el planeta donde estan, en una prueba: GalaxyApp.seedCommand); /help solo se las lista a ellos,
 * y a los demas les contestan que no pueden. Las flechas arriba y abajo recuperan lo ya mandado. Las llegadas y salidas de los
 * demas (de la partida y del planeta donde estas, si el servidor las deja: ChatRules), tu propia entrada en la partida, las
 * muertes y las anomalias muy raras descubiertas (RareFind, en dorado) tambien salen aqui; las opciones de Opciones > Chat esconden las
 * llegadas, las salidas y las muertes (ChatKind, Settings), solo aqui. Al entrar llegan los mensajes de antes (SChatReplay), cada
 * uno en su sitio por la hora. Mientras se escribe el juego sigue pero sin controles (GalaxyApp). Todo lo que se manda lo apunta el
 * servidor (chat.log). En el espacio, el canal del planeta es el de los que estan en el espacio (GameServer.talk: a los que estan
 * donde tu) y se llama Espacio (inSpace).
 */
class ChatBox extends h2d.Object {

	/** sin escribir: las ultimas, que se apagan */
	static inline var LINES = 7;
	/** las que se guardan para el historial (las mas viejas se quitan) */
	static inline var KEEP = 100;
	/** lo ya mandado que se recupera con la flecha arriba */
	static inline var SENT = 30;
	/** lo que sube o baja cada paso de la rueda */
	static inline var WHEEL = 3;
	static inline var LIFE = 14.;
	/** segundos sin tocarlo y el historial releido se cierra */
	static inline var BROWSE_IDLE = 12.;
	static inline var X = 20;
	static inline var BOTTOM = 600;
	/** escribiendo, el historial llega hasta aqui */
	static inline var TOP = 200;
	static inline var WIDTH = 760;
	static inline var SCALE = 1.6;
	static inline var HINT_SCALE = 1.2;
	/**
	 * colores de los pseudos, en el chat y en la lista de jugadores (los mismos que la pantalla de administracion): el tuyo en
	 * verde; los demas, por su papel: administrador (el propietario) naranja, moderador (gestionnaire) amarillo, miembro blanco
	 */
	public static inline var COL_ME = 0x6EE07A;
	public static inline var COL_ADMIN = 0xFF9A1F;
	public static inline var COL_MODERATOR = 0xFFD84A;
	public static inline var COL_MEMBER = 0xFFFFFF;
	/** el texto de los privados (el naranja es el de los administradores) */
	public static inline var COL_PRIVATE = 0xE88CF0;
	/** el de los anuncios de una anomalia muy rara descubierta (RareFind) */
	public static inline var COL_FIND = 0xFFBE2E;
	/**
	 * las lineas del juego (entradas, salidas, bienvenida, ayuda) y la hora: mas claras que Theme.DIM, que sobre la franja oscura
	 * (BACK) y un fondo claro detras (cielo, nieve) ya no se leia
	 */
	static inline var COL_SYSTEM = 0xC3CDE6;
	static inline var COL_TIME = 0xA3AFCB;
	/**
	 * la franja negra detras de cada linea (sin escribir, se apaga con ella) y del historial al escribir: el chat se lee sobre lo
	 * que haya detras; antes, sin escribir, no habia fondo y el texto claro desaparecia sobre el cielo o la nieve
	 */
	static inline var BACK = 0.7;
	static inline var BACK_INPUT = 0.8;

	public var mp(default, null) : MultiSession;
	/** las lineas, por su hora (at, ms: los mensajes de antes, SChatReplay, van en su sitio) */
	var lines : Array<{ t : h2d.HtmlText, age : Float, kind : ChatKind, at : Float }> = [];
	/** las opciones de Opciones > Chat con las que se colocaron las lineas (optionMask): si cambian, se vuelven a colocar */
	var filterSeen = -1;
	var input : h2d.TextInput;
	var chanText : h2d.Text;
	/** la ayuda en la linea vacia */
	var hint : h2d.Text;
	var bg : h2d.Graphics;
	/** lineas subidas en el historial (0: las ultimas); more: quedan mas arriba; shown: las que se ven */
	var scroll = 0;
	var more = false;
	var shown = 0;
	/** lo ya mandado (flechas): histPos, por donde se va (-1: lo que se estaba escribiendo, draft) */
	var sent : Array<String> = [];
	var histPos = -1;
	var draft = "";
	/** el ultimo que te ha escrito en privado (/r) */
	var replyTo : String;
	/** privados mandados que esperan su eco del servidor, para poner a quien iban: el eco (STalk) solo dice quien lo manda */
	var pending : Array<{ to : String, id : Int, msg : String }> = [];
	public var typing(default, null) = false;
	/**
	 * releyendo el historial sin escribir (Re Pag, ver update): lo que se escribe no se abre, el juego sigue y la rueda recorre el
	 * historial; Av Pag hasta abajo, o unos segundos sin tocarlo, lo cierra. canBrowse: GalaxyApp, en cada imagen
	 */
	public var browsing(default, null) = false;
	public var canBrowse = false;
	var browseIdle = 0.;
	var bar : ScrollBar;
	public var chan(default, null) : ChatChan = CWorld;
	/** fotograma en que se dejo de escribir (el Intro o el Esc no deben servir tambien al juego) */
	public var stoppedFrame(default, null) = -1;
	/**
	 * en el espacio (GalaxyApp, en cada imagen): el canal del planeta llega a los que estan en el espacio, y la linea de escribir,
	 * su ayuda y los mensajes de ese canal que llegan entonces dicen Espacio en vez de Planeta
	 */
	public var inSpace(default, set) = false;
	/** /join pseudo y /seed de un administrador (GalaxyApp): lo que hacen y lo que contestan (local) */
	public var onJoin : String -> Void;
	public var onSeed : Void -> Void;

	public function new( parent : h2d.Object, mp : MultiSession ) {
		super(parent);
		this.mp = mp;
		bg = new h2d.Graphics(this);
		// el historial: de TOP a BOTTOM, a la derecha de las lineas; mueve el chat por lineas (la posicion es la linea de arriba)
		bar = new ScrollBar(this, BOTTOM - TOP + 8);
		bar.setPosition(X + WIDTH + 44, TOP - 6);
		bar.onScroll = function( p ) {
			var vis = visibleLines().length;
			scroll = Std.int(Math.max(0, Math.min(vis - 1, vis - shown - Math.round(p))));
			layout();
		};
		chanText = Theme.text(this, "", SCALE, Theme.ACCENT, X, BOTTOM + 8);
		hint = Theme.text(this, Lang.t("mp.chat.help"), HINT_SCALE, Theme.DIM, 0, BOTTOM + 8 + Std.int(Theme.font.lineHeight * (SCALE - HINT_SCALE) * 0.5));
		input = new h2d.TextInput(Theme.font, this);
		input.setScale(SCALE);
		input.textColor = Theme.TEXT;
		input.y = BOTTOM + 8;
		input.inputWidth = Std.int(700 / SCALE);
		Theme.joinMarks(input);
		// por caracteres, como los cuenta el servidor, y sin medio emoji (SafeText): un texto pegado no se corta en mitad de un par; con
		// las letras y sus acentos por separado, junto (Accents.compose)
		input.onChange = function() {
			var t = SafeText.cut(Accents.compose(input.text), Msg.CHAT_MAX);
			if( t != input.text ) input.text = t;
		};
		input.onKeyDown = function( e : hxd.Event ) {
			switch( e.keyCode ) {
			case hxd.Key.ENTER, hxd.Key.NUMPAD_ENTER:
				send();
				close();
			case hxd.Key.ESCAPE:
				close();
			case hxd.Key.TAB:
				chan = chan == CWorld ? CPlanet : CWorld;
				drawInput();
			case hxd.Key.UP:
				recall(1);
			case hxd.Key.DOWN:
				recall(-1);
			case hxd.Key.PGUP:
				scrollBy(shown > 1 ? shown - 1 : 1);
			case hxd.Key.PGDOWN:
				scrollBy(shown > 1 ? 1 - shown : -1);
			default:
			}
		};
		close();
	}

	function set_inSpace( v : Bool ) {
		if( v == inSpace ) return v;
		inSpace = v;
		hint.text = Lang.t(v ? "mp.chat.help.space" : "mp.chat.help");
		if( typing ) drawInput();
		return v;
	}

	/** el nombre del canal del planeta: Espacio en el espacio */
	function planetName() : String return Lang.t(inSpace ? "mp.place.space" : "mp.chat.planet");

	/** el color del pseudo de un jugador: el tuyo o el de su papel */
	public static function roleColor( role : Int, me : Bool ) : Int {
		return me ? COL_ME : role == (Owner : Int) ? COL_ADMIN : role == (Manager : Int) ? COL_MODERATOR : COL_MEMBER;
	}

	/** el de uno que habla o al que se escribe, por su sesion (MultiSession.players); uno que ya no esta, de miembro */
	function playerColor( id : Int ) : Int {
		var p = mp.players.get(id);
		return id == mp.myId ? COL_ME : p == null ? COL_MEMBER : roleColor(p.role, false);
	}

	/**
	 * un trozo de la linea en un color (HtmlText: el texto de los jugadores, escapado: una baliza o una entidad sale tal cual, nunca
	 * cambia el color ni la linea), con lo que la fuente puede pintar (Theme.shown: un emoji, un "?")
	 */
	static function span( col : Int, s : String ) : String {
		return s == "" ? "" : "<font color=\"#" + StringTools.hex(col, 6) + "\">" + StringTools.htmlEscape(Theme.shown(s)) + "</font>";
	}

	/** la hora (hh:mm, la del PC) de un mensaje */
	static function clock( at : Float ) : String {
		var d = Date.fromTime(at);
		return StringTools.lpad("" + d.getHours(), "0", 2) + ":" + StringTools.lpad("" + d.getMinutes(), "0", 2);
	}

	/**
	 * un mensaje de la partida (MultiSession.chat): de alguien (el texto del color de su canal), de la consola del servidor
	 * (from -1), uno de antes (MultiSession.REPLAY, con el papel de cada uno) o, en CServer, una llegada o una salida de otro, la
	 * bienvenida de un jugador nuevo o una anomalia muy rara que alguien acaba de descubrir
	 */
	public function addTalk( c : { from : Int, name : String, chan : Int, msg : String, at : Float, ?role : Int, ?to : String, ?toRole : Int } ) {
		var time = span(COL_TIME, clock(c.at)) + " ";
		if( c.chan == CServer && c.msg == Msg.TALK_WELCOME ) {
			// la bienvenida de un jugador nuevo (GameServer.welcome), con las conexiones: tambien la tuya, con tu pseudo en verde
			var p = Lang.t("mp.welcome").split("%n%");
			addLine(time + span(COL_SYSTEM, p[0]) + span(playerColor(c.from), c.name) + span(COL_SYSTEM, p.length > 1 ? p[1] : ""), KJoin, c.at);
			return;
		}
		var find = c.chan == CServer ? RareFind.parse(c.msg) : null;
		if( find != null ) {
			// una anomalia muy rara en la que nadie habia entrado (GameServer.rareFind), en dorado: tambien la tuya, con tu pseudo en verde
			var p = Lang.t(RareFind.key(find.id, find.line)).split("%n%");
			addLine(time + span(COL_FIND, p[0]) + span(playerColor(c.from), c.name) + span(COL_FIND, p.length > 1 ? p[1] : ""), KTalk, c.at);
			return;
		}
		if( c.chan == CServer ) {
			// las de la partida (MultiSession) y las del planeta donde estas (ServerWorlds.planetTalk, con la etiqueta [Planete] del
			// canal del planeta), con el pseudo en el color de su papel (role: el que tenia, en la de salida ya no esta); de ti mismo,
			// solo tu entrada (MultiSession, al entrar)
			var kind = c.msg == "join" || c.msg == "leave" ? KJoin : c.msg == Msg.TALK_ARRIVE || c.msg == Msg.TALK_DEPART ? KPlanet : KTalk;
			if( kind == KTalk || (c.name == mp.myName && c.msg != "join") ) return;
			var p = Lang.t("mp." + c.msg).split("%n%");
			var tag = kind == KPlanet ? span(Theme.CYAN, "[" + Lang.t("mp.chat.planet") + "] ") : "";
			var who = span(c.role != null ? roleColor(c.role, c.from == mp.myId) : playerColor(c.from), c.name);
			addLine(time + tag + span(COL_SYSTEM, p[0]) + who + span(COL_SYSTEM, p.length > 1 ? p[1] : ""), kind, c.at);
			return;
		}
		var col = c.chan == CPrivate ? COL_PRIVATE : c.chan == CPlanet ? Theme.CYAN : Theme.TEXT;
		var tag = c.chan == CPlanet ? "[" + planetName() + "] " : c.chan == CPrivate ? "[" + Lang.t("mp.chat.private") + "] " : "";
		var old = c.from == MultiSession.REPLAY && c.role != null;
		var who = span(old ? roleColor(c.role, c.name == mp.myName) : c.from < 0 ? Theme.ACCENT : playerColor(c.from), c.name);
		if( old && c.chan == CPrivate && c.name == mp.myName ) {
			// uno de antes mandado por ti: "a pseudo"
			var p = Lang.t("mp.chat.to").split("%n%");
			var toRole : Int = c.toRole == null ? (Player : Int) : c.toRole;
			who = span(col, p[0]) + span(roleColor(toRole, false), c.to == null ? "" : c.to) + span(col, p.length > 1 ? p[1] : "");
		} else if( c.chan == CPrivate && c.from == mp.myId ) {
			// el eco de uno mandado: "a pseudo"; los de antes que no han vuelto (el servidor no los ha mandado) se olvidan
			for( i in 0...pending.length )
				if( pending[i].msg == c.msg ) {
					var to = pending[i].to, p = Lang.t("mp.chat.to").split("%n%");
					who = span(col, p[0]) + span(playerColor(pending[i].id), to) + span(col, p.length > 1 ? p[1] : "");
					pending.splice(0, i + 1);
					break;
				}
		} else if( c.chan == CPrivate )
			replyTo = c.name;
		// una palabra mas ancha que el chat se corta (si no, la linea se salia de la pantalla)
		addLine(time + span(col, tag) + who + span(col, " : " + Theme.breakLong(Theme.shown(c.msg), WIDTH / SCALE)), KTalk, c.at);
	}

	/** /clear: el chat vacio, solo aqui; lo de antes tampoco vuelve al entrar otra vez (Settings.chatCleared) */
	public function clearLines() {
		for( l in lines ) l.t.remove();
		lines = [];
		scroll = 0;
		layout();
	}

	/** un aviso del servidor que tambien sale en el chat (la muerte de alguien: DeathCause, kind KMyDeath o KDeath), con la hora y en su color */
	public function notice( text : String, col : Int, kind : ChatKind ) {
		addLine(span(COL_TIME, clock(Date.now().getTime())) + " " + span(col, text), kind);
	}

	/** una linea solo para ti (pseudo que no esta, nadie a quien contestar) */
	function info( text : String ) {
		addLine(span(COL_SYSTEM, text));
	}

	/**
	 * una linea solo para ti de fuera del chat: lo que contesta una orden (/seed, y el servidor a /join: SNotice "cmd.*"), con la
	 * hora; col: su color (el de las lineas del juego por defecto)
	 */
	public function local( text : String, ?col : Int ) {
		addLine(span(COL_TIME, clock(Date.now().getTime())) + " " + span(col == null ? COL_SYSTEM : col, text));
	}

	/** las ordenes de los administradores (/join, /seed): /help solo se las lista a ellos */
	function isAdmin() : Bool return mp.role == Owner;

	/** una linea (de que es: kind) a la hora at (ms; por defecto ahora): al final, o en su sitio si es de antes */
	function addLine( html : String, kind = KTalk, ?at : Float ) {
		var t = new h2d.HtmlText(Theme.font, this);
		t.condenseWhite = false;
		t.setScale(SCALE);
		t.maxWidth = WIDTH / SCALE;
		t.dropShadow = { dx : 1, dy : 1, color : 0, alpha : 0.9 };
		try t.text = html catch( e : Dynamic ) {
			t.remove();
			return;
		}
		t.x = X;
		if( at == null ) at = Date.now().getTime();
		var i = lines.length;
		while( i > 0 && lines[i - 1].at > at ) i--;
		lines.insert(i, { t : t, age : 0., kind : kind, at : at });
		while( lines.length > KEEP ) lines.shift().t.remove();
		// subido en el historial, lo que se esta leyendo no se mueve
		if( scroll > 0 && kind.shown() ) scroll++;
		layout();
	}

	/** las opciones de Opciones > Chat, en un numero (filterSeen) */
	static function optionMask() : Int {
		return (Settings.chatMyDeath ? 1 : 0) | (Settings.chatDeaths ? 2 : 0) | (Settings.chatJoins ? 4 : 0) | (Settings.chatPlanet ? 8 : 0);
	}

	/** las lineas que dejan ver las opciones de Opciones > Chat, de la mas vieja a la mas nueva (las otras siguen guardadas) */
	public function visibleLines() : Array<h2d.HtmlText> {
		return [for( l in lines ) if( l.kind.shown() ) l.t];
	}

	/** coloca las lineas de abajo arriba: sin escribir, las ultimas; escribiendo, desde donde se ha subido hasta TOP */
	function layout() {
		filterSeen = optionMask();
		for( l in lines ) l.t.visible = false;
		var vis = visibleLines();
		if( scroll > vis.length - 1 ) scroll = vis.length > 0 ? vis.length - 1 : 0;
		var hist = typing || browsing;
		var y = BOTTOM, i = vis.length - 1 - (hist ? scroll : 0);
		shown = 0;
		while( i >= 0 && (hist || shown < LINES) ) {
			var t = vis[i];
			var h = Std.int(t.textHeight * t.scaleY) + 2;
			if( hist && shown > 0 && y - h < TOP ) break;
			y -= h;
			t.y = y;
			t.visible = true;
			shown++;
			i--;
		}
		more = i >= 0;
		bg.clear();
		if( !hist ) {
			bar.set(0, 0, 0);
			drawBands();
			return;
		}
		// escribiendo o releyendo: un fondo detras del historial y su barra; escribiendo, tambien el de la linea de escribir
		if( shown > 0 ) Theme.rect(bg, X - 6, y - 6, WIDTH + 60, BOTTOM - y + 8, 0x000000, BACK);
		if( typing ) Theme.rect(bg, X - 6, BOTTOM + 4, WIDTH + 60, Std.int(Theme.font.lineHeight * SCALE) + 8, 0x000000, BACK_INPUT);
		bar.set(vis.length, shown, vis.length - shown - scroll);
	}

	/**
	 * sin escribir: una franja negra detras de cada linea que se ve, del ancho de su texto y que se apaga con ella (update la
	 * vuelve a pintar en cada fotograma); seguidas, las franjas se tocan
	 */
	function drawBands() {
		bg.clear();
		for( l in lines ) {
			var t = l.t;
			if( !t.visible || t.alpha <= 0 ) continue;
			bg.beginFill(0x000000, BACK * t.alpha);
			bg.drawRect(X - 6, t.y - 1, t.textWidth * t.scaleX + 12, t.textHeight * t.scaleY + 2);
			bg.endFill();
		}
	}

	/** sube (n > 0) o baja (n < 0) en el historial, escribiendo o releyendo */
	function scrollBy( n : Int ) {
		if( !typing && !browsing ) return;
		browseIdle = 0;
		while( n > 0 && more ) {
			scroll++;
			n--;
			layout();
		}
		while( n < 0 && scroll > 0 ) {
			scroll--;
			n++;
		}
		layout();
	}

	/** la rueda del raton mientras se escribe o se relee (GalaxyApp.onWindowEvent): hacia arriba, lo mas viejo; Mayus, x4. Cada paso
	    son WHEEL lineas (las del chat son pequenas: con una sola, un historial de KEEP lineas costaria mucho) */
	public function wheel( delta : Float ) {
		if( delta == 0 ) return;
		scrollBy((delta > 0 ? -WHEEL : WHEEL) * ScrollBar.wheelMul());
	}

	function stopBrowse() {
		if( !browsing ) return;
		browsing = false;
		scroll = 0;
		layout();
	}

	public function open() {
		if( typing ) return;
		typing = true;
		browsing = false;
		input.text = "";
		input.visible = true;
		chanText.visible = true;
		scroll = 0;
		histPos = -1;
		drawInput();
		input.focus();
	}

	public function close() {
		if( typing ) stoppedFrame = hxd.Timer.frameCount;
		typing = false;
		browsing = false;
		input.visible = false;
		chanText.visible = false;
		hint.visible = false;
		scroll = 0;
		layout();
		if( input.hasFocus() ) input.blur();
	}

	function drawInput() {
		chanText.text = "[" + (chan == CWorld ? Lang.t("mp.chat.world") : planetName()) + "]";
		input.x = X + chanText.textWidth * chanText.scaleX + 10;
		hint.x = input.x + 2;
		layout();
	}

	/** flecha arriba (dir 1) y abajo (-1): lo ya mandado, del ultimo al primero, y de vuelta a lo que se estaba escribiendo */
	function recall( dir : Int ) {
		if( sent.length == 0 || (histPos < 0 && dir < 0) ) return;
		if( histPos < 0 ) draft = input.text;
		histPos += dir;
		if( histPos >= sent.length ) histPos = sent.length - 1;
		var s = histPos < 0 ? draft : sent[sent.length - 1 - histPos];
		input.text = s;
		input.cursorIndex = s.length;
		input.selectionRange = null;
	}

	function send() {
		submit(input.text);
	}

	/** lo escrito en la linea (Intro), o lo que manda un guion de pruebas (Dev "mp chat") */
	public function submit( text : String ) {
		var s = StringTools.trim(text);
		if( s == "" || !mp.isPlaying() ) return;
		if( sent.length == 0 || sent[sent.length - 1] != s ) sent.push(s);
		if( sent.length > SENT ) sent.shift();
		if( s.charAt(0) != "/" ) {
			mp.say(s, chan);
			return;
		}
		// una orden: la palabra con "/" y lo que sigue; ninguna se manda tal cual (una mal escrita no sale en el chat de todos)
		var sp = s.indexOf(" ");
		var cmd = (sp < 0 ? s : s.substr(0, sp)).toLowerCase();
		var arg = sp < 0 ? "" : StringTools.trim(s.substr(sp + 1));
		switch( cmd ) {
		case "/m":
			// "/m pseudo texto": privado; sin texto, como se usa
			var i = arg.indexOf(" ");
			if( i > 0 ) whisper(arg.substr(0, i), StringTools.trim(arg.substr(i + 1)));
			else info(Lang.t("mp.chat.help.m"));
		case "/r":
			// "/r texto": al ultimo que te ha escrito en privado
			if( replyTo == null ) info(Lang.t("mp.chat.noreply"));
			else if( arg == "" ) info(Lang.t("mp.chat.help.r"));
			else whisper(replyTo, arg);
		case "/join":
			// "/join pseudo": ir junto a ese jugador (el servidor tambien mira que seas administrador)
			if( !isAdmin() ) info(Lang.t("cmd.adminonly"));
			else if( arg == "" ) info(Lang.t("mp.chat.help.join"));
			else if( onJoin != null ) onJoin(arg);
		case "/seed":
			if( !isAdmin() ) info(Lang.t("cmd.adminonly"));
			else if( onSeed != null ) onSeed();
		case "/help", "/aide", "/ayuda", "/?":
			help();
		case "/clear":
			clearLines();
			Settings.chatCleared = Clock.now();
			Settings.save();
		default:
			info(Lang.t("mp.chat.unknown"));
		}
	}

	/** /help: las ordenes y teclas del chat, solo para ti; cada una con lo que hace en gris */
	function help() {
		addLine(span(Theme.TEXT, Lang.t("mp.chat.help.title")));
		// las ordenes de los administradores, con las demas ordenes (antes de las teclas)
		var keys = ["tab", "m", "r", "clear"].concat(isAdmin() ? ["join", "seed"] : []).concat(["up", "wheel", "help"]);
		for( k in keys ) {
			var l = Lang.t("mp.chat.help." + (k == "tab" && inSpace ? "tab.space" : k)), i = l.indexOf(":");
			// "/m pseudo texto : ..." en frances, "/m pseudo texto: ..." en los demas: lo de antes de los dos puntos, en claro
			if( i > 0 && l.charAt(i - 1) == " " ) i--;
			addLine(i < 0 ? span(COL_SYSTEM, "  " + l) : span(Theme.TEXT, "  " + l.substr(0, i)) + span(COL_SYSTEM, l.substr(i)));
		}
	}

	function whisper( name : String, text : String ) {
		if( text == "" ) return;
		var to : NetPlayer = null;
		for( p in mp.players ) if( p.name.toLowerCase() == name.toLowerCase() ) to = p;
		if( to == null ) {
			info(Lang.t("mp.chat.nobody"));
			return;
		}
		// el eco del servidor trae el texto limpio (GameServer.clean)
		pending.push({ to : to.name, id : to.id, msg : SafeText.clean(text, Msg.CHAT_MAX) });
		if( pending.length > 8 ) pending.shift();
		mp.say(text, CPrivate, to.id);
	}

	public function update( dt : Float ) {
		// cambiadas en Opciones > Chat (con el juego en pausa): las escondidas se van y las que vuelven a salir, en su sitio
		if( filterSeen != optionMask() ) layout();
		for( l in lines ) {
			l.age += dt;
			// escribiendo se ven todas; si no, se apagan
			l.t.alpha = typing || browsing ? 1 : l.age < LIFE - 2 ? 1 : Math.max(0, (LIFE - l.age) / 2);
		}
		if( !typing ) {
			// Re Pag: releer el historial sin abrir la linea de escribir; Av Pag lo baja y, abajo del todo, lo cierra
			var K = hxd.Key;
			if( browsing && (!canBrowse || (browseIdle += dt) > BROWSE_IDLE) ) stopBrowse();
			else if( canBrowse && K.isPressed(K.PGUP) ) {
				if( !browsing ) {
					browsing = true;
					scroll = 0;
					layout();
				}
				scrollBy(shown > 1 ? shown - 1 : 1);
			} else if( browsing && K.isPressed(K.PGDOWN) ) {
				if( scroll == 0 ) stopBrowse();
				else scrollBy(shown > 1 ? 1 - shown : -1);
			}
		}
		if( !typing && !browsing ) drawBands();
		hint.visible = typing && input.text == "";
		if( typing && !input.hasFocus() ) input.focus();
	}
}

/**
 * De que es una linea del chat: las muertes, las llegadas y salidas de la partida con la bienvenida de los nuevos (KJoin) y las
 * del planeta (KPlanet) se pueden esconder en Opciones > Chat (Settings); lo demas sale siempre
 */
enum abstract ChatKind(Int) {
	var KTalk = 0;
	var KMyDeath = 1;
	var KDeath = 2;
	var KJoin = 3;
	var KPlanet = 4;

	public function shown() : Bool {
		return switch( abstract ) {
			case KMyDeath: Settings.chatMyDeath;
			case KDeath: Settings.chatDeaths;
			case KJoin: Settings.chatJoins;
			case KPlanet: Settings.chatPlanet;
			default: true;
		};
	}
}

/**
 * Lista de jugadores (anadido del port): con Tab mantenido. Pseudo (el tuyo en verde, los demas del color de su papel, como en
 * el chat: ChatBox.roleColor), papel (administrador, moderador) y donde esta (NetPlayer.place, del servidor): "Espacio",
 * "Hangar", "Robot comerciante" (la nave nodriza) o el tipo del planeta, nunca de quien es.
 */
class PlayerList extends h2d.Object {

	static inline var WID = 760;
	/** la lista nunca baja de aqui: con mas jugadores se desplaza (rueda con Tab mantenido) */
	static inline var BOTTOM_MARGIN = 40;
	var box : KubScroll;

	/** mas jugadores de los que caben: la rueda (GalaxyApp.onWindowEvent) recorre la lista en vez de cambiar de casilla */
	public function canScroll() : Bool return visible && box != null && box.contentH > box.h;

	public function scroll( delta : Float ) {
		if( box != null ) box.scroll(delta);
	}

	public function new( parent : h2d.Object ) {
		super(parent);
		visible = false;
	}

	/** lo que se ve de NetPlayer.place (GameServer.placeFor): "" espacio, "H" hangar, "M" nodriza o el bioma del planeta */
	public static function placeName( place : String ) : String {
		var i = place.indexOf("|");
		var at = i < 0 ? place : place.substr(0, i);
		return at == "" ? Lang.t("mp.place.space")
			: at == ClientPlace.code(WHangar) ? Lang.t("mp.place.hangar")
			: at == ClientPlace.code(WMother) ? Lang.t("mp.place.mother")
			: ExpData.ExpOffline.biomeName(at);
	}

	/** el planeta de tu galaxia donde esta (el numero tras "|", que solo llega en los tuyos), o -1 */
	public static function placePid( place : String ) : Int {
		var i = place.indexOf("|");
		var pid = i < 0 ? null : Std.parseInt(place.substr(i + 1));
		return pid == null ? -1 : pid;
	}

	public function refresh( players : Iterable<NetPlayer>, myId : Int ) {
		// se vuelve a hacer cada segundo: la posicion del desplazamiento se guarda
		var keep = box != null ? box.top : 0.;
		removeChildren();
		box = null;
		var l = [for( p in players ) p];
		l.sort(function(a, b) return a.role != b.role ? b.role - a.role : Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
		var rowH = 34, h = 70 + l.length * rowH;
		var x = (Theme.W - WID) >> 1, y = Std.int(Math.max(40, (Theme.H - h) * 0.4));
		// tope de alto: los ultimos jugadores salian de la ventana (de 18 en adelante)
		var maxH = Theme.H - y - BOTTOM_MARGIN;
		if( h > maxH ) {
			y = BOTTOM_MARGIN;
			h = Theme.H - 2 * BOTTOM_MARGIN;
		}
		var bg = new h2d.Graphics(this);
		Theme.rect(bg, x, y, WID, h, Theme.PANEL, 0.92);
		Theme.rect(bg, x, y, WID, 4, Theme.ACCENT);
		Theme.text(this, Lang.t("mp.players").split("%n%").join("" + l.length), 2.0, Theme.TEXT, x + 20, y + 14);
		var yy = 0;
		box = new KubScroll(this, WID, h - 70);
		box.setPosition(x, y + 56);
		box.step = rowH;
		var content = box.content;
		for( p in l ) {
			var me = p.id == myId;
			// el tuyo en verde, los demas del color de su papel (como en el chat)
			Theme.text(content, p.name, 1.7, ChatBox.roleColor(p.role, me), 20, yy);
			var role = p.role == (Owner : Int) ? Lang.t("mp.role.owner") : p.role == (Manager : Int) ? Lang.t("mp.role.manager") : "";
			if( role != "" ) Theme.text(content, role, 1.5, Theme.CYAN, 300, yy + 3);
			var t = Theme.text(content, placeName(p.place), 1.5, Theme.DIM, 0, yy + 3);
			t.x = WID - 20 - t.textWidth * t.scaleX;
			yy += rowH;
		}
		box.contentH = yy;
		box.done();
		box.scrollTo(keep);
	}
}
