#if sys
import haxe.io.Bytes;
import ServerDb.PlanetRow;
import ServerDb.PlayerRow;

/**
 * La base del servidor en SQLite (sqlite.hdll) en modo WAL, una transaccion por paso con cambios (port/spike/SqliteSpike.hx: tras
 * matar el proceso a mitad, nunca queda a medias). Lo que da HashLink: getResult de una cadena sale mal (bytes leidos como
 * UTF-16), asi que se lee con next() y sus campos; y cada request cierra la anterior de la misma conexion
 * (hashlink/libs/sqlite/sqlite.c, finalize_request): las filas se leen enteras antes de otra consulta.
 */
class SqliteStore implements ServerStore {

	var cnx : sys.db.Connection;

	public function new( path : String ) {
		cnx = sys.db.Sqlite.open(path);
		cnx.request("PRAGMA journal_mode=WAL");
		cnx.request("PRAGMA synchronous=NORMAL");
		cnx.request("CREATE TABLE IF NOT EXISTS meta (k TEXT PRIMARY KEY, v TEXT)");
		cnx.request("CREATE TABLE IF NOT EXISTS players (uid TEXT PRIMARY KEY, pseudo TEXT, display TEXT, created REAL, last REAL, record TEXT, pub TEXT)");
		cnx.request("CREATE UNIQUE INDEX IF NOT EXISTS players_pub ON players(pub)");
		cnx.request("CREATE TABLE IF NOT EXISTS identities (kind TEXT, value TEXT, uid TEXT, PRIMARY KEY(kind, value))");
		cnx.request("CREATE INDEX IF NOT EXISTS identities_uid ON identities(uid)");
		cnx.request("CREATE TABLE IF NOT EXISTS planets (gkey TEXT PRIMARY KEY, owner TEXT, galaxy TEXT, pid INTEGER, seed INTEGER, biome TEXT, size INTEGER, gen INTEGER, shipAt TEXT, access TEXT)");
		addPlanetEvents();
		cnx.request("CREATE TABLE IF NOT EXISTS planet_edits (gkey TEXT, chunk INTEGER, data BLOB, PRIMARY KEY(gkey, chunk))");
		cnx.request("CREATE TABLE IF NOT EXISTS planet_chests (gkey TEXT, ckey TEXT, data TEXT, PRIMARY KEY(gkey, ckey))");
		cnx.request("CREATE TABLE IF NOT EXISTS planet_signs (gkey TEXT, skey TEXT, data TEXT, PRIMARY KEY(gkey, skey))");
		cnx.request("CREATE TABLE IF NOT EXISTS planet_loot (gkey TEXT, id INTEGER, data TEXT, PRIMARY KEY(gkey, id))");
	}

	inline function q( s : String ) return cnx.quote(s);

	/**
	 * La columna planets.events (anadido del port: los eventos del calendario de la primera generacion de cada planeta), en una base
	 * de antes. Sus filas quedan con null: ninguno, como los planetas de las partidas de antes. Las columnas se leen enteras antes
	 * del ALTER
	 */
	function addPlanetEvents() {
		var cols = [for( o in cnx.request("PRAGMA table_info(planets)") ) Std.string(o.name)];
		if( cols.indexOf("events") < 0 ) cnx.request("ALTER TABLE planets ADD COLUMN events TEXT");
	}

	public function begin() cnx.startTransaction();

	public function commit() cnx.commit();

	/** si SQLite ya la habia deshecho, no pasa nada */
	public function rollback() try cnx.rollback() catch( e : Dynamic ) {}

	public function close() cnx.close();

	public function meta( k : String ) : Null<String> {
		var rs = cnx.request("SELECT v FROM meta WHERE k = " + q(k));
		return rs.hasNext() ? Std.string(rs.next().v) : null;
	}

	public function setMeta( k : String, v : String ) {
		cnx.request("INSERT OR REPLACE INTO meta VALUES (" + q(k) + ", " + q(v) + ")");
	}

	public function findIdentity( kind : String, value : String ) : Null<String> {
		var rs = cnx.request("SELECT uid FROM identities WHERE kind = " + q(kind) + " AND value = " + q(value));
		return rs.hasNext() ? Std.string(rs.next().uid) : null;
	}

	public function addIdentity( kind : String, value : String, uid : String ) {
		cnx.request("INSERT OR REPLACE INTO identities VALUES (" + q(kind) + ", " + q(value) + ", " + q(uid) + ")");
	}

	public function insertPlayer( uid : String, pseudo : String, display : String, now : Float, pub : String ) {
		cnx.request("INSERT INTO players VALUES (" + q(uid) + ", " + q(pseudo) + ", " + q(display) + ", " + now + ", " + now + ", '', " + q(pub) + ")");
	}

	public function getPlayer( uid : String ) : Null<PlayerRow> {
		var rs = cnx.request("SELECT uid, pseudo, display, created, last, record FROM players WHERE uid = " + q(uid));
		if( !rs.hasNext() ) return null;
		var o : Dynamic = rs.next();
		return { uid : Std.string(o.uid), pseudo : Std.string(o.pseudo), display : Std.string(o.display), created : o.created, last : o.last, record : o.record == null ? "" : Std.string(o.record) };
	}

	public function pubOf( uid : String ) : Null<String> {
		var rs = cnx.request("SELECT pub FROM players WHERE uid = " + q(uid));
		return rs.hasNext() ? Std.string(rs.next().pub) : null;
	}

	public function uidOfPub( pub : String ) : Null<String> {
		var rs = cnx.request("SELECT uid FROM players WHERE pub = " + q(pub));
		return rs.hasNext() ? Std.string(rs.next().uid) : null;
	}

	public function setNames( uid : String, pseudo : String, display : String, now : Float ) {
		cnx.request("UPDATE players SET pseudo = " + q(pseudo) + ", display = " + q(display) + ", last = " + now + " WHERE uid = " + q(uid));
	}

	public function setRecord( uid : String, json : String ) {
		cnx.request("UPDATE players SET record = " + q(json) + " WHERE uid = " + q(uid));
	}

	public function displayTaken( display : String, exceptUid : String ) : Bool {
		var rs = cnx.request("SELECT uid FROM players WHERE display = " + q(display) + " AND uid <> " + q(exceptUid == null ? "" : exceptUid) + " LIMIT 1");
		return rs.hasNext();
	}

	public function uidOfDisplay( name : String ) : Null<String> {
		for( o in cnx.request("SELECT uid FROM players WHERE lower(display) = lower(" + q(name) + ") OR lower(pseudo) = lower(" + q(name) + ") LIMIT 1") ) return Std.string(o.uid);
		return null;
	}

	public function playerCount() : Int {
		var rs = cnx.request("SELECT COUNT(*) AS n FROM players");
		return rs.hasNext() ? Std.int(rs.next().n) : 0;
	}

	public function playerUids() : Array<String> {
		return [for( o in cnx.request("SELECT uid FROM players") ) Std.string(o.uid)];
	}

	public function playerInfos() : Array<{ uid : String, display : String, last : Float }> {
		return [for( o in cnx.request("SELECT uid, display, last FROM players") ) { uid : Std.string(o.uid), display : Std.string(o.display), last : o.last }];
	}

	public function allPlanets() : Array<PlanetRow> {
		return [for( o in cnx.request("SELECT * FROM planets") ) planetOf(o)];
	}

	public function getPlanet( gkey : String ) : Null<PlanetRow> {
		var rs = cnx.request("SELECT * FROM planets WHERE gkey = " + q(gkey));
		return rs.hasNext() ? planetOf(rs.next()) : null;
	}

	/** una fila de planets (SELECT *: cada columna por su nombre, una nueva se anade solo aqui) */
	static function planetOf( o : Dynamic ) : PlanetRow {
		return { gkey : Std.string(o.gkey), owner : Std.string(o.owner), galaxy : Std.string(o.galaxy), pid : Std.int(o.pid), seed : Std.int(o.seed),
			biome : Std.string(o.biome), size : Std.int(o.size), gen : Std.int(o.gen), shipAt : o.shipAt == null ? "" : Std.string(o.shipAt),
			access : o.access == null ? "" : Std.string(o.access), events : o.events == null ? "" : Std.string(o.events) };
	}

	public function putPlanet( p : PlanetRow ) {
		cnx.request("INSERT OR REPLACE INTO planets (gkey, owner, galaxy, pid, seed, biome, size, gen, shipAt, access, events) VALUES (" + q(p.gkey) + ", "
			+ q(p.owner) + ", " + q(p.galaxy) + ", " + p.pid + ", " + p.seed + ", " + q(p.biome) + ", " + p.size + ", " + p.gen + ", " + q(p.shipAt) + ", "
			+ q(p.access) + ", " + q(p.events == null ? "" : p.events) + ")");
	}

	public function deletePlanet( gkey : String ) {
		cnx.request("DELETE FROM planets WHERE gkey = " + q(gkey));
		cnx.request("DELETE FROM planet_edits WHERE gkey = " + q(gkey));
		cnx.request("DELETE FROM planet_chests WHERE gkey = " + q(gkey));
		cnx.request("DELETE FROM planet_signs WHERE gkey = " + q(gkey));
		cnx.request("DELETE FROM planet_loot WHERE gkey = " + q(gkey));
	}

	public function editData( gkey : String ) : Array<Bytes> {
		var out = [];
		for( o in cnx.request("SELECT data FROM planet_edits WHERE gkey = " + q(gkey)) ) {
			var b : Bytes = o.data;
			if( b != null ) out.push(b);
		}
		return out;
	}

	public function editKeys() : Array<{ gkey : String, chunk : Int }> {
		return [for( o in cnx.request("SELECT gkey, chunk FROM planet_edits") ) { gkey : Std.string(o.gkey), chunk : Std.int(o.chunk) }];
	}

	public function editChunk( gkey : String, chunk : Int ) : Null<Bytes> {
		var rs = cnx.request("SELECT data FROM planet_edits WHERE gkey = " + q(gkey) + " AND chunk = " + chunk);
		return rs.hasNext() ? rs.next().data : null;
	}

	public function setEditChunk( gkey : String, chunk : Int, data : Null<Bytes> ) {
		if( data == null ) {
			cnx.request("DELETE FROM planet_edits WHERE gkey = " + q(gkey) + " AND chunk = " + chunk);
			return;
		}
		var s = new StringBuf();
		s.add("INSERT OR REPLACE INTO planet_edits VALUES (" + q(gkey) + ", " + chunk + ", ");
		cnx.addValue(s, data);
		s.add(")");
		cnx.request(s.toString());
	}

	public function loadChests( gkey : String ) : Map<String, String> {
		var out = new Map<String, String>();
		for( o in cnx.request("SELECT ckey, data FROM planet_chests WHERE gkey = " + q(gkey)) ) out.set(Std.string(o.ckey), Std.string(o.data));
		return out;
	}

	public function saveChest( gkey : String, ckey : String, data : Null<String> ) {
		if( data == null ) cnx.request("DELETE FROM planet_chests WHERE gkey = " + q(gkey) + " AND ckey = " + q(ckey));
		else cnx.request("INSERT OR REPLACE INTO planet_chests VALUES (" + q(gkey) + ", " + q(ckey) + ", " + q(data) + ")");
	}

	public function chestPlanets() : Array<String> {
		return [for( o in cnx.request("SELECT DISTINCT gkey FROM planet_chests") ) Std.string(o.gkey)];
	}

	public function loadSigns( gkey : String ) : Map<String, String> {
		var out = new Map<String, String>();
		for( o in cnx.request("SELECT skey, data FROM planet_signs WHERE gkey = " + q(gkey)) ) out.set(Std.string(o.skey), Std.string(o.data));
		return out;
	}

	public function saveSign( gkey : String, skey : String, data : Null<String> ) {
		if( data == null ) cnx.request("DELETE FROM planet_signs WHERE gkey = " + q(gkey) + " AND skey = " + q(skey));
		else cnx.request("INSERT OR REPLACE INTO planet_signs VALUES (" + q(gkey) + ", " + q(skey) + ", " + q(data) + ")");
	}

	public function loadLoot( gkey : String ) : Map<Int, String> {
		var out = new Map<Int, String>();
		for( o in cnx.request("SELECT id, data FROM planet_loot WHERE gkey = " + q(gkey)) ) out.set(Std.int(o.id), Std.string(o.data));
		return out;
	}

	public function saveLoot( gkey : String, id : Int, data : Null<String> ) {
		if( data == null ) cnx.request("DELETE FROM planet_loot WHERE gkey = " + q(gkey) + " AND id = " + id);
		else cnx.request("INSERT OR REPLACE INTO planet_loot VALUES (" + q(gkey) + ", " + id + ", " + q(data) + ")");
	}

	public function lootPlanets() : Array<String> {
		return [for( o in cnx.request("SELECT DISTINCT gkey FROM planet_loot") ) Std.string(o.gkey)];
	}
}
#end
