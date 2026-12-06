import Common;

/**
	Chiffrage de los planetas (anadido del port, GenMain --chiffrage): lo que da cada tipo de planeta, para equilibrarlos. Se lanza
	con port/dev/chiffrage.ps1 (compila si hace falta, reparte los planetas entre varios procesos, escribe el informe fechado en
	port/dev/chiffrages/, en .json y en un .html que se abre con doble clic, hecho con el modelo port/dev/chiffrage.html). Dos pasos:
	  hl port/out/gen.hl --chiffrage [CASOS] [--parte I/N] [--salida F] [--cometas 1]
	      mide cada planeta (los casos de GenMain.parseCases; sin --biomes, todos los planetas sin las cometas, que se miden aparte
	      con --cometas 1 o --biomes BICometCinder): una linea JSON por planeta en F (o en la salida), solo los valores que no son 0.
	      --parte I/N: solo los casos I, I+N, I+2N... (de 0 a N-1), para repartirlos entre N procesos; --contar 1: solo cuantos;
	      --sin B1,B2: sin esos biomas
	  hl port/out/gen.hl --chiffrage-informe --salida INFORME.json [--meta META.json] [--base BASE.json] PARTE1 PARTE2...
	      junta las lineas de las partes en un informe: por bioma y tamano, media, minimo, maximo, deciles 1 y 9, mediana, la
	      semilla del minimo y la del maximo, la parte de planetas en los que no es 0 y cuantos son; la definicion de cada medida
	      (grupo y nombre en frances, para la pagina); lo que rinde cada bloque que da cargas; y los valores de cada planeta (sin la
	      lista de bloques ni cada anomalia). META: lo que anade el guion (fecha, commit, parametros). BASE: otro informe del que se
	      toman tal cual los biomas y tamanos que no se han medido ahora (marcados repris), para medir solo lo que se ha cambiado y
	      ver todo
	Lo que se mide de cada planeta (medir): la hexalita (cristales y cargas, en la superficie y en las grutas, los gisementos
	puestos), las cargas de cada tipo que se recuperan rompiendo (Block.getDrop hacia un bloque carga, por su BFDropChance) y las
	que se sacan en el sintetizador de un bloque que se recoge (Data.CRAFT de un solo tipo de bloque que da una carga: citronox x25,
	etherium x15), cada bloque del mundo, el agua del mar (unida a la superficie del mar), la de las grutas y lagos, las cascadas,
	la lava, el relieve (altura, columnas bajo el mar, volumen de las grutas), las anomalias (DetailsGenerator.placed) y lo que pide
	una carga para romperse. No cambia nada de la generacion: solo lee el mundo acabado.
**/
typedef ChMetrica = { id : String, grupo : String, nombre : String, ?unidad : String, ?ayuda : String, ?planeta : Bool };

typedef ChRendimiento = { brut : ChargeKind, nBrut : Float, synth : ChargeKind, nSynth : Float, via : Block };

@:access(GenMain)
class Chiffrage {

	/** version del formato del informe (port/dev/chiffrage.html la comprueba) */
	static inline var FORMATO = 1;

	/** secciones de la pagina, en orden */
	static var GRUPOS = ["Hexalite", "Charges", "Sources de charges", "Minerais et roches", "Champiteintes", "Eau et lave", "Relief et grottes",
		"Anomalies", "Coût en charges", "Blocs"];

	/** minerales y rocas que sirven (recetas, cargas para romperlos): su grupo propio; los demas bloques van a "Blocs" */
	static var MINERAIS = [BHardRock, BMinAluminium, BMinIron, BLavaRock, BBlackIce, BBlackIceLight, BAlienRock, BArtiBomb,
		BYellowCrystalDense, BBlueCrystalDense];
	/** tambien los de otras ramas que esta no conoce (por nombre) */
	static var MINERAIS_NOMBRES : Array<String> = [];

	/**
	 * fuentes de cargas que son lo mismo para el jugador, en una sola medida (src.CLAVE): la roca con etherium de los Treefonds y el
	 * meteorito de etherium (los dos sueltan 3 azules); la carga rosa suelta y el cristal rosa de Gray Haven (los dos, una rosa)
	 */
	static var SRC_UNIR = ["BHollowsRockEtherium" => "roche-etherium", "BMarsBlueRock" => "roche-etherium", "BPinkCharge" => "rose",
		"BPinkCrystal" => "rose"];
	static var SRC_NOMBRES = ["roche-etherium" => "Roche à étherium (et météorite d'étherium)", "rose" => "Charge rose et cristal rose"];
	static var SRC_AYUDA = ["roche-etherium" => "3 charges d'étherium en cassant, par bloc", "rose" => "1 charge rose en cassant, par bloc"];

	/** champiteintes: las del bioma, sin las que siembra la anomalia meadow (Prairie, DetailsGenerator.detField) */
	static var CHAMPI = [BStainPurple, BStainRed, BStainWhite, BStainOrange, BStainGreen, BStainEmpty];

	/** nombre de cada tipo de carga en las medidas */
	static function cargaId( c : ChargeKind ) : String {
		return switch( c ) { case CYellow: "jaune"; case CBlue: "bleue"; case CPink: "rose"; case CBonus: "hexa"; };
	}

	/** las medidas fijas (las de cada bloque, fuente de cargas y anomalia se anaden con lo que sale: definicion) */
	static var FIJAS : Array<ChMetrica> = [
		{ id : "hexa.charges", grupo : "Hexalite", nombre : "Charges d'hexalite", unidad : "charges", ayuda : "petit cristal 1, moyen 5, gros 25" },
		{ id : "hexa.charges.surface", grupo : "Hexalite", nombre : "… à la surface", unidad : "charges" },
		{ id : "hexa.charges.grotte", grupo : "Hexalite", nombre : "… dans les grottes", unidad : "charges", ayuda : "sous le sol (hauteur de la colonne)" },
		{ id : "hexa.cristaux", grupo : "Hexalite", nombre : "Cristaux (blocs)", unidad : "blocs" },
		{ id : "hexa.cristaux.surface", grupo : "Hexalite", nombre : "… à la surface", unidad : "blocs" },
		{ id : "hexa.cristaux.grotte", grupo : "Hexalite", nombre : "… dans les grottes", unidad : "blocs" },
		{ id : "hexa.petits", grupo : "Hexalite", nombre : "Petits cristaux", unidad : "blocs" },
		{ id : "hexa.moyens", grupo : "Hexalite", nombre : "Cristaux moyens", unidad : "blocs" },
		{ id : "hexa.gros", grupo : "Hexalite", nombre : "Gros cristaux", unidad : "blocs" },
		{ id : "hexa.herbes", grupo : "Hexalite", nombre : "Herbes d'hexalite (décor)", unidad : "blocs" },
		{ id : "hexa.gisements", grupo : "Hexalite", nombre : "Gisements posés", unidad : "gisements", ayuda : "placeBonus : cristaux isolés, paquets, gros cristaux de grotte" },
		{ id : "hexa.gisements.bonus", grupo : "Hexalite", nombre : "… cristaux isolés (surface)", unidad : "gisements" },
		{ id : "hexa.gisements.bonuspack", grupo : "Hexalite", nombre : "… paquets (surface)", unidad : "gisements" },
		{ id : "hexa.gisements.cavebonus", grupo : "Hexalite", nombre : "… gros cristaux (grotte)", unidad : "gisements" },
		{ id : "hexa.gisements.cavebonuspack", grupo : "Hexalite", nombre : "… paquets (grotte)", unidad : "gisements" },
		{ id : "charges.jaune", grupo : "Charges", nombre : "Charges jaunes (citronox)", unidad : "charges", ayuda : "en cassant + au synthétiseur" },
		{ id : "charges.jaune.brut", grupo : "Charges", nombre : "… en cassant (brut)", unidad : "charges", ayuda : "BFDrop vers une charge, × BFDropChance" },
		{ id : "charges.jaune.synth", grupo : "Charges", nombre : "… au synthétiseur", unidad : "charges", ayuda : "bloc ramassé puis recette d'un seul bloc (citronox ×25)" },
		{ id : "charges.bleue", grupo : "Charges", nombre : "Charges bleues (étherium)", unidad : "charges", ayuda : "en cassant + au synthétiseur" },
		{ id : "charges.bleue.brut", grupo : "Charges", nombre : "… en cassant (brut)", unidad : "charges" },
		{ id : "charges.bleue.synth", grupo : "Charges", nombre : "… au synthétiseur", unidad : "charges", ayuda : "étherium bleu ×15" },
		{ id : "charges.rose", grupo : "Charges", nombre : "Charges roses", unidad : "charges" },
		{ id : "charges.rose.brut", grupo : "Charges", nombre : "… en cassant (brut)", unidad : "charges" },
		{ id : "charges.rose.synth", grupo : "Charges", nombre : "… au synthétiseur", unidad : "charges" },
		{ id : "eau.mer", grupo : "Eau et lave", nombre : "Mer", unidad : "cellules", ayuda : "eau du biome reliée à la surface de la mer, jusqu'au niveau de la mer" },
		{ id : "eau.isolee", grupo : "Eau et lave", nombre : "Eau des grottes et lacs", unidad : "cellules", ayuda : "eau du biome qui ne touche pas la mer" },
		{ id : "eau.cascades", grupo : "Eau et lave", nombre : "Cascades", unidad : "cellules" },
		{ id : "eau.cascades.sources", grupo : "Eau et lave", nombre : "… sources de cascade", unidad : "blocs" },
		{ id : "lave", grupo : "Eau et lave", nombre : "Lave", unidad : "cellules" },
		{ id : "lave.sources", grupo : "Eau et lave", nombre : "… sources de lave", unidad : "blocs" },
		{ id : "lave.grotte", grupo : "Eau et lave", nombre : "… sous le sol", unidad : "cellules" },
		{ id : "liquides.autres", grupo : "Eau et lave", nombre : "Autres liquides", unidad : "cellules", ayuda : "sable mouvant, eau d'un autre biome…" },
		{ id : "colonnes", grupo : "Relief et grottes", nombre : "Colonnes", unidad : "colonnes" },
		{ id : "hauteur.moy", grupo : "Relief et grottes", nombre : "Hauteur moyenne du sol", unidad : "z" },
		{ id : "hauteur.min", grupo : "Relief et grottes", nombre : "Hauteur la plus basse", unidad : "z" },
		{ id : "hauteur.max", grupo : "Relief et grottes", nombre : "Hauteur la plus haute", unidad : "z" },
		{ id : "mer.niveau", grupo : "Relief et grottes", nombre : "Niveau de la mer", unidad : "z" },
		{ id : "mer.colonnes", grupo : "Relief et grottes", nombre : "Colonnes sous la mer", unidad : "%" },
		{ id : "grottes.volume", grupo : "Relief et grottes", nombre : "Volume des grottes", unidad : "cellules", ayuda : "air sous le sol" },
		{ id : "grottes.colonnes", grupo : "Relief et grottes", nombre : "Colonnes creusées", unidad : "%", ayuda : "avec de l'air sous le sol" },
		{ id : "temps.ms", grupo : "Relief et grottes", nombre : "Temps de génération", unidad : "ms", ayuda : "pendant le chiffrage, plusieurs processus à la fois" },
		{ id : "anomalies", grupo : "Anomalies", nombre : "Anomalies posées", unidad : "anomalies", ayuda : "DetailsGenerator.placed (sans la hexalite)" },
		{ id : "cout.jaune", grupo : "Coût en charges", nombre : "Blocs qui demandent une charge jaune", unidad : "blocs" },
		{ id : "cout.bleue", grupo : "Coût en charges", nombre : "Blocs qui demandent une charge bleue", unidad : "blocs" },
		{ id : "cout.rose", grupo : "Coût en charges", nombre : "Blocs qui demandent une charge rose", unidad : "blocs" },
		{ id : "champi", grupo : "Champiteintes", nombre : "Champiteintes (toutes)", unidad : "blocs", ayuda : "celles du biome, hors prairies" },
		{ id : "champi.prairie", grupo : "Champiteintes", nombre : "Semées par les prairies (non comptées)", unidad : "blocs", ayuda : "anomalie Prairie (meadow)" },
	];

	/** nombres de los bloques sin nombre en DataGen que salen en el informe */
	static var NOMBRES : Map<String, String> = [
		"BBonusSmall" => "Petit cristal d'hexalite", "BBonusMedium" => "Cristal d'hexalite moyen", "BBonusLarge" => "Gros cristal d'hexalite",
		"BBonusHerb1" => "Herbe d'hexalite", "BBonusHerb2" => "Herbe d'hexalite 2", "BPinkCrystal" => "Cristal rose",
	];

	static function out( s : String ) GenMain.out(s);

	// ---------------------------------------------------------------- lo que da un bloque

	static var rendCache = new Map<Int, Null<ChRendimiento>>();

	/** bloques de una receta si todos son del mismo tipo k (CSBase n: n x n), 0 si usa otra cosa */
	static function consume( r : CraftRule, k : BlockKind ) : Int {
		var n = 0;
		for( s in r.schema )
			switch( s ) {
			case CSSingle(b): if( b != k ) return 0; n += 1;
			case CSLine(b, l): if( b != k ) return 0; n += l;
			case CSBase(b, l): if( b != k ) return 0; n += l * l;
			}
		return n;
	}

	/**
	 * Cargas de un bloque del mundo: las que suelta al romperlo (getDrop hacia un bloque carga, por su BFDropChance, como
	 * GameView.breakBlock) o, si suelta un bloque que se guarda, las de una receta del sintetizador hecha solo con ese bloque
	 * (por bloque gastado). null si no da ninguna
	 */
	static function rendimiento( b : Block ) : Null<ChRendimiento> {
		if( rendCache.exists(b.index) ) return rendCache.get(b.index);
		var r : ChRendimiento = null;
		var d = b.getDrop();
		if( d != null && d.count > 0 ) {
			var p = d.count * b.getMain().getDropChance() / 100;
			if( d.b.charge != null ) r = { brut : d.b.charge, nBrut : p, synth : null, nSynth : 0., via : null };
			else
				for( c in Data.CRAFT ) {
					var o = Block.get(c.out), n = consume(c, d.b.k);
					if( o.charge == null || n == 0 ) continue;
					r = { brut : null, nBrut : 0., synth : o.charge, nSynth : p * (c.count == null ? 1 : c.count) / n, via : d.b };
					break;
				}
		}
		rendCache.set(b.index, r);
		return r;
	}

	/** carga que hace falta para romper el bloque (como KubData.chargeFor), o null */
	static function cargaParaRomper( b : Block ) : ChargeKind {
		var m = b.matter;
		if( m == null || !m.hasProp(PRequireCharge) || m.quickBreaks == null || m.quickBreaks.length == 0 ) return null;
		return m.quickBreaks[0].c;
	}

	// ---------------------------------------------------------------- medir un planeta

	/** marcas del relleno del mar: se reutiliza entre planetas (hasta 384 x 384 x 128) */
	static var visto : haxe.io.Bytes;

	static function medir( g : gen.DetailsGenerator, ms : Float ) : Map<String, Float> @:privateAccess {
		var v = new Map<String, Float>();
		inline function add( k : String, x : Float ) if( x != 0 ) v.set(k, (v.exists(k) ? v.get(k) : 0.) + x);
		var w = GenMain.worldBytes(g), size = g.size, nb = g.blocks.length, wl : Int = g.waterLevel;
		var cols = size * size;
		var all = [for( i in 0...128 ) 0], under = [for( i in 0...128 ) 0];
		var champi = [for( i in 0...128 ) i < nb && CHAMPI.indexOf(g.blocks[i].k) >= 0];
		var meadows = [for( p in g.poses ) if( p.id == "meadow" ) p];
		/** la celda esta en la caja de una prairie (caja respecto a su origen en x e y; z absoluta) */
		function inMeadow( x : Int, y : Int, z : Int ) : Bool {
			for( p in meadows ) {
				var dx = GenMain.wrap(x - p.x, size), dy = GenMain.wrap(y - p.y, size), b = p.box;
				if( dx >= b[0] && dx <= b[3] && dy >= b[1] && dy <= b[4] && z >= b[2] - 1 && z <= b[5] + 1 ) return true;
			}
			return false;
		}
		var hsum = 0., hmin = Const.ZSIZE, hmax = -1, seaCols = 0, caveCols = 0;
		for( y in 0...size )
			for( x in 0...size ) {
				var h : Int = g.height(x, y), col = (x + y * size) << Const.ZBITS;
				hsum += h;
				if( h < hmin ) hmin = h;
				if( h > hmax ) hmax = h;
				if( h <= wl ) seaCols++;
				var hole = false;
				// z = 0: bedrock
				for( z in 1...Const.ZSIZE ) {
					var id = w.get(col | z) & 127;
					all[id]++;
					if( champi[id] ) {
						if( inMeadow(x, y, z) ) add("champi.prairie", 1);
						else {
							add("champi", 1);
							add("champi." + Type.enumConstructor(g.blocks[id].k), 1);
						}
					}
					if( z < h ) {
						under[id]++;
						if( id == 0 ) hole = true;
					}
				}
				if( hole ) caveCols++;
			}
		add("colonnes", cols);
		add("hauteur.moy", hsum / cols);
		add("hauteur.min", hmin);
		add("hauteur.max", hmax);
		add("mer.niveau", wl);
		add("mer.colonnes", seaCols * 100. / cols);
		add("grottes.volume", under[0]);
		add("grottes.colonnes", caveCols * 100. / cols);
		add("temps.ms", Math.round(ms));
		// el mar: el agua del bioma (numero local 2) unida a la superficie del mar (las columnas cuyo suelo esta en o bajo el nivel)
		var water = 2, sea = 0;
		if( wl > 0 && wl < Const.ZSIZE - 1 && water < nb && g.blocks[water].hasProp(PLiquid) ) {
			var total = cols << Const.ZBITS;
			if( visto == null || visto.length < total ) visto = haxe.io.Bytes.alloc(total);
			visto.fill(0, total, 0);
			var stack = new Array<Int>();
			inline function push( a : Int ) {
				if( visto.get(a) == 0 && (w.get(a) & 127) == water ) {
					visto.set(a, 1);
					stack.push(a);
				}
			}
			for( y in 0...size )
				for( x in 0...size )
					if( g.height(x, y) <= wl ) push(((x + y * size) << Const.ZBITS) | wl);
			while( stack.length > 0 ) {
				var a = stack.pop();
				sea++;
				var z = a & (Const.ZSIZE - 1), c = a >> Const.ZBITS;
				var x = c % size, y = Std.int(c / size);
				if( z > 1 ) push(a - 1);
				if( z < wl ) push(a + 1);
				push((((x == 0 ? size - 1 : x - 1) + y * size) << Const.ZBITS) | z);
				push((((x == size - 1 ? 0 : x + 1) + y * size) << Const.ZBITS) | z);
				push(((x + (y == 0 ? size - 1 : y - 1) * size) << Const.ZBITS) | z);
				push(((x + (y == size - 1 ? 0 : y + 1) * size) << Const.ZBITS) | z);
			}
		}
		if( water < nb && g.blocks[water].hasProp(PLiquid) ) {
			add("eau.mer", sea);
			add("eau.isolee", all[water] - sea);
		}
		// cada bloque del mundo
		for( id in 1...nb ) {
			var n = all[id];
			if( n == 0 ) continue;
			var b = g.blocks[id], k = Type.enumConstructor(b.k), cave = under[id], surf = n - cave;
			add("b." + k, n);
			switch( b.k ) {
			case BBonusSmall: add("hexa.petits", n);
			case BBonusMedium: add("hexa.moyens", n);
			case BBonusLarge: add("hexa.gros", n);
			case BBonusHerb1, BBonusHerb2: add("hexa.herbes", n);
			default:
			}
			var r = rendimiento(b);
			if( r != null ) {
				if( r.brut == CBonus ) {
					add("hexa.cristaux", n);
					add("hexa.cristaux.surface", surf);
					add("hexa.cristaux.grotte", cave);
					add("hexa.charges", n * r.nBrut);
					add("hexa.charges.surface", surf * r.nBrut);
					add("hexa.charges.grotte", cave * r.nBrut);
				} else {
					if( r.brut != null ) {
						add("charges." + cargaId(r.brut), n * r.nBrut);
						add("charges." + cargaId(r.brut) + ".brut", n * r.nBrut);
					}
					if( r.synth != null ) {
						add("charges." + cargaId(r.synth), n * r.nSynth);
						add("charges." + cargaId(r.synth) + ".synth", n * r.nSynth);
					}
					add("src." + (SRC_UNIR.exists(k) ? SRC_UNIR.get(k) : k), n * (r.nBrut + r.nSynth));
				}
			}
			if( id == water ) continue;
			if( b.hasProp(PLava) ) {
				add("lave", n);
				add("lave.grotte", cave);
				if( b.k == BLava ) add("lave.sources", n);
			} else if( b.hasProp(PLiquid) && b.propagate != null ) {
				add("eau.cascades", n);
				if( b.k == BCascadeSource ) add("eau.cascades.sources", n);
			} else if( b.hasProp(PLiquid) ) add("liquides.autres", n);
			var c = cargaParaRomper(b);
			if( c != null ) add("cout." + cargaId(c), n);
		}
		for( p in g.placed ) {
			add("anomalies", 1);
			add("a." + p.n, 1);
		}
		for( p in g.poses )
			if( p.stage == "Bonus" ) {
				add("hexa.gisements", 1);
				add("hexa.gisements." + p.id, 1);
			}
		return v;
	}

	static function r2( x : Float ) : Float return Math.round(x * 100) / 100;

	/**
	 * como r2, pero lo que no llega a 1 con 4 cifras significativas: una anomalia en 2 planetas de 500 es 0,004 por planeta, que con
	 * dos decimales se quedaba en 0 (como si no hubiera ninguna)
	 */
	static function rs( x : Float ) : Float {
		var a = Math.abs(x);
		if( a == 0 || a >= 1 ) return r2(x);
		var p = Math.pow(10, 3 - Math.floor(Math.log(a) / Math.log(10)));
		return Math.round(x * p) / p;
	}

	/** --chiffrage: una linea JSON por planeta (s semilla, b bioma, t tamano, v valores; error si no se ha podido generar) */
	public static function medirCasos( args : Array<String> ) {
		var parte = 0, partes = 1, salida : String = null, cometas = false, biomas = false, contar = false, sin : Array<String> = [];
		var cases = GenMain.parseCases(args, "1-100", "1,2,3", function(a, v) {
			switch( a ) {
			case "--parte":
				var f = v.split("/");
				parte = Std.parseInt(f[0]);
				partes = Std.parseInt(f[1]);
			case "--salida": salida = v;
			case "--cometas": cometas = v == "1";
			case "--contar": contar = v == "1";
			case "--sin": sin = v.split(",");
			default: return false;
			}
			return true;
		});
		biomas = args.indexOf("--biomes") >= 0;
		// sin --biomes: los planetas; las cometas aparte (--cometas 1)
		if( !biomas ) cases = [for( c in cases ) if( !GenMain.isComet(c.biome) || cometas ) c];
		// --sin B1,B2: biomas que no se miden (los nombres no se comprueban: uno que ya no existe no molesta)
		cases = [for( c in cases ) if( sin.indexOf(c.biome) < 0 ) c];
		// --contar 1: solo cuantos planetas (el guion lo usa para el progreso)
		if( contar ) {
			out("" + cases.length);
			return;
		}
		var f = salida == null ? null : sys.io.File.write(salida, false);
		var i = 0;
		for( c in cases ) {
			if( i++ % partes != parte ) continue;
			var line : Dynamic;
			try {
				var t0 = haxe.Timer.stamp();
				var g = GenMain.generate(c);
				var v = medir(g, (haxe.Timer.stamp() - t0) * 1000);
				var o = {};
				for( k in v.keys() ) Reflect.setField(o, k, r2(v.get(k)));
				line = { s : c.seed, b : c.biome, t : c.size, v : o };
			} catch( e : Dynamic ) line = { s : c.seed, b : c.biome, t : c.size, error : Std.string(e) };
			var s = haxe.Json.stringify(line);
			if( f == null ) out(s) else {
				f.writeString(s + "\n");
				f.flush();
			}
		}
		if( f != null ) f.close();
	}

	// ---------------------------------------------------------------- el informe

	/** nombre en frances de un bloque (BlockNames, o NOMBRES, o el de BlockKind) */
	static function nombreBloque( k : String ) : String {
		if( NOMBRES.exists(k) ) return NOMBRES.get(k);
		var b = try Block.get(Type.createEnum(BlockKind, k)) catch( e : Dynamic ) null;
		if( b == null ) return k;
		var n = BlockNames.table(2)[b.index];
		return n == null || n.name == null || n.name == "-" ? k : n.name;
	}

	static var anomalias : Map<String, String>;

	/** nombre en frances de una anomalia (Base de datos ESCorp, kubindex.json; se lee desde la raiz del repositorio) */
	static function nombreAnomalia( id : String ) : String {
		if( anomalias == null ) {
			anomalias = new Map();
			try {
				var o : Dynamic = haxe.Json.parse(sys.io.File.getContent("src/G55/fla/client/gfx/kubindex.json"));
				for( a in (o.anomalies : Array<Dynamic>) ) anomalias.set(Std.string(a.id), Std.string(a.names[2]));
			} catch( e : Dynamic ) {}
		}
		return anomalias.exists(id) ? anomalias.get(id) : id == "pinkcrater" ? "Cratère du cristal rose" : id;
	}

	/** la definicion de una medida (fijas, o de un bloque, fuente de cargas o anomalia) */
	static function definicion( id : String ) : ChMetrica {
		for( m in FIJAS ) if( m.id == id ) return m;
		var p = id.indexOf("."), pre = id.substr(0, p), k = id.substr(p + 1);
		switch( pre ) {
		case "b":
			var kind = try Type.createEnum(BlockKind, k) catch( e : Dynamic ) null;
			return { id : id, grupo : MINERAIS.indexOf(kind) >= 0 || MINERAIS_NOMBRES.indexOf(k) >= 0 ? "Minerais et roches" : "Blocs", nombre : nombreBloque(k), unidad : "blocs", ayuda : k };
		case "src":
			if( SRC_NOMBRES.exists(k) ) return { id : id, grupo : "Sources de charges", nombre : SRC_NOMBRES.get(k), unidad : "charges", ayuda : SRC_AYUDA.get(k) };
			var kind = try Type.createEnum(BlockKind, k) catch( e : Dynamic ) null;
			if( kind == null ) return { id : id, grupo : "Sources de charges", nombre : nombreBloque(k), unidad : "charges", ayuda : k };
			var b = Block.get(kind), r = rendimiento(b);
			var c = r.brut != null ? r.brut : r.synth;
			var how = r.brut != null ? r2(r.nBrut) + " en cassant" : r2(r.nSynth) + " au synthétiseur";
			return { id : id, grupo : "Sources de charges", nombre : nombreBloque(k), unidad : "charges " + cargaId(c), ayuda : k + " : " + how + " par bloc" };
		case "a":
			return { id : id, grupo : "Anomalies", nombre : nombreAnomalia(k), unidad : "anomalies", ayuda : k };
		case "champi":
			return { id : id, grupo : "Champiteintes", nombre : nombreBloque(k), unidad : "blocs", ayuda : "hors prairies" };
		default:
			return { id : id, grupo : "Blocs", nombre : id };
		}
	}

	/** valor de un percentil (0..1) de una lista ordenada */
	static function percentil( s : Array<Float>, p : Float ) : Float {
		if( s.length == 0 ) return 0;
		var i = p * (s.length - 1), a = Math.floor(i), b = Math.ceil(i);
		return s[a] + (s[b] - s[a]) * (i - a);
	}

	/** --chiffrage-informe --salida F [--meta M] [--base B] PARTES... */
	public static function informe( args : Array<String> ) {
		var salida : String = null, meta : Dynamic = {}, partes = [], base : Dynamic = null;
		var i = 1;
		while( i < args.length ) {
			var a = args[i++];
			switch( a ) {
			case "--salida": salida = args[i++];
			case "--meta": meta = haxe.Json.parse(GenMain.readText(args[i++]));
			case "--base": base = haxe.Json.parse(GenMain.readText(args[i++]));
			default: partes.push(a);
			}
		}
		if( salida == null ) throw "falta --salida";
		// las lineas de cada planeta, por caso (bioma y tamano)
		var casos = new Map<String, Array<{ s : Int, v : Dynamic }>>(), orden = [], errores = [], ids = new Map<String, Bool>();
		for( p in partes )
			for( l in GenMain.readText(p).split("\n") ) {
				l = StringTools.trim(l);
				if( l == "" ) continue;
				var o : Dynamic = haxe.Json.parse(l);
				if( o.error != null ) {
					errores.push(o.s + " " + o.b + " " + o.t + ": " + o.error);
					continue;
				}
				var key = o.b + " " + o.t;
				if( !casos.exists(key) ) {
					casos.set(key, []);
					orden.push(key);
				}
				casos.get(key).push({ s : o.s, v : o.v });
				for( k in Reflect.fields(o.v) ) ids.set(k, true);
			}
		// biomas en el orden de BiomeKind, tamanos de menor a mayor
		// un bioma que esta compilacion no conoce (medido con otra rama), al final
		var biomeIndex = function(k : String) {
			var b = try Type.createEnum(BiomeKind, k.split(" ")[0]) catch( e : Dynamic ) null;
			return (b == null ? 99 : Type.enumIndex(b)) * 10 + Std.parseInt(k.split(" ")[1]);
		};
		orden.sort(function(a, b) return biomeIndex(a) - biomeIndex(b));
		// las medidas: las fijas (siempre) y las que salen, por grupo y dentro de el por nombre (las fijas en su orden)
		var defs = [for( m in FIJAS ) m];
		var extra = [for( k in ids.keys() ) if( !Lambda.exists(FIJAS, function(m) return m.id == k) ) definicion(k)];
		extra.sort(function(a, b) return GRUPOS.indexOf(a.grupo) != GRUPOS.indexOf(b.grupo) ? GRUPOS.indexOf(a.grupo) - GRUPOS.indexOf(b.grupo)
			: Reflect.compare(a.nombre.toLowerCase(), b.nombre.toLowerCase()));
		defs = defs.concat(extra);
		// por planeta: todo menos la lista de bloques, cada anomalia y cada tipo de gisement (su total si)
		for( m in defs ) if( m.grupo != "Blocs" && m.id.indexOf("a.") != 0 && m.id.indexOf("hexa.gisements.") != 0 ) m.planeta = true;
		var planetCols = [for( m in defs ) if( m.planeta ) m.id];
		var grupos : Array<Dynamic> = [], filas = [], biomas = {}, planetas = 0;
		for( key in orden ) {
			var f = key.split(" "), list = casos.get(key);
			list.sort(function(a, b) return a.s - b.s);
			planetas += list.length;
			var stats = {};
			for( m in defs ) {
				var vals : Array<Float> = [for( p in list ) { var x : Null<Float> = Reflect.field(p.v, m.id); x == null ? 0. : (x : Float); }];
				var sorted = vals.copy();
				sorted.sort(Reflect.compare);
				var sum = 0., pres = 0, iMin = 0, iMax = 0;
				for( j in 0...vals.length ) {
					sum += vals[j];
					if( vals[j] != 0 ) pres++;
					if( vals[j] < vals[iMin] ) iMin = j;
					if( vals[j] > vals[iMax] ) iMax = j;
				}
				if( pres == 0 ) continue;
				// el ultimo: en cuantos planetas no es 0 (exacto)
				Reflect.setField(stats, m.id, [rs(sum / vals.length), sorted[0], sorted[sorted.length - 1], rs(percentil(sorted, 0.1)),
					rs(percentil(sorted, 0.5)), rs(percentil(sorted, 0.9)), list[iMin].s, list[iMax].s, rs(pres / vals.length), pres]);
			}
			grupos.push({ bioma : f[0], tamano : Std.parseInt(f[1]), planetas : list.length, stats : stats });
			for( p in list ) {
				var fila : Array<Dynamic> = [p.s, f[0], Std.parseInt(f[1])];
				for( c in planetCols ) {
					var x : Null<Float> = Reflect.field(p.v, c);
					fila.push(x == null ? 0. : x);
				}
				filas.push(fila);
			}
			if( !Reflect.hasField(biomas, f[0]) ) {
				var n = @:privateAccess Lang.T.get("biome." + f[0]);
				var bk = try Type.createEnum(BiomeKind, f[0]) catch( e : Dynamic ) null;
				Reflect.setField(biomas, f[0], { nombre : n == null ? f[0] : n[2], agua : bk == null ? "?" : nombreBloque(Type.enumConstructor(Data.getBiome(bk).water)) });
			}
		}
		// --base: los casos (bioma y tamano) que no se han medido ahora, tal cual del otro informe, con sus planetas y sus medidas
		var repris = 0, baseInfo : Dynamic = null;
		if( base != null ) {
			var have = new Map<String, Bool>(), known = new Map<String, Bool>();
			// claves "bioma tamano" de objetos dinamicos: con Std.string (en HashLink, Dynamic + " " + Int no da un String)
			inline function key( b : Dynamic, t : Dynamic ) return Std.string(b) + " " + Std.string(t);
			for( g in grupos ) have.set(key(g.bioma, g.tamano), true);
			for( m in defs ) known.set(m.id, true);
			for( m in (base.metricas : Array<Dynamic>) )
				if( !known.exists(m.id) ) {
					known.set(m.id, true);
					defs.push(m);
				}
			var bcols : Array<String> = base.porPlaneta == null ? [] : base.porPlaneta.columnas, bi = new Map<String, Int>();
			for( j in 0...bcols.length ) bi.set(bcols[j], j);
			for( c in (base.casos : Array<Dynamic>) ) {
				if( have.exists(key(c.bioma, c.tamano)) ) continue;
				c.repris = true;
				grupos.push(c);
				repris += c.planetas;
				if( !Reflect.hasField(biomas, c.bioma) && Reflect.hasField(base.biomas, c.bioma) ) Reflect.setField(biomas, c.bioma, Reflect.field(base.biomas, c.bioma));
			}
			if( base.porPlaneta != null )
				for( f in (base.porPlaneta.filas : Array<Array<Dynamic>>) ) {
					if( have.exists(key(f[1], f[2])) ) continue;
					var fila : Array<Dynamic> = [f[0], f[1], f[2]];
					for( c in planetCols ) fila.push(bi.exists(c) ? f[bi.get(c)] : 0.);
					filas.push(fila);
				}
			grupos.sort(function(a, b) return biomeIndex(key(a.bioma, a.tamano)) - biomeIndex(key(b.bioma, b.tamano)));
			var bm : Dynamic = base.meta == null ? {} : base.meta;
			baseInfo = { fichero : bm.fichero, fecha : bm.fecha, commit : bm.commit, etiqueta : bm.etiqueta, semillas : bm.semillas, tamanos : bm.tamanos };
			if( bm.semillas != meta.semillas || bm.tamanos != meta.tamanos )
				out("AVISO: el informe base no tiene las mismas semillas o tamanos (" + bm.semillas + " / " + bm.tamanos + ")");
		}
		// lo que rinde cada bloque que da cargas (todos los de Block.all, no solo los que salen)
		var rend = [];
		for( b in Block.all ) {
			var r = rendimiento(b);
			if( r == null ) continue;
			rend.push({ bloque : Type.enumConstructor(b.k), nombre : nombreBloque(Type.enumConstructor(b.k)),
				carga : cargaId(r.brut != null ? r.brut : r.synth), brut : r2(r.nBrut), synth : r2(r.nSynth),
				via : r.via == null ? null : nombreBloque(Type.enumConstructor(r.via.k)), chance : b.getMain().getDropChance() });
		}
		var o = { formato : FORMATO, meta : meta, version : gen.Generator.VERSION, planetas : planetas, planetasReprises : repris, base : baseInfo, errores : errores,
			grupos : GRUPOS, metricas : defs, biomas : biomas, casos : grupos, rendimientos : rend,
			porPlaneta : { columnas : ["semilla", "bioma", "tamano"].concat(planetCols), filas : filas } };
		sys.io.File.saveContent(salida, haxe.Json.stringify(o));
		// resumen en la consola: la media por planeta de lo principal
		var cols = [["hexa.charges", "hexalita"], ["charges.jaune", "amarillas"], ["charges.bleue", "azules"], ["charges.rose", "rosas"],
			["b.BHardRock", "rouge'rosh"], ["b.BMinAluminium", "bauxita"], ["b.BMinIron", "pirita"], ["eau.mer", "mar"],
			["eau.isolee", "agua aparte"], ["lave", "lava"], ["grottes.volume", "grutas"], ["anomalies", "anomalias"]];
		out(GenMain.pad("bioma", 14) + " tam" + [for( c in cols ) GenMain.lpad(c[1], 11)].join(""));
		for( c in grupos ) {
			var st : Dynamic = c.stats;
			out(GenMain.pad(c.bioma, 14) + GenMain.lpad("" + c.tamano, 4) + [for( k in cols ) {
				var a : Array<Float> = Reflect.field(st, k[0]);
				GenMain.lpad(a == null ? "0" : "" + Math.round(a[0]), 11);
			}].join("") + (c.repris == true ? "  (repris)" : ""));
		}
		out("CHIFFRAGE " + planetas + " planetas en " + orden.length + " casos" + (repris > 0 ? " (y " + repris + " tomados del informe base)" : "") + (errores.length > 0 ? ", " + errores.length + " errores" : "") + " -> " + salida);
		Sys.exit(errores.length == 0 ? 0 : 1);
	}
}
