import js.lib.Promise;
import js.node.buffer.Buffer;
import Pg;

/** una version de un kube de la galeria: la que manda el jugador (el .kube y la imagen que hizo su editor) */
typedef GalleryVersion = {
	/** pending, approved, refused (la ultima mandada); approved o previous (la otra) */
	var state : String;
	var name : String;
	/** la descripcion que el jugador ha escrito al mandarla (puede estar vacia) */
	var desc : String;
	/** numero de envio de ese kube (1, 2, 3...) */
	var version : Int;
	var sent : Float;
	var size : Int;
	/** hay imagen del otro lado y de abajo (kube_gallery_backs; no la tienen las mandadas antes que ella) */
	var back : Bool;
}

/** un kube de la galeria tal como lo ve el staff */
typedef GalleryEntry = {
	var id : Int;
	var file : String;
	var author : String;
	var etwinId : String;
	var impl : String;
	var likes : Int;
	var withdrawn : Null<Float>;
	var published : Null<Float>;
	var decided : Null<Float>;
	var cur : GalleryVersion;
	var old : Null<GalleryVersion>;
}

/** un kube de la galeria en la pagina publica (la version validada) */
typedef GalleryCard = {
	var id : Int;
	var name : String;
	var author : String;
	var likes : Int;
	var impl : String;
	var desc : String;
	var liked : Bool;
	var mine : Bool;
	/** la version que se ensena: en la direccion de la imagen, para que el navegador no guarde la de antes */
	var version : Int;
}

/** lo que el jugador ve de sus kubes mandados (el editor, por su archivo) */
typedef GalleryMine = {
	var id : Int;
	var file : String;
	var state : String;
	/** hay una version en la pagina publica (la ultima o la de antes, mientras se valida la nueva) */
	var online : Bool;
	var withdrawn : Bool;
	var impl : String;
	var likes : Int;
	/** la descripcion de la ultima version mandada: el editor la propone al mandar otra */
	var desc : String;
	/** sha-256 de la ultima version mandada (en hexadecimal): el editor sabe si el kube ha cambiado desde el envio */
	var hash : String;
}

enum GallerySendResult {
	Sent( mine : GalleryMine );
	/** el mismo .kube y la misma descripcion que la ultima version: nada cambia */
	Unchanged( mine : GalleryMine );
	DailyLimit( max : Int );
}

enum GalleryActionResult {
	Done;
	NotFound;
	/** el jugador ha mandado otra version, la ha retirado, o ya no esta en el estado de la accion */
	Changed;
}

/**
 * La galeria de kubes del juego web (anadido del port): los kubes que los jugadores mandan desde el editor, el staff los valida y
 * los validados salen en la pagina /kubes. De cada kube, dos versiones como mucho: cur, la ultima mandada (pending, approved,
 * refused), y old, la otra: la que sigue en la pagina mientras se valida o se rechaza la nueva (approved), o la de antes, que se
 * guarda para el staff (previous). Una version mas nueva tira la mas vieja. Nada se borra: un kube retirado por su autor o
 * rechazado se queda para el staff. Las tablas las crea PgStore con las demas (SCHEMA, --db-sync).
 */
class KubeGalleryStore {

	/** kubes mandados al dia por cuenta (las nuevas versiones cuentan) */
	public static inline var DAILY = 20;
	/** tamano maximo del .kube y de su imagen */
	public static inline var MAX_KUBE = 64 << 10;
	public static inline var MAX_IMAGE = 384 << 10;
	/** caracteres de la descripcion */
	public static inline var MAX_DESC = 200;
	/** lado maximo de la imagen (la del editor: 412, el doble de su vista previa) */
	public static inline var IMAGE_SIDE = 512;
	public static inline var PAGE = 24;
	public static inline var STAFF_PAGE = 50;
	/** estado de la puesta en el juego: "" (nada dicho), planned, declined, done */
	public static var IMPLS = ["", "planned", "declined", "done"];

	public static var SCHEMA = [
		"CREATE TABLE IF NOT EXISTS kube_gallery (id SERIAL PRIMARY KEY, etwin_id TEXT NOT NULL, file TEXT NOT NULL, author TEXT NOT NULL,"
			+ " impl TEXT NOT NULL DEFAULT '', likes INTEGER NOT NULL DEFAULT 0, withdrawn TIMESTAMPTZ, published TIMESTAMPTZ, decided TIMESTAMPTZ, decided_by TEXT,"
			+ " cur_state TEXT NOT NULL, cur_name TEXT NOT NULL, cur_desc TEXT NOT NULL DEFAULT '', cur_version INTEGER NOT NULL, cur_sent TIMESTAMPTZ NOT NULL, cur_data BYTEA NOT NULL, cur_image BYTEA NOT NULL,"
			+ " old_state TEXT, old_name TEXT, old_desc TEXT, old_version INTEGER, old_sent TIMESTAMPTZ, old_data BYTEA, old_image BYTEA, UNIQUE (etwin_id, file))",
		"CREATE INDEX IF NOT EXISTS kube_gallery_published ON kube_gallery (published)",
		"CREATE TABLE IF NOT EXISTS kube_gallery_likes (kube INTEGER NOT NULL REFERENCES kube_gallery (id), etwin_id TEXT NOT NULL, PRIMARY KEY (kube, etwin_id))",
		"CREATE TABLE IF NOT EXISTS kube_gallery_sends (etwin_id TEXT NOT NULL, day DATE NOT NULL, count INTEGER NOT NULL, PRIMARY KEY (etwin_id, day))",
		// la imagen del otro lado y de abajo de cada version (solo para el staff): aparte, para no cambiar kube_gallery, que ya esta en
		// las bases de los servidores
		"CREATE TABLE IF NOT EXISTS kube_gallery_backs (kube INTEGER NOT NULL REFERENCES kube_gallery (id), version INTEGER NOT NULL, image BYTEA NOT NULL,"
			+ " PRIMARY KEY (kube, version))",
	];
	public static var OBJECTS = ["kube_gallery", "kube_gallery_published", "kube_gallery_likes", "kube_gallery_sends", "kube_gallery_backs"];

	/** en la pagina publica: no retirado, con una version validada (la ultima o la otra) */
	static inline var PUBLIC = "withdrawn IS NULL AND (cur_state = 'approved' OR old_state = 'approved')";
	/** la version publica: la ultima si esta validada, si no la otra */
	static inline var PUB_CUR = "cur_state = 'approved'";

	var pool : PgPool;

	public function new( pool : PgPool ) {
		this.pool = pool;
	}

	static function time( d : Dynamic ) : Null<Float> {
		return d == null ? null : (d : js.lib.Date).getTime();
	}

	static function mineOf( o : Dynamic ) : GalleryMine {
		return { id : o.id, file : o.file, state : o.cur_state, online : o.withdrawn == null && (o.cur_state == "approved" || o.old_state == "approved"),
			withdrawn : o.withdrawn != null, impl : o.impl, likes : o.likes, desc : o.cur_desc, hash : o.hash };
	}

	static inline var MINE_COLS = "id, file, cur_state, cur_desc, old_state, withdrawn, impl, likes, encode(sha256(cur_data), 'hex') AS hash";

	// ---------------------------------------------------------------- pagina publica

	/** los kubes validados: latest (los ultimos publicados), popular (mas likes) o random */
	public function list( view : String, offset : Int, viewer : Null<String> ) : Promise<{ kubes : Array<GalleryCard>, more : Bool }> {
		var order = switch( view ) {
			case "popular": "likes DESC, published DESC, id DESC";
			case "random": "random()";
			default: "published DESC, id DESC";
		}
		if( view == "random" ) offset = 0;
		var sql = "SELECT id, author, likes, impl, CASE WHEN " + PUB_CUR + " THEN cur_name ELSE old_name END AS name,"
			+ " CASE WHEN " + PUB_CUR + " THEN cur_version ELSE old_version END AS version, CASE WHEN " + PUB_CUR + " THEN cur_desc ELSE old_desc END AS about,"
			+ " etwin_id = $1 AS mine, EXISTS (SELECT 1 FROM kube_gallery_likes l WHERE l.kube = g.id AND l.etwin_id = $1) AS liked"
			+ " FROM kube_gallery g WHERE " + PUBLIC + " ORDER BY " + order + " LIMIT " + (PAGE + 1) + " OFFSET $2";
		return pool.query(sql, [viewer == null ? "" : viewer, offset]).then(function( r : PgResult ) {
			var more = r.rows.length > PAGE;
			var kubes = [for( i in 0...Std.int(Math.min(PAGE, r.rows.length)) ) {
				var o = r.rows[i];
				({ id : o.id, name : o.name, author : o.author, likes : o.likes, impl : o.impl, desc : o.about == null ? "" : o.about, liked : viewer != null && o.liked, mine : viewer != null && o.mine,
					version : o.version } : GalleryCard);
			}];
			return { kubes : kubes, more : more };
		});
	}

	/** la imagen (image) o el .kube (data) de la version publica (null: no esta en la pagina) */
	public function publicFile( id : Int, what : String ) : Promise<Null<Buffer>> {
		var col = what == "data" ? "data" : "image";
		return pool.query("SELECT CASE WHEN " + PUB_CUR + " THEN cur_" + col + " ELSE old_" + col + " END AS f FROM kube_gallery WHERE id = $1 AND " + PUBLIC, [id])
			.then(r -> r.rows.length == 0 ? null : (r.rows[0].f : Buffer));
	}

	/** like (on) o no de la cuenta a un kube de la pagina, no suyo; null si no se puede. Los likes que quedan */
	public function like( id : Int, etwinId : String, on : Bool ) : Promise<Null<Int>> {
		return pool.query("SELECT etwin_id, " + PUBLIC + " AS listed FROM kube_gallery WHERE id = $1", [id]).then(function( r : PgResult ) : Promise<Null<Int>> {
			if( r.rows.length == 0 || r.rows[0].etwin_id == etwinId ) return Promise.resolve(null);
			// quitar un like vale aunque el kube ya no este en la pagina; darlo, no
			if( on && r.rows[0].listed != true ) return Promise.resolve(null);
			var sql = on
				? "WITH ch AS (INSERT INTO kube_gallery_likes (kube, etwin_id) VALUES ($1, $2) ON CONFLICT DO NOTHING RETURNING 1)"
					+ " UPDATE kube_gallery SET likes = likes + (SELECT count(*) FROM ch) WHERE id = $1 RETURNING likes"
				: "WITH ch AS (DELETE FROM kube_gallery_likes WHERE kube = $1 AND etwin_id = $2 RETURNING 1)"
					+ " UPDATE kube_gallery SET likes = likes - (SELECT count(*) FROM ch) WHERE id = $1 RETURNING likes";
			return pool.query(sql, [id, etwinId]).then(r -> (r.rows[0].likes : Int));
		});
	}

	// ---------------------------------------------------------------- el jugador

	public function mine( etwinId : String ) : Promise<{ kubes : Array<GalleryMine>, today : Int }> {
		var kubes : Array<GalleryMine> = null;
		return pool.query("SELECT " + MINE_COLS + " FROM kube_gallery WHERE etwin_id = $1 ORDER BY id", [etwinId]).then(function( r : PgResult ) {
			kubes = [for( o in r.rows ) mineOf(o)];
			return pool.query("SELECT count FROM kube_gallery_sends WHERE etwin_id = $1 AND day = CURRENT_DATE", [etwinId]);
		}).then(r -> { kubes : kubes, today : r.rows.length == 0 ? 0 : (r.rows[0].count : Int) });
	}

	/**
	 * El jugador manda su kube (file: su archivo en el editor). La primera vez espera la validacion; despues es una version nueva:
	 * si la ultima estaba validada, se queda en la pagina (old) mientras se valida esta; si no, esta la sustituye. Un kube retirado
	 * vuelve. El mismo .kube con la misma descripcion que la ultima version no cambia nada ni cuenta en el limite del dia
	 */
	public function send( etwinId : String, author : String, file : String, name : String, desc : String, data : Buffer, image : Buffer, back : Null<Buffer> ) : Promise<GallerySendResult> {
		return transaction(function( c : PgClient ) {
			var row : Dynamic = null;
			return c.query("SELECT pg_advisory_xact_lock(55056, hashtext($1))", [etwinId]).then(function(_) {
				return c.query("SELECT " + MINE_COLS + ", cur_version, cur_data FROM kube_gallery WHERE etwin_id = $1 AND file = $2", [etwinId, file]);
			}).then(function( r : PgResult ) {
				row = r.rows.length == 0 ? null : r.rows[0];
				return c.query("SELECT count FROM kube_gallery_sends WHERE etwin_id = $1 AND day = CURRENT_DATE", [etwinId]);
			}).then(function( r : PgResult ) : Promise<GallerySendResult> {
				if( row != null && row.withdrawn == null && row.cur_desc == desc && (row.cur_data : Buffer).equals(data) ) return Promise.resolve(Unchanged(mineOf(row)));
				var today = r.rows.length == 0 ? 0 : (r.rows[0].count : Int);
				if( today >= DAILY ) return Promise.resolve(DailyLimit(DAILY));
				var q = row == null
					? c.query("INSERT INTO kube_gallery (etwin_id, file, author, cur_state, cur_name, cur_desc, cur_version, cur_sent, cur_data, cur_image)"
						+ " VALUES ($1, $2, $3, 'pending', $4, $7, 1, now(), $5, $6) RETURNING " + MINE_COLS, [etwinId, file, author, name, data, image, desc])
					: row.cur_state == "approved"
						? c.query("UPDATE kube_gallery SET old_state = 'approved', old_name = cur_name, old_desc = cur_desc, old_version = cur_version, old_sent = cur_sent, old_data = cur_data, old_image = cur_image,"
							+ " cur_state = 'pending', cur_name = $3, cur_desc = $7, cur_version = cur_version + 1, cur_sent = now(), cur_data = $4, cur_image = $5, author = $6, withdrawn = NULL"
							+ " WHERE id = $1 AND etwin_id = $2 RETURNING " + MINE_COLS, [row.id, etwinId, name, data, image, author, desc])
						: c.query("UPDATE kube_gallery SET cur_state = 'pending', cur_name = $3, cur_desc = $7, cur_version = cur_version + 1, cur_sent = now(), cur_data = $4, cur_image = $5, author = $6, withdrawn = NULL"
							+ " WHERE id = $1 AND etwin_id = $2 RETURNING " + MINE_COLS, [row.id, etwinId, name, data, image, author, desc]);
				var mine : GalleryMine = null;
				return q.then(function( r : PgResult ) {
					mine = mineOf(r.rows[0]);
					return back == null ? Promise.resolve(null) : c.query("INSERT INTO kube_gallery_backs (kube, version, image) SELECT id, cur_version, $2 FROM kube_gallery WHERE id = $1"
						+ " ON CONFLICT (kube, version) DO UPDATE SET image = EXCLUDED.image", [mine.id, back]);
				}).then(function(_) {
					// solo se guardan las de las dos versiones que quedan
					return c.query("DELETE FROM kube_gallery_backs b USING kube_gallery g WHERE b.kube = g.id AND g.id = $1 AND b.version <> g.cur_version"
						+ " AND b.version IS DISTINCT FROM g.old_version", [mine.id]);
				}).then(function(_) {
					// los dias de antes ya no sirven
					return c.query("DELETE FROM kube_gallery_sends WHERE etwin_id = $1 AND day < CURRENT_DATE", [etwinId]);
				}).then(function(_) {
					return c.query("INSERT INTO kube_gallery_sends (etwin_id, day, count) VALUES ($1, CURRENT_DATE, 1)"
						+ " ON CONFLICT (etwin_id, day) DO UPDATE SET count = kube_gallery_sends.count + 1", [etwinId]);
				}).then(_ -> Sent(mine));
			});
		});
	}

	/** el autor retira su kube de la pagina: se queda para el staff (false: no lo tiene) */
	public function withdraw( etwinId : String, file : String ) : Promise<Bool> {
		return pool.query("UPDATE kube_gallery SET withdrawn = COALESCE(withdrawn, now()) WHERE etwin_id = $1 AND file = $2", [etwinId, file]).then(r -> r.rowCount > 0);
	}

	// ---------------------------------------------------------------- staff

	static var ENTRY_COLS = "id, file, author, etwin_id, impl, likes, withdrawn, published, decided, cur_state, cur_name, cur_desc, cur_version, cur_sent,"
		+ " octet_length(cur_data) AS cur_size, old_state, old_name, old_desc, old_version, old_sent, octet_length(old_data) AS old_size,"
		+ " EXISTS (SELECT 1 FROM kube_gallery_backs b WHERE b.kube = kube_gallery.id AND b.version = cur_version) AS cur_back,"
		+ " EXISTS (SELECT 1 FROM kube_gallery_backs b WHERE b.kube = kube_gallery.id AND b.version = old_version) AS old_back";

	static function entryOf( o : Dynamic ) : GalleryEntry {
		return { id : o.id, file : o.file, author : o.author, etwinId : o.etwin_id, impl : o.impl, likes : o.likes, withdrawn : time(o.withdrawn),
			published : time(o.published), decided : time(o.decided),
			cur : { state : o.cur_state, name : o.cur_name, desc : o.cur_desc, version : o.cur_version, sent : time(o.cur_sent), size : o.cur_size, back : o.cur_back },
			old : o.old_state == null ? null : { state : o.old_state, name : o.old_name, desc : o.old_desc == null ? "" : o.old_desc, version : o.old_version, sent : time(o.old_sent), size : o.old_size, back : o.old_back } };
	}

	/** pending (a validar, los mas viejos primero), refused, online (en la pagina) o withdrawn (retirados por su autor) */
	public function staffList( list : String, offset : Int ) : Promise<{ kubes : Array<GalleryEntry>, more : Bool, counts : Dynamic }> {
		var where = switch( list ) {
			case "refused": "withdrawn IS NULL AND cur_state = 'refused' ORDER BY decided DESC, id DESC";
			case "online": PUBLIC + " ORDER BY published DESC, id DESC";
			case "withdrawn": "withdrawn IS NOT NULL ORDER BY withdrawn DESC, id DESC";
			default: "withdrawn IS NULL AND cur_state = 'pending' ORDER BY cur_sent, id";
		}
		var out = null;
		return pool.query("SELECT " + ENTRY_COLS + " FROM kube_gallery WHERE " + where + " LIMIT " + (STAFF_PAGE + 1) + " OFFSET $1", [offset]).then(function( r : PgResult ) {
			out = { kubes : [for( i in 0...Std.int(Math.min(STAFF_PAGE, r.rows.length)) ) entryOf(r.rows[i])], more : r.rows.length > STAFF_PAGE, counts : null };
			return pool.query("SELECT count(*) FILTER (WHERE withdrawn IS NULL AND cur_state = 'pending')::int AS pending,"
				+ " count(*) FILTER (WHERE withdrawn IS NULL AND cur_state = 'refused')::int AS refused,"
				+ " count(*) FILTER (WHERE " + PUBLIC + ")::int AS online, count(*) FILTER (WHERE withdrawn IS NOT NULL)::int AS withdrawn FROM kube_gallery");
		}).then(function( r : PgResult ) {
			out.counts = r.rows[0];
			return out;
		});
	}

	/** una version (cur o old) de un kube: su .kube, su imagen y su archivo; null si no esta */
	public function staffVersion( id : Int, which : String ) : Promise<Null<{ file : String, version : Int, data : Buffer, image : Buffer, back : Null<Buffer> }>> {
		var p = which == "old" ? "g.old_" : "g.cur_";
		return pool.query("SELECT g.file, " + p + "version AS version, " + p + "data AS data, " + p + "image AS image, b.image AS back FROM kube_gallery g"
			+ " LEFT JOIN kube_gallery_backs b ON b.kube = g.id AND b.version = " + p + "version WHERE g.id = $1 AND " + p + "data IS NOT NULL", [id])
			.then(r -> r.rows.length == 0 ? null : { file : r.rows[0].file, version : r.rows[0].version, data : r.rows[0].data, image : r.rows[0].image,
				back : r.rows[0].back });
	}

	/**
	 * Lo que decide el staff sobre la ultima version (la que ha visto: version), por el orden del operador `by`:
	 * - approve (pendiente): sale en la pagina; la que estaba se queda como la de antes;
	 * - refuse (pendiente o validada): fuera de la pagina; si la otra estaba validada, sigue en ella;
	 * - unrefuse (rechazada): vuelve a esperar la validacion.
	 */
	public function decide( id : Int, version : Int, action : String, by : String ) : Promise<GalleryActionResult> {
		var from = switch( action ) {
			case "approve": "cur_state = 'pending'";
			case "refuse": "cur_state IN ('pending', 'approved')";
			case "unrefuse": "cur_state = 'refused'";
			default: throw "unknown action " + action;
		}
		var set = switch( action ) {
			case "approve": "cur_state = 'approved', old_state = CASE WHEN old_state = 'approved' THEN 'previous' ELSE old_state END, published = COALESCE(published, now())";
			case "refuse": "cur_state = 'refused'";
			default: "cur_state = 'pending'";
		}
		return pool.query("UPDATE kube_gallery SET " + set + ", decided = now(), decided_by = $3 WHERE id = $1 AND cur_version = $2 AND withdrawn IS NULL AND " + from,
			[id, version, by]).then(function( r : PgResult ) : Promise<GalleryActionResult> {
			if( r.rowCount > 0 ) return Promise.resolve(Done);
			return pool.query("SELECT 1 FROM kube_gallery WHERE id = $1", [id]).then(r -> r.rows.length == 0 ? NotFound : Changed);
		});
	}

	/** el estado de la puesta en el juego que ven los jugadores (IMPLS) */
	public function setImpl( id : Int, impl : String ) : Promise<GalleryActionResult> {
		return pool.query("UPDATE kube_gallery SET impl = $2 WHERE id = $1", [id, impl]).then(r -> r.rowCount > 0 ? Done : NotFound);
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
