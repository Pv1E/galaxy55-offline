import haxe.io.Bytes;
import haxe.Constraints.IMap;
import js.lib.Promise;
import js.node.buffer.Buffer;
import ServerDb.PlanetRow;
import ServerDb.PlayerRow;
import Pg;

private typedef PgOp = { sql : String, values : Array<Dynamic> };
private typedef PgBatch = { ops : Array<PgOp>, files : Array<String> };
private typedef PlayerFull = { row : PlayerRow, pub : String };

/**
 * La base del servidor de Eternaltwin (Node): PostgreSQL, sin ningun archivo. Al arrancar se lee todo a memoria (open); el
 * servidor lee siempre de ahi, sin esperar, como con SQLite. Cada transaccion (begin/commit de ServerDb) se escribe despues, en
 * orden, como una transaccion de PostgreSQL; sin conexion se guarda y se vuelve a intentar (todas las ordenes se pueden repetir:
 * INSERT ... ON CONFLICT, UPDATE, DELETE). rollback deshace tambien lo de la memoria.
 * Tambien guarda lo que el servidor de HashLink tiene en su carpeta (ServerFiles: opciones, clave del servidor, gestionnaires,
 * prohibidos, derechos, numeros de los kubes) en la tabla server_files, y los .kube del editor en la tabla kubes. server_files se
 * vuelve a leer cada 2 s: se puede editar a mano (UPDATE) como los archivos de la carpeta del servidor dedicado.
 * Crea tambien las tablas del juego web (WebStore: sesiones y archivos de las cuentas; KubeGalleryStore: la galeria de kubes), que
 * no se leen a memoria.
 */
class PgStore implements ServerStore {

	/** la base abierta (ServerFiles y ServerKubes la usan en lugar de la carpeta del servidor) */
	public static var current(default, null) : PgStore;

	static var SCHEMA = [
		"CREATE TABLE IF NOT EXISTS meta (k TEXT PRIMARY KEY, v TEXT)",
		"CREATE TABLE IF NOT EXISTS players (uid TEXT PRIMARY KEY, pseudo TEXT NOT NULL, display TEXT NOT NULL, created DOUBLE PRECISION NOT NULL, last DOUBLE PRECISION NOT NULL, record TEXT NOT NULL DEFAULT '', pub TEXT NOT NULL UNIQUE)",
		"CREATE TABLE IF NOT EXISTS identities (kind TEXT NOT NULL, value TEXT NOT NULL, uid TEXT NOT NULL, PRIMARY KEY (kind, value))",
		"CREATE INDEX IF NOT EXISTS identities_uid ON identities (uid)",
		"CREATE TABLE IF NOT EXISTS planets (gkey TEXT PRIMARY KEY, owner TEXT NOT NULL, galaxy TEXT NOT NULL, pid INTEGER NOT NULL, seed INTEGER NOT NULL, biome TEXT NOT NULL, size INTEGER NOT NULL, gen INTEGER NOT NULL, ship_at TEXT NOT NULL DEFAULT '', access TEXT NOT NULL DEFAULT '', events TEXT NOT NULL DEFAULT '')",
		"CREATE TABLE IF NOT EXISTS planet_edits (gkey TEXT NOT NULL, chunk INTEGER NOT NULL, data BYTEA NOT NULL, PRIMARY KEY (gkey, chunk))",
		"CREATE TABLE IF NOT EXISTS planet_chests (gkey TEXT NOT NULL, ckey TEXT NOT NULL, data TEXT NOT NULL, PRIMARY KEY (gkey, ckey))",
		"CREATE TABLE IF NOT EXISTS planet_loot (gkey TEXT NOT NULL, id INTEGER NOT NULL, data TEXT NOT NULL, PRIMARY KEY (gkey, id))",
		"CREATE TABLE IF NOT EXISTS planet_signs (gkey TEXT NOT NULL, skey TEXT NOT NULL, data TEXT NOT NULL, PRIMARY KEY (gkey, skey))",
		"CREATE TABLE IF NOT EXISTS server_files (name TEXT PRIMARY KEY, content TEXT NOT NULL)",
		"CREATE TABLE IF NOT EXISTS kubes (id TEXT PRIMARY KEY, data BYTEA NOT NULL)",
	];
	/** las tablas e indices que crea SCHEMA */
	static var OBJECTS = ["meta", "players", "identities", "identities_uid", "planets", "planet_edits", "planet_chests", "planet_loot", "planet_signs", "server_files", "kubes"];

	/** el grupo de conexiones (WebStore consulta con el sus tablas, sin pasar por la memoria) */
	public var pool(default, null) : PgPool;
	var log : String -> Void;

	var metas = new Map<String, String>();
	var identities = new Map<String, String>();
	var players = new Map<String, PlayerFull>();
	var playerOrder = new Array<String>();
	var pubs = new Map<String, String>();
	var planets = new Map<String, PlanetRow>();
	var planetOrder = new Array<String>();
	var edits = new Map<String, Map<Int, Bytes>>();
	var chests = new Map<String, Map<String, String>>();
	var loot = new Map<String, Map<Int, String>>();
	var signs = new Map<String, Map<String, String>>();
	var files = new Map<String, String>();
	/** los .kube de la tabla kubes (id = nombre sin .kube), por orden de nombre */
	public var kubes(default, null) = new Array<{ id : String, data : Bytes }>();

	/** la transaccion abierta (null: ninguna; lo de fuera se escribe solo) y lo que la deshace en memoria */
	var tx : Array<PgOp>;
	var undo : Array<Void -> Void>;
	var queue = new Array<PgBatch>();
	var writing = false;
	var waiting = false;
	var failing = false;
	var retryDelay = 0.;
	/** escrituras de server_files aun sin confirmar: la relectura no las pisa */
	var filesPending = new Map<String, Int>();
	var refreshing = false;
	var refreshTimer : js.node.Timers.Timeout;
	var drained : Void -> Void;
	public var closed(default, null) = false;

	function new( pool : PgPool, log : String -> Void ) {
		this.pool = pool;
		this.log = log;
	}

	/**
	 * Abre la base (config: la de pg.Pool; null = las variables PGHOST, PGUSER, PGPASSWORD, PGDATABASE...), crea las tablas que
	 * falten y lo lee todo. Con todas ya creadas no se toca el esquema: el rol puede ser uno sin derecho a crear tablas (Katal, en
	 * Eternaltwin: las crea antes `--db-sync` con el rol admin; el servidor va con el rol main)
	 */
	public static function open( config : Dynamic, schema : Null<String>, log : String -> Void ) : Promise<PgStore> {
		var pool = newPool(config, schema, log);
		if( pool == null ) return Promise.reject("invalid schema name: " + schema);
		var s = new PgStore(pool, log);
		return ensureTables(pool, schema, log).then(_ -> s.load()).then(function(_) {
			current = s;
			s.refreshTimer = js.Node.setInterval(s.refreshFiles, 2000);
			return s;
		});
	}

	/** `--db-sync`: crea las tablas que falten y cierra; lo que Katal lanza en cada despliegue con el rol admin (katal:db:sync) */
	public static function sync( config : Dynamic, schema : Null<String>, log : String -> Void ) : Promise<Dynamic> {
		var pool = newPool(config, schema, log);
		if( pool == null ) return Promise.reject("invalid schema name: " + schema);
		return ensureTables(pool, schema, log).then(function( created : Bool ) {
			if( !created ) log("database: all the tables are there");
			return pool.end();
		});
	}

	static function newPool( config : Dynamic, schema : Null<String>, log : String -> Void ) : PgPool {
		if( schema != null ) {
			if( !~/^[a-z_][a-z0-9_]{0,62}$/.match(schema) ) return null;
			// todas las conexiones con las tablas de ese esquema
			config.options = "-c search_path=" + schema;
		}
		var pool = new PgPool(config);
		pool.on("error", function(e) log("database: idle connection lost (" + message(e) + ")"));
		return pool;
	}

	/** crea el esquema y las tablas que falten (true: habia que crear algo) */
	static function ensureTables( pool : PgPool, schema : Null<String>, log : String -> Void ) : Promise<Bool> {
		var missing : Array<String> = null;
		var schemaMissing = false;
		return pool.query("SELECT n.nspname, c.relname FROM pg_namespace n LEFT JOIN pg_class c ON c.relnamespace = n.oid WHERE n.nspname = COALESCE($1::text, current_schema())",
			[schema]).then(function( r : PgResult ) : Promise<Dynamic> {
			var found = new Map<String, Bool>();
			for( o in r.rows ) if( o.relname != null ) found.set(o.relname, true);
			schemaMissing = r.rows.length == 0;
			missing = [for( n in OBJECTS.concat(WebStore.OBJECTS).concat(KubeGalleryStore.OBJECTS) ) if( !found.exists(n) ) n];
			if( missing.length == 0 ) return Promise.resolve(null);
			log("database: creating " + (schemaMissing && schema != null ? "the schema " + schema + ", " : "") + missing.join(", "));
			var p : Promise<Dynamic> = Promise.resolve(null);
			if( schemaMissing && schema != null ) p = p.then(_ -> pool.query("CREATE SCHEMA IF NOT EXISTS " + schema));
			for( sql in SCHEMA.concat(WebStore.SCHEMA).concat(KubeGalleryStore.SCHEMA) ) p = p.then(_ -> pool.query(sql));
			return p;
		}).then(_ -> missing.length > 0, function( e : Dynamic ) : Promise<Bool> {
			// 42501: sin derecho a crear (el rol main de Katal)
			if( missing != null && e != null && e.code == "42501" )
				return Promise.reject("the tables " + missing.join(", ") + " are missing and this database role cannot create them ("
					+ message(e) + "): run `node build/server.js --db-sync` first with the owner of the schema (Katal: katal:db:sync)");
			return Promise.reject(e);
		});
	}

	function load() : Promise<Dynamic> {
		return pool.query("SELECT k, v FROM meta").then(function(r) {
			for( o in r.rows ) metas.set(o.k, o.v);
			return pool.query("SELECT kind, value, uid FROM identities");
		}).then(function(r) {
			for( o in r.rows ) identities.set(idKey(o.kind, o.value), o.uid);
			return pool.query("SELECT uid, pseudo, display, created, last, record, pub FROM players ORDER BY created, uid");
		}).then(function(r) {
			for( o in r.rows ) {
				var p : PlayerFull = { row : { uid : o.uid, pseudo : o.pseudo, display : o.display, created : o.created, last : o.last, record : o.record }, pub : o.pub };
				players.set(p.row.uid, p);
				playerOrder.push(p.row.uid);
				pubs.set(p.pub, p.row.uid);
			}
			return pool.query("SELECT gkey, owner, galaxy, pid, seed, biome, size, gen, ship_at, access, events FROM planets ORDER BY gkey");
		}).then(function(r) {
			for( o in r.rows ) {
				var p : PlanetRow = { gkey : o.gkey, owner : o.owner, galaxy : o.galaxy, pid : o.pid, seed : o.seed, biome : o.biome, size : o.size, gen : o.gen,
					shipAt : o.ship_at, access : o.access, events : o.events };
				planets.set(p.gkey, p);
				planetOrder.push(p.gkey);
			}
			return pool.query("SELECT gkey, chunk, data FROM planet_edits");
		}).then(function(r) {
			for( o in r.rows ) editsOf(o.gkey).set(o.chunk, (o.data : Buffer).hxToBytes());
			return pool.query("SELECT gkey, ckey, data FROM planet_chests");
		}).then(function(r) {
			for( o in r.rows ) chestsOf(o.gkey).set(o.ckey, o.data);
			return pool.query("SELECT gkey, id, data FROM planet_loot");
		}).then(function(r) {
			for( o in r.rows ) lootOf(o.gkey).set(o.id, o.data);
			return pool.query("SELECT gkey, skey, data FROM planet_signs");
		}).then(function(r) {
			for( o in r.rows ) signsOf(o.gkey).set(o.skey, o.data);
			return pool.query("SELECT name, content FROM server_files");
		}).then(function(r) {
			for( o in r.rows ) files.set(o.name, o.content);
			return pool.query("SELECT id, data FROM kubes ORDER BY id");
		}).then(function(r) {
			for( o in r.rows ) kubes.push({ id : o.id, data : (o.data : Buffer).hxToBytes() });
			return null;
		});
	}

	/** cuanto hay en memoria, para el registro del arranque */
	public function summary() : String {
		var n = 0;
		for( m in edits ) for( _ in m ) n++;
		return playerOrder.length + " players, " + planetOrder.length + " planets, " + n + " terrain chunks, " + kubes.length + " editor kubes";
	}

	static inline function idKey( kind : String, value : String ) return kind + "\n" + value;

	function editsOf( gkey : String ) : Map<Int, Bytes> {
		var m = edits.get(gkey);
		if( m == null ) {
			m = new Map();
			edits.set(gkey, m);
			if( undo != null ) undo.push(() -> edits.remove(gkey));
		}
		return m;
	}

	function chestsOf( gkey : String ) : Map<String, String> {
		var m = chests.get(gkey);
		if( m == null ) {
			m = new Map();
			chests.set(gkey, m);
			if( undo != null ) undo.push(() -> chests.remove(gkey));
		}
		return m;
	}

	function signsOf( gkey : String ) : Map<String, String> {
		var m = signs.get(gkey);
		if( m == null ) {
			m = new Map();
			signs.set(gkey, m);
			if( undo != null ) undo.push(() -> signs.remove(gkey));
		}
		return m;
	}

	function lootOf( gkey : String ) : Map<Int, String> {
		var m = loot.get(gkey);
		if( m == null ) {
			m = new Map();
			loot.set(gkey, m);
			if( undo != null ) undo.push(() -> loot.remove(gkey));
		}
		return m;
	}

	// ---------------------------------------------------------------- transacciones

	public function begin() {
		tx = [];
		undo = [];
	}

	public function commit() {
		if( tx != null && tx.length > 0 ) enqueue({ ops : tx, files : [] });
		tx = null;
		undo = null;
	}

	public function rollback() {
		if( undo != null ) {
			var i = undo.length;
			while( i-- > 0 ) undo[i]();
		}
		tx = null;
		undo = null;
	}

	public function close() {
		commit();
		closed = true;
	}

	/** una orden: en la transaccion abierta o, sin ella, sola */
	function op( sql : String, values : Array<Dynamic> ) {
		if( tx != null ) tx.push({ sql : sql, values : values });
		else enqueue({ ops : [{ sql : sql, values : values }], files : [] });
	}

	function setIn<K, V>( m : IMap<K, V>, k : K, v : Null<V> ) {
		var had = m.exists(k), old = m.get(k);
		if( undo != null ) undo.push(function() if( had ) m.set(k, old) else m.remove(k));
		if( v == null ) m.remove(k) else m.set(k, v);
	}

	/** k al final de order (como INSERT OR REPLACE en SQLite) o fuera (null) */
	function moveLast( order : Array<String>, k : String, keep : Bool ) {
		var before = order.copy();
		if( undo != null ) undo.push(function() {
			order.splice(0, order.length);
			for( v in before ) order.push(v);
		});
		order.remove(k);
		if( keep ) order.push(k);
	}

	// ---------------------------------------------------------------- escritura en PostgreSQL

	function enqueue( b : PgBatch ) {
		queue.push(b);
		pumpWrites();
	}

	function pumpWrites() {
		if( writing || waiting || queue.length == 0 ) return;
		writing = true;
		var b = queue[0];
		runBatch(b).then(function(_) {
			writing = false;
			queue.shift();
			done(b);
			if( failing ) {
				log("database: writing again (" + queue.length + " transaction(s) left)");
				failing = false;
			}
			retryDelay = 0;
			pumpWrites();
			checkDrained();
		}, function(e) {
			writing = false;
			if( retryable(e) ) {
				retryDelay = retryDelay <= 0 ? 1 : Math.min(30, retryDelay * 2);
				if( !failing ) log("database unreachable (" + message(e) + "): " + queue.length + " transaction(s) kept in memory, retrying");
				failing = true;
				waiting = true;
				js.Node.setTimeout(function() {
					waiting = false;
					pumpWrites();
				}, Std.int(retryDelay * 1000));
				return;
			}
			queue.shift();
			done(b);
			log("database error, transaction dropped (" + message(e) + "): " + [for( o in b.ops ) o.sql.split(" (")[0]].join("; "));
			pumpWrites();
			checkDrained();
		});
	}

	function done( b : PgBatch ) {
		for( f in b.files ) {
			var n = filesPending.get(f) - 1;
			if( n <= 0 ) filesPending.remove(f) else filesPending.set(f, n);
		}
	}

	function runBatch( b : PgBatch ) : Promise<Dynamic> {
		return pool.connect().then(function(client : PgClient) {
			var p : Promise<Dynamic> = client.query("BEGIN");
			for( o in b.ops ) p = p.then(_ -> client.query(o.sql, o.values));
			return p.then(_ -> client.query("COMMIT")).then(function(r) {
				client.release();
				return r;
			}, function(e) {
				// la conexion puede estar rota: no vuelve al grupo
				return client.query("ROLLBACK").then(function(_) {
					client.release();
					return Promise.reject(e);
				}, function(_) {
					client.release(e);
					return Promise.reject(e);
				});
			});
		});
	}

	/** sin conexion (se reintenta) o un error de la orden (se pierde esa transaccion, en el registro) */
	static function retryable( e : Dynamic ) : Bool {
		var code : String = e == null ? null : e.code;
		if( code != null ) {
			if( StringTools.startsWith(code, "E") ) return true;
			var cls = code.substr(0, 2);
			return cls == "08" || cls == "57" || cls == "53" || cls == "40";
		}
		var m = message(e).toLowerCase();
		return m.indexOf("connection") >= 0 || m.indexOf("timeout") >= 0;
	}

	static function message( e : Dynamic ) : String {
		if( e == null ) return "?";
		var m : String = e.message;
		return m != null ? m : Std.string(e);
	}

	/** lo que queda por escribir esta escrito (o max ms): para parar el servidor sin perder nada */
	public function drain( maxMs : Int, cb : Bool -> Void ) {
		if( refreshTimer != null ) js.Node.clearInterval(refreshTimer);
		refreshTimer = null;
		if( queue.length == 0 && !writing ) {
			cb(true);
			return;
		}
		var finished = false;
		var timer = js.Node.setTimeout(function() {
			if( finished ) return;
			finished = true;
			drained = null;
			cb(false);
		}, maxMs);
		drained = function() {
			if( finished ) return;
			finished = true;
			js.Node.clearTimeout(timer);
			cb(true);
		};
	}

	function checkDrained() {
		if( drained != null && queue.length == 0 && !writing ) {
			var f = drained;
			drained = null;
			f();
		}
	}

	public function pendingWrites() : Int return queue.length;

	public function end() : Promise<Dynamic> return pool.end();

	// ---------------------------------------------------------------- server_files y kubes

	/** contenido guardado de un archivo del servidor (null si no esta) */
	public function file( name : String ) : Null<String> return files.get(name);

	public function setFile( name : String, content : String ) {
		files.set(name, content);
		filesPending.set(name, (filesPending.exists(name) ? filesPending.get(name) : 0) + 1);
		enqueue({ ops : [{ sql : "INSERT INTO server_files (name, content) VALUES ($1, $2) ON CONFLICT (name) DO UPDATE SET content = EXCLUDED.content", values : [name, content] }], files : [name] });
	}

	/** server_files otra vez (editada a mano): lo que el servidor aun no ha escrito no cambia */
	function refreshFiles() {
		if( refreshing || failing || closed ) return;
		refreshing = true;
		pool.query("SELECT name, content FROM server_files").then(function(r) {
			refreshing = false;
			var seen = new Map<String, Bool>();
			for( o in r.rows ) {
				var n : String = o.name;
				seen.set(n, true);
				if( !filesPending.exists(n) ) files.set(n, o.content);
			}
			for( n in [for( k in files.keys() ) k] ) if( !seen.exists(n) && !filesPending.exists(n) ) files.remove(n);
			return null;
		}, function(e) {
			refreshing = false;
			return null;
		});
	}

	// ---------------------------------------------------------------- meta e identidades

	public function meta( k : String ) : Null<String> return metas.get(k);

	public function setMeta( k : String, v : String ) {
		setIn(metas, k, v);
		op("INSERT INTO meta (k, v) VALUES ($1, $2) ON CONFLICT (k) DO UPDATE SET v = EXCLUDED.v", [k, v]);
	}

	public function findIdentity( kind : String, value : String ) : Null<String> return identities.get(idKey(kind, value));

	public function addIdentity( kind : String, value : String, uid : String ) {
		setIn(identities, idKey(kind, value), uid);
		op("INSERT INTO identities (kind, value, uid) VALUES ($1, $2, $3) ON CONFLICT (kind, value) DO UPDATE SET uid = EXCLUDED.uid", [kind, value, uid]);
	}

	// ---------------------------------------------------------------- jugadores

	public function insertPlayer( uid : String, pseudo : String, display : String, now : Float, pub : String ) {
		setIn(players, uid, { row : { uid : uid, pseudo : pseudo, display : display, created : now, last : now, record : "" }, pub : pub });
		setIn(pubs, pub, uid);
		moveLast(playerOrder, uid, true);
		op("INSERT INTO players (uid, pseudo, display, created, last, record, pub) VALUES ($1, $2, $3, $4, $4, '', $5)"
			+ " ON CONFLICT (uid) DO UPDATE SET pseudo = EXCLUDED.pseudo, display = EXCLUDED.display, created = EXCLUDED.created, last = EXCLUDED.last, record = EXCLUDED.record, pub = EXCLUDED.pub",
			[uid, pseudo, display, now, pub]);
	}

	static function copyPlayer( r : PlayerRow ) : PlayerRow {
		return { uid : r.uid, pseudo : r.pseudo, display : r.display, created : r.created, last : r.last, record : r.record };
	}

	public function getPlayer( uid : String ) : Null<PlayerRow> {
		var p = players.get(uid);
		return p == null ? null : copyPlayer(p.row);
	}

	public function pubOf( uid : String ) : Null<String> {
		var p = players.get(uid);
		return p == null ? null : p.pub;
	}

	public function uidOfPub( pub : String ) : Null<String> return pubs.get(pub);

	public function setNames( uid : String, pseudo : String, display : String, now : Float ) {
		var p = players.get(uid);
		if( p != null ) {
			var r = copyPlayer(p.row);
			r.pseudo = pseudo;
			r.display = display;
			r.last = now;
			setIn(players, uid, { row : r, pub : p.pub });
		}
		op("UPDATE players SET pseudo = $2, display = $3, last = $4 WHERE uid = $1", [uid, pseudo, display, now]);
	}

	public function setRecord( uid : String, json : String ) {
		var p = players.get(uid);
		if( p != null ) {
			var r = copyPlayer(p.row);
			r.record = json;
			setIn(players, uid, { row : r, pub : p.pub });
		}
		op("UPDATE players SET record = $2 WHERE uid = $1", [uid, json]);
	}

	public function displayTaken( display : String, exceptUid : String ) : Bool {
		for( p in players ) if( p.row.display == display && p.row.uid != exceptUid ) return true;
		return false;
	}

	public function uidOfDisplay( name : String ) : Null<String> {
		var n = name.toLowerCase();
		for( uid in playerOrder ) {
			var p = players.get(uid);
			if( p != null && (p.row.display.toLowerCase() == n || p.row.pseudo.toLowerCase() == n) ) return uid;
		}
		return null;
	}

	public function playerCount() : Int return playerOrder.length;

	public function playerUids() : Array<String> return playerOrder.copy();

	public function playerInfos() : Array<{ uid : String, display : String, last : Float }> {
		return [for( u in playerOrder ) { var r = players.get(u).row; { uid : r.uid, display : r.display, last : r.last }; }];
	}

	// ---------------------------------------------------------------- planetas

	static function copyPlanet( p : PlanetRow ) : PlanetRow {
		return { gkey : p.gkey, owner : p.owner, galaxy : p.galaxy, pid : p.pid, seed : p.seed, biome : p.biome, size : p.size, gen : p.gen,
			shipAt : p.shipAt == null ? "" : p.shipAt, access : p.access == null ? "" : p.access, events : p.events == null ? "" : p.events };
	}

	public function allPlanets() : Array<PlanetRow> return [for( k in planetOrder ) copyPlanet(planets.get(k))];

	public function getPlanet( gkey : String ) : Null<PlanetRow> {
		var p = planets.get(gkey);
		return p == null ? null : copyPlanet(p);
	}

	public function putPlanet( p : PlanetRow ) {
		var c = copyPlanet(p);
		setIn(planets, c.gkey, c);
		moveLast(planetOrder, c.gkey, true);
		op("INSERT INTO planets (gkey, owner, galaxy, pid, seed, biome, size, gen, ship_at, access, events) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)"
			+ " ON CONFLICT (gkey) DO UPDATE SET owner = EXCLUDED.owner, galaxy = EXCLUDED.galaxy, pid = EXCLUDED.pid, seed = EXCLUDED.seed, biome = EXCLUDED.biome,"
			+ " size = EXCLUDED.size, gen = EXCLUDED.gen, ship_at = EXCLUDED.ship_at, access = EXCLUDED.access, events = EXCLUDED.events",
			[c.gkey, c.owner, c.galaxy, c.pid, c.seed, c.biome, c.size, c.gen, c.shipAt, c.access, c.events]);
	}

	public function deletePlanet( gkey : String ) {
		setIn(planets, gkey, null);
		moveLast(planetOrder, gkey, false);
		setIn(edits, gkey, null);
		setIn(chests, gkey, null);
		setIn(signs, gkey, null);
		setIn(loot, gkey, null);
		op("DELETE FROM planets WHERE gkey = $1", [gkey]);
		op("DELETE FROM planet_edits WHERE gkey = $1", [gkey]);
		op("DELETE FROM planet_chests WHERE gkey = $1", [gkey]);
		op("DELETE FROM planet_signs WHERE gkey = $1", [gkey]);
		op("DELETE FROM planet_loot WHERE gkey = $1", [gkey]);
	}

	// ---------------------------------------------------------------- terreno, cantinas y contenedores

	public function editData( gkey : String ) : Array<Bytes> {
		var m = edits.get(gkey);
		if( m == null ) return [];
		var ks = [for( k in m.keys() ) k];
		ks.sort((a, b) -> a - b);
		return [for( k in ks ) m.get(k)];
	}

	public function editKeys() : Array<{ gkey : String, chunk : Int }> {
		var out = [];
		for( g => m in edits ) for( c in m.keys() ) out.push({ gkey : g, chunk : c });
		return out;
	}

	public function editChunk( gkey : String, chunk : Int ) : Null<Bytes> {
		var m = edits.get(gkey);
		return m == null ? null : m.get(chunk);
	}

	public function setEditChunk( gkey : String, chunk : Int, data : Null<Bytes> ) {
		setIn(editsOf(gkey), chunk, data);
		if( data == null ) op("DELETE FROM planet_edits WHERE gkey = $1 AND chunk = $2", [gkey, chunk]);
		else op("INSERT INTO planet_edits (gkey, chunk, data) VALUES ($1, $2, $3) ON CONFLICT (gkey, chunk) DO UPDATE SET data = EXCLUDED.data",
			[gkey, chunk, Buffer.hxFromBytes(data)]);
	}

	public function loadChests( gkey : String ) : Map<String, String> {
		var out = new Map<String, String>();
		var m = chests.get(gkey);
		if( m != null ) for( k => v in m ) out.set(k, v);
		return out;
	}

	public function saveChest( gkey : String, ckey : String, data : Null<String> ) {
		setIn(chestsOf(gkey), ckey, data);
		if( data == null ) op("DELETE FROM planet_chests WHERE gkey = $1 AND ckey = $2", [gkey, ckey]);
		else op("INSERT INTO planet_chests (gkey, ckey, data) VALUES ($1, $2, $3) ON CONFLICT (gkey, ckey) DO UPDATE SET data = EXCLUDED.data", [gkey, ckey, data]);
	}

	public function chestPlanets() : Array<String> return [for( g => m in chests ) if( m.keys().hasNext() ) g];

	public function loadSigns( gkey : String ) : Map<String, String> {
		var out = new Map<String, String>();
		var m = signs.get(gkey);
		if( m != null ) for( k => v in m ) out.set(k, v);
		return out;
	}

	public function saveSign( gkey : String, skey : String, data : Null<String> ) {
		setIn(signsOf(gkey), skey, data);
		if( data == null ) op("DELETE FROM planet_signs WHERE gkey = $1 AND skey = $2", [gkey, skey]);
		else op("INSERT INTO planet_signs (gkey, skey, data) VALUES ($1, $2, $3) ON CONFLICT (gkey, skey) DO UPDATE SET data = EXCLUDED.data", [gkey, skey, data]);
	}

	public function loadLoot( gkey : String ) : Map<Int, String> {
		var out = new Map<Int, String>();
		var m = loot.get(gkey);
		if( m != null ) for( k => v in m ) out.set(k, v);
		return out;
	}

	public function saveLoot( gkey : String, id : Int, data : Null<String> ) {
		setIn(lootOf(gkey), id, data);
		if( data == null ) op("DELETE FROM planet_loot WHERE gkey = $1 AND id = $2", [gkey, id]);
		else op("INSERT INTO planet_loot (gkey, id, data) VALUES ($1, $2, $3) ON CONFLICT (gkey, id) DO UPDATE SET data = EXCLUDED.data", [gkey, id, data]);
	}

	public function lootPlanets() : Array<String> return [for( g => m in loot ) if( m.keys().hasNext() ) g];
}
