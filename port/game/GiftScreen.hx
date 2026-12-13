import Common;
import Ui;
import SlotGrid;

/**
 * Mandar un regalo (anadido del port, administradores): Pausa > Administracion > Gestion de derechos > Cadeau, en la fila de un
 * jugador que ha entrado alguna vez (conectado o no). Una fila de Msg.GIFT_SLOTS casillas que se llena desde el inventario con
 * arrastrar y soltar (SlotGrid, como el Stockage: zona 0 = el regalo, 1 = el inventario) y Envoyer (onSend: GalaxyApp.sendGift,
 * con confirmacion). Se trabaja sobre una copia del inventario: el de verdad solo cambia cuando el servidor lo dice (SInventory);
 * si cambia mientras la pantalla esta abierta, la copia vuelve a empezar desde el. Annuler (o Esc / B) no toca nada.
 */
class GiftScreen extends Screen {

	static inline var CELL = SlotGrid.CELL;

	public var grid(default, null) : SlotGrid;
	/** las casillas del regalo y la copia del inventario, tal como estan en la pantalla */
	public var gift(default, null) : Protocol.BlockInventory;
	public var inv(default, null) : Protocol.BlockInventory;
	public var onSend : Void -> Void;
	public var onCancel : Void -> Void;
	/** el inventario de verdad y como estaba al hacer la copia */
	var real : Protocol.InventoryInfos;
	var base : String;
	var sendDraw : Bool -> Void;
	var sendOver = false;
	var empty = true;

	public function new( parent : h2d.Object, atlas : h3d.mat.Texture, real : Protocol.InventoryInfos, name : String ) {
		super(parent);
		this.real = real;
		gift = [for( _ in 0...Msg.GIFT_SLOTS ) null];
		inv = [for( _ in real.t ) null];
		var w = 940;
		var hint = Theme.text(null, "", 1.3, Theme.DIM);
		hint.text = InvScreen.hintLines(hint, Lang.t("slots.hint"), w - 48).join("\n");
		var h = Std.int(344 + hint.textHeight * hint.scaleY + 18);
		var px = Std.int((Theme.W - w) * 0.5), py = Std.int((Theme.H - h) * 0.5);
		var bg = new h2d.Graphics(this);
		Theme.fullRect(bg, 0x000000, 0.35);
		Theme.rect(bg, px, py, w, h, Theme.PANEL, 0.96);
		Theme.rect(bg, px, py, w, 4, Theme.VIOLET);
		Theme.text(this, Lang.t("gift.title").split("%n%").join(name), 2.4, Theme.TEXT, px + 24, py + 18);
		Theme.text(this, Lang.t("gift.blocks"), 1.6, Theme.VIOLET, px + 24, py + 68);
		Theme.text(this, Lang.t("chest.yours"), 1.6, Theme.DIM, px + 24, py + 190);
		var tip = Theme.text(this, "", 1.6, Theme.CYAN, px + 24, py + 300);
		// Annuler y Envoyer, a la derecha de la linea del nombre
		var cancel = button(Lang.t("gift.cancel"), px + w - 24 - 180 - 12 - 160, py + 294, 160, Theme.ACCENT, false);
		cancel.onClick = function(_) if( onCancel != null ) onCancel();
		var send = button(Lang.t("gift.send"), px + w - 24 - 180, py + 294, 180, Theme.VIOLET, true);
		send.onClick = function(_) if( !empty && onSend != null ) onSend();
		tip.maxWidth = (cancel.x - 20 - tip.x) / tip.scaleX;
		hint.x = px + 24;
		hint.y = py + 344;
		addChild(hint);
		// las casillas al final: la pila del cursor se dibuja encima de todo
		grid = new SlotGrid(this, atlas);
		var z = SlotZone.ofBlocks(gift, real.maxWeight, px + 24, py + 96);
		z.tint = Theme.VIOLET;
		grid.addZone(z);
		grid.addZone(SlotZone.ofBlocks(inv, real.maxWeight, px + 24, py + 218));
		grid.onInfo = function(s) tip.text = s;
		reset();
	}

	/** boton del panel (como Cerrar en ShipStorage); main: Envoyer, apagado mientras el regalo esta vacio */
	function button( label : String, x : Float, y : Float, w : Int, col : Int, main : Bool ) : h2d.Interactive {
		var bh = 36;
		var b = new h2d.Interactive(w, bh, this);
		b.x = x;
		b.y = y;
		var g = new h2d.Graphics(b);
		var t = Theme.text(b, label, 1.7, Theme.TEXT);
		Theme.center(t, w, bh);
		function draw( on : Bool ) {
			g.clear();
			var off = main && empty;
			Theme.rect(g, 0, 0, w, bh, off ? 0xFFFFFF : on ? col : main ? col : 0xFFFFFF, off ? 0.05 : on ? 0.85 : main ? 0.35 : 0.08);
			t.textColor = off ? Theme.DISABLED : Theme.TEXT;
		}
		b.onOver = function(_) {
			if( main ) sendOver = true;
			draw(true);
		};
		b.onOut = function(_) {
			if( main ) sendOver = false;
			draw(false);
		};
		if( main ) sendDraw = draw;
		draw(false);
		return b;
	}

	static function key( t : Protocol.BlockInventory ) : String return [for( s in t ) s == null ? "-" : s.k + "x" + s.n].join(",");

	/** la copia otra vez desde el inventario de verdad, con el regalo vacio */
	function reset() {
		grid.cancel();
		for( i in 0...inv.length ) {
			var s = i < real.t.length ? real.t[i] : null;
			inv[i] = s == null || s.n <= 0 ? null : { k : s.k, n : s.n };
		}
		for( i in 0...gift.length ) gift[i] = null;
		base = key(real.t);
	}

	override function set_active( v : Bool ) {
		super.set_active(v);
		if( grid != null ) grid.enabled = v;
		return v;
	}

	override public function update( dt : Float, pad : hxd.Pad ) {
		if( !active ) return;
		// el servidor ha cambiado el inventario mientras (SInventory): se empieza otra vez desde el
		if( key(real.t) != base ) reset();
		var e = !Lambda.exists(gift, s -> s != null && s.n > 0);
		if( e != empty ) {
			empty = e;
			sendDraw(sendOver);
		}
		if( grid.update(dt, pad) ) {
			if( onCancel != null ) onCancel();
			return;
		}
		// Y del mando: Envoyer
		if( pad != null && pad.isPressed(pad.config.Y) && !empty && onSend != null ) onSend();
	}

	/** banco de pruebas (print gift): el regalo y la copia del inventario */
	public function devInfo() : String {
		function list( t : Protocol.BlockInventory ) return [for( s in t ) s == null ? "-" : EditorKubes.label(Block.all[s.k]) + "x" + s.n].join(" ");
		return "regalo [" + list(gift) + "] inventario [" + list(inv) + "]";
	}
}
