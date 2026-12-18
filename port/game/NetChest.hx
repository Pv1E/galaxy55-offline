import Msg;

/**
 * La cantina abierta en el servidor (anadido del port, multijugador): la del planeta y las de tu nave a bordo (NetGame) y en la
 * nave nodriza las de tu nave aparcada (GalaxyApp, alli sin NetGame), con el mismo contenido que a bordo (ShipChests). Se pide
 * abrirla (CChestOpen), el servidor manda su contenido y su version (SChest) y cada cambio va con el inventario (CChestMove) sobre
 * esa version: uno viejo o repetido no pasa. Coordenadas del servidor: las del planeta, o las de la nave con z + SHIP_Z.
 *
 * Sin esperar al servidor mas de lo necesario: la cantina se pide ya al pulsar el boton sobre ella (prefetch, GameView.mine) y se
 * abre al soltarlo (request), como siempre. Un clic dura mas o menos lo que la ida y vuelta al servidor: al soltar, su contenido
 * suele haber llegado y la ventana sale con el, ya. Si aun no, una de tu nave sale enseguida en espera (onWait: lo ultimo que se
 * sabe de ella, gris y sin poder mover nada) hasta su SChest. Lo que se ve y se mueve sigue siendo siempre lo del servidor.
 *
 * Tampoco se espera entre dos cambios seguidos: cada uno va sobre la version que tendra la cantina si pasan los anteriores, y la
 * respuesta a uno tras el que se han mandado otros no se ensena (es de antes de ellos). Antes el segundo iba con la misma version
 * que el primero, el servidor lo rechazaba y la cantina volvia atras.
 */
class NetChest {

	var mp : MultiSession;
	/** la abierta: donde esta, su version y su contenido (el de la ventana, Chest) */
	var chest : { x : Int, y : Int, z : Int, ver : Int, box : Protocol.BlockInventory };
	/**
	 * la pedida (CChestOpen) y aun no abierta: cuando se pidio, si ya se ha soltado el boton (show: se abre en cuanto llegue), su
	 * contenido si ya ha llegado (box, con su version) y quien la tiene abierta si es otro (busy, se dice al soltar)
	 */
	var asked : { x : Int, y : Int, z : Int, at : Float, show : Bool, ?box : Protocol.BlockInventory, ver : Int, ?busy : String, ?shownAt : Float };
	/**
	 * cambios mandados (CChestMove) aun sin su SChest. El servidor contesta cada uno con la cantina y despues el inventario
	 * (SInventory) tal como quedan: mientras falte alguno, lo que llega es de antes de los ultimos cambios y no se ensena
	 */
	var sent = 0;
	/** cuando se mando el ultimo: sin respuesta en MOVE_WAIT s (uno que el servidor no cuenta, ya muerto) no se espera mas */
	var sentAt = 0.;
	static inline var MOVE_WAIT = 10.;
	/** abrir y cerrar la ventana (GalaxyApp) y avisos (cantina abierta por otro) */
	public var onOpen : Protocol.BlockInventory -> Void;
	/** la ventana en espera de una cantina de tu nave, con lo ultimo que se sabe de ella (gris, sin mover nada); onOpen la cambia */
	public var onWait : Protocol.BlockInventory -> Void;
	public var onClose : Void -> Void;
	public var onToast : String -> Void;
	/**
	 * sonda (Dev, print chest): de la ultima abierta, ms entre pedirla y su contenido (serverMs) y entre soltar el boton y la ventana
	 * con lo del servidor (showMs: 0 si ya habia llegado al soltar); -1 hasta la primera
	 */
	public var serverMs(default, null) = -1.;
	public var showMs(default, null) = -1.;

	public function new( mp : MultiSession ) {
		this.mp = mp;
	}

	public inline function isOpen() return chest != null;

	/** la ventana abierta espera aun el contenido del servidor (onWait) */
	public inline function isWaiting() return chest == null && asked != null && asked.show;

	/** hay cambios de la abierta aun sin contestar: el inventario que manda ahora el servidor es de antes de ellos (NetGame) */
	public function moving() {
		if( sent > 0 && haxe.Timer.stamp() - sentAt > MOVE_WAIT ) sent = 0;
		return chest != null && sent > 0;
	}

	inline function isAsked( x : Int, y : Int, z : Int ) return asked != null && asked.x == x && asked.y == y && asked.z == z;

	function ask( x : Int, y : Int, z : Int ) {
		asked = { x : x, y : y, z : z, at : haxe.Timer.stamp(), show : false, ver : 0 };
		mp.client.send(CChestOpen(x, y, z));
		// sale ya, no con la siguiente vuelta del juego (un fotograma menos de espera)
		mp.client.flush();
	}

	/** el boton se ha pulsado sobre ella (GameView.mine): se pide ya, se abrira al soltarlo (request) */
	public function prefetch( x : Int, y : Int, z : Int ) {
		if( chest != null || isAsked(x, y, z) ) return;
		cancel();
		ask(x, y, z);
	}

	/**
	 * abrirla (al soltar el boton): con su contenido si ya ha llegado; si no, se pide (si no se habia pedido) y se abre al llegar.
	 * guess: lo ultimo que se sabe de una de tu nave (null: una del planeta, de todos, se espera sin ventana)
	 */
	public function request( x : Int, y : Int, z : Int, ?guess : Protocol.BlockInventory ) {
		if( chest != null ) return;
		if( !isAsked(x, y, z) ) {
			cancel();
			ask(x, y, z);
		}
		asked.show = true;
		asked.shownAt = haxe.Timer.stamp();
		if( asked.busy != null ) {
			// la tiene otro (la respuesta llego antes de soltar)
			var who = asked.busy;
			asked = null;
			if( onToast != null ) onToast(Lang.t("mp.chest.busy").split("%n%").join(who));
		} else if( asked.box != null )
			openAsked();
		else if( guess != null && onWait != null ) {
			// la de tu nave: lo ultimo que llego de ella en esta sesion (a bordo o en la nodriza) antes que la copia de la partida
			var known = mp.shipChests.get(x + "," + y + "," + z);
			onWait((known != null ? known : guess).copy());
		}
	}

	/** la pedida al pulsar no se ha abierto (se solto el boton mirando a otra cosa, o se rompio): el servidor la suelta */
	public function cancel() {
		if( asked == null || asked.show ) return;
		asked = null;
		mp.client.send(CChestClose);
	}

	/** la ventana se cierra (abierta o en espera) */
	public function close() {
		if( chest == null && asked == null ) return;
		chest = null;
		asked = null;
		sent = 0;
		mp.client.send(CChestClose);
	}

	/** la cantina abierta ha cambiado (SlotGrid.onChange): cantina e inventario tal como quedan */
	public function moved( inv : Protocol.InventoryInfos ) {
		if( chest == null ) return;
		mp.client.send(CChestMove(chest.x, chest.y, chest.z, chest.ver, ServerItems.netInv({ maxWeight : 0, t : chest.box, charges : [] }).t, ServerItems.netInv(inv)));
		// el siguiente, sin esperar la respuesta, va sobre la version que tendra la cantina si el servidor acepta este
		chest.ver++;
		sent++;
		sentAt = haxe.Timer.stamp();
	}

	function openAsked() {
		var a = asked;
		asked = null;
		chest = { x : a.x, y : a.y, z : a.z, ver : a.ver, box : a.box };
		sent = 0;
		showMs = Math.max(0, haxe.Timer.stamp() - a.shownAt) * 1000;
		if( onOpen != null ) onOpen(a.box);
	}

	/**
	 * SChest: la pedida (se abre, o se guarda hasta soltar el boton), la abierta como queda, rota por otro (ver < 0: se cierra) o
	 * abierta por otro (busy). Otra que ya no se espera (pedida al pulsar y soltada mirando a otra cosa) no hace nada: el servidor
	 * la ha soltado con el CChestClose que siguio
	 */
	public function received( x : Int, y : Int, z : Int, ver : Int, t : Array<Null<{ k : Int, n : Int }>>, busy : String ) {
		var same = chest != null && chest.x == x && chest.y == y && chest.z == z;
		var wanted = isAsked(x, y, z);
		if( busy != "" ) {
			if( !wanted ) return;
			if( !asked.show ) {
				asked.busy = busy;
				return;
			}
			var waiting = isWaiting();
			asked = null;
			if( onToast != null ) onToast(Lang.t("mp.chest.busy").split("%n%").join(busy));
			if( waiting && onClose != null ) onClose();
			return;
		}
		if( ver < 0 ) {
			if( z >= WorldData.SHIP_Z ) mp.shipChests.remove(x + "," + y + "," + z);
			if( same ) {
				chest = null;
				if( onClose != null ) onClose();
			} else if( wanted ) {
				var waiting = isWaiting();
				asked = null;
				if( waiting && onClose != null ) onClose();
			}
			return;
		}
		var box : Protocol.BlockInventory = [for( s in t ) NetSanitize.netSlot(s)];
		if( z >= WorldData.SHIP_Z ) mp.shipChests.set(x + "," + y + "," + z, box.copy());
		if( same ) {
			if( moving() ) {
				sent--;
				// la respuesta a un cambio tras el que se han mandado otros: lo que se ve ya es lo que quedara
				if( sent > 0 ) return;
			}
			chest.ver = ver;
			for( i in 0...chest.box.length ) chest.box[i] = i < box.length ? box[i] : null;
		} else if( wanted ) {
			serverMs = (haxe.Timer.stamp() - asked.at) * 1000;
			asked.box = box;
			asked.ver = ver;
			if( asked.show ) openAsked();
		}
	}
}
