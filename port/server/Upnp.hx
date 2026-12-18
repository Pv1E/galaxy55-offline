/**
 * Abrir el puerto del servidor en el router de casa con UPnP (anadido del port para el multijugador): SSDP para encontrar el
 * router (InternetGatewayDevice), su descripcion para el servicio WANIPConnection (o WANPPPConnection) y SOAP para
 * AddPortMapping (TCP para el juego, UDP para la sonda) y GetExternalIPAddress. Todo en un hilo aparte (start): el resultado
 * se recoge con poll. Si no hay router UPnP o lo rechaza, el resultado dice el puerto y la IP local para abrirlo a mano.
 * Lo que contesta el router solo se lee (y se acota): nada se ejecuta ni se escribe en disco. UPnP no tiene autenticacion:
 * cualquier aparato de la red local puede contestar como si fuera el router. Por eso solo se habla con el aparato que contesta,
 * por su IP de red local (nunca otra maquina ni este PC), sus respuestas tienen tope de tamano y de tiempo, y la redireccion
 * dura LEASE s (renovada mientras el servidor sigue): si el juego se cierra mal, el router la quita solo.
 */
class Upnp {

	public static inline var SSDP_HOST = "239.255.255.250";
	public static inline var SSDP_PORT = 1900;
	public static inline var MAX_REPLY = 1 << 16;
	/** duracion de la redireccion pedida al router (s); un router que solo acepta permanentes (error 725) la recibe sin ella */
	static inline var LEASE = 3600;
	/** cada cuanto se renueva mientras el servidor sigue (s) */
	static inline var RENEW = 1200.;

	var result : sys.thread.Deque<UpnpResult>;
	var port : Int;
	/** lo de abajo lo usan el hilo y close (el hilo del servidor) */
	var mutex = new sys.thread.Mutex();
	/** close despierta el hilo que espera para renovar */
	var wake = new sys.thread.Lock();
	var closed = false;
	/** el servicio del router y lo abierto en el (TCP, UDP), para quitarlo en close */
	var control : { url : String, service : String };
	var opened : Array<String> = [];
	/** del hilo: la duracion de verdad (0 si el router solo acepta permanentes), la IP de este PC y la descripcion */
	var lease = LEASE;
	var local : String;
	var desc : String;

	public function new() {}

	/** empieza a abrir el puerto port (TCP y UDP) en el hilo */
	public function start( port : Int, desc : String ) {
		this.port = port;
		result = new sys.thread.Deque();
		var q = result;
		var self = this;
		sys.thread.Thread.create(function() {
			var r : UpnpResult = try self.open(port, desc) catch( e : Dynamic ) { ok : false, external : "", local : "", error : Std.string(e) };
			q.add(r);
			if( r.ok ) try self.keep() catch( e : Dynamic ) {}
		});
	}

	/** el resultado, si ya esta (una vez) */
	public function poll() : Null<UpnpResult> {
		if( result == null ) return null;
		var r = result.pop(false);
		if( r != null ) result = null;
		return r;
	}

	/**
	 * al parar el servidor (o cambiar de puerto): quitar la redireccion (sin esperar mucho; si falla, el router la quita al acabar
	 * LEASE). Si el hilo todavia la esta abriendo, la quita el al acabar
	 */
	public function close() {
		mutex.acquire();
		closed = true;
		var c = control, protos = opened;
		control = null;
		opened = [];
		mutex.release();
		wake.release();
		if( c != null ) for( proto in protos ) delete(c, proto);
	}

	function open( port : Int, desc : String ) : UpnpResult {
		var loc = discover();
		if( loc == null ) return { ok : false, external : "", local : localIp(null), error : "no UPnP router" };
		var c = findControl(loc);
		if( c == null ) return { ok : false, external : "", local : localIp(loc), error : "the router has no WANIPConnection" };
		local = localIp(loc);
		this.desc = ~/[^A-Za-z0-9 _.\-]/g.replace(desc, "").substr(0, 40);
		var protos = [];
		for( proto in ["TCP", "UDP"] ) {
			if( !add(c, proto) ) {
				// nada a medias: lo ya abierto se quita
				for( p in protos ) delete(c, p);
				return { ok : false, external : "", local : local, error : "the router refuses to open the port (" + proto + ")" };
			}
			protos.push(proto);
		}
		mutex.acquire();
		var late = closed;
		if( !late ) {
			control = c;
			opened = protos;
		}
		mutex.release();
		// el servidor ha parado (o cambiado de puerto) mientras se abria: nadie lo quitaria
		if( late ) {
			for( p in protos ) delete(c, p);
			return { ok : false, external : "", local : local, error : "stopped while opening" };
		}
		var ext = "";
		var r = soap(c, "GetExternalIPAddress", "");
		if( r.ok ) {
			var re = ~/<NewExternalIPAddress>([0-9a-fA-F.:]{1,64})<\/NewExternalIPAddress>/;
			if( re.match(r.body) ) ext = re.matched(1);
		}
		return { ok : true, external : ext, local : local, error : "" };
	}

	/** en el hilo, mientras el servidor sigue: renovar la redireccion antes de que acabe (nada si es permanente) */
	function keep() {
		while( lease > 0 ) {
			if( wake.wait(RENEW) ) return;
			mutex.acquire();
			var c = closed ? null : control, protos = opened.copy();
			mutex.release();
			if( c == null ) return;
			for( p in protos ) add(c, p);
			// close mientras se renovaba: lo renovado tambien se quita
			mutex.acquire();
			var late = closed;
			mutex.release();
			if( late ) {
				for( p in protos ) delete(c, p);
				return;
			}
		}
	}

	function mapping( proto : String ) : String {
		return "<NewRemoteHost></NewRemoteHost><NewExternalPort>" + port + "</NewExternalPort><NewProtocol>" + proto + "</NewProtocol>";
	}

	/** AddPortMapping de proto por LEASE s (sin duracion si el router solo acepta permanentes: error 725); false si lo rechaza */
	function add( c : { url : String, service : String }, proto : String ) : Bool {
		for( _ in 0...2 ) {
			var r = soap(c, "AddPortMapping", mapping(proto) + "<NewInternalPort>" + port + "</NewInternalPort><NewInternalClient>" + local
				+ "</NewInternalClient><NewEnabled>1</NewEnabled><NewPortMappingDescription>" + desc + "</NewPortMappingDescription><NewLeaseDuration>"
				+ lease + "</NewLeaseDuration>");
			if( r.ok ) return true;
			if( lease == 0 || r.body == null || !~/<errorCode>\s*725\s*<\/errorCode>/.match(r.body) ) return false;
			lease = 0;
		}
		return false;
	}

	function delete( c : { url : String, service : String }, proto : String ) {
		try soap(c, "DeletePortMapping", mapping(proto)) catch( e : Dynamic ) {}
	}

	/** SSDP M-SEARCH: la LOCATION del primer router que conteste (2 s) */
	function discover() : String {
		var u = new sys.net.UdpSocket();
		try {
			u.setTimeout(2);
			var msg = "M-SEARCH * HTTP/1.1\r\nHOST: " + SSDP_HOST + ":" + SSDP_PORT + "\r\nMAN: \"ssdp:discover\"\r\nMX: 2\r\nST: urn:schemas-upnp-org:device:InternetGatewayDevice:1\r\n\r\n";
			var a = new sys.net.Address();
			a.host = new sys.net.Host(SSDP_HOST).ip;
			a.port = SSDP_PORT;
			var b = haxe.io.Bytes.ofString(msg);
			u.sendTo(b, 0, b.length, a);
			var buf = haxe.io.Bytes.alloc(2048), from = new sys.net.Address();
			var t0 = haxe.Timer.stamp();
			while( haxe.Timer.stamp() - t0 < 3 ) {
				var n = u.readFrom(buf, 0, buf.length, from);
				if( n <= 0 ) break;
				var s : String = try buf.getString(0, n) catch( e : Dynamic ) null;
				var re = ~/\r\nlocation:[ \t]*(http:\/\/[^\r\n]{1,300})/i;
				if( s == null || !re.match(s) ) continue;
				var loc = StringTools.trim(re.matched(1));
				// solo la descripcion del aparato que contesta, en la red local: nadie manda el juego a otra maquina ni a este PC
				var host = lanHost(loc);
				if( host == null || (try new sys.net.Host(host).ip catch( e : Dynamic ) 0) != from.host ) continue;
				u.close();
				return loc;
			}
		} catch( e : Dynamic ) {}
		try u.close() catch( e : Dynamic ) {}
		return null;
	}

	/** del XML de la descripcion del router: la URL de control del servicio WANIPConnection o WANPPPConnection */
	function findControl( loc : String ) : { url : String, service : String } {
		var xml = httpGet(loc);
		if( xml == null ) return null;
		for( svc in ["urn:schemas-upnp-org:service:WANIPConnection:1", "urn:schemas-upnp-org:service:WANIPConnection:2", "urn:schemas-upnp-org:service:WANPPPConnection:1"] ) {
			var i = xml.indexOf(svc);
			if( i < 0 ) continue;
			var re = ~/<controlURL>([^<]{1,300})<\/controlURL>/;
			if( !re.match(xml.substr(i)) ) continue;
			var url = StringTools.trim(re.matched(1));
			if( !StringTools.startsWith(url, "http") ) url = base(loc) + (StringTools.startsWith(url, "/") ? "" : "/") + url;
			// en el mismo aparato y el mismo puerto que la descripcion
			if( !StringTools.startsWith(url, base(loc) + "/") || !URL_CHARS.match(url) ) return null;
			return { url : url, service : svc };
		}
		return null;
	}

	static function base( url : String ) : String {
		var re = ~/^(http:\/\/[^\/]+)/;
		return re.match(url) ? re.matched(1) : url;
	}

	/** una URL sin espacios ni caracteres de control (va tal cual en la linea de la peticion) */
	static var URL_CHARS = ~/^[\x21-\x7e]+$/;

	/**
	 * el host de url si es una IPv4 de red local (10/8, 172.16/12, 192.168/16, 169.254/16), donde esta el router: ni un nombre, ni
	 * 127.0.0.1, ni Internet. null si no
	 */
	static function lanHost( url : String ) : Null<String> {
		var re = ~/^http:\/\/([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})(:[0-9]{1,5})?\//;
		if( !URL_CHARS.match(url) || !re.match(url) ) return null;
		var b = [for( i in 1...5 ) Std.parseInt(re.matched(i))];
		for( v in b ) if( v > 255 ) return null;
		var lan = b[0] == 10 || (b[0] == 172 && b[1] >= 16 && b[1] <= 31) || (b[0] == 192 && b[1] == 168) || (b[0] == 169 && b[1] == 254);
		return lan ? b.join(".") : null;
	}

	/** la IP de este PC en la red del router (la que usa para llegar a el) */
	static function localIp( loc : String ) : String {
		var host = "8.8.8.8", port = 53;
		if( loc != null ) {
			var re = ~/^http:\/\/([^\/:]+)(?::([0-9]+))?/;
			if( re.match(loc) ) {
				host = re.matched(1);
				port = re.matched(2) != null ? Std.parseInt(re.matched(2)) : 80;
			}
		}
		try {
			var s = new sys.net.Socket();
			s.setTimeout(2);
			s.connect(new sys.net.Host(host), port);
			var ip = s.host().host.toString();
			s.close();
			return ip;
		} catch( e : Dynamic ) {}
		try return new sys.net.Host(sys.net.Host.localhost()).toString() catch( e : Dynamic ) return "?";
	}

	static function httpGet( url : String ) : String {
		var r = request(new haxe.Http(url), false);
		return r.ok ? r.body : null;
	}

	/** una peticion al router: ok si contesta 200; body, lo que contesta (tambien un error SOAP), null si se corta o pasa el tope */
	static function request( h : haxe.Http, post : Bool ) : { ok : Bool, body : Null<String> } {
		h.cnxTimeout = 3;
		var status = 0, failed = false;
		h.onStatus = function(s) status = s;
		h.onError = function(_) failed = true;
		var out = new UpnpReply();
		try h.customRequest(post, out) catch( e : Dynamic ) failed = true;
		var body = out.over ? null : try out.bytes.getBytes().toString() catch( e : Dynamic ) null;
		return { ok : !failed && status == 200 && body != null, body : body };
	}

	/** una accion SOAP del servicio: ok y la respuesta (con un error, la del router: su codigo) */
	function soap( c : { url : String, service : String }, action : String, body : String ) : { ok : Bool, body : Null<String> } {
		var env = '<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body>'
			+ '<u:' + action + ' xmlns:u="' + c.service + '">' + body + '</u:' + action + '></s:Body></s:Envelope>';
		var h = new haxe.Http(c.url);
		h.setHeader("Content-Type", 'text/xml; charset="utf-8"');
		h.setHeader("SOAPAction", '"' + c.service + "#" + action + '"');
		h.setPostData(env);
		return request(h, true);
	}
}

/**
 * La respuesta del router, con tope: MAX_REPLY bytes (un Content-Length enorme no se reserva) y 10 s en total (un aparato que
 * contesta byte a byte no retiene el hilo). Pasado el tope, la peticion se corta (over)
 */
class UpnpReply extends haxe.io.Output {

	public var bytes = new haxe.io.BytesBuffer();
	public var over = false;
	var t0 = haxe.Timer.stamp();

	public function new() {}

	function check( n : Int ) {
		if( bytes.length + n > Upnp.MAX_REPLY || haxe.Timer.stamp() - t0 > 10 ) {
			over = true;
			throw "UPnP reply too large or too slow";
		}
	}

	override public function prepare( n : Int ) check(n);

	override public function writeByte( c : Int ) {
		check(1);
		bytes.addByte(c);
	}

	override public function writeBytes( b : haxe.io.Bytes, pos : Int, len : Int ) : Int {
		check(len);
		bytes.addBytes(b, pos, len);
		return len;
	}
}

typedef UpnpResult = { ok : Bool, external : String, local : String, error : String };
