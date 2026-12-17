import js.lib.Promise;
import Pg;

/**
 * El grupo de PostgreSQL visto desde las paginas (WebStore, KubeGalleryStore), anadido del port: como mucho `max` consultas o
 * transacciones a la vez; las demas esperan su turno en orden, `queueMax` como mucho y `waitMs` como mucho cada una, y si no
 * fallan con BUSY (las paginas contestan 503). El juego (PgStore) usa el mismo grupo: con 2 de sus 4 conexiones para las
 * paginas, al juego siempre le quedan 2 (escribe una transaccion detras de otra y relee server_files cada 2 s). Antes, un aluvion
 * de peticiones ocupaba las 4 y las escrituras del juego esperaban detras de todas.
 */
class PgGate {

	public static inline var BUSY = "G55_WEB_DB_BUSY";

	var pool : PgPool;
	var max : Int;
	var queueMax : Int;
	var waitMs : Int;
	/** consultas o transacciones de las paginas en curso */
	var running = 0;
	var queue = new Array<{ go : Void -> Void }>();

	public function new( pool : PgPool, max : Int, queueMax : Int, waitMs : Int ) {
		this.pool = pool;
		this.max = max;
		this.queueMax = queueMax;
		this.waitMs = waitMs;
	}

	/** el error de una consulta que no ha tenido sitio (las paginas contestan 503) */
	public static function isBusy( e : Dynamic ) : Bool {
		return e != null && e.code == BUSY;
	}

	static function busy() : Dynamic {
		return { code : BUSY, message : "the database is busy with other web requests" };
	}

	/** un sitio para una consulta: ya, o cuando acabe una de las que van delante */
	function enter() : Promise<Dynamic> {
		if( running < max ) {
			running++;
			return Promise.resolve(null);
		}
		if( queue.length >= queueMax ) return Promise.reject(busy());
		return new Promise(function( resolve, reject ) {
			var w = { go : null };
			var timer = js.Node.setTimeout(function() {
				queue.remove(w);
				reject(busy());
			}, waitMs);
			w.go = function() {
				js.Node.clearTimeout(timer);
				resolve(null);
			};
			queue.push(w);
		});
	}

	/** el sitio pasa a la siguiente que espera, o queda libre */
	function leave() {
		var w = queue.shift();
		if( w != null ) w.go() else running--;
	}

	public function query( text : String, ?values : Array<Dynamic> ) : Promise<PgResult> {
		return enter().then(function( _ ) {
			return pool.query(text, values).then(function( r : PgResult ) {
				leave();
				return r;
			}, function( e : Dynamic ) : Promise<PgResult> {
				leave();
				return Promise.reject(e);
			});
		});
	}

	/** una conexion para una transaccion: su sitio se suelta con release */
	public function connect() : Promise<PgClient> {
		return enter().then(function( _ ) {
			return pool.connect().then(function( c : PgClient ) : PgClient {
				var released = false;
				var o : Dynamic = {
					query : function( text : String, ?values : Array<Dynamic> ) return c.query(text, values),
					release : function( ?err : Dynamic ) {
						if( released ) return;
						released = true;
						c.release(err);
						leave();
					},
				};
				return cast o;
			}, function( e : Dynamic ) : Promise<PgClient> {
				leave();
				return Promise.reject(e);
			});
		});
	}
}
