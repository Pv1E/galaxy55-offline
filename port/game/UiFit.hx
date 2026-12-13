import Ui;
import h2d.col.Bounds;

/**
 * Dev (orden uifit, port/dev/ui_fit*.txt): lo que se sale de su sitio en la interfaz que se ve, con la ventana y el idioma de
 * ahora. Mira cada texto y cada zona de clic (h2d.Interactive) a la vista:
 *   ventana   sale de la ventana (Theme.visibleArea)
 *   boton     un texto que sale de su boton (la zona de clic mas cercana entre sus padres: un control, un boton de fila)
 *   panel     a caballo del borde de un panel (los rectangulos Theme.PANEL de su pantalla, que se apuntan al dibujarlos)
 *   texto     dos textos distintos uno encima del otro
 *   botones   dos botones uno encima del otro (ninguno dentro del otro)
 *   tapa      un texto encima de un boton que no es el suyo (un aviso sobre Volver, un nombre bajo los botones de su fila)
 * No mira lo de una pantalla tapada por una ventana (Screen.active = false) ni lo que una mascara (h2d.Mask) esconde.
 */
class UiFit {

	/** tolerancia en pixeles de la zona 1280x720 */
	static inline var TOL = 1.5;

	/** paneles por Graphics, en sus coordenadas (Theme.onRect) */
	static var panels = new Map<h2d.Graphics, Array<Bounds>>();

	public static function track() {
		Theme.onRect = function( g, x, y, w, h, color, alpha ) {
			// fullRect (el oscurecido de detras) empieza el dibujo de un panel (drawPanel, las ventanas): lo de antes ya no esta
			if( w >= Theme.W * 3 ) {
				panels.remove(g);
				return;
			}
			if( color != Theme.PANEL || alpha < 0.7 || w < 100 || h < 40 ) return;
			var l = panels.get(g);
			if( l == null ) panels.set(g, l = []);
			for( b in l ) if( b.x == x && b.y == y && b.width == w && b.height == h ) return;
			// redibujado con otro alto en el mismo sitio (Nueva partida, la cantina): se queda el ultimo
			for( b in l.copy() ) if( b.x == x && b.y == y ) l.remove(b);
			l.push(Bounds.fromValues(x, y, w, h));
		};
	}

	static function isAncestor( a : h2d.Object, o : h2d.Object ) : Bool {
		var p = o;
		while( p != null ) {
			if( p == a ) return true;
			p = p.parent;
		}
		return false;
	}

	static function rectOf( o : h2d.Object, x : Float, y : Float, w : Float, h : Float ) : Bounds {
		var a = o.localToGlobal(new h2d.col.Point(x, y)), b = o.localToGlobal(new h2d.col.Point(x + w, y + h));
		return Bounds.fromValues(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(b.x - a.x), Math.abs(b.y - a.y));
	}

	static function inside( a : Bounds, b : Bounds ) : Bool {
		return a.xMin >= b.xMin - TOL && a.yMin >= b.yMin - TOL && a.xMax <= b.xMax + TOL && a.yMax <= b.yMax + TOL;
	}

	/** se pisan de verdad (mas de 2 px en los dos sentidos) */
	static function overlap( a : Bounds, b : Bounds ) : Bool {
		return Math.min(a.xMax, b.xMax) - Math.max(a.xMin, b.xMin) > 2 && Math.min(a.yMax, b.yMax) - Math.max(a.yMin, b.yMin) > 2;
	}

	static function r( b : Bounds ) : String return Std.int(b.xMin) + "," + Std.int(b.yMin) + " " + Std.int(b.width) + "x" + Std.int(b.height);

	/** cuanto sale a cada lado */
	static function outBy( a : Bounds, b : Bounds ) : String {
		var o = [];
		if( a.xMin < b.xMin - TOL ) o.push("izq " + Math.ceil(b.xMin - a.xMin));
		if( a.xMax > b.xMax + TOL ) o.push("der " + Math.ceil(a.xMax - b.xMax));
		if( a.yMin < b.yMin - TOL ) o.push("arriba " + Math.ceil(b.yMin - a.yMin));
		if( a.yMax > b.yMax + TOL ) o.push("abajo " + Math.ceil(a.yMax - b.yMax));
		return o.join(", ");
	}

	static function quote( s : String ) : String {
		s = StringTools.replace(StringTools.replace(s, "\n", " / "), "\r", "");
		return "\"" + (s.length > 48 ? s.substr(0, 45) + "..." : s) + "\"";
	}

	/** lo que dice un boton: el primer texto de su dueno */
	static function label( i : h2d.Interactive ) : String {
		var owner = i.parent;
		if( owner == null ) return "?";
		var found : String = null;
		function walk( o : h2d.Object ) {
			if( found != null ) return;
			var t = Std.downcast(o, h2d.Text);
			if( t != null && t.visible && StringTools.trim(t.text) != "" ) {
				found = t.text;
				return;
			}
			for( c in o ) walk(c);
		}
		walk(owner);
		return "boton " + (found == null ? Type.getClassName(Type.getClass(owner)) : quote(found));
	}

	/** la pantalla o el panel de primer nivel que lleva a o (hijo del ui de GalaxyApp o de la escena) */
	static function topOf( o : h2d.Object, ui : h2d.Object ) : h2d.Object {
		var p = o;
		while( p.parent != null && p.parent != ui && !Std.isOfType(p.parent, h2d.Scene) ) p = p.parent;
		return p;
	}

	public static function check( s2d : h2d.Scene, ui : h2d.Object ) : Array<String> {
		var va = Theme.visibleArea();
		var win = Bounds.fromValues(va.x, va.y, va.w, va.h);
		var huge = Theme.W * Theme.H * 0.5;
		var texts = new Array<{ t : h2d.Text, b : Bounds }>();
		var inters = new Array<{ i : h2d.Interactive, b : Bounds }>();
		var pans = new Array<{ g : h2d.Graphics, top : h2d.Object, b : Bounds }>();
		// orden de dibujo: un padre antes que sus hijos, y los hijos en su orden
		var order = new Map<h2d.Object, Int>(), n = 0;
		function walk( o : h2d.Object, clip : Bounds ) {
			if( !o.visible || o.alpha <= 0.02 ) return;
			order.set(o, n++);
			var sc = Std.downcast(o, Ui.Screen);
			if( sc != null && !sc.active ) return;
			var m = Std.downcast(o, h2d.Mask);
			if( m != null ) {
				var mb = rectOf(m, 0, 0, m.width, m.height);
				clip = clip == null ? mb : clip.intersection(mb);
			}
			var t = Std.downcast(o, h2d.Text);
			if( t != null && StringTools.trim(t.text) != "" ) {
				var b = t.getBounds(s2d);
				if( clip != null ) {
					if( !overlap(b, clip) ) return;
					b = b.intersection(clip);
				}
				texts.push({ t : t, b : b });
			}
			var it = Std.downcast(o, h2d.Interactive);
			if( it != null && it.width * it.height < huge ) {
				var b = rectOf(it, 0, 0, it.width, it.height);
				if( clip == null || overlap(b, clip) ) inters.push({ i : it, b : clip == null ? b : b.intersection(clip) });
			}
			var g = Std.downcast(o, h2d.Graphics);
			if( g != null && panels.exists(g) )
				for( p in panels.get(g) ) pans.push({ g : g, top : topOf(g, ui), b : rectOf(g, p.x, p.y, p.width, p.height) });
			for( c in o ) walk(c, clip);
		}
		walk(s2d, null);
		var out = [];
		// ventana
		for( e in texts ) if( !inside(e.b, win) ) out.push("ventana: " + quote(e.t.text) + " " + r(e.b) + " sale " + outBy(e.b, win));
		for( e in inters ) if( !inside(e.b, win) ) out.push("ventana: " + label(e.i) + " " + r(e.b) + " sale " + outBy(e.b, win));
		// texto fuera de su boton
		// su boton: el control (Ui.Widget) del que es hijo; si no, la zona de clic mas pequena de un padre suyo en la que cae su centro
		// (un boton de una fila, de un panel)
		for( e in texts ) {
			var own : { i : h2d.Interactive, b : Bounds } = null;
			var wd = Std.downcast(e.t.parent, Ui.Widget);
			if( wd != null ) for( x in inters ) if( x.i.parent == wd && (own == null || x.b.width * x.b.height > own.b.width * own.b.height) ) own = x;
			if( own == null ) {
				var cx = (e.b.xMin + e.b.xMax) * 0.5, cy = (e.b.yMin + e.b.yMax) * 0.5;
				for( x in inters )
					if( x.i.parent != null && isAncestor(x.i.parent, e.t) && x.b.contains(new h2d.col.Point(cx, cy))
						&& (own == null || x.b.width * x.b.height < own.b.width * own.b.height) ) own = x;
			}
			if( own != null && !inside(e.b, own.b) ) out.push("boton: " + quote(e.t.text) + " " + r(e.b) + " sale de " + label(own.i) + " " + r(own.b) + ": " + outBy(e.b, own.b));
		}
		// a caballo del borde de un panel de su pantalla
		function panelCheck( o : h2d.Object, b : Bounds, what : String ) {
			var top = topOf(o, ui), touched = false;
			for( p in pans ) {
				if( p.top != top ) continue;
				if( inside(b, p.b) ) return;
				if( overlap(b, p.b) ) touched = true;
			}
			if( !touched ) return;
			var best : Bounds = null;
			for( p in pans ) if( p.top == top && overlap(b, p.b) && (best == null || p.b.width * p.b.height > best.width * best.height) ) best = p.b;
			out.push("panel: " + what + " " + r(b) + " sale del panel " + r(best) + ": " + outBy(b, best));
		}
		for( e in texts ) panelCheck(e.t, e.b, quote(e.t.text));
		for( e in inters ) panelCheck(e.i, e.b, label(e.i));
		// tapado por un panel dibujado despues que el (de otra pantalla): no se ve, no se pisan
		function covered( below : h2d.Object, b : Bounds, above : h2d.Object ) : Bool {
			var top = topOf(above, ui);
			if( top == topOf(below, ui) ) return false;
			for( p in pans ) if( p.top == top && overlap(b, p.b) && order.get(p.g) > order.get(below) ) return true;
			return false;
		}
		// textos encima de otros
		for( i in 0...texts.length )
			for( j in i + 1...texts.length ) {
				var a = texts[i], b = texts[j];
				if( a.t.text == b.t.text || !overlap(a.b, b.b) ) continue;
				if( order.get(a.t) > order.get(b.t) ) {
					var x = a;
					a = b;
					b = x;
				}
				if( covered(a.t, a.b, b.t) ) continue;
				out.push("texto: " + quote(b.t.text) + " " + r(b.b) + " pisa " + quote(a.t.text) + " " + r(a.b));
			}
		// botones encima de otros
		for( i in 0...inters.length )
			for( j in i + 1...inters.length ) {
				var a = inters[i], b = inters[j];
				var oa = a.i.parent, ob = b.i.parent;
				if( oa == null || ob == null || isAncestor(oa, ob) || isAncestor(ob, oa) || !overlap(a.b, b.b) ) continue;
				out.push("botones: " + label(a.i) + " " + r(a.b) + " pisa " + label(b.i) + " " + r(b.b));
			}
		// texto encima de un boton que no es el suyo
		for( e in texts )
			for( x in inters ) {
				var owner = x.i.parent;
				if( owner == null || isAncestor(owner, e.t) || !overlap(e.b, x.b) ) continue;
				// el texto se dibuja antes que el boton: queda debajo (lo tapa su panel)
				if( order.get(e.t) < order.get(owner) ) continue;
				out.push("tapa: " + quote(e.t.text) + " " + r(e.b) + " encima de " + label(x.i) + " " + r(x.b));
			}
		return out;
	}
}
