import Ui;

/**
 * Pantalla con una zona que se desplaza (KubScroll) llena de controles: el foco (teclado, mando o raton) arrastra la zona para que
 * el control elegido se vea entero. Los controles se meten en box.content y se quedan en su lista de widgets, asi que el orden del
 * foco no cambia. extra: lo que cuelga debajo de cada control (su descripcion), que tambien debe verse
 */
class ScrollScreen extends Screen {

	public var box : KubScroll;
	public var extra = 0.;

	override public function setFocus( i : Int ) {
		super.setFocus(i);
		if( box != null && i >= 0 && i < widgets.length && widgets[i].parent == box.content )
			box.ensure(widgets[i].y, widgets[i].h + extra);
	}
}
