import Common;
import Msg;
import SaveData.SaveInfo;
import GameServer.Session;
import Kubindex.KubOp;

/**
 * La Base de datos ESCorp de cada jugador en el servidor (SaveInfo.kub, anadido del port para el multijugador). El juego lleva su
 * copia para los avisos al momento; la que vale es esta, la que recibe al entrar (SRecord). Ya no se toma de la partida que manda
 * el juego (ServerWorlds.clientRecord). Las mismas reglas que en el juego (Kubindex), con lo que ve el servidor:
 * - recuperado (got): lo que pasa por el inventario (ServerItems.sendInv, por donde pasa cada cambio, y lo suelto a bordo que
 *   entra al desconectarse) y lo roto que no suelta nunca nada;
 * - puestos y rotos (stats p, b): lo que el servidor acepta en el planeta (CBreak, CPlace) y en las zonas del sintetizador
 *   (CShipSet); en el hangar, que se juega en el juego, lo que este cuenta y manda junto por ficha (CKub);
 * - fabricado (crafts, stats.r): ServerShip.craft;
 * - planetas y cometas: al entrar en uno (ServerWorlds.enterRow, cometLand), con el bioma y el numero de su linea;
 * - anomalias (anomalies, near): con el mismo calculo que los descubrimientos (ServerStats.inside), cada NEAR_EVERY s como el juego;
 * - vistos y nuevos (seen, fresh): lo que toca el laser y las fichas que se miran solo los ve el juego (CKub).
 * Nada de esto da nada. La partida se guarda solo si la Base ha cambiado: commit reescribe toda la partida.
 */
class ServerKub {

	/** cada cuanto se miran las anomalias cerca de un jugador (s), como GameView.updateAnomalies */
	static inline var NEAR_EVERY = 0.5;

	var worlds : ServerWorlds;

	public function new( worlds : ServerWorlds ) {
		this.worlds = worlds;
	}

	/** f cambia la Base de s (con las reglas de Kubindex); la partida se guarda solo si algo ha cambiado */
	function change( s : Session, f : SaveInfo -> Void ) {
		var info = s.record;
		if( info == null || Kubindex.full(info) ) return;
		var k = Kubindex.ensure(info);
		var before = Kubindex.version(info), near = k.near.length;
		// sin los avisos del juego: en el del anfitrion (el mismo proceso) saldrian los de los demas, y volverian como suyos (CKub)
		var news = Kubindex.onNews, op = Kubindex.onOp;
		Kubindex.onNews = null;
		Kubindex.onOp = null;
		try f(info) catch( e : Dynamic ) {
			Kubindex.onNews = news;
			Kubindex.onOp = op;
			throw e;
		}
		Kubindex.onNews = news;
		Kubindex.onOp = op;
		if( Kubindex.version(info) != before || k.near.length != near ) worlds.markRecord(s);
	}

	/** el inventario de s ha cambiado (ServerItems.sendInv, ServerShip.keepLoot): lo que hay en el queda recuperado (GameView: Kubindex.scan) */
	public function inventory( s : Session ) {
		if( s.record != null && s.record.inv != null ) change(s, info -> Kubindex.scan(info, info.inv));
	}

	/** el servidor ha roto b por s (CBreak, CShipSet): GameView.mine */
	public function broke( s : Session, b : Block ) change(s, info -> Kubindex.broke(info, b));

	/** el servidor ha puesto b por s (CPlace, CShipSet): GameView.place */
	public function placed( s : Session, b : Block ) change(s, info -> Kubindex.placed(info, b));

	/**
	 * s entra en el planeta (o la cometa comet: su sistema y su franja) de la linea row: queda explorado, y los kubes de su nave
	 * conocidos (GalaxyApp, al cargar un planeta). Con el bioma y el numero de la linea: los de su partida son los del ultimo planeta
	 * que cargo su juego
	 */
	public function visit( s : Session, row : ServerDb.PlanetRow, ?comet : { sys : Int, slot : Int } ) {
		change(s, info -> {
			Kubindex.shipKnown(info);
			Kubindex.visitAt(info, row.biome, row.pid, comet);
		});
	}

	/** la nave de s ha cambiado (CSaveShip): sus kubes, conocidos (GalaxyApp, al volver del hangar) */
	public function shipChanged( s : Session ) change(s, info -> Kubindex.shipKnown(info));

	/** toca mirar las anomalias cerca de s (ServerWorlds.moved) */
	public function nearDue( s : Session ) return MonoClock.now() - s.kubNearAt >= NEAR_EVERY;

	/**
	 * s esta en las anomalias hits (ServerStats.inside) de list, las del planeta de la linea row: cada una queda apuntada (approach), con
	 * la misma clave que en el juego (su numero en la galaxia y su semilla: Kubindex.nearKey). Tambien en creativo y en una cometa,
	 * como el juego
	 */
	public function near( s : Session, row : ServerDb.PlanetRow, list : Array<{ x : Int, y : Int, z : Int, n : String, box : Array<Int> }>, hits : Array<Int> ) {
		s.kubNearAt = MonoClock.now();
		if( hits.length > 0 ) change(s, info -> for( i in hits ) Kubindex.approachAt(info, row.pid, row.seed, i, list[i].n));
	}

	/**
	 * CKub: lo que el juego ha apuntado y el servidor no ve. Se mira todo: la clave de una ficha o una carga de la Base (KubData, con
	 * los kubes del editor de este servidor), una vez lo visto y lo mirado, lo puesto y roto solo estando en el hangar (CWhere; el op y
	 * los limites de la clave y de n los mira Msg) y unos pocos por segundo (Session.kubRate): lo demas se ignora. Nada de esto da nada
	 */
	public function message( s : Session, op : KubOp, key : String, n : Int ) {
		if( s.record == null || (!s.local && !s.kubRate.take()) ) return;
		var e = Kubindex.entryOfKey(key);
		if( e == null ) return;
		switch( op ) {
		case KSeen if( n == 1 ): change(s, info -> Kubindex.seeEntry(info, e));
		case KViewed if( n == 1 ): change(s, info -> Kubindex.viewed(info, e));
		case KPlaced if( s.clientPlace == WHangar ): change(s, info -> Kubindex.placed(info, e, n));
		case KBroke if( s.clientPlace == WHangar ): change(s, info -> Kubindex.broke(info, e, n));
		default:
		}
	}
}
