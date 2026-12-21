typedef PlanetInfos = {
	var id : Null<Int>;
	var biome : BiomeKind;
	var size : Int;
	var seed : Int;
	var waterLevel : Int;
	var waterTotal : Int;
	var waterFlood : Int;
}

enum BlockType {
	BTInvisible;
	BTAlpha;
	BTTransp;
	BTModel;
	BTModel2Side;
	BTModelMultiTex;
	BTSprite;
	BTWater; // before full
	BTReduced; // don't let light pass (for roofs)
	BTExtended;
	BTFull; // last
}

enum BlockKind {
	BEmpty;
	BBedrock;
	BWater;
	BSoil;
	BSoilCover;
	BRock;
	BWood;
	BGreenLeaves;
	BYellowCrystalLight;
	BAutumnHerbs1;
	BAutumnHerbs2;
	BPinkFlower;
	BChampiLight;
	BAutumnStraw;
	BVines;
	BVinesY;
	BTreeHerbs;
	BCactus;
	BLamp;
	BYellowCrystalDense;
	BYellowCharge;
	BBackPack;
	BWoodPlank;
	BBrokenRock;
	BHardRock;
	BMinAluminium;
	BCactusBase;
	BCactusFlower;
	BBlueCrystalLight;
	BBlueCrystalDense;
	BBlueCharge;
	BRockWall;
	BWoodWindow;
	BWoodWindowY;
	BWoodPlate;
	BVineColumn;
	BRockWallSquare;
	BTest;
	BHardRockColumn;
	BWoodColumn;
	BHardRockWall;
	BWoodScrew;
	BLeavesCurtain;
	BLeavesCurtainY;
	BRawRed;
	BShedWall;
	BShedGround;
	BShedLight;
	BShipHull;
	BShipEngine;
	BShipGlass;
	BShipDoor;
	BShipDoorY;
	BShipDoorOpen;
	BShipDoorYOpen;
	BShipPlate;
	BShipWire;
	BShipComputer;
	BShipTubes;
	BShipGlass2;
	BShipEntry;
	BCrafter;
	BCrafterComputer;
	BShipLight;
	BShedGroundArrow;
	BShedWallColumn;
	BShedGlass;
	BShedWallLight;
	BAluminium;
	BGlass;
	BLight;
	BPurpleLeaves;
	BBrownLeaves;
	BPinkLeaves;
	BMoonSoil;
	BMoonSoilCover;
	BMoonRock;
	BMoonSand;
	BMoonLight;
	BMoonLightDead;
	BMoonLightColumn;
	BDarkWater;
	BMoonRockColumn;
	BMoonBrokenRock;
	BStainEmpty;
	BStainPurple;
	BStainRed;
	BRaw;
	BRawPurple;
	BMoonHerbs1;
	BMoonHerbs2;
	BAcidWood;
	BAcidWoodHole;
	BAcidWoodBubble;
	BAcidSoil;
	BAcidSoilCover;
	BAcidRock;
	BAcidWater;
	BAcidLeaves;
	BAcidLeavesBubble;
	BAcidLeaves2;
	BAcidLeaves2Bubble;
	BAcidMush;
	BAcidFruit;
	BAcidTreeSap;
	BFreezer;
	BIce;
	BCascadeSource;
	BCascadeFall;
	BCascadeFall2;
	BCascadeFall3;
	BCascadeFall4;
	BYellowPlant;
	BBluePlant;
	BWinterWater;
	BWinterSoil;
	BWinterSoilCover;
	BWinterRock;
	BWinterBrokenRock;
	BWinterHidden;
	BWinterFlowerDeleted;
	BWinterLeaves;
	BWinterLeavesCover;
	BWinterHerb1;
	BWinterHerb2;
	BWinterHerb3;
	BWinterWood;
	BBlackIce;
	BBlackIceLight;
	BIceStalactite1;
	BIceStalactite2;
	BBlackLight;
	BMarsSoil;
	BMarsSoil2;
	BMarsRock;
	BMarsCraterRock;
	BMarsBlueRock;
	BMarsHardRock;
	BMarsRockFossil;
	BMarsQuickSand;
	BMarsCactus;
	BMarsCactusFossil;
	BMarsCactusFlower;
	BPinkCharge;
	BMarsHerb1;
	BMarsHerb2;
	BMarsHerb3;
	BAlienRock;
	BArtiBomb;
	BBigMushTrunk;
	BBigMushHead;
	BJumper;
	BLava;
	BLava2;
	BLava3;
	BLava4;
	BLava5;
	BLavaRock;
	BChest;
	BAlienTreasure;
	BCamera;
	BMush;
	BCoral1;
	BCoral2;
	BFrozenRock;
	BCoal;
	BCoalHot;
	BPlantSoil;
	BHighHerb1;
	BHighHerb2;
	BHighHerb3;
	BHighHerb4;
	BHighHerb5;
	BHighHerb6;
	BFreezerPlant;
	BMiningGenerator;
	BStainWhite;
	BRawWhite;
	BStainOrange;
	BRawOrange;
	BStainGreen;
	BRawGreen;
	BMarsWall;
	BWinterWall;
	BAcidWall;
	BPlantRock;
	BAcidHerb1;
	BAcidHerb2;
	BAcidHerbCeil;
	BHealPlant;
	BYellowCeil;
	BCavePlantCeil;
	BBonusSmall;
	BBonusMedium;
	BBonusLarge;
	BBonusCharge;
	BBonusMediumRemain;
	BBonusHerb1;
	BBonusHerb2;
	BMinIron;
	BIron;
	BIronFence;
	BIronFenceY;
	BIronLight;
	BShipGlassBlack;
	BShiningWoodPlank;
	BHealBox;
	BCircuit;
	// anadidos del port: bloques de la nave nodriza (texturas generadas en port/game/Atlas.hx)
	BMotherHull;
	BMotherPanel;
	BMotherDark;
	BMotherField;
	BMotherYellow;
	BMotherBlack;
	// anadidos del port: los 77 kubes de Kube (Motion Twin, 2010), bloques enteros con el nombre que tenian en Kube
	// (WebGamesArchives, Muxxu/Kube/client2/blocks.ods). Texturas en las filas 40 y 41 del atlas; sus .kube en port/kubes
	BKubeFixed;
	BKubeWater;
	BKubeSoilTree;
	BKubeSoilTree1;
	BKubeSoilTree2;
	BKubeAutumnTree;
	BKubeAutumnTree1;
	BKubeAutumnTree2;
	BKubeHighTree;
	BKubeHighTree1;
	BKubeHighTree2;
	BKubeHighTree3;
	BKubeClouds;
	BKubeClouds1;
	BKubeClouds2;
	BKubeSphereTree;
	BKubeSphereTree1;
	BKubeLargeTree;
	BKubeLargeTree1;
	BKubeLargeTree2;
	BKubeSnowSapin;
	BKubeSnowSapin1;
	BKubeSnowSapin2;
	BKubeJungle;
	BKubeJungle1;
	BKubeJungle2;
	BKubeJungle3;
	BKubeCaverns;
	BKubeCaverns1;
	BKubeCaverns2;
	BKubeField;
	BKubeField1;
	BKubeField2;
	BKubeSwamp;
	BKubeSwamp1;
	BKubeSwamp2;
	BKubeSwamp3;
	BKubeSoilPeaks;
	BKubeSoilPeaks1;
	BKubePilarPlain;
	BKubePilarPlain1;
	BKubePilarPlain2;
	BKubeFlowerPlain;
	BKubeFlowerPlain1;
	BKubeFlowerPlain2;
	BKubeFlowerPlain3;
	BKubeSavana;
	BKubeSavana1;
	BKubeSavana2;
	BKubeSavana3;
	BKubeDesert;
	BKubeDesert1;
	BKubeFruit;
	BKubeLava;
	BKubeDolpart;
	BKubeDolmen;
	BKubeFlying;
	BKubeFlying1;
	BKubeFlying2;
	BKubeKoala;
	BKubeInvisible;
	BKubeAmethyste;
	BKubeEmeraude;
	BKubeRubis;
	BKubeSaphir;
	BKubeFog;
	BKubeShade;
	BKubeLight;
	BKubeGold;
	BKubeMessage;
	BKubeTeleport;
	BKubeJump;
	BKubeChest;
	BKubeMulticol;
	BKubeMtwin;
	BKubeCrate;
	BKubeNoel;
	// anadidos del port, al final para no mover los numeros guardados en las partidas
	BRockColumn;
	BHardRockWallSquare;
	BAcidWallSquare;
	BWinterWallSquare;
	// lo que ensena el sintetizador antes de fabricar una receta al azar (CraftRule.random): un kube con un "?" sobre las cuatro
	// gemas. No se puede tener: ni en la paleta, ni en la tienda, ni en la base de datos (kubindex.json hidden)
	BKubeMystery;
	// vitres blindees tenidas con una gema en el sintetizador (vitre blindee y, encima, un rubis, un saphir, una emeraude o una
	// amethyste): como la tenida (BShipGlassBlack), pero mas claras y sin desvelar lo invisible. Texturas de Atlas.gemGlassTiles
	BShipGlassRed;
	BShipGlassBlue;
	BShipGlassGreen;
	BShipGlassPink;
	// pared invisible de la tienda del robot comerciante de la nave nodriza (Mothership.shop): se choca con ella pero no se ve ni
	// se apunta (BFNoPick: el puntero y el laser la atraviesan). Sin precio y kubindex.json hidden
	BShopBarrier;
	// kubes del editor de kubes puestos en una partida creativa (EditorKubes): todos comparten este BlockKind y cada uno tiene sus
	// bloques al final de Block.all, despues de los de este enum (este no se pone nunca). Sin precio ni ficha en la Base de datos ESCorp
	BKubeEditor;
	// anadidos del port: los 16 tableaux de CroqueMotel (Motion Twin), colgados de una pared (BFOnWall, Painting): cada uno son 4
	// bloques, el de la paleta y sus giros (Turn1..3). Imagenes de WebGamesArchives, Muxxu/Hotel/flash/gfx/sceneries (paintXl_01..06,
	// marco dorado; paint_01..10, marco naranja). Texturas en la fila 43 del atlas; sus .kube en port/kubes
	BKubePaintingYellowFlowers;
	BKubePaintingYellowFlowersTurn1;
	BKubePaintingYellowFlowersTurn2;
	BKubePaintingYellowFlowersTurn3;
	BKubePaintingSculpture;
	BKubePaintingSculptureTurn1;
	BKubePaintingSculptureTurn2;
	BKubePaintingSculptureTurn3;
	BKubePaintingBush;
	BKubePaintingBushTurn1;
	BKubePaintingBushTurn2;
	BKubePaintingBushTurn3;
	BKubePaintingPottedPlant;
	BKubePaintingPottedPlantTurn1;
	BKubePaintingPottedPlantTurn2;
	BKubePaintingPottedPlantTurn3;
	BKubePaintingFlowerVase;
	BKubePaintingFlowerVaseTurn1;
	BKubePaintingFlowerVaseTurn2;
	BKubePaintingFlowerVaseTurn3;
	BKubePaintingFruitBasket;
	BKubePaintingFruitBasketTurn1;
	BKubePaintingFruitBasketTurn2;
	BKubePaintingFruitBasketTurn3;
	BKubePaintingHouse;
	BKubePaintingHouseTurn1;
	BKubePaintingHouseTurn2;
	BKubePaintingHouseTurn3;
	BKubePaintingBeach;
	BKubePaintingBeachTurn1;
	BKubePaintingBeachTurn2;
	BKubePaintingBeachTurn3;
	BKubePaintingPyramid;
	BKubePaintingPyramidTurn1;
	BKubePaintingPyramidTurn2;
	BKubePaintingPyramidTurn3;
	BKubePaintingAlley;
	BKubePaintingAlleyTurn1;
	BKubePaintingAlleyTurn2;
	BKubePaintingAlleyTurn3;
	BKubePaintingShipwreck;
	BKubePaintingShipwreckTurn1;
	BKubePaintingShipwreckTurn2;
	BKubePaintingShipwreckTurn3;
	BKubePaintingMeadow;
	BKubePaintingMeadowTurn1;
	BKubePaintingMeadowTurn2;
	BKubePaintingMeadowTurn3;
	BKubePaintingMoonlight;
	BKubePaintingMoonlightTurn1;
	BKubePaintingMoonlightTurn2;
	BKubePaintingMoonlightTurn3;
	BKubePortraitMan;
	BKubePortraitManTurn1;
	BKubePortraitManTurn2;
	BKubePortraitManTurn3;
	BKubePaintingTree;
	BKubePaintingTreeTurn1;
	BKubePaintingTreeTurn2;
	BKubePaintingTreeTurn3;
	BKubePortraitWoman;
	BKubePortraitWomanTurn1;
	BKubePortraitWomanTurn2;
	BKubePortraitWomanTurn3;
	BChristmasLeaves;
	BChristmasLeavesCover;
	BHeater;
	BAcidHerbBox;
	BGlassBoxHighHerb1;
	BGlassBoxHighHerb3;
	BGlassBoxHighHerb5;
	BGlassBoxAcidHerb1;
	BGlassBoxAcidHerbCeil;
	BGlassBoxHealPlant;
	BGlassBoxCavePlantCeil;
	// anadidos del port: escaleras (BFStair, Stair), cada una son 4 bloques, el de la paleta y sus giros (Turn1..3). Se fabrican con
	// 3 bloques de su material (2 abajo y 1 encima de uno de ellos) y dan 2; tienen las texturas del muro de ese material
	BWoodStairs;
	BWoodStairsTurn1;
	BWoodStairsTurn2;
	BWoodStairsTurn3;
	BRockStairs;
	BRockStairsTurn1;
	BRockStairsTurn2;
	BRockStairsTurn3;
	BHardRockStairs;
	BHardRockStairsTurn1;
	BHardRockStairsTurn2;
	BHardRockStairsTurn3;
	BShipHullStairs;
	BShipHullStairsTurn1;
	BShipHullStairsTurn2;
	BShipHullStairsTurn3;
	BWinterStairs;
	BWinterStairsTurn1;
	BWinterStairsTurn2;
	BWinterStairsTurn3;
	BAcidStairs;
	BAcidStairsTurn1;
	BAcidStairsTurn2;
	BAcidStairsTurn3;
	BMarsStairs;
	BMarsStairsTurn1;
	BMarsStairsTurn2;
	BMarsStairsTurn3;
	// anadidos del port: el panneau en bois (BFSign, Sign), 8 bloques seguidos: 4 colgados de una pared (como los tableaux) y 4
	// sobre un pie, cada uno girado un cuarto de vuelta. El inventario solo lleva el primero; los demas salen al ponerlo
	BWoodSign;
	BWoodSignTurn1;
	BWoodSignTurn2;
	BWoodSignTurn3;
	BWoodSignPost;
	BWoodSignPostTurn1;
	BWoodSignPostTurn2;
	BWoodSignPostTurn3;
}

enum BlockModel {
	MCross;
	MPlanX;
	MPlanY;
	MPlanZ;
	MHalf;
	MMini;
	MMiniTop;
	MColumn;
	MBigColumn;
	MPipeX;
	MPipeY;
	MDoorOpenX;
	MDoorOpenY;
	MCrossSquare;
	MCrossPyramid;
	MCrossBox;
}

enum BlockFace {
	None;
	Up;
	Down;
	UpDown;
	LeftRight;
}

enum Where {
	WEverywhere;
	WInShip;
	WOnPlanet;
}


enum TriggerEffect {
	TCustom;
	TMiningSpeed;
}

enum BlockFlag {
	BFLiquid;
	BFNoCollide;
	BFNoPick;
	BFCoverable;
	BFDetail;
	BFFlip;
	BFNoDrop;
	BFNoShade;
	BFCantPut;
	BFLight( pow : Float, ?falloff : Float );
	BFModel( m : BlockModel );
	BFAnchor( face : BlockFace );
	BFMagnet( face : BlockFace );
	BFDrop( b : BlockKind, ?count : Int );
	BFCharge( c : ChargeKind );
	BFAlpha( v : Float );
	BFSize( x : Float, y : Float, z : Float, x2 : Float, y2 : Float, z2 : Float );
	BFToggle( b : BlockKind );
	BFTextures( a : Array<Int> );
	BFActivable( w : Where );
	BFColor( v : Int, ?alpha : Float );
	BFDamage( v : Float );
	BFSlippy;
	BFTransform( b : BlockKind, ?proba : Float );
	BFPropagate( b : BlockKind );
	BFFallCopy;
	BFIsLava;
	BFDropChance(pctChance:Int); // random(100)<chance
	BFHeal( v : Float );
	BFJump( pow : Float );
	BFTrack( t : TriggerEffect, dist : Int );
	BFNoOptimize;
	BFContainer( size : Int );
	// anadido del port: cubo de cristal con esa planta dentro (BTAlpha): World y IconMesh dibujan el modelo de la planta, con su
	// textura, dentro del cristal; no cura ni hace dano
	BFInBox( plant : BlockKind );
	// anadido del port: la textura corre por su casilla, como el agua y la lava de Kube (pixeles de la casilla por segundo, ver World.TileScroll)
	BFScroll( speed : Float );
	// anadido del port: tableau colgado de una pared (Painting). Son 4 bloques seguidos, uno por pared; turn = cuartos de vuelta
	// desde el primero, que tiene la pared detras en +y (0: pared en +y, 1: en -x, 2: en -y, 3: en +x). BFSize: la placa en la celda
	BFOnWall( turn : Int );
	// anadido del port: escalera (Stair). Son 4 bloques seguidos; turn = cuartos de vuelta desde el primero, que tiene la parte alta
	// (el respaldo) en +y y el escalon en -y (0: respaldo en +y, 1: en -x, 2: en -y, 3: en +x, como BFOnWall)
	BFStair( turn : Int );
	// anadido del port: panneau en bois (Sign). Son 8 bloques seguidos; turn = 0..3 colgado de una pared (lleva tambien BFOnWall(turn))
	// y 4..7 sobre un pie, con la tabla de cara al lado contrario de WALL_DX/WALL_DY[turn - 4] (su espalda ahi, como la pared)
	BFSign( turn : Int );
}

typedef BlockData = {
	var id : BlockKind;
	var type : BlockType;
	var texture : Array<Int>;
	var texUp : Array<Int>;
	var texDown : Array<Int>;
	var shadeX : Null<Float>;
	var shadeY : Null<Float>;
	var shadeUp : Null<Float>;
	var shadeDown : Null<Float>;
	var power : Null<Float>;
	var weight : Null<Float>;
	@:sep("+")
	var flags : Array<BlockFlag>;
	var matter : Null<BlockKind>;
	var name : Null<String>;
	var basePrice : Null<Int>;
	/**
	 * anadido del port: familia de minado del bloque (DataGen.FAMILIES): su dureza y la carga que pide. Opcional: sin ella el bloque
	 * sigue a su bloque principal (Block.getMain: giros de escaleras y cuadros, tierra con hierba, puertas abiertas) o, si no, es
	 * FStandard. power sigue siendo la excepcion del bloque (gana a la familia). Ver Block.resolveMining
	 */
	@:optional var family : Null<FamilyKind>;
}

@:native('_BK')
enum BiomeKind {
	BITest;
	BIAutumn;
	BIMoon;
	BIShed;
	BIAcidForest;
	BIWinterPeaks;
	BIMars;
	// añadidos del port: un bioma por tipo de cometa (Comets, CometGenerator); nunca salen al azar como planeta
	BICometCinder;
}

typedef BiomeData = {
	var id : BiomeKind;
	var sunPower : Float;
	var sunFalloff : Null<Float>;
	var fog : Array<Int>;
	var fogPower : Float;
	var water : BlockKind;
	var soils : Array<BlockKind>;
	var exploreColors : Array<Int>;
	var proba : Int;
	var startThrough : Array<BlockKind>;
}

@:native('_CK')
enum ChargeKind {
	CYellow;
	CBlue;
	CPink;
	CBonus;
}

typedef ChargeData = {
	var id : ChargeKind;
	var max : Int;
}

/**
 * Familias de minado (anadido del port): lo que un bloque tarda en romperse y la carga que pide, en una sola tabla (DataGen.FAMILIES).
 * Antes cada bloque llevaba su power y la carga salia de ChargeData.effects por su matter, que sirve a otras cosas (Kubindex, casco de la nave).
 * Para anadir una familia: un valor aqui, una linea en DataGen.FAMILIES (en este mismo orden) y family : <valor> en los bloques.
 */
@:native('_FK')
enum FamilyKind {
	FBedrock;
	FStandard;
	FKube;
	FHerb;
	FDecor;
	FIce;
	FLeaves;
	FGlass;
	FHexalite;
	FDebris;
	FSoil;
	FCactus;
	FWood;
	FWoodwork;
	FRaw;
	FShipHull;
	FShed;
	FMetal;
	FDevice;
	FRock;
	FRockBroken;
	FRockCut;
	FRockCutBiome;
	FCrystal;
	FHardRock;
	FHardRockCut;
	FAlienRock;
	FOre;
	FBlackHeart;
}

typedef FamilyData = {
	var id : FamilyKind;
	/** nombre en frances (herramientas, tabla de ajuste) */
	var name : String;
	/** dureza sin bonus (el power de antes): un bloque se rompe en power x 1.25 s (HeroStats.mineSeconds); <= 0: no se rompe nunca */
	var power : Float;
	/** carga que hace falta para romperla (PRequireCharge); null = ninguna */
	var charge : Null<ChargeKind>;
	/** multiplicador de la velocidad con esa carga (el CEFast de antes); null = 1, sin aceleracion */
	@:optional var chargeSpeed : Null<Float>;
}

enum CraftSchema {
	CSSingle( b : BlockKind );
	CSBase( b : BlockKind, size : Int );
	CSLine( b : BlockKind, len : Int );
}

typedef CraftRule = {
	var id : Int;
	@:sep("+")
	var schema : Array<CraftSchema>;
	var out : BlockKind;
	var count : Null<Int>;
	/** segundo resultado (anadido del port: el ojo de Grozarb da lumine y planchas) y cuantos da; null = ninguno */
	@:optional var extra : Null<BlockKind>;
	@:optional var extraCount : Null<Int>;
	/**
	 * resultado al azar (anadido del port: el Cofre de Kube da una de las cuatro gemas): uno de estos, todos con la misma
	 * probabilidad, count veces; out es solo lo que ensena el sintetizador antes de fabricar (BKubeMystery). null = fijo
	 */
	@:optional var random : Null<Array<BlockKind>>;
	/**
	 * anadido del port (recetas de los kubes del editor, KubeRecipes): el bloque de cada capa de schema y el del resultado por su
	 * indice en Block.all, porque todos los kubes del editor llevan el mismo BlockKind (BKubeEditor). null = el de su BlockKind
	 */
	@:optional var layerBlocks : Null<Array<Int>>;
	@:optional var outBlock : Null<Int>;
}

class Data {
	static var BLOCKS = DataGen.BLOCKS;
	static var BIOMES = DataGen.BIOMES;
	static var CHARGES = DataGen.CHARGES;
	static var FAMILIES = DataGen.FAMILIES;
	
	public static function getAllCharges() return CHARGES;
	public static function getAllFamilies() return FAMILIES;
	public static function getFamily( f : FamilyKind ) return FAMILIES[Type.enumIndex(f)];
	public static function getBiome( b : BiomeKind ) return BIOMES[Type.enumIndex(b)];
	public static function getCharge( c : ChargeKind ) return CHARGES[Type.enumIndex(c)];
	public static function getBlocksData() return BLOCKS;
	public static function getBiomesData() return BIOMES;
	
	//blocs that can be consideredas trivial to find, serves for base escorp contracts
	public static var 		BASIC_BLOCKS = [BSoil,BWood,BAluminium, BWinterSoil,BMarsSoil];
	
	
	#if flash
	public static var TEXTURE : flash.display.BitmapData;
	#end

	#if neko
	static var _ = Config;
	static function getCacheFile(file) return neko.Web.getCwd() + "../com/" + file
	
	public static var RANDOM_TEXT =
	{
		var f = neko.io.File.read(Config.TPL + "random.xml", true);
		var rd = mt.data.RandomText.load( f.readAll().toString() );
		f.close;
		f = null;
		rd;
	}
	
	#end
	
	public static var CRAFT = {
		var c = DataGen.CRAFT;
		for( r in c )
			if( r.count == null ) r.count = 1;
		c.sort(function(r1, r2) return r1.id - r2.id);
		c;
	}

	/**
	 * lo que da una receta: su resultado y, si lo tiene, el segundo (extra), con cuantos de cada uno. Si es al azar, cada uno
	 * de los que puede dar (cada vez sale uno solo: craftRoll)
	 */
	public static function craftOutputs( r : CraftRule ) : Array<{ b : Block, n : Int }> {
		if( r.random != null ) return [for( k in r.random ) { b : Block.get(k), n : r.count == null ? 1 : r.count }];
		var l = [{ b : craftOut(r), n : r.count == null ? 1 : r.count }];
		if( r.extra != null ) l.push({ b : Block.get(r.extra), n : r.extraCount == null ? 1 : r.extraCount });
		return l;
	}

	/** lo que sale al fabricar una vez la receta: craftOutputs o, si es al azar, uno de sus resultados */
	public static function craftRoll( r : CraftRule ) : Array<{ b : Block, n : Int }> {
		if( r.random == null ) return craftOutputs(r);
		return [{ b : Block.get(r.random[Std.random(r.random.length)]), n : r.count == null ? 1 : r.count }];
	}

	/**
	 * Recetas de los kubes del editor cargados (anadido del port, KubeRecipes): van detras de las del juego, con numeros desde
	 * KubeRecipes.ID_BASE. Cambian con los kubes de la partida (o del servidor).
	 */
	public static var EDITOR_CRAFT : Array<CraftRule> = [];

	/** las recetas del juego y las de los kubes del editor */
	public static function allCraft() : Array<CraftRule> return EDITOR_CRAFT.length == 0 ? CRAFT : CRAFT.concat(EDITOR_CRAFT);

	/** el bloque de la capa i de la receta (el de su BlockKind, o el kube del editor de layerBlocks) */
	public static function craftLayer( r : CraftRule, i : Int ) : Block {
		if( r.layerBlocks != null ) return Block.all[r.layerBlocks[i]];
		return Block.get(switch( r.schema[i] ) { case CSSingle(b), CSBase(b, _), CSLine(b, _): b; });
	}

	/** cuantos bloques pide la capa i y en que forma: 0 uno solo, 1 una linea, 2 un cuadrado; size = su lado */
	public static function craftLayerShape( r : CraftRule, i : Int ) : { shape : Int, size : Int, n : Int } {
		return switch( r.schema[i] ) {
			case CSSingle(_): { shape : 0, size : 1, n : 1 };
			case CSLine(_, l): { shape : 1, size : l, n : l };
			case CSBase(_, s): { shape : 2, size : s, n : s * s };
		}
	}

	/** el bloque que da la receta (el de out, o el kube del editor de outBlock) */
	public static function craftOut( r : CraftRule ) : Block return r.outBlock != null ? Block.all[r.outBlock] : Block.get(r.out);
}

class Const {

	public static inline var FBITS = 4;
	public static inline var PREC = 1 << FBITS;
	public static inline var POWER = 10000;

	public static inline var BITS = 7;
	public static inline var ZBITS = 7;

	public static inline var MASK = (1 << BITS) - 1;
	public static inline var ZMASK = (1 << ZBITS) - 1;

	public static inline var SIZE = 1 << BITS;
	public static inline var ZSIZE = 1 << ZBITS;
	public static inline var TSIZE = SIZE * SIZE * ZSIZE;

	public static inline var Z = 0;
	public static inline var X = ZBITS;
	public static inline var Y = ZBITS + BITS;
	public static inline var DX = 1 << X;
	public static inline var DY = 1 << Y;
	public static inline var DZ = 1 << Z;

	public static inline var BLOCK_POWER = Std.int(POWER / 125);
	public static inline var SAVE_DIST = 15;

	public static inline var SHIP_Z = 130;
	//public static var DEFAULT_SHIP = haxe.Unserializer.run("s136:eNrt1zsOgCAMAFAO4MLCOdC4mOj9ryUDIw4kKia%160kDG3KJ8YpAMDPpc48Y:vCN:uSSzBOu:5HXdOvu8xd9d%b9U81kxu7bJf9WpyTj89LDmsJ8zLyflFn7zH8XwDgHSf5Ogao");
	public static var DEFAULT_SHIP = haxe.Unserializer.run(
		/* DUCK-01 */ "s207:eNrtl0EKgCAQAH1AFy89oBds0qGg8v%:SshTuaQRVDIj7GGThB22TWsbAwCfo6MEeIFsWnz9yIvHy2tIXKm8O%VbZffVCVBanyU%y82LGc0aYp:0e2ZW3mNuGK7Viiuo:6K4lBiPXz4X811iv0:6nVRfrmgG1tkvovaFVs895vaL0C8Pz5chLOYL:2PA:YX7PuAFAL7IBuaqEt4"
		///* TEST */ "s208:eNrtlzsOgCAQRDmADQ0H8ARILDQRvf%ttKBSJgKNn7xHYrHZrMkMy4K1nQGA19EjAb5AMQ6:PuTLhi%P4dPKxcMl7kT23R9AMQh9YtKuNO7NZFbhY67%IuqYBof:2hehQv8o9rpP3:PJF1K8z%RvWR9n6VeomoH:7Bcv%0LpqfLr6tMvrfNlPBbzhfsY8H7hvQ:4AgBvZAcFWRLe"
		///* TRAILER */ "s287:eNrtl0EOwiAQRecAbrrpATzBlBiDidr730qSqolhRhhKI8X:STePZkJ4mUKH4UANhsmFJ6anMGLu6RxG:vtafaTMy:U5F3uROSuc6AIvVfvlmxdv8IJ%gZeerCxD2ufZ6GUW68j19xOvrN:OnZFb6rNy7tPOdz:lhTO:D3X4%ObTyvrL%vv04jbb:zSv4aXPc6TECyn9VcKnDzcvfsxeD7xs48XC0S9lXuKb0U3ko8LhJX3:sXrxdM:2QlW98B950X21xrnbm7L9n7AtjiAIgvwqD:l:NSw"
		/* BASIC */ //"s140:eNrt1jEKgDAQRNEcwCY3We2E6P2PJfauEIwW8n455Xwm2VqnAgD4hFABL%CFF7ziJRI3o3LcMScGtmQ1WR5pHmVR87BljPOyXnqJzvezN::rXs5s7%i:2Yv:xT0GXsALL%DlAQc:9A3e"
	);
	
	public static function shipSpeed( engines : Int, weight : Float ) {
		return Std.int(engines * 1000 / weight) / 100;
	}
	
	public static inline function addr(x, y, z) {
		return (x << X) | (y << Y) | (z << Z);
	}

	public static inline function quickHash(x, y, z) {
		var a = x ^ (y << 10) ^ (z << 20);
		a ^= (a << 7) & 0x2b5b2500;
		a ^= (a << 15) & 0x1b8b0000;
		a ^= a >>> 16;
		a &= 0x3FFFFFFF;
		return a;
	}

	public static inline var STORAGE_PRICE = 100;
	public static inline var AUTO_STORAGE  = true;
}
