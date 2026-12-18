import js.lib.Promise;
import js.node.buffer.Buffer;
import js.node.http.IncomingMessage;
import js.node.http.ServerResponse;
import WebStore;

/** lo que NodeHttp necesita de fuera: las variables de Katal (.env) y el estado del servidor para /api/status */
typedef NodeHttpConfig = {
	/** la direccion publica del juego (SELF_URL de Katal): https://galaxy55.eternaltwin.org */
	var selfUrl : Null<String>;
	/** Eternaltwin (ETERNALTWIN_URL), su client_id y su secreto (ETERNALTWIN_CLIENT_ID, ETERNALTWIN_CLIENT_SECRET) */
	var etwinUrl : Null<String>;
	var clientId : Null<String>;
	var clientSecret : Null<String>;
	/** solo para desarrollo: carpeta con el juego web que se sirve tal cual (GALAXY55_WEB_DIR); en produccion la sirve nginx */
	var webDir : Null<String>;
	var status : Void -> { name : String, version : String, online : Int };
	/** la cuenta ya tiene partida en el mundo de Eternaltwin (GET /api/session: played, el boton Jouer o Continuer del juego) */
	var played : Null<String -> Null<Bool>>;
	/** la cuenta es del staff (GALAXY55_OPERATORS): la moderacion de la galeria de kubes */
	var isOperator : Null<String -> Bool>;
	/** la cuenta esta prohibida en el servidor (bannis.txt; nunca un operador): /api le contesta 403 */
	var banned : Null<String -> Bool>;
	/** una sesion se ha cerrado (POST /api/logout): el sha-256 de su token en hexadecimal (NodeServer corta su WebSocket) */
	var sessionEnded : Null<String -> Void>;
	/** la galeria de kubes (KubeGalleryHttp, /api/kubes); null: sin galeria */
	var gallery : Null<KubeGalleryStore>;
	/** los kubes del servidor (la galeria no acepta sus nombres de un jugador); null: ninguno */
	var serverKubes : Null<Void -> Array<KubeCore.NetKube>>;
	var log : String -> Void;
}

/**
 * El servidor HTTP del juego web (anadido del port, lote 3), en el puerto principal del despliegue (PORT, el main_port de Katal;
 * nginx le pasa /api y /oauth):
 * - GET /oauth/login: a Eternaltwin (/oauth/authorize), con un state en una cookie corta y apuntado aqui (de un solo uso, 10
 *   minutos); GET /oauth/callback: solo con ese state, el code por un token (/oauth/token, client_id y secreto en Basic) y el
 *   token por la cuenta (/api/v1/auth/self); se abre la sesion: un token de 32 bytes al azar en la cookie g55_session, su
 *   sha-256 en web_sessions, 30 dias. /oauth/login da AUTH_BURST state por IP y despues AUTH_PER_MINUTE por minuto.
 * - GET /api/session, POST /api/logout (borra la sesion; su WebSocket se cierra), GET /api/status (nombre, version, jugadores
 *   conectados). Lo que pide sesion contesta 403 a una cuenta prohibida en el servidor (bannis.txt).
 * - Lo que no es GET ni HEAD solo desde la pagina del juego: con Origin, y el de SELF_URL.
 * - /api/files: los archivos de la cuenta (WebStore): GET lista; GET, PUT y DELETE /api/files/<ruta>, con la version en ETag y
 *   If-Match (dos pestanas no se pisan), If-None-Match: * para crear; GET ...?previous: la version anterior.
 * - /api/kubes: la galeria de kubes (KubeGalleryHttp).
 * - Con GALAXY55_WEB_DIR, el resto se sirve de esa carpeta (desarrollo).
 * - Limites de /api (429 con Retry-After): por IP (IP_BURST, IP_PER_MINUTE), por cuenta con sesion (ACCOUNT_BURST,
 *   ACCOUNT_PER_MINUTE) y para lo que escribe en la cuenta (WRITE_BURST, WRITE_PER_MINUTE); la base, como mucho 2 de sus 4
 *   conexiones para las paginas (PgGate: 503 si esta ocupada).
 * sessionOf: la sesion de una peticion por su cookie (la usara tambien el WebSocket del juego).
 */
class NodeHttp {

	/** nombres de las cookies; en https con el prefijo __Host- (sin Domain, Path=/, Secure: otro sitio de *.eternaltwin.org
	    no puede poner una suya en su lugar) */
	public static inline var SESSION_COOKIE = "g55_session";
	static inline var STATE_COOKIE = "g55_oauth";
	static inline var STATE_SECONDS = 600;
	/** state esperando su vuelta como mucho: con mas, se olvida el mas antiguo (memoria acotada aunque lleguen muchas IP) */
	static inline var STATES_MAX = 20000;
	/**
	 * state de /oauth/login por IP: 20 seguidos y despues 4 por minuto (una casa o una clase detras de la misma IP entra 20 veces
	 * seguidas). /oauth/callback solo llama a Eternaltwin con uno de ellos, una vez: como mucho lo mismo por IP. Un callback con
	 * otro state gasta tambien del cubo de su IP (429 si esta vacio), sin llamar a nadie
	 */
	static inline var AUTH_BURST = 20;
	static inline var AUTH_PER_MINUTE = 4;
	/**
	 * Limites de /api, medidos con un jugador normal (entrar, la galeria en sus tres vistas con busqueda, vista 3D y tres "Voir
	 * plus", el juego y su WebSocket): 76 peticiones en el peor minuto, 28 en el peor segundo (las imagenes de una pagina de la
	 * galeria). Por IP, todo /api salvo /api/status (no toca la base) y el WebSocket /ws: 300 seguidas y 300 por minuto (unos 4
	 * jugadores asi detras de la misma IP). Por cuenta, lo que pide sesion: 120 seguidas y 120 por minuto. Lo que escribe en la
	 * cuenta (archivos de hasta 2 MiB, kubes mandados a la galeria): 20 seguidas y 10 por minuto (el juego guarda cada 2 minutos;
	 * la galeria acepta 10 kubes al dia). El staff (GALAXY55_OPERATORS) no tiene limite por cuenta
	 */
	static inline var IP_BURST = 300;
	static inline var IP_PER_MINUTE = 300;
	static inline var ACCOUNT_BURST = 120;
	static inline var ACCOUNT_PER_MINUTE = 120;
	static inline var WRITE_BURST = 20;
	static inline var WRITE_PER_MINUTE = 10;
	static inline var FETCH_MS = 15000;
	/** purga de las sesiones caducadas: cada hora */
	static inline var PURGE_MS = 3600 * 1000;

	public var store(default, null) : WebStore;
	/** el servidor HTTP (NodeWsListener engancha alli el WebSocket del juego, /ws) */
	public var server(default, null) : js.node.http.Server;
	var config : NodeHttpConfig;
	var log : String -> Void;
	/** SELF_URL sin la barra final, su origen (para Origin) y si las cookies llevan Secure */
	var selfUrl : String;
	var selfOrigin : String;
	var secure : Bool;
	var sessionName = SESSION_COOKIE;
	var stateName = STATE_COOKIE;
	var etwinUrl : String;
	var webRoot : String;
	var purgeTimer : js.node.Timers.Timeout;
	var closed = false;
	var gallery : KubeGalleryHttp;
	/** los state dados por /oauth/login que esperan su /oauth/callback -> cuando caducan (ms); en orden de llegada */
	var states = new js.lib.Map<String, Float>();
	var authLimit = new RateLimit(AUTH_BURST, AUTH_PER_MINUTE);
	var ipLimit = new RateLimit(IP_BURST, IP_PER_MINUTE);
	var accountLimit = new RateLimit(ACCOUNT_BURST, ACCOUNT_PER_MINUTE);
	var writeLimit = new RateLimit(WRITE_BURST, WRITE_PER_MINUTE);
	/** peticiones rechazadas porque la base estaba ocupada (503), para el registro: una linea por minuto como mucho */
	var busyCount = 0;
	var busyLogged = -1e9;

	function new( store : WebStore, config : NodeHttpConfig ) {
		this.store = store;
		this.config = config;
		log = config.log;
		selfUrl = trimSlash(config.selfUrl);
		etwinUrl = trimSlash(config.etwinUrl);
		if( selfUrl != null ) {
			var u : Dynamic = try js.Syntax.code("new URL({0})", selfUrl) catch( e : Dynamic ) null;
			if( u == null ) {
				log("SELF_URL: not a URL (" + selfUrl + "), Eternaltwin login disabled");
				selfUrl = null;
			} else {
				selfOrigin = u.origin;
				secure = u.protocol == "https:";
				if( secure ) {
					sessionName = "__Host-" + SESSION_COOKIE;
					stateName = "__Host-" + STATE_COOKIE;
				}
			}
		}
		if( config.webDir != null ) webRoot = js.node.Path.resolve(config.webDir);
		if( config.gallery != null ) gallery = new KubeGalleryHttp(this, config.gallery, isOperator, config.serverKubes != null ? config.serverKubes : () -> []);
	}

	/** la cuenta es del staff (GALAXY55_OPERATORS) */
	function isOperator( etwinId : String ) : Bool {
		return config.isOperator != null && config.isOperator(etwinId);
	}

	static function trimSlash( s : Null<String> ) : Null<String> {
		if( s == null ) return null;
		while( StringTools.endsWith(s, "/") ) s = s.substr(0, s.length - 1);
		return s == "" ? null : s;
	}

	/** se puede entrar con Eternaltwin (estan SELF_URL, ETERNALTWIN_URL, el client_id y el secreto) */
	public var loginEnabled(get, never) : Bool;
	function get_loginEnabled() return selfUrl != null && etwinUrl != null && config.clientId != null && config.clientSecret != null;

	/** escucha en host:port; un puerto ocupado se sabe despues (onError) */
	public static function open( host : String, port : Int, store : WebStore, config : NodeHttpConfig, onListening : Void -> Void, onError : Dynamic -> Void ) : NodeHttp {
		var h = new NodeHttp(store, config);
		h.server = js.node.Http.createServer(function( req : IncomingMessage, res : ServerResponse ) h.handle(req, res));
		// las conexiones que no mandan la peticion entera a tiempo se cierran (lo de Node por defecto, aqui explicito)
		(h.server : Dynamic).requestTimeout = 60000;
		(h.server : Dynamic).headersTimeout = 30000;
		h.server.on("error", onError);
		h.server.listen(port, host, onListening);
		h.purgeTimer = js.Node.setInterval(h.purge, PURGE_MS);
		(h.purgeTimer : Dynamic).unref();
		if( !h.loginEnabled ) config.log("web: Eternaltwin login disabled (SELF_URL, ETERNALTWIN_URL, ETERNALTWIN_CLIENT_ID and ETERNALTWIN_CLIENT_SECRET are needed)");
		return h;
	}

	public function close() {
		if( closed ) return;
		closed = true;
		if( purgeTimer != null ) js.Node.clearInterval(purgeTimer);
		server.close();
		(server : Dynamic).closeIdleConnections();
	}

	function purge() {
		store.purgeSessions().then(function( n : Int ) {
			if( n > 0 ) log("web: " + n + " expired session(s) removed");
			return null;
		}, function( e : Dynamic ) {
			log("web: cannot remove the expired sessions (" + errorText(e) + ")");
			return null;
		});
	}

	// ---------------------------------------------------------------- sesion

	static var TOKEN = ~/^[A-Za-z0-9_\-]{43}$/;

	/** las cookies de una peticion */
	static function cookies( req : IncomingMessage ) : Map<String, String> {
		var out = new Map<String, String>();
		var h : String = req.headers.get("cookie");
		if( h == null ) return out;
		for( part in h.split(";") ) {
			var i = part.indexOf("=");
			if( i <= 0 ) continue;
			var k = StringTools.trim(part.substr(0, i));
			if( !out.exists(k) ) out.set(k, StringTools.trim(part.substr(i + 1)));
		}
		return out;
	}

	function sessionToken( req : IncomingMessage ) : Null<String> {
		var t = cookies(req).get(sessionName);
		return t != null && TOKEN.match(t) ? t : null;
	}

	/** la sesion de la peticion como la guarda la base (sha-256 del token en hexadecimal); null sin cookie */
	public function sessionKey( req : IncomingMessage ) : Null<String> {
		var t = sessionToken(req);
		return t == null ? null : WebStore.hashToken(t).toString("hex");
	}

	/** la sesion de la peticion (cookie g55_session); null sin cookie, caducada o desconocida */
	public function sessionOf( req : IncomingMessage ) : Promise<Null<WebSession>> {
		var t = sessionToken(req);
		return t == null ? Promise.resolve(null) : store.findSession(t);
	}

	/**
	 * la sesion de una conexion al WebSocket del juego (/ws), con el limite por IP de /api: null sin sesion, por encima del limite
	 * o con la base ocupada (401)
	 */
	public function socketSession( req : IncomingMessage ) : Promise<Null<WebSession>> {
		if( ipLimit.take(RateLimit.ipKey(clientIp(req))) > 0 ) return Promise.resolve(null);
		return sessionOf(req).catchError(function( e : Dynamic ) : Null<WebSession> {
			if( !PgGate.isBusy(e) ) throw e;
			noteBusy();
			return null;
		});
	}

	function cookie( name : String, value : String, path : String, maxAge : Int ) : String {
		return name + "=" + value + "; Path=" + path + "; Max-Age=" + maxAge + "; HttpOnly; SameSite=Lax" + (secure ? "; Secure" : "");
	}

	static function randomToken( bytes : Int ) : String {
		return (js.node.Crypto.randomBytes(bytes) : Buffer).toString("base64url");
	}

	/** la IP del jugador (X-Real-IP solo si viene del nginx de la misma maquina, como en el WebSocket) */
	static inline function clientIp( req : IncomingMessage ) : String return NodeWsListener.clientIp(req);

	// ---------------------------------------------------------------- peticiones

	function handle( req : IncomingMessage, res : ServerResponse ) {
		var url : String = req.url;
		var q = url.indexOf("?");
		var rawPath = q < 0 ? url : url.substr(0, q);
		var query = q < 0 ? "" : url.substr(q + 1);
		var path = decode(rawPath);
		var method : String = req.method;
		if( path == null || path.indexOf("\x00") >= 0 ) {
			sendError(res, 400, "bad_path", "invalid path");
			return;
		}
		// las peticiones que cambian algo solo desde la pagina del juego (ademas de SameSite=Lax en la cookie)
		if( method != "GET" && method != "HEAD" && !sameOrigin(req) ) {
			sendError(res, 403, "origin", "cross-origin request refused");
			return;
		}
		// por IP, antes de leer la sesion; /api/status no toca la base
		if( StringTools.startsWith(path, "/api/") && path != "/api/status" && !within(res, ipLimit, RateLimit.ipKey(clientIp(req))) ) return;
		var p : Promise<Dynamic> = try route(req, res, method, path, query) catch( e : Dynamic ) Promise.reject(e);
		if( p != null ) p.then(null, function( e : Dynamic ) {
			if( PgGate.isBusy(e) ) {
				noteBusy();
				if( res.headersSent ) res.destroy();
				else {
					res.setHeader("Retry-After", "5");
					sendError(res, 503, "busy", "the server is busy: try again in a few seconds");
				}
				return null;
			}
			log("web: error on " + method + " " + rawPath + ": " + errorText(e));
			if( !res.headersSent ) sendError(res, 500, "internal", "internal error");
			else res.destroy();
			return null;
		});
	}

	function noteBusy() {
		busyCount++;
		var now = haxe.Timer.stamp();
		if( now - busyLogged < 60 ) return;
		log("web: database busy, " + busyCount + " web request(s) refused (the game keeps its own connections)");
		busyCount = 0;
		busyLogged = now;
	}

	/**
	 * la peticion viene de la pagina del juego. Sin Origin no: los navegadores lo mandan siempre con PUT, POST y DELETE (fetch, aun
	 * con keepalive), y lo que no es un navegador no tiene por que escribir en una cuenta. Sin SELF_URL (desarrollo), todo vale
	 */
	function sameOrigin( req : IncomingMessage ) : Bool {
		if( selfOrigin == null ) return true;
		var origin : String = req.headers.get("origin");
		return origin == selfOrigin;
	}

	/** null si la respuesta ya esta dada; si no, la promesa de la respuesta */
	function route( req : IncomingMessage, res : ServerResponse, method : String, path : String, query : String ) : Null<Promise<Dynamic>> {
		switch( path ) {
			case "/oauth/login":
				if( !allow(res, method, ["GET"]) ) return null;
				login(req, res, queryParams(query));
				return null;
			case "/oauth/callback":
				if( !allow(res, method, ["GET"]) ) return null;
				return callback(req, res, queryParams(query));
			case "/api/session":
				if( !allow(res, method, ["GET"]) ) return null;
				return sessionOf(req).then(function( s : WebSession ) {
					// portal: el Eternaltwin del servidor (ETERNALTWIN_URL), para los enlaces de la barra Eternaltwin (port/web/site/bar.js)
					var o : Dynamic = s == null ? { user : null, login : loginEnabled ? "/oauth/login" : null, portal : etwinUrl }
						: { user : { id : s.etwinId, name : accountName(s.name) }, expires : s.expires, played : config.played == null ? null : config.played(s.etwinId),
							staff : isOperator(s.etwinId), portal : etwinUrl };
					sendJson(res, 200, o);
					return null;
				});
			case "/api/logout":
				if( !allow(res, method, ["POST"]) ) return null;
				var t = sessionToken(req);
				var p : Promise<Dynamic> = t == null ? Promise.resolve(null) : store.deleteSession(t);
				return p.then(function(_) {
					// y su WebSocket, si el juego sigue abierto en otra pestana
					if( t != null && config.sessionEnded != null ) config.sessionEnded(WebStore.hashToken(t).toString("hex"));
					res.setHeader("Set-Cookie", cookie(sessionName, "", "/", 0));
					res.statusCode = 204;
					noStore(res);
					res.end();
					return null;
				});
			case "/api/status":
				if( !allow(res, method, ["GET"]) ) return null;
				var st = config.status();
				sendJson(res, 200, { name : st.name, version : st.version, online : st.online });
				return null;
			case "/api/files":
				if( !allow(res, method, ["GET"]) ) return null;
				return withSession(req, res, s -> store.listFiles(s.etwinId).then(function( files : Array<WebFileInfo> ) {
					var used = 0;
					for( f in files ) used += f.size;
					sendJson(res, 200, { files : files, used : used, quota : WebStore.QUOTA, maxFile : WebStore.MAX_FILE, maxSaves : WebStore.MAX_SAVES });
					return null;
				}));
			default:
		}
		if( StringTools.startsWith(path, "/api/files/") ) return files(req, res, method, path.substr("/api/files/".length), query);
		if( gallery != null && (path == "/api/kubes" || StringTools.startsWith(path, "/api/kubes/")) ) return gallery.route(req, res, method, path.substr("/api/kubes".length), query);
		if( StringTools.startsWith(path, "/api/") || path == "/api" || StringTools.startsWith(path, "/oauth/") ) {
			sendError(res, 404, "not_found", "unknown endpoint");
			return null;
		}
		if( webRoot != null && (method == "GET" || method == "HEAD") ) {
			serveStatic(req, res, method, path);
			return null;
		}
		sendError(res, 404, "not_found", "not found");
		return null;
	}

	/**
	 * el nombre de la cuenta de Eternaltwin que ven las paginas (site.js, WebMain): sin invisibles ni cambios de sentido (un U+202E
	 * daba la vuelta a lo que seguia, "Deconnexion" incluido) ni saltos de linea. Las paginas lo ponen con textContent
	 */
	static function accountName( name : String ) : String {
		var n = SafeText.clean(name, 64);
		return n == "" ? "?" : n;
	}

	function allow( res : ServerResponse, method : String, methods : Array<String> ) : Bool {
		if( methods.indexOf(method) >= 0 ) return true;
		res.setHeader("Allow", methods.join(", "));
		sendError(res, 405, "method", "method not allowed");
		return false;
	}

	/** decodeURIComponent; null si no es valido */
	static function decode( s : String ) : Null<String> {
		return try (js.Syntax.code("decodeURIComponent({0})", s) : String) catch( e : Dynamic ) null;
	}

	static function queryParams( query : String ) : Map<String, String> {
		var out = new Map<String, String>();
		for( kv in query.split("&") ) {
			if( kv == "" ) continue;
			var i = kv.indexOf("=");
			var k = decode(StringTools.replace(i < 0 ? kv : kv.substr(0, i), "+", " "));
			var v = decode(StringTools.replace(i < 0 ? "" : kv.substr(i + 1), "+", " "));
			if( k != null && v != null && !out.exists(k) ) out.set(k, v);
		}
		return out;
	}

	/** f con la sesion de la peticion (401 sin ella), dentro de los limites de la cuenta; write: escribe en la cuenta */
	function withSession( req : IncomingMessage, res : ServerResponse, f : WebSession -> Promise<Dynamic>, write = false ) : Promise<Dynamic> {
		return sessionOf(req).then(function( s : WebSession ) : Promise<Dynamic> {
			if( s == null ) {
				sendError(res, 401, "no_session", "not logged in");
				return Promise.resolve(null);
			}
			// prohibida en el servidor: ni sus archivos ni la galeria (el juego ya la rechaza al entrar)
			if( config.banned != null && config.banned(s.etwinId) ) {
				sendError(res, 403, "banned", "this account is banned from the server");
				return Promise.resolve(null);
			}
			if( !isOperator(s.etwinId) && (!within(res, accountLimit, s.etwinId) || (write && !within(res, writeLimit, s.etwinId))) )
				return Promise.resolve(null);
			return f(s);
		});
	}

	// ---------------------------------------------------------------- respuestas

	static function noStore( res : ServerResponse ) {
		res.setHeader("Cache-Control", "no-store");
		res.setHeader("X-Content-Type-Options", "nosniff");
	}

	static function sendJson( res : ServerResponse, code : Int, o : Dynamic ) {
		var body = Buffer.from(haxe.Json.stringify(o));
		res.statusCode = code;
		noStore(res);
		res.setHeader("Content-Type", "application/json; charset=utf-8");
		res.setHeader("Content-Length", Std.string(body.length));
		res.end(body);
	}

	/** la peticion pasa el limite de key; si no, 429 con Retry-After (los segundos que faltan) */
	function within( res : ServerResponse, limit : RateLimit, key : String ) : Bool {
		var wait = limit.take(key);
		if( wait == 0 ) return true;
		res.setHeader("Retry-After", Std.string(wait));
		sendError(res, 429, "rate_limited", "too many requests: try again in " + wait + " s", { retryAfter : wait });
		return false;
	}

	static function sendError( res : ServerResponse, code : Int, error : String, message : String, ?extra : Dynamic ) {
		var o : Dynamic = { error : error, message : message };
		if( extra != null ) for( f in Reflect.fields(extra) ) Reflect.setField(o, f, Reflect.field(extra, f));
		sendJson(res, code, o);
	}

	static function redirect( res : ServerResponse, location : String, ?cookies : Array<String> ) {
		res.statusCode = 302;
		noStore(res);
		if( cookies != null && cookies.length > 0 ) res.setHeader("Set-Cookie", cookies);
		res.setHeader("Location", location);
		res.end();
	}

	static function errorText( e : Dynamic ) : String {
		if( e == null ) return "?";
		var m : String = e.message;
		return m != null ? m : Std.string(e);
	}

	// ---------------------------------------------------------------- Eternaltwin (OAuth)

	/** una ruta de esta misma pagina (no otra web: "/..." sin "//"), para volver despues de entrar */
	static function localPath( p : Null<String> ) : String {
		if( p == null || p.charAt(0) != "/" || StringTools.startsWith(p, "//") || p.indexOf("\\") >= 0 || p.length > 512 ) return "/";
		// solo ASCII visible: Location no admite mas (setHeader lanzaria ERR_INVALID_CHAR y la conexion fallaria)
		for( i in 0...p.length ) {
			var c = p.charCodeAt(i);
			if( c < 33 || c > 126 ) return "/";
		}
		return p;
	}

	static function withParam( path : String, k : String, v : String ) : String {
		return path + (path.indexOf("?") >= 0 ? "&" : "?") + k + "=" + StringTools.urlEncode(v);
	}

	/** GET /oauth/login[?next=/ruta]: a la pagina de autorizacion de Eternaltwin */
	function login( req : IncomingMessage, res : ServerResponse, params : Map<String, String> ) {
		if( !loginEnabled ) {
			sendError(res, 503, "login_disabled", "Eternaltwin login is not configured on this server");
			return;
		}
		var next = localPath(params.get("next"));
		var wait = authLimit.take(RateLimit.ipKey(clientIp(req)));
		if( wait > 0 ) {
			// es una navegacion: de vuelta a la pagina, que dice que se intente mas tarde (login=error)
			res.setHeader("Retry-After", Std.string(wait));
			redirect(res, withParam(next, "login", "error"));
			return;
		}
		var state = randomToken(24);
		keepState(state);
		var url = etwinUrl + "/oauth/authorize?response_type=code"
			+ "&client_id=" + StringTools.urlEncode(config.clientId)
			+ "&redirect_uri=" + StringTools.urlEncode(selfUrl + "/oauth/callback")
			+ "&scope=base"
			+ "&state=" + StringTools.urlEncode(state);
		var value = state + "." + Buffer.from(next).toString("base64url");
		redirect(res, url, [cookie(stateName, value, "/", STATE_SECONDS)]);
	}

	/** apunta un state dado por /oauth/login; antes olvida los caducados (los primeros: todos duran lo mismo) */
	function keepState( state : String ) {
		var now = Date.now().getTime();
		var it = states.entries();
		while( true ) {
			var r = it.next();
			if( r.done || (r.value.value > now && states.size < STATES_MAX) ) break;
			states.delete(r.value.key);
		}
		states.set(state, now + STATE_SECONDS * 1000);
	}

	/** el state lo ha dado /oauth/login y no ha caducado; se gasta (de un solo uso, salga bien o no lo que sigue) */
	function useState( state : Null<String> ) : Bool {
		if( state == null ) return false;
		var expires = states.get(state);
		if( expires == null ) return false;
		states.delete(state);
		return expires > Date.now().getTime();
	}

	static function sameText( a : String, b : String ) : Bool {
		if( a == null || b == null || a.length != b.length ) return false;
		var d = 0;
		for( i in 0...a.length ) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
		return d == 0;
	}

	/** GET /oauth/callback?code=...&state=...: abre la sesion y vuelve a la pagina (?login=... si no se ha podido) */
	function callback( req : IncomingMessage, res : ServerResponse, params : Map<String, String> ) : Null<Promise<Dynamic>> {
		var saved = cookies(req).get(stateName);
		var clear = cookie(stateName, "", "/", 0);
		var dot = saved == null ? -1 : saved.indexOf(".");
		var next = dot < 0 ? "/" : localPath(try Buffer.from(saved.substr(dot + 1), "base64url").toString() catch( e : Dynamic ) null);
		if( !loginEnabled ) {
			redirect(res, withParam(next, "login", "disabled"), [clear]);
			return null;
		}
		var ip = clientIp(req);
		var state = params.get("state");
		// el state lo ha dado este servidor (useState: de un solo uso, STATE_SECONDS) y a este navegador (la cookie). Si no, ni se
		// llama a Eternaltwin: cualquiera podia mandar aqui un state con su cookie y un code inventado, y cada vez se pedia un token
		var known = useState(state);
		if( dot < 0 || !sameText(saved.substr(0, dot), state) || !known ) {
			// uno que no viene de /oauth/login gasta del cubo de la IP (el de /oauth/login ya lo ha pagado)
			if( !known && !within(res, authLimit, RateLimit.ipKey(ip)) ) return null;
			// sin la cookie (caducada, otro navegador), una respuesta que no es la de este navegador o un state ya usado o caducado
			redirect(res, withParam(next, "login", "expired"), [clear]);
			return null;
		}
		var error = params.get("error");
		var code = params.get("code");
		if( error != null || code == null || code == "" ) {
			redirect(res, withParam(next, "login", error == "access_denied" ? "denied" : "error"), [clear]);
			return null;
		}
		return etwinUser(code).then(function( u : { id : String, name : String } ) {
			var token = randomToken(32);
			return store.createSession(token, u.id, u.name).then(function( s : WebSession ) {
				// el nombre de la cuenta, sin saltos de linea ni invisibles (una linea por entrada en el registro)
				log("web: " + SafeText.clean(s.name, 64) + " logged in (Eternaltwin " + SafeText.clean(s.etwinId, 64) + ", " + ip + ")");
				redirect(res, next, [clear, cookie(sessionName, token, "/", WebStore.SESSION_DAYS * 86400)]);
				return null;
			});
		}).then(null, function( e : Dynamic ) {
			log("web: Eternaltwin login failed (" + SafeText.clean(errorText(e), 300) + ", " + ip + ")");
			if( !res.headersSent ) redirect(res, withParam(next, "login", "error"), [clear]);
			return null;
		});
	}

	function fetchJson( url : String, init : Dynamic ) : Promise<Dynamic> {
		init.signal = js.Syntax.code("AbortSignal.timeout({0})", FETCH_MS);
		var p : Promise<Dynamic> = js.Syntax.code("fetch({0}, {1})", url, init);
		return p.then(function( r : Dynamic ) : Promise<Dynamic> {
			var status : Int = r.status;
			var read : Promise<String> = r.text();
			return read.then(function( text : String ) : Dynamic {
				var o : Dynamic = try haxe.Json.parse(text) catch( e : Dynamic ) null;
				if( status < 200 || status >= 300 || o == null ) {
					// errores de Eternaltwin: { code, message }; los de OAuth (RFC 6749): { error, error_description }
					var code : Dynamic = o == null ? null : o.code != null ? o.code : o.error;
					var msg : Dynamic = o == null ? null : o.message != null ? o.message : o.error_description;
					var detail = code != null ? Std.string(code) + (msg != null ? ": " + msg : "") : text.substr(0, 200);
					throw url.split("?")[0] + " answered " + status + " (" + detail + ")";
				}
				return o;
			});
		});
	}

	/** el code por un token (Basic client_id:secreto), y el token por la cuenta: su id (UUID) y su nombre */
	function etwinUser( code : String ) : Promise<{ id : String, name : String }> {
		var basic = Buffer.from(config.clientId + ":" + config.clientSecret).toString("base64");
		var body = "grant_type=authorization_code"
			+ "&code=" + StringTools.urlEncode(code)
			+ "&redirect_uri=" + StringTools.urlEncode(selfUrl + "/oauth/callback")
			+ "&client_id=" + StringTools.urlEncode(config.clientId);
		return fetchJson(etwinUrl + "/oauth/token", {
			method : "POST",
			headers : { "Authorization" : "Basic " + basic, "Content-Type" : "application/x-www-form-urlencoded", "Accept" : "application/json" },
			body : body,
		}).then(function( t : Dynamic ) : Promise<Dynamic> {
			var access : String = t.access_token;
			if( access == null || access == "" ) throw "/oauth/token: no access_token";
			return fetchJson(etwinUrl + "/api/v1/auth/self", { headers : { "Authorization" : "Bearer " + access, "Accept" : "application/json" } });
		}).then(function( acx : Dynamic ) {
			// AuthContext de Eternaltwin: { type: "AccessToken", user: { id, display_name: { current: { value } } }, ... }
			var user : Dynamic = acx == null ? null : acx.user;
			var id : String = user == null ? null : user.id;
			var name : String = try user.display_name.current.value catch( e : Dynamic ) null;
			if( acx == null || acx.type != "AccessToken" || id == null|| !~/^[0-9a-fA-F\-]{36}$/.match(id) || name == null || name == "" )
				throw "/api/v1/auth/self: unexpected answer (" + haxe.Json.stringify(acx).substr(0, 200) + ")";
			return { id : id.toLowerCase(), name : name };
		});
	}

	// ---------------------------------------------------------------- archivos de la cuenta

	/** una lista de ETag (If-Match: "1", W/"2" o *) */
	static function etags( h : Null<String> ) : Null<Array<String>> {
		if( h == null ) return null;
		var out = [];
		for( part in h.split(",") ) {
			var t = StringTools.trim(part);
			if( StringTools.startsWith(t, "W/") ) t = t.substr(2);
			if( t.length >= 2 && t.charAt(0) == '"' && t.charAt(t.length - 1) == '"' ) t = t.substr(1, t.length - 2);
			if( t != "" ) out.push(t);
		}
		return out;
	}

	static inline function etag( version : String ) return '"' + version + '"';

	function condition( req : IncomingMessage ) : WebFileCondition {
		var inm = etags(req.headers.get("if-none-match"));
		return { ifMatch : etags(req.headers.get("if-match")), ifNoneMatch : inm != null && inm.indexOf("*") >= 0 };
	}

	function files( req : IncomingMessage, res : ServerResponse, method : String, path : String, query : String ) : Null<Promise<Dynamic>> {
		if( !allow(res, method, ["GET", "PUT", "DELETE"]) ) return null;
		var refused = WebStore.refusePath(path);
		if( refused == "kubes" ) {
			sendError(res, 403, "kubes_not_stored", "editor kubes stay in the browser: they are never stored on the server");
			return null;
		}
		if( refused != null ) {
			sendError(res, 403, "path_not_allowed", "only saves/<id>.g55, settings.json and identite.g55 are stored");
			return null;
		}
		switch( method ) {
			case "GET":
				var previous = queryParams(query).exists("previous");
				return withSession(req, res, s -> store.getFile(s.etwinId, path, previous).then(function( f ) {
					if( f == null ) {
						sendError(res, 404, "not_found", previous ? "no previous version" : "no such file");
						return null;
					}
					var inm = etags(req.headers.get("if-none-match"));
					res.setHeader("ETag", etag(f.info.version));
					res.setHeader("Last-Modified", (js.Syntax.code("new Date({0}).toUTCString()", f.info.updated) : String));
					noStore(res);
					if( !previous && inm != null && inm.indexOf(f.info.version) >= 0 ) {
						res.statusCode = 304;
						res.end();
						return null;
					}
					res.statusCode = 200;
					res.setHeader("Content-Type", StringTools.endsWith(path, ".json") ? "application/json; charset=utf-8" : "application/octet-stream");
					res.setHeader("Content-Length", Std.string(f.data.length));
					res.end(f.data);
					return null;
				}));
			case "PUT":
				var cond = condition(req);
				var length = Std.parseInt(req.headers.get("content-length"));
				if( length != null && length > WebStore.MAX_FILE ) {
					tooLarge(res);
					return null;
				}
				return withSession(req, res, s -> readBody(req, WebStore.MAX_FILE).then(function( data : Null<Buffer> ) : Promise<Dynamic> {
					if( data == null ) {
						tooLarge(res);
						return Promise.resolve(null);
					}
					return store.putFile(s.etwinId, path, data, cond).then(function( r : WebPutResult ) {
						switch( r ) {
							case Saved(info, created):
								res.setHeader("ETag", etag(info.version));
								sendJson(res, created ? 201 : 200, info);
							case VersionMismatch(current):
								if( current != null ) res.setHeader("ETag", etag(current));
								sendError(res, 412, "version_conflict", current == null ? "the file does not exist" : "the file was changed elsewhere", { version : current });
							case PreconditionRequired(current):
								res.setHeader("ETag", etag(current));
								sendError(res, 428, "version_required", "the file exists: send If-Match with its version", { version : current });
							case TooManySaves(max):
								sendError(res, 409, "too_many_saves", "at most " + max + " saved games per account", { max : max });
							case QuotaExceeded(used, quota):
								sendError(res, 507, "quota", "not enough space left on the account", { used : used, quota : quota });
						}
						return null;
					});
				}), true);
			case "DELETE":
				var cond = condition(req);
				return withSession(req, res, s -> store.deleteFile(s.etwinId, path, cond).then(function( r : WebDeleteResult ) {
					switch( r ) {
						case Deleted:
							res.statusCode = 204;
							noStore(res);
							res.end();
						case NotFound:
							sendError(res, 404, "not_found", "no such file");
						case VersionMismatch(current):
							res.setHeader("ETag", etag(current));
							sendError(res, 412, "version_conflict", "the file was changed elsewhere", { version : current });
						case PreconditionRequired(current):
							res.setHeader("ETag", etag(current));
							sendError(res, 428, "version_required", "send If-Match with the version to delete (or *)", { version : current });
					}
					return null;
				}), true);
			default:
				return null;
		}
	}

	static function tooLarge( res : ServerResponse ) {
		// lo que quede del cuerpo no se lee: la conexion se cierra despues
		res.setHeader("Connection", "close");
		sendError(res, 413, "too_large", "a file is at most " + WebStore.MAX_FILE + " bytes", { maxFile : WebStore.MAX_FILE });
	}

	/** el cuerpo de la peticion; null si pasa de max bytes */
	static function readBody( req : IncomingMessage, max : Int ) : Promise<Null<Buffer>> {
		return new Promise(function( resolve, reject ) {
			var parts = new Array<Buffer>();
			var size = 0;
			var done = false;
			req.on("data", function( b : Buffer ) {
				if( done ) return;
				size += b.length;
				if( size > max ) {
					done = true;
					req.pause();
					resolve(null);
					return;
				}
				parts.push(b);
			});
			req.on("end", function() {
				if( done ) return;
				done = true;
				resolve(Buffer.concat(parts, size));
			});
			req.on("error", function( e : Dynamic ) {
				if( done ) return;
				done = true;
				reject(e);
			});
		});
	}

	// ---------------------------------------------------------------- juego estatico (desarrollo)

	static var TYPES = [
		"html" => "text/html; charset=utf-8", "js" => "text/javascript; charset=utf-8", "mjs" => "text/javascript; charset=utf-8",
		"css" => "text/css; charset=utf-8", "json" => "application/json; charset=utf-8", "map" => "application/json; charset=utf-8",
		"txt" => "text/plain; charset=utf-8", "md" => "text/plain; charset=utf-8", "png" => "image/png", "jpg" => "image/jpeg",
		"jpeg" => "image/jpeg", "gif" => "image/gif", "svg" => "image/svg+xml", "ico" => "image/x-icon", "webp" => "image/webp",
		"wasm" => "application/wasm", "mp3" => "audio/mpeg", "ogg" => "audio/ogg", "wav" => "audio/wav", "ttf" => "font/ttf",
		"woff" => "font/woff", "woff2" => "font/woff2",
	];

	function serveStatic( req : IncomingMessage, res : ServerResponse, method : String, path : String ) {
		var file = js.node.Path.resolve(webRoot, "." + path);
		// nada fuera de la carpeta (../)
		if( file != webRoot && !StringTools.startsWith(file, webRoot + js.node.Path.sep) ) {
			sendError(res, 403, "forbidden", "outside the web folder");
			return;
		}
		js.node.Fs.stat(file, function( e : Dynamic, st : js.node.fs.Stats ) {
			// una ruta sin extension que no es un fichero (/play): index.html, como el nginx de Katal (try_files $uri /index.html)
			var page = e != null && haxe.io.Path.extension(path) == "";
			if( page || (e == null && st.isDirectory()) ) {
				file = page ? js.node.Path.join(webRoot, "index.html") : js.node.Path.join(file, "index.html");
				js.node.Fs.stat(file, function( e2 : Dynamic, st2 : js.node.fs.Stats ) sendFile(res, method, file, e2 == null && st2.isFile() ? st2 : null));
				return;
			}
			sendFile(res, method, file, e == null && st.isFile() ? st : null);
		});
	}

	static function sendFile( res : ServerResponse, method : String, file : String, st : Null<js.node.fs.Stats> ) {
		if( st == null ) {
			sendError(res, 404, "not_found", "not found");
			return;
		}
		var ext = haxe.io.Path.extension(file).toLowerCase();
		var type = TYPES.get(ext);
		res.statusCode = 200;
		res.setHeader("Content-Type", type == null ? "application/octet-stream" : type);
		res.setHeader("Content-Length", Std.string(st.size));
		res.setHeader("Cache-Control", "no-cache");
		res.setHeader("X-Content-Type-Options", "nosniff");
		if( method == "HEAD" ) {
			res.end();
			return;
		}
		var s = js.node.Fs.createReadStream(file);
		s.on("error", function(_) res.destroy());
		s.pipe(res);
	}
}
