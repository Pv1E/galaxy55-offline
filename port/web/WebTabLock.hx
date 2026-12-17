import js.lib.Promise;

/**
 * Una sola pestana juega con una cuenta en este navegador (anadido del port, solo en el build web). Las pestanas de una cuenta
 * comparten la copia del navegador (IndexedDB: partidas, ajustes, kubes del editor) y cada una la tiene en memoria como estaba
 * al abrirse: dos a la vez se pisaban (la misma partida en las dos, o una partida, los ajustes o un kube guardados en una que
 * la otra no ve y vuelve a escribir como los tenia). La pestana que juega tiene un Web Lock con el nombre de la cuenta; otra
 * que se abre lo dice (#notice) y ofrece jugar alli: le pide a la primera por un BroadcastChannel que guarde, escriba lo
 * pendiente y se recargue (ya sin el lock, dice lo mismo), y empieza cuando la primera lo suelta. Sin Web Locks (navegador
 * antiguo), como antes.
 */
class WebTabLock {

	/** la pagina que se acaba de recargar (F5) aun puede tener el lock un momento: se reintenta antes de avisar */
	static inline var RETRIES = 5;
	static inline var RETRY_MS = 300;
	/** lo que se espera como mucho a que la pestana que juega guarde y escriba lo pendiente antes de soltar (como al desconectarse) */
	static inline var HANDOVER_MS = 8000;

	static var name : String;
	static var channel : js.html.BroadcastChannel;
	static var release : Void -> Void;
	static var handing = false;

	/** otra pestana quiere jugar aqui: guardar y escribir lo pendiente (WebMain); despues se suelta el lock */
	public static var onTake : Void -> Promise<Dynamic>;
	/** el aviso del marco del juego (WebMain.showNotice): titulo, boton y lo que hace */
	public static var notice : String -> String -> (Void -> Void) -> Void;

	/** se resuelve cuando esta pestana puede jugar con la cuenta account (enseguida si no hay otra, o tras "Jouer ici") */
	public static function acquire( account : String ) : Promise<Bool> {
		var locks : Dynamic = (js.Browser.navigator : Dynamic).locks;
		if( locks == null ) return Promise.resolve(true);
		name = "galaxy55-" + account;
		return new Promise(function( resolve, _ ) {
			function attempt( n : Int ) {
				request(locks, true).then(function( got : Bool ) {
					if( got ) resolve(true);
					else if( n > 0 ) haxe.Timer.delay(() -> attempt(n - 1), RETRY_MS);
					else notice("play.othertab", "play.here", function() {
						// la otra pestana guarda y suelta; esta espera su turno (sin ifAvailable)
						notice(null, null, null);
						new js.html.BroadcastChannel(name).postMessage("take");
						request(locks, false).then(function( _ ) resolve(true));
					});
				});
			}
			attempt(RETRIES);
		});
	}

	/** pide el lock; true en cuanto lo tiene (y lo guarda hasta soltarlo), false si otra pestana lo tiene (ifAvailable) */
	static function request( locks : Dynamic, ifAvailable : Bool ) : Promise<Bool> {
		return new Promise(function( resolve, _ ) {
			var opts : Dynamic = ifAvailable ? { ifAvailable : true } : {};
			var p : Promise<Dynamic> = locks.request(name, opts, function( lock : Dynamic ) {
				if( lock == null ) {
					resolve(false);
					return null;
				}
				listen();
				resolve(true);
				// el lock dura lo que esta promesa: hasta handOver o hasta que se cierra la pagina
				return new Promise(function( done, _ ) release = () -> done(null));
			});
			p.catchError(function( e ) {
				js.Browser.console.error("tab lock: " + Std.string(e));
				resolve(true);
			});
		});
	}

	static function listen() {
		if( channel != null ) return;
		channel = new js.html.BroadcastChannel(name);
		channel.onmessage = function( e : js.html.MessageEvent ) if( e.data == "take" ) handOver();
	}

	/** otra pestana juega ahora: se guarda, se escribe lo pendiente, se suelta el lock y la pagina se recarga (dira que juega otra) */
	static function handOver() {
		if( handing ) return;
		handing = true;
		var saved = onTake != null ? (try onTake() catch( e : Dynamic ) Promise.resolve(null)) : Promise.resolve(null);
		var wait = new Promise(function( done, _ ) haxe.Timer.delay(() -> done(null), HANDOVER_MS));
		Promise.race([saved.then(null, function( _ ) return null), wait]).then(function( _ ) {
			if( release != null ) release();
			var site : Dynamic = js.Lib.global.G55;
			if( site != null ) site.leaving = true;
			js.Browser.location.reload();
		});
	}
}
