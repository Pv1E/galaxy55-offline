import GameServer.Session;

/**
 * La vida de cada jugador en el servidor (SaveInfo.life, anadido del port, multijugador). Los golpes y las curas se juegan en el juego
 * (GameView.hit y heal: caidas, bloques que queman o curan, el agua, la arena movediza; la nave cura de pie en ella: Ship), que dice
 * la que le queda con CLife; antes solo iba en la partida que manda el juego (cada 2 minutos, F5, al despegar) y con la conexion
 * cortada se volvia con la vida de entonces. El servidor la acota a su cuerpo (0..HeroStats.lifeMax) y pone lo que sabe, como el
 * juego: vida llena al morir (CDeath, CDied, o muerto por el anti-triche) y al pasar a supervivencia (CSetMode), y quita lo de sus
 * bombas (SHit). No simula los golpes del juego. El dano minimo que cuenta el anti-triche (CheatTrack.hurt, desde la vida llena) no
 * sirve de tope: no baja con lo que cura la nave (1,6 por segundo de pie en ella), asi que a quien se ha curado alli le quitaria vida
 * de verdad, y solo cuenta con el anti-triche encendido. La vida no da nada (de la muerte se encarga el anti-triche). Cambia a menudo:
 * va a la partida sin marcarla cada vez (ServerWorlds.lazyRecord)
 */
class ServerLife {

	var worlds : ServerWorlds;

	public function new( worlds : ServerWorlds ) {
		this.worlds = worlds;
	}

	/**
	 * CLife: la vida que dice el juego, en un planeta (no en el espacio, ni en el hangar ni la nodriza: away) y no muerto por el
	 * anti-triche (hasta que aparece en su nave, lo suyo no cuenta). De mas de unas pocas por segundo, las demas se ignoran
	 */
	public function said( s : Session, v : Int ) {
		if( s.record == null || s.instance == null || ServerWorlds.away(s) || worlds.server.cheat.dead(s) || !s.lifeRate.take() ) return;
		set(s, v, true);
	}

	/** vida llena: al morir o volver a la nave con Mayus+K (CDeath, CDied, el anti-triche) y al pasar a supervivencia (CSetMode) */
	public function full( s : Session ) {
		if( s.record != null ) set(s, HeroStats.of(s.record).lifeMax, false);
	}

	/** una bomba le hace dmg (SHit), como GameView.hit: en creativo y fuera del planeta (en el hangar no se recibe dano) nada */
	public function hurt( s : Session, dmg : Float ) {
		var r = s.record;
		if( r == null || s.creative || ServerWorlds.away(s) ) return;
		set(s, (r.life == null || r.life <= 0 ? HeroStats.of(r).lifeMax : r.life) - dmg, true);
	}

	/** la vida de s, entre 0 y la de su cuerpo; lazy: sin marcar su partida (lazyRecord) */
	function set( s : Session, v : Float, lazy : Bool ) {
		var r = s.record;
		var life = Math.max(0, Math.min(HeroStats.of(r).lifeMax, v));
		if( r.life == life ) return;
		r.life = life;
		if( lazy ) worlds.lazyRecord(s) else worlds.markRecord(s);
	}
}
