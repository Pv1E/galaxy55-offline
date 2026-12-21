import haxe.io.Bytes;
import js.lib.Promise;

/**
 * Arranque del juego en el navegador (anadido del port, -main de port/web.hxml), en la pagina Jouer (/play, port/web/index.html, con el
 * site.js del sitio: textos en fr, en y es, sesion, menu). Antes de GalaxyApp, que lee sus archivos sin esperar:
 * 1. la sesion de Eternaltwin (GET /api/session): sin cuenta no se juega, el marco del juego ofrece entrar (/oauth/login);
 * 2. los recursos en WebFs (res/, lista en res/manifest.json, la hace port/tools/web.ps1);
 * 3. los datos: la copia del navegador (IndexedDB, una base por cuenta: WebIdbStore) y despues los archivos de la cuenta en el
 *    servidor (WebAccountStore: partidas, ajustes, identidad; los kubes se quedan en el navegador).
 * Sin cuenta no se juega nunca, tampoco en solitario. Solo para pruebas: en localhost y con ?--nologin en la direccion, si no
 * contesta ningun servidor (la pagina servida tal cual), se juega sin cuenta con la copia local.
 */
class WebMain {

	public static var store(default, null) : WebIdbStore;
	public static var account(default, null) : WebAccountStore;
	/** la cuenta ya tiene partida en el mundo de Eternaltwin (GET /api/session: played); null si no se sabe */
	public static var played(default, null) : Null<Bool>;

	/** el servidor ha mandado su partida (GalaxyApp, SRecord) */
	public static function markPlayed() played = true;

	/** la partida ya se guardo al ocultarse la pagina (visibilitychange y despues pagehide: una sola vez) */
	static var hiddenSaved = false;
	/** el idioma de la pagina (site.js): el del juego la primera vez */
	public static var lang(default, null) : Null<String>;
	/** al ocultar la pagina, antes de escribir lo pendiente: GalaxyApp guarda la partida; true si hay una partida en solo y ya esta escrita */
	public static var onHide : Void -> Bool;

	static var site : Dynamic;
	/** sin sesion (o sin servidor): el marco del juego ensena la conexion (o el aviso) y ya no el avance de la carga */
	static var loginShown = false;
	/** el contexto WebGL se ha perdido (webglcontextlost, puede llegar varias veces): el juego ya no dibuja y solo queda recargar */
	static var contextLostSeen = false;

	static function main() {
		site = js.Lib.global.G55;
		lang = site != null ? site.lang() : null;
		if( site != null ) site.beforeLogout = beforeLogout;
		var t0 = haxe.Timer.stamp();
		status(t("play.loading"));
		var res = loadResources();
		session().then(function( s : Null<{ id : String, name : String }> ) {
			if( s == null ) return Promise.resolve(false);
			return res.then(function( _ ) {
				status(t("play.loadingdata"));
				// una sola pestana juega con la cuenta (WebTabLock): antes de leer la copia del navegador
				WebTabLock.notice = tabNotice;
				WebTabLock.onTake = handOver;
				return WebTabLock.acquire(s.id);
			}).then(function( _ ) {
				return WebIdbStore.open("galaxy55-" + s.id, "/data");
			}).then(function( st ) {
				store = st;
				return s.id == "" ? Promise.resolve(null) : WebAccountStore.open();
			}).then(function( acc : WebAccountStore ) {
				account = acc;
				if( acc != null ) {
					acc.onBusy = function( b ) setText("saving", b ? t("play.saving") : "");
					acc.onConflict = conflict;
					acc.onRefused = refused;
				}
				return true;
			});
		}).then(function( ok : Bool ) {
			if( !ok ) return;
			// lo pendiente sale al ocultar la pagina (cambio de pestana, cierre): despues puede que ya no haya ocasion
			js.Browser.document.addEventListener("visibilitychange", function() {
				if( js.Browser.document.visibilityState == HIDDEN ) hidden(false) else hiddenSaved = false;
			});
			// sin persisted, la pagina se cierra de verdad (no va a la cache de atras/adelante)
			js.Browser.window.addEventListener("pagehide", function( e : js.html.PageTransitionEvent ) hidden(!e.persisted));
			status("");
			Sys.println("web: recursos y datos en " + Std.int((haxe.Timer.stamp() - t0) * 1000) + " ms");
			@:privateAccess GalaxyApp.main();
			// lo que se escribe en los campos pasa por un textarea (teclas muertas, IME, pegar): WebTextInput
			WebTextInput.install();
			// el juego esta dentro de la pagina: al bajarla, Heaps tiene que saber donde queda el canvas (si no, los clics caen
			// donde estaba antes)
			js.Browser.window.addEventListener("scroll", function() @:privateAccess hxd.Window.getInstance().checkResize(), { passive : true });
			// la rueda pasa por WheelSteps antes que por Heaps (captura en window: llega antes que al canvas)
			js.Browser.window.addEventListener("wheel", wheel, { capture : true, passive : false });
			// el boton del medio (copiar el bloque apuntado): sin preventDefault, el navegador (Chrome, Edge, Firefox en Windows) empieza
			// a desplazar la pagina solo (desplazamiento automatico) y la tecla siguiente solo lo para: el juego no la veia
			var canvas : js.html.CanvasElement = @:privateAccess hxd.Window.getInstance().canvas;
			canvas.addEventListener("mousedown", function( e : js.html.MouseEvent ) if( e.button == 1 ) e.preventDefault());
			// la tarjeta grafica se reinicia o falta memoria de video: el navegador quita el contexto WebGL y Heaps no lo trata (sin
			// imagen para siempre, hasta recargar)
			canvas.addEventListener("webglcontextlost", contextLost);
			// pruebas en localhost: galaxy55Frames(n) hace n vueltas del juego ya (una pagina oculta casi no recibe imagenes)
			if( localhost() ) js.Lib.global.galaxy55Frames = function( n : Int ) {
				var f = hxd.System.getCurrentLoop();
				for( _ in 0...n ) if( f != null ) f();
			};
		}).catchError(function( e : Dynamic ) {
			status(t("error") + Std.string(e));
			js.Browser.console.error(e);
		});
	}

	/** GalaxyApp: el juego usa la rueda ahora (jugando, o una lista que se desplaza); false: se deja a la pagina */
	public static var wheelWanted : Void -> Bool;

	/**
	 * rueda del raton sobre el juego: Heaps daba un paso por evento (deltaY / 120) y un trackpad o un Magic Mouse mandan decenas por
	 * gesto. WheelSteps los pasa a pasos y Heaps ya no lo ve (hacia lo mismo: preventDefault y el evento EWheel). Fuera del canvas la
	 * pagina se desplaza como siempre
	 */
	static function wheel( e : js.html.WheelEvent ) {
		var win = hxd.Window.getInstance();
		if( win == null ) return;
		var el : Dynamic = @:privateAccess win.element;
		if( el != js.Browser.window && e.target != el ) return;
		// un menu sin nada que desplazar bajo el raton: la rueda es de la pagina (index.html sigue bajo el juego)
		if( wheelWanted != null && !wheelWanted() ) {
			// (sin preventDefault: la pagina se desplaza; Heaps tampoco la ve, que la habria cancelado)
			e.stopImmediatePropagation();
			return;
		}
		e.preventDefault();
		e.stopImmediatePropagation();
		// deltaMode antes que deltaY: Firefox pasa las lineas a pixeles si se lee deltaY primero
		var mode = e.deltaMode;
		var legacy : Dynamic = e;
		var wdx : Null<Float> = legacy.wheelDeltaX, wdy : Null<Float> = legacy.wheelDeltaY;
		var steps = WheelSteps.browser.step(e.deltaX, e.deltaY, e.shiftKey, mode, wdx == null ? 0 : wdx, wdy == null ? 0 : wdy, e.timeStamp);
		WheelSteps.dispatch(steps, win.mouseX, win.mouseY);
	}

	/**
	 * webglcontextlost: el navegador ha quitado el contexto WebGL. Heaps no lo trata (GlDriver no escucha el evento, Engine.begin
	 * devuelve false y no se dibuja mas) y recrear texturas, mallas y programas no se hace: la pagina ensena un aviso con un boton
	 * que la recarga, y nunca la recarga sola, tampoco si el contexto vuelve (webglcontextrestored: lo que Heaps tenia en la
	 * tarjeta ya no existe). Antes se guarda la partida, por el mismo camino que al cerrar la pagina (hidden)
	 */
	static function contextLost( e : js.html.Event ) {
		// sin preventDefault el navegador no devolveria nunca el contexto
		e.preventDefault();
		// el evento puede llegar varias veces: una sola guardada y un solo aviso
		if( contextLostSeen ) return;
		contextLostSeen = true;
		// la pagina ya se habia ocultado y guardado? Esta guardada es la de ahora
		hiddenSaved = false;
		var saved = hidden(false);
		// sin imagen el juego seguiria jugandose a ciegas (una vida que se pierde, la guardada de cada 2 minutos que pisaria la de
		// ahora): se para, y los sonidos con el (el jetpack, el laser)
		hxd.System.setLoop(null);
		hxd.snd.Manager.get().stopAll();
		notice = "contextlost";
		showNotice("play.contextlost", "play.reload", reload);
		// "guardada" solo si la copia del navegador ya la tiene escrita (en multijugador la lleva el servidor: no hay nada que decir)
		if( saved && store != null ) store.flush().then(function( ok : Dynamic ) {
			if( ok != false && notice == "contextlost" ) showText("play.contextlost.saved");
			return null;
		});
	}

	/** recarga la pagina, sin el aviso del navegador al salir de una partida (index.html): lo de aqui ya esta guardado */
	static function reload() {
		if( site != null ) site.leaving = true;
		js.Browser.location.reload();
	}

	/** un texto de la pagina en su idioma (site.js); la clave si no hay site.js */
	static function t( key : String ) : String return site != null ? site.t(key) : key;

	/**
	 * la cuenta de Eternaltwin de esta pagina; null si no ha entrado (se ensena el boton de entrar). Sin servidor (un error o sin
	 * respuesta: parado, reiniciandose, nginx sin el): se dice, con un boton para reintentar (no es que falte entrar), salvo en
	 * localhost con ?--nologin (pruebas), una cuenta local (id "")
	 */
	static function session() : Promise<Null<{ id : String, name : String }>> {
		var p : Promise<Dynamic> = site != null ? site.session() : js.Browser.window.fetch("/api/session", { credentials : SAME_ORIGIN, cache : NO_STORE }).then(function( r ) return r.ok ? r.json() : null);
		return p.then(function( o : Dynamic ) {
			if( o == null ) {
				if( localhost() && Sys.args().indexOf("--nologin") >= 0 ) return { id : "", name : "local" };
				showUnreachable();
				return null;
			}
			if( o.user == null ) {
				showLogin(o.login, true);
				return null;
			}
			played = o.played == true ? true : o.played == false ? false : null;
			return { id : "" + o.user.id, name : "" + o.user.name };
		});
	}

	static function localhost() : Bool {
		var h = js.Browser.location.hostname;
		return h == "localhost" || h == "127.0.0.1" || h == "[::1]";
	}

	/**
	 * sin sesion: el aviso de arriba y el boton de Eternaltwin en el marco del juego (y por que no se pudo, si se vuelve con
	 * ?login=). answered: el servidor ha contestado; sin login, la conexion no esta abierta en el (sin boton)
	 */
	static function showLogin( login : Null<String>, answered : Bool ) {
		status("");
		loginShown = true;
		var d = js.Browser.document;
		var warn = d.getElementById("warn-login");
		if( warn != null ) warn.style.display = "block";
		var box = d.getElementById("login");
		if( box == null ) return;
		box.style.display = "block";
		// le bouton reste toujours la (sans reponse du serveur, il garde le lien de la page vers /oauth/login)
		var a : js.html.AnchorElement = cast d.getElementById("login-button");
		if( login != null ) a.href = login + "?next=" + StringTools.urlEncode("/play");
		else if( answered ) {
			a.style.display = "none";
			setKey("login-message", "login.disabled");
			return;
		}
		var why = new js.html.URLSearchParams(js.Browser.location.search).get("login");
		if( why == "denied" || why == "expired" || why == "error" || why == "disabled" ) setKey("login-message", "login." + why);
	}

	/** el servidor no contesta (GET /api/session): el aviso del marco del juego, y el boton recarga la pagina */
	static function showUnreachable() {
		status("");
		loginShown = true;
		showNotice("play.unreachable", "play.retry", reload);
	}

	/**
	 * una partida (o los ajustes) de esta pestana se ha guardado en otro sitio mientras se jugaba aqui: esta pestana ya no la manda
	 * (WebAccountStore.conflict). El marco del juego lo dice, con un boton que recarga la pagina con lo de la cuenta
	 */
	static function conflict( rel : String ) {
		var settings = rel == "settings.json";
		// si llegan las dos, la partida antes que los ajustes
		if( settings && notice == "conflict" ) return;
		notice = "conflict";
		showNotice(settings ? "play.conflict.settings" : "play.conflict", "play.reload", reload);
	}

	/** el aviso del marco del juego que se ensena: "conflict" o "contextlost" (solo se sale recargando), "refused" o null */
	static var notice : Null<String>;
	/** envios rechazados ya avisados en esta pagina (codigo y archivo): no se repiten en cada guardada */
	static var refusedSeen = new Map<String, Bool>();

	/**
	 * la cuenta no ha aceptado un archivo (WebAccountStore: 409 demasiadas partidas, 507 cuenta llena, 413 demasiado grande): el
	 * jugador lo creeria guardado. Una vez por archivo y motivo; nunca en lugar del aviso de recargar
	 */
	static function refused( rel : String, status : Int ) {
		var key = status + " " + rel;
		if( notice == "conflict" || notice == "contextlost" || refusedSeen.exists(key) ) return;
		refusedSeen.set(key, true);
		notice = "refused";
		showNotice("play.refused." + status, "play.continue", function() {
			notice = null;
			js.Browser.document.getElementById("notice").style.display = "none";
			js.Browser.document.getElementById("webgl").focus();
		});
	}

	/** WebTabLock: el aviso de que juega otra pestana (title null: se quita, y se espera a que la otra suelte) */
	static function tabNotice( title : Null<String>, button : String, action : Void -> Void ) {
		if( title == null ) {
			js.Browser.document.getElementById("notice").style.display = "none";
			status(t("play.loadingdata"));
			return;
		}
		status("");
		showNotice(title, button, action);
	}

	/**
	 * WebTabLock: otra pestana va a jugar con la cuenta. Como al desconectarse: la partida se guarda, lo pendiente sube a la cuenta
	 * y se escribe en la copia del navegador (la otra pestana la lee en cuanto se suelta el lock); despues esta ya no escribe nada
	 */
	static function handOver() : Promise<Dynamic> {
		if( onHide != null ) try onHide() catch( e : Dynamic ) js.Browser.console.error(e);
		var up : Promise<Dynamic> = account != null ? account.flush(false) : Promise.resolve(null);
		return up.then(function( _ ) {
			if( account != null ) account.stop();
			return store != null ? store.flush() : Promise.resolve(null);
		}).then(function( _ ) {
			if( store != null ) store.stop();
			return null;
		});
	}

	/** el aviso del marco del juego (#notice de index.html): un texto, un boton y lo que hace; el puntero queda libre para el */
	static function showNotice( title : String, button : String, action : Void -> Void ) {
		var d = js.Browser.document;
		var box = d.getElementById("notice");
		if( box == null ) return;
		setKey("notice-title", title);
		// la linea de debajo es de cada aviso: la de otro no se queda
		var text = d.getElementById("notice-text");
		if( text != null ) {
			text.removeAttribute("data-t");
			text.textContent = "";
			text.style.display = "none";
		}
		setKey("notice-button", button);
		box.style.display = "block";
		if( d.pointerLockElement != null ) d.exitPointerLock();
		var b = d.getElementById("notice-button");
		b.onclick = action;
		b.focus();
	}

	/** una linea mas bajo el titulo del aviso que se ensena (#notice-text) */
	static function showText( key : String ) {
		var el = js.Browser.document.getElementById("notice-text");
		if( el == null ) return;
		setKey("notice-text", key);
		el.style.display = "block";
	}

	static function loadResources() : Promise<Dynamic> {
		return fetchBytes("res/manifest.json").then(function( b ) {
			var names : Array<String> = haxe.Json.parse(b.toString());
			var done = 0;
			return Promise.all([for( n in names ) fetchBytes("res/" + n).then(function( data ) {
				WebFs.load("/res/" + n, data);
				status(t("play.loading") + " " + Std.int(++done * 100 / names.length) + " %");
				return null;
			})]);
		});
	}

	/**
	 * la pagina se oculta; closing: se cierra (pagehide), despues ya no se ejecuta nada (WebAccountStore.sendOnClose). true si
	 * la partida en solo se ha guardado ahora
	 */
	static function hidden( closing : Bool ) : Bool {
		var saved = false;
		if( onHide != null && !hiddenSaved ) {
			hiddenSaved = true;
			try saved = onHide() catch( e : Dynamic ) {
				js.Browser.console.error(e);
				false;
			}
		}
		if( store != null ) store.flush();
		if( account != null ) account.flush(true, closing);
		return saved;
	}

	/** Deconnexion (site.js): la partida se guarda y lo pendiente sube a la cuenta antes de cerrar la sesion */
	static function beforeLogout() : Promise<Dynamic> {
		if( onHide != null ) try onHide() catch( e : Dynamic ) js.Browser.console.error(e);
		if( store != null ) store.flush();
		return account != null ? account.flush(false) : Promise.resolve(null);
	}

	static function fetchBytes( url : String ) : Promise<Bytes> {
		// no-cache: el navegador pregunta si el archivo ha cambiado (una version nueva del juego no usa recursos viejos)
		return js.Browser.window.fetch(url, { cache : NO_CACHE }).then(function( r ) {
			if( !r.ok ) throw url + ": " + r.status;
			return r.arrayBuffer();
		}).then(function( a ) return Bytes.ofData(a));
	}

	/** un texto del sitio en un elemento, que cambia con el idioma de la pagina (data-t de site.js) */
	static function setKey( id : String, key : String ) {
		var el = js.Browser.document.getElementById(id);
		if( el == null ) return;
		el.setAttribute("data-t", key);
		el.textContent = t(key);
	}

	static function setText( id : String, s : String ) {
		var el = js.Browser.document.getElementById(id);
		if( el != null ) el.textContent = s;
	}

	public static function status( s : String ) {
		if( loginShown ) s = "";
		var el = js.Browser.document.getElementById("status");
		if( el != null ) {
			// un texto ya en su idioma: el cambio de idioma de la pagina no lo sustituye (un error se quedaria en "Chargement...")
			el.removeAttribute("data-t");
			el.textContent = s;
			el.style.display = s == "" ? "none" : "block";
		}
	}
}
