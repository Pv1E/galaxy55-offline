package gen;
import Common;
import Block;
import gen.Structures;

/**
 * Anadido del port: una estructura o un bonus (cristales de hexalita) puesto (DetailsGenerator.poses). n: su tipo de anomalia
 * (kubindex.json; null en los relieves y los bonus); x, y, z: su origen; box: lo que ha cambiado, respecto al origen (x0, y0,
 * z0, x1, y1, z1, incluidos; en x e y con realDist: sigue bien en el borde del mapa); samples: algunas celdas puestas
 * (direccion, valor); covered: otra estructura puesta despues la ha tapado entera (no sale en placed)
 */
typedef Pose = { id : String, n : String, stage : String, x : Int, y : Int, z : Int, box : Array<Int>, samples : Array<Int>, ?covered : Bool };

/** una anomalia del planeta (World.anomalies, Base de datos ESCorp) */
typedef PlacedAnomaly = { x : Int, y : Int, z : Int, n : String, id : String, box : Array<Int> };

class DetailsGenerator extends BiomeGenerator {

	static inline var HEIGHT = Generator.HEIGHT;
	static inline var EMPTY = Generator.EMPTY;
	static inline var ROCK = Generator.ROCK;
	static inline var SOIL = Generator.SOIL;
	static inline var WATER = Generator.WATER;
	static inline var BEDROCK = Generator.BEDROCK;
	static inline var CAVE = Generator.CAVE;

	/**
	 * Anadido del port: anomalias de este planeta (las estructuras con tipo que siguen a la vista), para la Base de datos ESCorp.
	 * Se rellena al acabar las estructuras (etapa del aire)
	 */
	public var placed : Array<PlacedAnomaly> = [];
	/** todo lo puesto, tambien los relieves y los bonus (cristales de hexalita; GenMain --locality, --census) */
	public var poses : Array<Pose> = [];
	/** sin estructuras ni cristales de hexalita (las cometas: CometGenerator) */
	var structuresOn = true;

	/**
	 * estructuras y cristales de hexalita (bonus): solo en los planetas de verdad (Structures.PLANET_BIOMES: nunca el hangar ni
	 * el bioma de prueba)
	 */
	inline function hasStructures() return structuresOn && Structures.isPlanet(biomeName);
	/** GenMain --allstructures: en cada region solo esta estructura, siempre (sin tirar su p) */
	public var forceStructure : String = null;
	/** origen de la estructura que se acaba de poner, si no es donde se probo (la Invisible: su centro, sobre el suelo) */
	var poseOrigin : Array<Int>;
	/** la estructura que se acaba de poner ha salido con lava en vez de agua (las cascadas): su tipo es su lavaGroup */
	var poseLava : Bool;

	/** ultimo intento de una estructura de evento en un planeta sin ninguna (placeEvents): menos exigente con el sitio */
	var poseLoose = false;

	/** lado de una region (128; una cometa de 96 es una sola region) */
	inline function regionSize() return size < 128 ? size : 128;

	// ---------------------------------------------------------------- etapas

	override function stageRelief() {
		placeStage(Relief);
	}

	/**
	 * Las grutas: las celdas guardadas por saveCaveMask (donde los biomas llamaban a addCaveDetails) que siguen vacias vuelven a
	 * ser CAVE, se ponen sus estructuras y sus cristales de hexalita, y lo que queda de CAVE se vacia
	 */
	override function stageCave() {
		if( caveMask == null ) return;
		bonusCaves = true;
		var total = size * size * HEIGHT;
		gcFree(true);
		for( addr in 0...total )
			if( caveMask.get(addr >> 3) & (1 << (addr & 7)) != 0 && fget(addr) == EMPTY )
				fset(addr, CAVE);
		gcFree(false);
		if( hasStructures() ) {
			placeStage(Cave);
			caveBonus();
		}
		gcFree(true);
		var addr = findCell(0, total, CAVE);
		while( addr < total ) {
			fset(addr, EMPTY);
			addr = findCell(addr + 1, total, CAVE);
		}
		gcFree(false);
		caveMask = null;
	}

	override function stageSurface() {
		placeStage(Surface);
	}

	/**
	 * la Invisible, las estructuras de los eventos del calendario (placeEvents) y despues la lista de anomalias: sin las que ha
	 * tapado otra estructura (fosa, gran crater...)
	 */
	override function stageAir() {
		placeStage(Air);
		placeEvents();
		for( p in poses )
			if( p.samples != null && p.samples.length > 0 ) {
				var seen = false, i = 0;
				while( i < p.samples.length && !seen ) {
					if( fget(p.samples[i]) == p.samples[i + 1] ) seen = true;
					i += 2;
				}
				if( !seen ) p.covered = true;
			}
		placed = [for( p in poses ) if( p.n != null && p.covered != true ) { x : p.x, y : p.y, z : p.z, n : p.n, id : p.id, box : p.box }];
	}

	/**
	 * Gray Haven: la vegetacion al final, despues de todas las anomalias (fuera de las cajas de las de la superficie y 3 columnas
	 * alrededor) y de la lava y el agua: antes se ponia primero, las anomalias salian cortadas por los arboles y la lava rodeaba las
	 * plantas
	 */
	override function stageDecor() {
		if( biomeName != "BIGrayHaven" && biomeName != "BIHollows" ) return;
		// Gray Haven : fuera de las cajas de las anomalias de la superficie ; los Treefonds (todo en las grutas) : de las grutas
		var stage = biomeName == "BIHollows" ? "Cave" : "Surface";
		var mask = haxe.io.Bytes.alloc(size * size);
		for( p in poses ) {
			if( p.stage != stage || p.box == null ) continue;
			var b = p.box;
			for( dy in b[1] - 3...b[4] + 4 )
				for( dx in b[0] - 3...b[3] + 4 )
					mask.set(real(p.x + dx) + real(p.y + dy) * size, 1);
		}
		if( biomeName == "BIHollows" ) hoDecor(mask) else ghDecor(mask);
	}

	/**
	 * Las estructuras de una etapa: en cada region, la primera (de la mas rara a la mas comun: Structures.active) que sale con su
	 * azar de la region (stream(id + "/pick", rx, ry): 1 de p * 4), y se pone con el suyo (pose)
	 */
	function placeStage( stage : StructureStage ) {
		if( !hasStructures() ) return;
		var list = Structures.active(biomeName, stage, version, forceStructure);
		if( list.length == 0 ) return;
		var rs = regionSize(), n = Std.int(size / rs);
		for( ry in 0...n )
			for( rx in 0...n ) {
				var found = null;
				for( e in list )
					if( forceStructure != null || stream(e.id + "/pick", rx, ry).random(e.p * 4) == 0 ) {
						found = e;
						break;
					}
				if( found != null ) pose(found, rx, ry, rs);
			}
	}

	/**
	 * Anadido del port: las estructuras de los eventos del calendario de este planeta (events, Structures.forEvents), despues de
	 * todas las demas (y de los cristales de hexalita) y sin competir con ellas: con o sin el evento, el resto del planeta es el
	 * mismo. Cada una sale en ~1 planeta de cada p (stream(id + "/planet")) y una sola vez: en la primera region en la que cabe,
	 * probando region por region desde una al azar (stream(id + "/one")) con su azar (pose), y si no cabe en ninguna, otra vez
	 * con poseLoose (el Sapin de Noel puede entonces meter sus ramas en las hojas de otros arboles: el bosque acido es casi todo
	 * copas y pantano). Con forceStructure (GenMain --allstructures): solo esa, si es de un evento, en cada region
	 */
	function placeEvents() {
		if( !hasStructures() ) return;
		var forced = forceStructure != null;
		var list = forced ? [] : Structures.forEvents(biomeName, version, events);
		if( forced ) {
			var f = Structures.get(forceStructure);
			if( f != null && f.event != null && Structures.fits(f, biomeName, version) ) list = [f];
		}
		var rs = regionSize(), n = Std.int(size / rs);
		for( e in list ) {
			if( !forced && stream(e.id + "/planet").random(e.p) != 0 ) continue;
			var before = poses.length, r = stream(e.id + "/one").random(n * n);
			for( loose in [false, true] ) {
				poseLoose = loose;
				for( i in 0...n * n ) {
					var k = (r + i) % (n * n);
					pose(e, k % n, Std.int(k / n), rs);
					if( !forced && poses.length > before ) break;
				}
				if( poses.length > before ) break;
			}
			poseLoose = false;
		}
	}

	/**
	 * Pone una estructura en la region rx, ry: hasta 1000 sitios de la region, con su azar (stream(id + "/place", rx, ry): sitio y
	 * forma) y su semilla de perlin. Cuenta si ha cambiado al menos una celda o una altura; queda en poses con su caja
	 */
	function pose( e : StructureDef, rx : Int, ry : Int, rs : Int ) {
		var keep = rnd, keepSeed = perlin.seed;
		rnd = stream(e.id + "/place", rx, ry);
		perlin.seed = stream(e.id + "/perlin", rx, ry).random(0x1FFFFFFF);
		var ntry = 1000;
		while( ntry-- > 0 ) {
			var x = rx * rs + rnd.random(rs), y = ry * rs + rnd.random(rs), z = 0;
			switch( e.stage ) {
			case Cave:
				z = rnd.random(height(x, y));
				if( get(x, y, z) != CAVE ) continue;
				while( get(x, y, z - 1) == CAVE )
					z--;
			case Surface:
				z = height(x, y);
			case Relief, Air:
			}
			poseOrigin = null;
			poseLava = false;
			beginTrack(x, y);
			var ok = e.f(this, x, y, z);
			endTrack();
			if( !ok || trackChanged == 0 ) continue;
			addPose(e.id, poseLava && e.lavaGroup != null ? e.lavaGroup : e.group, Std.string(e.stage), x, y, z);
			break;
		}
		rnd = keep;
		perlin.seed = keepSeed;
	}

	/** lo que se acaba de poner (beginTrack ... endTrack) en poses, con su caja respecto a su origen (poseOrigin o x, y, z) */
	function addPose( id : String, n : String, stage : String, x : Int, y : Int, z : Int ) {
		var box = trackBox;
		if( poseOrigin != null ) {
			var dx = realDist(trackX - real(poseOrigin[0])), dy = realDist(trackY - real(poseOrigin[1]));
			box = [box[0] + dx, box[1] + dy, box[2], box[3] + dx, box[4] + dy, box[5]];
			x = real(poseOrigin[0]);
			y = real(poseOrigin[1]);
			z = poseOrigin[2];
		}
		poses.push({ id : id, n : n, stage : stage, x : x, y : y, z : z, box : box, samples : stage == "Relief" ? null : trackSamples });
	}

	// ---------------------------------------------------------------- bonus
	// bonus = los cristales de hexalita (BBonusSmall, BBonusMedium, BBonusLarge) y sus hierbas. Los pasos, los azares (stream)
	// y las anomalias (kubindex.json) siguen llamandose bonus: cambiar esos nombres cambiaria los planetas y las partidas

	private function bonusHerb(x,y,z, ?empty=EMPTY) {
		var herb1 = alloc(BBonusHerb1);
		var herb2 = alloc(BBonusHerb2);
		elipse(4,4,3, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( rnd.random(100)<40 && get(x,y,z)==empty && isSolidAt(x,y,z-1) )
				set(x,y,z, rnd.random(100)<50 ? herb1 : herb2);
		});
	}

	/**
	 * Un bonus (un cristal de hexalita o un paquete de cristales) con su propio azar (stream(name, i)): su region (de todas las
	 * del planeta), hasta 500 sitios en ella y lo que pone. place(x, y) dice si el sitio vale y lo pone. Queda en poses
	 */
	function placeBonus( name : String, i : Int, cave : Bool, place : Int -> Int -> Int -> Bool ) {
		var keep = rnd;
		rnd = stream(name, i);
		var rs = regionSize(), n = Std.int(size / rs);
		var r = rnd.random(n * n);
		var rx = r % n, ry = Std.int(r / n);
		var tries = 500;
		while( tries-- > 0 ) {
			var x = rx * rs + rnd.random(rs), y = ry * rs + rnd.random(rs);
			var z = cave ? rnd.random(height(x, y) - 2) : height(x, y);
			beginTrack(x, y);
			var ok = place(x, y, z);
			endTrack();
			if( !ok ) continue;
			if( trackChanged > 0 ) {
				poseOrigin = null;
				addPose(name, null, "Bonus", x, y, z);
			}
			break;
		}
		rnd = keep;
	}

	/**
	 * Version 4: cristales de hexalita buscados por 10 000 columnas en un planeta pequeno, normal y grande (128, 256 y 384); en uno
	 * con grutas (bonusCaves), BONUS_CAVE_EXTRA mas
	 */
	static var BONUS_DENSITY = [55., 22., 12.];
	static inline var BONUS_CAVE_EXTRA = 1.1;

	/**
	 * Cristales que pone de media la receta del original (version 1) en un planeta pequeno, normal y grande de cada bioma: casi
	 * los mismos en cualquier tamano, asi que en los grandes salian mucho menos seguidos. Sin grutas solo salen los de la
	 * superficie; en Marte las grutas son tan pocas que en uno pequeno no sale ninguno en ellas, y en los otros cambian mucho de un
	 * planeta a otro. Medidos contando los de la etapa de las grutas y los de la de los bonus, de 12 a 40 planetas por caso y sin
	 * lo que cambia el numero de paquetes que sale (los de las estructuras no llegan a 1), y corregidos con 50 a 100 planetas de la
	 * version 4 (Gray Haven, Marte); fuera de Marte, uno para los tres tamanos. Lo que sale despues: GenMain --bonus
	 */
	static var BONUS_RECIPE : haxe.ds.Map<String, Array<Float>> = [
		"BIAutumn" => [110., 110., 110.],
		"BIWinterPeaks" => [110., 110., 110.],
		"BIGrayHaven" => [112., 112., 112.],
		"BIHollows" => [85., 85., 85.],
		"BIMars" => [46., 62., 81.],
		"BIMoon" => [43., 43., 43.],
		"BIAcidForest" => [43., 43., 43.],
		"BIDeadCity" => [48., 48., 48.],
	];
	/** la receta de un bioma que no esta en BONUS_RECIPE, con grutas y sin ellas */
	static inline var BONUS_RECIPE_CAVES = 110.;
	static inline var BONUS_RECIPE_SURFACE = 44.;

	/** el planeta tiene grutas (stageCave con las celdas de saveCaveMask): sus cristales llevan BONUS_CAVE_EXTRA */
	var bonusCaves = false;

	/**
	 * cuantas veces la receta del original: 1 antes de la version 4; desde la 4, los cristales que tocan por la densidad de su
	 * tamano (BONUS_DENSITY, BONUS_CAVE_EXTRA) entre los que pone la receta en su bioma (BONUS_RECIPE)
	 */
	function bonusScale() : Float {
		if( version < 4 ) return 1.;
		var i = Std.int(size / 128) - 1;
		if( i < 0 ) i = 0;
		if( i >= BONUS_DENSITY.length ) i = BONUS_DENSITY.length - 1;
		var recipe = BONUS_RECIPE.get(biomeName);
		var base = recipe != null ? recipe[i] : bonusCaves ? BONUS_RECIPE_CAVES : BONUS_RECIPE_SURFACE;
		return BONUS_DENSITY[i] * (bonusCaves ? BONUS_CAVE_EXTRA : 1.) * size * size / (10000 * base);
	}

	/**
	 * n cristales o paquetes de la receta del original por bonusScale, redondeado al azar con el suyo (stream(name + "/scale")):
	 * de media justo n * bonusScale, tambien con los pocos (0 a 2 grandes). Con bonusScale 1 (version 1) es n sin tirar nada
	 */
	function bonusCount( name : String, n : Int ) : Int {
		var x = n * bonusScale();
		var k = Std.int(x);
		if( x == k ) return k;
		return k + (stream(name + "/scale").rand() < x - k ? 1 : 0);
	}

	/**
	 * Cristales de hexalita de la superficie (bonus): la receta del original (15 sueltos y de 0 a 5 paquetes con hierbas) por
	 * bonusScale (bonusCount), cada uno en una region con su propio azar (placeBonus)
	 */
	override function addBonus() {
		// los Treefonds : la hexalita solo en las grutas (caveBonus)
		if( !hasStructures() || biomeName == "BIHollows" ) return;
		var small = alloc(BBonusSmall);
		var medium = alloc(BBonusMedium);
		inline function free( x : Int, y : Int, z : Int ) return z > waterLevel && get(x, y, z) == EMPTY && isSolidAt(x, y, z - 1);
		for( i in 0...bonusCount("bonus", 15) )
			placeBonus("bonus", i, false, function(x, y, z) {
				if( !free(x, y, z) ) return false;
				set(x, y, z, rnd.random(100) < 66 ? small : medium);
				return true;
			});
		for( i in 0...bonusCount("bonuspack", stream("bonuspacks").random(6)) )
			placeBonus("bonuspack", i, false, function(x, y, z) {
				if( !free(x, y, z) ) return false;
				elipse(4, 4, 5, function(dx, dy, dz) {
					var x = x + dx, y = y + dy, z = z + dz;
					if( rnd.random(100) < 30 && get(x, y, z) == EMPTY && isSolidAt(x, y, z - 1) )
						set(x, y, z, rnd.random(100) < 75 ? small : medium);
				});
				bonusHerb(x, y, z);
				return true;
			});
	}

	/**
	 * cristales de hexalita de las grutas (bonus): de 0 a 2 grandes y de 3 a 9 paquetes por bonusScale (bonusCount), en el suelo de
	 * una gruta (placeBonus)
	 */
	function caveBonus() {
		var small = alloc(BBonusSmall);
		var medium = alloc(BBonusMedium);
		var large = alloc(BBonusLarge);
		/** el suelo de la gruta debajo de x, y, z (o -1 si no es una gruta) */
		function floor( x : Int, y : Int, z : Int ) : Int {
			if( get(x, y, z) != CAVE ) return -1;
			while( z > 0 && !isSolidAt(x, y, z - 1) )
				z--;
			return get(x, y, z) == CAVE ? z : -1;
		}
		for( i in 0...bonusCount("cavebonus", stream("cavebonus").random(3)) )
			placeBonus("cavebonus", i, true, function(x, y, z) {
				z = floor(x, y, z);
				if( z < 0 ) return false;
				set(x, y, z, large);
				bonusHerb(x, y, z, CAVE);
				return true;
			});
		for( i in 0...bonusCount("cavebonuspack", stream("cavebonuspacks").random(7) + 3) )
			placeBonus("cavebonuspack", i, true, function(x, y, z) {
				z = floor(x, y, z);
				if( z < 0 ) return false;
				elipse(4, 4, 5, function(dx, dy, dz) {
					var x = x + dx, y = y + dy, z = z + dz;
					if( rnd.random(100) < 30 && get(x, y, z) == CAVE && isSolidAt(x, y, z - 1) )
						set(x, y, z, rnd.random(100) < 75 ? small : medium);
				});
				bonusHerb(x, y, z, CAVE);
				return true;
			});
	}

	// ---------------------------------------------------------------- Invisible

	/** su cubo: lado exterior (2x2x2 cofres y una capa de Kubes invisibles alrededor) y altura minima y maxima sobre lo que haya debajo */
	static inline var INVISIBLE_SIZE = 4;
	static inline var INVISIBLE_GAP_MIN = 10;
	static inline var INVISIBLE_GAP_MAX = 20;

	/**
	 * Anadido del port: anomalia Invisible, como los Invisibles de Kube. Un cubo de 4x4x4: 8 Cofres de Kube en el centro envueltos
	 * en una capa de Kubes invisibles, flotando sobre el terreno (World dibuja los Kubes invisibles como el cielo de detras). Pone
	 * el cubo con su esquina en x,y si cabe; devuelve la altura del suelo justo encima de lo mas alto de debajo, o -1. Su origen
	 * (poseOrigin) es el centro, a esa altura: se identifica al pasar por debajo o a su lado (su caja llega hasta el suelo)
	 */
	function detInvisible(x:Int, y:Int) : Int {
		var s = INVISIBLE_SIZE;
		// lo mas alto que haya debajo y alrededor (relieve, arboles, edificios), con un borde de 1: nada lo toca
		var top = 0;
		for( dy in -1...s+1 )
			for( dx in -1...s+1 ) {
				var z = HEIGHT - 1;
				while( z > top && get(x+dx, y+dy, z) == EMPTY )
					z--;
				if( z > top ) top = z;
			}
		var gap = INVISIBLE_GAP_MIN + rnd.random(INVISIBLE_GAP_MAX - INVISIBLE_GAP_MIN + 1);
		var z0 = top + 1 + gap;
		if( z0 + s > HEIGHT - 2 )
			return -1;
		var inv = alloc(BKubeInvisible);
		var chest = alloc(BKubeChest);
		for( dz in 0...s )
			for( dy in 0...s )
				for( dx in 0...s ) {
					var shell = dx == 0 || dy == 0 || dz == 0 || dx == s-1 || dy == s-1 || dz == s-1;
					set(x+dx, y+dy, z0+dz, shell ? inv : chest);
				}
		var c = s >> 1;
		poseOrigin = [x + c, y + c, top + 1];
		// la caja baja hasta el suelo: alli ya se identifica (GameView.updateAnomalies)
		trackPoint(realDist(real(x + c) - trackX), realDist(real(y + c) - trackY), top + 1, top + 1);
		return top + 1;
	}

	function detStrangePilars(x, y, z) {
		if( z > 85 )
			return false;
		var pilar = alloc(BAlienRock);
		var k = 3 + rnd.random(4);
		var h = 30 + rnd.random(30);
		var ray = 10;
		for( i in 0...k ) {
			var a = i * Math.PI * 2 / k;
			var x = x + Math.round(ray * Math.cos(a));
			var y = y + Math.round(ray * Math.sin(a));
			var z2 = height(x, y);
			while( z2 > 0 && get(x,y,z2) == EMPTY )
				z2--;
			if( Math.abs(z - z2) > 15 )
				continue;
			while( z2 < z + h )
				set(x, y, z2++, pilar);
		}
		return true;
	}
	
	function building(x,y,z, wx,wy,wz, hasRoof:Bool) {
		var wall = randomBlock( [BHardRockWall, BWoodPlank, BRockWall, BRockWallSquare, BWinterWall, BMarsWall, BAcidWall], [SOIL] );
		var ceil = randomBlock( [BWoodPlank, BWoodPlate, BShipPlate, BGreenLeaves], [ROCK] );
		
		// murs
		boxWalls(wx,wy,wz-(hasRoof ? 1 : 0), function(dx,dy,dz) {
			set(x+dx, y+dy, z+dz, wall);
		});
		
		// toit
		if( hasRoof )
			boxWalls(wx+2,wy+2,wz, function(dx,dy,dz) {
				if( dz==wz-1 && !isSolidAt(x-1+dx,y-1+dy,z+dz) )
					set(x-1+dx, y-1+dy, z+dz, ceil);
			});
		
		// fenêtres
		var wh = rnd.random(2);
		boxWalls(wx,wy,wz, function(dx,dy,dz) {
			if( (dz==2 || dz==2+wh) && (dx!=0 && dx!=wx-1 && dx%2==0 || dy!=0 && dy!=wy-1 && dy%2==0) )
				set(x+dx, y+dy, z+dz, EMPTY);
		});
					
		// intérieur
		var lamp = randomBlock( [BMoonLight,BChampiLight] );
		box(wx-2,wy-2,wz-2, function(dx,dy,dz) {
			dx++; dy++; dz++;
			var x=x+dx, y=y+dy, z=z+dz;
			set(x,y,z, EMPTY);
			if( dz==1 && rnd.random(12)==0 )
				set(x,y,z, lamp);
		});
		
		// parois internes X
		var w = 4;
		while(w<wx) {
			box( 1, Std.int(wy*rnd.rand()), wz-1, function(dx,dy,dz) set(x+dx+w, y+dy, z+dz, wall) );
			w+=3+rnd.random(3);
		}
		// parois internes Y
		var w = 4;
		while(w<wy) {
			box( Std.int(wx*rnd.rand()), 1, wz-1, function(dx,dy,dz) set(x+dx, y+dy+w, z+dz, wall) );
			w+=3+rnd.random(3);
		}
		
		// trésor
		if( rnd.random(3)==0 ) {
			var treasure = randomTreasure();
			var tries = 1000;
			while(--tries>0) {
				var tx = x+1+rnd.random(wx-2);
				var ty = y+1+rnd.random(wy-2);
				var tz = z+rnd.random(3);
				if( get(tx,ty,tz)==EMPTY && isSolidAt(tx,ty,tz-1) ) {
					set(tx,ty,tz, treasure);
					break;
				}
			}
		}
		
		return true;
	}

	function detHighBuilding(x, y, z) {
		var wx = rnd.random(10)+4;
		var wy = rnd.random(10)+4;
		var wz = rnd.random(4)+5;
		z = height(x,y);
		if( z<=waterLevel+10 )
			return false;
		if( isSolidAt(x,y,z-1) && (isSolidAt(x+wx-3,y,z-1) || isSolidAt(x,y+wy-3,z-1)) && z-height(x+wx,y+wy)>10 )
			if( building(x,y,z, wx,wy,wz, true) ) {
				// piliers
				var pilar = randomBlock([BWoodColumn, BHardRockColumn], [ROCK, SOIL]);
				function drawPilar(x,y,z) {
					while( !isSolidAt(x,y,z) ) {
						if( get(x,y,z)==WATER )
							set(x,y,z, ROCK);
						else
							set(x,y,z, pilar);
						z--;
					}
				}
				drawPilar(x+wx-1, y+wy-1, z-1);
				drawPilar(x, y+wy-1, z-1);
				drawPilar(x+wx-1, y, z-1);
				return true;
			}
		return false;
	}
	
	function detGroundBuilding(x, y, z) {
		z = height(x,y);
		if( z<=waterLevel )
			return false;
		var wx = rnd.random(7)+4;
		var wy = rnd.random(7)+4;
		var wz = rnd.random(9)+5;
		if( isSolidAt(x,y,z-1) && isSolidAt(x+wx,y,z-1) && isSolidAt(x,y+wy,z-1) && isSolidAt(x+wx,y+wy,z-1) )
			return building(x,y,z, wx,wy,wz, true);
		else
			return false;
	}
	
	function detGroundArtifact(x, y, z) {
		z = rnd.random(z >> 1) + (z >> 1);
		if( get(x, y, z) != EMPTY )
			return false;
		while( get(x, y, z) == EMPTY )
			z--;
		set(x, y, z + 1, randomTreasure());
		var b = randomBlock( [BMoonLight, BChampiLight] );
		boxCentered( 3,3,1,
			function(dx,dy,dz) if( dz==0 ) set(x+dx, y+dy, z+dz, b)
		);
		return true;
	}
	
	function detHeal(x, y, z) {
		if( get(x, y, z) != EMPTY || get(x,y,z-1)!=SOIL )
			return false;
		set(x, y, z, alloc(BHealPlant));
		var b = randomBlock( [BPlantSoil] );
		elipse(rnd.random(4)+2, rnd.random(4)+2, rnd.random(2)+2, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( get(x,y,z)==SOIL )
				set(x,y,z, b);
			
		});
		return true;
	}
		
	function detBigCrater(x, y, z) {
		if( z <= waterLevel )
			return false;
		var size = max(max(rnd.random(size >> 2), rnd.random(size >> 2)), rnd.random(size >> 2));
		var ysize = size * (0.75 + rnd.rand() * 0.5);
		circle(size, ysize, function(dx, dy) {
			for( i in z...HEIGHT )
				set(x + dx, y + dy, i, EMPTY);
		});
		elipse(size, ysize, size / 3, function(dx, dy, dz) {
			set(x + dx, y + dy, z + dz, EMPTY);
		});
		
		var coal = alloc(BCoal);
		var hot = alloc(BCoalHot);
		elipse(size,size,4, function(dx,dy,dz) {
			var x = x +dx, y = y + dy, z = z +dz - Math.ceil(size/3);
			if( rnd.random(100)<100-1.5*(Math.abs(dx)+Math.abs(dy)) && get(x,y,z)!=EMPTY )
				set(x, y, z, rnd.random(100)<90 ? coal : hot );
		});
		
		if( rnd.random(2)==0 )
			elipse(1.9, 1.9, 1.5, function(dx, dy, dz) {
				var x = x +dx, y = y + dy, z = z +dz - Math.ceil(size/3);
				if( get(x,y,z-1) != EMPTY ) set(x, y, z, Generator.MINERAL_RARE);
			});
		
		return true;
	}
	
	function detCapsule(x, y, z) {
		z++;
		if( get(x,y,z-1) == EMPTY || get(x, y, z) != EMPTY )
			return false;
		var d = density(x, y, z, 3, 3, 3);
		if( d < 0.3 || d > 0.8 ) return false;
		
		elipse(4, 4, 3, function(dx, dy, dz) set(x + dx, y + dy, z + dz, EMPTY));
		
		addModel(x, y, z - 2, "s86:eNrt1KENACAMBMAOgGETQLH:ZJCARECCvHv3sp805xQAAAAAwEGZeen5qx7v3PcGt31Em8Eu:pg:BssASXoE2Q");
		
		return true;
	}
	
	function detBigChampi(x, y, z) {
		z = min(rnd.random(z), rnd.random(z));
		while( get(x, y, z) != EMPTY )
			z++;
		if( !putModel(x, y, z, "s79:eNrt1aENACAMRUEGwHR4mJcEXflJEHd1yL40VM0BAAAAALR26J3s:lNl9HrfZd3Rxb3gf:nHAUpNDjw") )
			return false;
		var mush = alloc(BMush);
		elipse(9,9,3, function(dx,dy,dz) {
			var x=x+dx, y=y+dy;
			var z=height(x,y);
			if( rnd.random(100)<8 && get(x,y,z)==EMPTY && isSolidAt(x,y,z-1) )
				set(x,y,z, mush);
		});
		return true;
	}
	
	function detAlienRobot(x, y, z) {
		return putModel(x, y, z, "s120:eNrt1bEJgDAQBdAbwCabpBRnEMlIju6JghC0VCzeuyYcqf4npJQhAAAA4OdazOep5vClPfkpp89%zlaufX24r603HTmPsXY5L7lvN:nrxXvB:wJAxAYVdA4P");
	}
	
	function detVolcano(x, y, z) {
		if( get(x, y, z) != EMPTY || get(x,y,z-1) != SOIL )
			return false;
		var h = 6 + rnd.random(10);
		while( rnd.random(2) == 0 && h < 50 )
			h += h >> 1;
		z += Std.int(h * 0.8);
		if( z > HEIGHT - 2 )
			return false;
		var f = 0.2 + Math.min(rnd.rand(), rnd.rand()) * 0.5;
		var lavaRock = alloc(BLavaRock);
		var lava = alloc(BLava);
		var lava2 = alloc(BLava2);
		for( i in 0...h ) {
			var c = Math.ceil(i * f);
			for( dx in -c...c + 1 )
				for( dy in -c...c + 1 )
					if( Math.abs(dx) != c && Math.abs(dy) != c || rnd.random(3) != 0 || get(x+dx,y+dy,z-i+1) == lavaRock ) {
						set(x + dx, y + dy, z - i, lavaRock);
						if( i == h - 1 ) {
							var k = z - i - 1;
							while( get(x + dx, y + dy, k) == EMPTY )
								set(x + dx, y + dy, k--, lavaRock);
						}
					}
		}
		
		// version 1: como mucho 4000 celdas de lava por volcan (antes, con la lava en el numero de ROCK, todo el planeta)
		var budget = 4000;
		function fillLava(x, y, z, k=30) {
			if( get(x, y, z) != lavaRock || --budget < 0 )
				return false;
			var empty = around(x, y, z, EMPTY);
			if( !empty || rnd.random(15) == 0 ) {
				set(x, y, z, empty ? lava : lava2);
				if( --k < 0 )
					return true;
				fillLava(x + 1, y, z, k);
				fillLava(x - 1, y, z, k);
				fillLava(x, y - 1, z, k);
				fillLava(x, y + 1, z, k);
			}
			return true;
		}
		
		var i = 1;
		while( fillLava(x, y, z-i) )
			i++;
		set(x, y, z, EMPTY);
		box(rnd.random(2)+1, rnd.random(2)+1, z, function(dx,dy,dz) {
			if( z+dz>0 )
				set(x+dx, y+dy, z-dz, EMPTY);
		});
		//boxCentered(rnd.random(2)+1,rnd.random(2)+1, 60, function(dx,dy,dz) if( dz<0 ) set(x+dx, y+dy, z+dz, EMPTY));
		set(x, y, z-20, lava);
		return true;
	}
	
	function hdetPlateau(x, y) {
		var wx = rnd.random(16)+40;
		var wy = rnd.random(16)+40;
		var sum = 0;
		var n = 0;
		circle(wx, wy, function(dx, dy) {
			var h = height(x+dx, y+dy);
			sum+=h;
			n++;
		});
		var z = sum/n + 8 + rnd.random(24);
		if( z>=HEIGHT )
			z = HEIGHT-1;
		var maxDist = wx*wx+wy*wy;
		circle(wx, wy, function(dx, dy) {
			var x = x + dx, y = y + dy;
			var h = height(x,y);
			var dr = (dx*dx+dy*dy) / maxDist;
			setHeight(x,y, Std.int(h + (z-h)*0.9 - dr*8) );
		});
		return true;
	}
	
	function hdetPilarField(x, y) {
		var w = rnd.random(24)+8;
		circle(w, w, function(dx, dy) {
			if( rnd.random(100)<97 )
				return;
			var x = x + dx, y = y + dy;
			var h = height(x,y) + 3 +rnd.random(5);
			circle(2+rnd.random(3), 2+rnd.random(3), function(dx, dy) {
				var x = x + dx, y = y + dy;
				//var h = Math.ceil((height(x, y) * 0.6 + 80));
				//if( h > 120 ) h = 120;
				if( h<HEIGHT )
					setHeight(x, y, h);
			});
		});
		return true;
	}
	
	function hdetNoise(x, y) {
		var w = 32;
		circle(w, w, function(dx, dy) {
			if( rnd.random(100)<70 )
				return;
			var x = x + dx, y = y + dy;
			var dr = 1 - Math.sqrt(dx*dx+dy*dy)/w;
			var h = height(x,y) + Std.int(rnd.random(6)*dr);
			setHeight(x, y, h);
		});
		return true;
	}
	
	function hdetPerlinWalls(x, y) {
		initPerlin(30);
		var w = 32;
		circle(w, w, function(dx, dy) {
			//if( rnd.random(100)<70 )
				//return;
			var x = x + dx, y = y + dy;
			if( perlin2D(x,y)>0 ) {
				var dr = 1 - Math.sqrt(dx*dx+dy*dy)/w;
				var h = height(x,y) + Std.int(16*dr);
				setHeight(x, y, h);
			}
		});
		return true;
	}
	
	function hdetHole(x, y) {
		var k = rnd.random(size >> 2) + (size >> 3);
		circle(k, k, function(dx, dy) {
			var x = x + dx, y = y + dy;
			var f = (dx * dx + dy * dy) / (k * k);
			setHeight(x, y, Std.int(height(x, y) * f));
			// prevent water
			if( f < 0.8 )
				setRealHeight(x, y, 1.0);
		});
		return true;
	}
	
	function hdetPilars(x, y) {
		circle(3, 3, function(dx, dy) {
			var x = x + dx, y = y + dy;
			var h = Math.ceil((height(x, y) * 0.6 + 80));
			if( h > 120 ) h = 120;
			setHeight(x, y, h);
		});
		return true;
	}

	function detPyramid(x, y, z) {
		var size = 10 + rnd.random(10);
		z -= size >> 2;
		if( z <= 0 ) z = 1;
		for( i in size...size+1 ) {
			if( !isSolid(get(x + i, y - size, z - 1)) || !isSolid(get(x + i, y + size, z - 1)) || !isSolid(get(x - size, y + i, z - 1)) || !isSolid(get(x + size, y + i, z - 1)) )
				return false;
		}
		if( !putModel(x, y, z + (size >> 2), "s80:eNrt07ENACAIBEAHsGF2B3AWN9PWRAsSO%:oyFdPiKgFAAA2bc047nN5Xt:l1n5P5PEvAAAAP5tIEwvc") )
			return false;
		while( size >= 0 ) {
			var b = size & 1 == 0 ? SOIL : ROCK;
			for( i in -size...size+1 ) {
				set(x + i, y - size, z, b);
				set(x + i, y + size, z, b);
				set(x - size, y + i, z, b);
				set(x + size, y + i, z, b);
			}
			size--;
			z++;
		}
		return true;
	}
	
	function detIce(x,y,z) {
		if( get(x,y,z-1) == EMPTY || get(x, y, z) != EMPTY )
			return false;
			
		var ice = alloc( rnd.random(100)<5 ? BBlackIce : BIce );
		var iceRock = alloc(BFrozenRock);
		
		elipse(rnd.random(10)+3, rnd.random(10)+3, rnd.random(6)+2, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( rnd.random(100)<70 ) {
				var b = get(x,y,z);
				if( b!=EMPTY ) {
					if( b==WATER )
						set(x, y, z, ice);
					else
						set(x, y, z, iceRock);
				}
				else {
					var u = get(x,y,z-1);
					if( get(x,y,z)==EMPTY && (around(x,y,z, SOIL) || around(x,y,z, ROCK)) )
						set(x, y, z, ice);
				}
			}
		});
		return true;
	}
	

	function detSmallCrater(x,y,z) {
		if( z <= waterLevel )
			return false;
		var coal = alloc(BCoal);
		var hot = alloc(BCoalHot);
		
		var rx = rnd.random(10)+4;
		var ry = rx + rnd.random(5);
		var h = 4 + rnd.random(3);
		
		elipse(rx, ry, h, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			set(x, y, z, EMPTY);
		});
		elipse(rx+2, ry+2, h+2, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( rnd.random(100)<92 && get(x,y,z)!=EMPTY )
				set(x, y, z, rnd.random(100)<80 ? coal : hot );
		});
		
		var core = randomBlock( [BAlienRock, BLavaRock, BBlackLight, BPinkCharge, BArtiBomb] );
		set(x,y,z-h, coal);
		set(x,y,z-h+1, core);
		return true;
	}
	
	
	function detIceberg(x,y,z) {
		if( get(x,y,z)!=WATER )
			return false;
		
		z = waterLevel;
		var ice = randomBlock([BIce, BIce, BBlackIce]);
		
		for(i in 0...3) {
			elipse(rnd.random(7)+1, rnd.random(7)+1, rnd.random(10)+1, function(dx,dy,dz) {
				var x=x+dx, y=y+dy, z=z+dz;
				if( rnd.random(100)<50 && ( get(x,y,z)==WATER || around(x,y,z,ice) ) )
					set(x, y, z, ice );
			});
		}
		
		elipse(12, 12, 5, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( rnd.random(100)<4 && get(x,y,z)==WATER && !around(x,y,z, ice) )
				set(x, y, z, ice );
		});
		return true;
	}
	
	
	function detBurned(x,y,z) {
		if( get(x,y,z-1) == EMPTY || !around(x, y, z, EMPTY) )
			return false;
		
		var coal = alloc(BCoal);
		var hot = alloc(BCoalHot);
		
		elipse(rnd.random(10)+3, rnd.random(10)+3, rnd.random(6)+2, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( rnd.random(100)<80 && get(x,y,z)!=EMPTY )
				set(x, y, z, rnd.random(100)<80 ? coal : hot );
		});
		return true;
	}
	
	
	function detFence(x,y,z) {
		var wx = rnd.random(12)+9;
		var wy = rnd.random(12)+9;
		if( z<=waterLevel+1 )
			return false;
		if( isSolidAt(x,y,z) || isSolidAt(x+wx,y,z) || isSolidAt(x,y+wy,z) || isSolidAt(x+wx,y+wy,z) )
			return false;
		if( !isSolidAt(x,y,z-1) || !isSolidAt(x+wx,y,z-1) || !isSolidAt(x,y+wy,z-1) || !isSolidAt(x+wx,y+wy,z-1) )
			return false;
			
		var fence = alloc(BWoodColumn);
		box(wx,wy,2, function(dx,dy,dz) {
			if( dx==0 || dx==wx-1 || dy==0 || dy==wy-1 ) {
				var x=x+dx, y=y+dy;
				var z = height(x,y);
				if( rnd.random(100)<50 && isSolidAt(x,y,z-1) && !isSolidAt(x,y,z) )
					set(x,y,z, fence);
			}
		});
		
		// intérieur
		var content = randomBlockSet([
			[BHighHerb1, BHighHerb2],
			[BHighHerb3, BHighHerb4],
			[BHighHerb5, BHighHerb6],
			[BRockWall, BWoodPlate],
			[BHardRockWall, BWoodPlate],
		]);
		initPerlin(10);
		box(wx,wy,1, function(dx,dy,dz) {
			var x=x+dx, y=y+dy;
			var z = height(x,y);
			if( perlin2D(x,y)>0 && isSolidAt(x,y,z-1) && get(x,y,z)==EMPTY )
				set(x,y,z, rnd.random(100)<50 ? content[0] : content[1]);
		});
		return true;
	}
	
	
	function detField(x,y,z) {
		if( z<=waterLevel || get(x,y,z-1) == EMPTY || get(x, y, z) != EMPTY )
			return false;
		
		var bset = randomBlockSet([
			[BHighHerb1, BHighHerb2],
			[BHighHerb3, BHighHerb4],
			[BHighHerb5, BHighHerb6],
			[BAcidHerb1, BAcidHerb2],
		]);
		var fruit = randomBlock([
			BMush, BBluePlant, BYellowPlant, BAcidHerb1, BHealPlant, BPinkFlower,
			BStainRed, BStainPurple, BStainOrange, BStainWhite, BStainEmpty
		]);
		var hsoil = alloc(BPlantSoil);
		if( rnd.random(100)==0 )
			fruit = alloc(BPinkCharge);
		
		elipse(rnd.random(20)+5, rnd.random(20)+5, rnd.random(6)+2, function(dx,dy,dz) {
			var x=x+dx, y=y+dy;
			var z=z+dz;
			//var z = height(x,y);
			if( get(x,y,z-1)==SOIL )
				set(x,y,z-1, hsoil);
			//if( !isSolidAt(x,y,z) && get(x,y,z)!=WATER )
				//set(x,y,z, EMPTY);
			if( rnd.random(100)<45 && get(x,y,z)==EMPTY && get(x,y,z-1)==hsoil )
				if( rnd.random(10)==0 )
					set(x,y,z, fruit );
				else
					set(x,y,z, rnd.random(100)<50 ? bset[0] : bset[1] );
		});
		return true;
	}
	
	function detSmallPit(x,y,z) {
		if( z<=waterLevel || get(x,y,z)!=EMPTY || get(x,y,z-1)!=SOIL )
			return false;
			
		var wall = randomBlock([ BRockWall, BHardRockWall, BMarsWall ], [ROCK]);
		var wall2 = randomBlock([ BWoodPlank, BWood], [SOIL]);
		var light  = randomBlock([ BChampiLight, BMoonLight, BIce ]);
		var content = randomBlock([BIce, BBlackIce], [WATER,WATER,WATER,WATER]);
		var zfill = waterLevel;
		var sfill = Math.min( z, rnd.rand()*(zfill*2) );
		
		initPerlin(50);
		var step = rnd.random(3)+4;
		var w = rnd.random(5)+2;
		for(zz in 2...z+1) {
			squareWalls(w+2, w+2, function(dx,dy) {
				set(x+dx, y+dy, zz, zz%step==0 ? wall2 : wall );
			});
			square(w, w, function(dx,dy) {
				var x=x+dx, y=y+dy;
				if( zz<=sfill && perlin3D(x,y,zz)>0 )
					set(x,y,zz, rnd.random(100)<5 ? light : SOIL);
				else if( zz<=zfill )
					set(x,y,zz, content);
				else
					set(x,y,zz, EMPTY);
			});
		}
		return true;
	}
	
	
	function detLargePit(x,y,z) {
		if( get(x,y,z)!=EMPTY || get(x,y,z-1)!=SOIL )
			return false;
			
		var coal = alloc(BCoal);
		var hot = alloc(BCoalHot);
		var lava = alloc(BLava);
		//if( rnd.random(100)<35 ) {
			//coal = alloc(BIce);
			//hot = alloc(BBlackIce);
			//lava = alloc(BCascadeSource);
		//}
		
		var minRadius = 1 + rnd.random(3);
		var maxRadius = minRadius + 3 + rnd.random(8);
		for(zz in 2...HEIGHT) {
			// version 1: el radio no pasa de maxRadius + 4 por encima del suelo (con z pequeno llegaba a cientos: sin fin)
			var radius = minRadius + (maxRadius-minRadius)*(zz/z);
			if( radius > maxRadius + 4 ) radius = maxRadius + 4;
			circle(radius+rnd.random(2), radius+rnd.random(2), function(dx,dy) {
				set(x+dx, y+dy, zz, EMPTY);
			});
			circle(radius+2, radius+2, function(dx,dy) {
				if( lava!=null && rnd.random(250)==0 && get(x+dx,y+dy,zz)!=EMPTY )
					set(x+dx, y+dy, zz, lava);
				if( rnd.random(100)<85 && get(x+dx,y+dy,zz)!=EMPTY && get(x+dx,y+dy,zz)!=WATER )
					set(x+dx, y+dy, zz, rnd.random(20)==0 ? hot : coal);
			});
		}
		return true;
	}
	
	
	function tree(x,y,z, trunk:Int, leaves:Int, fruit:Null<Int>, flat:Bool) {
		if( get(x,y,z-1) == EMPTY || get(x, y, z) != EMPTY )
			return false;
			
		//var trunk = randomBlock([BWood, BWinterWood, BAcidWood]);
		//var leaves = randomBlock( [BGreenLeaves, BPinkLeaves, BPurpleLeaves, BBrownLeaves, BAcidLeaves, BAcidLeaves2, BWinterLeaves, BCoalHot] );
		//var fruit = randomBlock( [BChampiLight, BMinBauxite, BBlackIce, BMoonLight] );
		//if( rnd.random(30)==0 )
			//fruit = alloc(BCascadeSource);
		//var hasFruits = rnd.random(3)==0;
		//var flat = rnd.random(2)==0;
			
		var h = flat ? rnd.random(5)+4 : rnd.random(6)+5;
		for(i in 0...h) {
			set(x,y,z+i, trunk);
			if( rnd.random(4)==0 ) {
				if( rnd.random(2)==0 )
					oset(x+rnd.sign(),y,z+i, leaves);
				else
					oset(x,y+rnd.sign(),z+i, leaves);
			}
		}
		
		if( flat )
			// feuillage plat
			for(i in 0...rnd.random(3)+2)
				elipse(rnd.random(6)+4, rnd.random(6)+4, rnd.random(2)+1, function(dx,dy,dz) {
					var x=x+dx, y=y+dy, z=h+z+dz;
					if( rnd.random(100)<60 && get(x,y,z)== EMPTY )
						if( fruit!=null )
							set(x, y, z, (rnd.random(100)<93 ? leaves : fruit) );
						else
							set(x, y, z, leaves );
				});
		else
			// feuillage rond
			for(i in 0...rnd.random(3)+2)
				elipse(rnd.random(3)+3, rnd.random(3)+3, rnd.random(3)+2, function(dx,dy,dz) {
					var x=x+dx, y=y+dy, z=h+z+dz;
					if( rnd.random(100)<60 && get(x,y,z)== EMPTY )
						set(x, y, z, (rnd.random(100)<90 ? leaves : fruit) );
				});
			
		return true;
	}
	
	function detForest(x,y,z) {
		if( z<=waterLevel )
			return false;
			
		var trunk = randomBlock([BWood, BWinterWood, BAcidWood]);
		var leaves = randomBlockSet([
			[BGreenLeaves, BPinkLeaves],
			[BGreenLeaves, BBrownLeaves],
			[BBrownLeaves, BPinkLeaves],
			[BPinkLeaves, BPurpleLeaves],
			[BAcidLeaves, BAcidLeaves2],
			[BWinterLeaves, BWinterLeaves],
			[BCoal, BCoalHot],
		]);
		var fruit = rnd.random(3)>0 ? null : randomBlock( [BChampiLight, BChampiLight, BIce, BBlackIce, BMoonLight] );
		if( fruit!=null && rnd.random(30)==0 )
			fruit = alloc(BCascadeSource);
		var flat = rnd.random(2)==0;
		var herbs = randomBlockSet([
			[BHighHerb1, BHighHerb2],
			[BHighHerb3, BHighHerb4],
			[BHighHerb5, BHighHerb6],
			[BAcidHerb1, BAcidHerb2],
		]);

		initPerlin(20);
		circle(rnd.random(32)+8,rnd.random(32)+8, function(dx,dy) {
			var x=x+dx, y=y+dy, z=height(x,y);
			if( z>=waterLevel && get(x,y,z) == EMPTY && get(x,y,z-1)==SOIL )
				if( perlin2D(x,y)>0 && x%4==0 && y%3==0 )
					tree(x,y,z, trunk, rnd.random(100)<85 ? leaves[0] : leaves[1], fruit, flat);
				else if( rnd.random(100)<60 && perlin2D(x,y)<0  )
					set(x,y,z, herbs[rnd.random(2)] );
				if( rnd.random(100)<70 && perlin2D(x,y)<0.5  )
					set(x,y,z-1, alloc(BPlantSoil) );
		});
		return true;
	}
	
	function detTree(x,y,z) {
		var trunk = randomBlock([BWood, BWinterWood, BAcidWood]);
		var leaves = randomBlock( [BGreenLeaves, BPinkLeaves, BPurpleLeaves, BBrownLeaves, BAcidLeaves, BAcidLeaves2, BWinterLeaves, BCoalHot] );
		var fruit = rnd.random(3)>0 ? null : randomBlock( [BChampiLight, BMinIron, BMinAluminium, BBlackIce, BMoonLight] );
		if( fruit!=null && rnd.random(30)==0 )
			fruit = alloc(BCascadeSource);
		var flat = rnd.random(2)==0;
		
		return tree(x,y,z, trunk, leaves, fruit, flat);
	}

	// ---------------------------------------------------------------- Sapin de Noel (evento christmas, anadido del port)

	/** tronco a la vista bajo las ramas */
	static inline var XMAS_TRUNK = 4;
	/** filas de ramas por vuelta de las guirnaldas */
	static inline var XMAS_GARLAND_PITCH = 5.;
	/** Kubes de Noel al pie */
	static inline var XMAS_GIFTS = 6;

	/** celda que no estorba al sapin: aire o algo que no choca (hierbas, flores), nunca un liquido */
	inline function xmasFree( b : Int ) return b == EMPTY || (!blocks[b].collide && !blocks[b].hasProp(PLiquid));

	/** follaje (materia BGreenLeaves: hojas de cualquier arbol, opacas o no): no es suelo para el sapin */
	inline function xmasFoliage( b : Int ) return b != EMPTY && blocks[b].matter.k == BGreenLeaves;

	/**
	 * el suelo de la columna x, y: la primera celda que estorba bajando de z1 a z0 (incluidos); -1 si no hay o es un liquido
	 * (agua, lava)
	 */
	function xmasGround( x : Int, y : Int, z0 : Int, z1 : Int ) : Int {
		var z = z1;
		while( z >= z0 ) {
			var b = get(x, y, z);
			if( !xmasFree(b) ) return blocks[b].hasProp(PLiquid) ? -1 : z;
			z--;
		}
		return -1;
	}

	/** angulo de dx, dy sin trigonometria (igual en todas las maquinas: cliente y servidor), de 0 a 1 por vuelta */
	static function turnOf( dx : Int, dy : Int ) : Float {
		var a = if( dy >= 0 ) dx >= 0 ? dy / (dx + dy) : 1 - dx / (-dx + dy) else dx < 0 ? 2 - dy / (-dx - dy) : 3 + dx / (dx - dy);
		return a / 4;
	}

	/** distancia al cuadrado de la celda x + dx, y + dy al eje del sapin, que pasa por la esquina x + 1, y + 1 (tronco de 2x2) */
	static inline function xmasDist2( dx : Int, dy : Int ) : Float {
		return ((2 * dx - 1) * (2 * dx - 1) + (2 * dy - 1) * (2 * dy - 1)) / 4;
	}

	/**
	 * Anadido del port (evento del calendario christmas, CalendarEvents): un gran Sapin de Noel. Tronco de bois Frimas de 2x2
	 * (x, y a x + 1, y + 1; XMAS_TRUNK a la vista), tres pisos de touffes de sapin que se estrechan (el ultimo acaba en punta)
	 * con dos guirnaldas en espiral de feuilles de Noel (luces de colores que dan luz) y una corona en la punta, XMAS_GIFTS Kubes
	 * de Noel repartidos al pie y un suelo de terre glaciale alrededor; coverAll nieva el suelo, las touffes y las feuilles de Noel. Solo en
	 * tierra seca, casi llana y con sitio para todo el arbol: no rompe nada de lo que han puesto las demas estructuras.
	 */
	function detChristmasTree( x : Int, y : Int, z : Int ) : Bool {
		var fh = 12 + rnd.random(4), r0 = 5 + rnd.random(2);
		// el suelo de verdad en el centro (las alturas no saben de las estructuras): no las hojas de otro arbol
		var g = xmasGround(x, y, z - 10, z + 10);
		if( g < 0 || xmasFoliage(get(x, y, g)) ) return false;
		z = g + 1;
		var top = z + XMAS_TRUNK + fh;
		if( z <= waterLevel + 1 || top + 2 >= HEIGHT ) return false;
		// bajo las ramas: suelo entre z - 3 y z - 1 y nada que estorbe hasta la punta (con poseLoose, hojas de otros arboles a la
		// altura de las ramas: se quedan entre las suyas)
		for( dy in -r0...r0 + 2 )
			for( dx in -r0...r0 + 2 ) {
				if( xmasDist2(dx, dy) > r0 * r0 + r0 ) continue;
				var zz = top + 1;
				while( zz >= z ) {
					var b = get(x + dx, y + dy, zz);
					if( !xmasFree(b) && !(poseLoose && zz >= z + XMAS_TRUNK && xmasFoliage(b)) ) return false;
					zz--;
				}
				var gz = xmasGround(x + dx, y + dy, z - 4, z - 1);
				if( gz < z - 3 || xmasFoliage(get(x + dx, y + dy, gz)) ) return false;
			}
		var wood = alloc(BWinterWood), leaves = alloc(BWinterLeaves), lights = alloc(BChristmasLeaves);
		var gift = alloc(BKubeNoel), soil = alloc(BWinterSoil);
		// suelo de terre glaciale (nevado por coverAll), con el borde irregular; sin hierbas encima
		var rg = r0 + 3;
		for( dy in -rg...rg + 2 )
			for( dx in -rg...rg + 2 ) {
				if( xmasDist2(dx, dy) > rg * rg + rg - rnd.random(rg * 2) ) continue;
				// solo la capa de arriba de un suelo opaco (no las hojas de otro arbol ni el interior de una colina)
				var gz = xmasGround(x + dx, y + dy, z - 4, z + 2);
				var gb = gz < 0 ? EMPTY : get(x + dx, y + dy, gz);
				if( gz < 0 || btrans[gb] || xmasFoliage(gb) || !xmasFree(get(x + dx, y + dy, gz + 1)) ) continue;
				set(x + dx, y + dy, gz, soil);
				if( isSolidAt(x + dx, y + dy, gz - 1) ) set(x + dx, y + dy, gz - 1, soil);
				var zz = gz + 1;
				while( zz < gz + 4 && get(x + dx, y + dy, zz) != EMPTY && xmasFree(get(x + dx, y + dy, zz)) )
					set(x + dx, y + dy, zz++, EMPTY);
			}
		// tronco de 2x2, desde el suelo de cada columna hasta casi la punta
		for( c in [[0, 0], [1, 0], [0, 1], [1, 1]] ) {
			var tz = xmasGround(x + c[0], y + c[1], z - 4, z - 1) + 1;
			while( tz < z + XMAS_TRUNK + fh - 2 )
				set(x + c[0], y + c[1], tz++, wood);
		}
		// ramas: tres pisos; cada uno empieza mas ancho de lo que acaba el de debajo. La punta sigue el tronco: 2x2
		var tierRows = Math.ceil(fh / 3), tierR = [r0, r0 * 0.7, r0 * 0.42];
		for( h in 0...fh ) {
			var t = Std.int(h / tierRows);
			if( t > 2 ) t = 2;
			var r = if( t < 2 ) tierR[t] * (1 - 0.6 * (h - t * tierRows) / tierRows) else tierR[2] * (1 - (h - 2 * tierRows) / (fh - 2 * tierRows));
			var lim = r * r + r * 0.8, zz = z + XMAS_TRUNK + h, ri = Math.ceil(r);
			for( dy in -ri...ri + 2 )
				for( dx in -ri...ri + 2 ) {
					var d2 = xmasDist2(dx, dy);
					if( (d2 > lim && d2 > 0.5) || get(x + dx, y + dy, zz) == wood ) continue;
					var outer = d2 > (r - 1.2) * (r - 1.2);
					// dos guirnaldas en espiral y alguna luz suelta, por fuera
					var light = false;
					if( outer ) {
						var garland = (turnOf(2 * dx - 1, 2 * dy - 1) + h / XMAS_GARLAND_PITCH) * 2;
						light = garland - Math.floor(garland) < 0.2 || rnd.random(100) < 5;
					}
					set(x + dx, y + dy, zz, light ? lights : leaves);
				}
		}
		for( c in [[0, 0], [1, 0], [0, 1], [1, 1]] )
			set(x + c[0], y + c[1], z + XMAS_TRUNK + fh, lights);
		// los regalos: XMAS_GIFTS Kubes de Noel repartidos al pie, uno en cada sexto de vuelta (desde un angulo al azar), a 2 a 4
		// celdas del tronco, sin tocarse ni apilarse
		var ring = [for( dy in -4...6 ) for( dx in -4...6 ) if( xmasDist2(dx, dy) >= 5 && xmasDist2(dx, dy) <= 20 ) [dx, dy]];
		var turn0 = rnd.random(1000) / 1000;
		for( i in 0...XMAS_GIFTS ) {
			var cells = [for( c in ring ) if( Std.int((turnOf(2 * c[0] - 1, 2 * c[1] - 1) + 1 - turn0) * XMAS_GIFTS) % XMAS_GIFTS == i ) c];
			var tries = 12;
			while( cells.length > 0 && tries-- > 0 ) {
				var c = cells[rnd.random(cells.length)];
				var gx = x + c[0], gy = y + c[1];
				var gz = xmasGround(gx, gy, z - 4, z) + 1;
				if( gz <= 0 || get(gx, gy, gz) != EMPTY ) continue;
				var alone = true;
				for( ny in -1...2 )
					for( nx in -1...2 )
						for( nz in -1...2 )
							if( get(gx + nx, gy + ny, gz + nz) == gift ) alone = false;
				if( !alone ) continue;
				set(gx, gy, gz, gift);
				break;
			}
		}
		poseOrigin = [x, y, z];
		return true;
	}

	
	function detRuin(x,y,z) {
		var wx = 6 + rnd.random(6);
		var wy = 6 + rnd.random(6);
		var h = 5+rnd.random(4);
		if( z<=waterLevel && !isSolid(get(x,y,z)) || !isSolid(get(x+wx,y,z)) || !isSolid(get(x,y+wy,z)) || !isSolid(get(x+wx,y+wy,z)) )
			return false;
		
		if( !isSolidAt(x,y,z-1) )
			return false;
			
		var wall = randomBlock([BHardRockWall, BRockWall, BRockWallSquare, BWinterWall, BMarsWall, BAcidWall]);
		var ceil = randomBlock([BShipPlate, BWoodPlate, BWoodPlank]);
		var coal = alloc(BCoal);
		
		function ruinBlock(dx:Int,dy:Int,dz:Int) {
			if( dz<h-1 ) {
				var c = dz<h*0.7 ? 85 : 50;
				if( rnd.random(100)<c && ( isSolidAt(x+dx,y+dy,z+dz-1) || around(x+dx, y+dy, z+dz, wall) || around(x+dx, y+dy, z+dz, coal) ) )
					//if( dx==0 || dx==wx-1 || dy==0 || dy==wy-1 )
					set( x+dx, y+dy, z+dz, wall );
			}
		}
		
		// murs
		boxWalls(wx,wy,h, ruinBlock);
		
		// plafond
		boxWalls(wx,wy,h, function(dx,dy,dz) {
			var xx=x+dx, yy=y+dy;
			if( dz==h-1 )
				if( dx%2==0 && rnd.random(100)<85 && (around(xx,yy,z+dz,wall) || around(xx,yy,z+dz,ceil)) )
					set( xx, yy, z+dz, ceil );
				else
					set( xx, yy, z+dz, EMPTY );
		});
		
		// vide intérieur
		box(wx-2,wy-2,h-2, function(dx,dy,dz) {
			if( dz>0 || rnd.random(100)<85 )
				set(x+1+dx, y+1+dy, z+1+dz, EMPTY);
		});
		
		// terrain brûlé
		elipse(wx+10, wy+10, 5, function(dx,dy,dz) {
			var x = Std.int(x+wx*0.5+dx);
			var y = Std.int(y+wy*0.5+dy);
			var z = Std.int(z+h*0.5+dz);
			var d = (Math.abs(dx)+Math.abs(dy)) / ((wx+wy)*0.5);
			if( rnd.random(100)<(1-d)*80 && get(x,y,z)!=ceil && isSolidAt(x,y,z) )
				set(x,y,z, coal);
		});
		
		// parois internes X
		var w = 4;
		while(w<wx) {
			box( 1, Std.int(wy*rnd.rand()), h, function(dx,dy,dz) ruinBlock(dx+w,dy,dz) );
			w+=3+rnd.random(2);
		}
		// parois internes Y
		var w = 4;
		while(w<wy) {
			box( Std.int(wx*rnd.rand()), 1, h, function(dx,dy,dz) ruinBlock(dx,dy+w,dz) );
			w+=3+rnd.random(2);
		}
		
		// trésor
		if( rnd.random(3)==0 ) {
			var tries = 1000;
			while(--tries>0) {
				var tx = x+1+rnd.random(wx-2);
				var ty = y+1+rnd.random(wy-2);
				var tz = z+rnd.random(3);
				if( get(tx,ty,tz)==EMPTY && isSolidAt(tx,ty,tz-1) ) {
					set(tx,ty,tz, randomTreasure());
					break;
				}
			}
		}
		
		return true;
	}
	
	
	function detCascade(x,y,z) {
		z-=2;
		if( z<=waterLevel+1 )
			return false;
		if( !around(x,y,z,EMPTY) )
			return false;
		var dx = rnd.random(2)==0 ? rnd.sign() : 0;
		var dy = dx==0 ? rnd.sign() : 0;
		var dx = 0;
		var dy = -1;
		if( z-height(x-dx*4, y-dy*4)<5 )
			return false;
		for(i in 1...5) {
			if( !isSolidAt(x+i*dx, y+i*dy, z) || around(x+i*dx, y+i*dy, z, EMPTY) )
				return false;
		}
		for(i in 0...5)
			set(x+i*dx, y+i*dy,z, EMPTY);
		var b = randomBlock([BCascadeSource, BLava]);
		poseLava = blocks[b].k == BLava;
		set(x,y,z, b);
		set(x-dx*4,y-dy*4, height(x-dx*4,y-dy*4), b);
		return true;
	}
	
	
	function detCaveField(x,y,z) {
		var fruit = alloc(BHealPlant);
		for( i in 0...rnd.random(3) )
			placeAround(fruit, x,y,z, 10,10,3, function(x,y,z) {
				return get(x,y,z)==CAVE && get(x,y,z-1)==ROCK;
			});
			
		var herbs = randomBlockSet([
			[BHighHerb1, BHighHerb2],
			[BHighHerb3, BHighHerb4],
			[BHighHerb5, BHighHerb6],
			[BAcidHerb1, BAcidHerb2],
		]);
		var soil = alloc(BPlantSoil);
		elipse(10,10,5, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( rnd.random(100)<70 && get(x,y,z)==CAVE && get(x,y,z-1)==ROCK ) {
				set(x,y,z, rnd.random(2)==0 ? herbs[0] : herbs[1]);
				set(x,y,z-1, soil);
			}
		});
		
		return true;
	}
	
	
	function detCaveCeilPlant(x,y,z) {
		var plant = randomBlock([BCavePlantCeil, BAcidHerbCeil]);
		var soil = alloc(BPlantSoil);
		
		elipse(32,32,16, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( rnd.random(100)<60 && get(x,y,z-1)==CAVE && get(x,y,z)==CAVE && get(x,y,z+1)==ROCK ) {
				set(x,y,z, plant);
				set(x,y,z+1, soil);
			}
			
		});
		return true;
	}
	
	
	function detCaveWallDetails(x,y,z) {
		// anadido del port: en los Treefonds, la veta de etherium es la del planeta (roc y roca a etherium), no el meteorito de Marte
		var hollows = biomeName == "BIHollows";
		var detail = randomBlockSet([
			[BMarsRock, BMarsRockFossil],
			[BCoal, BCoalHot],
			[BPlantRock, BChampiLight],
			[BMoonLightDead, BMoonLight],
			[BGreenLeaves, BPlantRock],
			hollows ? [BHollowsRoc, BHollowsRockEtherium] : [BMarsCraterRock, BMarsBlueRock],
		]);
		
		var n = rnd.random(8)+1;
		var tries = 1000;
		var coords = [];
		while(n>0 && tries-->0) {
			var x = x+rnd.random(16)*rnd.sign();
			var y = y+rnd.random(16)*rnd.sign();
			var z = z+rnd.random(12);
			if( get(x,y,z)==ROCK && around(x,y,z, CAVE) ) {
				set(x,y,z, detail[1]);
				coords.push({x:x, y:y, z:z});
				n--;
			}
		}
		
		for(pt in coords)
			elipse(rnd.random(3)+2, rnd.random(3)+2, rnd.random(3)+2, function(dx,dy,dz) {
				var x=pt.x+dx, y=pt.y+dy, z=pt.z+dz;
				if( get(x,y,z)==ROCK )
					set(x,y,z, detail[0]);
				
			});
		return true;
	}
	
	
	function detCaveCascade(x,y,z) {
		var blocks = randomBlockSet([
			[BLavaRock, BLava],
			[BPlantRock, BCascadeSource],
		]);
		poseLava = this.blocks[blocks[1]].k == BLava;
		
		var coords = [];
		var n = rnd.random(3)+1;
		var tries = 1000;
		while(n>0 && tries-->0) {
			var x = x+rnd.random(16)*rnd.sign();
			var y = y+rnd.random(16)*rnd.sign();
			var z = z+rnd.random(12);
			if( get(x,y,z)==ROCK && around(x,y,z, CAVE) ) {
				set(x,y,z, blocks[1]);
				coords.push({x:x, y:y, z:z});
				n--;
			}
		}
		
		for(pt in coords)
			elipse(rnd.random(3)+2, rnd.random(3)+2, rnd.random(3)+2, function(dx,dy,dz) {
				var x=pt.x+dx, y=pt.y+dy, z=pt.z+dz;
				if( get(x,y,z)==ROCK )
					set(x,y,z, blocks[0]);
				
			});
		//var h = 5;
		//for(i in 1...h+1)
			//if( get(x, y, z+i)!=ROCK )
				//return false;
		//for(i in 0...h+1)
			//set(x,y,z+i, CAVE);
		//var b = randomBlock([BLava, BCascadeSource]);
		//set(x,y,z+h, b);
		return true;
	}
	
	
	function detCaveCeilCascade(x,y,z) {
		var h = 0;
		while( get(x,y,z)==CAVE ) {
			z++;
			h++;
		}
		if( h<5 )
			return false;
			
		var blocks = randomBlockSet([
			[BLavaRock, BLava],
			[BPlantRock, BCascadeSource],
		]);
		poseLava = this.blocks[blocks[1]].k == BLava;
		
		boxCentered( 3,3,1, function(dx,dy,dz) set(x+dx, y+dy, z+dz, blocks[0]) );
		set(x,y,z, blocks[1]);
		
		elipse(rnd.random(3)+2, rnd.random(3)+2, rnd.random(3)+2, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( get(x,y,z)==ROCK || get(x,y,z)==SOIL )
				set(x,y,z, blocks[0]);
			
		});
		return true;
	}
	
	
	function detCaveBuilding(x,y,z) {
		return building(x,y,z, 5+rnd.random(10),5+rnd.random(10), 4+rnd.random(5), false);
	}
	
	
	function detCaveSphere(x,y,z) {
		var wall = randomBlockSet([
			[BAlienRock, BChampiLight],
			[BMoonRock, BMoonLight],
			[BPlantRock, BChampiLight],
			[BFrozenRock, BBlackIceLight],
			[BCoal, BCoalHot],
		]);
		var core = randomTreasure();
		var s = rnd.random(7)+4;
		elipse(s,s,s, function(dx,dy,dz) {
			set(x+dx,y+dy,z+dz, rnd.random(100)<90 ? wall[0] : wall[1]);
		});
		elipse(s-2, s-2, s-2, function(dx,dy,dz) {
			set(x+dx,y+dy,z+dz, CAVE);
		});
		while( get(x,y,z-1)==CAVE )
			z--;
		set(x,y,z, wall[0]);
		set(x,y,z+1, wall[0]);
		set(x,y,z+2, core);
		
		return true;
	}
		
	
	function detCaveHeal(x, y, z) {
		if( get(x, y, z) != CAVE || get(x,y,z-1)!=ROCK )
			return false;
		set(x, y, z, alloc(BHealPlant));
		var b = randomBlock( [BPlantSoil] );
		elipse(rnd.random(4)+2, rnd.random(4)+2, rnd.random(2)+2, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( get(x,y,z)==ROCK )
				set(x,y,z, b);
			
		});
		return true;
	}
		

	function detCaveMaterial(x,y,z) {
		var r2 = randomBlock([BRock, BMoonRock, BMarsRock, BAcidRock, BWinterRock, BFrozenRock, BCoal]);
		elipse(32,32,8, function(dx,dy,dz) {
			if( rnd.random(100)<95 && get(x+dx, y+dy, z+dz)==ROCK )
				set(x+dx, y+dy, z+dz, r2);
		});
		return true;
	}
	
	function detCaveFrozen(x,y,z) {
		initPerlin(4);
		if( z>24 )
			return false;
		var h = 16;
		var ice = alloc(BIce);
		var wall = alloc(BFrozenRock);
		elipse(32,32,h, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			var p = perlin3D(x,y,z);
			if( p>0 ) {
				if( get(x,y,z)==CAVE )
					set(x,y,z, ice);
				if( rnd.random(100)<70 && get(x,y,z)==ROCK )
					set(x,y,z, wall);
			}
		});
		return true;
	}
	
	function detCaveToxicPlants(x,y,z) {
		if( z>24 )
			return false;
		var floor = [alloc(BAcidHerb1), alloc(BAcidHerb2)];
		var ceil = alloc(BAcidHerbCeil);
		elipse(32,32,10, function(dx,dy,dz) {
			var x=x+dx, y=y+dy, z=z+dz;
			if( rnd.random(100)<60 && get(x,y,z)==CAVE && get(x,y,z+1)==ROCK )
				set(x,y,z, ceil);
			if( rnd.random(100)<85 && get(x,y,z)==CAVE && get(x,y,z-1)==ROCK )
				set(x,y,z, rnd.random(100)<55 ? floor[0] : floor[1] );
		});
		return true;
	}
	
	function detCaveCeilCharges(x,y,z) {
		if( z>24 )
			return false;
		var charge = alloc(BYellowCeil);
		var plant = randomBlock([BCavePlantCeil, BAcidHerbCeil]);
		var n = rnd.random(20)+3;
		var tries = 1000;
		var coords = [];
		while(n>0 && tries-->0) {
			var x = x+rnd.random(16)*rnd.sign();
			var y = y+rnd.random(16)*rnd.sign();
			var z = z+rnd.random(12);
			if( get(x,y,z-1)==CAVE && get(x,y,z)==CAVE && get(x,y,z+1)==ROCK ) {
				set(x,y,z, charge);
				coords.push({x:x, y:y, z:z});
				n--;
			}
		}
		for( pt in coords)
			elipse(4,4,2, function(dx,dy,dz) {
				var x=pt.x+dx, y=pt.y+dy, z=pt.z+dz;
				if( rnd.random(100)<50 && get(x,y,z)==CAVE && get(x,y,z+1)==ROCK )
					set(x,y,z, plant);
			});
			
		return true;
	}
	
	
	function randomBlockSet(a:Array<Array<BlockKind>>) {
		var s = a[rnd.random(a.length)];
		var set = [];
		for(b in s)
			set.push( alloc(b) );
		return set;
	}
	function randomBlock(a:Array<BlockKind>, ?b:Array<Int>) {
		if( b==null )
			return alloc( a[rnd.random(a.length)] );
		else {
			var i = rnd.random(a.length+b.length);
			if( i<a.length )
				return alloc(a[i]);
			else
				return b[i-a.length];
		}
	}
	
	function placeAround(b:Int, x,y,z, dx,dy,dz, checkFunc:Int->Int->Int->Bool) {
		var tries = 1000;
		while(--tries>0) {
			var tx = x + rnd.random(dx) * rnd.sign();
			var ty = y + rnd.random(dy) * rnd.sign();
			var tz = z + rnd.random(dz) * rnd.sign();
			if( checkFunc(tx,ty,tz) ) {
				set(tx,ty,tz, b);
				break;
			}
		}
	}
	
	function randomTreasure() : Int {
		return randomBlock( [BAlienTreasure, BPinkCharge, BHealPlant, BBonusMedium, BBonusLarge, BBlackLight] );
	}
	

	// ---------------------------------------------------------------- anomalias de los Treefonds (anadido del port)

	/** el volumen de x0..x1, y0..y1, z0..z1 (relativo a x, y) sin agua y con 6 bloques de roca como poco por encima */
	function hoRoomFits( x : Int, y : Int, r : Int, z0 : Int, z1 : Int ) {
		if( z0 < 3 ) return false;
		for( dy in -r...r + 1 )
			for( dx in -r...r + 1 ) {
				if( z1 + 7 >= height(x + dx, y + dy) ) return false;
				for( zz in z0...z1 + 1 )
					if( get(x + dx, y + dy, zz) == WATER ) return false;
			}
		return true;
	}

	/**
	 * Salle des piliers : une salle ronde de 32 de large et 12 de haut au sol plat (ses creux sont combles de roche ; pas de salle
	 * au-dessus d'un vide de plus de 10), une grille de piliers de 2 x 2 tous les 6 blocs, chacun avec son socle tout entier dans
	 * la salle (13 piliers), un sur deux lumineux en entier, les autres avec une bande lumineuse ; ils vont du sol au plafond
	 */
	function hoPillarHall( x : Int, y : Int, z : Int ) {
		var R = 16, H = 12;
		if( !hoRoomFits(x, y, R, z, z + H) ) return false;
		for( dy in -R...R + 1 )
			for( dx in -R...R + 1 ) {
				if( dx * dx + dy * dy > R * R ) continue;
				var d = 0;
				while( d < 11 && get(x + dx, y + dy, z - 1 - d) == CAVE ) d++;
				if( d >= 11 ) return false;
			}
		var pil = alloc(BHollowsPillar), glow = alloc(BHollowsPillarGlow), roc = alloc(BHollowsRoc);
		for( dy in -R...R + 1 )
			for( dx in -R...R + 1 ) {
				if( dx * dx + dy * dy > R * R ) continue;
				var top = H - Std.int((dx * dx + dy * dy) / (R * R) * 4);
				for( dz in 0...top )
					if( get(x + dx, y + dy, z + dz) != BEDROCK ) set(x + dx, y + dy, z + dz, CAVE);
				var zz = z - 1;
				while( get(x + dx, y + dy, zz) == CAVE ) {
					set(x + dx, y + dy, zz, ROCK);
					zz--;
				}
			}
		for( gy in -2...3 )
			for( gx in -2...3 ) {
				var ox = gx * 6, oy = gy * 6;
				var inside = true;
				for( dy in -1...3 )
					for( dx in -1...3 )
						if( (ox + dx) * (ox + dx) + (oy + dy) * (oy + dy) > (R - 1) * (R - 1) ) inside = false;
				if( !inside ) continue;
				var px = x + ox, py = y + oy;
				var lit = (gx + gy) & 1 == 0;
				for( dy in 0...2 )
					for( dx in 0...2 ) {
						var zz = z;
						while( get(px + dx, py + dy, zz) == CAVE ) {
							set(px + dx, py + dy, zz, lit || zz == z + 5 || zz == z + 6 ? glow : pil);
							zz++;
						}
					}
				for( dy in -1...3 )
					for( dx in -1...3 )
						if( (dx < 0 || dx > 1 || dy < 0 || dy > 1) && get(px + dx, py + dy, z) == CAVE ) set(px + dx, py + dy, z, roc);
			}
		return true;
	}

	/**
	 * Racinier geant : un tronc de 3 x 3 du plafond d'une salle jusqu'a la surface (a travers l'eau s'il y en a), une couronne en
	 * pic, et un rideau de racines sur 7 blocs de rayon, une sur trois lumineuse (des charges jaunes)
	 */
	function hoGiantRoot( x : Int, y : Int, z : Int ) {
		var zc = z;
		while( zc < HEIGHT - 2 && get(x, y, zc + 1) == CAVE ) zc++;
		if( zc - z + 1 < 8 ) return false;
		var h = height(x, y);
		var thick = h - 1 - zc;
		if( thick < 4 || thick > 30 ) return false;
		var trunk = alloc(BHollowsTrunk), leaves = alloc(BHollowsLeaves), roots = alloc(BHollowsRoots), glow = alloc(BHollowsRootsGlow);
		var top = h <= waterLevel ? waterLevel + 1 : h;
		for( dy in -1...2 )
			for( dx in -1...2 )
				for( zz in zc...top + 3 ) set(x + dx, y + dy, zz, trunk);
		var tt = top + 2;
		for( dy in -2...3 )
			for( dx in -2...3 ) {
				var d = dx * dx + dy * dy;
				if( d <= 8 && get(x + dx, y + dy, tt) == EMPTY ) set(x + dx, y + dy, tt, leaves);
				if( d <= 4 && get(x + dx, y + dy, tt + 1) == EMPTY ) set(x + dx, y + dy, tt + 1, leaves);
				if( d <= 1 && get(x + dx, y + dy, tt + 2) == EMPTY ) set(x + dx, y + dy, tt + 2, leaves);
			}
		for( k in 3...6 ) set(x, y, tt + k, leaves);
		for( dy in -7...8 )
			for( dx in -7...8 ) {
				var d = Math.sqrt(dx * dx + dy * dy);
				if( d > 7.5 || (dx >= -1 && dx <= 1 && dy >= -1 && dy <= 1) ) continue;
				if( rnd.rand() > 0.9 - d / 8 * 0.5 ) continue;
				var rx = x + dx, ry = y + dy, zt = -1;
				for( zz in zc - 4...zc + 4 )
					if( get(rx, ry, zz) == CAVE && isSolidAt(rx, ry, zz + 1) ) zt = zz;
				if( zt < 0 ) continue;
				var floor = 0;
				while( floor < 30 && get(rx, ry, zt - floor) == CAVE ) floor++;
				var len = 3 + rnd.random(8);
				if( len > floor - 3 ) len = floor - 3;
				var lit = rnd.random(3) == 0;
				for( k in 0...len ) set(rx, ry, zt - k, lit && k == len - 1 ? glow : roots);
			}
		return true;
	}

	/**
	 * Faille d'etherium : une crevasse etroite (3 de large, 13 de long, 9 de profondeur) ouverte dans le sol d'une grotte et
	 * creusee dans la roche pleine, ses parois en roche a etherium des Treefonds (jamais les fragments des autres planetes), un
	 * etherium pur au fond
	 */
	function hoEtheriumRift( x : Int, y : Int, z : Int ) {
		if( !hoRoomFits(x, y, 7, z - 9, z) ) return false;
		var alongX = rnd.random(2) == 0;
		inline function at( a : Int, b : Int ) return alongX ? [x + a, y + b] : [x + b, y + a];
		// les trois quarts de la fente au moins dans la roche : sinon elle se perd dans une autre grotte
		var rock = 0, all = 0;
		elipse(6.5, 1.5, 4.5, function(da, db, dz) {
			var p = at(da, db);
			all++;
			if( get(p[0], p[1], z - 4 + dz) == ROCK ) rock++;
		});
		if( rock * 4 < all * 3 ) return false;
		var eth = alloc(BHollowsRockEtherium), pure = alloc(BBlueCrystalDense);
		elipse(6.5, 1.5, 4.5, function(da, db, dz) {
			var p = at(da, db);
			var c = get(p[0], p[1], z - 4 + dz);
			if( c != BEDROCK && c != WATER ) set(p[0], p[1], z - 4 + dz, CAVE);
		});
		elipse(7.5, 2.5, 5.5, function(da, db, dz) {
			var p = at(da, db), zz = z - 4 + dz;
			if( get(p[0], p[1], zz) != ROCK || !around(p[0], p[1], zz, CAVE) ) return;
			var r = rnd.random(100);
			if( r < 60 ) set(p[0], p[1], zz, eth);
		});
		var z0 = z - 1;
		while( z0 > 2 && get(x, y, z0 - 1) == CAVE ) z0--;
		set(x, y, z0 - 1, pure);
		return true;
	}

	/**
	 * Foret de stalactites : sur 7 blocs de rayon, plus d'une case sur deux du plafond et du sol herissee de concretions (elles
	 * blessent), un gros cristal d'hexalite au centre
	 */
	function hoSpikeForest( x : Int, y : Int, z : Int ) {
		var zc = z;
		while( zc < HEIGHT - 2 && get(x, y, zc + 1) == CAVE ) zc++;
		if( zc - z + 1 < 6 ) return false;
		var tite = [alloc(BHollowsStalactite), alloc(BHollowsStalactite2)], mite = [alloc(BHollowsStalagmite), alloc(BHollowsStalagmite2)];
		for( dy in -7...8 )
			for( dx in -7...8 ) {
				if( dx * dx + dy * dy > 56 || (dx * dx + dy * dy <= 2) ) continue;
				var px = x + dx, py = y + dy;
				for( zz in z - 3...zc + 4 ) {
					if( get(px, py, zz) != CAVE ) continue;
					if( isSolidAt(px, py, zz - 1) && get(px, py, zz + 1) == CAVE && rnd.random(100) < 55 ) set(px, py, zz, mite[rnd.random(2)]);
					else if( isSolidAt(px, py, zz + 1) && get(px, py, zz - 1) == CAVE && rnd.random(100) < 55 ) set(px, py, zz, tite[rnd.random(2)]);
				}
			}
		set(x, y, z, alloc(BBonusLarge));
		return true;
	}

}
