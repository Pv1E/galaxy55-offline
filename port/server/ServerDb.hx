/** Planeta guardado en el servidor: su propietario (el descubridor o a quien se lo cedio), la galaxia y el id con que se genera, y
    el sitio de la nave y los accesos (JSON) */
typedef PlanetRow = {
	var gkey : String;
	var owner : String;
	var galaxy : String;
	var pid : Int;
	var seed : Int;
	var biome : String;
	var size : Int;
	var gen : Int;
	var shipAt : String;
	var access : String;
	/**
	 * eventos del calendario con los que se genero la primera vez (anadido del port, CalendarEvents.encode: el Sapin de Noel); se
	 * genera siempre con ellos. null o "" = ninguno (las filas de antes de la columna)
	 */
	@:optional var events : String;
}

/** Ficha de un jugador del servidor */
typedef PlayerRow = {
	var uid : String;
	/** pseudo que pidio la ultima vez */
	var pseudo : String;
	/** nombre que ven los demas (pseudo, o pseudo#2 si otro jugador ya lo usaba) */
	var display : String;
	var created : Float;
	var last : Float;
	/** su partida en este servidor (SaveInfo en JSON; "" hasta que entre en el mundo) */
	var record : String;
}

/**
 * Base de datos del servidor (anadido del port, multijugador): SQLite (sqlite.hdll) en modo WAL, una transaccion por paso con
 * cambios (port/spike/SqliteSpike.hx: tras matar el proceso a mitad, nunca queda a medias). De momento jugadores e identidades;
 * los planetas, cofres e inventarios llegan con el mundo compartido.
 * Lo que da HashLink: getResult de una cadena sale mal (bytes leidos como UTF-16), asi que se lee con next() y sus campos.
 */
class ServerDb {

	/** formato de la base (meta "version"); 2: con las tablas de nombres de los bloques y de las cargas (syncNames) */
	public static inline var VERSION = 2;

	var cnx : sys.db.Connection;
	var inTx = false;
	/** los nombres de los numeros de bloque de este servidor (ServerNames); null hasta syncNames */
	public var names(default, null) : ServerNames;
	/** la tabla escrita en meta "blocks" y el largo de Block.all entonces (si crece, se vuelve a escribir: commit) */
	var namesText : String;
	var namesLen = -1;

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
		cnx.request("CREATE TABLE IF NOT EXISTS planet_loot (gkey TEXT, id INTEGER, data TEXT, PRIMARY KEY(gkey, id))");
		if( meta("version") == null ) setMeta("version", "1");
	}

	inline function q( s : String ) return cnx.quote(s);

	/**
	 * La columna planets.events (anadido del port: los eventos del calendario de la primera generacion de cada planeta), en una base
	 * de antes. Sus filas quedan con null: ninguno, como los planetas de las partidas de antes. Las columnas se leen enteras antes
	 * del ALTER (cada request cierra la anterior, allPlanets)
	 */
	function addPlanetEvents() {
		var cols = [for( o in cnx.request("PRAGMA table_info(planets)") ) Std.string(o.name)];
		if( cols.indexOf("events") < 0 ) cnx.request("ALTER TABLE planets ADD COLUMN events TEXT");
	}

	public function begin() {
		if( inTx ) return;
		cnx.startTransaction();
		inTx = true;
	}

	public function commit() {
		if( !inTx ) return;
		// bloques nuevos en Block.all (de remplazo, mas kubes): la tabla con sus nombres va en la misma transaccion que lo que los usa
		if( names != null && Block.all.length != namesLen ) writeNames();
		cnx.commit();
		inTx = false;
	}

	/**
	 * deshace la transaccion abierta (tras un error a mitad: base de datos ocupada, disco lleno...), para que lo siguiente no se
	 * guarde junto a lo que quedo a medias (anadido del port). Si SQLite ya la habia deshecho, no pasa nada
	 */
	public function rollback() {
		if( !inTx ) return;
		inTx = false;
		try cnx.rollback() catch( e : Dynamic ) {}
	}

	public function meta( k : String ) : Null<String> {
		var rs = cnx.request("SELECT v FROM meta WHERE k = " + q(k));
		return rs.hasNext() ? Std.string(rs.next().v) : null;
	}

	public function setMeta( k : String, v : String ) {
		cnx.request("INSERT OR REPLACE INTO meta VALUES (" + q(k) + ", " + q(v) + ")");
	}

	/** jugador de una identidad (kind: "ed25519" con la clave publica en hexadecimal; mas adelante "etwin") */
	public function findIdentity( kind : String, value : String ) : Null<String> {
		var rs = cnx.request("SELECT uid FROM identities WHERE kind = " + q(kind) + " AND value = " + q(value));
		return rs.hasNext() ? Std.string(rs.next().uid) : null;
	}

	public function addIdentity( kind : String, value : String, uid : String ) {
		cnx.request("INSERT OR REPLACE INTO identities VALUES (" + q(kind) + ", " + q(value) + ", " + q(uid) + ")");
	}

	/** jugador nuevo con un uid al azar (16 cifras hexadecimales) */
	public function createPlayer( pseudo : String, display : String ) : String {
		var uid = null;
		do uid = SecureRandom.bytes(8).toHex() while( getPlayer(uid) != null );
		var now = Sys.time();
		var pub = null;
		do pub = SecureRandom.bytes(4).toHex() while( uidOfPub(pub) != null );
		cnx.request("INSERT INTO players VALUES (" + q(uid) + ", " + q(pseudo) + ", " + q(display) + ", " + now + ", " + now + ", '', " + q(pub) + ")");
		return uid;
	}

	/** id publico del jugador (8 cifras hexadecimales): lo que ven los demas de el y de su galaxia, nunca su uid */
	public function pubOf( uid : String ) : Null<String> {
		var rs = cnx.request("SELECT pub FROM players WHERE uid = " + q(uid));
		return rs.hasNext() ? Std.string(rs.next().pub) : null;
	}

	public function uidOfPub( pub : String ) : Null<String> {
		var rs = cnx.request("SELECT uid FROM players WHERE pub = " + q(pub));
		return rs.hasNext() ? Std.string(rs.next().uid) : null;
	}

	/**
	 * Todos los planetas guardados (para los accesos: pocos por jugador), en una sola consulta (cambio del port: antes una por
	 * planeta). Las filas se leen enteras sin otra consulta en medio: en HashLink cada request cierra la anterior de la misma
	 * conexion (hashlink/libs/sqlite/sqlite.c, finalize_request), asi que un getPlanet dentro del bucle lo cortaba tras la primera
	 * fila y solo se veia un planeta (ownedCount no llegaba nunca al limite de licencias; sendForeign, un solo planeta de los demas)
	 */
	public function allPlanets() : Array<PlanetRow> {
		return [for( o in cnx.request("SELECT * FROM planets") ) planetOf(o)];
	}

	public function getPlayer( uid : String ) : Null<PlayerRow> {
		var rs = cnx.request("SELECT uid, pseudo, display, created, last, record FROM players WHERE uid = " + q(uid));
		if( !rs.hasNext() ) return null;
		var o : Dynamic = rs.next();
		return { uid : Std.string(o.uid), pseudo : Std.string(o.pseudo), display : Std.string(o.display), created : o.created, last : o.last, record : o.record == null ? "" : Std.string(o.record) };
	}

	public function setNames( uid : String, pseudo : String, display : String ) {
		cnx.request("UPDATE players SET pseudo = " + q(pseudo) + ", display = " + q(display) + ", last = " + Sys.time() + " WHERE uid = " + q(uid));
	}

	public function setRecord( uid : String, json : String ) {
		cnx.request("UPDATE players SET record = " + q(json) + " WHERE uid = " + q(uid));
	}

	/** otro jugador (no exceptUid) ya se llama asi */
	public function displayTaken( display : String, exceptUid : String ) : Bool {
		var rs = cnx.request("SELECT uid FROM players WHERE display = " + q(display) + " AND uid <> " + q(exceptUid == null ? "" : exceptUid) + " LIMIT 1");
		return rs.hasNext();
	}

	/** el uid del jugador con ese pseudo (sin mayusculas), para la consola del servidor dedicado */
	public function uidOfDisplay( name : String ) : Null<String> {
		for( o in cnx.request("SELECT uid FROM players WHERE lower(display) = lower(" + q(name) + ") OR lower(pseudo) = lower(" + q(name) + ") LIMIT 1") ) return Std.string(o.uid);
		return null;
	}

	public function displayOf( uid : String ) : Null<String> {
		var p = getPlayer(uid);
		return p == null ? null : p.display;
	}

	public function playerCount() : Int {
		var rs = cnx.request("SELECT COUNT(*) AS n FROM players");
		return rs.hasNext() ? Std.int(rs.next().n) : 0;
	}


	// ---------------------------------------------------------------- planetas

	/** planeta guardado (gkey = galaxia del descubridor + ":" + id del planeta), null si nadie ha aterrizado aun */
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
		cnx.request("DELETE FROM planet_loot WHERE gkey = " + q(gkey));
	}

	/** cambios del terreno de un planeta: pares [celda, valor] de todos sus trozos */
	public function loadEdits( gkey : String ) : Array<Int> {
		var out = [];
		var rs = cnx.request("SELECT data FROM planet_edits WHERE gkey = " + q(gkey));
		for( o in rs ) {
			var b : haxe.io.Bytes = o.data;
			if( b == null ) continue;
			var a = NetZip.unpackInts(b, 1 << 24);
			for( v in a ) out.push(v);
		}
		return out;
	}

	/** reescribe los cambios de un trozo (pares [celda, valor]; vacio = se borra) */
	public function saveEditChunk( gkey : String, chunk : Int, pairs : Array<Int> ) {
		if( pairs.length == 0 ) {
			cnx.request("DELETE FROM planet_edits WHERE gkey = " + q(gkey) + " AND chunk = " + chunk);
			return;
		}
		var s = new StringBuf();
		s.add("INSERT OR REPLACE INTO planet_edits VALUES (" + q(gkey) + ", " + chunk + ", ");
		cnx.addValue(s, NetZip.packInts(pairs));
		s.add(")");
		cnx.request(s.toString());
	}

	/** cantinas de un planeta: clave "x,y,z" -> contenido (Protocol.BlockInventory en JSON) */
	public function loadChests( gkey : String ) : Map<String, String> {
		var out = new Map<String, String>();
		for( o in cnx.request("SELECT ckey, data FROM planet_chests WHERE gkey = " + q(gkey)) ) out.set(Std.string(o.ckey), Std.string(o.data));
		return out;
	}

	/** guarda una cantina (data null = ya no existe) */
	public function saveChest( gkey : String, ckey : String, data : Null<String> ) {
		if( data == null ) cnx.request("DELETE FROM planet_chests WHERE gkey = " + q(gkey) + " AND ckey = " + q(ckey));
		else cnx.request("INSERT OR REPLACE INTO planet_chests VALUES (" + q(gkey) + ", " + q(ckey) + ", " + q(data) + ")");
	}

	/** contenedores del equipo dejado al morir en un planeta (DeathDrops.DeathDropInfo en JSON) */
	public function loadLoot( gkey : String ) : Map<Int, String> {
		var out = new Map<Int, String>();
		for( o in cnx.request("SELECT id, data FROM planet_loot WHERE gkey = " + q(gkey)) ) out.set(Std.int(o.id), Std.string(o.data));
		return out;
	}

	public function saveLoot( gkey : String, id : Int, data : Null<String> ) {
		if( data == null ) cnx.request("DELETE FROM planet_loot WHERE gkey = " + q(gkey) + " AND id = " + id);
		else cnx.request("INSERT OR REPLACE INTO planet_loot VALUES (" + q(gkey) + ", " + id + ", " + q(data) + ")");
	}

	// ---------------------------------------------------------------- nombres de los bloques (formato 2)

	/**
	 * Con los kubes del editor ya leidos (GameServer.loadKubes; sin ellos, al llegar el primer jugador): la tabla de nombres con la
	 * que se escribio la base (meta "blocks" y "charges", ServerNames) contra la de este servidor. Si no es la misma (una version con
	 * otros BlockKind: cada uno nuevo corre todos los kubes del editor), todo lo guardado pasa a los numeros de ahora en una
	 * transaccion; lo normal es que sea la misma y no se mira ninguna fila. Lo hecho, para el registro (null: nada que contar).
	 */
	public function syncNames( kubeIds : Array<String> ) : Null<String> {
		if( names != null ) {
			// otra vez (kubes leidos despues del primer jugador): los numeros de los kubes no cambian, solo hay nombres nuevos
			names.kubeIds = kubeIds;
			begin();
			writeNames();
			commit();
			return null;
		}
		names = new ServerNames(kubeIds);
		var out = null;
		var stored = meta("blocks"), cstored = meta("charges");
		var old = strings(stored), cold = strings(cstored);
		if( stored != null && old == null ) out = "unreadable block table in the database: blocks kept as they are";
		begin();
		// una base sin tabla es de antes del formato 2, escrita por las versiones anteriores de la rama multijugador, con los mismos
		// BlockKind y los mismos kubes que este servidor: se da por escrita con la tabla de ahora (no se cambia nada)
		if( stored == null && playerCount() > 0 ) out = "database from before format " + VERSION + ": taken as written with this server's block table";
		if( old != null ) {
			var map = stored == haxe.Json.stringify(names.table()) ? null : names.remap(old);
			var cmap = cold == null ? null : ServerNames.chargeRemap(cold);
			if( map != null || cmap != null ) {
				var rows = remapAll(map, cmap);
				var unknown = [];
				if( map != null ) for( i in 0...map.length ) if( SaveNames.isPlaceholder(Block.all[map[i]]) && unknown.indexOf(old[i]) < 0 ) unknown.push(old[i]);
				var lost = cmap == null ? [] : [for( i in 0...cmap.length ) if( cmap[i] < 0 ) cold[i]];
				out = "block table changed since the database was written: " + rows + " rows renumbered"
					+ (unknown.length > 0 ? "; unknown blocks or editor kubes without a file, kept by name: " + unknown.join(", ") : "")
					+ (lost.length > 0 ? "; unknown charges dropped: " + lost.join(", ") : "");
			}
		}
		namesText = stored;
		writeNames();
		var ct = haxe.Json.stringify(ServerNames.chargeTable());
		if( cstored != ct ) setMeta("charges", ct);
		var v = Std.parseInt(meta("version"));
		if( v == null || v < VERSION ) setMeta("version", "" + VERSION);
		commit();
		return out;
	}

	/** meta "blocks" con la tabla de ahora, si ha cambiado */
	function writeNames() {
		var t = haxe.Json.stringify(names.table());
		if( t != namesText ) setMeta("blocks", t);
		namesText = t;
		namesLen = Block.all.length;
	}

	/** una tabla de meta (array de nombres en JSON); null si no la hay o no se puede leer */
	static function strings( j : String ) : Array<String> {
		if( j == null ) return null;
		try {
			var a : Array<Dynamic> = haxe.Json.parse(j);
			return [for( v in a ) v == null ? "" : Std.string(v)];
		} catch( e : Dynamic ) {
			return null;
		}
	}

	/**
	 * Los numeros de bloque (map: viejo -> nuevo) y de carga (cmap) de todo lo guardado, en la transaccion en curso; null = esos no
	 * cambian. Una fila que no se puede leer se queda como esta. Cuantas filas se han reescrito
	 */
	function remapAll( map : Array<Int>, cmap : Array<Int> ) : Int {
		var n = 0;
		// en HashLink cada request cierra la anterior (allPlanets): primero las claves, luego cada fila
		if( map != null ) {
			for( k in [for( o in cnx.request("SELECT gkey, chunk FROM planet_edits") ) { g : Std.string(o.gkey), c : Std.int(o.chunk) }] ) {
				var rs = cnx.request("SELECT data FROM planet_edits WHERE gkey = " + q(k.g) + " AND chunk = " + k.c);
				var b : haxe.io.Bytes = rs.hasNext() ? rs.next().data : null;
				var pairs = b == null ? null : try NetZip.unpackInts(b, 1 << 24) catch( e : Dynamic ) null;
				if( pairs == null || pairs.length == 0 ) continue;
				ServerNames.mapPairs(pairs, map);
				saveEditChunk(k.g, k.c, pairs);
				n++;
			}
			for( g in [for( o in cnx.request("SELECT DISTINCT gkey FROM planet_chests") ) Std.string(o.gkey)] )
				for( c => j in loadChests(g) ) {
					var v = try ServerNames.mapChest(j, map) catch( e : Dynamic ) null;
					if( v == null ) continue;
					saveChest(g, c, v);
					n++;
				}
		}
		for( g in [for( o in cnx.request("SELECT DISTINCT gkey FROM planet_loot") ) Std.string(o.gkey)] )
			for( id => j in loadLoot(g) ) {
				var v = try ServerNames.mapLoot(j, map, cmap) catch( e : Dynamic ) null;
				if( v == null ) continue;
				saveLoot(g, id, v);
				n++;
			}
		for( uid in [for( o in cnx.request("SELECT uid FROM players") ) Std.string(o.uid)] ) {
			var p = getPlayer(uid);
			if( p == null || p.record == "" ) continue;
			var v = try ServerNames.mapRecord(p.record, uid, map, cmap) catch( e : Dynamic ) null;
			if( v == null ) continue;
			setRecord(uid, v);
			n++;
		}
		return n;
	}

	public function close() {
		commit();
		cnx.close();
	}
}
