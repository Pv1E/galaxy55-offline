import js.html.KeyboardEvent;

/**
 * Escribir en el navegador (anadido del port). Heaps solo lee keypress en el canvas, y un texto que llega por un metodo de
 * entrada no pasa por ahi: las teclas muertas de macOS (el circunflejo y la dieresis en frances, el agudo de las vocales en
 * espanol), un IME, el teclado de un movil o una tableta, el panel de emojis, pegar con Ctrl+V. El canvas no es editable y el
 * navegador lo pierde sin avisar: esas letras no salian en el chat ni en ningun campo.
 *
 * Mientras un h2d.TextInput tiene el foco (TextInput.showSoftwareKeyboard), el foco del navegador pasa a un textarea invisible
 * debajo del campo: su texto ya compuesto (input, compositionend) llega al juego como ETextInput, caracter a caracter, y sus
 * teclas (Intro, Esc, flechas, retroceso, Ctrl+A...) como las del canvas. Al dejar de escribir (hideSoftwareKeyboard), el foco
 * vuelve al canvas. Lo que se pega llega por el textarea con el texto del sistema (Heaps solo tenia lo copiado en el juego).
 */
class WebTextInput {

	static var area : js.html.TextAreaElement;
	static var canvas : js.html.CanvasElement;
	/** el campo que tiene el foco (null: se juega, el foco esta en el canvas) */
	static var target : h2d.TextInput;
	/** el metodo de entrada esta componiendo (una tecla muerta o un IME esperan la letra): su texto aun no es del campo */
	static var composing = false;

	public static function install() {
		var doc = js.Browser.document;
		canvas = cast doc.getElementById("webgl");
		if( canvas == null ) return;
		area = doc.createTextAreaElement();
		for( a in [["autocomplete", "off"], ["autocorrect", "off"], ["autocapitalize", "off"], ["spellcheck", "false"], ["aria-hidden", "true"]] )
			area.setAttribute(a[0], a[1]);
		area.tabIndex = -1;
		// invisible y sin ocupar sitio, pero en la pagina: el navegador solo escribe en lo que se ve (no display:none)
		area.style.cssText = "position:fixed;left:0;top:0;width:1px;height:1px;margin:0;padding:0;border:0;outline:none;opacity:0;"
			+ "resize:none;overflow:hidden;color:transparent;background:transparent;caret-color:transparent;pointer-events:none;z-index:0";
		doc.body.appendChild(area);
		area.addEventListener("keydown", function( e : KeyboardEvent ) key(e, true));
		area.addEventListener("keyup", function( e : KeyboardEvent ) key(e, false));
		area.addEventListener("compositionstart", function( _ ) composing = true);
		area.addEventListener("compositionend", function( _ ) {
			composing = false;
			flush();
		});
		area.addEventListener("input", function( _ ) if( !composing ) flush());
		// un clic en el juego mientras se escribe le devuelve el foco al canvas: si el campo sigue con el, vuelve al textarea
		canvas.addEventListener("focus", function( _ ) if( target != null ) (cast area).focus({ preventScroll : true }));
		h2d.TextInput.showSoftwareKeyboard = function( t : h2d.TextInput ) {
			target = t;
			composing = false;
			area.value = "";
			place(t);
			(cast area).focus({ preventScroll : true });
		};
		h2d.TextInput.hideSoftwareKeyboard = function( t : h2d.TextInput ) {
			if( t != target ) return;
			target = null;
			composing = false;
			area.value = "";
			if( doc.activeElement == area ) (cast canvas).focus({ preventScroll : true });
		};
		// Ctrl+V: el texto del sistema llega por el textarea (paste); el de Heaps (lo copiado en el juego) lo pegaria otra vez
		hxd.System.getClipboardText = function() return null;
	}

	/**
	 * una tecla en el textarea: al juego, como si fuera en el canvas (hxd.Key, el campo, las teclas del juego). No las que son del
	 * metodo de entrada (componiendo: 229), ni la tecla muerta: su letra llega despues, ya compuesta
	 */
	static function key( e : KeyboardEvent, down : Bool ) {
		if( e.isComposing || e.keyCode == 229 || composing ) return;
		// el campo ya no esta en pantalla (se quito sin perder el foco): el foco vuelve al juego
		if( target != null && target.getScene() == null ) h2d.TextInput.hideSoftwareKeyboard(target);
		var w = hxd.Window.getInstance();
		if( down ) {
			// Intro no escribe un salto de linea en el textarea (el campo ya lo ha usado); Ctrl+Z y Ctrl+Y son del campo (no del
			// textarea); y lo del navegador que el canvas tambien quita (index.html: guardar, buscar...), salvo con AltGr (Ctrl+Alt)
			if( e.key == "Enter" || ((e.ctrlKey || e.metaKey) && !e.altKey && ["a", "s", "d", "f", "g", "p", "r", "z", "y"].indexOf(e.key.toLowerCase()) >= 0)
				|| ["F1", "F2", "F3", "F5", "F6", "F7"].indexOf(e.key) >= 0 )
				e.preventDefault();
			@:privateAccess w.onKeyDown(e);
		} else @:privateAccess w.onKeyUp(e);
	}

	/** el texto del textarea, al campo: un ETextInput por caracter (como SDL), sin saltos de linea */
	static function flush() {
		var v : String = (cast area.value).normalize("NFC");
		if( v == "" ) return;
		area.value = "";
		if( target == null ) return;
		var w = hxd.Window.getInstance(), i = 0;
		while( i < v.length ) {
			var c = StringTools.fastCodeAt(v, i++);
			if( c >= 0xD800 && c <= 0xDBFF && i < v.length ) {
				var d = StringTools.fastCodeAt(v, i);
				if( d >= 0xDC00 && d <= 0xDFFF ) {
					c = (((c - 0xD800) << 10) | (d - 0xDC00)) + 0x10000;
					i++;
				}
			}
			if( c == "\r".code || c == "\n".code ) continue;
			var e = new hxd.Event(ETextInput, w.mouseX, w.mouseY);
			e.charCode = c;
			w.event(e);
		}
	}

	/** el textarea debajo del campo: la ventana de un IME (las letras que propone) sale junto a lo que se escribe */
	static function place( t : h2d.TextInput ) {
		var s = t.getScene();
		if( s == null ) return;
		var p = t.localToGlobal(new h2d.col.Point(0, t.textHeight));
		s.camera.sceneToCamera(p);
		s.camera.cameraToScreen(p);
		var r = canvas.getBoundingClientRect(), w = hxd.Window.getInstance();
		if( w.width <= 0 || w.height <= 0 ) return;
		area.style.left = Std.int(r.left + p.x * r.width / w.width) + "px";
		area.style.top = Std.int(r.top + p.y * r.height / w.height) + "px";
	}
}
