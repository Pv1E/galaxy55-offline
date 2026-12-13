import Msg;

/**
 * La cantina abierta en el servidor (anadido del port, multijugador): la del planeta y las de tu nave a bordo (NetGame) y en la
 * nave nodriza las de tu nave aparcada (GalaxyApp, alli sin NetGame), con el mismo contenido que a bordo (ShipChests). Se pide
 * abrirla (CChestOpen), el servidor manda su contenido y su version (SChest) y cada cambio va con el inventario (CChestMove) sobre
 * esa version: uno viejo o repetido no pasa. Coordenadas del servidor: las del planeta, o las de la nave con z + SHIP_Z.
 */
class NetChest {

	var mp : MultiSession;
	/** la abierta: donde esta, su version y su contenido (el de la ventana, Chest) */
	var chest : { x : Int, y : Int, z : Int, ver : Int, box : Protocol.BlockInventory };
	/** abrir y cerrar la ventana (GalaxyApp) y avisos (cantina abierta por otro) */
	public var onOpen : Protocol.BlockInventory -> Void;
	public var onClose : Void -> Void;
	public var onToast : String -> Void;

	public function new( mp : MultiSession ) {
		this.mp = mp;
	}

	public inline function isOpen() return chest != null;

	public function request( x : Int, y : Int, z : Int ) mp.client.send(CChestOpen(x, y, z));

	/** la cantina abierta ha cambiado (SlotGrid.onChange): cantina e inventario tal como quedan */
	public function moved( inv : Protocol.InventoryInfos ) {
		if( chest == null ) return;
		mp.client.send(CChestMove(chest.x, chest.y, chest.z, chest.ver, ServerItems.netInv({ maxWeight : 0, t : chest.box, charges : [] }).t, ServerItems.netInv(inv)));
	}

	public function close() {
		if( chest == null ) return;
		chest = null;
		mp.client.send(CChestClose);
	}

	/** SChest: la cantina pedida (se abre), la abierta como queda, rota por otro (ver < 0: se cierra) o abierta por otro (busy) */
	public function received( x : Int, y : Int, z : Int, ver : Int, t : Array<Null<{ k : Int, n : Int }>>, busy : String ) {
		if( busy != "" ) {
			if( onToast != null ) onToast(Lang.t("mp.chest.busy").split("%n%").join(busy));
			return;
		}
		var same = chest != null && chest.x == x && chest.y == y && chest.z == z;
		if( ver < 0 ) {
			if( same ) {
				chest = null;
				if( onClose != null ) onClose();
			}
			return;
		}
		if( same ) {
			chest.ver = ver;
			for( i in 0...chest.box.length ) chest.box[i] = i < t.length ? NetSanitize.netSlot(t[i]) : null;
		} else {
			var box : Protocol.BlockInventory = [for( s in t ) NetSanitize.netSlot(s)];
			chest = { x : x, y : y, z : z, ver : ver, box : box };
			if( onOpen != null ) onOpen(box);
		}
	}
}
