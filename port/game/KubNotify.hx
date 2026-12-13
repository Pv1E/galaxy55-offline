import Common;
import Ui;
import Kubindex.KubState;
import Kubindex.KubNews;

/**
 * Avisos ligeros de la Base de datos ESCorp, arriba a la derecha de la ventana (anadido del port): un kube localizado o
 * recuperado por primera vez, un tipo de planeta o de cometa nuevo. Entran por la derecha, duran unos segundos y se apilan
 * (los mas nuevos arriba, MAX como mucho). Tambien el del contrato especial (Contracts.specialNews), con su explicacion.
 * Es el aviso de informacion por defecto del juego: tambien la carga que le falta al laser (missingCharge).
 * Los regalos recibidos van en otro, con su marco violeta (KubNews.frame), debajo de estos (top, stackHeight).
 */
class KubNotify extends h2d.Object {

	static inline var W = 300;
	static inline var H = 52;
	static inline var GAP = 6;
	static inline var TIME = 3.5;
	static inline var FADE = 0.5;
	static inline var SLIDE = 0.25;
	static inline var MAX = 4;

	var atlas : h3d.mat.Texture;
	/** primera linea de los avisos desde arriba de la ventana */
	public var top = 12.;
	/** los avisos en pantalla; dev: "titulo > nombre" (devInfo) */
	var list : Array<{ o : h2d.Object, t : Float, block : Block, time : Float, h : Float, key : String, dev : String }> = [];
	/** avisos que esperan a que se vean (later) */
	var waiting : Array<KubNews> = [];

	public function new( parent : h2d.Object, atlas : h3d.mat.Texture ) {
		super(parent);
		this.atlas = atlas;
	}

	/** alto de los avisos en pantalla, con su separacion (otros avisos van debajo: GalaxyApp.giftNotify) */
	public function stackHeight() : Float {
		var h = 0.;
		for( n in list ) h += n.h + GAP;
		return h;
	}

	/** aviso que sale cuando se vuelve al juego: con un panel abierto (los contratos) no se ve y se le acabaria el tiempo */
	public function later( n : KubNews ) {
		waiting.push(n);
	}

	/** avisos de missingCharge ya hechos, por carga (Type.enumIndex), en el idioma chargeNewsLang */
	static var chargeNews = new Map<Int, KubNews>();
	static var chargeNewsLang = -1;

	/**
	 * se mina un bloque que pide la carga c y no se tiene (GameView.lackCharge, cada actualizacion): "Laser · Charge manquante" y
	 * la carga, con su nombre y su icono (el de la Base de datos ESCorp). Cambio del port: se pide en cada imagen mientras se mina
	 * sin la carga; el aviso se hace una vez por carga (y otra si cambia el idioma) en vez de recorrer Block.all y rehacer sus
	 * textos en cada imagen. push no lo cambia
	 */
	public static function missingCharge( c : ChargeKind ) : KubNews {
		if( chargeNewsLang != Lang.cur ) {
			chargeNews.clear();
			chargeNewsLang = Lang.cur;
		}
		var n = chargeNews.get(Type.enumIndex(c));
		if( n != null ) return n;
		var b : Block = null;
		for( k in Block.all ) if( k.charge == c ) { b = k; break; }
		var name = Type.enumConstructor(c);
		n = { title : Lang.t("charge.missing"), name : Lang.t("charge.name." + name), block : b, key : "charge." + name, time : 2.5, bar : Theme.DANGER };
		chargeNews.set(Type.enumIndex(c), n);
		return n;
	}

	public function push( n : KubNews ) {
		if( n.key != null )
			for( old in list )
				if( old.key == n.key ) {
					// ya esta: sigue entero, como al acabar de entrar
					old.t = Math.min(old.t, SLIDE);
					return;
				}
		// recuperado justo despues de localizado (romper hielo, recoger): el aviso nuevo sustituye al anterior del mismo kube
		for( old in list.copy() )
			if( n.block != null && old.block == n.block ) {
				old.o.remove();
				list.remove(old);
			}
		var o = new h2d.Object(this);
		var g = new h2d.Graphics(o);
		if( n.block != null ) KubDraw.icon(o, n.block, n.state == null ? Got : n.state, 40, atlas).setPosition(10, 6);
		// los colores van en su propio dibujo: el fondo se pinta despues, cuando se sabe el alto
		else if( n.colors != null && n.colors.length > 0 ) {
			var c = new h2d.Graphics(o);
			Theme.rect(c, 14, 10, 32, 32, n.colors[0]);
			if( n.colors.length > 1 ) Theme.rect(c, 30, 10, 16, 32, n.colors[1]);
		}
		Theme.text(o, n.title, 1.1, n.frame == null ? Theme.ACCENT : n.frame, 58, 8);
		KubDraw.fit(Theme.text(o, n.name, 1.5, Theme.TEXT, 58, 24), W - 66);
		var h : Float = H;
		if( n.text != null ) {
			var t = Theme.text(o, n.text, 1.2, Theme.TEXT, 12, H);
			t.maxWidth = (W - 24) / t.scaleX;
			h = H + t.textHeight * t.scaleY + 10;
		}
		// el fondo (g es el primer hijo: queda debajo del icono y los textos), ya con el alto de la explicacion
		Theme.rect(g, 0, 0, W, h, Theme.PANEL, 0.9);
		if( n.frame != null ) {
			Theme.rect(g, 0, 0, W, h, n.frame, 0.14);
			Theme.rect(g, 0, 0, W, 2, n.frame);
			Theme.rect(g, 0, h - 2, W, 2, n.frame);
			Theme.rect(g, W - 2, 2, 2, h - 4, n.frame);
		}
		Theme.rect(g, 0, 0, 3, h, n.bar == null ? Theme.ACCENT : n.bar);
		list.unshift({ o : o, t : 0., block : n.block, time : n.time == null ? TIME : n.time, h : h, key : n.key, dev : n.title + " > " + n.name });
		while( list.length > MAX ) list.pop().o.remove();
		update(0);
	}

	public function update( dt : Float ) {
		if( visible && waiting.length > 0 ) push(waiting.shift());
		var i = list.length;
		while( i-- > 0 ) {
			var n = list[i];
			n.t += dt;
			if( n.t >= n.time ) {
				n.o.remove();
				list.splice(i, 1);
			}
		}
		// pegado al borde real de la ventana (Theme.visibleArea), no al de la zona 1280x720
		var va = Theme.visibleArea();
		var y = va.y + top;
		for( i in 0...list.length ) {
			var n = list[i];
			var s = Math.min(1, n.t / SLIDE);
			s = 1 - (1 - s) * (1 - s);
			n.o.x = va.x + va.w - W - 12 + (1 - s) * (W + 24);
			n.o.y = y;
			n.o.alpha = n.t > n.time - FADE ? (n.time - n.t) / FADE : 1;
			y += n.h + GAP;
		}
	}

	/** borde izquierdo de los avisos de la derecha: lo de arriba a la izquierda (la ayuda en pantalla) no pasa de ahi */
	public function leftX() : Float {
		var va = Theme.visibleArea();
		return va.x + va.w - W - 12;
	}

	/** pruebas (print kub): los avisos en pantalla y los que esperan */
	public function devInfo() : String
		return [for( n in list ) n.dev].join(" | ") + (waiting.length > 0 ? " (esperan " + waiting.length + ")" : "");
}
