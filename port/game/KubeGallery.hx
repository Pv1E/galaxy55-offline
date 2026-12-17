#if web
import Ui;
import js.lib.Promise;

/** un kube que la cuenta ha mandado a la galeria (GET /api/kubes/mine, KubeGalleryStore.GalleryMine) */
typedef GalleryMine = {
	var id : Int;
	/** su archivo en el editor (EditorKubes.idOf) */
	var file : String;
	/** la ultima version mandada: pending, approved, refused */
	var state : String;
	/** hay una version en la pagina /kubes */
	var online : Bool;
	var withdrawn : Bool;
	/** la puesta en el juego que decide el staff: "", planned, declined, done */
	var impl : String;
	var likes : Int;
	/** la descripcion de la ultima version mandada */
	var desc : String;
	/** sha-256 de la ultima version mandada */
	var hash : String;
}

enum GallerySend {
	Sent;
	/** la misma version que la ultima mandada */
	Same;
	/** la cuenta ya ha mandado max kubes hoy (KubeGalleryStore.DAILY) */
	DailyLimit( max : Int );
	/** un bloque del juego sin cambiar: tiene que ser original */
	NotOriginal;
	/** el nombre de un bloque o de un kube del juego */
	NameTaken;
	TooBig;
	Invalid;
	NoSession;
	Failed;
}

/**
 * La galeria de kubes de Eternaltwin vista desde el editor (anadido del port, solo en la version web con cuenta): lo que la cuenta ha
 * mandado y su estado (validado, rechazado, en espera, retirado), mandar un kube y retirarlo. Por HTTP con la cookie de la sesion
 * (/api/kubes/mine, KubeGalleryHttp en el servidor), sin pasar por el WebSocket del juego. La pagina publica es /kubes.
 */
class KubeGallery {

	public static inline var PAGE = "/kubes";
	/** lo que acepta el servidor (KubeGalleryStore.MAX_KUBE) */
	public static inline var MAX_KUBE = 64 << 10;
	/** caracteres de la descripcion (KubeGalleryStore.MAX_DESC) */
	public static inline var MAX_DESC = 200;

	/** los kubes mandados, por archivo; null mientras no se sabe */
	public static var mine(default, null) : Null<Map<String, GalleryMine>>;
	/** la ultima peticion no ha llegado */
	public static var offline(default, null) = false;
	/** el estado ha cambiado (el editor vuelve a pintar su lista) */
	public static var onChange : Void -> Void;

	/** la galeria esta: el juego web con una cuenta de Eternaltwin (no la prueba sin cuenta, ?--nologin) */
	public static function enabled() : Bool return WebMain.account != null;

	public static function get( file : Null<String> ) : Null<GalleryMine> {
		return file == null || mine == null ? null : mine.get(file);
	}

	static function req( method : String, url : String, ?body : String ) : Promise<js.html.Response> {
		var init : Dynamic = { method : method, credentials : "same-origin", cache : "no-store" };
		if( body != null ) {
			init.body = body;
			init.headers = { "Content-Type" : "application/json" };
		}
		return js.Browser.window.fetch(url, init);
	}

	static function changed() {
		if( onChange != null ) onChange();
	}

	static function set( m : GalleryMine ) {
		if( mine == null ) mine = new Map();
		mine.set(m.file, m);
	}

	/** vuelve a pedir el estado de los kubes mandados */
	public static function refresh( ?done : Void -> Void ) {
		req("GET", "/api/kubes/mine").then(function( r : js.html.Response ) : Promise<Dynamic> {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( o : Dynamic ) {
			mine = new Map();
			for( k in (o.kubes : Array<GalleryMine>) ) mine.set(k.file, k);
			offline = false;
			changed();
			if( done != null ) done();
		}).catchError(function( _ ) {
			offline = true;
			changed();
			if( done != null ) done();
		});
	}

	/**
	 * manda la version guardada de un kube (su .kube, la imagen de la galeria, la del otro lado y de abajo para el staff, y la
	 * descripcion); la charte ya esta aceptada
	 */
	public static function send( file : String, kube : haxe.io.Bytes, image : haxe.io.Bytes, back : haxe.io.Bytes, desc : String, done : GallerySend -> Void ) {
		if( kube.length > MAX_KUBE ) {
			done(TooBig);
			return;
		}
		var body = haxe.Json.stringify({ charter : true, desc : desc, kube : haxe.crypto.Base64.encode(kube), image : haxe.crypto.Base64.encode(image),
			back : haxe.crypto.Base64.encode(back) });
		req("POST", "/api/kubes/mine/" + StringTools.urlEncode(file), body).then(function( r : js.html.Response ) : Promise<Dynamic> {
			var status = r.status;
			return r.json().then(function( o : Dynamic ) {
				if( status == 200 ) {
					set(o.kube);
					changed();
					done(o.changed == true ? Sent : Same);
					return null;
				}
				var error : String = o == null ? null : o.error;
				done(switch( status ) {
					case 401: NoSession;
					case 413: TooBig;
					case 429: DailyLimit(o != null && Std.isOfType(o.limit, Int) ? o.limit : 10);
					case 400 if( error == "not_original" ): NotOriginal;
					case 400 if( error == "name_taken" ): NameTaken;
					case 400, 404: Invalid;
					default: Failed;
				});
				return null;
			});
		}).catchError(function( _ ) done(Failed));
	}

	/** retira el kube de la pagina (se queda en el servidor para el staff) */
	public static function withdraw( file : String, done : Bool -> Void ) {
		req("DELETE", "/api/kubes/mine/" + StringTools.urlEncode(file)).then(function( r : js.html.Response ) {
			if( !r.ok ) throw r.status;
			var m = get(file);
			if( m != null ) {
				m.withdrawn = true;
				m.online = false;
			}
			changed();
			done(true);
		}).catchError(function( _ ) done(false));
	}

	/** el estado de un kube: none, pending, modified (una version nueva espera y la de antes sigue en la pagina), approved, refused,
	    refusedmod (la nueva rechazada, la de antes sigue), withdrawn */
	public static function stateOf( m : Null<GalleryMine> ) : String {
		if( m == null ) return "none";
		if( m.withdrawn ) return "withdrawn";
		return switch( m.state ) {
			case "pending": m.online ? "modified" : "pending";
			case "approved": "approved";
			default: m.online ? "refusedmod" : "refused";
		}
	}

	public static function colorOf( state : String ) : Int {
		return switch( state ) {
			case "approved": Theme.ACCENT;
			case "pending", "modified": Theme.CYAN;
			case "refused", "refusedmod", "offline": Theme.DANGER;
			default: Theme.DIM;
		}
	}

	/** lo que ensena la lista Mis kubes (null: no esta en la galeria) */
	public static function shortLabel( m : Null<GalleryMine> ) : Null<String> {
		var s = stateOf(m);
		return switch( s ) {
			case "none": null;
			case "refusedmod": Lang.t("kube.gallery.short.refused");
			default: Lang.t("kube.gallery.short." + s);
		}
	}
}

/**
 * La ventana Galerie del editor de kubes (GalaxyApp.openKubeGallery): el estado del kube abierto, su descripcion (la de la ultima
 * version mandada al abrir), la charte de la galeria que hay que aceptar antes de mandarlo, Envoyer, Retirer, la pagina /kubes en
 * otra pestana. Mandar guarda antes el kube si tiene cambios.
 * La primera vez ensena antes los consejos del staff para que un kube se acepte (Settings.kubeGuided); despues, con Conseils.
 */
class KubeGalleryWindow extends Screen {

	static inline var X = 240;
	static inline var Y = 40;
	static inline var W = 800;
	static inline var H = 640;
	/** escala del texto de la descripcion: tres lineas en su recuadro */
	static inline var DESC_SCALE = 1.45;

	var editor : KubeEditor;
	var onClosed : Void -> Void;
	var nameText : h2d.Text;
	var stateText : h2d.Text;
	var msg : h2d.Text;
	var accept : CheckBox;
	var sendButton : Button;
	var withdrawButton : Button;
	var descField : TextField;
	var descCount : h2d.Text;
	/** la descripcion escrita (se queda al ir a los consejos y volver); null: todavia la de la galeria */
	var descText : Null<String>;
	var busy = false;
	/** segundos para volver a pulsar Retirer */
	var askWithdraw = 0.;

	public function new( parent : h2d.Object, editor : KubeEditor, onClosed : Void -> Void ) {
		super(parent);
		this.editor = editor;
		this.onClosed = onClosed;
		if( Settings.kubeGuided ) showSend() else showGuide();
		// el estado de ahora (el staff ha podido decidir desde que se abrio el editor)
		KubeGallery.refresh(refresh);
	}

	/** vacia la ventana y pinta su fondo; la x del texto */
	function frame() : Int {
		removeChildren();
		widgets = [];
		nameText = stateText = msg = null;
		descCount = null;
		descField = null;
		accept = null;
		sendButton = withdrawButton = null;
		var bg = new h2d.Graphics(this);
		Theme.fullRect(bg, 0x000000, 0.55);
		Theme.rect(bg, X, Y, W, H, Theme.PANEL, 1);
		Theme.rect(bg, X, Y, W, 4, Theme.ACCENT);
		return X + 30;
	}

	/** los consejos del staff: colores trabajados y raccords entre bloques vecinos */
	function showGuide() {
		var x = frame(), tw = W - 60;
		Theme.text(this, Lang.t("kube.guide.title"), 2.4, Theme.ACCENT, x, Y + 20);
		var y = Y + 84.;
		for( k in ["colors", "seams"] ) {
			var t = Theme.text(this, Lang.t("kube.guide." + k + ".title"), 1.8, Theme.CYAN, x, y);
			y += t.textHeight * t.scaleY + 10;
			var p = Theme.text(this, Lang.t("kube.guide." + k), 1.45, Theme.TEXT, x, y);
			p.maxWidth = tw / p.scaleX;
			y += p.textHeight * p.scaleY + 34;
		}
		var ok = new Button(this, Lang.t("kube.guide.ok"), 360, 50);
		add(ok, X + W - 30 - 360, Y + H - 80);
		ok.onActivate = function() {
			if( !Settings.kubeGuided ) {
				Settings.kubeGuided = true;
				Settings.save();
			}
			showSend();
		};
		// la primera vez, Esc cierra (los consejos volveran a salir); despues vuelve a la galeria
		onBack = Settings.kubeGuided ? showSend : close;
		setFocus(0);
	}

	function showSend() {
		var x = frame(), tw = W - 60;
		Theme.text(this, Lang.t("kube.gallery.title"), 2.4, Theme.ACCENT, x, Y + 20);
		nameText = Theme.text(this, "", 1.9, Theme.TEXT, x, Y + 66);
		stateText = Theme.text(this, "", 1.4, Theme.CYAN, x, Y + 98);
		stateText.maxWidth = tw / stateText.scaleX;
		// la descripcion: un parrafo de tres lineas como mucho, sin saltos de linea (Intro no hace nada)
		Theme.text(this, Lang.t("kube.gallery.desc"), 1.4, Theme.TEXT, x, Y + 146);
		descCount = Theme.text(this, "", 1.2, Theme.DIM, x, Y + 149);
		descField = new TextField(this, "", "", tw, 84, tw - 30);
		descField.maxLen = KubeGallery.MAX_DESC;
		var input = descField.input;
		input.setScale(DESC_SCALE);
		input.inputWidth = null;
		input.multiline = true;
		input.maxWidth = (tw - 28) / DESC_SCALE;
		input.setPosition(14, 8);
		// el fondo de TextField es de una linea: aqui el recuadro entero es el de la fila
		input.backgroundColor = null;
		descField.onType = function( t : String ) {
			if( t.indexOf("\n") >= 0 || t.indexOf("\r") >= 0 ) {
				var cursor = input.cursorIndex;
				input.text = ~/[\r\n]/g.replace(t, "");
				input.cursorIndex = Std.int(Math.min(cursor, input.text.length));
			}
			descText = input.text;
			refresh();
		};
		add(descField, x, Y + 172);
		var g = new h2d.Graphics(this);
		Theme.rect(g, x, Y + 268, tw, 1, 0xFFFFFF, 0.12);
		Theme.text(this, Lang.t("kube.charter.title"), 1.7, Theme.TEXT, x, Y + 278);
		var charter = Theme.text(this, Lang.t("kube.charter.text"), 1.35, Theme.TEXT, x, Y + 308);
		charter.maxWidth = tw / charter.scaleX;
		accept = new CheckBox(this, Lang.t("kube.charter.accept"), false, tw, 48);
		add(accept, x, Y + 430);
		accept.onChange = function( _ ) refresh();
		msg = Theme.text(this, "", 1.4, Theme.ACCENT, x, Y + 484);
		msg.maxWidth = tw / msg.scaleX;
		var bw = Std.int((tw - 20) / 2);
		sendButton = new Button(this, Lang.t("kube.gallery.send"), bw, 50);
		add(sendButton, x, Y + 512);
		sendButton.onActivate = send;
		withdrawButton = new Button(this, Lang.t("kube.gallery.withdraw"), bw, 50);
		add(withdrawButton, x + bw + 20, Y + 512);
		withdrawButton.onActivate = withdraw;
		var open = new Button(this, Lang.t("kube.gallery.open"), bw, 50);
		add(open, x, Y + 570);
		open.onActivate = function() js.Browser.window.open(KubeGallery.PAGE, "_blank", "noopener");
		var close = new Button(this, Lang.t("kube.gallery.close"), bw, 50);
		add(close, x + bw + 20, Y + 570);
		close.onActivate = this.close;
		// los consejos, arriba a la derecha
		var tips = new Button(this, Lang.t("kube.guide.open"), 200, 44);
		add(tips, X + W - 30 - 200, Y + 18);
		tips.onActivate = showGuide;
		onBack = this.close;
		// el foco en la charte: Intro no empieza a escribir sin querer
		setFocus(1);
		refresh();
	}

	/** la descripcion que se mandara: la escrita o, si no, la de la ultima version mandada */
	function currentDesc( m : Null<GalleryMine> ) : String {
		return descText != null ? descText : m == null || m.desc == null ? "" : m.desc;
	}

	function refresh() {
		if( parent == null || stateText == null ) return;
		var file = editor.galleryFile();
		var m = KubeGallery.get(file);
		var state = KubeGallery.mine == null && KubeGallery.offline ? "offline" : KubeGallery.stateOf(m);
		var lines = [Lang.t("kube.gallery." + state)];
		if( m != null && !m.withdrawn ) {
			if( m.impl != "" ) lines[0] += "   ·   " + Lang.t("kube.gallery.impl." + m.impl);
			if( m.online && m.likes > 0 ) lines[0] += "   ·   " + StringTools.replace(Lang.t("kube.gallery.likes"), "%n%", "" + m.likes);
		}
		// el kube del editor ya no es el que se mando: Envoyer manda la version nueva
		var desc = currentDesc(m);
		if( descField.text != desc && !descField.typing ) descField.text = desc;
		descCount.text = SafeText.length(desc) + " / " + KubeGallery.MAX_DESC;
		descCount.x = X + W - 30 - descCount.textWidth * descCount.scaleX;
		var newer = m != null && !m.withdrawn && (editor.dirty || editor.galleryHash() != m.hash || desc != m.desc);
		if( newer ) lines.push(Lang.t("kube.gallery.changed"));
		nameText.text = editor.kube.name;
		stateText.text = lines.join("\n");
		stateText.textColor = KubeGallery.colorOf(state);
		sendButton.setLabel(Lang.t(newer ? "kube.gallery.resend" : "kube.gallery.send"));
		sendButton.enabled = accept.checked && !busy;
		withdrawButton.enabled = m != null && !m.withdrawn && !busy;
	}

	function message( s : String, warn = false ) {
		if( msg == null ) return;
		msg.text = s;
		msg.textColor = warn ? Theme.DANGER : Theme.ACCENT;
	}

	function send() {
		if( busy || !accept.checked ) return;
		var p = editor.galleryPayload();
		if( p == null ) {
			message(Lang.t("kube.gallery.error"), true);
			return;
		}
		busy = true;
		descField.stopTyping();
		var desc = SafeText.clean(currentDesc(KubeGallery.get(p.file)), KubeGallery.MAX_DESC);
		descText = desc;
		message(Lang.t("kube.gallery.sending"));
		refresh();
		KubeGallery.send(p.file, p.kube, p.image, p.back, desc, function( r : GallerySend ) {
			busy = false;
			switch( r ) {
				case Sent: message(Lang.t("kube.gallery.sent"));
				case Same: message(Lang.t("kube.gallery.same"));
				case DailyLimit(max): message(StringTools.replace(Lang.t("kube.gallery.daily"), "%n%", "" + max), true);
				case NotOriginal: message(Lang.t("kube.gallery.copy"), true);
				case NameTaken: message(Lang.t("kube.gallery.name"), true);
				case TooBig: message(Lang.t("kube.gallery.toobig"), true);
				case Invalid: message(Lang.t("kube.gallery.invalid"), true);
				case NoSession: message(Lang.t("kube.gallery.login"), true);
				case Failed: message(Lang.t("kube.gallery.error"), true);
			}
			refresh();
		});
	}

	function withdraw() {
		var file = editor.galleryFile();
		if( busy || KubeGallery.get(file) == null ) return;
		if( askWithdraw <= 0 ) {
			askWithdraw = 3;
			message(Lang.t("kube.gallery.withdrawask"), true);
			return;
		}
		askWithdraw = 0;
		busy = true;
		refresh();
		KubeGallery.withdraw(file, function( ok : Bool ) {
			busy = false;
			message(Lang.t(ok ? "kube.gallery.withdrawn" : "kube.gallery.error"), !ok);
			refresh();
		});
	}

	override public function update( dt : Float, pad : hxd.Pad ) {
		super.update(dt, pad);
		if( askWithdraw > 0 ) askWithdraw -= dt;
	}

	function close() {
		remove();
		onClosed();
	}
}
#end
