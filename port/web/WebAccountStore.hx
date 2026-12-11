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
 * en el servidor entretanto (otro PC: 412), gana el del servidor.
 */
class WebAccountStore {

	/** la carpeta de datos del juego (Settings.dir() en el navegador) */
	public static inline var ROOT = "/data/Galaxy55";
	/** versiones conocidas y cambios sin subir, en la copia del navegador */
	static inline var META = "/data/account.json";
	static var SAVE = ~/^saves\/[A-Za-z0-9_\-]{1,64}\.g55$/;

	var versions = new Map<String, String>();
	var pending = new Map<String, Bool>();
	var timer : haxe.Timer;
	var uploading = false;
	/** la subida en curso (flush la espera) */
	var current : Promise<Dynamic> = Promise.resolve(null);
	/** escribiendo en WebFs lo que viene de la cuenta: no es un cambio que subir */
	var applying = false;
	/** la sesion ya no vale (401): no se reintenta, lo pendiente sube en la siguiente visita */
	var unauthorized = false;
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
		var st = new WebAccountStore();
		st.readMeta();
		return st.pushPending().then(function( _ ) return st.pull()).then(function( _ ) {
			WebFs.onChange.push(st.changed);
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

	static function req( method : String, rel : Null<String>, ?headers : Dynamic, ?body : Dynamic, keepalive = false ) : Promise<js.html.Response> {
		var init : Dynamic = { method : method, credentials : "same-origin", cache : "no-store" };
		if( headers != null ) init.headers = headers;
		if( body != null ) init.body = body;
		if( keepalive ) init.keepalive = true;
		return js.Browser.window.fetch(rel == null ? "/api/files" : url(rel), init);
	}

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
						// write (no load): la copia del navegador (WebIdbStore) se queda con ella; no se vuelve a subir
						apply(() -> WebFs.write(ROOT + "/" + rel, Bytes.ofData(a), f.updated));
						versions.set(rel, v != null ? v : ver);
						return null;
					});
				}));
			}
			// borrados en otro sitio: fuera de la copia del navegador (si no hay cambios suyos sin subir)
			for( p in WebFs.list(ROOT) ) {
				var rel = accountPath(p);
				if( rel != null && !seen.exists(rel) && !pending.exists(rel) && versions.exists(rel) ) {
					apply(() -> WebFs.deleteFile(p));
					versions.remove(rel);
				}
			}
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
		if( applying ) return;
		var p = switch( c ) { case FWrite(p), FDelete(p): p; };
		var rel = accountPath(p);
		if( rel == null ) return;
		pending.set(rel, true);
		writeMeta();
		schedule(800);
	}

	function schedule( ms : Int ) {
		if( unauthorized ) return;
		if( onBusy != null ) onBusy(true);
		if( timer != null || uploading ) return;
		timer = haxe.Timer.delay(function() {
			timer = null;
			pushPending();
		}, ms);
	}

	/**
	 * sube ya lo pendiente (al ocultar la pagina: keepalive; al desconectarse: se espera, sin keepalive para los grandes); si ya
	 * estaba subiendo, despues de esa subida
	 */
	public function flush( keepalive = true ) : Promise<Dynamic> {
		if( timer != null ) {
			timer.stop();
			timer = null;
		}
		if( uploading ) return current.then(function( _ ) return flush(keepalive));
		return pushPending(keepalive);
	}

	/** sube o borra en la cuenta cada archivo pendiente, uno tras otro; lo que falla por la red sigue pendiente */
	function pushPending( keepalive = false ) : Promise<Dynamic> {
		if( uploading ) return Promise.resolve(null);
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
		var p = ROOT + "/" + rel;
		var known = versions.get(rel);
		// lo que se sube es lo que hay ahora: si vuelve a cambiar mientras sube, se apunta otra vez
		pending.remove(rel);
		if( !WebFs.isFile(p) ) {
			if( known == null ) return Promise.resolve(null);
			return req("DELETE", rel, { "If-Match" : '"' + known + '"' }, null, keepalive).then(function( r ) {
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
		var headers : Dynamic = known == null ? { "If-None-Match" : "*" } : { "If-Match" : '"' + known + '"' };
		Reflect.setField(headers, "Content-Type", "application/octet-stream");
		return req("PUT", rel, headers, new js.lib.Uint8Array(b.getData(), 0, b.length), keepalive && b.length < 60000).then(function( r ) {
			if( r.ok ) {
				var v = unquote(r.headers.get("ETag"));
				if( v != null ) versions.set(rel, v);
				return null;
			}
			if( r.status == 412 || r.status == 428 ) {
				// cambiado en otro sitio: gana la cuenta (se trae en el siguiente pull); la copia de aqui se pierde
				js.Browser.console.warn("account: " + rel + " changed elsewhere, keeping the account's version");
				versions.remove(rel);
				return pull();
			}
			if( r.status == 409 || r.status == 507 || r.status == 413 ) {
				// mas partidas que las permitidas, cuenta llena o archivo demasiado grande: no se reintenta
				js.Browser.console.error("account: " + rel + " refused (" + r.status + ")");
				return null;
			}
			if( r.status == 401 ) unauthorized = true;
			pending.set(rel, true);
			throw "PUT " + r.status;
		});
	}
}
