/** Colores y utilidades de estilo del juego. */
class Theme {
	public static inline var BG = 0x070B16;
	public static inline var PANEL = 0x0E1526;
	public static inline var ACCENT = Kubindex.ACCENT;
	public static inline var CYAN = 0x4CC9F0;
	public static inline var TEXT = 0xE8EEF9;
	public static inline var DIM = 0x8693B3;
	public static inline var DISABLED = 0x4A5470;
	public static inline var DANGER = 0xFF5C5C;
	/** los regalos (aviso al recibirlos, su parte del Stockage, la pantalla para mandarlos) */
	public static inline var VIOLET = 0xA678FF;

	/** zona de diseno de la interfaz: la escena 2D usa LetterBox(W, H) (GalaxyApp) */
	public static inline var W = 1280;
	public static inline var H = 720;

	public static var font : h2d.Font;

	public static function init() {
		font = hxd.res.DefaultFont.get();
		font.tile.getTexture().filter = Nearest;
		similarLetters();
	}

	/**
	 * cambio del port: la fuente (Pixel Operator) trae el latin de Europa occidental y nada mas. Cada letra con acento que no tiene
	 * (la c con caron del checo, la l con barra del polaco, la o con doble agudo del hungaro, la s con cedilla del turco, las del
	 * vietnamita...) se pinta con la mas parecida que tiene (Accents.base: la letra sin ese acento). h2d.TextInput no deja escribir
	 * un caracter sin glifo: esos jugadores no podian escribir su nombre ni hablar en el chat, y su texto salia con "?". El texto no
	 * cambia, se manda y se guarda con sus letras; solo se pintan asi
	 */
	static function similarLetters() {
		var glyphs = @:privateAccess font.glyphs;
		for( c in Accents.letters() ) {
			if( glyphs.get(c) != null ) continue;
			var b = Accents.base(c);
			while( b >= 0 && glyphs.get(b) == null ) b = Accents.base(b);
			if( b >= 0 ) glyphs.set(c, glyphs.get(b));
		}
	}

	/**
	 * cambio del port: un acento que llega solo despues de su letra (el teclado vietnamita de Windows, algunos IME, el juego web con
	 * una letra y su marca en dos pulsaciones) se junta con la letra que hay antes del cursor (Accents.join). h2d.TextInput lo
	 * tiraba, la fuente no tiene glifo para una marca, y la letra se quedaba sin el
	 */
	public static function joinMarks( t : h2d.TextInput ) {
		var before = t.onTextInput;
		t.onTextInput = function( e : hxd.Event ) {
			before(e);
			if( e.cancel || !Accents.isMark(e.charCode) || t.cursorIndex <= 0 || t.selectionRange != null || !t.canEdit ) return;
			var at = t.cursorIndex - 1, j = Accents.join(StringTools.fastCodeAt(t.text, at), e.charCode);
			if( j < 0 ) return;
			// la letra con su acento en lugar de la de antes; handleKey ya no escribe la marca
			e.cancel = true;
			t.text = t.text.substr(0, at) + String.fromCharCode(j) + t.text.substr(at + 1);
			t.cursorIndex = at + 1;
			t.onChange();
		};
	}

	/**
	 * un texto para la fuente (la de Heaps, con lo que trae: latin y poco mas): cada emoji, con todas sus piezas, y cada caracter que
	 * no tiene, un solo "?"; las marcas que se combinan, fuera (SafeText.shown). Antes un emoji salia "??" (una por unidad UTF-16) y
	 * cada pieza de una familia o una bandera otra mas. Los textos del juego (Lang) no cambian. La o y la e unidas, que la fuente no
	 * tiene, en dos letras (como en las descripciones de los kubes, KubDescTool): con una sola, "c" + oe + "ur" se leia "cour"
	 */
	public static function shown( s : String ) : String {
		if( s != null && (s.indexOf("\u0153") >= 0 || s.indexOf("\u0152") >= 0) )
			s = s.split("\u0153").join("oe").split("\u0152").join("OE");
		return SafeText.shown(s, hasGlyph, 0xFFFD);
	}

	/** la fuente pinta c (o uno parecido: Charset, una letra con acento sin el); los controles (salto de linea) los trata Text */
	static function hasGlyph( c : Int ) : Bool {
		return c < 32 || font.charset.resolveChar(c, @:privateAccess font.glyphs) != null;
	}

	/**
	 * s con un salto de linea dentro de cada palabra mas ancha que maxW (pixeles de la fuente, sin escala): Text y HtmlText solo
	 * cortan en los espacios, y una palabra muy larga (255 letras seguidas en el chat) se salia del chat o del bocadillo. Para un
	 * texto ya pasado por shown (sin pares de sustitutos)
	 */
	public static function breakLong( s : String, maxW : Float ) : String {
		var out : StringBuf = null, w = 0., from = 0;
		for( i in 0...s.length ) {
			var c = StringTools.fastCodeAt(s, i);
			if( c == " ".code || c == "\n".code ) {
				w = 0;
				continue;
			}
			var cw = font.getChar(c).width + 1;
			if( w > 0 && w + cw > maxW && (c < 0xDC00 || c > 0xDFFF) ) {
				if( out == null ) out = new StringBuf();
				out.addSub(s, from, i - from);
				out.addChar("\n".code);
				from = i;
				w = 0;
			}
			w += cw;
		}
		if( out == null ) return s;
		out.addSub(s, from, s.length - from);
		return out.toString();
	}

	public static function text( parent : h2d.Object, str : String, scale : Float, color : Int, ?x : Float = 0, ?y : Float = 0 ) : h2d.Text {
		var t = new h2d.Text(font, parent);
		t.text = shown(str);
		t.setScale(scale);
		t.textColor = color;
		t.x = x;
		t.y = y;
		return t;
	}

	/** centra un texto, medido con su escala, en una caja de w x h que empieza en el 0,0 de su padre */
	public static function center( t : h2d.Text, w : Float, h : Float ) {
		t.x = Std.int((w - t.textWidth * t.scaleX) * 0.5);
		t.y = Std.int((h - t.textHeight * t.scaleY) * 0.5);
	}

	/**
	 * un titulo en maxW: mas pequeno (hasta minScale) si no cabe en una linea y, si aun no cabe, en varias lineas centradas.
	 * Devuelve lo que ha crecido hacia abajo respecto a una linea a su escala de antes
	 */
	public static function fitWidth( t : h2d.Text, maxW : Float, minScale : Float ) : Float {
		var s0 = t.scaleY, h0 = t.textHeight * s0;
		while( t.textWidth * t.scaleX > maxW && t.scaleX > minScale ) t.setScale(Math.max(minScale, t.scaleX - 0.1));
		if( t.textWidth * t.scaleX > maxW ) {
			t.maxWidth = maxW / t.scaleX;
			t.textAlign = Center;
		}
		return Math.max(0, t.textHeight * t.scaleY - h0);
	}

	public static function rect( g : h2d.Graphics, x : Float, y : Float, w : Float, h : Float, color : Int, alpha : Float = 1.0 ) {
		g.beginFill(color, alpha);
		g.drawRect(x, y, w, h);
		g.endFill();
		if( onRect != null ) onRect(g, x, y, w, h, color, alpha);
	}

	/** Dev (UiFit, orden uifit): cada rectangulo dibujado, para saber donde estan los paneles; null al jugar */
	public static var onRect : (h2d.Graphics, Float, Float, Float, Float, Int, Float) -> Void;

	/** limite de un contador: "/ 24", o "/ ∞" con max < 0 (LimitText) */
	public static function limit( parent : h2d.Object, max : Int, scale : Float, color : Int ) : LimitText {
		return new LimitText(parent, max, scale, color);
	}

	/*
	 * Con LetterBox la zona W x H no llega a los bordes de una ventana mas ancha o mas alta que 16:9: quedan bandas a los lados o
	 * arriba y abajo. Todo lo que deba tapar la ventana entera (velos, oscurecido detras de un menu, la tienda, la
	 * paleta, el fondo del mapa de estrellas) se dibuja con fullRect o se agranda con coverWindow, nunca como un rectangulo
	 * 0, 0, W, H. Lo que deba pegarse a un borde real de la ventana se coloca con visibleArea. port/dev/fullwindow.txt lo comprueba.
	 */

	/** oscurecido o fondo de pantalla completa: 3 veces la zona W x H alrededor de ella */
	public static function fullRect( g : h2d.Graphics, color : Int, alpha : Float ) {
		rect(g, -W, -H, W * 3, H * 3, color, alpha);
	}

	/** un velo de W x H (Bitmap) agrandado 3 veces alrededor de la zona, como fullRect */
	public static function coverWindow( o : h2d.Object ) {
		o.x = -W;
		o.y = -H;
		o.setScale(3);
	}

	/** parte de la escena 2D que se ve en la ventana, en coordenadas de la zona W x H */
	public static function visibleArea() : { x : Float, y : Float, w : Float, h : Float } {
		var e = h3d.Engine.getCurrent();
		var scale = Math.min(e.width / W, e.height / H);
		var w = e.width / scale, h = e.height / scale;
		return { x : (W - w) * 0.5, y : (H - h) * 0.5, w : w, h : h };
	}
}

/** Control con foco: se navega con teclado, mando o raton. */
/**
 * Limite de un contador (anadido del port): "/ 24" o, sin limite (max < 0), "/ ∞". La fuente (DefaultFont, Pixel Operator) no
 * tiene el signo infinito: se dibuja en pixeles de la fuente (INFINITY_PIXELS, 9 x 5, a la altura del guion), del mismo color y a la
 * misma escala, con el avance de una letra. Su ancho (con la escala) en `width`, para alinearlo a la derecha.
 */
class LimitText extends h2d.Object {

	// no INFINITY a secas: en HashLink/C el campo choca con la macro de math.h y el codigo C no compila (app de macOS)
	static var INFINITY_PIXELS = [".##...##.", "#..#.#..#", "#...#...#", "#..#.#..#", ".##...##."];
	static inline var INFINITY_CODE = 0x221E;

	public var width(default, null) : Float;

	public function new( parent : h2d.Object, max : Int, scale : Float, color : Int ) {
		super(parent);
		// si un dia la fuente tiene el signo, va como texto
		var drawn = max < 0 && !Theme.font.hasChar(INFINITY_CODE);
		var t = Theme.text(this, max >= 0 ? "/ " + max : drawn ? "/ " : "/ " + String.fromCharCode(INFINITY_CODE), scale, color);
		width = t.textWidth * scale;
		if( !drawn ) return;
		var g = new h2d.Graphics(this);
		g.x = width;
		g.beginFill(color);
		for( row in 0...INFINITY_PIXELS.length )
			for( col in 0...INFINITY_PIXELS[row].length )
				if( INFINITY_PIXELS[row].charAt(col) == "#" ) g.drawRect((1 + col) * scale, (6 + row) * scale, scale, scale);
		g.endFill();
		width += (INFINITY_PIXELS[0].length + 2) * scale;
	}
}

class Widget extends h2d.Object {
	public var w(default, null) : Int;
	public var h(default, null) : Int;
	public var enabled(default, set) = true;
	public var focused(default, set) = false;
	public var onActivate : Void -> Void;
	public var onLeft : Void -> Void;
	public var onRight : Void -> Void;
	public var onHover : Widget -> Void;
	public var onPress : Widget -> Void;
	var bg : h2d.Graphics;
	var label : h2d.Text;
	var inter : h2d.Interactive;

	public function new( parent : h2d.Object, w : Int, h : Int ) {
		super(parent);
		this.w = w;
		this.h = h;
		bg = new h2d.Graphics(this);
		label = Theme.text(this, "", 2.2, Theme.TEXT, 22, 0);
		inter = new h2d.Interactive(w, h, this);
		inter.onOver = function(_) if( enabled && onHover != null ) onHover(this);
		inter.onClick = function(_) if( enabled ) {
			if( onPress != null ) onPress(this);
			activate();
		}
		redraw();
	}

	public function activate() {
		if( enabled && onActivate != null ) onActivate();
	}

	public function setLabel( s : String ) {
		label.text = s;
		redraw();
	}

	function set_enabled( v : Bool ) {
		enabled = v;
		redraw();
		return v;
	}

	function set_focused( v : Bool ) {
		focused = v;
		redraw();
		return v;
	}

	function redraw() {
		bg.clear();
		var col = !enabled ? Theme.DISABLED : (focused ? Theme.ACCENT : Theme.TEXT);
		if( focused && enabled ) {
			Theme.rect(bg, 0, 0, w, h, Theme.ACCENT, 0.16);
			Theme.rect(bg, 0, 0, 5, h, Theme.ACCENT);
			Theme.rect(bg, 0, h - 2, w, 2, Theme.ACCENT, 0.55);
		} else {
			Theme.rect(bg, 0, 0, w, h, 0xFFFFFF, enabled ? 0.04 : 0.02);
			Theme.rect(bg, 0, h - 1, w, 1, 0xFFFFFF, 0.08);
		}
		label.textColor = col;
		label.y = (h - label.textHeight * label.scaleY) * 0.5;
	}
}

class Button extends Widget {
	public function new( parent : h2d.Object, text : String, w = 460, h = 54 ) {
		super(parent, w, h);
		setLabel(text);
	}
}

/** Boton con un valor a la derecha (anadido del port): Personalizar en Nueva partida, con lo elegido dentro. */
class InfoButton extends Button {
	var value : h2d.Text;

	public function new( parent : h2d.Object, text : String, w = 560, h = 54 ) {
		super(parent, text, w, h);
		value = Theme.text(this, "", 1.8, Theme.CYAN);
		redraw();
	}

	public function setValue( s : String ) {
		value.text = s;
		redraw();
	}

	public function getValue() : String return value.text;

	override function redraw() {
		super.redraw();
		if( value == null ) return;
		// mas pequeno si no cabe entre el texto del boton y el borde (la semilla y la opcion, en los tres idiomas)
		var room = w - 22 - (label.x + label.textWidth * label.scaleX) - 24;
		value.setScale(Math.max(1.1, Math.min(1.8, room / Math.max(1, value.textWidth))));
		value.x = w - 22 - value.textWidth * value.scaleX;
		value.y = (h - value.textHeight * value.scaleY) * 0.5;
		value.textColor = !enabled ? Theme.DISABLED : (focused ? Theme.ACCENT : Theme.CYAN);
	}
}

/** Casilla para marcar (anadido del port): Intro, Espacio, A, izquierda, derecha o un clic la marcan o desmarcan. */
class CheckBox extends Widget {
	public var checked(default, set) = false;
	public var onChange : Bool -> Void;
	var box : h2d.Graphics;

	public function new( parent : h2d.Object, text : String, checked : Bool, w = 560, h = 54 ) {
		super(parent, w, h);
		box = new h2d.Graphics(this);
		setLabel(text);
		this.checked = checked;
		onActivate = toggle;
		onLeft = toggle;
		onRight = toggle;
	}

	public function toggle() {
		if( !enabled ) return;
		checked = !checked;
		if( onChange != null ) onChange(checked);
	}

	function set_checked( v : Bool ) {
		checked = v;
		redraw();
		return v;
	}

	override function redraw() {
		super.redraw();
		if( box == null ) return;
		box.clear();
		var s = 30., x = w - 22 - s, y = (h - s) * 0.5;
		var col = !enabled ? Theme.DISABLED : (focused ? Theme.ACCENT : Theme.CYAN);
		Theme.rect(box, x, y, s, s, 0x000000, 0.35);
		Theme.rect(box, x, y, s, 2, col);
		Theme.rect(box, x, y + s - 2, s, 2, col);
		Theme.rect(box, x, y, 2, s, col);
		Theme.rect(box, x + s - 2, y, 2, s, col);
		if( checked ) {
			// la marca: una V
			box.lineStyle(4, col);
			box.moveTo(x + 7, y + s * 0.52);
			box.lineTo(x + s * 0.42, y + s - 8);
			box.lineTo(x + s - 6, y + 7);
			box.lineStyle();
		}
	}
}

/** Elige entre varias opciones con izquierda/derecha. */
class Selector extends Widget {
	public var title : String;
	public var choices : Array<String>;
	public var index(default, set) = 0;
	public var onChange : Int -> Void;
	var value : h2d.Text;

	public function new( parent : h2d.Object, title : String, choices : Array<String>, w = 560, h = 54 ) {
		super(parent, w, h);
		this.title = title;
		this.choices = choices;
		label.text = title;
		value = Theme.text(this, "", 2.2, Theme.CYAN);
		onLeft = function() step(-1);
		onRight = function() step(1);
		onActivate = function() step(1);
		// un clic en la flecha "<" va a la opcion anterior (antes iba a la siguiente, como un clic en el resto de la fila)
		inter.onClick = function(e : hxd.Event) if( enabled ) {
			if( onPress != null ) onPress(this);
			if( e.relX >= value.x - 20 && e.relX < value.x + value.calcTextWidth("<  ") * value.scaleX ) step(-1) else activate();
		}
		refresh();
	}

	public function step( d : Int ) {
		if( !enabled || choices.length == 0 ) return;
		index = (index + d + choices.length) % choices.length;
		if( onChange != null ) onChange(index);
	}

	function set_index( v : Int ) {
		index = v;
		refresh();
		return v;
	}

	public function setChoices( c : Array<String> ) {
		choices = c;
		if( index >= c.length ) index = 0;
		refresh();
	}

	public function setTitle( t : String ) {
		title = t;
		refresh();
	}

	function refresh() {
		if( value == null ) return;
		label.text = title;
		value.text = "<  " + (choices.length > 0 ? choices[index] : "") + "  >";
		value.x = w - 22 - value.textWidth * value.scaleX;
		redraw();
	}

	override function redraw() {
		super.redraw();
		if( value == null ) return;
		value.textColor = !enabled ? Theme.DISABLED : (focused ? Theme.ACCENT : Theme.CYAN);
		value.y = (h - value.textHeight * value.scaleY) * 0.5;
	}
}

/** Valor numerico con barra. */
class Slider extends Widget {
	public var title : String;
	public var min : Float;
	public var max : Float;
	public var stepSize : Float;
	public var value(default, set) : Float;
	public var onChange : Float -> Void;
	public var unit = "";
	public var decimals = 0;
	static inline var BAR_W = 200;

	inline function barX() : Float return w - 22 - 72 - BAR_W;
	var txt : h2d.Text;
	var bar : h2d.Graphics;

	public function new( parent : h2d.Object, title : String, min : Float, max : Float, stepSize : Float, w = 560, h = 54 ) {
		super(parent, w, h);
		this.title = title;
		this.min = min;
		this.max = max;
		this.stepSize = stepSize;
		bar = new h2d.Graphics(this);
		txt = Theme.text(this, "", 2.2, Theme.CYAN);
		label.text = title;
		onLeft = function() change(-1);
		onRight = function() change(1);
		// el raton arrastra la barra
		inter.onPush = function(e) setFromMouse(e.relX);
		inter.onMove = function(e) if( hxd.Key.isDown(hxd.Key.MOUSE_LEFT) ) setFromMouse(e.relX);
		value = min;
	}

	function setFromMouse( rx : Float ) {
		if( !enabled ) return;
		var x0 = barX(), x1 = x0 + BAR_W;
		var f = (rx - x0) / (x1 - x0);
		if( f < 0 ) f = 0;
		if( f > 1 ) f = 1;
		var v = min + Math.round((f * (max - min)) / stepSize) * stepSize;
		if( v != value ) {
			value = v;
			if( onChange != null ) onChange(value);
		}
	}

	function change( d : Int ) {
		if( !enabled ) return;
		var v = value + d * stepSize;
		if( v < min ) v = min;
		if( v > max ) v = max;
		if( v != value ) {
			value = v;
			if( onChange != null ) onChange(value);
		}
	}

	public function setTitle( t : String ) {
		title = t;
		label.text = t;
	}

	function set_value( v : Float ) {
		value = v;
		if( txt != null ) refreshBar();
		return v;
	}

	function fmt( v : Float ) : String {
		if( decimals == 0 ) return "" + Math.round(v);
		var s = "" + Math.round(v * 10) / 10;
		if( s.indexOf(".") < 0 ) s += ".0";
		return s;
	}

	function refreshBar() {
		txt.text = fmt(value) + unit;
		txt.x = w - 22 - txt.textWidth * txt.scaleX;
		redraw();
	}

	override function redraw() {
		super.redraw();
		if( bar == null || txt == null ) return;
		var x0 = barX(), f = (value - min) / (max - min);
		bar.clear();
		Theme.rect(bar, x0, h * 0.5 - 3, BAR_W, 6, 0xFFFFFF, 0.12);
		Theme.rect(bar, x0, h * 0.5 - 3, BAR_W * f, 6, focused ? Theme.ACCENT : Theme.CYAN);
		Theme.rect(bar, x0 + BAR_W * f - 4, h * 0.5 - 10, 8, 20, focused ? Theme.ACCENT : Theme.CYAN);
		txt.textColor = !enabled ? Theme.DISABLED : (focused ? Theme.ACCENT : Theme.CYAN);
		txt.y = (h - txt.textHeight * txt.scaleY) * 0.5;
	}
}

/** Campo de texto editable. */
class TextField extends Widget {
	public var title : String;
	public var input : h2d.TextInput;
	public var typing(default, null) = false;
	public var maxLen = 24;
	public var numeric = false;
	public var onType : String -> Void;
	/** Intro mientras se escribe (p. ej. aceptar el nombre en la ventana de renombrar) */
	public var onEnter : Void -> Void;
	/** fotograma en el que se dejo de escribir: h2d.TextInput recibe Intro y Esc antes que Screen.update, que no debe volver a usarlos */
	public var stoppedFrame(default, null) = -1;

	public function new( parent : h2d.Object, title : String, text : String, w = 560, h = 54, inputW = 250 ) {
		super(parent, w, h);
		this.title = title;
		label.text = title;
		input = new h2d.TextInput(Theme.font, this);
		input.setScale(2.2);
		input.text = text;
		input.textColor = Theme.CYAN;
		input.x = w - 22 - inputW;
		input.y = (h - Theme.font.lineHeight * 2.2) * 0.5;
		input.inputWidth = Std.int(inputW / 2.2);
		input.backgroundColor = 0x33000000;
		Theme.joinMarks(input);
		input.onFocus = function(_) { typing = true; focused = true; }
		input.onFocusLost = function(_) {
			typing = false;
			stoppedFrame = hxd.Timer.frameCount;
		}
		input.onChange = function() {
			if( numeric ) {
				var s = "";
				for( i in 0...input.text.length ) {
					var c = input.text.charCodeAt(i);
					if( c >= 48 && c <= 57 ) s += String.fromCharCode(c);
				}
				if( s != input.text ) input.text = s;
			}
			// cambio del port: maxLen en caracteres y sin medio emoji (SafeText). Ctrl+V no pasa por el filtro de la fuente y
			// Retroceso quita media pareja: un sustituto suelto en el pseudo cerraba el juego al mandarlo (Bytes.ofString). Lo
			// pegado con las letras y sus acentos por separado, junto (Accents.compose)
			var t = SafeText.cut(Accents.compose(input.text), maxLen);
			if( t != input.text ) input.text = t;
			if( onType != null ) onType(input.text);
		};
		// ocupa el hueco del Interactive de la fila: un clic sobre la fila da el foco al campo
		onActivate = function() input.focus();
	}

	public function setTitle( t : String ) {
		title = t;
		label.text = t;
	}

	/** en gris: se ve lo que tiene, pero no se escribe (ni con un clic en el campo) */
	override function set_enabled( v : Bool ) {
		super.set_enabled(v);
		if( input != null ) {
			if( !v ) stopTyping();
			input.canEdit = v;
			input.textColor = v ? Theme.CYAN : Theme.DISABLED;
		}
		return v;
	}

	public function stopTyping() {
		if( typing ) {
			input.blur();
			typing = false;
		}
	}

	/** empezar a escribir con todo el texto elegido (lo que se teclee lo sustituye) */
	public function startTyping() {
		input.focus();
		input.cursorIndex = input.text.length;
		input.selectionRange = input.text.length > 0 ? { start : 0, length : input.text.length } : null;
	}

	public var text(get, set) : String;
	function get_text() return input.text;
	function set_text( v : String ) return input.text = v;
}

/** Una pantalla de menu: lista de controles con foco y navegacion. */
class Screen extends h2d.Object {
	public var widgets = new Array<Widget>();
	public var focus(default, null) = 0;
	public var onBack : Void -> Void;
	/**
	 * false mientras hay una ventana encima (GalaxyApp: renombrar, borrar, confirmar...): la pantalla no atiende al teclado ni al
	 * mando (update) y, cambio del port, tampoco al raton: un Interactive que la tapa entera se queda con los clics y el paso del
	 * puntero. Sin el, un clic fuera de los controles de la ventana llegaba al control de debajo (sobre una fila de la lista de
	 * partidas, la jugaba; sobre Volver, volvia al menu) y el raton movia el foco de la pantalla de detras.
	 */
	public var active(default, set) = true;
	var blocker : h2d.Interactive;
	var navCooldown = 0.;
	/** punto de la ventana donde se ha dejado el puntero (holdHover) */
	var heldX = -1;
	var heldY = -1;

	public function new( parent : h2d.Object ) {
		super(parent);
	}

	function set_active( v : Bool ) {
		active = v;
		if( v ) {
			if( blocker != null ) {
				blocker.remove();
				blocker = null;
			}
		} else if( blocker == null ) {
			// encima de todo lo de esta pantalla y mas grande que cualquier ventana (las que son mas anchas o altas que 16:9)
			blocker = new h2d.Interactive(Theme.W * 5, Theme.H * 5, this);
			blocker.x = -Theme.W * 2;
			blocker.y = -Theme.H * 2;
			blocker.enableRightButton = true;
			blocker.cursor = Default;
		}
		return v;
	}

	/** el control que queda bajo el puntero no se lleva el foco hasta que se mueva el raton (GalaxyApp.centerMouse) */
	public function holdHover() {
		var win = hxd.Window.getInstance();
		heldX = win.mouseX;
		heldY = win.mouseY;
	}

	public function add( w : Widget, x : Float, y : Float ) : Widget {
		w.x = x;
		w.y = y;
		addChild(w);
		widgets.push(w);
		w.onHover = function(o) {
			var win = hxd.Window.getInstance();
			if( win.mouseX == heldX && win.mouseY == heldY ) return;
			heldX = -1;
			setFocus(widgets.indexOf(o));
		};
		w.onPress = function(o) setFocus(widgets.indexOf(o));
		return w;
	}

	public function setFocus( i : Int ) {
		if( i < 0 || i >= widgets.length ) return;
		for( k in 0...widgets.length ) widgets[k].focused = (k == i);
		focus = i;
	}

	public function firstEnabled() {
		for( i in 0...widgets.length )
			if( widgets[i].enabled ) {
				setFocus(i);
				return;
			}
	}

	function moveFocus( d : Int ) {
		if( widgets.length == 0 ) return;
		var i = focus;
		for( k in 0...widgets.length ) {
			i = (i + d + widgets.length) % widgets.length;
			if( widgets[i].enabled ) break;
		}
		setFocus(i);
	}

	/** el campo en el que se esta escribiendo o en el que se acaba de dejar de escribir en este fotograma (con Intro o Esc) */
	function typingField() : TextField {
		for( w in widgets )
			if( Std.isOfType(w, TextField) ) {
				var t = cast(w, TextField);
				if( t.typing || t.stoppedFrame == hxd.Timer.frameCount ) return t;
			}
		return null;
	}

	public function update( dt : Float, pad : hxd.Pad ) {
		if( !active || widgets.length == 0 ) return;
		var K = hxd.Key;
		if( navCooldown > 0 ) navCooldown -= dt;

		var up = K.isPressed(K.UP), down = K.isPressed(K.DOWN);
		var left = K.isPressed(K.LEFT), right = K.isPressed(K.RIGHT);
		var ok = K.isPressed(K.ENTER) || K.isPressed(K.NUMPAD_ENTER) || K.isPressed(K.SPACE);
		var back = K.isPressed(K.ESCAPE);
		if( pad != null ) {
			if( pad.isPressed(pad.config.dpadUp) ) up = true;
			if( pad.isPressed(pad.config.dpadDown) ) down = true;
			if( pad.isPressed(pad.config.dpadLeft) ) left = true;
			if( pad.isPressed(pad.config.dpadRight) ) right = true;
			if( pad.isPressed(pad.config.A) ) ok = true;
			if( pad.isPressed(pad.config.B) ) back = true;
			if( navCooldown <= 0 ) {
				if( pad.yAxis < -0.6 ) { up = true; navCooldown = 0.18; }
				else if( pad.yAxis > 0.6 ) { down = true; navCooldown = 0.18; }
				else if( pad.xAxis < -0.6 ) { left = true; navCooldown = 0.18; }
				else if( pad.xAxis > 0.6 ) { right = true; navCooldown = 0.18; }
			}
		}

		var field = typingField();
		if( field != null ) {
			// mientras se escribe solo Intro/Esc/flechas verticales (o A/B y la cruceta del mando) salen del campo; Esc no cierra la pantalla
			var enter = K.isPressed(K.ENTER) || K.isPressed(K.NUMPAD_ENTER);
			var padExit = pad != null && (pad.isPressed(pad.config.A) || pad.isPressed(pad.config.B) || pad.isPressed(pad.config.dpadUp) || pad.isPressed(pad.config.dpadDown));
			if( enter || padExit || K.isPressed(K.ESCAPE) || K.isPressed(K.UP) || K.isPressed(K.DOWN) || K.isPressed(K.TAB) ) {
				for( w in widgets ) if( Std.isOfType(w, TextField) ) cast(w, TextField).stopTyping();
				if( K.isPressed(K.DOWN) || (pad != null && pad.isPressed(pad.config.dpadDown)) ) moveFocus(1);
				if( K.isPressed(K.UP) || (pad != null && pad.isPressed(pad.config.dpadUp)) ) moveFocus(-1);
				if( enter && field.onEnter != null ) field.onEnter();
			}
			return;
		}

		if( up ) moveFocus(-1);
		if( down || K.isPressed(K.TAB) ) moveFocus(1);
		var cur = widgets[focus];
		if( left && cur.onLeft != null ) cur.onLeft();
		if( right && cur.onRight != null ) cur.onRight();
		if( ok ) cur.activate();
		if( back && onBack != null ) onBack();
	}
}
