import haxe.io.Bytes;

/**
 * El service worker de las subidas al cerrar la pestana (anadido del port, solo en el build web: port/web/site/save-worker.js).
 * Al cerrarse la pagina, un fetch normal se corta y fetch keepalive no lleva mas de 64 Kio entre todos: una partida guardada mas
 * grande no llegaba a la cuenta. WebAccountStore se la pasa al service worker, que la manda aunque la pagina ya no este. Sin
 * service worker (navegacion privada de Firefox, navegador antiguo): como antes, sale en la visita siguiente.
 */
class SaveWorker {

	static inline var SCRIPT = "/site/save-worker.js";
	/** un ambito que no es el de ninguna pagina: el service worker no controla nada, solo recibe los mensajes */
	static inline var SCOPE = "/site/save-worker/";

	static var reg : Dynamic;

	/** se registra al abrir la cuenta (WebAccountStore.open): al cerrar ya no hay tiempo de esperar a nada */
	public static function register() {
		var sw : Dynamic = (js.Browser.navigator : Dynamic).serviceWorker;
		if( sw == null || reg != null ) return;
		try {
			var p : js.lib.Promise<Dynamic> = sw.register(SCRIPT, { scope : SCOPE });
			p.then(function( r ) {
				reg = r;
				return null;
			}).catchError(function( e ) js.Browser.console.warn("save worker: " + Std.string(e)));
		} catch( e : Dynamic ) {
			js.Browser.console.warn("save worker: " + Std.string(e));
		}
	}

	/** manda el PUT de url con esos datos por el service worker; false si no lo hay (o aun no esta listo) */
	public static function put( url : String, headers : Dynamic, b : Bytes ) : Bool {
		if( reg == null ) return false;
		var w : Dynamic = reg.active != null ? reg.active : reg.waiting != null ? reg.waiting : reg.installing;
		if( w == null ) return false;
		var body = b.getData().slice(0, b.length);
		try {
			w.postMessage({ type : "put", url : url, headers : headers, body : body }, [body]);
			return true;
		} catch( e : Dynamic ) {
			js.Browser.console.warn("save worker: " + Std.string(e));
			return false;
		}
	}
}
