/**
 * Nombres del sector, los sistemas y los planetas del mapa de estrellas (anadido del port). Antes eran los mismos en todas las
 * partidas (12 nombres fijos por numero de sistema); ahora salen de la semilla del sector: cambian de un universo a otro, son
 * siempre los mismos para una semilla (no se guardan: el mapa se rehace igual al cargar, y servidor y clientes multijugador
 * los calculan igual) y no se repiten en un sector.
 *
 * - Sector: una constelacion (CONSTELLATIONS, su nombre latino): "Secteur Lyra".
 * - Sistema: una estrella con nombre propio griego o latino (STARS), o una designacion de Bayer con la constelacion del sector,
 *   letra griega en el idioma actual (GREEK) y genitivo latino: "Système Epsilon Lyrae".
 * - Planeta: su estrella y su orbita en numeros romanos ("Epsilon Lyrae III"), o un nombre de la mitologia griega o romana
 *   (MYTHS), solo o con un epiteto latino (EPITHETS): "Thalassa", "Hyperion Borealis".
 *
 * Las tablas se pueden retocar a mano: solo ASCII o Latin-1 (la fuente, Pixel Operator), los nombres propios iguales en los tres
 * idiomas, ningun nombre en dos tablas y nada largo (el mapa los centra bajo cada sistema). El orden de las tablas no importa,
 * y anadir o quitar un nombre solo cambia, en los universos que ya existen (los nombres no se guardan), los sistemas o planetas
 * que lo llevaban o que lo sacan. headless/NameTest.hx comprueba las tablas y los nombres.
 */
class StarNames {

	/** las 88 constelaciones menos las 8 de genitivo mas largo (Camelopardalis, Coronae Borealis...): [nominativo, genitivo] */
	public static var CONSTELLATIONS = [
		["Andromeda", "Andromedae"], ["Antlia", "Antliae"], ["Apus", "Apodis"], ["Aquarius", "Aquarii"], ["Aquila", "Aquilae"],
		["Ara", "Arae"], ["Aries", "Arietis"], ["Auriga", "Aurigae"], ["Bootes", "Bootis"], ["Caelum", "Caeli"],
		["Cancer", "Cancri"], ["Canis Major", "Canis Majoris"], ["Canis Minor", "Canis Minoris"], ["Capricornus", "Capricorni"],
		["Carina", "Carinae"], ["Cassiopeia", "Cassiopeiae"], ["Centaurus", "Centauri"], ["Cepheus", "Cephei"], ["Cetus", "Ceti"],
		["Chamaeleon", "Chamaeleontis"], ["Circinus", "Circini"], ["Columba", "Columbae"], ["Corvus", "Corvi"],
		["Crater", "Crateris"], ["Crux", "Crucis"], ["Cygnus", "Cygni"], ["Delphinus", "Delphini"], ["Dorado", "Doradus"],
		["Draco", "Draconis"], ["Equuleus", "Equulei"], ["Eridanus", "Eridani"], ["Fornax", "Fornacis"], ["Gemini", "Geminorum"],
		["Grus", "Gruis"], ["Hercules", "Herculis"], ["Horologium", "Horologii"], ["Hydra", "Hydrae"], ["Hydrus", "Hydri"],
		["Indus", "Indi"], ["Lacerta", "Lacertae"], ["Leo", "Leonis"], ["Lepus", "Leporis"], ["Libra", "Librae"],
		["Lupus", "Lupi"], ["Lynx", "Lyncis"], ["Lyra", "Lyrae"], ["Mensa", "Mensae"], ["Microscopium", "Microscopii"],
		["Monoceros", "Monocerotis"], ["Musca", "Muscae"], ["Norma", "Normae"], ["Octans", "Octantis"],
		["Ophiuchus", "Ophiuchi"], ["Orion", "Orionis"], ["Pavo", "Pavonis"], ["Pegasus", "Pegasi"], ["Perseus", "Persei"],
		["Phoenix", "Phoenicis"], ["Pictor", "Pictoris"], ["Pisces", "Piscium"], ["Puppis", "Puppis"], ["Pyxis", "Pyxidis"],
		["Reticulum", "Reticuli"], ["Sagitta", "Sagittae"], ["Sagittarius", "Sagittarii"], ["Scorpius", "Scorpii"],
		["Sculptor", "Sculptoris"], ["Scutum", "Scuti"], ["Serpens", "Serpentis"], ["Sextans", "Sextantis"], ["Taurus", "Tauri"],
		["Telescopium", "Telescopii"], ["Triangulum", "Trianguli"], ["Tucana", "Tucanae"], ["Ursa Major", "Ursae Majoris"],
		["Ursa Minor", "Ursae Minoris"], ["Vela", "Velorum"], ["Virgo", "Virginis"], ["Volans", "Volantis"],
		["Vulpecula", "Vulpeculae"],
	];

	/** las 24 letras griegas en orden, escritas como en la astronomia de cada idioma: [espanol, ingles, frances] */
	public static var GREEK = [
		["Alfa", "Alpha", "Alpha"], ["Beta", "Beta", "Bêta"], ["Gamma", "Gamma", "Gamma"], ["Delta", "Delta", "Delta"],
		["Épsilon", "Epsilon", "Epsilon"], ["Zeta", "Zeta", "Zêta"], ["Eta", "Eta", "Êta"], ["Theta", "Theta", "Thêta"],
		["Iota", "Iota", "Iota"], ["Kappa", "Kappa", "Kappa"], ["Lambda", "Lambda", "Lambda"], ["Mu", "Mu", "Mu"],
		["Nu", "Nu", "Nu"], ["Xi", "Xi", "Xi"], ["Ómicron", "Omicron", "Omicron"], ["Pi", "Pi", "Pi"],
		["Rho", "Rho", "Rhô"], ["Sigma", "Sigma", "Sigma"], ["Tau", "Tau", "Tau"], ["Ípsilon", "Upsilon", "Upsilon"],
		["Fi", "Phi", "Phi"], ["Ji", "Chi", "Khi"], ["Psi", "Psi", "Psi"], ["Omega", "Omega", "Oméga"],
	];

	/** estrellas de verdad con nombre de origen griego o latino (los nombres arabes, la mayoria, no entran) */
	public static var STARS = [
		// griegos
		"Sirius", "Procyon", "Canopus", "Arcturus", "Antares", "Castor", "Zosma", "Propus", "Naos", "Aspidiske", "Kornephoros",
		"Alkalurops", "Syrma", "Chara", "Polis",
		// las Pleyades, sus padres y sus hermanas
		"Alcyone", "Electra", "Maia", "Merope", "Taygeta", "Celaeno", "Sterope", "Asterope", "Pleione", "Atlas",
		// latinos
		"Polaris", "Regulus", "Spica", "Capella", "Pollux", "Bellatrix", "Mira", "Vindemiatrix", "Porrima", "Princeps", "Ascella",
		"Terebellum", "Manubrium", "Situla", "Capulus", "Gemma", "Haedus", "Proxima", "Mimosa", "Agena", "Praecipua",
		"Tegmine", "Labrum", "Grumium", "Muscida", "Sceptrum", "Castula", "Merga", "Cor Caroli",
		// "Nicolaus" y "Venator" al reves: los puso asi el ayudante de Piazzi en su catalogo
		"Sualocin", "Rotanev",
	];

	/**
	 * Nombres propios de planetas: mitologia griega y romana y lugares de la Antiguedad, en su forma latina. Todos masculinos o
	 * femeninos y en singular, para que les vayan los epitetos.
	 */
	public static var MYTHS = [
		// titanes y dioses primordiales
		"Aether", "Ananke", "Asteria", "Astraeus", "Clymene", "Coeus", "Crius", "Cronus", "Dione", "Eos", "Epimetheus", "Erebus",
		"Eurybia", "Eurynome", "Gaia", "Helios", "Hemera", "Hyperion", "Iapetus", "Leto", "Menoetius", "Metis", "Mnemosyne",
		"Nyx", "Oceanus", "Pallas", "Perses", "Phoebe", "Pontus", "Prometheus", "Rhea", "Selene", "Tethys", "Thalassa", "Theia",
		"Themis",
		// dioses olimpicos, griegos y romanos
		"Aphrodite", "Apollo", "Ares", "Artemis", "Athena", "Bacchus", "Bellona", "Ceres", "Demeter", "Diana", "Dionysus",
		"Faunus", "Flora", "Hades", "Hebe", "Hephaestus", "Hera", "Hermes", "Hestia", "Janus", "Juno", "Minerva", "Persephone",
		"Pomona", "Poseidon", "Proserpina", "Quirinus", "Vesta", "Vulcanus", "Zeus",
		// musas, gracias, horas y parcas
		"Calliope", "Clio", "Erato", "Euterpe", "Melpomene", "Polyhymnia", "Terpsichore", "Thalia", "Urania", "Aglaea",
		"Euphrosyne", "Eunomia", "Dike", "Eirene", "Clotho", "Lachesis", "Atropos",
		// ninfas: nereidas, oceanides, nayades, hesperides
		"Amphitrite", "Arethusa", "Calypso", "Callirrhoe", "Castalia", "Cyrene", "Daphne", "Doris", "Echo", "Galatea",
		"Halimede", "Larissa", "Laomedeia", "Neso", "Psamathe", "Sao", "Syrinx", "Thetis", "Despina", "Aegle", "Erytheia",
		"Hesperia", "Clytie", "Oenone", "Egeria", "Juturna",
		// amantes y companeras de Zeus, como las lunas de Jupiter
		"Amalthea", "Callisto", "Himalia", "Elara", "Pasiphae", "Sinope", "Carme", "Lysithea", "Thebe", "Adrastea", "Themisto",
		"Kalyke", "Iocaste", "Harpalyke", "Chaldene", "Isonoe", "Erinome", "Euanthe", "Orthosie", "Hegemone", "Aoede",
		"Kallichore", "Helike", "Cyllene", "Autonoe", "Megaclite", "Herse", "Carpo",
		// heroes y heroinas
		"Achilles", "Aeneas", "Agamemnon", "Ajax", "Alcmene", "Andromache", "Antigone", "Antiope", "Ariadne", "Atalanta",
		"Bellerophon", "Briseis", "Cadmus", "Camilla", "Cassandra", "Chryseis", "Daedalus", "Danae", "Deucalion", "Dido",
		"Endymion", "Europa", "Eurydice", "Ganymede", "Hector", "Hecuba", "Helena", "Hermione", "Hippolyta", "Hyacinthus",
		"Icarus", "Io", "Iphigenia", "Jason", "Lavinia", "Leda", "Medea", "Menelaus", "Narcissus", "Nestor", "Niobe", "Orestes",
		"Orpheus", "Pandora", "Patroclus", "Penelope", "Penthesilea", "Phaedra", "Priamus", "Psyche", "Pyrrha", "Remus",
		"Romulus", "Semele", "Telemachus", "Theseus", "Ulysses", "Adonis", "Phaethon",
		// criaturas
		"Argus", "Arion", "Cerberus", "Charybdis", "Chimera", "Chiron", "Echidna", "Empusa", "Euryale", "Geryon", "Glaucus",
		"Gorgo", "Ladon", "Lamia", "Medusa", "Minotaurus", "Nereus", "Nessus", "Phorcys", "Polyphemus", "Proteus", "Python",
		"Scylla", "Sphinx", "Stheno", "Talos", "Triton", "Typhon",
		// personificaciones
		"Abundantia", "Aeternitas", "Aletheia", "Aurora", "Clementia", "Concordia", "Elpis", "Eris", "Eros", "Fama", "Felicitas",
		"Fides", "Fortuna", "Harmonia", "Hygieia", "Hypnos", "Iris", "Justitia", "Libertas", "Morpheus", "Nemesis", "Nike",
		"Nox", "Panacea", "Pax", "Pietas", "Providentia", "Prudentia", "Salus", "Securitas", "Somnus", "Spes", "Thanatos",
		"Tyche", "Veritas", "Victoria",
		// lugares de los mitos y de la Antiguedad
		"Acheron", "Achaea", "Aeaea", "Aeolia", "Arcadia", "Atlantis", "Attica", "Avernus", "Boeotia", "Carthago", "Chios",
		"Cocytus", "Colchis", "Corinthus", "Creta", "Delos", "Etruria", "Euboea", "Hellas", "Helicon", "Hyperborea", "Ionia",
		"Ithaca", "Lemnos", "Lethe", "Lydia", "Naxos", "Ogygia", "Olympus", "Parnassus", "Phrygia", "Rhodos", "Samos",
		"Scheria", "Sparta", "Styx", "Tartarus", "Thessalia", "Thule", "Troia",
	];

	/** epitetos latinos de los planetas con nombre propio; todos iguales en masculino y en femenino (Major, no Magna) */
	public static var EPITHETS = [
		"Major", "Minor", "Superior", "Inferior", "Exterior", "Interior", "Ulterior", "Borealis", "Australis", "Solaris",
		"Felix", "Vetus", "Ingens", "Perennis", "Errans", "Latens", "Ardens", "Fulgens", "Dormiens", "Silens",
	];

	/** orbita del planeta en su sistema (ExpOffline.generateSystem hace de 2 a 4) */
	public static var ROMAN = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"];

	/** de cada 100 sistemas, los que llevan designacion de Bayer (los demas, una estrella con nombre propio) */
	public static inline var BAYER = 50;
	/** de cada 100 planetas: los que llevan el nombre de su estrella y su orbita, los de nombre propio solo; el resto, con epiteto */
	public static inline var ORBITAL = 45;
	public static inline var MYTH = 40;
	/** planetas de un sistema como mucho: huecos de cada sistema en la serie de nombres propios del sector */
	public static inline var SLOTS = 4;

	// cada tirada lleva su sal: la misma semilla da numeros distintos para cada cosa
	static inline var SALT_HOME = 0x100000;
	static inline var SALT_KIND = 0x200000;
	static inline var SALT_LETTER = 0x300000;
	static inline var SALT_STAR = 0x400000;
	static inline var SALT_PATTERN = 0x600000;
	static inline var SALT_MYTH = 0x700000;
	static inline var SALT_EPITHET = 0x800000;

	var seed : Int;
	var home : Int;
	/** estrellas de los sistemas 0, 1, 2...: indice en STARS o, desde STARS.length, constelacion * 24 + letra (ver starText) */
	var stars : Array<Int> = [];
	/** los codigos que ya estan en stars (letter y properStar los miran por cada letra y cada estrella) */
	var taken = new Map<Int, Bool>();
	/** nombre propio (indice en MYTHS) de cada hueco de planeta, sistema * SLOTS + orbita; -1 = lleva su estrella y su orbita */
	var myths : Array<Int> = [];
	var mythUsed : Array<Bool>;
	/** hash de cada nombre de las tablas ya usadas (best los pide para cada hueco) */
	var hashes : Array<{ names : Array<String>, h : Array<Int> }> = [];

	/** nombres del sector de semilla sectorSeed (ExpSector.seed, la de ExpOffline.make ya normalizada) */
	public function new( sectorSeed : Int ) {
		seed = sectorSeed;
		home = best(SALT_HOME, [for( c in CONSTELLATIONS ) c[0]], null);
	}

	/** nombre del sector (sin "Secteur"): su constelacion */
	public function sector() : String return CONSTELLATIONS[home][0];

	/** estrella del sistema id (sin "Systeme"), en el idioma actual */
	public function star( id : Int ) : String return starText(starCode(id));

	/** nombre del planeta n (su orbita, 0 = el mas cercano) del sistema id, en el idioma actual */
	public function planet( id : Int, n : Int ) : String {
		var slot = id * SLOTS + n;
		var m = n < SLOTS ? mythAt(slot) : -1;
		if( m < 0 ) return star(id) + " " + (n < ROMAN.length ? ROMAN[n] : "" + (n + 1));
		return pattern(slot) < ORBITAL + MYTH ? MYTHS[m] : MYTHS[m] + " " + EPITHETS[best(SALT_EPITHET + slot, EPITHETS, null)];
	}

	/** de 0 a 99 para el hueco slot: su orbita (menos de ORBITAL), nombre propio solo (luego MYTH) o con epiteto */
	inline function pattern( slot : Int ) : Int return roll(SALT_PATTERN + slot, 0) % 100;

	/**
	 * Nombre propio del hueco slot: los huecos se reparten en orden desde el 0, cada uno el nombre libre de mayor tirada (con su
	 * sal y el hash del nombre, como Comets.kindOf). Asi el orden de MYTHS no importa, y anadir o quitar un nombre solo cambia
	 * los planetas que lo llevaban o que lo sacan (y alguno que toma el que estos dejan). Tambien los huecos sin planeta (un
	 * sistema de 2 o 3) se llevan su nombre: el de cada planeta no depende de cuantos tengan los sistemas de antes.
	 */
	function mythAt( slot : Int ) : Int {
		if( mythUsed == null ) mythUsed = [for( _ in MYTHS ) false];
		while( myths.length <= slot ) {
			var k = myths.length;
			var m = pattern(k) < ORBITAL ? -1 : best(SALT_MYTH + k, MYTHS, mythUsed);
			if( m >= 0 ) mythUsed[m] = true;
			myths.push(m);
		}
		return myths[slot];
	}

	/**
	 * Estrella del sistema id, igual: en orden desde el sistema 0 y sin repetir. Los sistemas que sustituyen a otros (ids desde
	 * ExpOffline.SYSTEMS) siguen la serie, asi que el nombre de cada id no depende de cuales hayan desaparecido. Si se acaban las
	 * letras de la constelacion del sector o las estrellas, lo otro; si se acaba todo (mas de 80 sistemas), otras constelaciones.
	 * Y cuando ya no queda ninguna (mas de 1900 sistemas, a fuerza de abandonarlos: Licenses), la serie vuelve a empezar
	 */
	function starCode( id : Int ) : Int {
		var codes = STARS.length + CONSTELLATIONS.length * GREEK.length;
		while( stars.length <= id ) {
			var k = stars.length;
			// todas las estrellas y todas las letras ya llevan nombre: el mismo que el sistema de codes antes. Antes se seguia
			// buscando una letra libre en las constelaciones sin fin y el mapa no se acababa de hacer (con menos, siempre queda una)
			if( k >= codes ) {
				stars.push(stars[k - codes]);
				continue;
			}
			var bayer = roll(SALT_KIND + k, 0) % 100 < BAYER;
			var code = bayer ? letter(k, home) : properStar(k);
			if( code < 0 ) code = bayer ? properStar(k) : letter(k, home);
			var c = 0;
			while( code < 0 ) code = letter(k, (home + ++c) % CONSTELLATIONS.length);
			stars.push(code);
			taken.set(code, true);
		}
		return stars[id];
	}

	/** letra griega libre de la constelacion c para el sistema k (su codigo), o -1 */
	function letter( k : Int, c : Int ) : Int {
		var base = mixed(SALT_LETTER + k), out = -1, top = -1;
		for( l in 0...GREEK.length ) {
			var code = STARS.length + c * GREEK.length + l;
			var r = fmix(base ^ l) & 0x7FFFFFFF;
			if( r > top && !taken.exists(code) ) {
				top = r;
				out = code;
			}
		}
		return out;
	}

	function properStar( k : Int ) : Int return best(SALT_STAR + k, STARS, [for( i in 0...STARS.length ) taken.exists(i)]);

	static function starText( code : Int ) : String {
		if( code < STARS.length ) return STARS[code];
		var b = code - STARS.length;
		var lang = Lang.cur >= 0 && Lang.cur < 3 ? Lang.cur : 1;
		return GREEK[b % GREEK.length][lang] + " " + CONSTELLATIONS[Std.int(b / GREEK.length)][1];
	}

	/** indice del nombre libre (used) de mayor tirada para la sal salt; a igual tirada, el primero por orden alfabetico; -1 si no queda */
	function best( salt : Int, names : Array<String>, used : Array<Bool> ) : Int {
		var base = mixed(salt), out = -1, top = -1, h = hashList(names);
		for( i in 0...names.length ) {
			if( used != null && used[i] ) continue;
			var r = fmix(base ^ h[i]) & 0x7FFFFFFF;
			if( r > top || (r == top && names[i] < names[out]) ) {
				top = r;
				out = i;
			}
		}
		return out;
	}

	inline function roll( salt : Int, key : Int ) : Int return fmix(mixed(salt) ^ key) & 0x7FFFFFFF;

	inline function mixed( salt : Int ) : Int return fmix(fmix(seed ^ 0x2545F491) ^ salt);

	function hashList( names : Array<String> ) : Array<Int> {
		for( c in hashes ) if( c.names == names ) return c.h;
		var h = [for( n in names ) hashOf(n)];
		hashes.push({ names : names, h : h });
		return h;
	}

	/** hash FNV-1a de un nombre */
	static function hashOf( name : String ) : Int {
		var v = 0x811C9DC5;
		for( i in 0...name.length ) v = mul(v ^ name.charCodeAt(i), 0x01000193);
		return v;
	}

	/**
	 * Mezcla de 32 bits (fmix32 de MurmurHash3): dos semillas seguidas dan tiradas sin parecido (mt.Rand no: es una congruencia
	 * lineal). Solo desplazamientos, xor y productos partidos en 16 bits: da lo mismo en HashLink que en JavaScript (Node).
	 */
	static function fmix( h : Int ) : Int {
		h ^= h >>> 16;
		h = mul(h, 0x85EBCA6B);
		h ^= h >>> 13;
		h = mul(h, 0xC2B2AE35);
		h ^= h >>> 16;
		return h;
	}

	/** los 32 bits de abajo del producto, sin pasar de 2^48: exacto tambien con los numeros de JavaScript */
	static inline function mul( a : Int, b : Int ) : Int return (((a * (b >>> 16)) << 16) + a * (b & 0xFFFF)) | 0;
}
