import Ui;
import ExpData;

/** nombre de un sistema en el mapa: x de su borde izquierdo, y del centro de su icono y ancho del texto */
typedef LabelBox = { left : Float, y : Float, w : Float };

/**
 * Nombres de los sistemas en la vista del sector (anadido del port). Van centrados bajo el icono, como en el original, pero dos
 * sistemas vecinos de la misma fila de la rejilla (ExpOffline.make: de 2 a 4 casillas entre ellos) tenian los nombres uno
 * encima del otro, ilegibles. Ahora se colocan en el orden de los ids: cada nombre va en el primer sitio de candidates (debajo,
 * encima del icono, una linea mas abajo, una linea mas arriba) que no pise un nombre ya puesto, o en el que menos pise. Solo
 * cambia la altura del texto: los sistemas no se mueven y sus nombres no cambian.
 */
class SectorLabels {
	/** escala del texto de los nombres */
	public static inline var SCALE = 1.1;
	/** el dibujo del icono de un sistema abierto (frames 0 y 1 a escala 2) ocupa de -14 a 16 respecto a su centro */
	static inline var ICON_TOP = -14;
	static inline var ICON_BOTTOM = 16;
	/** separacion minima entre dos nombres: en horizontal, la de un espacio, para que no se lean como uno solo */
	static inline var GAP_X = 6;
	static inline var GAP_Y = 1;

	/** alto de una linea de los nombres (el textHeight de un texto de una linea es el lineHeight de la fuente) */
	public static function lineHeight() return Math.ceil(Theme.font.lineHeight * SCALE);

	/** y del texto respecto al centro del icono en cada sitio posible, con h el alto de una linea */
	static function candidates( h : Int ) return [ICON_BOTTOM, ICON_TOP - h, ICON_BOTTOM + h, ICON_TOP - 2 * h];

	/**
	 * La y de cada nombre respecto al centro de su icono. items: en el orden en el que se colocan, la x de su borde izquierdo y
	 * la y del centro del icono, en el mapa, y el ancho del texto; h: el alto de una linea.
	 */
	public static function place( items : Array<LabelBox>, h : Int ) : Array<Int> {
		var ys = [];
		var cand = candidates(h);
		for( i in 0...items.length ) {
			var best = 0, bestArea = Math.POSITIVE_INFINITY;
			for( c in 0...cand.length ) {
				var area = 0.;
				for( j in 0...i ) area += overlap(items[i], cand[c], items[j], ys[j], h);
				if( area < bestArea ) {
					best = c;
					bestArea = area;
				}
				if( area == 0 ) break;
			}
			ys.push(cand[best]);
		}
		return ys;
	}

	/** area en la que se pisan dos nombres (con las separaciones minimas) */
	static function overlap( a : LabelBox, ay : Int, b : LabelBox, by : Int, h : Int ) : Float {
		var w = Math.min(a.left + a.w, b.left + b.w) + GAP_X - Math.max(a.left, b.left);
		var t = Math.min(a.y + ay, b.y + by) + h + GAP_Y - Math.max(a.y + ay, b.y + by);
		return w > 0 && t > 0 ? w * t : 0;
	}

	/** pares de nombres que se pisan */
	public static function countOverlaps( items : Array<LabelBox>, ys : Array<Int>, h : Int ) : Int {
		var n = 0;
		for( i in 0...items.length )
			for( j in 0...i )
				if( overlap(items[i], ys[i], items[j], ys[j], h) > 0 ) n++;
		return n;
	}

	/**
	 * Pruebas: de count sectores desde la semilla from (sus 10 sistemas, en el idioma actual), cuantos tienen nombres que se pisan
	 * con todos debajo (antes) y con place (ahora), cuantos van en cada sitio y las primeras semillas que se pisaban.
	 */
	public static function devScan( from : Int, count : Int ) : String {
		var t = new h2d.Text(Theme.font);
		t.setScale(SCALE);
		var h = lineHeight();
		var before = 0, after = 0, labels = 0, seeds = [], spots = [0, 0, 0, 0];
		for( seed in from...from + count ) {
			var d = ExpOffline.make(seed);
			var room = new ExpRoom(d.sector.seed);
			var items : Array<LabelBox> = [];
			for( s in d.systems ) {
				t.text = s.name;
				var w = t.textWidth * SCALE;
				var pt = room.gridToMap(s.x, s.y);
				items.push({ left : pt.x - Std.int(w * 0.5), y : pt.y + 0., w : w });
			}
			var under = [for( _ in items ) ICON_BOTTOM];
			var ys = place(items, h);
			if( countOverlaps(items, under, h) > 0 ) {
				before++;
				if( seeds.length < 10 ) seeds.push(seed);
			}
			if( countOverlaps(items, ys, h) > 0 ) after++;
			for( y in ys ) spots[candidates(h).indexOf(y)]++;
			labels += items.length;
		}
		return "nombres de sistemas en " + count + " sectores desde " + from + ": se pisan antes en " + before + " (" + Std.int(before * 1000 / count) / 10
			+ " %), ahora en " + after + " (" + Std.int(after * 1000 / count) / 10 + " %); de " + labels + " nombres, debajo/encima/una linea mas abajo/una linea mas arriba: " + spots.join("/")
			+ "; primeras semillas que se pisaban: " + seeds.join(" ");
	}
}
