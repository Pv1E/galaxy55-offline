import Ui;
import Common;
import Kubindex.KubState;
import SaveData.SaveInfo;
import IconMesh.Icons;

/** Dibujos compartidos por las pestanas de la Base de datos ESCorp: iconos segun lo que se sabe y lineas de receta. */
class KubDraw {

	/** ancho y alto de un ingrediente (o del resultado) en una linea de receta */
	public static inline var ITEM_W = 140;
	public static inline var ITEM_H = 64;
	static inline var ARROW_W = 28;
	/** ancho de cada resultado posible de una receta al azar: los cuatro caben donde van dos resultados normales */
	static inline var CHOICE_W = 70;
	/** alto de una linea de receta (con la etiqueta del nivel encima) */
	public static inline var RECIPE_H = 82;

	/**
	 * icono de una ficha: normal (recuperada), oscurecido (localizada) o sombra negra (desconocida). Si el icono grande aun no
	 * esta hecho, la casilla queda vacia hasta que lo esta (Icons.bitmap)
	 */
	public static function icon( parent : h2d.Object, e : Block, st : KubState, size : Float, atlas : h3d.mat.Texture ) : h2d.Bitmap {
		var bm = Icons.bitmap(parent, e, size, atlas);
		switch( st ) {
			case Got:
			case Seen: bm.color.set(0.3, 0.3, 0.36, 1);
			case Unknown: bm.color.set(0, 0, 0, 0.92);
		}
		return bm;
	}

	static var freshTile : h2d.Tile;

	/**
	 * marca de lo nuevo en la Base de datos ESCorp, 16x16: recent.png de Mush (Motion Twin, CC BY-NC-SA 4.0, ver NOTICE),
	 * metida en el .hl (game.hxml, -resource) para no tener que copiarla con el juego
	 */
	public static function fresh( parent : h2d.Object ) : h2d.Bitmap {
		if( freshTile == null ) freshTile = hxd.res.Any.fromBytes("mush_recent.png", haxe.Resource.getBytes("mush_recent.png")).toTile();
		return new h2d.Bitmap(freshTile, parent);
	}

	/** nombre de una ficha, o "???" si no se conoce */
	public static function name( info : SaveInfo, e : Block ) : String {
		return Kubindex.known(info, e) ? e.getName() : KubText.get("kub.unknown");
	}

	/** recorta un texto para que no pase de maxW (con su escala) */
	public static function fit( t : h2d.Text, maxW : Float ) {
		if( t.calcTextWidth(t.text) * t.scaleX <= maxW ) return;
		var s = t.text;
		while( s.length > 1 && t.calcTextWidth(s + "...") * t.scaleX > maxW ) s = s.substr(0, s.length - 1);
		t.text = StringTools.rtrim(s) + "...";
	}

	/**
	 * un texto en varias lineas (lines como mucho) de maxW de ancho: una palabra mas larga que eso no se corta y salia de la ficha
	 * (Conglomerado bruto): se achica un poco y, si aun no cabe, queda en una linea recortada
	 */
	public static function wrap( t : h2d.Text, maxW : Float, lines : Int ) {
		var s0 = t.scaleX;
		inline function fits() return t.textWidth * t.scaleX <= maxW + 0.5 && t.textHeight <= t.font.lineHeight * lines + 1;
		t.maxWidth = maxW / t.scaleX;
		while( !fits() && t.scaleX > s0 * 0.8 ) {
			t.setScale(t.scaleX - 0.05);
			t.maxWidth = maxW / t.scaleX;
		}
		if( fits() ) return;
		t.setScale(s0);
		t.maxWidth = null;
		fit(t, maxW);
	}

	/** color de cada carga (amarilla, azul, rosa, hexalita verde) */
	public static function chargeColor( c : ChargeKind ) : Int {
		return switch( c ) {
			case CYellow: 0xFFD23F;
			case CBlue: 0x5AB4FF;
			case CPink: 0xFF7AD9;
			case CBonus: 0x7CE85A;
		}
	}

	/**
	 * Linea de una receta: sus niveles de abajo arriba (cada uno con su ficha, cuantos y la forma) y el resultado. Lo que no se
	 * conoce sale como sombra negra con "???" y donde encontrarlo. onPick: clic en una ficha conocida. Devuelve el ancho.
	 */
	public static function recipe( parent : h2d.Object, r : CraftRule, info : SaveInfo, atlas : h3d.mat.Texture, onPick : Block -> Void, ?box : KubScroll ) : Float {
		var x = 0.;
		var layered = r.schema.length > 1;
		for( i in 0...r.schema.length ) {
			// el bloque por Data.craftLayer: los kubes del editor comparten BlockKind
			var l = Data.craftLayerShape(r, i);
			var shape = switch( l.shape ) {
				case 1: KubText.get("rc.line").split("%n%").join("" + l.size);
				case 2: KubText.get("rc.square").split("%n%").join("" + l.size);
				default: "";
			}
			if( layered ) Theme.text(parent, KubText.get("rc.layer").split("%n%").join("" + (i + 1)), 1.05, Theme.DIM, x + 2, 0);
			item(parent, Data.craftLayer(r, i), l.n, shape, info, atlas, x, 16, onPick, box);
			x += ITEM_W;
		}
		var g = new h2d.Graphics(parent);
		var ay = 16 + ITEM_H * 0.5;
		Theme.rect(g, x + 4, ay - 2, ARROW_W - 14, 4, Theme.ACCENT);
		g.beginFill(Theme.ACCENT);
		g.moveTo(x + ARROW_W - 10, ay - 8);
		g.lineTo(x + ARROW_W - 2, ay);
		g.lineTo(x + ARROW_W - 10, ay + 8);
		g.endFill();
		x += ARROW_W;
		// al azar (Cofre de Kube): los que puede dar, en pequeno, bajo "Uno al azar"
		if( r.random != null ) {
			Theme.text(parent, KubText.get("rc.random"), 1.05, Theme.DIM, x + 2, 0);
			for( o in Data.craftOutputs(r) ) {
				choice(parent, o.b, info, atlas, x, 16, onPick, box);
				x += CHOICE_W;
			}
			return x;
		}
		// sus resultados uno tras otro (el ojo de Grozarb da dos: lumine y planchas)
		for( o in Data.craftOutputs(r) ) {
			item(parent, o.b, o.n, "", info, atlas, x, 16, onPick, box);
			x += ITEM_W;
		}
		return x;
	}

	/** un ingrediente o el resultado (b: el bloque de la receta); las cargas se ven siempre, y se pinchan una vez recuperadas */
	static function item( parent : h2d.Object, b : Block, n : Int, shape : String, info : SaveInfo, atlas : h3d.mat.Texture, x : Float, y : Float,
			onPick : Block -> Void, box : KubScroll ) {
		var o = new h2d.Object(parent);
		o.setPosition(x, y);
		var g = new h2d.Graphics(o);
		var charge = b.charge != null;
		var e = charge ? b : KubData.get().entryOf(b);
		var st = e == null ? Unknown : charge ? Got : Kubindex.state(info, e);
		Theme.rect(g, 0, 0, ITEM_W - 6, ITEM_H, 0xFFFFFF, st == Unknown ? 0.09 : 0.05);
		if( e != null ) icon(o, e, st, 42, atlas).setPosition(4, 4);
		// cuantos, en la esquina del icono
		if( n > 1 ) {
			var c = Theme.text(o, "x" + n, 1.15, Theme.TEXT);
			c.setPosition(4, 44);
		}
		var tx = 52, tw = ITEM_W - 6 - tx - 4;
		var nm = Theme.text(o, e == null ? "-" : charge ? b.getName() : name(info, e), 1.15, st == Got ? Theme.TEXT : st == Seen ? Theme.DIM : Theme.DISABLED, tx, 4);
		// sin forma ni sitio debajo, el nombre puede ocupar dos lineas (cargas de citronox)
		if( shape == "" && st != Unknown ) wrap(nm, tw, 2) else fit(nm, tw);
		var ly = 22.;
		if( shape != "" ) {
			fit(Theme.text(o, shape, 1.05, Theme.DIM, tx, ly), tw);
			ly += 15;
		}
		if( st == Unknown && e != null ) fit(Theme.text(o, KubData.get().placeShort(info, e), 1.05, Theme.CYAN, tx, ly), tw);
		if( e != null && st != Unknown && (!charge || Kubindex.known(info, e)) && onPick != null ) {
			var it = new h2d.Interactive(ITEM_W - 6, ITEM_H, o);
			it.onClick = function(_) if( box == null || box.mouseIn() ) onPick(e);
		}
	}

	/** uno de los resultados posibles de una receta al azar: su icono y, debajo, su nombre (o "???") */
	static function choice( parent : h2d.Object, b : Block, info : SaveInfo, atlas : h3d.mat.Texture, x : Float, y : Float,
			onPick : Block -> Void, box : KubScroll ) {
		var o = new h2d.Object(parent);
		o.setPosition(x, y);
		var g = new h2d.Graphics(o);
		var e = KubData.get().entryOf(b);
		var st = e == null ? Unknown : Kubindex.state(info, e);
		var w = CHOICE_W - 4, size = 36;
		Theme.rect(g, 0, 0, w, ITEM_H, 0xFFFFFF, st == Unknown ? 0.09 : 0.05);
		if( e != null ) icon(o, e, st, size, atlas).setPosition(Std.int((w - size) * 0.5), 4);
		var nm = Theme.text(o, e == null ? "-" : name(info, e), 1.0, st == Got ? Theme.TEXT : st == Seen ? Theme.DIM : Theme.DISABLED);
		// un nombre largo (Amethyste) se achica un poco antes de recortarlo
		while( nm.scaleX > 0.85 && nm.calcTextWidth(nm.text) * nm.scaleX > w - 4 ) nm.setScale(nm.scaleX - 0.05);
		fit(nm, w - 4);
		nm.setPosition(Std.int((w - nm.calcTextWidth(nm.text) * nm.scaleX) * 0.5), 44);
		if( e != null && st != Unknown && onPick != null ) {
			var it = new h2d.Interactive(w, ITEM_H, o);
			it.onClick = function(_) if( box == null || box.mouseIn() ) onPick(e);
		}
	}
}
