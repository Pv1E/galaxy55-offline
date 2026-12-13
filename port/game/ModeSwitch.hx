import Ui;

/**
 * Bascula creativo <-> supervivencia de una partida creada en creativo (anadido del port, GameView.setSurvival). La partida
 * sigue siendo creativa (SaveInfo.creative): licencias sin limite, Base de datos ESCorp completa, etiqueta de la lista.
 * ModeSwitch.button es el boton, con GalaxyApp.switchMode al pulsarlo: en creativo va abajo a la derecha de la paleta
 * (Palette.addCornerButton, Y del mando); en supervivencia, la tecla de la paleta abre la pantalla de inventario y va arriba a
 * la derecha (InvScreen.addCornerButton, Select del mando: alli Y tira, como al jugar).
 */
class ModeSwitch {

	/** el boton de la bascula: "Pasar a supervivencia" (toSurvival) o "Volver a creativo"; se resalta con el raton encima */
	public static function button( parent : h2d.Object, toSurvival : Bool, fn : Void -> Void ) : Button {
		return labeled(parent, [Lang.t(toSurvival ? "mode.toSurvival" : "mode.toCreative")], fn);
	}

	/**
	 * un boton del mismo estilo con el primero de labels, del ancho del mas largo (los otros salen con Widget.setLabel: Devenir invisible
	 * y Redevenir visible de la paleta de un administrador)
	 */
	public static function labeled( parent : h2d.Object, labels : Array<String>, fn : Void -> Void ) : Button {
		var w = 0.;
		for( l in labels ) {
			var t = Theme.text(null, l, 2.0, Theme.TEXT);
			w = Math.max(w, t.textWidth * t.scaleX);
		}
		var b = new Button(parent, labels[0], Std.int(w) + 48, 44);
		@:privateAccess {
			b.label.setScale(2.0);
			b.redraw();
			b.inter.onOut = function(_) b.focused = false;
		}
		b.onHover = function(_) b.focused = true;
		b.onActivate = fn;
		return b;
	}

}
