import Msg;
import GameServer.Session;

/** Lo que el servidor sabe de la actividad de un jugador (ServerIdle), en su sesion */
typedef IdleTrack = {
	/** la ultima vez que hizo algo (ServerIdle.clock) */
	var at : Float;
	/** ya avisado de que se le va a echar (SNotice "mp.idle.warn"), hasta que vuelva a hacer algo */
	var warned : Bool;
	/** su estado (CState) la ultima vez que hizo algo, de donde se mide si se mueve o mira a otro lado; y el ultimo */
	var mark : NetState;
	var last : NetState;
}

/**
 * Expulsion de los inactivos (anadido del port): un jugador que no hace nada durante los minutos de la opcion del servidor
 * (serveur.json idleMinutes, MINUTES por defecto; los cambia un gestionnaire en Opciones multijugador, CAdmin AIdle) sale con
 * RIdle, guardado como en cualquier salida (GameServer.drop). Un aviso antes (WARN). Cuenta como hacer algo:
 * - moverse (mas de MOVE bloques en horizontal) o mirar a otro lado (TURN), en sus estados (CState). Los estados iguales que
 *   el cliente manda sin parar no cuentan, ni caer o flotar (la altura), ni un salto de sitio que no viene de el (aterrizar,
 *   reaparecer al morir, una correccion del anti-triche, la vuelta al planeta por el otro lado);
 * - cualquier accion (romper, poner, activar, abrir una cantina, el chat, la tienda, la nave, los menus que van al servidor...);
 * - CActive: su juego dice que ha tocado el teclado, el raton o la pantalla, tambien en lo que el servidor no ve (el hangar, el
 *   mapa, el inventario).
 * No cuentan el ping, lo que el juego dice solo (el mapa, la vida, el paso del tutorial, la Base de datos: CMap, CLife, CTuto, CKub),
 * recoger lo que tiene al lado (CPick, automatico) ni morir.
 * Una pestana del navegador escondida o parada no manda nada: inactivo. El jugador del anfitrion nunca sale (pararia su servidor).
 */
class ServerIdle {

	/** minutos por defecto de la opcion del servidor (ServerFiles.defaults) */
	public static inline var MINUTES = 15;
	/** el aviso, este tiempo antes (s); con un limite mas corto (pruebas), a la mitad */
	public static inline var WARN = 60.;
	/** moverse: a mas de esto (bloques, en horizontal) de donde estaba la ultima vez que hizo algo */
	public static inline var MOVE = 1.5;
	/** mirar a otro lado: un giro de mas de esto (rad, horizontal o vertical) */
	public static inline var TURN = 0.02;
	/** de un estado al siguiente, mas que esto (bloques) no es andar: lo ha movido el juego o el servidor (se mide desde alli) */
	public static inline var JUMP = 8.;

	var server : GameServer;
	/** el reloj de la inactividad (s); NetTest pone uno falso para no esperar los minutos */
	public var clock : Void -> Float = MonoClock.now;
	/** pruebas: GALAXY55_IDLE_SECONDS=N en vez de la opcion del servidor (un ensayo corto con dos juegos) */
	public var testSeconds : Null<Float>;

	public function new( server : GameServer ) {
		this.server = server;
		var e = Sys.getEnv("GALAXY55_IDLE_SECONDS");
		var v = e == null ? Math.NaN : Std.parseFloat(e);
		if( !Math.isNaN(v) && v > 0 ) testSeconds = v;
	}

	/** segundos sin hacer nada antes de echar a un jugador (0: nunca) */
	public function limit() : Float {
		return testSeconds != null ? testSeconds : server.files.options.idleMinutes * 60.;
	}

	function track( s : Session ) : IdleTrack {
		if( s.idle == null ) s.idle = { at : clock(), warned : false, mark : null, last : null };
		return s.idle;
	}

	/** m acaba de llegar de s, ya dentro del juego: si es algo que hace el jugador */
	public function heard( s : Session, m : ClientMsg ) {
		var t = track(s);
		switch( m ) {
		case CState(st):
			var last = t.last;
			t.last = st;
			if( last == null || flat(last, st) > JUMP || t.mark == null ) t.mark = st;
			else if( flat(t.mark, st) > MOVE || Math.abs(Msg.wrapAngle(st.yaw - t.mark.yaw)) > TURN || Math.abs(st.pitch - t.mark.pitch) > TURN ) active(t);
		default:
			if( counts(m) ) active(t);
		}
	}

	/** distancia en horizontal entre dos estados (la altura no: caer, saltar en el sitio, flotar en el agua) */
	static inline function flat( a : NetState, b : NetState ) : Float {
		var dx = a.x - b.x, dy = a.y - b.y;
		return Math.sqrt(dx * dx + dy * dy);
	}

	function active( t : IdleTrack ) {
		t.at = clock();
		t.warned = false;
		t.mark = t.last;
	}

	/** lo que cuenta como hacer algo (los estados aparte: heard) */
	static function counts( m : ClientMsg ) : Bool {
		return switch( m ) {
		case CActive, CTalk(_, _, _), CAdmin(_, _, _), CAdminUid(_, _, _), CAdminQuery(_, _), CSetMode(_), CNewGame(_), CLand(_, _), CTakeoff,
			CBreak(_, _, _, _, _), CPlace(_, _, _, _, _, _, _), CAccess(_, _), CInvite(_, _), CRemoveGuest(_, _), CTransfer(_, _), CAbandon(_),
			CGetAccess(_), CThrow(_, _, _), CInvLayout(_, _), CCreative(_, _, _, _), CChestOpen(_, _, _), CChestMove(_, _, _, _, _, _),
			CChestClose, CActivate(_, _, _), CEcon(_, _, _, _), CShipSet(_, _, _, _, _, _, _), CShipCraft(_, _, _), CStorage(_, _, _),
			CSaveShip(_, _, _), CShipMove(_, _), CLeaveAccess(_, _), CWhere(_), CStaffJoin(_), CHide(_), CGiftSend(_, _, _), CGiftClaim(_),
			CJoinByName(_), CSignSet(_, _, _, _, _, _):
			true;
		// Mayus+K (morir a mano) si; morir de algo, no
		case CDeath(manual): manual;
		default: false;
		}
	}

	/**
	 * s (dentro del juego) lleva demasiado sin hacer nada: hay que echarle (GameServer.kickIdle). Antes se le avisa una vez
	 * (SNotice "mp.idle.warn" con los segundos que le quedan); hacer algo lo anula
	 */
	public function expired( s : Session ) : Bool {
		var lim = limit();
		if( lim <= 0 || s.local ) return false;
		var t = track(s), idle = clock() - t.at;
		if( idle >= lim ) return true;
		if( !t.warned && idle >= lim - Math.min(WARN, lim * 0.5) ) {
			t.warned = true;
			s.send(SNotice("mp.idle.warn", ["" + Math.ceil(lim - idle)]));
		}
		return false;
	}

	/** la opcion ha cambiado: todos empiezan a contar de nuevo (si no, al bajarla, los que llevan un rato saldrian sin aviso) */
	public function restart( list : Array<Session> ) {
		for( s in list ) {
			var t = track(s);
			t.at = clock();
			t.warned = false;
		}
	}
}
