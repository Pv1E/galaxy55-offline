import Common;

import SaveData.SaveInfo;

/**
 * Veces que el jugador ha puesto (p) y roto (b) un kube (nombre del constructor de BlockKind) y cuantos le ha dado una receta al
 * azar (r: no se saben por las veces que se hizo, como los de las demas recetas).
 */
typedef KubStat = { k : String, p : Int, b : Int, ?r : Int };

/**
 * Lo que sabe la Base de datos ESCorp de la partida (SaveInfo.kub, anadido del port). Los kubes se guardan con el nombre de su
 * constructor de BlockKind (estable aunque se anadan bloques) y siempre por su ficha (BlockNames.entry).
 */
typedef KubInfo = {
	/** apuntados con el laser al menos una vez (aunque no se pudieran romper) */
	var seen : Array<String>;
	/** recuperados: pasaron por el inventario o, si no sueltan nunca nada, se rompieron */
	var got : Array<String>;
	var stats : Array<KubStat>;
	/** planetas explorados (aterrizado al menos una vez) y su bioma */
	var planets : Array<{ id : Int, b : String }>;
	/** cometas exploradas: su sistema, su franja y su tipo */
	var comets : Array<{ sys : Int, slot : Int, b : String }>;
	/** recetas fabricadas (Data.CRAFT: id) y cuantas veces */
	var crafts : Array<{ id : Int, n : Int }>;
	/** anomalias cruzadas (id de kubindex.json) */
	var anomalies : Array<String>;
	/** cada anomalia cerca de la que se ha pasado (nearKey: planeta y su numero), para el detector de anomalias */
	var near : Array<String>;
	/** fichas nuevas desde la ultima vez que se miraron en la base de datos */
	var fresh : Array<String>;
}

/** Un aviso de la Base de datos ESCorp: que ha pasado, el nombre y el kube (o el color del tipo de planeta o cometa). */
typedef KubNews = {
	var title : String;
	var name : String;
	@:optional var block : Block;
	@:optional var state : KubState;
	@:optional var colors : Array<Int>;
	/** explicacion debajo, en varias lineas (el contrato especial: para que sirve el conteneur) */
	@:optional var text : String;
	/** segundos en pantalla (TIME si no se dice) */
	@:optional var time : Float;
	/**
	 * aviso que se repite (la carga que falta: en cada actualizacion mientras se mina): si ya esta en pantalla no se rehace, se
	 * queda entero hasta que dejen de pedirlo y luego dura su tiempo
	 */
	@:optional var key : String;
	/** color de la franja de la izquierda (Theme.ACCENT si no se dice; la carga que falta, en rojo) */
	@:optional var bar : Int;
	/** marco alrededor de todo el aviso y color del titulo (el de un regalo, en violeta: GalaxyApp.giftNews) */
	@:optional var frame : Int;
}

/**
 * Lo que el juego apunta en la Base de datos y el servidor no ve (multijugador, CKub; anadido del port): el laser toca por primera
 * vez un kube (see), una ficha nueva se mira en la base de datos (viewed) y lo puesto y roto en el hangar, que se juega en el juego
 * (en el planeta y en la nave lo cuenta el servidor). Kubindex.onOp
 */
enum abstract KubOp(Int) to Int from Int {
	var KSeen = 0;
	var KViewed = 1;
	var KPlaced = 2;
	var KBroke = 3;
	public static inline var MAX = 3;
}

/** Estado de una ficha para el jugador. */
enum abstract KubState(Int) to Int {
	var Unknown = 0;
	var Seen = 1;
	var Got = 2;
}

/**
 * Base de datos ESCorp (anadido del port): kubes repertoriados (el Kubindex), planetas y cometas explorados y recetas
 * descubiertas. Reglas:
 * - apuntar un kube con el laser lo repertoria como visto: su imagen (oscurecida), su nombre y donde encontrarlo;
 * - tenerlo en el inventario lo recupera: imagen normal, estadisticas (puestos, rotos) y sus recetas (las que lo fabrican y las
 *   que lo usan). Un kube que no suelta nada al romperlo (0 %) se recupera al romperlo; uno que suelta con suerte, solo cuando
 *   cae;
 * - una receta se descubre al recuperar uno de sus kubes (ingredientes o resultado);
 * - un tipo de planeta o de cometa se descubre al aterrizar en uno, una anomalia al pasar cerca de una (hasta entonces sale
 *   como "???" en los sitios de sus kubes); con el detector de anomalias (mejora ESCorp), pasar por primera vez cerca de otra de un
 *   tipo ya identificado tambien avisa (approach);
 * - las cargas (citronox, etherium, rosa) tienen su propia categoria: se recuperan al tenerlas.
 * - los kubes de tu nave se conocen desde el principio (shipKnown). Las cargas no son fichas: salen en las recetas que las dan.
 * En creativo se sabe todo (Kubindex.full) y no se apunta nada.
 */
class Kubindex {

	/** aviso al jugador al repertoriar algo nuevo (GalaxyApp: KubNotify, arriba a la derecha) */
	public static var onNews : KubNews -> Void;
	/**
	 * multijugador: algo de KubOp ha cambiado la Base de datos de aqui (la ficha por su clave), para el servidor (GalaxyApp:
	 * MultiSession.kub). El servidor llama a lo mismo sin estos avisos (ServerKub.change)
	 */
	public static var onOp : KubOp -> String -> Void;
	/** el naranja de la interfaz, el de los avisos de anomalia: Theme.ACCENT es este (core tambien va en el servidor, sin Theme) */
	public static inline var ACCENT = 0xFF9A1F;

	static var lastSeen : { kub : KubInfo, index : Int };

	public static function empty() : KubInfo {
		return { seen : [], got : [], stats : [], planets : [], comets : [], crafts : [], anomalies : [], near : [], fresh : [] };
	}

	/** crea los datos si la partida no los tiene (antes de copiarla para el hangar o la nodriza: las copias los comparten) */
	public static function ensure( info : SaveInfo ) : KubInfo {
		if( info.kub == null ) info.kub = empty();
		return info.kub;
	}

	/** creativo: todo se sabe */
	public static inline function full( info : SaveInfo ) return info.creative == true;

	/** clave de una ficha: el constructor de BlockKind; un kube del editor (todos son BKubeEditor) por su archivo: "editor:<archivo>#0" (SaveNames) */
	public static function key( e : Block ) return e.k == BKubeEditor ? SaveNames.nameOf(e) : Type.enumConstructor(e.k);

	/** la ficha (o la carga con ficha) de una clave (key); null si no es ninguna: el servidor mira asi las que manda el juego (CKub) */
	public static function entryOfKey( k : String ) : Block {
		var d = KubData.get();
		for( e in d.entries ) if( key(e) == k ) return e;
		for( c in d.charges ) if( key(c) == k ) return c;
		return null;
	}

	// ---------------------------------------------------------------- consultas

	public static function state( info : SaveInfo, e : Block ) : KubState {
		if( e == null ) return Unknown;
		if( full(info) ) return Got;
		var k = ensure(info), n = key(e);
		return k.got.indexOf(n) >= 0 ? Got : k.seen.indexOf(n) >= 0 ? Seen : Unknown;
	}

	public static inline function known( info : SaveInfo, e : Block ) return state(info, e) != Unknown;

	public static inline function got( info : SaveInfo, e : Block ) return state(info, e) == Got;

	/** estadisticas de la ficha; sin create, null si aun no tiene */
	public static function stat( info : SaveInfo, e : Block, create = true ) : KubStat {
		var n = key(e);
		for( s in ensure(info).stats ) if( s.k == n ) return s;
		if( !create ) return null;
		var s = { k : n, p : 0, b : 0 };
		info.kub.stats.push(s);
		return s;
	}

	/** planetas (o cometas) de ese bioma explorados */
	public static function explored( info : SaveInfo, biome : String ) : Int {
		var k = ensure(info), n = 0;
		for( p in k.planets ) if( p.b == biome ) n++;
		for( c in k.comets ) if( c.b == biome ) n++;
		return n;
	}

	/** bioma descubierto (en creativo, todos) */
	public static function biomeKnown( info : SaveInfo, biome : String ) return full(info) || explored(info, biome) > 0;

	/**
	 * Anomalia identificada: se ha pasado cerca de una (encounter). Los cristales de hexalita, que el generador no apunta, se
	 * identifican al identificar uno de sus kubes propios (KubData.anomalyOwnBlocks).
	 */
	public static function anomalyKnown( info : SaveInfo, id : String ) : Bool {
		if( full(info) || ensure(info).anomalies.indexOf(id) >= 0 ) return true;
		var a = KubData.get().anomaly(id);
		if( a == null || !a.byBlocks ) return false;
		for( e in KubData.get().anomalyOwnBlocks(id) ) if( known(info, e) ) return true;
		return false;
	}

	/**
	 * se pasa cerca de la anomalia numero i (WorldData.anomalies) del planeta donde se juega, de tipo id (GameView.updateAnomalies):
	 * su tipo queda identificado (encounter) y ella apuntada (near). Con el detector de anomalias (EscorpUpgrades.ANOMALY_DETECTOR)
	 * encendido, la primera vez que se pasa cerca de una cuyo tipo ya estaba identificado, un aviso: nunca a la vez que el de
	 * identificar su tipo. Se apunta tambien sin el detector (al comprarlo, las ya vistas no avisan)
	 */
	public static function approach( info : SaveInfo, i : Int, id : String ) {
		approachAt(info, info.uni != null ? info.uni.planetId : 0, info.seed, i, id);
	}

	/**
	 * approach en la anomalia numero i del planeta pid (su numero en la galaxia) de semilla seed: el servidor, con los de la linea del
	 * planeta (ServerKub.near), porque los de su partida no son los del planeta donde esta
	 */
	public static function approachAt( info : SaveInfo, pid : Int, seed : Int, i : Int, id : String ) {
		if( full(info) ) return;
		var k = ensure(info), known = k.anomalies.indexOf(id) >= 0;
		encounter(info, id);
		var key = nearKey(pid, seed, i);
		if( k.near.indexOf(key) >= 0 ) return;
		k.near.push(key);
		if( known && EscorpUpgrades.isOn(info, EscorpUpgrades.ANOMALY_DETECTOR) && onNews != null )
			onNews({ title : KubText.get("kub.nearanomaly"), name : KubData.get().anomalyName(id), colors : [ACCENT] });
	}

	/**
	 * la anomalia numero i del planeta donde se juega: su numero en la galaxia (uni.planetId) y su semilla, que lo distingue de un
	 * planeta de otro jugador con el mismo numero (en una galaxia, las semillas se repiten: la del sistema mas el numero del planeta)
	 */
	public static function nearKey( pid : Int, seed : Int, i : Int ) : String {
		return pid + "/" + seed + ":" + i;
	}

	/** se ha pasado cerca de una anomalia de ese tipo (approach) */
	public static function encounter( info : SaveInfo, id : String ) {
		if( full(info) ) return;
		var k = ensure(info);
		if( k.anomalies.indexOf(id) >= 0 ) return;
		k.anomalies.push(id);
		if( onNews != null ) onNews({ title : KubText.get("kub.newanomaly"), name : KubData.get().anomalyName(id), colors : [ACCENT] });
	}

	/** receta descubierta: se ha recuperado uno de sus kubes */
	public static function recipeKnown( info : SaveInfo, r : CraftRule ) : Bool {
		if( full(info) ) return true;
		for( e in KubData.get().recipeBlocks(r) ) if( got(info, e) ) return true;
		return false;
	}

	public static function craftCount( info : SaveInfo, r : CraftRule ) : Int {
		for( c in ensure(info).crafts ) if( c.id == r.id ) return c.n;
		return 0;
	}

	/**
	 * cuantos de la ficha han salido del sintetizador: las veces que se hizo cada receta que la da, por lo que da cada vez, y los
	 * que dieron las recetas al azar
	 */
	public static function made( info : SaveInfo, e : Block ) : Int {
		var d = KubData.get(), n = 0;
		for( r in d.recipesMaking(e) ) if( r.random == null ) n += craftCount(info, r) * d.recipeGives(r, e);
		var s = stat(info, e, false);
		return n + (s == null || s.r == null ? 0 : s.r);
	}

	public static function isFresh( info : SaveInfo, e : Block ) return !full(info) && ensure(info).fresh.indexOf(key(e)) >= 0;

	/** la ficha se ha mirado en la base de datos */
	public static function viewed( info : SaveInfo, e : Block ) {
		if( e != null && ensure(info).fresh.remove(key(e)) && onOp != null ) onOp(KViewed, key(e));
	}

	/** cambia en cuanto cambia algo de lo que se ve en la base de datos (DatabasePanel: una pestana guardada se rehace) */
	public static function version( info : SaveInfo ) : String {
		var k = ensure(info), used = 0, made = 0;
		for( s in k.stats ) used += s.p + s.b;
		for( c in k.crafts ) made += c.n;
		return [k.seen.length, k.got.length, k.fresh.length, k.planets.length, k.comets.length, k.anomalies.length, used, made].join(",")
			+ (full(info) ? "+" : "");
	}

	// ---------------------------------------------------------------- lo que hace el jugador

	/** el laser toca el bloque b del mundo (cada imagen mientras dure: solo la primera cuenta) */
	public static function see( info : SaveInfo, b : Block ) {
		if( full(info) || b == null ) return;
		var k = ensure(info);
		if( lastSeen != null && lastSeen.kub == k && lastSeen.index == b.index ) return;
		lastSeen = { kub : k, index : b.index };
		seeEntry(info, KubData.get().entryOrCharge(b));
	}

	/** la ficha (o carga) e queda vista si aun no lo estaba (see; el servidor, con la clave que manda el juego: ServerKub) */
	public static function seeEntry( info : SaveInfo, e : Block ) {
		if( full(info) || e == null ) return;
		var k = ensure(info), n = key(e);
		if( k.seen.indexOf(n) >= 0 || k.got.indexOf(n) >= 0 ) return;
		k.seen.push(n);
		k.fresh.push(n);
		news("kub.seen", e, Seen);
		if( onOp != null ) onOp(KSeen, n);
	}

	/** un kube llega al inventario (o se rompe uno que no suelta nunca nada) */
	public static function gain( info : SaveInfo, b : Block ) {
		if( full(info) || b == null ) return;
		var e = KubData.get().entryOrCharge(b);
		if( e == null ) return;
		var k = ensure(info), n = key(e);
		if( k.got.indexOf(n) >= 0 ) return;
		k.seen.remove(n);
		k.got.push(n);
		if( k.fresh.indexOf(n) < 0 ) k.fresh.push(n);
		news("kub.got", e, Got);
	}

	/** lo que hay en el inventario (bloques y cargas) queda recuperado; en cada cambio del inventario */
	public static function scan( info : SaveInfo, inv : Protocol.InventoryInfos ) {
		if( full(info) || inv == null ) return;
		for( s in inv.t ) if( s != null && s.n > 0 ) gain(info, Block.all[s.k]);
		for( c in inv.charges )
			if( c.n > 0 )
				for( b in KubData.get().charges ) if( Type.enumIndex(b.charge) == c.c ) gain(info, b);
	}

	/** los kubes de tu nave se conocen desde el principio: recuperados, sin aviso ni estrella (tambien tras cambiarla en el hangar) */
	public static function shipKnown( info : SaveInfo ) {
		if( full(info) ) return;
		var k = ensure(info), d = KubData.get();
		for( c in ShipData.load(ShipData.current(info)).cells ) {
			var e = d.entryOf(Block.all[c.id]);
			if( e == null || k.got.indexOf(key(e)) >= 0 ) continue;
			k.seen.remove(key(e));
			k.fresh.remove(key(e));
			k.got.push(key(e));
		}
	}

	/**
	 * el jugador ha roto b con el laser (n veces: lo roto en el hangar, que el juego cuenta y manda junto, ServerKub): cuenta en sus
	 * estadisticas y, si no suelta nunca nada de lo suyo, queda recuperado
	 */
	public static function broke( info : SaveInfo, b : Block, n = 1 ) {
		if( full(info) ) return;
		var d = KubData.get();
		var e = d.entryOf(b);
		if( e == null ) return;
		see(info, b);
		stat(info, e).b += n;
		// solo el propio kube (no la nieve que esconde una planta ni la roca rota, que llevan la ficha de otro)
		if( b.getMain() == e && d.dropChance(b) == 0 ) gain(info, b);
		if( onOp != null ) onOp(KBroke, key(e));
	}

	/** el jugador ha puesto b (n veces, como broke) */
	public static function placed( info : SaveInfo, b : Block, n = 1 ) {
		if( full(info) ) return;
		var e = KubData.get().entryOf(b);
		if( e == null ) return;
		stat(info, e).p += n;
		if( onOp != null ) onOp(KPlaced, key(e));
	}

	/** se ha fabricado la receta r y han salido outs (Data.craftRoll): en una al azar se apunta lo que ha salido */
	public static function crafted( info : SaveInfo, r : CraftRule, ?outs : Array<{ b : Block, n : Int }> ) {
		if( full(info) || r == null ) return;
		if( r.random != null && outs != null )
			for( o in outs ) {
				var e = KubData.get().entryOf(o.b);
				if( e == null ) continue;
				var s = stat(info, e);
				s.r = (s.r == null ? 0 : s.r) + o.n;
			}
		for( c in ensure(info).crafts )
			if( c.id == r.id ) {
				c.n++;
				return;
			}
		info.kub.crafts.push({ id : r.id, n : 1 });
	}

	/** se juega en un planeta o una cometa: queda explorado (y su tipo descubierto) */
	public static function visit( info : SaveInfo ) {
		if( info.hangar == true || info.mothership == true ) return;
		visitAt(info, info.biome, info.uni != null ? info.uni.planetId : 0, info.comet);
	}

	/**
	 * visit en el planeta id (su numero en la galaxia) o la cometa comet (su sistema y su franja) de bioma biome: el servidor, con los
	 * de la linea del planeta (ServerKub.visit), porque el bioma de su partida es el del ultimo planeta que el juego cargo
	 */
	public static function visitAt( info : SaveInfo, biome : String, id : Int, comet : Null<{ sys : Int, slot : Int }> ) {
		if( full(info) ) return;
		var k = ensure(info);
		var isNew = explored(info, biome) == 0;
		if( comet != null ) {
			for( c in k.comets ) if( c.sys == comet.sys && c.slot == comet.slot ) return;
			k.comets.push({ sys : comet.sys, slot : comet.slot, b : biome });
		} else {
			for( p in k.planets ) if( p.id == id ) return;
			k.planets.push({ id : id, b : biome });
		}
		if( isNew && onNews != null )
			onNews({ title : KubText.get(comet != null ? "kub.newcomet" : "kub.newbiome"), name : ExpData.ExpOffline.biomeName(biome),
				colors : Data.getBiome(Type.createEnum(BiomeKind, biome)).exploreColors });
	}

	static function news( what : String, e : Block, st : KubState ) {
		if( onNews != null ) onNews({ title : KubText.get(what), name : e.getName(), block : e, state : st });
	}
}
