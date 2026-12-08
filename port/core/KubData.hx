import Common;
import SaveData.SaveInfo;

/** Anomalia del terreno (DetailsGenerator): nombre en los tres idiomas y biomas en los que puede salir (null = todos). */
typedef KubAnomaly = {
	var id : String;
	var names : Array<String>;
	var biomes : Array<String>;
	/** el generador no la apunta (cristales de hexalita): se identifica al identificar uno de sus kubes propios */
	var byBlocks : Bool;
	/**
	 * la de un evento del calendario (CalendarEvents, el Sapin de Noel): solo se lista mientras dura, una vez identificada o si un
	 * planeta de la partida se genero con el (sigue en su mundo)
	 */
	var event : String;
}

/** Donde se encuentra una ficha: biomas de planeta, anomalias (id) y tipos de cometa. */
typedef KubPlace = {
	var biomes : Array<String>;
	var anomalies : Array<String>;
	var comets : Array<String>;
}

/** Categoria de una ficha en el Kubindex (una ficha puede estar en varias). */
enum abstract KubCat(Int) to Int {
	var CPlanet = 0;
	var CAnomaly = 1;
	var CComet = 2;
	var CCraft = 3;
	var CSpecial = 4;
	/** las cargas (citronox, etherium, rosa): fichas aparte, fuera de "Todos" */
	var CCharge = 5;
}

/**
 * Datos fijos de la Base de datos ESCorp (anadido del port): las fichas del Kubindex, donde se encuentra cada una y las recetas
 * en las que entra. Los sitios estan en kubindex.json (junto a los graficos, ver Res), que se edita sin recompilar:
 * - "anomalies": las anomalias del terreno con su nombre y sus biomas;
 * - "places": por bloque (constructor de BlockKind), sus sitios: un bioma de planeta ("BIMoon"), un tipo de cometa
 *   ("BICometCinder", ver Comets.KINDS) o una anomalia ("a:volcano");
 * - "hidden": bloques con nombre que no son fichas (pruebas, los de la Ciudad muerta);
 * - "hiddenBiomes": biomas que no estan en la base de datos (la Ciudad muerta: nunca sale en el mapa);
 * - "special": bloques que son especiales aunque salgan en una anomalia (el motor espacial de la capsula estrellada);
 * - "descriptions": por ficha, un texto corto que cuenta su historia, por idioma ("fr", "en", "es", como Lang.CODES). Sale en
 *   la ficha del Kubindex; si falta en el idioma del juego, en otro (DESCRIPTION_FALLBACK). Lo escriben los redactores en el
 *   JSON de KubDescTool (--export) y se mete aqui con --import.
 * Las fichas son los bloques con nombre (BlockNames.entry) que se pueden apuntar. Categorias: planeta, cometa y fabricado si
 * sale en un terreno, en una cometa o en una receta; anomalia solo si no sale en ninguno de ellos (la phosphomousse de las
 * ruinas es de planeta, el blindaje fabricado); especial lo que no esta en ningun sitio (nave, nave nodriza) y "special".
 */
class KubData {

	static var inst : KubData;

	public static function get() : KubData {
		if( inst == null ) {
			inst = new KubData(Res.path("kubindex.json") #if nodejs , Res.text("kubindex.json") #end);
			inst.applyEditor();
		}
		return inst;
	}

	/** pruebas (Dev "kub load RUTA"): otro archivo */
	public static function reload( path : String ) {
		inst = new KubData(path);
		inst.applyEditor();
	}

	/** el primer bloque de cada kube del editor cargado (KubeRecipes.apply): son fichas, al final, con las recetas de Data.EDITOR_CRAFT */
	static var editorBlocks = new Array<Block>();

	public static function setEditor( blocks : Array<Block> ) {
		editorBlocks = blocks.copy();
		if( inst != null ) inst.applyEditor();
	}

	/** todas las fichas, en el orden de los datos (sin las cargas) */
	public var entries(default, null) : Array<Block> = [];
	/** las cargas con ficha propia (categoria Cargas): amarilla, azul y rosa; la de hexalita no */
	public var charges(default, null) : Array<Block> = [];
	public var anomalies(default, null) : Array<KubAnomaly> = [];
	var places = new Map<Int, KubPlace>();
	var hiddenBiomes = new Map<String, Bool>();
	var special = new Map<Int, Bool>();
	var isEntry = new Map<Int, Bool>();
	var makes = new Map<Int, Array<CraftRule>>();
	var usedIn = new Map<Int, Array<CraftRule>>();
	/** posicion de cada resultado en kubindex.json recipeOrder (madera, piedra, nave...), para el orden de las recetas */
	var outOrder = new Map<Int, Int>();
	var recipeKeys = new Map<Int, Float>();
	/** descripcion de cada ficha (o carga) por idioma: indice del bloque => codigo del idioma => texto */
	var descriptions = new Map<Int, Map<String, String>>();

	/**
	 * idiomas en los que se busca la descripcion si no la hay en el del juego: ingles (el que mas jugadores entienden), luego
	 * frances (el de los redactores: siempre esta) y espanol
	 */
	public static var DESCRIPTION_FALLBACK = ["en", "fr", "es"];

	/** planetas en el orden de la pestana Espacio, que tambien ordena las fichas */
	public static var PLANETS = ["BIAutumn", "BIMoon", "BIMars", "BIWinterPeaks", "BIAcidForest"];
	/** grupos del orden de las fichas (planetas, cometas, anomalias, fabricado, especial, kubes) y sitio dentro de cada uno */
	static inline var GROUP = 1000000.;
	static inline var SUB = 10000.;
	/** recetas cuyo resultado no esta en recipeOrder ni comparte primer ingrediente con otra: al final */
	static inline var UNLISTED = 100000.;

	/** text: el contenido ya leido (Node: el de server.js) */
	function new( path : String, ?text : String ) {
		var o : Dynamic = try haxe.Json.parse(text != null ? text : sys.io.File.getContent(path)) catch( e : Dynamic ) {
			Sys.stderr().writeString(path + ": " + e + "\n");
			{};
		};
		var hidden = new Map<String, Bool>();
		if( o.hidden != null ) for( h in (o.hidden : Array<Dynamic>) ) hidden.set(Std.string(h), true);
		if( o.hiddenBiomes != null ) for( h in (o.hiddenBiomes : Array<Dynamic>) ) hiddenBiomes.set(Std.string(h), true);
		if( o.anomalies != null )
			for( a in (o.anomalies : Array<Dynamic>) )
				anomalies.push({
					id : Std.string(a.id),
					names : [for( n in (a.names : Array<Dynamic>) ) Std.string(n)],
					biomes : a.biomes == null ? null : [for( b in (a.biomes : Array<Dynamic>) ) Std.string(b)],
					byBlocks : a.byBlocks == true,
					event : a.event == null ? null : Std.string(a.event),
				});
		for( b in Block.all ) {
			if( b == null || BlockNames.entry(b) != b || hidden.exists(Type.enumConstructor(b.k)) ) continue;
			// ni lo que no se puede apuntar (liquidos), ni lo que no se rompe nunca (roca madre), ni las cargas (se citan en las recetas)
			if( !b.hasProp(PCanPick) || (b.requiredPower != null && b.requiredPower < 0) || b.charge != null ) continue;
			entries.push(b);
			isEntry.set(b.index, true);
		}
		for( b in Block.all ) if( b != null && b.charge != null && b.charge != CBonus && BlockNames.entry(b) == b ) charges.push(b);
		if( o.descriptions != null )
			for( f in Reflect.fields(o.descriptions) ) {
				var b = try Block.get(Type.createEnum(BlockKind, f)) catch( e : Dynamic ) null;
				var e = b == null ? null : entryOrCharge(b);
				if( e == null ) {
					Sys.stderr().writeString(path + ": descriptions: " + f + " no es una ficha del Kubindex\n");
					continue;
				}
				var v : Dynamic = Reflect.field(o.descriptions, f);
				for( l in Reflect.fields(v) ) {
					if( Lang.CODES.indexOf(l) < 0 ) {
						Sys.stderr().writeString(path + ": descriptions: " + f + ": idioma desconocido " + l + "\n");
						continue;
					}
					setDescription(e, l, Std.string(Reflect.field(v, l)));
				}
			}
		if( o.places != null )
			for( f in Reflect.fields(o.places) ) {
				var b = try Block.get(Type.createEnum(BlockKind, f)) catch( e : Dynamic ) null;
				var e = b == null ? null : entryOrCharge(b);
				if( e == null ) {
					Sys.stderr().writeString(path + ": " + f + " no es una ficha del Kubindex\n");
					continue;
				}
				var p = placeOf(e);
				for( s in (Reflect.field(o.places, f) : Array<Dynamic>) ) {
					var s = Std.string(s);
					var list = StringTools.startsWith(s, "a:") ? p.anomalies : Comets.KINDS.indexOf(s) >= 0 ? p.comets : p.biomes;
					var v = StringTools.startsWith(s, "a:") ? s.substr(2) : s;
					if( list.indexOf(v) < 0 ) list.push(v);
				}
			}
		if( o.special != null )
			for( f in (o.special : Array<Dynamic>) ) {
				var b = try Block.get(Type.createEnum(BlockKind, Std.string(f))) catch( e : Dynamic ) null;
				var e = b == null ? null : entryOf(b);
				if( e != null ) special.set(e.index, true);
			}
		if( o.recipeOrder != null ) {
			var n = 0;
			for( g in (o.recipeOrder : Array<Dynamic>) )
				for( f in (g.out : Array<Dynamic>) ) {
					var b = try Block.get(Type.createEnum(BlockKind, Std.string(f))) catch( e : Dynamic ) null;
					if( b == null ) Sys.stderr().writeString(path + ": recipeOrder: " + f + " no es un bloque\n");
					else outOrder.set(b.index, n++);
				}
		}
		indexRecipes();
	}

	/** recetas que fabrican cada ficha y que la usan (las del juego y las de los kubes del editor) */
	function indexRecipes() {
		makes = new Map();
		usedIn = new Map();
		recipeKeys = new Map();
		for( r in Data.allCraft() ) {
			for( o in Data.craftOutputs(r) ) add(makes, entryOf(o.b), r);
			for( e in recipeBlocks(r, false) ) add(usedIn, e, r);
		}
	}

	/**
	 * Los kubes del editor cargados son fichas (anadido del port): al final (entryKey, grupo de los kubes), en Fabricados si tienen
	 * receta y si no en Especiales. Cambian con la partida (EditorKubes) o el servidor; sus recetas, con ellos.
	 */
	function applyEditor() {
		for( e in entries.copy() )
			if( e.k == BKubeEditor ) {
				entries.remove(e);
				isEntry.remove(e.index);
			}
		for( b in editorBlocks ) {
			entries.push(b);
			isEntry.set(b.index, true);
		}
		indexRecipes();
	}

	static function add( m : Map<Int, Array<CraftRule>>, e : Block, r : CraftRule ) {
		if( e == null ) return;
		var l = m.get(e.index);
		if( l == null ) m.set(e.index, l = []);
		if( l.indexOf(r) < 0 ) l.push(r);
	}

	/** ficha de un bloque del mundo o del inventario (null = no esta en el Kubindex) */
	public function entryOf( b : Block ) : Block {
		if( b == null ) return null;
		// un kube del editor (todos llevan BKubeEditor): su primer bloque, si esta cargado (sus giros y la puerta abierta van a el)
		if( b.k == BKubeEditor ) {
			var m = b.getMain();
			return isEntry.exists(m.index) ? m : null;
		}
		var e = BlockNames.entry(b);
		return e != null && isEntry.exists(e.index) ? e : null;
	}

	/** ficha de un bloque o, si es una de las cargas con ficha, la propia carga */
	public function entryOrCharge( b : Block ) : Block {
		if( b == null ) return null;
		return charges.indexOf(b) >= 0 ? b : entryOf(b);
	}

	/** bloques que la sueltan al romperlos, con cuantas (citronox viejo: 3 cargas amarillas) */
	public function chargeSources( c : Block ) : Array<{ e : Block, n : Int }> {
		var out : Array<{ e : Block, n : Int }> = [];
		for( b in Block.all ) {
			var d = b == null ? null : b.getDrop();
			var e = d == null || d.b != c || b == c ? null : entryOf(b);
			if( e == null || Lambda.exists(out, function(s) return s.e == e) ) continue;
			out.push({ e : e, n : d.count });
		}
		return out;
	}

	/** recetas que la fabrican (citronox: 25 cargas amarillas) */
	public function chargeRecipes( c : Block ) : Array<CraftRule> return [for( r in Data.allCraft() ) if( Data.craftOut(r) == c ) r];

	/** fichas que piden esa carga para minarlas */
	public function chargeNeeded( c : Block ) : Array<Block> return [for( e in entries ) if( chargeFor(e) == c.charge ) e];

	/**
	 * Fichas en el orden de la base de datos. Primero las de los planetas, por planeta (el primero de PLANETS donde salen) y,
	 * dentro, como en la pestana Espacio (terrainRank); luego las de las cometas y las que solo dan las anomalias. Despues lo
	 * fabricado, en el orden de sus recetas, y al final lo especial (nave, nave nodriza) y los kubes, en el orden de los datos.
	 * byRecipe (categoria Fabricados): todo lo que se fabrica va en el orden de sus recetas, tambien lo que sale en un planeta
	 * (el tronco de lunimeuse con la piedra, tras las planchas).
	 */
	public function sortEntries( list : Array<Block>, byRecipe = false ) : Array<Block> {
		var keys = [for( e in list ) e.index => entryKey(e, byRecipe)];
		list.sort(function(a, b) {
			var d = keys.get(a.index) - keys.get(b.index);
			return d != 0 ? (d < 0 ? -1 : 1) : a.index - b.index;
		});
		return list;
	}

	function entryKey( e : Block, byRecipe : Bool ) : Float {
		if( BlockNames.isKube(e.k) ) return 5 * GROUP + e.index;
		if( special.exists(e.index) ) return 4 * GROUP + e.index;
		var made = recipesMaking(e);
		if( byRecipe && made.length > 0 ) return 3 * GROUP + firstRecipeKey(made);
		var p = placeOf(e);
		var planet = firstIn(PLANETS, p.biomes);
		if( planet >= 0 ) return planet * SUB + terrainRank(e);
		var comet = firstIn(Comets.KINDS, p.comets);
		if( comet >= 0 ) return GROUP + comet * SUB + terrainRank(e);
		if( made.length > 0 ) return 3 * GROUP + firstRecipeKey(made);
		var anomaly = firstIn([for( a in anomalies ) a.id], p.anomalies);
		if( anomaly >= 0 ) return 2 * GROUP + anomaly * SUB + terrainRank(e);
		return 4 * GROUP + e.index;
	}

	function firstRecipeKey( list : Array<CraftRule> ) : Float {
		var k = Math.POSITIVE_INFINITY;
		for( r in list ) k = Math.min(k, recipeKey(r));
		return k;
	}

	/** posicion en order del primero que esta en list (-1 si ninguno) */
	static function firstIn( order : Array<String>, list : Array<String> ) : Int {
		for( i in 0...order.length ) if( list.indexOf(order[i]) >= 0 ) return i;
		return -1;
	}

	/** recetas en el orden de la base de datos (recipeKey) y, con el mismo resultado, por numero */
	public function sortRecipes( list : Array<CraftRule> ) : Array<CraftRule> {
		list.sort(function(a, b) {
			var d = recipeKey(a) - recipeKey(b);
			return d != 0 ? (d < 0 ? -1 : 1) : a.id - b.id;
		});
		return list;
	}

	/**
	 * Clave de orden de una receta: el sitio de su resultado en kubindex.json recipeOrder (madera, piedra, nave, vidrio y luz,
	 * agregados, hierro y aparatos, cargas). Un resultado que no esta en la lista va tras las recetas con su mismo primer
	 * ingrediente (un bloque de rosh nuevo, tras los de rosh) y, si no hay ninguna, al final.
	 */
	function recipeKey( r : CraftRule ) : Float {
		var k = recipeKeys.get(r.id);
		if( k != null ) return k;
		var o = outOrder.get(Data.craftOut(r).index);
		// las de los kubes del editor, tras todas las del juego
		if( KubeRecipes.isEditor(r) ) k = 2 * UNLISTED + r.id;
		else if( o != null ) k = o;
		else {
			var first = Data.craftLayer(r, 0), last = -1;
			for( q in Data.CRAFT ) {
				var qo = outOrder.get(Data.craftOut(q).index);
				if( qo != null && Data.craftLayer(q, 0) == first && qo > last ) last = qo;
			}
			k = last >= 0 ? last + 0.5 : UNLISTED + r.id;
		}
		recipeKeys.set(r.id, k);
		return k;
	}

	public function placeOf( e : Block ) : KubPlace {
		var p = places.get(e.index);
		if( p == null ) places.set(e.index, p = { biomes : [], anomalies : [], comets : [] });
		return p;
	}

	/**
	 * descripcion de la ficha en el idioma del juego o, si no la tiene en el, en el primero de DESCRIPTION_FALLBACK que tenga;
	 * null = ninguna (la ficha no muestra nada)
	 */
	public function description( e : Block ) : String {
		var d = e == null ? null : descriptions.get(e.index);
		if( d == null ) return null;
		if( d.exists(Lang.code()) ) return d.get(Lang.code());
		for( l in DESCRIPTION_FALLBACK ) if( d.exists(l) ) return d.get(l);
		return null;
	}

	/** descripcion en ese idioma, sin buscar en otro (null = no la tiene) */
	public function descriptionIn( e : Block, lang : String ) : String {
		var d = e == null ? null : descriptions.get(e.index);
		return d == null ? null : d.get(lang);
	}

	/** pone la descripcion de la ficha en un idioma; un texto vacio (o solo espacios) la quita */
	public function setDescription( e : Block, lang : String, text : String ) {
		if( e == null ) return;
		var d = descriptions.get(e.index);
		if( text == null || StringTools.trim(text) == "" ) {
			if( d == null ) return;
			d.remove(lang);
			if( !d.keys().hasNext() ) descriptions.remove(e.index);
			return;
		}
		if( d == null ) descriptions.set(e.index, d = new Map());
		d.set(lang, StringTools.trim(text));
	}

	public function anomaly( id : String ) : KubAnomaly {
		for( a in anomalies ) if( a.id == id ) return a;
		return null;
	}

	/** recetas que fabrican la ficha */
	public function recipesMaking( e : Block ) : Array<CraftRule> {
		var l = makes.get(e.index);
		return l == null ? [] : l;
	}

	/** recetas que la usan */
	public function recipesUsing( e : Block ) : Array<CraftRule> {
		var l = usedIn.get(e.index);
		return l == null ? [] : l;
	}

	/** fichas de una receta: sus ingredientes y, con out, sus resultados */
	public function recipeBlocks( r : CraftRule, out = true ) : Array<Block> {
		var l = [];
		for( i in 0...r.schema.length ) {
			var e = entryOf(Data.craftLayer(r, i));
			if( e != null && l.indexOf(e) < 0 ) l.push(e);
		}
		if( out )
			for( k in Data.craftOutputs(r) ) {
				var o = entryOf(k.b);
				if( o != null && l.indexOf(o) < 0 ) l.push(o);
			}
		return l;
	}

	/** cuantos de la ficha da una vez la receta (0 si no la da; en una al azar, cuantos da cuando sale ella) */
	public function recipeGives( r : CraftRule, e : Block ) : Int {
		var n = 0;
		for( o in Data.craftOutputs(r) ) if( entryOf(o.b) == e ) n += o.n;
		return n;
	}

	public function has( e : Block, c : KubCat ) : Bool {
		var p = placeOf(e);
		var natural = p.biomes.length + p.comets.length > 0, craft = recipesMaking(e).length > 0, forced = special.exists(e.index);
		return switch( c ) {
			case CPlanet: p.biomes.length > 0;
			case CComet: p.comets.length > 0;
			case CCraft: craft;
			// anomalia solo si no se encuentra de otra manera
			case CAnomaly: p.anomalies.length > 0 && !natural && !craft && !forced;
			case CSpecial: e.charge == null && (forced || (!natural && !craft && p.anomalies.length == 0));
			case CCharge: e.charge != null;
		}
	}

	/** el bioma esta en la base de datos */
	public function biomeIndexed( biome : String ) return !hiddenBiomes.exists(biome);

	/** fichas del terreno de un bioma (o tipo de cometa), en el orden de terrainRank */
	public function ofBiome( biome : String ) : Array<Block> {
		var l = [for( e in entries ) if( placeOf(e).biomes.indexOf(biome) >= 0 || placeOf(e).comets.indexOf(biome) >= 0 ) e];
		l.sort(function(a, b) {
			var d = terrainRank(a) - terrainRank(b);
			return d != 0 ? d : a.index - b.index;
		});
		return l;
	}

	/**
	 * Orden de los kubes de un planeta: tierra, roca, madera, follaje, varios, plantas, hierbas, lo que da cargas al romperlo
	 * (amarillas y luego azules), lo que da cargas en el sintetizador, y al final bauxita, pirita y rouge'rosh.
	 */
	function terrainRank( e : Block ) : Int {
		switch( e.k ) {
			case BMinAluminium: return 1000;
			case BMinIron: return 1100;
			case BHardRock: return 1200;
			default:
		}
		var d = e.getDrop();
		if( d != null && d.b.charge != null ) return 800 + Type.enumIndex(d.b.charge);
		for( r in recipesUsing(e) ) {
			var o = Data.craftOut(r);
			if( o.charge != null ) return 900 + Type.enumIndex(o.charge);
		}
		var m = e.matter == null ? e.k : e.matter.k;
		if( e.hasFlag(BFDetail) || m == BHighHerb1 ) return 700;
		return switch( m ) {
			case BSoil, BMoonSand: 100;
			case BRock, BAlienRock: 200;
			case BHardRock: e.k == BCoral1 || e.k == BCoral2 ? 500 : 200;
			case BWood: 300;
			case BGreenLeaves: 400;
			case BCactus, BMarsCactus: 600;
			default: e.type == BTModel2Side ? 600 : 500;
		}
	}

	/** anomalias que pueden salir en un planeta de ese bioma (ninguna en una cometa), sin las de los eventos que no se listan */
	public function anomaliesIn( info : SaveInfo, biome : String ) : Array<KubAnomaly> {
		if( Comets.isComet(biome) ) return [];
		return [for( a in anomalies ) if( (a.biomes == null || a.biomes.indexOf(biome) >= 0) && listed(info, a) ) a];
	}

	/**
	 * la anomalia sale en las listas: no es de un evento del calendario, o el evento dura hoy, o ya se ha identificado, o un planeta
	 * de la partida se genero por primera vez con el evento (CalendarEvents.inSave: lo que pone se queda en su mundo, tambien en enero)
	 */
	public function listed( info : SaveInfo, a : KubAnomaly ) : Bool {
		return a.event == null || CalendarEvents.isActive(a.event) || Kubindex.anomalyKnown(info, a.id) || CalendarEvents.inSave(info, a.event);
	}

	/** fichas que da una anomalia */
	public function anomalyBlocks( id : String ) : Array<Block> {
		return [for( e in entries ) if( placeOf(e).anomalies.indexOf(id) >= 0 ) e];
	}

	/** las suyas propias: las que no salen en el terreno de ningun planeta ni cometa (todas, si no tiene ninguna propia) */
	public function anomalyOwnBlocks( id : String ) : Array<Block> {
		var all = anomalyBlocks(id);
		var own = [for( e in all ) if( placeOf(e).biomes.length + placeOf(e).comets.length == 0 ) e];
		return own.length > 0 ? own : all;
	}

	/**
	 * Probabilidad (%) de que romper el bloque del mundo b de algo de su propia ficha: 0 si no suelta nunca nada suyo (vidrio,
	 * plantas de cargas, citronox viejo), BFDropChance si cae con suerte, 100 si no.
	 */
	public function dropChance( b : Block ) : Int {
		var d = b.getDrop();
		if( d == null || d.count <= 0 || entryOf(d.b) != entryOf(b) ) return 0;
		return b.getMain().getDropChance();
	}

	/** carga que hace falta para romperla (null = ninguna) */
	public function chargeFor( e : Block ) : ChargeKind {
		var m = e.matter;
		if( m == null || !m.hasProp(PRequireCharge) || m.quickBreaks == null || m.quickBreaks.length == 0 ) return null;
		return m.quickBreaks[0].c;
	}

	/** donde se encuentra, en una linea por tipo de sitio; las anomalias que aun no se han cruzado salen como "???" */
	public function placeLines( info : SaveInfo, e : Block ) : Array<String> {
		var p = placeOf(e), out = [];
		// un kube del editor de kubes (EditorKubes) no viene de la ESCorp: se dice de donde sale
		if( e.k == BKubeEditor ) out.push(KubText.get("kub.where.editor"));
		else if( has(e, CSpecial) ) out.push(KubText.get("kub.where.special"));
		if( p.biomes.length > 0 ) out.push(KubText.get("kub.where.planets") + " " + [for( b in p.biomes ) ExpData.ExpOffline.biomeName(b)].join(", "));
		if( p.anomalies.length > 0 ) out.push(KubText.get("kub.where.anomalies") + " " + anomalyNames(info, p.anomalies));
		if( p.comets.length > 0 ) out.push(KubText.get("kub.where.comets") + " " + [for( c in p.comets ) ExpData.ExpOffline.biomeName(c)].join(", "));
		return out;
	}

	/**
	 * nombres de las anomalias identificadas, y "???" si queda alguna por cruzar (sin contar las de los eventos que no se listan,
	 * salvo si no hay otra)
	 */
	function anomalyNames( info : SaveInfo, ids : Array<String> ) : String {
		var shown = [for( id in ids ) if( anomaly(id) == null || listed(info, anomaly(id)) ) id];
		if( shown.length == 0 ) shown = ids;
		var names = [for( a in shown ) if( Kubindex.anomalyKnown(info, a) ) anomalyName(a)];
		if( names.length < shown.length ) names.push(KubText.get("kub.unknown"));
		return names.join(", ");
	}

	/** sitio en pocas palabras (bajo una ficha desconocida "???" de una receta) */
	public function placeShort( info : SaveInfo, e : Block ) : String {
		var p = placeOf(e);
		if( p.biomes.length > 0 ) return ExpData.ExpOffline.biomeName(p.biomes[0]) + (p.biomes.length > 1 ? " +" + (p.biomes.length - 1) : "");
		if( p.comets.length > 0 ) return ExpData.ExpOffline.biomeName(p.comets[0]);
		if( recipesMaking(e).length > 0 ) return KubText.get("kub.short.craft");
		if( has(e, CSpecial) ) return KubText.get("kub.tag.special");
		for( a in p.anomalies ) if( Kubindex.anomalyKnown(info, a) ) return anomalyName(a);
		return KubText.get("kub.tag.anomaly") + " " + KubText.get("kub.unknown");
	}

	public function anomalyName( id : String ) : String {
		var a = anomaly(id);
		return a == null ? id : a.names[Lang.cur < a.names.length ? Lang.cur : 0];
	}
}
