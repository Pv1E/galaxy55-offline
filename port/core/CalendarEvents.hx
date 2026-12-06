/** un evento del calendario: su id y sus dias (mes * 100 + dia, incluidos; from > to = pasa por el ano nuevo) */
typedef CalendarEvent = { id : String, from : Int, to : Int };

/**
 * Eventos del calendario (anadido del port): lo que el juego solo hace en unas fechas del ano. El dia es el de la hora local de
 * la hora de las reglas (Clock): la del PC en solo, la del servidor en multijugador (quien decide lo de cada planeta).
 * Lo que hace cada uno:
 * - christmas (1 al 31 de diciembre): el Sapin de Noel (Structures, estructura "christmastree") sale en los planetas generados
 *   por primera vez esos dias, y nieva sobre el en cualquier planeta mientras dura (Structures: snow, GalaxyApp.snowArea).
 * Un planeta guarda los eventos de su primera generacion (SaveInfo.events, UniPlanet.events, planets.events del servidor) y se
 * rehace siempre con ellos, como con su version del generador: el sapin de un planeta descubierto en diciembre sigue alli en
 * enero (lo construido encima no flota, lo roto no vuelve), y uno visitado antes nunca lo tiene. Ninguno guardado = ninguno.
 * Para probar otra fecha: --date=AAAA-MM-DD (o MM-DD) en la linea de ordenes.
 */
class CalendarEvents {

	public static var ALL : Array<CalendarEvent> = [
		{ id : "christmas", from : 1201, to : 1231 },
	];

	/** dia impuesto por --date (mes * 100 + dia); null = el del reloj */
	public static var forcedDay : Null<Int>;

	/** --date=AAAA-MM-DD o --date=MM-DD de la linea de ordenes */
	public static function applyArgs() {
		for( a in Sys.args() )
			if( StringTools.startsWith(a, "--date=") ) {
				forcedDay = parseDay(a.substr(7));
				if( forcedDay == null ) Sys.stderr().writeString("--date: fecha no valida " + a.substr(7) + " (AAAA-MM-DD)\n");
			}
	}

	/** "AAAA-MM-DD" o "MM-DD" -> mes * 100 + dia (null si no es una fecha) */
	public static function parseDay( s : String ) : Null<Int> {
		var p = s.split("-");
		if( p.length < 2 ) return null;
		var m = Std.parseInt(p[p.length - 2]), d = Std.parseInt(p[p.length - 1]);
		if( m == null || d == null || m < 1 || m > 12 || d < 1 || d > 31 ) return null;
		return m * 100 + d;
	}

	/**
	 * el dia (mes * 100 + dia) de una hora en segundos (Clock.now), en la hora local: el Sapin de Noel ya no salia el 30 de
	 * noviembre por la tarde en America. El cliente y el servidor ya no tienen que estar de acuerdo: el servidor manda los eventos
	 * de cada planeta (SPlanetData)
	 */
	public static function dayOf( time : Float ) : Int {
		var d = Date.fromTime(time * 1000);
		return (d.getMonth() + 1) * 100 + d.getDate();
	}

	/** hoy: el dia impuesto por --date o el de Clock.now */
	public static function today() : Int {
		if( forcedDay != null ) return forcedDay;
		var t = Clock.now(), m = Math.floor(t / 60);
		if( m != todayMinute ) {
			todayDay = dayOf(t);
			todayMinute = m;
		}
		return todayDay;
	}

	/**
	 * Cambio del port: today sin un Date nuevo en cada llamada (GalaxyApp.snowArea la pide en cada imagen en diciembre). El dia
	 * solo cambia al empezar un minuto (a medianoche, UTC o local: los husos horarios van de 15 en 15 minutos), asi que el de
	 * todayMinute (minuto de Clock.now) vale para todo ese minuto
	 */
	static var todayMinute = -1;
	static var todayDay = 0;

	static function covers( e : CalendarEvent, day : Int ) : Bool {
		return e.from <= e.to ? day >= e.from && day <= e.to : day >= e.from || day <= e.to;
	}

	/** los ids de los eventos de ese dia (null = hoy), en el orden de ALL */
	public static function active( ?day : Int ) : Array<String> {
		if( day == null ) day = today();
		return [for( e in ALL ) if( covers(e, day) ) e.id];
	}

	public static function isActive( id : String, ?day : Int ) : Bool {
		// lo mismo que active(day).indexOf(id) >= 0, sin la lista (cambio del port: se pide en cada imagen, GalaxyApp.snowArea)
		var d = 0;
		if( day == null ) d = today() else d = day;
		for( e in ALL ) if( e.id == id && covers(e, d) ) return true;
		return false;
	}

	/** los eventos guardados de un planeta para el protocolo y la base de datos del servidor: los ids separados por comas ("" = ninguno) */
	public static function encode( events : Array<String> ) : String {
		return events == null ? "" : events.join(",");
	}

	/** al reves que encode */
	public static function decode( s : String ) : Array<String> {
		return s == null || s == "" ? [] : s.split(",");
	}

	/**
	 * algun planeta de la partida (el actual o uno visitado) se genero por primera vez con ese evento: lo que pone puede estar en
	 * su mundo aunque el evento ya no dure (KubData.listed)
	 */
	public static function inSave( info : SaveData.SaveInfo, id : String ) : Bool {
		if( info == null ) return false;
		if( info.events != null && info.events.indexOf(id) >= 0 ) return true;
		if( info.uni != null && info.uni.planets != null )
			for( p in info.uni.planets ) if( p.events != null && p.events.indexOf(id) >= 0 ) return true;
		return false;
	}
}
