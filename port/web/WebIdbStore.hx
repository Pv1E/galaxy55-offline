import haxe.io.Bytes;
import WebFs.WebFsChange;

/**
 * Almacen de WebFs en IndexedDB (anadido del port, solo en el build web): guarda los archivos de una carpeta de /data en el
 * navegador. open los carga todos en WebFs antes de arrancar el juego; despues, cada cambio de onChange se apunta y sale en
 * una transaccion unos instantes mas tarde (flush la adelanta: al ocultar o cerrar la pagina). Lo que no se ha podido escribir
 * se queda pendiente y se reintenta. Los kubes del editor solo viven aqui: con uno, se pide al navegador que no borre lo del
 * sitio cuando le falte espacio (askPersist).
 */
class WebIdbStore {

	static inline var STORE = "files";

	var db : js.html.idb.Database;
	var root : String;
	var accept : String -> Bool;
	var pending = new Map<String, Bool>();
	var timer : haxe.Timer;
	public var busy(default, null) = false;
	/** la transaccion en curso (flush la devuelve: WebTabLock espera a que este escrita) */
	var writing : js.lib.Promise<Dynamic> = js.lib.Promise.resolve(null);
	/** otra pestana juega ahora (WebTabLock): esta ya no escribe nada */
	var stopped = false;
	static var persistAsked = false;

	function new( root : String, accept : String -> Bool ) {
		this.root = WebFs.norm(root);
		this.accept = accept;
	}

	/**
	 * abre la base dbName (una por cuenta de Eternaltwin: dos cuentas en el mismo navegador no ven sus archivos) y carga en WebFs
	 * lo guardado bajo root; accept elige que rutas guarda este almacen
	 */
	public static function open( dbName : String, root : String, ?accept : String -> Bool ) : js.lib.Promise<WebIdbStore> {
		var st = new WebIdbStore(root, accept != null ? accept : function( _ ) return true);
		return new js.lib.Promise(function( resolve, reject ) {
			var req = js.Browser.window.indexedDB.open(dbName, 1);
			req.onupgradeneeded = function( _ ) {
				var d : js.html.idb.Database = req.result;
				if( !d.objectStoreNames.contains(STORE) ) d.createObjectStore(STORE);
			};
			req.onerror = function( _ ) reject("IndexedDB: " + Std.string(req.error));
			req.onsuccess = function( _ ) {
				st.db = req.result;
				st.loadAll(function() {
					WebFs.onChange.push(st.changed);
					resolve(st);
				}, reject);
			};
		});
	}

	function mine( p : String ) : Bool return StringTools.startsWith(p, root + "/") && accept(p);

	function loadAll( done : Void -> Void, fail : Dynamic -> Void ) {
		var tx = db.transaction(STORE, READONLY);
		var cur = tx.objectStore(STORE).openCursor();
		cur.onsuccess = function( _ ) {
			var c : js.html.idb.CursorWithValue = cur.result;
			if( c == null ) {
				done();
				return;
			}
			var k : String = c.key;
			if( mine(k) && c.value != null && c.value.data != null ) {
				WebFs.load(k, Bytes.ofData(c.value.data), c.value.mtime);
				if( isKube(k) ) askPersist();
			}
			c.continue_();
		};
		cur.onerror = function( _ ) fail("IndexedDB: " + Std.string(cur.error));
	}

	function changed( c : WebFsChange ) {
		var p = switch( c ) { case FWrite(p), FDelete(p): p; };
		if( stopped || !mine(p) ) return;
		if( isKube(p) && c.match(FWrite(_)) ) askPersist();
		pending.set(p, true);
		if( timer == null ) timer = haxe.Timer.delay(flush, 300);
	}

	static function isKube( p : String ) return StringTools.endsWith(p.toLowerCase(), ".kube");

	/**
	 * un kube del editor (solo vive en este navegador): se pide una vez que el navegador no borre los datos del sitio cuando le
	 * falte espacio (Chrome lo decide solo; Firefox se lo pregunta al jugador, solo a quien tiene kubes)
	 */
	static function askPersist() {
		if( persistAsked ) return;
		persistAsked = true;
		var sm : Dynamic = (js.Browser.navigator : Dynamic).storage;
		if( sm == null || sm.persist == null ) return;
		var p : js.lib.Promise<Bool> = sm.persisted();
		p.then(function( done ) return done ? js.lib.Promise.resolve(true) : (sm.persist() : js.lib.Promise<Bool>)).then(function( ok ) {
			Sys.println("IndexedDB: " + (ok ? "persistent" : "persistence refused"));
			return null;
		}).catchError(function( _ ) {});
	}

	/** otra pestana juega ahora (WebTabLock): nada mas se escribe desde esta */
	public function stop() {
		stopped = true;
		pending = new Map();
		if( timer != null ) {
			timer.stop();
			timer = null;
		}
	}

	/** escribe ya lo pendiente (una transaccion); se resuelve cuando esta escrita (true) o ha fallado (false: queda pendiente) */
	public function flush() : js.lib.Promise<Dynamic> {
		if( timer != null ) {
			timer.stop();
			timer = null;
		}
		var paths = [for( p in pending.keys() ) p];
		if( stopped || paths.length == 0 ) return writing;
		// sin escribir (error, o abort: espacio lleno, base cerrada): vuelven a lo pendiente y se reintenta
		var failed = false;
		var done : Dynamic -> Void = null;
		writing = new js.lib.Promise(function( resolve, _ ) done = resolve);
		function fail( e : Dynamic ) {
			if( failed ) return;
			failed = true;
			busy = false;
			for( p in paths ) pending.set(p, true);
			js.Browser.console.error("IndexedDB: " + Std.string(e));
			if( timer == null && !stopped ) timer = haxe.Timer.delay(flush, 2000);
			done(false);
		}
		pending = new Map();
		busy = true;
		var tx = try db.transaction(STORE, READWRITE) catch( e : Dynamic ) {
			fail(e);
			return writing;
		}
		tx.oncomplete = function( _ ) {
			busy = false;
			done(true);
		};
		tx.onerror = function( _ ) fail(tx.error);
		tx.onabort = function( _ ) fail(tx.error != null ? tx.error : "transaction aborted");
		try {
			var os = tx.objectStore(STORE);
			for( p in paths ) {
				if( WebFs.isFile(p) ) {
					var b = WebFs.read(p);
					// una copia exacta: el ArrayBuffer de unos Bytes puede ser mas largo que ellos
					var data = b.getData().slice(0, b.length);
					os.put({ data : data, mtime : WebFs.mtime(p) }, p);
				} else
					os.delete(p);
			}
		} catch( e : Dynamic ) {
			try tx.abort() catch( _ : Dynamic ) {}
			fail(e);
		}
		return writing;
	}
}
