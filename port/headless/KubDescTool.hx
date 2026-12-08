import Common;

/**
 * Descripciones de las fichas del Kubindex (kubindex.json "descriptions", ver KubData) para que las escriban redactores. Desde
 * la raiz del repo:
 *   haxe port/kubdesc.hxml
 *   hl port/out/kubdesc.hl --export ARCHIVO [--base JSON --branch RAMA]
 *   hl port/out/kubdesc.hl --import ARCHIVO [--dry-run]
 *   hl port/out/kubdesc.hl --check
 * --export: todas las fichas del Kubindex y las cargas, en el orden de la base de datos y por grupos (cada planeta, cometa y
 *   anomalia, fabricados, especiales, kubes, cargas), con su identificador (constructor de BlockKind), su nombre en frances y su
 *   descripcion en frances (vacia si aun no tiene); en cabeza, la consigna para los redactores. Con --base (un JSON exportado
 *   antes en la rama de referencia) y --branch, las fichas que no estan en el llevan "branche": RAMA. Dice tambien que bloques
 *   se quedan fuera y por que.
 * --import: mete en kubindex.json las descripciones del JSON relleno (description_fr, y description_en o description_es si
 *   alguien las anade). Las vacias no cambian nada; los identificadores que no son fichas en esta version (los de otra rama) se
 *   ignoran y se listan: se importan con el mismo archivo en la rama que los tenga. Los caracteres que la fuente del juego no
 *   tiene se cambian por los suyos (’ por ', … por ..., œ por oe, rayas por -, espacios finos); los que queden se avisan. Solo
 *   se reescribe la seccion "descriptions", en el orden del Kubindex. --dry-run: el informe, sin escribir nada.
 * --check: las descripciones de kubindex.json son de fichas, en idiomas del juego y con caracteres que la fuente tiene.
 * Sale con 1 si un archivo no se puede leer o --check encuentra algo.
 */
class KubDescTool {

	static inline var DATA = "src/G55/fla/client/gfx/kubindex.json";
	/** idiomas en el orden en que se escriben: el frances, el de los redactores, primero */
	static var LANGS = ["fr", "en", "es"];

	static var CONSIGNE = [
		"Fichier à remplir : les descriptions des blocs du Kubindex de Galaxy 55 (la base de données ESCorp de l'ordinateur de bord).",
		"Chaque bloc a une fiche ; sa description s'affiche dans un cadre sous son nom. Les blocs sont dans l'ordre du jeu, rangés par catégorie : la planète, la comète ou l'anomalie où on le trouve d'abord, puis les blocs fabriqués, les spéciaux, les kubes et les charges.",
		"À remplir : seulement description_fr, entre les guillemets. Ne pas modifier id (identifiant technique qui sert à remettre le texte dans le jeu) ni nom_fr (nom actuel du bloc, pour information) ; ne pas ajouter, supprimer ni déplacer d'entrées.",
		"Longueur conseillée : une à trois phrases, 300 caractères au plus (environ 7 lignes dans la fiche ; au-delà, la fiche défile).",
		"Ton : une note de la base de données de l'ESCorp qui étoffe le lore du bloc (origine, usage, anecdote, rumeur...), avec une pointe d'humour si ça s'y prête. Éviter autant que possible de s'adresser au joueur ; si le texte le fait, le vouvoyer. Pas de règles chiffrées : la fiche montre déjà où trouver le bloc et ses recettes.",
		"Un bloc peut rester vide (\"\") : sa fiche n'affichera rien.",
		"Format : tout le texte sur une seule ligne (le jeu revient à la ligne tout seul) ; pas de guillemets droits \" dans le texte, utiliser « » ; apostrophes et accents sont acceptés. Enregistrer en UTF-8.",
	];
	/** linea de la consigna tras la de los vacios, solo si alguna ficha lleva "branche" (--base y --branch) */
	static var CONSIGNE_BRANCH = "Les entrées marquées \"branche\" sont des blocs qui ne sont pas encore dans le jeu publié : à décrire aussi.";

	/** lo que la fuente del juego no tiene, por lo que mas se le parece (en este orden: \r\n antes que \r) */
	static var REPLACE = [
		["\r\n", "\n"], ["\r", "\n"], ["\t", " "],
		["’", "'"], ["‘", "'"], ["ʼ", "'"], ["“", "\""], ["”", "\""], ["„", "\""],
		["…", "..."], ["—", "-"], ["–", "-"], ["‒", "-"], ["‑", "-"], ["‐", "-"],
		[" ", " "], [" ", " "], [" ", " "], [" ", " "], ["­", ""], ["œ", "oe"], ["Œ", "OE"],
	];
	/** Latin-1 que tiene la fuente del juego (hxd.res.DefaultFont, Pixel Operator) ademas del ASCII y de U+00C0..U+00FF */
	static var LATIN1 = "¡¢£¥¦¨©«¬°±´µ¶·¸»¿";

	static function main() {
		var args = Sys.args();
		if( !sys.FileSystem.exists(DATA) ) {
			Sys.println("KubDescTool se lanza desde la raiz del repo (falta " + DATA + ")");
			Sys.exit(1);
		}
		// los bloques como en el juego (las hierbas de decoracion se recogen: son fichas) y sus nombres, los de los planetas y los
		// de las anomalias en frances
		PortRules.apply();
		Lang.setCode("fr");
		KubData.reload(DATA);
		var ok = switch( args[0] ) {
			case "--export" if( args.length > 1 ): export(args[1], option(args, "--base"), option(args, "--branch"));
			case "--import" if( args.length > 1 ): importFile(args[1], args.indexOf("--dry-run") >= 0);
			case "--check": check();
			default:
				Sys.println("uso: hl port/out/kubdesc.hl --export ARCHIVO [--base JSON --branch RAMA] | --import ARCHIVO [--dry-run] | --check");
				false;
		}
		Sys.exit(ok ? 0 : 1);
	}

	static function option( args : Array<String>, name : String ) : String {
		var i = args.indexOf(name);
		return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
	}

	static inline function kind( e : Block ) return Type.enumConstructor(e.k);

	static inline function q( s : String ) return haxe.Json.stringify(s);

	/** las fichas en el orden de la base de datos (pestana Kubindex, categoria Todos) y despues las cargas */
	static function fiches() : Array<Block> {
		var d = KubData.get();
		return d.sortEntries(d.entries.copy()).concat(d.charges);
	}

	/** la ficha (o carga) con ese identificador en esta version; null si no hay bloque con ese nombre o no es una ficha */
	static function fiche( id : String ) : Block {
		var b = try Block.get(Type.createEnum(BlockKind, id)) catch( e : Dynamic ) null;
		return b != null && KubData.get().entryOrCharge(b) == b ? b : null;
	}

	/** grupo de una ficha para los redactores: el de su sitio en el orden de la base de datos (KubData.entryKey) */
	@:access(KubData)
	static function group( e : Block ) : String {
		if( e.charge != null ) return KubText.get("kub.cat.charge");
		var d = KubData.get();
		var k = d.entryKey(e, false), g = Std.int(k / KubData.GROUP), s = Std.int((k - g * KubData.GROUP) / KubData.SUB);
		return switch( g ) {
			case 0: KubText.get("kub.tag.planet") + " : " + ExpData.ExpOffline.biomeName(KubData.PLANETS[s]);
			case 1: KubText.get("kub.tag.comet") + " : " + ExpData.ExpOffline.biomeName(Comets.KINDS[s]);
			case 2: KubText.get("kub.tag.anomaly") + " : " + d.anomalyName(d.anomalies[s].id);
			case 3: KubText.get("kub.cat.craft");
			case 4: KubText.get("kub.cat.special");
			default: "Kubes";
		}
	}

	// ---------------------------------------------------------------- export

	static function export( path : String, base : String, branch : String ) : Bool {
		var d = KubData.get();
		var known : Map<String, Bool> = null;
		if( base != null ) {
			var o = parseFile(base);
			if( o == null ) return false;
			known = [for( b in blocks(o) ) Std.string(b.id) => true];
		}
		var list = fiches();
		// las fichas primero: la consigna depende de si alguna lleva "branche"
		var out = new StringBuf();
		var cur : String = null, n = 0, groups = 0, marked = [], filled = 0;
		for( e in list ) {
			var g = group(e);
			if( g != cur ) {
				if( cur != null ) out.add("\n      ]\n    },");
				out.add("\n    {\n      \"categorie\": " + q(g) + ",\n      \"blocs\": [");
				cur = g;
				n = 0;
				groups++;
			}
			out.add((n++ > 0 ? "," : "") + "\n        {\n          \"id\": " + q(kind(e)) + ",\n          \"nom_fr\": " + q(e.getName()) + ",");
			if( known != null && !known.exists(kind(e)) ) {
				out.add("\n          \"branche\": " + q(branch == null ? "?" : branch) + ",");
				marked.push(kind(e));
			}
			var t = d.descriptionIn(e, "fr");
			if( t != null ) filled++;
			out.add("\n          \"description_fr\": " + q(t == null ? "" : t) + "\n        }");
		}
		if( cur != null ) out.add("\n      ]\n    }");
		var consigne = CONSIGNE.copy();
		if( marked.length > 0 ) consigne.insert(consigne.length - 1, CONSIGNE_BRANCH);
		sys.io.File.saveContent(path, "{\n  \"consigne\": [\n" + [for( l in consigne ) "    " + q(l)].join(",\n") + "\n  ],"
			+ "\n  \"total\": " + list.length + ",\n  \"categories\": [" + out.toString() + "\n  ]\n}\n");
		Sys.println(path + ": " + list.length + " fichas (" + d.entries.length + " del Kubindex + " + d.charges.length + " cargas) en " + groups
			+ " grupos, " + filled + " con descripcion en frances");
		if( known != null ) Sys.println("con \"branche\": " + marked.length + (marked.length == 0 ? "" : ": " + marked.join(", ")));
		excluded();
		return true;
	}

	/** los BlockKind que no son fichas, por que (para decir que se queda fuera del JSON) */
	static function excluded() {
		var o : Dynamic = haxe.Json.parse(sys.io.File.getContent(DATA));
		var hidden = o.hidden == null ? [] : [for( h in (o.hidden : Array<Dynamic>) ) Std.string(h)];
		var why = new Map<String, Array<String>>(), order = [], n = 0;
		for( k in Type.getEnumConstructs(BlockKind) ) {
			var b = try Block.get(Type.createEnum(BlockKind, k)) catch( e : Dynamic ) null;
			if( b != null && KubData.get().entryOrCharge(b) == b ) continue;
			var r = reason(b, hidden);
			if( !why.exists(r) ) {
				why.set(r, []);
				order.push(r);
			}
			why.get(r).push(k);
			n++;
		}
		Sys.println("fuera del JSON: " + n + " de " + Type.getEnumConstructs(BlockKind).length + " BlockKind");
		for( r in order ) Sys.println("  " + r + ": " + why.get(r).length + ": " + why.get(r).join(", "));
	}

	static function reason( b : Block, hidden : Array<String> ) : String {
		if( b == null ) return "sin bloque en Block.all";
		if( b.k == BKubeEditor ) return "kubes del editor (cada uno con su nombre, fuera del Kubindex)";
		if( KubData.get().entryOrCharge(b) != null ) return "variantes (cubiertas, giradas, abiertas, rotas...: salen en la ficha de su bloque)";
		var e = BlockNames.entry(b);
		if( e == null ) return "internos, sin nombre en ningun idioma";
		if( hidden.indexOf(Type.enumConstructor(e.k)) >= 0 ) return "ocultos (kubindex.json hidden)";
		if( e.charge != null ) return "carga de hexalita (sale en las recetas, sin ficha)";
		if( !e.hasProp(PCanPick) ) return "no se pueden apuntar con el laser (liquidos)";
		if( e.requiredPower != null && e.requiredPower < 0 ) return "no se rompen nunca (roca madre)";
		return "otros";
	}

	// ---------------------------------------------------------------- import

	static function importFile( path : String, dry : Bool ) : Bool {
		var o = parseFile(path);
		if( o == null ) return false;
		var list = blocks(o);
		if( list.length == 0 ) {
			Sys.println(path + ": ninguna entrada (se esperaba \"categories\": [ { \"blocs\": [ ... ] } ])");
			return false;
		}
		var data = readData();
		if( data == null ) return false;
		var descs = data.descs;
		// identificadores que no son fichas aqui: con texto (no se importa) y sin el
		var lost = [], unknown = [], renamed = [], dup = [], odd = [], seen = new Map<String, Bool>(), fixes = new Map<String, Int>();
		var filled = [for( l in LANGS ) l => 0], empty = 0, added = 0, changed = 0, same = 0;
		for( i in 0...list.length ) {
			var it : Dynamic = list[i];
			if( it == null || it.id == null ) {
				lost.push("(entrada " + (i + 1) + " sin id)");
				continue;
			}
			var id = Std.string(it.id);
			if( seen.exists(id) ) dup.push(id);
			seen.set(id, true);
			var e = fiche(id);
			if( e != null && it.nom_fr != null && Std.string(it.nom_fr) != e.getName() )
				renamed.push(id + " '" + it.nom_fr + "' (en el juego '" + e.getName() + "')");
			var texts = 0;
			for( l in LANGS ) {
				var v : Dynamic = Reflect.field(it, "description_" + l);
				var t = v == null ? "" : clean(Std.string(v), fixes);
				if( t == "" ) {
					if( l == "fr" ) empty++;
					continue;
				}
				texts++;
				filled.set(l, filled.get(l) + 1);
				if( e == null ) continue;
				var bad = oddChars(t);
				if( bad != "" ) odd.push(id + "." + l + ": " + bad);
				var m = descs.get(id);
				if( m == null ) descs.set(id, m = new Map());
				if( !m.exists(l) ) added++;
				else if( m.get(l) != t ) changed++;
				else same++;
				m.set(l, t);
			}
			if( e == null ) (texts > 0 ? lost : unknown).push(id);
		}
		Sys.println(path + ": " + list.length + " entradas, con texto: " + [for( l in LANGS ) l + " " + filled.get(l)].join(", ") + "; vacias (fr): " + empty);
		Sys.println("descripciones: " + added + " nuevas, " + changed + " cambiadas, " + same + " iguales");
		if( lost.length > 0 )
			Sys.println("CON TEXTO pero no son fichas en esta version, ignorados (" + lost.length + "; ¿de otra rama? importar el mismo archivo en ella): "
				+ lost.join(", "));
		if( unknown.length > 0 ) Sys.println("sin texto y no son fichas en esta version (" + unknown.length + "): " + unknown.join(", "));
		if( dup.length > 0 ) Sys.println("repetidos (cuenta el ultimo): " + dup.join(", "));
		if( renamed.length > 0 ) Sys.println("nom_fr cambiado (el nombre no se importa): " + renamed.join("; "));
		var f = [for( k in fixes.keys() ) k];
		f.sort(Reflect.compare);
		if( f.length > 0 ) Sys.println("caracteres cambiados: " + [for( k in f ) k + " x" + fixes.get(k)].join(", "));
		if( odd.length > 0 ) Sys.println("caracteres que la fuente no tiene (se quedan, no se veran): " + odd.join("; "));
		if( dry ) {
			Sys.println("--dry-run: kubindex.json sin tocar");
			return true;
		}
		var text = splice(data.text, member(descs, data.text.indexOf("\r\n") >= 0 ? "\r\n" : "\n"));
		try haxe.Json.parse(text) catch( e : Dynamic ) {
			Sys.println("kubindex.json saldria mal formado (" + e + "): sin tocar");
			return false;
		}
		sys.io.File.saveContent(DATA, text);
		var total = 0;
		for( m in descs ) total += Lambda.count(m);
		Sys.println(DATA + ": " + total + " descripciones en " + Lambda.count(descs) + " fichas");
		return true;
	}

	/** las entradas de un JSON de redactores: las de cada categoria (o una lista "blocs" sin categorias) */
	static function blocks( o : Dynamic ) : Array<Dynamic> {
		var out : Array<Dynamic> = [];
		if( Std.isOfType(o.categories, Array) )
			for( c in (o.categories : Array<Dynamic>) )
				if( c != null && Std.isOfType(c.blocs, Array) ) for( b in (c.blocs : Array<Dynamic>) ) out.push(b);
		if( Std.isOfType(o.blocs, Array) ) for( b in (o.blocs : Array<Dynamic>) ) out.push(b);
		return out;
	}

	/** el texto sin espacios alrededor y con los caracteres que faltan en la fuente cambiados (cuantos de cada uno en fixes) */
	static function clean( s : String, fixes : Map<String, Int> ) : String {
		for( r in REPLACE ) {
			var parts = s.split(r[0]);
			if( parts.length < 2 ) continue;
			var name = "U+" + StringTools.hex(r[0].charCodeAt(0), 4);
			fixes.set(name, (fixes.exists(name) ? fixes.get(name) : 0) + parts.length - 1);
			s = parts.join(r[1]);
		}
		return StringTools.trim(s);
	}

	/** caracteres del texto que la fuente del juego no tiene, sin repetir ("" si ninguno) */
	static function oddChars( t : String ) : String {
		var out = [];
		for( c in new haxe.iterators.StringIteratorUnicode(t) ) {
			var ok = c == "\n".code || (c >= 0x20 && c < 0x7F) || (c >= 0xC0 && c <= 0xFF) || (c < 0xC0 && LATIN1.indexOf(String.fromCharCode(c)) >= 0);
			var name = "U+" + StringTools.hex(c, 4);
			if( !ok && out.indexOf(name) < 0 ) out.push(name);
		}
		return out.join(" ");
	}

	// ---------------------------------------------------------------- kubindex.json

	/** kubindex.json tal cual y sus descripciones (identificador => idioma => texto) */
	static function readData() : { text : String, descs : Map<String, Map<String, String>> } {
		var text = sys.io.File.getContent(DATA);
		var o : Dynamic = try haxe.Json.parse(text) catch( e : Dynamic ) {
			Sys.println(DATA + ": JSON no valido: " + e + where(text, e));
			return null;
		}
		var descs = new Map<String, Map<String, String>>();
		if( o.descriptions != null )
			for( k in Reflect.fields(o.descriptions) ) {
				var v : Dynamic = Reflect.field(o.descriptions, k);
				var m = new Map<String, String>();
				for( l in Reflect.fields(v) ) m.set(l, Std.string(Reflect.field(v, l)));
				descs.set(k, m);
			}
		return { text : text, descs : descs };
	}

	/**
	 * la seccion "descriptions" (con la sangria de un espacio de kubindex.json): las fichas en el orden del Kubindex y despues, por
	 * orden alfabetico, las que no son fichas en esta version (se conservan; --check las senala); los idiomas fr, en, es
	 */
	static function member( descs : Map<String, Map<String, String>>, nl : String ) : String {
		var keys = [for( e in fiches() ) if( descs.exists(kind(e)) ) kind(e)];
		var rest = [for( k in descs.keys() ) if( keys.indexOf(k) < 0 ) k];
		rest.sort(Reflect.compare);
		var items = [];
		for( k in keys.concat(rest) ) {
			var m = descs.get(k);
			var langs = [for( l in LANGS ) if( m.exists(l) && StringTools.trim(m.get(l)) != "" ) l];
			var other = [for( l in m.keys() ) if( LANGS.indexOf(l) < 0 ) l];
			other.sort(Reflect.compare);
			langs = langs.concat(other);
			if( langs.length == 0 ) continue;
			items.push("  " + q(k) + ": {" + nl + [for( l in langs ) "   " + q(l) + ": " + q(m.get(l))].join("," + nl) + nl + "  }");
		}
		return "\"descriptions\": " + (items.length == 0 ? "{}" : "{" + nl + items.join("," + nl) + nl + " }");
	}

	/** cambia la seccion "descriptions" de kubindex.json por m (si no la tiene, la pone antes de "anomalies") */
	static function splice( text : String, m : String ) : String {
		var key = "\n \"descriptions\":";
		var i = text.indexOf(key);
		if( i < 0 ) {
			var j = text.indexOf("\n \"anomalies\":");
			if( j < 0 ) throw DATA + ": sin \"anomalies\" para poner \"descriptions\" delante";
			var nl = text.charAt(j - 1) == "\r" ? "\r\n" : "\n";
			return text.substr(0, j) + "\n " + m + "," + (nl == "\r\n" ? "\r" : "") + text.substr(j);
		}
		var open = text.indexOf("{", i + key.length);
		return text.substr(0, i) + "\n " + m + text.substr(closing(text, open) + 1);
	}

	/** posicion de la llave que cierra la que abre en open (sin contar las de dentro de los textos) */
	static function closing( text : String, open : Int ) : Int {
		var depth = 0, inStr = false, i = open;
		while( i < text.length ) {
			var c = StringTools.fastCodeAt(text, i);
			if( inStr ) {
				if( c == "\\".code ) i++;
				else if( c == "\"".code ) inStr = false;
			} else if( c == "\"".code ) inStr = true;
			else if( c == "{".code ) depth++;
			else if( c == "}".code && --depth == 0 ) return i;
			i++;
		}
		throw DATA + ": \"descriptions\" sin cerrar";
	}

	// ---------------------------------------------------------------- check

	static function check() : Bool {
		var data = readData();
		if( data == null ) return false;
		var bad = [], n = 0, per = [for( l in LANGS ) l => 0];
		for( k in data.descs.keys() ) {
			if( fiche(k) == null ) bad.push(k + ": no es una ficha del Kubindex en esta version");
			var m = data.descs.get(k);
			for( l in m.keys() ) {
				if( LANGS.indexOf(l) < 0 ) {
					bad.push(k + ": idioma desconocido " + l);
					continue;
				}
				var t = m.get(l);
				if( StringTools.trim(t) == "" ) bad.push(k + "." + l + ": vacia");
				var o = oddChars(t);
				if( o != "" ) bad.push(k + "." + l + ": caracteres que la fuente no tiene: " + o);
				per.set(l, per.get(l) + 1);
				n++;
			}
		}
		bad.sort(Reflect.compare);
		Sys.println(DATA + ": " + n + " descripciones (" + [for( l in LANGS ) l + " " + per.get(l)].join(", ") + ")");
		Sys.println(bad.length == 0 ? "CHECK OK" : "CHECK FALLA:\n  " + bad.join("\n  "));
		return bad.length == 0;
	}

	// ---------------------------------------------------------------- utilidades

	/** un JSON (sin el BOM que deja el Bloc de notas); null y el error con su linea si no se puede leer */
	static function parseFile( path : String ) : Dynamic {
		if( !sys.FileSystem.exists(path) ) {
			Sys.println(path + ": no existe");
			return null;
		}
		var s = sys.io.File.getContent(path);
		if( StringTools.startsWith(s, "\u{FEFF}") ) s = s.substr(1);
		return try haxe.Json.parse(s) catch( e : Dynamic ) {
			Sys.println(path + ": JSON no valido: " + e + where(s, e));
			null;
		}
	}

	/** " (linea L, columna C)" del error de haxe.format.JsonParser ("... at position N") */
	static function where( s : String, e : Dynamic ) : String {
		var r = ~/position ([0-9]+)/;
		if( !r.match(Std.string(e)) ) return "";
		var pos = Std.parseInt(r.matched(1));
		var before = s.substr(0, pos);
		return " (linea " + before.split("\n").length + ", columna " + (pos - before.lastIndexOf("\n"))
			+ "; si ahi no falla nada, justo antes: una coma o unas comillas que faltan)";
	}
}
