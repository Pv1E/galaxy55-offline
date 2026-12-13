/**
 * La rueda del raton en el navegador, en pasos (anadido del port). Heaps da cada evento "wheel" como deltaY / 120 y el juego avanza una
 * casilla, una pagina o unas lineas por evento (solo mira el signo). Con una rueda de muescas hay un evento por muesca, pero un trackpad
 * o un Magic Mouse (Mac) mandan decenas de eventos pequenos por gesto, y despues los de la inercia: la barra de inventario daba vueltas
 * sin control y las listas y el chat saltaban de un extremo a otro.
 * Cada evento es de una muesca o de un gesto continuo:
 * - muesca, un paso: deltaMode en lineas o paginas (Firefox); wheelDeltaY multiplo de 120 (Chrome, Edge y Safari con una rueda en
 *   Windows y Linux); deltaY multiplo de MAC_NOTCH (una rueda en un Mac con Chrome o Safari). Las lineas y las muescas del Mac valen
 *   para el resto del gesto: macOS acelera la rueda y las muescas siguientes ya no son multiplos;
 * - continuo (trackpad, Magic Mouse, ruedas sin muescas): los pixeles se suman y cada STEP_PX dan un paso, uno como mucho por evento.
 * En el PC (HashLink) la rueda llega de SDL3, que suma los decimales el mismo (GalaxyApp.main, SDL_MOUSE_INTEGER_MODE).
 */
class WheelSteps {

	/** el de la pagina (WebMain) y el de la orden webwheel de Dev */
	public static var browser(default, null) = new WheelSteps();

	/** pixeles de un paso en un gesto continuo: lo que baja una lista por paso (KubScroll 60 px, tres lineas del chat) */
	public static inline var STEP_PX = 50.;
	/** un evento tras esta pausa empieza otro gesto */
	public static inline var GAP_MS = 300.;
	/** una muesca de rueda en un Mac con Chrome o Safari: 0.1 lineas de macOS (6554 / 65536) x 40 px */
	static inline var MAC_NOTCH = 4.000244140625;

	var last = -1e9;
	/** este gesto es de una rueda de muescas (Firefox o Mac) */
	var notched = false;
	/** pixeles sumados del gesto continuo que aun no llegan a un paso */
	var rest = 0.;

	public function new() {}

	/**
	 * Pasos de un evento wheel del navegador: 1 hacia abajo, -1 hacia arriba (como hxd.Event.wheelDelta), 0 ninguno (un gesto continuo
	 * que aun no llega a STEP_PX). mode: deltaMode, que hay que leer antes que deltaY (Firefox pasa las lineas a pixeles si se lee
	 * deltaY primero); wdx, wdy: wheelDeltaX y wheelDeltaY (0 si el navegador no los tiene); ms: timeStamp. Con Mayus, macOS (y algunos
	 * navegadores) mandan la rueda en horizontal: deltaX vale entonces como deltaY
	 */
	public function step( dx : Float, dy : Float, shift : Bool, mode : Int, wdx : Float, wdy : Float, ms : Float ) : Int {
		if( dy == 0 && shift ) {
			dy = dx;
			wdy = wdx;
		}
		if( dy == 0 || Math.isNaN(dy) ) return 0;
		if( ms - last > GAP_MS ) {
			notched = false;
			rest = 0;
		}
		last = ms;
		if( mode != 0 || multiple(dy, MAC_NOTCH) ) notched = true;
		if( notched || multiple(wdy, 120) ) {
			rest = 0;
			return dy > 0 ? 1 : -1;
		}
		// continuo: al cambiar de sentido se empieza de cero
		if( rest * dy < 0 ) rest = 0;
		rest += dy;
		if( Math.abs(rest) < STEP_PX ) return 0;
		var n = rest > 0 ? 1 : -1;
		// lo que pasa de un paso en un solo evento no se guarda (un movimiento brusco no hace tres pasos de golpe)
		rest = (rest - n * STEP_PX) % STEP_PX;
		return n;
	}

	/** v es un multiplo (distinto de 0) de unit */
	static function multiple( v : Float, unit : Float ) : Bool {
		var a = Math.abs(v);
		if( a == 0 || Math.isNaN(a) ) return false;
		var k = Math.round(a / unit);
		return k >= 1 && Math.abs(a - k * unit) < 1e-6 * k;
	}

	/** el evento del juego (EWheel en x, y de la ventana) de los pasos de un evento wheel del navegador; false si no hay ningun paso */
	public static function dispatch( steps : Int, x : Float, y : Float ) : Bool {
		if( steps == 0 ) return false;
		var e = new hxd.Event(EWheel, x, y);
		e.wheelDelta = steps;
		hxd.Window.getInstance().event(e);
		return true;
	}
}
