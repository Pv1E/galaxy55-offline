import Ui;

/** un servidor guardado en Multijugador: nombre que le da el jugador, direccion y fp, su clave (la primera vez que se entro):
    entera (Handshake.pin, 64 cifras) o la huella corta de antes (16), que se cambia por la clave entera al volver a entrar */
typedef SavedServer = { name : String, host : String, port : Int, ?fp : String };

/** lo que contesta un servidor a la sonda "G55?" (GameServer.pumpUdp) y cuanto tardo */
typedef ServerStatus = { name : String, version : String, content : String, players : Int, port : Int, password : Bool, ping : Float, host : String, seen : Float };

/**
 * Servidores del jugador (anadido del port): la lista de Multijugador, en Settings.dir()/multijoueur.json (fuera de las partidas:
 * se conservan al cambiar de partida). Solo nombre, direccion y huella: nada que venga de un servidor se escribe aqui salvo su
 * huella, que es un texto hexadecimal que se comprueba al leerlo.
 */
class MultiServers {

	public static inline var PORT = 55055;
	static inline var NAME_MAX = 32;

	static function path() return Settings.dir() + "/multijoueur.json";

	public static function load() : Array<SavedServer> {
		var out : Array<SavedServer> = [];
		// o lo que dejo un guardado cortado (AtomicFile)
		var p = AtomicFile.found(path());
		var o : Dynamic = p == null ? null : try haxe.Json.parse(sys.io.File.getContent(p)) catch( e : Dynamic ) null;
		var l : Array<Dynamic> = o == null || !Std.isOfType(o.servers, Array) ? [] : o.servers;
		for( e in l ) {
			if( e == null || !Std.isOfType(e.host, String) || !Std.isOfType(e.port, Int) ) continue;
			var name : String = Std.isOfType(e.name, String) ? e.name : e.host;
			var fp : String = Std.isOfType(e.fp, String) && ~/^[0-9a-f]{8,128}$/.match(e.fp) ? e.fp : null;
			out.push({ name : SafeText.cut(name, NAME_MAX), host : SafeText.cut(e.host, 253), port : e.port, fp : fp });
		}
		return out;
	}

	public static function save( l : Array<SavedServer> ) {
		try {
			sys.FileSystem.createDirectory(Settings.dir());
			AtomicFile.writeText(path(), haxe.Json.stringify({ servers : l }, "\t"));
		} catch( e : Dynamic ) Sys.stderr().writeString("multijoueur.json: " + e + "\n");
	}

	/** "host", "host:puerto" o "[ipv6]:puerto"; null si no vale */
	public static function parseAddress( s : String ) : { host : String, port : Int } {
		s = StringTools.trim(s);
		if( s == "" ) return null;
		var host = s, port = PORT;
		var i = s.lastIndexOf(":");
		if( i > 0 && s.indexOf(":") == i ) {
			host = s.substr(0, i);
			var p = Std.parseInt(s.substr(i + 1));
			if( p == null || p <= 0 || p > 65535 ) return null;
			port = p;
		}
		if( !~/^[A-Za-z0-9.\-]{1,253}$/.match(host) ) return null;
		return { host : host, port : port };
	}

	public static inline function key( host : String, port : Int ) return host + ":" + port;
}

/**
 * Sondas UDP "G55?" (anadido del port): la difusion en la red local (al puerto de siempre) encuentra las partidas creadas en
 * ella, y una sonda directa a cada servidor guardado dice si esta en linea, cuantos juegan y si tiene la misma version. La
 * respuesta es un JSON corto que solo se lee (ningun campo se escribe en disco) y se acota.
 */
#if web
/** navegador: sin UDP no hay sondas ni red local (el multijugador web es el servidor de Eternaltwin) */
class ServerProbe {
	public var results(default, null) = new Map<String, ServerStatus>();
	public var lan(default, null) = new Map<String, Bool>();
	public function new() {}
	public function dispose() {}
	public function probe( host : String, port : Int ) {}
	public function broadcast() {}
	public function fresh( k : String ) : ServerStatus return null;
	public function pump() {}
}
#else
class ServerProbe {

	var udp : sys.net.UdpSocket;
	var buf = haxe.io.Bytes.alloc(1024);
	var sent = new Map<String, Float>();
	/** respuestas por "host:puerto" */
	public var results(default, null) = new Map<String, ServerStatus>();
	/** las que llegaron de la difusion (red local) */
	public var lan(default, null) = new Map<String, Bool>();

	public function new() {
		try {
			udp = new sys.net.UdpSocket();
			udp.setBlocking(false);
		} catch( e : Dynamic ) udp = null;
		if( udp != null ) try udp.setBroadcast(true) catch( e : Dynamic ) Sys.stderr().writeString("sonda: sin difusion (" + e + ")\n");
	}

	public function dispose() {
		if( udp != null ) try udp.close() catch( e : Dynamic ) {}
		udp = null;
	}

	/** host: una IPv4 en cifras (las de un nombre las da ipOf) */
	function sendTo( host : String, port : Int ) : Bool {
		if( udp == null ) return false;
		try {
			var a = new sys.net.Address();
			a.host = new sys.net.Host(host).ip;
			a.port = port;
			udp.sendTo(haxe.io.Bytes.ofString("G55?"), 0, 4, a);
			return true;
		} catch( e : Dynamic ) return false;
	}

	/**
	 * Direccion de un servidor guardado por su nombre (anadido del port): new sys.net.Host resuelve el nombre bloqueando, y se
	 * hacia en el hilo del juego para cada servidor cada 3 s con la pantalla abierta. Ahora se resuelve en otro hilo y se recuerda
	 * (RESOLVE_TTL; un fallo, RESOLVE_RETRY); mientras, null y la sonda espera a la siguiente vuelta
	 */
	function ipOf( host : String ) : Null<String> {
		if( ~/^[0-9]{1,3}(\.[0-9]{1,3}){3}$/.match(host) ) return host;
		var r : { host : String, ip : String };
		while( (r = resolvedQ.pop(false)) != null ) {
			resolving.remove(r.host);
			resolved.set(r.host, { ip : r.ip, at : haxe.Timer.stamp() });
		}
		var c = resolved.get(host);
		var now = haxe.Timer.stamp();
		if( (c == null || now - c.at > (c.ip == null ? RESOLVE_RETRY : RESOLVE_TTL)) && !resolving.exists(host) ) {
			resolving.set(host, true);
			var q = resolvedQ;
			sys.thread.Thread.create(function() {
				var ip : String = try new sys.net.Host(host).toString() catch( e : Dynamic ) null;
				q.add({ host : host, ip : ip });
			});
		}
		return c == null ? null : c.ip;
	}

	var resolved = new Map<String, { ip : String, at : Float }>();
	var resolving = new Map<String, Bool>();
	var resolvedQ = new sys.thread.Deque<{ host : String, ip : String }>();
	/** respuestas de "ip:puerto" de un servidor guardado por su nombre: se apuntan con su clave "nombre:puerto" */
	var alias = new Map<String, String>();
	static inline var RESOLVE_TTL = 120.;
	static inline var RESOLVE_RETRY = 10.;

	/** a un servidor guardado */
	public function probe( host : String, port : Int ) {
		var ip = ipOf(host);
		if( ip == null ) return;
		if( ip != host ) alias.set(MultiServers.key(ip, port), MultiServers.key(host, port));
		if( sendTo(ip, port) ) sent.set(MultiServers.key(host, port), haxe.Timer.stamp());
	}

	/** a toda la red local (y a este PC: una partida creada en el mismo PC) */
	public function broadcast() {
		var ok = sendTo("255.255.255.255", MultiServers.PORT);
		if( sendTo("127.0.0.1", MultiServers.PORT) ) ok = true;
		if( ok ) sent.set("*", haxe.Timer.stamp());
	}

	/** respuesta reciente de host:puerto (la de una partida que se ha parado deja de valer) */
	public function fresh( k : String ) : ServerStatus {
		var s = results.get(k);
		return s != null && haxe.Timer.stamp() - s.seen < 8 ? s : null;
	}

	/** partidas de la red local que se recuerdan a la vez (lan) */
	public static inline var LAN_MAX = 20;

	/** fuera las partidas de la red local que ya no contestan */
	function forgetStale() {
		for( k in [for( k in lan.keys() ) k] )
			if( fresh(k) == null ) {
				lan.remove(k);
				results.remove(k);
			}
	}

	public function pump() {
		if( udp == null ) return;
		var from = new sys.net.Address();
		for( _ in 0...32 ) {
			var n = -1;
			try n = udp.readFrom(buf, 0, buf.length, from) catch( e : Dynamic ) n = -1;
			if( n < 4 || buf.getString(0, 4) != "G55!" ) {
				if( n < 0 ) return;
				continue;
			}
			var o : Dynamic = try haxe.Json.parse(buf.getString(4, n - 4)) catch( e : Dynamic ) null;
			if( o == null ) continue;
			var host = from.getHost().toString();
			var port : Int = Std.isOfType(o.port, Int) ? o.port : from.port;
			// un puerto en el que no se puede entrar: no es una partida
			if( port < 1 || port > 65535 ) continue;
			var k = MultiServers.key(host, port);
			// la de un servidor guardado por su nombre va con su clave (antes no se veia su estado y salia como de la red local)
			var named = alias.get(MultiServers.key(host, from.port));
			if( named != null && port == from.port ) k = named;
			var t0 = sent.exists(k) ? sent.get(k) : sent.exists("*") ? sent.get("*") : haxe.Timer.stamp();
			if( !sent.exists(k) && !lan.exists(k) ) {
				// como mucho LAN_MAX de la red local: cualquiera en ella contesta lo que quiere, con tantos puertos como quiera (antes
				// cada uno era una fila mas, sin limite). Las que ya no contestan dejan su sitio
				if( Lambda.count(lan) >= LAN_MAX ) forgetStale();
				if( Lambda.count(lan) >= LAN_MAX ) continue;
				lan.set(k, true);
			}
			var name = Std.isOfType(o.name, String) ? SafeText.clean(o.name, 48) : "";
			results.set(k, {
				// por caracteres, sin medio emoji, invisibles ni cambios de sentido (SafeText.clean): lo contesta cualquiera en la red local
				name : name != "" ? name : host,
				version : Std.isOfType(o.version, String) ? SafeText.clean(o.version, 16) : "?",
				content : Std.isOfType(o.content, String) ? SafeText.clean(o.content, 64) : "",
				players : Std.isOfType(o.players, Int) ? o.players : 0,
				port : port,
				password : o.password == true,
				ping : haxe.Timer.stamp() - t0,
				host : host,
				seen : haxe.Timer.stamp(),
			});
		}
	}
}

#end

/**
 * Fila de un servidor en Multijugador (como SaveRow): nombre, direccion y estado; con el foco, sus acciones arriba a la
 * derecha (Unirse, Modificar, Borrar; o Unirse y Anadir para una partida de la red local que no esta guardada).
 */
class ServerRow extends Widget {
	public static inline var W = 1000;
	static inline var BW = 150;
	/** ancho de sus botones si caben todos asi (BW; los de los invitados, mas largos: Pasar a explorador) */
	var bw : Int;
	static inline var BH = 36;
	static inline var GAP = 8;
	/** hueco entre el nombre y los botones */
	static inline var NAME_GAP = 18;
	public var actions(default, null) : Array<String>;
	public var action(default, set) = 0;
	public var onAction : String -> Void;
	/**
	 * un clic en la fila (fuera de sus botones) solo la elige y ensena sus acciones. Opciones multijugador: un clic en un jugador
	 * lo nombraba gestionnaire (su primera accion, sin confirmacion); un servidor se sigue uniendo con un clic
	 */
	public var clickSelects = false;
	var title : h2d.Text;
	var fullTitle : String;
	var status : h2d.Text;
	var acts : h2d.Object;
	var actBg : Array<h2d.Graphics>;
	var actText : Array<h2d.Text>;
	/** ancho de cada boton (layoutActions) */
	var actW : Array<Int>;

	public function new( parent : h2d.Object, title : String, address : String, actions : Array<String>, lanTag : Bool, bw = BW ) {
		super(parent, W, 92);
		this.bw = bw;
		this.actions = actions;
		label.visible = false;
		fullTitle = title;
		this.title = Theme.text(this, title, 2.3, Theme.TEXT, 22, 10);
		Theme.text(this, (lanTag ? Lang.t("mp.lan") + "  ·  " : "") + address, 1.6, Theme.CYAN, 22, 46);
		status = Theme.text(this, Lang.t("mp.status.wait"), 1.5, Theme.DIM, 22, 68);
		acts = new h2d.Object(this);
		actBg = [];
		actText = [];
		actW = [];
		for( i in 0...actions.length ) {
			var b = new h2d.Object(acts);
			b.y = 10;
			actBg.push(new h2d.Graphics(b));
			actText.push(Theme.text(b, Lang.t("mp.act." + actions[i]), 1.7, Theme.TEXT));
			actW.push(bw);
		}
		layoutActions();
		for( i in 0...actions.length ) {
			var it = new h2d.Interactive(actW[i], BH, actText[i].parent);
			it.onOver = function(_) if( enabled ) {
				if( onHover != null ) onHover(this);
				action = i;
			};
			it.onClick = function(_) if( enabled ) {
				if( onPress != null ) onPress(this);
				action = i;
				activate();
			};
		}
		acts.visible = false;
		onLeft = function() if( action > 0 ) action--;
		onRight = function() if( action < actions.length - 1 ) action++;
		onActivate = function() if( onAction != null && actions.length > 0 ) onAction(actions[action]);
		inter.onClick = function(_) if( enabled ) {
			if( onPress != null ) onPress(this);
			if( clickSelects ) return;
			action = 0;
			activate();
		};
		drawActions();
	}

	/** color del nombre (Opciones multijugador: el del jugador, playerColor) */
	public function setTitleColor( c : Int ) {
		title.textColor = c;
	}

	/**
	 * color del nombre de un jugador en las listas: el propio en verde; los demas por su papel (administrador naranja, moderador
	 * amarillo, miembro blanco). En vez de "(tu)" tras el propio
	 */
	public static function playerColor( role : Int, me : Bool ) : Int {
		return me ? 0x6EE07A : role == (Msg.Role.Owner : Int) ? Theme.ACCENT : role == (Msg.Role.Manager : Int) ? 0xFFD84A : 0xFFFFFF;
	}

	/** la linea de abajo con otro texto (Opciones multijugador: donde esta el jugador) */
	public function setInfo( text : String, col : Int ) {
		status.text = text;
		status.textColor = col;
	}

	/** la linea de estado: lo que contesto el servidor (o que no contesta) */
	public function setStatus( s : ServerStatus, waited : Bool ) {
		// sin respuesta desde hace un rato: ya no esta (se ha parado)
		if( s != null && haxe.Timer.stamp() - s.seen > 8 ) s = null;
		if( s == null ) {
			status.text = Lang.t(waited ? "mp.status.offline" : "mp.status.wait");
			status.textColor = Theme.DIM;
			return;
		}
		var same = s.version == GameVersion.VERSION && (s.content == "" || s.content == GameVersion.contentHash());
		var parts = [Lang.t("mp.status.online"), Lang.t("mp.status.players").split("%n%").join("" + s.players), Std.int(s.ping * 1000) + " ms"];
		if( s.password ) parts.push(Lang.t("mp.status.password"));
		parts.push(same ? Lang.t("mp.status.version.ok") : Lang.t("mp.status.version.bad").split("%v%").join(s.version));
		status.text = parts.join("  ·  ");
		status.textColor = same ? Theme.ACCENT : Theme.DANGER;
	}

	function set_action( v : Int ) {
		action = v;
		drawActions();
		return v;
	}

	override function set_focused( v : Bool ) {
		if( !v ) action = 0;
		super.set_focused(v);
		if( acts != null ) {
			acts.visible = v;
			fitTitle();
		}
		return v;
	}

	/**
	 * Botones de las acciones, arriba a la derecha (se ven con el foco). Todos de bw si caben asi a la derecha del nombre; si no,
	 * cada uno del ancho de su texto y, si aun no caben, con el texto mas pequeno. Con seis acciones (Gestion de derechos:
	 * Rejoindre, Cadeau, Promotion, Droits, Expulser, Bannir) tapaban el nombre del jugador y alguno no cabia en su boton
	 * (Donner l'acces)
	 */
	function layoutActions() {
		var n = actions.length;
		if( n == 0 ) return;
		var room = w - 14 - (title.x + title.textWidth * title.scaleX + NAME_GAP);
		var scale = 1.7, natural = [];
		while( true ) {
			natural = [for( t in actText ) Math.ceil(t.calcTextWidth(t.text) * scale) + 24];
			var uniform = n * bw + (n - 1) * GAP, sum = (n - 1) * GAP;
			for( x in natural ) sum += x;
			if( uniform <= room && Lambda.foreach(natural, x -> x <= bw) ) {
				actW = [for( _ in 0...n ) bw];
				break;
			}
			// el nombre deja poco sitio: lo justo para cada texto (y como mucho la mitad de la fila; el nombre se acorta)
			if( sum <= Math.max(room, (w - 14) * 0.5) || scale <= 1.4 ) {
				actW = natural;
				break;
			}
			scale -= 0.1;
		}
		var x = w - 14.;
		for( i in 0...n ) x -= actW[i] + (i > 0 ? GAP : 0);
		for( i in 0...n ) {
			var t = actText[i];
			t.setScale(scale);
			t.parent.x = Std.int(x);
			Theme.center(t, actW[i], BH);
			x += actW[i] + GAP;
		}
		fitTitle();
	}

	/** el nombre entero; con las acciones a la vista, recortado si llega a sus botones */
	function fitTitle() {
		title.text = fullTitle;
		if( acts == null || !acts.visible || actText.length == 0 ) return;
		var maxW = actText[0].parent.x - NAME_GAP - title.x;
		if( title.textWidth * title.scaleX <= maxW ) return;
		var s = fullTitle;
		while( s.length > 1 && title.calcTextWidth(s + "...") * title.scaleX > maxW ) s = s.substr(0, s.length - 1);
		title.text = StringTools.rtrim(s) + "...";
	}

	function drawActions() {
		if( actBg == null ) return;
		for( i in 0...actBg.length ) {
			var g = actBg[i], on = i == action;
			g.clear();
			if( on ) Theme.rect(g, 0, 0, actW[i], BH, actions[i] == "delete" ? Theme.DANGER : Theme.ACCENT, 0.9);
			else Theme.rect(g, 0, 0, actW[i], BH, 0xFFFFFF, 0.08);
			actText[i].textColor = on ? Theme.BG : Theme.TEXT;
		}
	}
}

/** pantalla Multijugador: las filas de los servidores (VISIBLE a la vista, como LoadScreen) y un tic para las sondas */
class ServerListScreen extends Screen {
	public var rows = new Array<ServerRow>();
	public var top = 0;
	/** filas a la vista */
	public var VISIBLE = 4;
	public static inline var STEP = 100;
	public var listX = 130.;
	public var listY = 130.;
	public var onTick : Float -> Void;
	var bar : ScrollBar;

	override function setFocus( i : Int ) {
		super.setFocus(i);
		if( i >= 0 && i < rows.length ) {
			if( i < top ) top = i;
			if( i >= top + VISIBLE ) top = i - VISIBLE + 1;
			layout();
		}
	}

	public function scroll( d : Int ) scrollTo(top + d);

	/** la fila de arriba (la rueda, la barra); si la fila con el foco sale de la vista, el foco pasa a la mas cercana */
	public function scrollTo( t : Int ) {
		var max = rows.length - VISIBLE;
		if( t > max ) t = max;
		if( t < 0 ) t = 0;
		if( t == top ) return;
		top = t;
		if( focus < rows.length ) {
			if( focus < top ) setFocus(top);
			else if( focus >= top + VISIBLE ) setFocus(top + VISIBLE - 1);
		}
		layout();
	}

	override function update( dt : Float, pad : hxd.Pad ) {
		if( onTick != null ) onTick(dt);
		super.update(dt, pad);
	}

	public function layout() {
		for( i in 0...rows.length ) {
			var r = rows[i];
			r.visible = i >= top && i < top + VISIBLE;
			r.x = listX;
			r.y = listY + (i - top) * STEP;
		}
		// VISIBLE se puede cambiar antes de la primera colocacion: la barra se rehace si ya no mide lo mismo
		if( bar != null && bar.length != VISIBLE * STEP - 8 ) {
			bar.remove();
			bar = null;
		}
		if( bar == null ) {
			bar = new ScrollBar(this, VISIBLE * STEP - 8);
			bar.onScroll = function( p ) scrollTo(Math.round(p));
		}
		bar.setPosition(listX + ServerRow.W + 12, listY);
		bar.set(rows.length, VISIBLE, top);
	}
}
