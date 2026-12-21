import Common;
import Ui;

/**
 * La ventana del panneau en bois (anadido del port, Sign): sale al ponerlo (GameView.onSign) para escribir sus 3 lineas, una sola
 * vez: Intro o Valider las dejan, Esc (o B del mando) lo deja vacio. Despues un clic en el panneau no abre nada; para cambiar el
 * texto se rompe y se vuelve a poner. Mientras esta abierta, el teclado es suyo (GalaxyApp la trata como un panel: ni pausa, ni
 * chat, ni andar). Flechas arriba y abajo: otra linea. Cada linea, Sign.LINE_MAX caracteres como mucho (SafeText.cut).
 */
class SignEdit extends h2d.Object {

	static inline var W = 620;
	static inline var INPUT_SCALE = 2.4;

	/** la celda del panneau */
	public var cx(default, null) : Int;
	public var cy(default, null) : Int;
	public var cz(default, null) : Int;
	var inputs = new Array<h2d.TextInput>();
	/** Intro o Valider: se cierra en update (no en medio de los eventos: el Intro del chat ya se ha mirado antes) */
	var submitted = false;

	public function new( parent : h2d.Object, x : Int, y : Int, z : Int ) {
		super(parent);
		cx = x;
		cy = y;
		cz = z;
		var lineH = Theme.font.lineHeight * INPUT_SCALE;
		var boardH = Std.int(lineH * Sign.LINES + 28), boardW = Std.int(Theme.font.getChar("M".code).width * Sign.LINE_MAX * INPUT_SCALE + 56);
		var keys = Theme.text(null, Lang.t("sign.keys"), 1.4, Theme.DIM);
		var h = 82 + 40 + boardH + 70;
		var px = (Theme.W - W) * 0.5, py = 110.;
		var bg = new h2d.Graphics(this);
		Theme.rect(bg, px, py, W, h, Theme.PANEL, 0.96);
		Theme.rect(bg, px, py, W, 4, Theme.ACCENT);
		Theme.text(this, Block.get(BWoodSign).getName(), 2.4, Theme.TEXT, px + 24, py + 18);
		var hint = Theme.text(this, Lang.t("sign.hint"), 1.5, Theme.DIM, px + 24, py + 64);
		hint.maxWidth = (W - 48) / hint.scaleX;
		// la tabla: el color de la madera del panneau, con su marco, y las lineas en tinta oscura como en el mundo (SignTexts)
		var bx = px + (W - boardW) * 0.5, by = py + 102;
		Theme.rect(bg, bx, by, boardW, boardH, 0x5A3A1E);
		Theme.rect(bg, bx + 4, by + 4, boardW - 8, boardH - 8, 0xB88A55);
		for( i in 0...Sign.LINES ) {
			var t = new h2d.TextInput(Theme.font, this);
			t.setScale(INPUT_SCALE);
			t.textColor = 0x241608;
			t.inputWidth = Std.int((boardW - 40) / INPUT_SCALE);
			t.x = bx + 20;
			t.y = by + 14 + i * lineH;
			Theme.joinMarks(t);
			KubeEditor.keepEsc(t);
			var keep = t.onKeyDown;
			t.onKeyDown = function( e : hxd.Event ) {
				keep(e);
				// flechas: la linea de arriba o la de abajo (un campo de una linea no las usa)
				if( e.keyCode == hxd.Key.UP || e.keyCode == hxd.Key.DOWN ) {
					e.cancel = true;
					focusLine(i + (e.keyCode == hxd.Key.UP ? -1 : 1));
				}
			};
			t.onChange = function() {
				// fix (oe, acentos) y 15 caracteres como mucho
				var v = SafeText.cut(fix(t.text), Sign.LINE_MAX);
				if( v != t.text ) {
					// el cursor, despues de lo que tenia delante ya cambiado (oe son dos letras)
					var at = fix(t.text.substr(0, t.cursorIndex)).length;
					t.text = v;
					t.cursorIndex = at > v.length ? v.length : at;
				}
			};
			t.onSubmit = function() submitted = true;
			inputs.push(t);
		}
		// Valider, abajo a la derecha; las teclas, a su izquierda
		var ok = new h2d.Interactive(170, 40, this);
		ok.x = px + W - 194;
		ok.y = py + h - 58;
		var og = new h2d.Graphics(ok);
		Theme.rect(og, 0, 0, 170, 40, Theme.ACCENT, 0.9);
		Theme.center(Theme.text(ok, Lang.t("sign.ok"), 1.8, Theme.BG), 170, 40);
		ok.onClick = function(_) submitted = true;
		keys.x = px + 24;
		keys.y = ok.y + (40 - keys.textHeight * keys.scaleY) * 0.5;
		keys.maxWidth = (ok.x - 20 - keys.x) / keys.scaleX;
		addChild(keys);
		focusLine(0);
	}

	function focusLine( i : Int ) {
		if( i < 0 || i >= inputs.length ) return;
		for( k in 0...inputs.length ) if( k != i && inputs[k].hasFocus() ) inputs[k].blur();
		var t = inputs[i];
		t.focus();
		t.cursorIndex = t.text.length;
	}

	/** la o y la e unidas, que la fuente no tiene, en dos letras (se escribe lo que se vera: Theme.shown); acentos compuestos */
	static function fix( s : String ) : String {
		if( s.indexOf("\u0153") >= 0 || s.indexOf("\u0152") >= 0 ) s = s.split("\u0153").join("oe").split("\u0152").join("OE");
		return Accents.compose(s);
	}

	/** las lineas escritas, limpias */
	public function lines() : Array<String> return Sign.clean([for( t in inputs ) t.text]);

	/** pruebas (print signs) */
	public function devInfo() : String {
		var focus = -1;
		for( i in 0...inputs.length ) if( inputs[i].hasFocus() ) focus = i;
		return "abierta en " + cx + "," + cy + "," + cz + " [" + [for( t in inputs ) t.text].join("|") + "] linea " + (focus + 1);
	}

	/** cada imagen: null mientras sigue abierta; si no, lo que queda escrito (vacio: Esc o B, el panneau se queda sin texto) */
	public function update( pad : hxd.Pad ) : Null<Array<String>> {
		var K = hxd.Key;
		if( K.isPressed(K.ESCAPE) || (pad != null && pad.isPressed(pad.config.B)) ) return Sign.clean([]);
		if( submitted ) return lines();
		// un clic fuera de las lineas les quita el foco: se vuelve a la primera vacia, para seguir escribiendo
		var any = false;
		for( t in inputs ) if( t.hasFocus() ) any = true;
		if( !any ) {
			var first = inputs.length - 1;
			for( i in 0...inputs.length ) if( inputs[i].text == "" ) { first = i; break; }
			focusLine(first);
		}
		return null;
	}

	public function close() {
		for( t in inputs ) t.blur();
		remove();
	}
}
