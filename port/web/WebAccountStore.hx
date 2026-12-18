import haxe.io.Bytes;
import js.lib.Promise;
import WebFs.WebFsChange;

/**
 * Los archivos de la cuenta de Eternaltwin en el servidor (anadido del port, solo en el build web): las partidas solo
 * (saves/<id>.g55, 3 como mucho), settings.json e identite.g55, por /api/files (NodeHttp, ETag e If-Match). Los kubes del
 * editor no: se quedan en el navegador (WebIdbStore).
 *
 * WebFs sigue siendo lo que lee el juego (sin esperar): open trae a WebFs lo que la cuenta tiene mas nuevo y despues cada cambio
 * de esos archivos sube al servidor poco despues, uno tras otro. Lo que aun no ha subido queda apuntado en la copia del
 * navegador (META, en IndexedDB con lo demas) y sube en la siguiente visita si la pagina se cerro antes. Si el archivo cambio
 * en el servidor entretanto (otro PC: 412), gana el del servidor. Con el juego ya en marcha, ese archivo ya no sale de esta
 * pestana hasta que se recargue (conflict): el juego lo tiene en memoria como estaba y lo volveria a guardar encima. Al cerrarse
 * la pagina, lo pendiente sale sin esperar (sendOnClose), lo grande por un service worker (SaveWorker).
 */
class WebAccountStore {

	/** la carpeta de datos del juego (Settings.dir() en el navegador) */
	public static inline var ROOT = "/data/Galaxy55";
	/** versiones conocidas y cambios sin subir, en la copia del navegador */
	static inline var META = "/data/account.json";
	static var SAVE = ~/^saves\/[A-Za-z0-9_\-]{1,64}\.g55$/;
	/** lo que se manda como mucho en fetch keepalive: el navegador no lleva mas de 64 Kio entre todos los de la pagina */
	static inline var KEEPALIVE_MAX = 60000;

	var versions = new Map<String, String>();
	var pending = new Map<String, Bool>();
	var timer : haxe.Timer;
	var uploading = false;
	/** la subida en curso (flush la espera) */
	var current : Promise<Dynamic> = Promise.resolve(null);
	/** el PUT en curso (pushOne): sin keepalive, se corta al cerrarse la pagina y sendOnClose lo vuelve a mandar */
	var inflight : Null<{ rel : String, size : Int, abort : Null<js.html.AbortController> }>;
	/** la pagina se cierra (sendOnClose ya lo ha mandado todo): no sube nada mas */
	var closed = false;
	/** escribiendo en WebFs lo que viene de la cuenta: no es un cambio que subir */
	var applying = false;
	/** la sesion ya no vale (401): no se reintenta, lo pendiente sube en la siguiente visita */
	var unauthorized = false;
	/** el juego ya ha arrancado (open ha terminado): tiene en memoria lo que leyo de los archivos */
	var live = false;
	/**
	 * cambiados en otro sitio con el juego en marcha (conflict): ya no se suben ni se borran en la cuenta, y lo que el juego
	 * escribe encima vuelve a ser lo de la cuenta (held: sus bytes, null si ya no esta en ella; sin entrada hasta saberlo)
	 */
	var blocked = new Map<String, Bool>();
	var held = new Map<String, Null<Bytes>>();
	/** la cuenta tenia otra version (conflict, antes de pull): si ya no esta en ella, se borro en otro sitio */
	var dropped = new Map<String, Bool>();
	/** lo ultimo que se mando de un archivo sin respuesta (la red): quiza el servidor lo guardo igual */
	var unanswered = new Map<String, Bytes>();
	/** otra pestana juega ahora (WebTabLock): esta ya no sube nada */
	var stopped = false;
	/** un archivo de esta pestana se ha guardado en otro sitio (conflict): la pagina lo dice */
	public var onConflict : String -> Void;
	/** la cuenta no acepta un archivo (409 demasiadas partidas, 507 cuenta llena, 413 demasiado grande): la pagina lo dice */
	public var onRefused : String -> Int -> Void;
	/** subidas en curso o esperando (para el aviso "sauvegarde..." de la pagina) */
	public var busy(get, never) : Bool;
	public var onBusy : Bool -> Void;

	function new() {}

	/** ruta de la cuenta ("saves/x.g55") de una ruta de WebFs, o null si ese archivo no va a la cuenta */
	public static function accountPath( p : String ) : Null<String> {
		if( !StringTools.startsWith(p, ROOT + "/") ) return null;
		var r = p.substr(ROOT.length + 1);
		return r == "settings.json" || r == "identite.g55" || SAVE.match(r) ? r : null;
	}

	function get_busy() return uploading || pending.keys().hasNext();

	/** WebFs ya tiene la copia del navegador (WebIdbStore): primero sube lo pendiente, despues trae lo que haya cambiado */
	public static function open() : Promise<WebAccountStore> {
		SaveWorker.register();
		var st = new WebAccountStore();
		st.readMeta();
		return st.pushPending().then(function( _ ) return st.pull()).then(function( _ ) {
			WebFs.onChange.push(st.changed);
			st.live = true;
			return st;
		});
	}

	function readMeta() {
		if( !WebFs.isFile(META) ) return;
		try {
			var o : Dynamic = haxe.Json.parse(WebFs.read(META).toString());
			for( k in Reflect.fields(o.versions) ) versions.set(k, "" + Reflect.field(o.versions, k));
			var l : Array<String> = o.pending;
			for( k in l ) pending.set(k, true);
		} catch( e : Dynamic ) {}
	}

	function writeMeta() {
		var v = {};
		for( k in versions.keys() ) Reflect.setField(v, k, versions.get(k));
		WebFs.write(META, Bytes.ofString(haxe.Json.stringify({ versions : v, pending : [for( k in pending.keys() ) k] })));
	}

	static function url( rel : String ) return "/api/files/" + [for( p in rel.split("/") ) StringTools.urlEncode(p)].join("/");

	static function req( method : String, rel : Null<String>, ?headers : Dynamic, ?body : Dynamic, keepalive = false, ?abort : js.html.AbortController ) : Promise<js.html.Response> {
		var init : Dynamic = { method : method, credentials : "same-origin", cache : "no-store" };
		if( headers != null ) init.headers = headers;
		if( body != null ) init.body = body;
		if( keepalive ) init.keepalive = true;
		if( abort != null ) init.signal = abort.signal;
		return js.Browser.window.fetch(rel == null ? "/api/files" : url(rel), init);
	}

	/** las cabeceras de un PUT: la version que se conoce (If-Match), o que no exista aun (If-None-Match) */
	static function putHeaders( known : Null<String> ) : Dynamic {
		var headers : Dynamic = known == null ? { "If-None-Match" : "*" } : { "If-Match" : '"' + known + '"' };
		Reflect.setField(headers, "Content-Type", "application/octet-stream");
		return headers;
	}

	static inline function body( b : Bytes ) return new js.lib.Uint8Array(b.getData(), 0, b.length);

	static function unquote( s : Null<String> ) : Null<String> {
		if( s == null ) return null;
		if( StringTools.startsWith(s, "W/") ) s = s.substr(2);
		return s.length >= 2 && s.charAt(0) == '"' ? s.substr(1, s.length - 2) : s;
	}

	/** lo de la cuenta que no coincide con la copia del navegador se trae; lo que ya no esta en la cuenta se quita */
	function pull() : Promise<Dynamic> {
		return req("GET", null).then(function( r ) {
			if( !r.ok ) throw "/api/files: " + r.status;
			return r.json();
		}).then(function( o : Dynamic ) {
			var remote : Array<Dynamic> = o.files;
			var seen = new Map<String, Bool>();
			var gets = [];
			for( f in remote ) {
				var rel : String = f.path, ver : String = "" + f.version;
				if( accountPath(ROOT + "/" + rel) == null ) continue;
				seen.set(rel, true);
				if( pending.exists(rel) ) continue;
				if( versions.get(rel) == ver && WebFs.isFile(ROOT + "/" + rel) ) continue;
				gets.push(req("GET", rel).then(function( r ) {
					if( !r.ok ) throw rel + ": " + r.status;
					var v = unquote(r.headers.get("ETag"));
					return r.arrayBuffer().then(function( a ) {
						// cambiado aqui mientras llegaba: no se pisa; al subir, el servidor dira otra vez que ha cambiado (412)
						if( pending.exists(rel) ) return null;
						var data = Bytes.ofData(a);
						// write (no load): la copia del navegador (WebIdbStore) se queda con ella; no se vuelve a subir
						apply(() -> WebFs.write(ROOT + "/" + rel, data, f.updated));
						versions.set(rel, v != null ? v : ver);
						if( blocked.exists(rel) ) held.set(rel, data);
						return null;
					});
				}));
			}
			// borrados en otro sitio: fuera de la copia del navegador (si no hay cambios suyos sin subir), con las copias que deja
			// SaveArchive.writeFile (.bak, .tmp): SaveData.list y read las leen, y la partida volvia a la lista y a la cuenta
			for( p in WebFs.list(ROOT) ) {
				var rel = accountPath(p);
				if( rel != null && !seen.exists(rel) && !pending.exists(rel) && (versions.exists(rel) || blocked.exists(rel) || dropped.exists(rel)) ) {
					apply(() -> WebFs.deleteFile(p));
					versions.remove(rel);
					if( StringTools.endsWith(rel, ".g55") ) for( ext in [".bak", ".tmp"] ) if( WebFs.isFile(p + ext) ) apply(() -> WebFs.deleteFile(p + ext));
				}
			}
			dropped = new Map();
			for( rel in blocked.keys() ) if( !seen.exists(rel) ) held.set(rel, null);
			return Promise.all(gets);
		}).then(function( _ ) {
			writeMeta();
			return null;
		});
	}

	function apply( f : Void -> Void ) {
		applying = true;
		try f() catch( e : Dynamic ) {
			applying = false;
			throw e;
		}
		applying = false;
	}

	function changed( c : WebFsChange ) {
		if( applying || stopped ) return;
		var p = switch( c ) { case FWrite(p), FDelete(p): p; };
		var rel = accountPath(p);
		if( rel == null ) return;
		if( blocked.exists(rel) ) {
			// el juego guarda lo que tenia en memoria (conflict): no sale, y la copia del navegador se queda con lo de la cuenta
			if( held.exists(rel) ) restore(p, held.get(rel));
			return;
		}
		pending.set(rel, true);
		writeMeta();
		schedule(800);
	}

	function restore( p : String, b : Null<Bytes> ) {
		if( b != null ) apply(() -> WebFs.write(p, b));
		else if( WebFs.isFile(p) ) apply(() -> WebFs.deleteFile(p));
	}

	/** otra pestana juega ahora (WebTabLock, tras flush): nada mas sube desde esta; lo pendiente sigue en la copia del navegador */
	public function stop() {
		stopped = true;
		if( timer != null ) {
			timer.stop();
			timer = null;
		}
	}

	function schedule( ms : Int ) {
		if( unauthorized || stopped ) return;
		if( onBusy != null ) onBusy(true);
		if( timer != null || uploading ) return;
		timer = haxe.Timer.delay(function() {
			timer = null;
			pushPending();
		}, ms);
	}

	/**
	 * sube ya lo pendiente (al ocultar la pagina: keepalive; al desconectarse: se espera, sin keepalive para los grandes); si ya
	 * estaba subiendo, despues de esa subida. closing: la pagina se cierra (pagehide), todo sale ya (sendOnClose)
	 */
	public function flush( keepalive = true, closing = false ) : Promise<Dynamic> {
		if( timer != null ) {
			timer.stop();
			timer = null;
		}
		if( closing ) {
			sendOnClose();
			return Promise.resolve(null);
		}
		if( uploading ) return current.then(function( _ ) return flush(keepalive));
		return pushPending(keepalive);
	}

	/**
	 * La pagina se cierra: despues ya no hay vueltas (ni la subida siguiente de pushPending ni la respuesta). Lo pendiente sale ya,
	 * cada archivo a la vez: por fetch keepalive lo que cabe (KEEPALIVE_MAX entre todo), y lo demas por el service worker
	 * (SaveWorker): un fetch normal se corta con la pagina. La subida en curso sin keepalive se cortaria igual: se corta aqui y se
	 * manda otra vez entera. Todo sigue pendiente en la copia del navegador (META): si no llega, sale en la visita siguiente (si ya
	 * llego, esa da 412 y se queda lo de la cuenta, que es esto mismo)
	 */
	function sendOnClose() {
		if( unauthorized || closed ) return;
		closed = true;
		var rels = [for( k in pending.keys() ) k];
		var room = KEEPALIVE_MAX;
		if( inflight != null ) {
			if( inflight.abort == null ) room -= inflight.size;
			else {
				if( rels.indexOf(inflight.rel) < 0 ) rels.push(inflight.rel);
				try inflight.abort.abort() catch( e : Dynamic ) {}
			}
			inflight = null;
		}
		for( rel in rels ) {
			if( blocked.exists(rel) ) continue;
			var p = ROOT + "/" + rel, known = versions.get(rel);
			if( !WebFs.isFile(p) ) {
				if( known != null ) req("DELETE", rel, { "If-Match" : '"' + known + '"' }, null, true).catchError(function( _ ) {});
				continue;
			}
			var b = WebFs.read(p), headers = putHeaders(known);
			if( b.length <= room ) {
				room -= b.length;
				// el navegador no la acepta en keepalive (su cupo, otras peticiones): el service worker
				req("PUT", rel, headers, body(b), true).catchError(function( _ ) SaveWorker.put(url(rel), headers, b));
			} else if( !SaveWorker.put(url(rel), headers, b) )
				// sin service worker, como antes: se corta con la pagina y sale en la visita siguiente
				req("PUT", rel, headers, body(b)).catchError(function( _ ) {});
		}
	}

	/** sube o borra en la cuenta cada archivo pendiente, uno tras otro; lo que falla por la red sigue pendiente */
	function pushPending( keepalive = false ) : Promise<Dynamic> {
		// la pagina se cierra: sendOnClose ya lo ha mandado todo
		if( uploading || closed ) return Promise.resolve(null);
		var rels = [for( k in pending.keys() ) k];
		if( rels.length == 0 ) return Promise.resolve(null);
		uploading = true;
		var failed = false;
		var chain : Promise<Dynamic> = Promise.resolve(null);
		for( rel in rels ) chain = chain.then(function( _ ) return pushOne(rel, keepalive).then(null, function( e : Dynamic ) {
			// sin respuesta (red) o con error: sigue pendiente, se reintenta
			failed = true;
			pending.set(rel, true);
			js.Browser.console.warn("account: " + rel + ": " + Std.string(e));
			return null;
		}));
		current = chain.then(function( _ ) {
			uploading = false;
			writeMeta();
			if( pending.keys().hasNext() && !unauthorized ) schedule(failed ? 5000 : 300);
			else if( onBusy != null ) onBusy(false);
			return null;
		});
		return current;
	}

	function pushOne( rel : String, keepalive : Bool ) : Promise<Dynamic> {
		// la pagina se cierra: sendOnClose ya lo ha mandado y aqui sigue pendiente
		if( closed ) return Promise.resolve(null);
		var p = ROOT + "/" + rel;
		var known = versions.get(rel);
		// lo que se sube es lo que hay ahora: si vuelve a cambiar mientras sube, se apunta otra vez
		pending.remove(rel);
		// cambiado en otro sitio (conflict): ni se sube ni se borra; con la version que ya conoce (pull) pasaria encima
		if( blocked.exists(rel) ) return Promise.resolve(null);
		if( !WebFs.isFile(p) ) {
			if( known == null ) return Promise.resolve(null);
			return req("DELETE", rel, { "If-Match" : '"' + known + '"' }, null, keepalive).then(function( r ) {
				// 412: cambiado en otro sitio, alli se queda (vuelve aqui en el siguiente pull); el juego ya no lo tiene que mandar
				if( r.status == 204 || r.status == 404 || r.status == 412 ) {
					versions.remove(rel);
					return null;
				}
				if( r.status == 401 ) unauthorized = true;
				pending.set(rel, true);
				throw "DELETE " + r.status;
			});
		}
		var b = WebFs.read(p);
		var lost = unanswered.get(rel);
		var ka = keepalive && b.length < KEEPALIVE_MAX;
		var abort = ka ? null : new js.html.AbortController();
		var mine = { rel : rel, size : b.length, abort : abort };
		inflight = mine;
		return req("PUT", rel, putHeaders(known), body(b), ka, abort).then(function( r ) {
			if( inflight == mine ) inflight = null;
			unanswered.remove(rel);
			if( r.ok ) {
				var v = unquote(r.headers.get("ETag"));
				if( v != null ) versions.set(rel, v);
				return null;
			}
			if( r.status == 412 || r.status == 428 ) return lost != null ? afterLost(rel, lost) : conflict(rel);
			if( r.status == 409 || r.status == 507 || r.status == 413 ) {
				// mas partidas que las permitidas, cuenta llena o archivo demasiado grande: no se reintenta, se avisa (el jugador
				// creeria la partida guardada). Un 413 tambien puede ser de nginx (client_max_body_size, port/eternaltwin/README.md)
				js.Browser.console.error("account: " + rel + " refused (" + r.status + ")");
				if( onRefused != null ) onRefused(rel, r.status);
				return null;
			}
			if( r.status == 401 ) unauthorized = true;
			pending.set(rel, true);
			throw "PUT " + r.status;
		}, function( e : Dynamic ) : Void {
			if( inflight == mine ) inflight = null;
			// sin respuesta (la red): quiza el servidor lo guardo; entonces el 412 del reintento es de esta pestana (afterLost)
			unanswered.set(rel, b);
			throw e;
		});
	}

	/**
	 * 412 despues de una subida sin respuesta (lost): si la cuenta tiene justo eso, la guardo el servidor y el 412 es de esta
	 * pestana: se sigue desde esa version. Si no, se ha guardado en otro sitio (conflict)
	 */
	function afterLost( rel : String, lost : Bytes ) : Promise<Dynamic> {
		return req("GET", rel).then(function( r ) {
			var v = unquote(r.headers.get("ETag"));
			if( !r.ok || v == null ) return conflict(rel);
			return r.arrayBuffer().then(function( a ) : Promise<Dynamic> {
				if( Bytes.ofData(a).compare(lost) != 0 ) return conflict(rel);
				versions.set(rel, v);
				pending.set(rel, true);
				return Promise.resolve(null);
			});
		});
	}

	/**
	 * el archivo ha cambiado en la cuenta desde la version que conoce esta pestana (otra pestana, otro PC): gana la cuenta, se
	 * trae (pull) y lo de aqui se pierde. Con el juego ya en marcha no basta: tiene en memoria lo de antes y lo mandaria en la
	 * siguiente guardada, ya con la version nueva, encima de lo hecho en otro sitio. Ese archivo ya no sale de esta pestana
	 * (blocked) y la pagina ofrece recargar (onConflict). La identidad no: el juego la vuelve a leer y no la reescribe
	 */
	function conflict( rel : String ) : Promise<Dynamic> {
		js.Browser.console.warn("account: " + rel + " changed elsewhere, keeping the account's version");
		versions.remove(rel);
		dropped.set(rel, true);
		if( live && rel != "identite.g55" && !blocked.exists(rel) ) {
			blocked.set(rel, true);
			if( onConflict != null ) onConflict(rel);
		}
		return pull();
	}
}
