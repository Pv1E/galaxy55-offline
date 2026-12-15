/** lo que el juego web sabe de su pagina (anadido del port, solo en el build web) */
class WebPage {

	/** el WebSocket del servidor de Eternaltwin: la misma direccion que la pagina, en /ws (nginx de Katal lo pasa al servidor) */
	public static function wsUrl() : String {
		var loc = js.Browser.location;
		return (loc.protocol == "https:" ? "wss://" : "ws://") + loc.host + "/ws";
	}

	/** el estado del servidor de la pagina (GET /api/status: nombre, version, online = jugadores conectados); null si no contesta */
	public static function serverStatus( done : Null<{ name : String, version : String, players : Int }> -> Void ) {
		js.Browser.window.fetch("/api/status", { credentials : SAME_ORIGIN }).then(function( r ) {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( o : Dynamic ) {
			done({ name : SafeText.cut("" + o.name, 48), version : "" + o.version, players : Std.isOfType(o.online, Int) ? o.online : 0 });
		}).catchError(function( _ ) done(null));
	}

	/**
	 * las novedades del sitio (site/news.json, del repositorio: las mas nuevas primero), en el idioma lang ("es", "en", "fr"):
	 * fecha (AAAA-MM-DD), version del juego si la tiene ("1.1") y los grandes temas de cada actualizacion. null si no llegan
	 */
	public static function news( lang : String, done : Null<Array<{ date : String, version : Null<String>, lines : Array<String> }>> -> Void ) {
		js.Browser.window.fetch("site/news.json", { credentials : SAME_ORIGIN, cache : NO_CACHE }).then(function( r ) {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( o : Dynamic ) {
			var out = [];
			if( Std.isOfType(o, Array) )
				for( e in (o : Array<Dynamic>) ) {
					var l : Dynamic = Reflect.field(e, lang);
					if( l == null ) l = Reflect.field(e, "en");
					if( !Std.isOfType(e.date, String) || !Std.isOfType(l, Array) ) continue;
					var v : Dynamic = e.version;
					out.push({ date : SafeText.cut(e.date, 10), version : Std.isOfType(v, String) ? SafeText.cut(v, 10) : null, lines : [for( x in (l : Array<Dynamic>) ) if( Std.isOfType(x, String) ) SafeText.cut(x, 80)] });
				}
			done(out);
		}).catchError(function( _ ) done(null));
	}

	/** el navegador descarga estos bytes con ese nombre (capturas, kubes del editor) */
	public static function download( name : String, bytes : haxe.io.Bytes, mime : String ) {
		var blob = new js.html.Blob([bytes.getData().slice(0, bytes.length)], { type : mime });
		var url = js.html.URL.createObjectURL(blob);
		var a : js.html.AnchorElement = cast js.Browser.document.createElement("a");
		a.href = url;
		a.download = name;
		a.style.display = "none";
		js.Browser.document.body.appendChild(a);
		a.click();
		a.remove();
		haxe.Timer.delay(function() js.html.URL.revokeObjectURL(url), 10000);
	}

	/**
	 * el selector de archivos del navegador (un clic del jugador: se llama desde la accion de un boton, que el navegador aun
	 * cuenta como gesto suyo). done recibe el nombre y los bytes del archivo elegido; los de mas de maxBytes no se leen
	 */
	public static function pickFile( accept : String, maxBytes : Int, done : String -> haxe.io.Bytes -> Void, ?tooBig : Void -> Void ) {
		var input : js.html.InputElement = cast js.Browser.document.createElement("input");
		input.type = "file";
		input.accept = accept;
		input.style.display = "none";
		input.onchange = function() {
			var f = input.files != null && input.files.length > 0 ? input.files[0] : null;
			input.remove();
			if( f == null ) return;
			if( f.size > maxBytes ) {
				if( tooBig != null ) tooBig();
				return;
			}
			(cast f : Dynamic).arrayBuffer().then(function( a : js.lib.ArrayBuffer ) done(f.name, haxe.io.Bytes.ofData(a)));
		};
		js.Browser.document.body.appendChild(input);
		input.click();
	}

	/**
	 * plein ecran del juego (un gesto del jugador, como pickFile). La pagina Jouer lo hace (galaxy55Fullscreen, port/web/index.html):
	 * sin la API del navegador (iPhone) o si la niega, el marco del juego ocupa toda la ventana, y en un movil se pone a lo ancho
	 */
	public static function toggleFullscreen() {
		var page : Dynamic = js.Lib.global.galaxy55Fullscreen;
		if( page != null ) {
			page.toggle();
			return;
		}
		var d = js.Browser.document;
		if( d.fullscreenElement != null ) {
			d.exitFullscreen();
			return;
		}
		// el marco del juego de la pagina Jouer (#game); si no lo hay, toda la pagina
		var el = d.getElementById("game");
		(el != null ? el : d.documentElement).requestFullscreen().then(function( _ ) {
			var kb : Dynamic = (js.Browser.navigator : Dynamic).keyboard;
			// solo las teclas del juego: Echap y F11 siguen siendo del navegador (salir del plein ecran); como en index.html (sin el cierre de menus: la pagina Jouer siempre lo tiene)
			var keys = ["ControlLeft", "ControlRight", "ShiftLeft", "ShiftRight", "AltLeft", "AltRight", "Tab", "Space", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"];
			for( i in 0...26 ) keys.push("Key" + String.fromCharCode(65 + i));
			for( i in 0...10 ) keys.push("Digit" + i);
			for( i in 1...8 ) keys.push("F" + i);
			if( kb != null && kb.lock != null ) kb.lock(keys).catchError(function( _ ) {});
		}).catchError(function( _ ) {});
	}

	/**
	 * recarga la pagina, como mucho una vez cada 5 minutos por motivo (sessionStorage): un juego viejo en la cache del navegador
	 * se cambia por el nuevo. false si ya se recargo hace poco (el error se ensena)
	 */
	public static function reloadOnce( why : String ) : Bool {
		var key = "g55.reload." + why;
		var now = Date.now().getTime();
		try {
			var st = js.Browser.window.sessionStorage;
			var last = Std.parseFloat(st.getItem(key));
			if( !Math.isNaN(last) && now - last < 5 * 60000 ) return false;
			st.setItem(key, "" + now);
		} catch( e : Dynamic ) return false;
		js.Browser.location.reload();
		return true;
	}

	/** Echap llega al juego (en el plein ecran el navegador no la daria): el juego tiene algo que cerrar; la pagina la devuelve al navegador despues */
	public static function escapeLock( on : Bool ) {
		var page : Dynamic = js.Lib.global.galaxy55Fullscreen;
		if( page != null && page.escape != null ) page.escape(on);
	}

	/** en el plein ecran o saliendo de el: el puntero que se pierde ahora es de Echap o de F11, no del jugador (sin pausa) */
	public static function fullscreenLeaving() : Bool {
		var page : Dynamic = js.Lib.global.galaxy55Fullscreen;
		return page != null && page.leaving != null ? page.leaving() == true : isFullscreen();
	}

	public static function isFullscreen() : Bool {
		var page : Dynamic = js.Lib.global.galaxy55Fullscreen;
		return page != null ? page.on() == true : js.Browser.document.fullscreenElement != null;
	}
}
