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
 * Base de datos del servidor (anadido del port, multijugador): jugadores e identidades, planetas con sus cambios, cantinas y
 * contenedores de muerte, en una transaccion por paso con cambios. Las filas las da un ServerStore: SQLite en HashLink
 * (SqliteStore), PostgreSQL en el servidor de Eternaltwin (Node, PgStore); aqui lo comun a los dos.
 */
class ServerDb {

	/** formato de la base (meta "version"); 2: con las tablas de nombres de los bloques y de las cargas (syncNames) */
	public static inline var VERSION = 2;

	var store : ServerStore;
	var inTx = false;
	/** los nombres de los numeros de bloque de este servidor (ServerNames); null hasta syncNames */
	public var names(default, null) : ServerNames;
	/** la tabla escrita en meta "blocks" y el largo de Block.all entonces (si crece, se vuelve a escribir: commit) */
	var namesText : String;
	var namesLen = -1;

	/** path: el archivo SQLite (HashLink); store: otra base ya abierta (PgStore en Node) */
	public function new( path : String, ?store : ServerStore ) {
		#if sys
		if( store == null ) store = new SqliteStore(path);
		#end
		if( store == null ) throw "no database for " + path;
		this.store = store;
		if( meta("version") == null ) setMeta("version", "1");
	}

	public function begin() {
		if( inTx ) return;
		store.begin();
		inTx = true;
	}

	public function commit() {
		if( !inTx ) return;
		// bloques nuevos en Block.all (de remplazo, mas kubes): la tabla con sus nombres va en la misma transaccion que lo que los usa
		if( names != null && Block.all.length != namesLen ) writeNames();
		store.commit();
		inTx = false;
	}

	/**
	 * deshace la transaccion abierta (tras un error a mitad: base de datos ocupada, disco lleno...), para que lo siguiente no se
	 * guarde junto a lo que quedo a medias (anadido del port)
	 */
	public function rollback() {
		if( !inTx ) return;
		inTx = false;
		store.rollback();
	}

	/** meta de los regalos que esperan a un jugador: GIFTS_KEY + su uid (ServerGifts) */
	public static inline var GIFTS_KEY = "gifts:";

	/** meta de la bienvenida de un jugador nuevo: WELCOME_KEY + su uid, "1" la espera (en el tutorial) y "0" ya dada (ServerWorlds.welcomeNew) */
	public static inline var WELCOME_KEY = "welcome:";

	/** meta del ultimo dia en que un jugador recibio un planeta cedido (CTransfer): TRANSFER_KEY + su uid, ServerStats.dayKey (ServerWorlds) */
	public static inline var TRANSFER_KEY = "transfer:";

	public function meta( k : String ) : Null<String> return store.meta(k);

	public function setMeta( k : String, v : String ) store.setMeta(k, v);

	/** jugador de una identidad (kind: "ed25519" con la clave publica en hexadecimal; mas adelante "etwin") */
	public function findIdentity( kind : String, value : String ) : Null<String> return store.findIdentity(kind, value);

	public function addIdentity( kind : String, value : String, uid : String ) store.addIdentity(kind, value, uid);

	/** jugador nuevo con un uid al azar (16 cifras hexadecimales) */
	public function createPlayer( pseudo : String, display : String ) : String {
		var uid = null;
		do uid = SecureRandom.bytes(8).toHex() while( getPlayer(uid) != null );
		var pub = null;
		do pub = SecureRandom.bytes(4).toHex() while( uidOfPub(pub) != null );
		store.insertPlayer(uid, pseudo, display, Sys.time(), pub);
		return uid;
	}

	/** id publico del jugador (8 cifras hexadecimales): lo que ven los demas de el y de su galaxia, nunca su uid */
	public function pubOf( uid : String ) : Null<String> return store.pubOf(uid);

	public function uidOfPub( pub : String ) : Null<String> return store.uidOfPub(pub);

	/**
	 * Todos los planetas guardados (para los accesos: pocos por jugador), en una sola consulta (cambio del port: antes una por
	 * planeta; en HashLink un getPlanet dentro del bucle lo cortaba tras la primera fila y solo se veia un planeta)
	 */
	public function allPlanets() : Array<PlanetRow> return [for( p in store.allPlanets() ) knownBiome(p)];

	public function getPlayer( uid : String ) : Null<PlayerRow> return store.getPlayer(uid);

	public function setNames( uid : String, pseudo : String, display : String ) store.setNames(uid, pseudo, display, Sys.time());

	public function setRecord( uid : String, json : String ) store.setRecord(uid, json);

	/** otro jugador (no exceptUid) ya se llama asi */
	public function displayTaken( display : String, exceptUid : String ) : Bool return store.displayTaken(display, exceptUid);

	/** el uid del jugador con ese pseudo (sin mayusculas), para la consola del servidor dedicado */
	public function uidOfDisplay( name : String ) : Null<String> return store.uidOfDisplay(name);

	public function displayOf( uid : String ) : Null<String> {
		var p = getPlayer(uid);
		return p == null ? null : p.display;
	}

	public function playerCount() : Int return store.playerCount();

	public function playerInfos() : Array<{ uid : String, display : String, last : Float }> return store.playerInfos();


	// ---------------------------------------------------------------- planetas

	/** planeta guardado (gkey = galaxia del descubridor + ":" + id del planeta), null si nadie ha aterrizado aun */
	public function getPlanet( gkey : String ) : Null<PlanetRow> return knownBiome(store.getPlanet(gkey));

	/** un planeta con un bioma que este servidor no conoce (quitado, o de una version con mas biomas) pasa al de por defecto */
	static function knownBiome( p : PlanetRow ) : PlanetRow {
		if( p != null ) p.biome = SaveNames.biome(p.biome);
		return p;
	}

	public function putPlanet( p : PlanetRow ) store.putPlanet(p);

	public function deletePlanet( gkey : String ) store.deletePlanet(gkey);

	/** cambios del terreno de un planeta: pares [celda, valor] de todos sus trozos */
	public function loadEdits( gkey : String ) : Array<Int> {
		var out = [];
		for( b in store.editData(gkey) ) {
			var a = NetZip.unpackInts(b, 1 << 24);
			for( v in a ) out.push(v);
		}
		return out;
	}

	/** reescribe los cambios de un trozo (pares [celda, valor]; vacio = se borra) */
	public function saveEditChunk( gkey : String, chunk : Int, pairs : Array<Int> ) {
		store.setEditChunk(gkey, chunk, pairs.length == 0 ? null : NetZip.packInts(pairs));
	}

	/** cantinas de un planeta: clave "x,y,z" -> contenido (Protocol.BlockInventory en JSON) */
	public function loadChests( gkey : String ) : Map<String, String> return store.loadChests(gkey);

	/** guarda una cantina (data null = ya no existe) */
	public function saveChest( gkey : String, ckey : String, data : Null<String> ) store.saveChest(gkey, ckey, data);

	/** panneaux en bois con texto de un planeta (ServerSigns): clave "x,y,z" -> sus lineas en JSON */
	public function loadSigns( gkey : String ) : Map<String, String> return store.loadSigns(gkey);

	/** guarda el texto de un panneau (data null = ya no existe) */
	public function saveSign( gkey : String, skey : String, data : Null<String> ) store.saveSign(gkey, skey, data);

	/** contenedores del equipo dejado al morir en un planeta (DeathDrops.DeathDropInfo en JSON) */
	public function loadLoot( gkey : String ) : Map<Int, String> return store.loadLoot(gkey);

	public function saveLoot( gkey : String, id : Int, data : Null<String> ) store.saveLoot(gkey, id, data);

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
		// primero las claves, luego cada fila (en HashLink cada consulta cierra la anterior: SqliteStore)
		if( map != null ) {
			for( k in store.editKeys() ) {
				var b = store.editChunk(k.gkey, k.chunk);
				var pairs = b == null ? null : try NetZip.unpackInts(b, 1 << 24) catch( e : Dynamic ) null;
				if( pairs == null || pairs.length == 0 ) continue;
				ServerNames.mapPairs(pairs, map);
				saveEditChunk(k.gkey, k.chunk, pairs);
				n++;
			}
			for( g in store.chestPlanets() )
				for( c => j in loadChests(g) ) {
					var v = try ServerNames.mapChest(j, map) catch( e : Dynamic ) null;
					if( v == null ) continue;
					saveChest(g, c, v);
					n++;
				}
		}
		for( g in store.lootPlanets() )
			for( id => j in loadLoot(g) ) {
				var v = try ServerNames.mapLoot(j, map, cmap) catch( e : Dynamic ) null;
				if( v == null ) continue;
				saveLoot(g, id, v);
				n++;
			}
		for( uid in store.playerUids() ) {
			var p = getPlayer(uid);
			if( p == null || p.record == "" ) continue;
			var v = try ServerNames.mapRecord(p.record, uid, map, cmap) catch( e : Dynamic ) null;
			if( v == null ) continue;
			setRecord(uid, v);
			n++;
		}
		// los regalos que esperan (ServerGifts, meta "gifts:<uid>")
		if( map != null )
			for( uid in store.playerUids() ) {
				var j = meta(GIFTS_KEY + uid);
				if( j == null || j == "" ) continue;
				var v = try ServerNames.mapGifts(j, map) catch( e : Dynamic ) null;
				if( v == null ) continue;
				setMeta(GIFTS_KEY + uid, v);
				n++;
			}
		return n;
	}

	public function close() {
		commit();
		store.close();
	}
}
