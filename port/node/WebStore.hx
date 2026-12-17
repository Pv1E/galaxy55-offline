import js.lib.Promise;
import js.node.buffer.Buffer;
import Pg;

/** una sesion del juego web: la cuenta de Eternaltwin con la que se entro (NodeHttp, cookie g55_session) */
typedef WebSession = {
	/** id de la cuenta de Eternaltwin (un UUID) */
	var etwinId : String;
	/** nombre de la cuenta en Eternaltwin al entrar */
	var name : String;
	/** cuando se entro y cuando caduca (ms desde 1970) */
	var created : Float;
	var expires : Float;
}

/** un archivo de la cuenta: version = lo que va en ETag e If-Match */
typedef WebFileInfo = {
	var path : String;
	var version : String;
	var size : Int;
	var updated : Float;
	/** hay una version anterior guardada (GET ...?previous) */
	var previous : Bool;
}

/** lo que pide el cliente para escribir o borrar: If-Match ("*" o versiones) e If-None-Match ("*") */
typedef WebFileCondition = {
	var ifMatch : Null<Array<String>>;
	var ifNoneMatch : Bool;
}

enum WebPutResult {
	Saved( info : WebFileInfo, created : Bool );
	/** If-Match o If-None-Match no se cumple: la version que hay (null: no hay archivo) */
	VersionMismatch( current : Null<String> );
	/** el archivo existe y no se ha dicho que version se pisa (If-Match) */
	PreconditionRequired( current : String );
	TooManySaves( max : Int );
	QuotaExceeded( used : Int, quota : Int );
}

enum WebDeleteResult {
	Deleted;
	NotFound;
	VersionMismatch( current : String );
	PreconditionRequired( current : String );
}

/**
 * Las tablas del juego web en PostgreSQL (anadido del port, lote 3): web_sessions (sesiones de las cuentas de Eternaltwin) y
 * web_files (partidas solo, ajustes e identidad de cada cuenta). A diferencia del resto de PgStore no se leen a memoria: cada
 * peticion HTTP consulta la base y espera la respuesta. Las crea PgStore (SCHEMA, --db-sync) con las demas.
 */
class WebStore {

	public static inline var SESSION_DAYS = 30;
	/** tamano maximo de un archivo y de todos los de una cuenta (sin contar las versiones anteriores guardadas) */
	public static inline var MAX_FILE = 2 << 20;
	public static inline var QUOTA = 50 << 20;
	/** partidas solo por cuenta (saves/<id>.g55) */
	public static inline var MAX_SAVES = 3;

	public static var SCHEMA = [
		"CREATE TABLE IF NOT EXISTS web_sessions (token_hash BYTEA PRIMARY KEY, etwin_id TEXT NOT NULL, display TEXT NOT NULL, created TIMESTAMPTZ NOT NULL, expires TIMESTAMPTZ NOT NULL)",
		"CREATE INDEX IF NOT EXISTS web_sessions_expires ON web_sessions (expires)",
		"CREATE TABLE IF NOT EXISTS web_files (etwin_id TEXT NOT NULL, path TEXT NOT NULL, data BYTEA NOT NULL, version BIGINT NOT NULL, updated TIMESTAMPTZ NOT NULL,"
			+ " prev_data BYTEA, prev_version BIGINT, prev_updated TIMESTAMPTZ, PRIMARY KEY (etwin_id, path))",
	];
	public static var OBJECTS = ["web_sessions", "web_sessions_expires", "web_files"];

	/** los unicos archivos que se guardan en la cuenta: los .kube del editor se quedan en el navegador */
	static var SAVE = ~/^saves\/[A-Za-z0-9_\-]{1,64}\.g55$/;
	static var PATHS = [~/^settings\.json$/, ~/^identite\.g55$/];

	var pool : PgQueries;

	public function new( pool : PgQueries ) {
		this.pool = pool;
	}

	/** null si se puede guardar ese archivo en la cuenta; si no, el motivo ("kubes" o "path") */
	public static function refusePath( path : String ) : Null<String> {
		if( path == "kubes" || StringTools.startsWith(path, "kubes/") ) return "kubes";
		if( SAVE.match(path) ) return null;
		for( r in PATHS ) if( r.match(path) ) return null;
		return "path";
	}

	public static inline function isSave( path : String ) return SAVE.match(path);

	static function time( d : Dynamic ) : Float {
		return d == null ? 0 : (d : js.lib.Date).getTime();
	}

	// ---------------------------------------------------------------- sesiones

	/** sha-256 del token de la cookie: la base no guarda el token, asi una copia de la tabla no sirve para entrar */
	public static function hashToken( token : String ) : Buffer {
		return js.node.Crypto.createHash("sha256").update(token).digest();
	}

	public function createSession( token : String, etwinId : String, name : String ) : Promise<WebSession> {
		return pool.query("INSERT INTO web_sessions (token_hash, etwin_id, display, created, expires) VALUES ($1, $2, $3, now(), now() + make_interval(days => $4)) RETURNING created, expires",
			[hashToken(token), etwinId, name, SESSION_DAYS]).then(function( r : PgResult ) : WebSession {
			var o = r.rows[0];
			return { etwinId : etwinId, name : name, created : time(o.created), expires : time(o.expires) };
		});
	}

	/** la sesion de ese token (null: no existe o ha caducado) */
	public function findSession( token : String ) : Promise<Null<WebSession>> {
		return pool.query("SELECT etwin_id, display, created, expires FROM web_sessions WHERE token_hash = $1 AND expires > now()",
			[hashToken(token)]).then(function( r : PgResult ) : Null<WebSession> {
			if( r.rows.length == 0 ) return null;
			var o = r.rows[0];
			return { etwinId : o.etwin_id, name : o.display, created : time(o.created), expires : time(o.expires) };
		});
	}

	/** de esas sesiones (sha-256 de sus tokens en hexadecimal), las que siguen abiertas y sin caducar */
	public function liveSessions( keys : Array<String> ) : Promise<Array<String>> {
		if( keys.length == 0 ) return Promise.resolve([]);
		return pool.query("SELECT encode(token_hash, 'hex') AS k FROM web_sessions WHERE token_hash = ANY(ARRAY(SELECT decode(k, 'hex') FROM unnest($1::text[]) AS k)) AND expires > now()",
			[keys]).then(function( r : PgResult ) return [for( o in r.rows ) (o.k : String)]);
	}

	public function deleteSession( token : String ) : Promise<Dynamic> {
		return pool.query("DELETE FROM web_sessions WHERE token_hash = $1", [hashToken(token)]);
	}

	/** borra las sesiones caducadas; cuantas */
	public function purgeSessions() : Promise<Int> {
		return pool.query("DELETE FROM web_sessions WHERE expires <= now()").then(r -> r.rowCount);
	}

	// ---------------------------------------------------------------- archivos

	public function listFiles( etwinId : String ) : Promise<Array<WebFileInfo>> {
		return pool.query("SELECT path, version::text AS version, octet_length(data) AS size, updated, prev_version IS NOT NULL AS previous FROM web_files WHERE etwin_id = $1 ORDER BY path",
			[etwinId]).then(function( r : PgResult ) {
			return [for( o in r.rows ) ({ path : o.path, version : o.version, size : o.size, updated : time(o.updated), previous : o.previous } : WebFileInfo)];
		});
	}

	/** un archivo (previous: su version anterior); null si no esta */
	public function getFile( etwinId : String, path : String, previous : Bool ) : Promise<Null<{ info : WebFileInfo, data : Buffer }>> {
		var sql = previous
			? "SELECT prev_data AS data, prev_version::text AS version, prev_updated AS updated FROM web_files WHERE etwin_id = $1 AND path = $2 AND prev_version IS NOT NULL"
			: "SELECT data, version::text AS version, updated, prev_version IS NOT NULL AS previous FROM web_files WHERE etwin_id = $1 AND path = $2";
		return pool.query(sql, [etwinId, path]).then(function( r : PgResult ) {
			if( r.rows.length == 0 ) return null;
			var o = r.rows[0];
			var data : Buffer = o.data;
			return { info : ({ path : path, version : o.version, size : data.length, updated : time(o.updated), previous : o.previous == true } : WebFileInfo), data : data };
		});
	}

	static function matches( cond : WebFileCondition, version : String ) : Bool {
		for( v in cond.ifMatch ) if( v == "*" || v == version ) return true;
		return false;
	}

	/**
	 * Escribe un archivo, con la version anterior guardada aparte (la de antes se pierde). Bloquea la cuenta mientras tanto
	 * (pg_advisory_xact_lock): dos pestanas a la vez no pasan las dos el limite de partidas o de espacio.
	 * La version nueva es la hora en ms (o la anterior + 1): un archivo borrado y vuelto a crear nunca vuelve a una version que
	 * otra pestana pueda tener aun
	 */
	public function putFile( etwinId : String, path : String, data : Buffer, cond : WebFileCondition ) : Promise<WebPutResult> {
		return transaction(function( c : PgClient ) {
			return c.query("SELECT pg_advisory_xact_lock(55055, hashtext($1))", [etwinId]).then(function(_) {
				return c.query("SELECT path, version::text AS version, octet_length(data) AS size FROM web_files WHERE etwin_id = $1", [etwinId]);
			}).then(function( r : PgResult ) : Promise<WebPutResult> {
				var current : String = null;
				var used = 0, saves = 0;
				for( o in r.rows ) {
					if( o.path == path ) {
						current = o.version;
						continue;
					}
					used += o.size;
					if( isSave(o.path) ) saves++;
				}
				if( cond.ifMatch != null ) {
					if( current == null || !matches(cond, current) ) return Promise.resolve(WebPutResult.VersionMismatch(current));
				} else if( cond.ifNoneMatch ) {
					if( current != null ) return Promise.resolve(WebPutResult.VersionMismatch(current));
				} else if( current != null )
					return Promise.resolve(WebPutResult.PreconditionRequired(current));
				if( current == null && isSave(path) && saves >= MAX_SAVES ) return Promise.resolve(TooManySaves(MAX_SAVES));
				if( used + data.length > QUOTA ) return Promise.resolve(QuotaExceeded(used, QUOTA));
				var now = Date.now().getTime();
				var version = current == null ? now : Math.max(Std.parseFloat(current) + 1, now);
				var v = Std.string(Math.ffloor(version));
				var q = current == null
					? c.query("INSERT INTO web_files (etwin_id, path, data, version, updated) VALUES ($1, $2, $3, $4::bigint, now()) RETURNING updated", [etwinId, path, data, v])
					: c.query("UPDATE web_files SET prev_data = data, prev_version = version, prev_updated = updated, data = $3, version = $4::bigint, updated = now()"
						+ " WHERE etwin_id = $1 AND path = $2 RETURNING updated", [etwinId, path, data, v]);
				return q.then(function( r : PgResult ) {
					return Saved({ path : path, version : v, size : data.length, updated : time(r.rows[0].updated), previous : current != null }, current == null);
				});
			});
		});
	}

	/** borra un archivo y su version anterior; If-Match obligatorio ("*": la que haya). Con el mismo bloqueo que putFile */
	public function deleteFile( etwinId : String, path : String, cond : WebFileCondition ) : Promise<WebDeleteResult> {
		return transaction(function( c : PgClient ) {
			return c.query("SELECT pg_advisory_xact_lock(55055, hashtext($1))", [etwinId]).then(function(_) {
				return c.query("SELECT version::text AS version FROM web_files WHERE etwin_id = $1 AND path = $2", [etwinId, path]);
			}).then(function( r : PgResult ) : Promise<WebDeleteResult> {
				if( r.rows.length == 0 ) return Promise.resolve(WebDeleteResult.NotFound);
				var current : String = r.rows[0].version;
				if( cond.ifMatch == null ) return Promise.resolve(WebDeleteResult.PreconditionRequired(current));
				if( !matches(cond, current) ) return Promise.resolve(WebDeleteResult.VersionMismatch(current));
				return c.query("DELETE FROM web_files WHERE etwin_id = $1 AND path = $2", [etwinId, path]).then(_ -> WebDeleteResult.Deleted);
			});
		});
	}

	/** f dentro de BEGIN/COMMIT (ROLLBACK si falla) con una conexion del grupo */
	function transaction<T>( f : PgClient -> Promise<T> ) : Promise<T> {
		return pool.connect().then(function( c : PgClient ) {
			var result : T = null;
			return c.query("BEGIN").then(_ -> f(c)).then(function( v : T ) {
				result = v;
				return c.query("COMMIT");
			}).then(function(_) {
				c.release();
				return result;
			}, function( e : Dynamic ) : Promise<T> {
				return c.query("ROLLBACK").then(function(_) {
					c.release();
					return Promise.reject(e);
				}, function(_) {
					c.release(e);
					return Promise.reject(e);
				});
			});
		});
	}
}
