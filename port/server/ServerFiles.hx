import haxe.io.Bytes;
import Msg.Grant;

/** Opciones del servidor (serveur.json), las que cambian los gestionnaires (CAdmin) o el archivo a mano */
typedef ServerOptions = {
	var name : String;
	var port : Int;
	/**
	 * contrasena ("" = sin contrasena): PBKDF2-HMAC-SHA256 con la sal, "pbkdf2-sha256$<vueltas>$<hex>" (PasswordHash). Un servidor
	 * de antes guarda el SHA-256 de sal + contrasena en hexadecimal: sigue valiendo, y pasa a PBKDF2 al entrar alguien con ella
	 */
	var passwordHash : String;
	var passwordSalt : String;
	var lanVisible : Bool;
	var upnp : Bool;
	/** el equipo cae al morir (SaveInfo.dropOnDeath) */
	var deathDrop : Bool;
	/** minutos sin hacer nada antes de echar a un jugador (ServerIdle; 0 = nunca, hasta Msg.IDLE_MAX) */
	var idleMinutes : Int;
	/** ordenes de pruebas (Dev.hx) permitidas: solo para los guiones de port/dev */
	var test : Bool;
}

/**
 * Archivos del servidor (anadido del port, multijugador), en su carpeta (saves/<id>.serveur/ de una partida hospedada, o la
 * carpeta --data de un servidor dedicado):
 * - serveur.json: opciones;
 * - cle_serveur.g55: semilla de la clave Ed25519 del servidor (su huella la recuerdan los clientes);
 * - gestionnaires.txt: "proprietaire <uid> # pseudo" y una linea "<uid> # pseudo" por gestionnaire; se puede editar a mano y
 *   se vuelve a leer al cambiar (el pseudo es solo informativo, cuenta el uid);
 * - bannis.txt: una linea "<uid> # pseudo" por jugador prohibido;
 * - droits.txt: "<uid> creative licenses # pseudo", los derechos (Msg.Grant) dados en el juego, uno o los dos por linea; se
 *   edita a mano como gestionnaires.txt (el propietario los tiene todos sin estar en el);
 * - chat.log: todos los mensajes del chat, privados incluidos; serveur.log: conexiones, rechazos, ordenes. Al pasar de LOG_MAX,
 *   cada uno pasa a .1 (y el .1 a .2): el disco del anfitrion no se llena.
 * En el servidor de Eternaltwin (Node) no hay carpeta: los mismos archivos son filas de la tabla server_files de PostgreSQL
 * (PgStore, por su nombre: "serveur.json", "gestionnaires.txt"...; se editan con UPDATE y se vuelven a leer igual), y los
 * registros salen por la salida estandar (el chat con "[chat] " delante).
 */
class ServerFiles {

	public var dir(default, null) : String;
	public var options(default, null) : ServerOptions;
	public var ownerUid(default, null) : String;
	public var managers(default, null) = new Map<String, Bool>();
	public var banned(default, null) = new Map<String, Bool>();
	/** derechos dados (droits.txt): Msg.Grant de cada uid */
	public var grants(default, null) = new Map<String, Int>();
	/** contenido de cada archivo editable a mano tal como se aplico, y el leido la vez anterior aun sin aplicar (fresh) */
	var stamps = new Map<String, String>();
	var seen = new Map<String, String>();
	/** archivos que no se pueden leer o han desaparecido, ya apuntados en el registro */
	var warned = new Map<String, Bool>();
	var checkTime = 0.;
	/** pseudos para los comentarios de los archivos */
	public var names : String -> String;
	/** un registro (serveur.log, chat.log) que pasaria de esto (bytes) pasa a .1 antes de escribir (rotate) */
	public static var LOG_MAX = 10 << 20;
	/** bytes de cada registro (el tamano del archivo la primera vez) */
	var logSizes = new Map<String, Float>();
	/**
	 * las lineas de una conexion antes de entrar (logConnection): como mucho CONN_LINES cada CONN_WINDOW s; las de mas se cuentan
	 * (connHidden, la direccion de la ultima en connLast) y salen en una sola linea antes de la siguiente que se escriba
	 */
	public static inline var CONN_LINES = 20;
	public static inline var CONN_WINDOW = 10.;
	var connAt = -1.;
	var connLines = 0;
	var connHidden = 0;
	var connLast = "";

	public function new( dir : String ) {
		this.dir = dir;
		#if !nodejs
		sys.FileSystem.createDirectory(dir);
		#end
		options = loadOptions();
		reloadLists(true);
	}

	// ---------------------------------------------------------------- opciones

	function defaults() : ServerOptions {
		return { name : "Galaxy 55", port : 55055, passwordHash : "", passwordSalt : "", lanVisible : true, upnp : false, deathDrop : true, idleMinutes : ServerIdle.MINUTES, test : false };
	}

	function loadOptions() : ServerOptions {
		var o = defaults();
		var path = dir + "/serveur.json";
		// bloqueado por otro programa: sin sus opciones (la contrasena) el servidor no arranca (antes, las de siempre, sin contrasena)
		var text = readText(path, true);
		if( text == null ) throw "serveur.json cannot be read (is another program using it?): the server does not start without its options";
		if( text != "" ) {
			try {
				var j : Dynamic = haxe.Json.parse(text);
				if( Std.isOfType(j.name, String) ) o.name = cleanName(j.name);
				if( Std.isOfType(j.port, Int) && j.port > 0 && j.port < 65536 ) o.port = j.port;
				if( Std.isOfType(j.passwordHash, String) ) o.passwordHash = j.passwordHash;
				if( Std.isOfType(j.passwordSalt, String) ) o.passwordSalt = j.passwordSalt;
				if( Std.isOfType(j.lanVisible, Bool) ) o.lanVisible = j.lanVisible;
				if( Std.isOfType(j.upnp, Bool) ) o.upnp = j.upnp;
				if( Std.isOfType(j.deathDrop, Bool) ) o.deathDrop = j.deathDrop;
				if( Std.isOfType(j.idleMinutes, Int) && j.idleMinutes >= 0 && j.idleMinutes <= Msg.IDLE_MAX ) o.idleMinutes = j.idleMinutes;
				if( Std.isOfType(j.test, Bool) ) o.test = j.test;
			} catch( e : Dynamic ) {
				// estropeado a mano: se aparta para poder arreglarlo (serveur.json.bad) antes de escribir las de siempre
				try #if nodejs writeAtomic(path + ".bad", text) #else sys.io.File.saveContent(path + ".bad", text) #end catch( _ : Dynamic ) {}
				o = defaults();
				log("serveur.json unreadable (" + e + "): using the default values (the file is kept as serveur.json.bad)");
			}
		}
		options = o;
		saveOptions();
		return o;
	}

	public function saveOptions() {
		write("serveur.json", haxe.Json.stringify(options, null, "\t"));
	}

	/** escribe uno de sus archivos (writeAtomic); si no se puede, lo apunta y sigue (lo de la memoria vale hasta el siguiente intento) */
	function write( name : String, content : String ) : Bool {
		if( writeAtomic(dir + "/" + name, content) ) return true;
		log("cannot write " + name + " (" + lastWriteError + "): kept in memory, written at the next change");
		return false;
	}

	/** por caracteres (SafeText): copiar unidad a unidad lanzaba con cualquier emoji y cortar por unidades dejaba medio par */
	public static function cleanName( s : String ) : String {
		var r = SafeText.clean(s, Msg.SERVER_NAME_MAX);
		return r == "" ? "Galaxy 55" : r;
	}

	public function setPassword( pwd : String ) {
		if( pwd == null || pwd == "" ) {
			options.passwordHash = "";
			options.passwordSalt = "";
		} else {
			options.passwordSalt = SecureRandom.bytes(16).toHex();
			options.passwordHash = PasswordHash.make(pwd, options.passwordSalt);
		}
		saveOptions();
	}

	public inline function hasPassword() return options.passwordHash != "";

	/** lento a proposito (PasswordHash, ~0,1 s): GameServer.admit deja pasar uno por segundo */
	public function checkPassword( pwd : String ) : Bool {
		if( !hasPassword() ) return true;
		if( pwd == null ) pwd = "";
		if( PasswordHash.isCurrent(options.passwordHash) ) return PasswordHash.check(pwd, options.passwordSalt, options.passwordHash);
		// el SHA-256 de antes: si acierta, se rehace con PBKDF2 (otra sal) y se guarda
		var h = haxe.crypto.Sha256.encode(options.passwordSalt + pwd);
		if( !Nacl.equals(Bytes.ofString(h), 0, Bytes.ofString(options.passwordHash), 0, h.length) || h.length != options.passwordHash.length ) return false;
		setPassword(pwd);
		log("server password: old SHA-256 hash replaced by PBKDF2");
		return true;
	}

	// ---------------------------------------------------------------- clave del servidor

	/** claves Ed25519 del servidor (la semilla se crea la primera vez) */
	public function serverKeys() : { pk : Bytes, sk : Bytes } {
		var path = dir + "/cle_serveur.g55";
		var seed : Bytes = null;
		var text = readText(path, true);
		if( text != "" ) {
			try {
				var j : Dynamic = haxe.Json.parse(text);
				seed = haxe.crypto.Base64.decode(j.seed);
				if( seed.length != 32 ) seed = null;
			} catch( e : Dynamic ) seed = null;
			if( seed == null ) throw "cle_serveur.g55 unreadable: no new key is made (players would see another server); fix it or delete it";
		}
		if( seed == null ) {
			seed = SecureRandom.keyBytes(32);
			if( SecureRandom.lastKeyWeak ) log("WARNING: server key made without system randomness (seed and timings only)");
			// una clave que no se guarda cambiaria en cada arranque (los jugadores verian otro servidor): sin ella no se arranca
			if( !writeAtomic(path, haxe.Json.stringify({ v : 1, seed : haxe.crypto.Base64.encode(seed), warning : "Server key: never give it to anyone." }, null, "	")) )
				throw "cannot write cle_serveur.g55 (" + lastWriteError + ")";
		}
		return Nacl.signKeyPair(seed);
	}

	// ---------------------------------------------------------------- gestionnaires y prohibidos

	/**
	 * vuelve a leer los archivos si han cambiado (cada 2 s desde GameServer.pump); true si algo cambio. Acabado el rato, las lineas
	 * de conexion contadas salen aunque no llegue nada mas (logConnection)
	 */
	public function poll( dt : Float ) : Bool {
		checkTime -= dt;
		if( checkTime > 0 ) return false;
		if( connHidden > 0 ) {
			var t = haxe.Timer.stamp();
			if( t < connAt || t - connAt >= CONN_WINDOW ) connSummary();
		}
		var changed = reloadLists(false);
		// un cambio visto y aun sin tomar (fresh) se vuelve a mirar enseguida
		checkTime = seen.keys().hasNext() ? 0.5 : 2;
		return changed;
	}

	function reloadLists( force : Bool ) : Bool {
		var changed = false;
		var ms = fresh("gestionnaires.txt", force, true);
		if( ms != null ) {
			ownerUid = null;
			managers = new Map();
			for( l in lines(ms) ) {
				var f = l.split(" ");
				// "proprietaire": los archivos escritos antes de pasar el servidor al ingles
				if( (f[0] == "owner" || f[0] == "proprietaire") && f.length > 1 && isUid(f[1]) ) {
					ownerUid = f[1];
					managers.set(f[1], true);
				} else if( isUid(f[0]) ) managers.set(f[0], true);
			}
			changed = true;
		}
		var bs = fresh("bannis.txt", force, false);
		if( bs != null ) {
			banned = new Map();
			for( l in lines(bs) ) {
				var f = l.split(" ");
				if( isUid(f[0]) ) banned.set(f[0], true);
			}
			changed = true;
		}
		var gs = fresh("droits.txt", force, false);
		if( gs != null ) {
			grants = new Map();
			for( l in lines(gs) ) {
				var f = l.split(" ").filter(w -> w != "");
				if( !isUid(f[0]) ) continue;
				var g = 0;
				for( w in f ) g |= w == "creative" ? (GCreative : Int) : w == "licenses" ? (GLicenses : Int) : 0;
				if( g != 0 ) grants.set(f[0], g);
			}
			changed = true;
		}
		return changed;
	}

	/**
	 * Lo nuevo de un archivo que se edita a mano, o null si no hay nada que aplicar (cambio del port: antes se tomaba tal cual cada
	 * 2 s). Un cambio se aplica cuando se ha leido igual dos veces seguidas (con medio segundo entre las dos): un editor que lo
	 * escribe en dos veces no deja ver un archivo a medias. Uno que no se puede leer (bloqueado por otro programa) no cambia nada, ni gestionnaires.txt desaparecido
	 * (keepIfGone): sin el, el propietario dejaba de serlo y el siguiente que entraba pasaba a ser el propietario. Al arrancar
	 * (force) se toma tal cual; si no se puede leer, el servidor no arranca.
	 */
	function fresh( name : String, force : Bool, keepIfGone : Bool ) : Null<String> {
		var path = dir + "/" + name;
		var s = readText(path, force);
		if( force ) {
			if( s == null ) throw name + " cannot be read (is another program using it?): the server does not start without it";
			stamps.set(name, s);
			seen.remove(name);
			return s;
		}
		if( s == stamps.get(name) ) {
			if( warned.remove(name) ) log(name + " can be read again");
			seen.remove(name);
			return null;
		}
		var gone = s == "" && keepIfGone && stamps.get(name) != "" && !exists(path);
		if( s == null || gone ) {
			if( !warned.exists(name) ) log(name + (gone ? " has disappeared" : " cannot be read") + ": keeping what it said until it is back");
			warned.set(name, true);
			seen.remove(name);
			return null;
		}
		if( warned.remove(name) ) log(name + " can be read again");
		if( seen.get(name) != s ) {
			seen.set(name, s);
			return null;
		}
		seen.remove(name);
		stamps.set(name, s);
		return s;
	}

	/**
	 * Contenido de un archivo del servidor, o si falta, el que dejo una escritura cortada (writeAtomic: el .tmp entero, si no el
	 * .bak). "" si no hay ninguno; null si existe y no se puede leer (bloqueado por otro programa: antivirus, sincronizacion). retry:
	 * se insiste unos 2 s (al arrancar; el bucle del servidor no espera)
	 */
	public static function readText( path : String, retry = false ) : Null<String> {
		#if nodejs
		var s = PgStore.current.file(haxe.io.Path.withoutDirectory(path));
		return s == null ? "" : s;
		#else
		for( p in [path, path + ".tmp", path + ".bak"] ) {
			if( !sys.FileSystem.exists(p) ) continue;
			var n = 0;
			while( true ) {
				try return sys.io.File.getContent(p) catch( e : Dynamic ) {}
				if( !retry || ++n >= 20 ) return null;
				Sys.sleep(0.1);
			}
		}
		return "";
		#end
	}

	/**
	 * Ya ha entrado alguien en el servidor de la carpeta dir (anadido del port): gestionnaires.txt se escribe al entrar el primer
	 * jugador (setOwner), y es entonces cuando el anfitrion pasa su partida guardada al servidor (GameServer.hostSave). Una carpeta
	 * sin el no tiene ninguna partida: la que dejaba un servidor que no llego a abrir su puerto (GalaxyApp.hasServer)
	 */
	public static function hasPlayers( dir : String ) : Bool {
		var path = dir + "/gestionnaires.txt";
		// sus copias de writeAtomic tambien: un corte a mitad de escribirlo no la deja sin partida
		for( p in [path, path + ".tmp", path + ".bak"] ) if( exists(p) ) return true;
		return false;
	}

	/** el archivo existe (en Node: su fila en server_files) */
	static function exists( path : String ) : Bool {
		#if nodejs
		return PgStore.current.file(haxe.io.Path.withoutDirectory(path)) != null;
		#else
		return sys.FileSystem.exists(path);
		#end
	}

	/** las lineas con algo de un archivo de listas (lo que va tras # es un comentario) */
	static function lines( content : String ) : Array<String> {
		var out = [];
		for( l in content.split("\n") ) {
			var s = l;
			var h = s.indexOf("#");
			if( h >= 0 ) s = s.substr(0, h);
			s = StringTools.trim(s);
			if( s != "" ) out.push(s);
		}
		return out;
	}

	static function isUid( s : String ) : Bool {
		if( s == null || s.length != 16 ) return false;
		for( i in 0...16 ) {
			var c = s.charCodeAt(i);
			if( !((c >= "0".code && c <= "9".code) || (c >= "a".code && c <= "f".code)) ) return false;
		}
		return true;
	}

	public function nameOf( uid : String ) : String {
		var n = names == null ? null : names(uid);
		return n == null ? "?" : n;
	}

	public function setOwner( uid : String ) {
		ownerUid = uid;
		managers.set(uid, true);
		saveManagers();
	}

	public function setManager( uid : String, on : Bool ) {
		if( uid == ownerUid ) return;
		if( on ) managers.set(uid, true) else managers.remove(uid);
		saveManagers();
	}

	public function setBanned( uid : String, on : Bool ) {
		if( uid == ownerUid ) return;
		if( on ) banned.set(uid, true) else banned.remove(uid);
		var s = new StringBuf();
		s.add("# Players banned from the server: one id per line (the nickname after # is only a reminder).\n");
		for( u in banned.keys() ) s.add(u + " # " + nameOf(u) + "\n");
		saveList("bannis.txt", s.toString());
	}

	public function setGrant( uid : String, g : Grant, on : Bool ) {
		var cur = grants.exists(uid) ? grants.get(uid) : 0;
		var v = on ? cur | g : cur & ~(g : Int);
		if( v == 0 ) grants.remove(uid) else grants.set(uid, v);
		var s = new StringBuf();
		s.add("# Rights given in game, apart from the manager role: \"<id> creative licenses\" (creative mode, unlimited licenses).
");
		s.add("# One id per line with one or both words; the nickname after # is only a reminder. The owner has them all.
");
		for( u in grants.keys() ) {
			var v = grants.get(u);
			s.add(u + (v & (GCreative : Int) != 0 ? " creative" : "") + (v & (GLicenses : Int) != 0 ? " licenses" : "") + " # " + nameOf(u) + "
");
		}
		saveList("droits.txt", s.toString());
	}

	function saveManagers() {
		var s = new StringBuf();
		s.add("# Server managers. \"owner <id>\": the owner (can only be removed in this file).\n");
		s.add("# One id per line; the nickname after # is only a reminder.\n");
		if( ownerUid != null ) s.add("owner " + ownerUid + " # " + nameOf(ownerUid) + "\n");
		for( u in managers.keys() ) if( u != ownerUid ) s.add(u + " # " + nameOf(u) + "\n");
		saveList("gestionnaires.txt", s.toString());
	}

	/** escribe un archivo de listas; escrito, es lo que ya esta aplicado (no se vuelve a leer como un cambio) */
	function saveList( name : String, content : String ) {
		if( !write(name, content) ) return;
		stamps.set(name, content);
		seen.remove(name);
	}

	// ---------------------------------------------------------------- registros

	static function now() : String return DateTools.format(Date.now(), "%Y-%m-%d %H:%M:%S");

	public function log( s : String ) {
		connSummary();
		writeLog(s);
	}

	function writeLog( s : String ) {
		append("serveur.log", now() + " " + s);
		#if !nodejs
		if( echo ) Sys.println(s);
		#end
	}

	/**
	 * una linea de una conexion que aun no ha entrado (llegada, rechazo; from: su direccion). Cambio del port: antes una por
	 * conexion TCP aceptada, sin limite, y un bucle de conexiones llenaba el disco del anfitrion; ahora CONN_LINES cada
	 * CONN_WINDOW s y las demas contadas (como GameServer.refusedFull). Un salto de la hora empieza otro rato
	 */
	public function logConnection( s : String, from : String ) {
		var t = haxe.Timer.stamp();
		if( connAt < 0 || t < connAt || t - connAt >= CONN_WINDOW ) {
			connSummary();
			connAt = t;
			connLines = 0;
		}
		if( connLines < CONN_LINES ) {
			connLines++;
			writeLog(s);
			return;
		}
		connHidden++;
		connLast = from;
	}

	/** las lineas de conexion contadas y no escritas, en una */
	function connSummary() {
		if( connHidden == 0 ) return;
		var n = connHidden;
		connHidden = 0;
		writeLog(n + " more connection line(s) not written: too many connections (last from " + connLast + ")");
	}

	/** escribir tambien el registro en la consola (servidor dedicado) */
	public var echo = false;

	public function chat( s : String ) append("chat.log", now() + " " + s);

	function append( file : String, line : String ) {
		#if nodejs
		// la salida estandar: la guarda y la rota el sistema (journald)
		Sys.println((file == "chat.log" ? "[chat] " : "") + line);
		#else
		try {
			var path = dir + "/" + file, data = line + "\n";
			var size = logSizes.get(file);
			if( size == null ) size = fileSize(path);
			// en modo texto, Windows escribe \r\n
			var n = haxe.io.Bytes.ofString(data).length + (WINDOWS ? 1 : 0);
			if( size > 0 && size + n > LOG_MAX ) {
				if( rotate(path) ) size = 0;
				// no se puede apartar (abierto en otro programa): mejor perder lineas que llenar el disco
				else if( size + n > LOG_MAX * 2. ) return;
			}
			var o = sys.io.File.append(path, false);
			o.writeString(data);
			o.close();
			logSizes.set(file, size + n);
		} catch( e : Dynamic ) {}
		#end
	}

	#if !nodejs
	static var WINDOWS = Sys.systemName() == "Windows";

	/** bytes del archivo (0 si no esta); uno de mas de 2 GB (de antes de la rotacion) como lleno */
	static function fileSize( path : String ) : Float {
		if( !sys.FileSystem.exists(path) ) return 0;
		var n : Float = sys.FileSystem.stat(path).size;
		return n < 0 ? LOG_MAX * 4. : n;
	}

	/** path pasa a path.1 y el .1 a .2 (el .2 de antes se borra); false si no se pudo (path sigue igual) */
	static function rotate( path : String ) : Bool {
		try {
			if( sys.FileSystem.exists(path + ".2") ) sys.FileSystem.deleteFile(path + ".2");
			if( sys.FileSystem.exists(path + ".1") ) sys.FileSystem.rename(path + ".1", path + ".2");
			sys.FileSystem.rename(path, path + ".1");
			return true;
		} catch( e : Dynamic ) {
			return false;
		}
	}
	#end

	/** por que fallo el ultimo writeAtomic */
	public static var lastWriteError(default, null) : String;

	/**
	 * Escribe un archivo sin perderlo si se corta a mitad (cambio del port: antes se borraba y luego se renombraba, y un corte entre
	 * los dos lo perdia): el contenido a .tmp, el de antes a .bak, el .tmp a su sitio y fuera el .bak (en Windows renombrar no pisa
	 * un archivo que existe). Tras un corte siempre queda uno entero que readText lee. false si no se pudo (bloqueado, disco lleno):
	 * el de antes sigue en su sitio
	 */
	public static function writeAtomic( path : String, content : String ) : Bool {
		#if nodejs
		PgStore.current.setFile(haxe.io.Path.withoutDirectory(path), content);
		return true;
		#else
		var tmp = path + ".tmp", bak = path + ".bak";
		try {
			sys.io.File.saveContent(tmp, content);
			if( sys.FileSystem.exists(bak) ) sys.FileSystem.deleteFile(bak);
			if( sys.FileSystem.exists(path) ) sys.FileSystem.rename(path, bak);
			sys.FileSystem.rename(tmp, path);
		} catch( e : Dynamic ) {
			if( !sys.FileSystem.exists(path) && sys.FileSystem.exists(bak) ) try sys.FileSystem.rename(bak, path) catch( _ : Dynamic ) {}
			lastWriteError = Std.string(e);
			return false;
		}
		try sys.FileSystem.deleteFile(bak) catch( e : Dynamic ) {}
		return true;
		#end
	}
}
