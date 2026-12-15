import Ui;

/**
 * Barra de desplazamiento comun (Base de datos, listas de partidas / servidores / teclas, editor de kubes, chat...): 6 px, 10 al pasar
 * el raton, tirador de 24 px como minimo, ni se ve si todo cabe. Se arrastra el tirador y un clic en el canal salta una pagina hacia
 * el. No mueve nada por si sola: set() le dice el total, lo que se ve y por donde va (en las unidades de quien la usa: filas o
 * pixeles) y onScroll recibe la posicion nueva.
 */
class ScrollBar extends h2d.Object {

	public static inline var W = 6;
	public static inline var W_HOT = 10;
	static inline var MIN_HANDLE = 24.;
	/** lo que cambia de pagina el clic en el canal: la parte visible menos un poco, para no perder el hilo */
	static inline var PAGE = 0.9;
	/** una vuelta de rueda (Mayus = x SHIFT) */
	public static inline var SHIFT = 4;

	/** la posicion (0...total - view) que se pide: la fila de arriba o el pixel de arriba */
	public var onScroll : Float -> Void;
	public var length(default, null) : Int;
	var total = 0.;
	var view = 0.;
	var pos = 0.;
	var inside : Bool;
	var g : h2d.Graphics;
	var hit : h2d.Interactive;
	var hot = false;
	var dragging = false;
	var grab = 0.;
	var cap : h2d.Scene;
	/** hay una barra agarrada (TouchPad: el dedo que la arrastra no desliza ademas la lista) */
	public static var busy(default, null) = false;

	/**
	 * length: alto del canal. inside: la barra esta dentro de lo que se desplaza (KubScroll): crece hacia la izquierda; si no, hacia
	 * la derecha, y el origen es el borde izquierdo del canal
	 */
	public function new( parent : h2d.Object, length : Int, inside = false ) {
		super(parent);
		this.length = length;
		this.inside = inside;
		g = new h2d.Graphics(this);
		var x0 = inside ? W - W_HOT : -4;
		hit = new h2d.Interactive(inside ? W_HOT : W + 12, length, this);
		hit.x = x0;
		hit.cursor = Button;
		hit.onOver = function(_) { hot = true; paint(); };
		hit.onOut = function(_) { hot = false; paint(); };
		hit.onPush = push;
		visible = false;
	}

	/** total y view en las unidades de quien la usa; pos = lo que ya se ha pasado (0...total - view) */
	public function set( total : Float, view : Float, pos : Float ) {
		this.total = total;
		this.view = view;
		this.pos = pos;
		visible = total > view;
		if( visible ) paint();
	}

	function handle() : { y : Float, h : Float } {
		var h = Math.min(length, Math.max(MIN_HANDLE, length * view / total));
		var span = total - view;
		return { y : span > 0 ? (length - h) * Math.max(0, Math.min(1, pos / span)) : 0, h : h };
	}

	function paint() {
		g.clear();
		if( total <= view ) return;
		var w = hot || dragging ? W_HOT : W;
		var x = inside ? W - w : 0;
		var hd = handle();
		Theme.rect(g, x, 0, w, length, 0xFFFFFF, hot || dragging ? 0.12 : 0.08);
		Theme.rect(g, x, hd.y, w, hd.h, Theme.ACCENT, dragging ? 1 : hot ? 0.95 : 0.8);
	}

	function moveTo( p : Float ) {
		var span = total - view;
		p = Math.max(0, Math.min(span, p));
		if( p == pos ) return;
		pos = p;
		paint();
		if( onScroll != null ) onScroll(p);
	}

	function push( e : hxd.Event ) {
		if( total <= view ) return;
		var hd = handle();
		if( e.relY < hd.y || e.relY >= hd.y + hd.h ) {
			// el canal: una pagina hacia el tirador
			moveTo(pos + (e.relY < hd.y ? -1 : 1) * view * PAGE);
			return;
		}
		var s = getScene();
		if( s == null ) return;
		dragging = true;
		busy = true;
		cap = s;
		grab = e.relY - hd.y;
		paint();
		s.startCapture(function( ev : hxd.Event ) {
			switch( ev.kind ) {
			case EMove:
				var p = globalToLocal(new h2d.col.Point(ev.relX, ev.relY));
				var room = length - handle().h;
				if( room > 0 ) moveTo((p.y - grab) / room * (total - view));
			case ERelease, EReleaseOutside:
				s.stopCapture();
			default:
			}
		}, function() {
			dragging = false;
			busy = false;
			hot = false;
			paint();
		});
	}

	override function onRemove() {
		if( dragging && cap != null ) cap.stopCapture();
		super.onRemove();
	}

	/** el multiplicador de la rueda: Mayus = x SHIFT */
	public static function wheelMul() : Int {
		return hxd.Key.isDown(hxd.Key.SHIFT) ? SHIFT : 1;
	}
}
