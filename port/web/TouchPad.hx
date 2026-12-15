import js.Browser.document;
import js.Browser.window;
import js.html.Element;
import js.html.InputElement;
import js.html.PointerEvent;
import hxd.Key as K;

/** lo que ensena TouchPad segun donde esta el jugador (GalaxyApp.touchMode) */
enum abstract TouchMode(Int) {
	/** arrancando o cargando: nada */
	var Hidden = 0;
	/** el menu principal: sus pantallas ya tienen Volver; queda la pantalla completa */
	var Main = 1;
	/** pausa, paneles, mapa, chat...: los toques van al juego (sus botones) y queda Volver (Echap) */
	var Menu = 2;
	/** a pie: palanca, mirar, accion, salto, inventario, pausa */
	var Play = 3;
	/** pilotando la nave: palanca, mirar y salir */
	var Pilot = 4;
}

/**
 * Commandes tactiles del juego web (anadido del port, solo en el build web): en un movil o una tableta no hay raton que capturar
 * ni teclado. Una capa HTML (#touch) encima del canvas, dentro del marco del juego (#game, tambien en pantalla completa):
 * - a pie: la palanca a la izquierda (avanzar, retroceder, de lado), el resto de la pantalla para mirar (como el raton capturado)
 *   y un toque corto en la barra de arriba elige la casilla; botones de accion (creuser ou poser, mantenido), salto (el jetpack),
 *   tirar, inventario, chat (en linea) y pausa;
 * - pilotando: la palanca, mirar y salir de la nave;
 * - en los menus la capa deja pasar los toques al juego (sus botones son los del raton) y queda Volver (Echap);
 * - un campo de texto del juego abre el teclado del movil (un input escondido, cuyo texto se pasa al juego).
 * Los botones pulsan las acciones de Keys (Keys.touchPress: valen aunque se cambien las teclas); Echap, T (el chat), Intro y
 * Retroceso llegan al juego como teclas de verdad (hxd.Window.event). Nada se bloquea: sin pantalla tactil la capa no sale, y un
 * dedo que toca la pagina la saca (un raton la quita). Ver WebPage.toggleFullscreen para la pantalla completa en un movil.
 */
class TouchPad {

	/** se juega con el dedo: pantalla tactil sin raton al arrancar, o el ultimo toque de la pagina fue de un dedo o un lapiz */
	public static var active(default, null) = false;
	/** mirar: dx y dy como un movimiento del raton capturado (GameView.look) */
	public static var onLook : Float -> Float -> Void;
	/** un toque corto en la vista: x e y en pixeles de la ventana de Heaps (la barra de casillas) */
	public static var onTap : Float -> Float -> Void;
	/** active ha cambiado */
	public static var onActive : Void -> Void;
	/** el texto del campo de texto del juego que tiene el foco; null si no lo hay */
	public static var focusedText : Void -> Null<String>;
	/** el texto del campo de texto del juego en x, y (pixeles de la ventana de Heaps); null si no lo hay */
	public static var textAt : Float -> Float -> Null<String>;
	/** con el teclado del movil abierto: el cursor del campo del juego al final, donde escribe el input escondido */
	public static var caretToEnd : Void -> Void;

	/**
	 * en los menus, un dedo que se desliza sobre una lista la desplaza (con inercia): dado el punto donde empezo (pixeles de la ventana
	 * de Heaps) devuelve lo que desplaza, que recibe cada movimiento del dedo (dy en pixeles de la ventana, > 0 = hacia abajo), o null
	 * si ahi no hay nada que desplazar (el dedo sigue siendo del juego: un toque, un boton)
	 */
	public static var pickScroll : Float -> Float -> Null<Float -> Void>;
	/** el deslizamiento en curso (y la inercia que le sigue) */
	static var drag : { id : Int, x0 : Float, y0 : Float, ly : Float, lt : Float, v : Float, on : Bool, scroll : Null<Float -> Void> } = null;
	static var fling = 0.;
	static var flingScroll : Null<Float -> Void>;
	static var flingStamp = 0.;
	/** inercia: velocidad (px/s) bajo la que se para, y lo que queda de ella tras un segundo */
	static inline var FLING_MIN = 60.;
	static inline var FLING_KEEP = 0.03;
	/** un movil o una tableta dibuja como mucho 1.5 pixeles por pixel CSS (los de 3 pintaban 4 veces mas que en un PC) */
	static inline var MAX_PIXEL_RATIO = 1.5;
	/** mirar: un deslizamiento de todo el ancho del marco gira unos 290 grados (con la sensibilidad del raton a 1) */
	static inline var LOOK = 1300.;
	/** la palanca: radio (en --u, una centesima del lado corto del marco) y lo que hay que inclinarla para que cuente */
	static inline var STICK_R = 11.;
	static inline var DEAD = 0.25;
	/** seno de 22.5 grados: ocho direcciones, cada una de 45 */
	static inline var DIAG = 0.38;
	/** un toque, no un deslizamiento: menos de 12 px y de 0.3 s */
	static inline var TAP_MOVE = 12.;
	static inline var TAP_TIME = 0.3;

	static var game : Element;
	static var canvas : Element;
	static var root : Element;
	static var stickZone : Element;
	static var stickBase : Element;
	static var stickKnob : Element;
	static var lookZone : Element;
	static var hint : Element;
	static var fullBtn : Element;
	static var kbdBtn : Element;
	static var chatBtn : Element;
	static var field : InputElement;
	/** botones con lo que hace falta para ensenarlos */
	static var shown : Array<{ el : Element, show : Void -> Bool }> = [];
	/** lo que se suelta al cambiar de modo o quitar la capa (un dedo que se queda en un boton que desaparece) */
	static var cancels : Array<Void -> Void> = [];
	/** sueltas que esperan a que el juego haya visto la pulsacion (una imagen): true cuando ya estan hechas */
	static var pending : Array<Void -> Bool> = [];
	/** imagen (hxd.Key.getFrame) en que se pulso cada tecla de verdad (keyDown) */
	static var keyFrames = new Map<Int, Int>();

	static var mode = Hidden;
	/** el chat se puede abrir (en linea, a pie en un planeta o en el mapa de estrellas): su boton */
	static var chat = false;
	static var hasText = false;
	static var full = false;
	static var portrait = false;
	static var lastKey = "";
	static var unit = 4.;
	/** el texto que el juego tiene del input escondido (sync) */
	static var mirror : Array<Int> = [];
	/** las direcciones de la palanca que estan pulsadas */
	static var dirs = new Map<String, Bool>();

	public static function init() {
		game = document.getElementById("game");
		canvas = document.getElementById("webgl");
		if( game == null || canvas == null ) return;
		active = window.matchMedia("(pointer: coarse)").matches && !window.matchMedia("(any-pointer: fine)").matches;
		if( window.matchMedia("(any-pointer: coarse)").matches ) {
			var win = hxd.Window.getInstance();
			win.maxPixelRatio = Math.min(window.devicePixelRatio, MAX_PIXEL_RATIO);
			@:privateAccess win.checkResize();
		}
		// el ultimo toque de la pagina dice si se juega con el dedo o con el raton (una tableta con raton, un PC tactil)
		window.addEventListener("pointerdown", function( e : PointerEvent ) {
			var touch = e.pointerType == "touch" || e.pointerType == "pen";
			if( e.pointerType == "" || touch == active ) return;
			active = touch;
			if( !active ) releaseAll();
			lastKey = "";
			if( onActive != null ) onActive();
		}, true);
		build();
		// deslizar listas en los menus: antes que followFinger (si el dedo desliza algo, Heaps ya no lo ve)
		game.addEventListener("touchstart", dragStart, { capture : true, passive : true });
		game.addEventListener("touchmove", dragMove, { capture : true, passive : false });
		game.addEventListener("touchend", dragEnd, { capture : true, passive : false });
		game.addEventListener("touchcancel", dragEnd, { capture : true, passive : false });
		// los menus se tocan en el canvas: Heaps no mueve su raton con los dedos (s2d.mouseX, que leen el mapa de la galaxia o la
		// cantina) ni pasa por encima antes de pulsar. Antes que Heaps (#game, en captura): el raton va al dedo y se mueve alli
		game.addEventListener("touchstart", followFinger, { capture : true, passive : true });
		game.addEventListener("touchmove", followFinger, { capture : true, passive : true });
		// un toque en un campo de texto del juego abre el teclado del movil: tiene que ser aqui, durante el toque (iPhone)
		game.addEventListener("touchend", function( e : js.html.TouchEvent ) {
			if( !active || e.target != canvas || textAt == null || e.changedTouches.length == 0 ) return;
			var t = e.changedTouches.item(0);
			var s = textAt(winX(t.clientX), winY(t.clientY));
			if( s != null ) openKeyboard(s);
		}, { capture : true, passive : true });
	}

	/** cada imagen, al final de GalaxyApp.update: lo que se ensena segun m (canChat: el boton del chat) */
	public static function update( m : TouchMode, canChat : Bool ) {
		if( pending.length > 0 ) pending = [for( p in pending ) if( !p() ) p];
		if( root == null ) return;
		inertia();
		var text = focusedText != null ? focusedText() : null;
		// el juego ya no escribe (chat enviado, ventana cerrada): el teclado del movil se cierra
		if( text == null && keyboardOpen() ) field.blur();
		if( text != null && keyboardOpen() && caretToEnd != null ) caretToEnd();
		if( !active ) m = Hidden;
		var u = Math.max(2.4, Math.min(game.clientWidth, game.clientHeight) / 100);
		var f = WebPage.isFullscreen(), p = window.innerHeight > window.innerWidth * 1.1;
		var key = (cast m : Int) + "," + canChat + "," + (text != null) + "," + keyboardOpen() + "," + f + "," + p + "," + u;
		if( key == lastKey ) return;
		lastKey = key;
		if( m != mode ) {
			releaseAll();
			mode = m;
		}
		chat = canChat;
		hasText = text != null;
		portrait = p;
		if( f != full ) {
			full = f;
			fullBtn.innerHTML = full ? ICON_UNFULL : ICON_FULL;
		}
		if( u != unit ) {
			unit = u;
			root.style.setProperty("--u", u + "px");
		}
		root.style.display = mode == Hidden ? "none" : "block";
		var moving = mode == Play || mode == Pilot;
		lookZone.style.display = moving ? "block" : "none";
		stickZone.style.display = moving ? "block" : "none";
		for( b in shown ) b.el.style.display = b.show() ? "" : "none";
		hint.textContent = Lang.t("web.touch.rotate");
		hint.style.display = portrait && mode != Hidden ? "block" : "none";
	}

	// ---------------------------------------------------------------- la capa

	static function build() {
		root = document.createDivElement();
		root.id = "touch";
		root.style.display = "none";
		root.innerHTML = '<div class="tp-look"></div>'
			+ '<div class="tp-stick"><div class="tp-base"><div class="tp-knob"></div></div></div>'
			+ '<div class="tp-row tp-left"></div><div class="tp-row tp-right"></div>'
			+ '<div class="tp-hint"></div>'
			+ '<input class="tp-field" type="text" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false" enterkeyhint="done">';
		game.appendChild(root);
		lookZone = root.querySelector(".tp-look");
		stickZone = root.querySelector(".tp-stick");
		stickBase = root.querySelector(".tp-base");
		stickKnob = root.querySelector(".tp-knob");
		hint = root.querySelector(".tp-hint");
		field = cast root.querySelector(".tp-field");
		var left = root.querySelector(".tp-left"), right = root.querySelector(".tp-right");
		// el menu contextual de una pulsacion larga y la seleccion de texto, nunca
		root.addEventListener("contextmenu", function( e : js.html.Event ) e.preventDefault());

		var playing = function() return mode == Play;
		var moving = function() return mode == Play || mode == Pilot;
		var menu = function() return mode == Menu;

		// a pie: accion (creuser ou poser; mantenido, como el clic) y salto; pilotando, salir de la nave en su sitio
		var act = button(root, "tp-big tp-act", ICON_ACTION, playing);
		hold(act, function() Keys.touchPress("action"), function() releaseAction("action"), lookMove);
		hold(button(root, "tp-big tp-jump", ICON_JUMP, playing), function() Keys.touchPress("jump"), function() releaseAction("jump"));
		hold(button(root, "tp-big tp-jump", ICON_LEAVE, function() return mode == Pilot), function() Keys.touchPress("leave"), function() releaseAction("leave"));
		hold(button(root, "tp-small tp-drop", ICON_DROP, playing), function() Keys.touchPress("drop"), function() releaseAction("drop"));
		// arriba a la derecha: inventario, chat, pausa y pantalla completa
		hold(button(right, "tp-small", ICON_INV, playing), function() Keys.touchPress("palette"), function() releaseAction("palette"));
		// a pie y en el mapa (Menu), si el chat se puede abrir; pilotando no
		chatBtn = button(right, "tp-small", ICON_CHAT, function() return (mode == Play || mode == Menu) && chat);
		chatBtn.addEventListener("pointerdown", function( e : PointerEvent ) e.preventDefault());
		// al soltar: T abre el chat y el teclado se abre ya, durante el toque (el iPhone no lo abre despues); el texto viene del input
		chatBtn.addEventListener("click", function( _ ) {
			keyTap(K.T);
			openKeyboard("");
		});
		hold(button(right, "tp-small", ICON_PAUSE, moving), function() keyDown(K.ESCAPE), function() keyUp(K.ESCAPE));
		fullBtn = button(right, "tp-small", ICON_FULL, function() return mode != Play && mode != Pilot || !full);
		fullBtn.addEventListener("click", function( _ ) WebPage.toggleFullscreen());
		// arriba a la izquierda, en los menus: Volver (Echap) y el teclado del movil si el juego espera texto y esta cerrado
		hold(button(left, "tp-small", ICON_BACK, menu), function() {
			if( keyboardOpen() ) field.blur();
			keyDown(K.ESCAPE);
		}, function() keyUp(K.ESCAPE));
		kbdBtn = button(left, "tp-small", ICON_KBD, function() return hasText && !keyboardOpen());
		kbdBtn.addEventListener("click", function( _ ) {
			var s = focusedText != null ? focusedText() : null;
			if( s != null ) openKeyboard(s);
		});

		initStick();
		initLook();
		initField();
	}

	static function button( parent : Element, cls : String, icon : String, show : Void -> Bool ) : Element {
		var b = document.createButtonElement();
		b.type = "button";
		b.className = "tp-btn " + cls;
		b.tabIndex = -1;
		b.innerHTML = icon;
		parent.appendChild(b);
		shown.push({ el : b, show : show });
		return b;
	}

	/** un boton que se mantiene: down al tocarlo, up al soltarlo (o al irse el dedo); move, el dedo que se desliza encima */
	static function hold( el : Element, down : Void -> Void, up : Void -> Void, ?move : Float -> Float -> Void ) {
		var id = -1, lx = 0., ly = 0.;
		function end() {
			if( id < 0 ) return;
			id = -1;
			el.classList.remove("held");
			up();
		}
		el.addEventListener("pointerdown", function( e : PointerEvent ) {
			e.preventDefault();
			if( id >= 0 ) return;
			id = e.pointerId;
			lx = e.clientX;
			ly = e.clientY;
			try el.setPointerCapture(id) catch( _ : Dynamic ) {}
			el.classList.add("held");
			down();
		});
		for( ev in ["pointerup", "pointercancel", "lostpointercapture"] )
			el.addEventListener(ev, function( e : PointerEvent ) if( e.pointerId == id ) end());
		if( move != null )
			el.addEventListener("pointermove", function( e : PointerEvent ) {
				if( e.pointerId != id ) return;
				move(e.clientX - lx, e.clientY - ly);
				lx = e.clientX;
				ly = e.clientY;
			});
		cancels.push(end);
	}

	static function releaseAll() {
		for( c in cancels ) c();
	}

	// ---------------------------------------------------------------- la palanca y mirar

	static function initStick() {
		var id = -1, ox = 0., oy = 0.;
		function place( x : Float, y : Float, kx : Float, ky : Float ) {
			stickBase.style.left = x + "px";
			stickBase.style.top = y + "px";
			stickKnob.style.transform = "translate(" + kx + "px," + ky + "px)";
		}
		function rest() {
			stickBase.removeAttribute("style");
			stickKnob.removeAttribute("style");
			stickBase.classList.remove("held");
			for( d in ["forward", "back", "left", "right"] ) setDir(d, false);
		}
		function end() {
			if( id < 0 ) return;
			id = -1;
			rest();
		}
		stickZone.addEventListener("pointerdown", function( e : PointerEvent ) {
			e.preventDefault();
			if( id >= 0 ) return;
			id = e.pointerId;
			try stickZone.setPointerCapture(id) catch( _ : Dynamic ) {}
			// la palanca sale donde se pone el pulgar, entera dentro de su zona
			var r = stickZone.getBoundingClientRect(), rad = STICK_R * unit;
			ox = Math.max(r.left + rad, Math.min(r.right - rad, e.clientX));
			oy = Math.max(r.top + rad, Math.min(r.bottom - rad, e.clientY));
			stickBase.classList.add("held");
			place(ox - r.left, oy - r.top, 0, 0);
			stickMove(e.clientX - ox, e.clientY - oy, r.left, r.top, ox, oy, place);
		});
		stickZone.addEventListener("pointermove", function( e : PointerEvent ) {
			if( e.pointerId != id ) return;
			var r = stickZone.getBoundingClientRect();
			stickMove(e.clientX - ox, e.clientY - oy, r.left, r.top, ox, oy, place);
		});
		for( ev in ["pointerup", "pointercancel", "lostpointercapture"] )
			stickZone.addEventListener(ev, function( e : PointerEvent ) if( e.pointerId == id ) end());
		cancels.push(end);
	}

	static function stickMove( dx : Float, dy : Float, left : Float, top : Float, ox : Float, oy : Float, place : Float -> Float -> Float -> Float -> Void ) {
		var rad = STICK_R * unit, len = Math.sqrt(dx * dx + dy * dy);
		var kx = dx, ky = dy;
		if( len > rad ) {
			kx = dx * rad / len;
			ky = dy * rad / len;
		}
		place(ox - left, oy - top, kx, ky);
		var on = len > rad * DEAD;
		var nx = on ? dx / len : 0., ny = on ? dy / len : 0.;
		setDir("forward", on && ny < -DIAG);
		setDir("back", on && ny > DIAG);
		setDir("left", on && nx < -DIAG);
		setDir("right", on && nx > DIAG);
	}

	static function setDir( id : String, on : Bool ) {
		if( dirs.get(id) == on ) return;
		dirs.set(id, on);
		if( on ) Keys.touchPress(id) else releaseAction(id);
	}

	static function initLook() {
		var id = -1, lx = 0., ly = 0., sx = 0., sy = 0., t0 = 0., moved = false;
		lookZone.addEventListener("pointerdown", function( e : PointerEvent ) {
			e.preventDefault();
			if( id >= 0 ) return;
			id = e.pointerId;
			try lookZone.setPointerCapture(id) catch( _ : Dynamic ) {}
			lx = sx = e.clientX;
			ly = sy = e.clientY;
			t0 = haxe.Timer.stamp();
			moved = false;
		});
		lookZone.addEventListener("pointermove", function( e : PointerEvent ) {
			if( e.pointerId != id ) return;
			lookMove(e.clientX - lx, e.clientY - ly);
			lx = e.clientX;
			ly = e.clientY;
			if( Math.abs(lx - sx) + Math.abs(ly - sy) > TAP_MOVE ) moved = true;
		});
		lookZone.addEventListener("pointerup", function( e : PointerEvent ) {
			if( e.pointerId != id ) return;
			id = -1;
			if( !moved && haxe.Timer.stamp() - t0 < TAP_TIME && onTap != null ) onTap(winX(e.clientX), winY(e.clientY));
		});
		for( ev in ["pointercancel", "lostpointercapture"] )
			lookZone.addEventListener(ev, function( e : PointerEvent ) if( e.pointerId == id ) id = -1);
		cancels.push(function() id = -1);
	}

	static function lookMove( dx : Float, dy : Float ) {
		if( onLook == null || (dx == 0 && dy == 0) ) return;
		var k = LOOK / Math.max(200, game.clientWidth);
		onLook(dx * k, dy * k);
	}

	// ---------------------------------------------------------------- teclas

	/** suelta una accion de Keys en cuanto el juego la ha visto pulsada (un toque muy corto cabe en una sola imagen) */
	static function releaseAction( id : String ) {
		if( !Keys.touchRelease(id) ) pending.push(function() return Keys.touchRelease(id));
	}

	static function keyDown( code : Int ) {
		keyFrames.set(code, K.getFrame());
		var e = new hxd.Event(EKeyDown);
		e.keyCode = code;
		hxd.Window.getInstance().event(e);
	}

	static function keyUp( code : Int ) {
		function up() {
			var f = keyFrames.get(code);
			if( f != null && f >= K.getFrame() ) return false;
			keyFrames.remove(code);
			var e = new hxd.Event(EKeyUp);
			e.keyCode = code;
			hxd.Window.getInstance().event(e);
			return true;
		}
		if( !up() ) pending.push(up);
	}

	static function keyTap( code : Int ) {
		keyDown(code);
		keyUp(code);
	}

	// ---------------------------------------------------------------- el teclado del movil

	static function initField() {
		field.addEventListener("input", function( _ ) sync());
		field.addEventListener("keydown", function( e : js.html.KeyboardEvent ) {
			if( e.key == "Enter" ) {
				e.preventDefault();
				sync();
				keyTap(K.ENTER);
				field.value = "";
				mirror = [];
			} else if( e.key == "Escape" ) {
				e.preventDefault();
				field.blur();
				keyTap(K.ESCAPE);
			}
		});
	}

	static function keyboardOpen() : Bool return field != null && document.activeElement == field;

	/** el input escondido toma el foco con el texto del campo del juego (cursor al final): el movil abre su teclado */
	static function openKeyboard( text : String ) {
		field.value = text;
		mirror = codePoints(text);
		(cast field : Dynamic).focus({ preventScroll : true });
		try field.setSelectionRange(text.length, text.length) catch( _ : Dynamic ) {}
		lastKey = "";
	}

	/**
	 * lo que ha cambiado en el input (teclas, autocorreccion, dictado) llega al campo del juego: tantos Retroceso como letras
	 * distintas al final, y las nuevas
	 */
	static function sync() {
		var now = codePoints(field.value);
		var same = 0;
		while( same < now.length && same < mirror.length && now[same] == mirror[same] ) same++;
		var win = hxd.Window.getInstance();
		for( _ in same...mirror.length ) {
			var e = new hxd.Event(EKeyDown);
			e.keyCode = K.BACKSPACE;
			win.event(e);
		}
		if( mirror.length > same ) keyUp(K.BACKSPACE);
		for( i in same...now.length ) {
			var e = new hxd.Event(ETextInput);
			e.charCode = now[i];
			win.event(e);
		}
		mirror = now;
	}

	static function codePoints( s : String ) : Array<Int> {
		return js.Syntax.code("Array.from({0}, function(c) { return c.codePointAt(0); })", s);
	}

	// ---------------------------------------------------------------- el canvas

	/** pixeles de la ventana de Heaps (los de sus eventos) desde los de la pagina */
	static function winX( x : Float ) : Float return (x - canvas.getBoundingClientRect().left) * ratio();
	static function winY( y : Float ) : Float return (y - canvas.getBoundingClientRect().top) * ratio();
	static function ratio() : Float return @:privateAccess hxd.Window.getInstance().getPixelRatio();

	static function touchById( e : js.html.TouchEvent, id : Int ) : Null<js.html.Touch> {
		for( i in 0...e.changedTouches.length ) {
			var t = e.changedTouches.item(i);
			if( t.identifier == id ) return t;
		}
		return null;
	}

	static function dragStart( e : js.html.TouchEvent ) {
		fling = 0;
		drag = null;
		if( !active || (mode != Main && mode != Menu) || e.target != canvas || pickScroll == null || e.touches.length != 1 ) return;
		var t = e.changedTouches.item(0);
		drag = { id : t.identifier, x0 : t.clientX, y0 : t.clientY, ly : t.clientY, lt : e.timeStamp, v : 0, on : false, scroll : null };
	}

	static function dragMove( e : js.html.TouchEvent ) {
		if( drag == null ) return;
		var t = touchById(e, drag.id);
		if( t == null ) return;
		if( !drag.on ) {
			if( Math.abs(t.clientY - drag.y0) < TAP_MOVE ) return;
			// pasa de un toque a un deslizamiento: la lista que hay donde empezo el dedo, si hay
			var sc = pickScroll(winX(drag.x0), winY(drag.y0));
			if( sc == null ) {
				drag = null;
				return;
			}
			drag.on = true;
			drag.scroll = sc;
			// el toque que empezo ya no es un clic: Heaps lo ve soltarse fuera de todo (sin clic)
			var win = hxd.Window.getInstance();
			var ev = new hxd.Event(ERelease, -10000, -10000);
			ev.touchId = drag.id;
			win.event(ev);
			drag.ly = drag.y0;
			drag.lt = e.timeStamp;
		}
		e.preventDefault();
		e.stopImmediatePropagation();
		var dy = (t.clientY - drag.ly) * ratio();
		var dt = (e.timeStamp - drag.lt) / 1000;
		drag.scroll(dy);
		if( dt > 0 ) drag.v = drag.v * 0.6 + (dy / dt) * 0.4;
		drag.ly = t.clientY;
		drag.lt = e.timeStamp;
	}

	static function dragEnd( e : js.html.TouchEvent ) {
		if( drag == null || touchById(e, drag.id) == null ) return;
		if( drag.on ) {
			e.preventDefault();
			e.stopImmediatePropagation();
			// un dedo que ya estaba quieto al soltar no lanza nada
			var still = e.timeStamp - drag.lt > 120;
			fling = still || Math.abs(drag.v) < FLING_MIN ? 0 : drag.v;
			flingScroll = drag.scroll;
			flingStamp = haxe.Timer.stamp();
		}
		drag = null;
	}

	/** cada imagen: lo que sigue desplazandose tras soltar el dedo, frenando */
	static function inertia() {
		if( fling == 0 || flingScroll == null ) return;
		var now = haxe.Timer.stamp();
		var dt = Math.min(0.05, now - flingStamp);
		flingStamp = now;
		flingScroll(fling * dt);
		fling *= Math.pow(FLING_KEEP, dt);
		if( Math.abs(fling) < FLING_MIN ) fling = 0;
	}

	static function followFinger( e : js.html.TouchEvent ) {
		if( e.target != canvas || e.changedTouches.length == 0 ) return;
		var t = e.changedTouches.item(0);
		var win = hxd.Window.getInstance();
		@:privateAccess {
			win.curMouseX = t.clientX;
			win.curMouseY = t.clientY;
		}
		var ev = new hxd.Event(EMove, winX(t.clientX), winY(t.clientY));
		ev.touchId = t.identifier;
		win.event(ev);
	}

	// ---------------------------------------------------------------- iconos (24 x 24, con trazo)

	static final SVG = '<svg viewBox="0 0 24 24" aria-hidden="true">';
	static final ICON_ACTION = SVG + '<circle cx="12" cy="12" r="6.5"/><path d="M12 2v5M12 17v5M2 12h5M17 12h5"/></svg>';
	static final ICON_JUMP = SVG + '<path d="M6 13l6-6 6 6M6 19l6-6 6 6"/></svg>';
	static final ICON_LEAVE = SVG + '<path d="M10 4H5v16h5M14 8l4 4-4 4M18 12H9"/></svg>';
	static final ICON_DROP = SVG + '<path d="M12 4v10M7 9l5 5 5-5M5 20h14"/></svg>';
	static final ICON_INV = SVG + '<path d="M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z"/></svg>';
	static final ICON_CHAT = SVG + '<path d="M4 5h16v11H10l-5 4v-4H4z"/></svg>';
	static final ICON_PAUSE = SVG + '<path d="M9 5v14M15 5v14"/></svg>';
	static final ICON_BACK = SVG + '<path d="M14 5l-7 7 7 7"/></svg>';
	static final ICON_KBD = SVG + '<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6.5 10h0M10 10h0M14 10h0M17.5 10h0M7.5 14h9"/></svg>';
	static final ICON_FULL = SVG + '<path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5"/></svg>';
	static final ICON_UNFULL = SVG + '<path d="M9 4v5H4M15 4v5h5M20 15h-5v5M4 15h5v5"/></svg>';
}
