import Common;
import SaveData.SaveInfo;
import SaveArchive.SaveError;

/**
 * Pruebas del guardado (SaveData, SaveArchive, SaveNames), desde la raiz del repo (lee port/headless/fixtures):
 *   haxe port/savetest.hxml   y   GALAXY55_DATA=<carpeta de prueba> hl port/out/savetest.hl
 * - tablas: la de la linea de este juego es el principio de BlockKind, y las dos lineas difieren en 300..302
 * - ida y vuelta: una partida con de todo (bloques > 255, un kube del editor sin cargar, planetas, nave, nave del hangar, cantinas,
 *   stockage, equipo dejado, precios, tutorial, agua y mar) sale igual del archivo, en memoria y por disco; la lista (solo
 *   meta.json), la miniatura, el .bak y renombrar
 * - nombres desconocidos: pasan a bloques de remplazo, se cuentan, y siguen con su nombre tras jugar y guardar; cargas desconocidas
 * - migracion de los .json de antes con las dos tablas (fixtures/), a .g55 con copia en saves/backups, y otra vez con la otra tabla;
 *   campo que falta (su valor de siempre) y campo mal formado (error con su nombre, ilegible en la lista)
 * - recuperacion tras un fallo al guardar: cada combinacion de .g55, .tmp y .bak (que falta, entero o cortado)
 * - mejoras de la ESCorp (EscorpUpgrades): niveles, interruptores, bouees y el planeta de KEEP_MAIN por JSON y por el .g55; una
 *   partida de antes sin ellos, con lo de serie; el stockage de 20 casillas con sus huecos; 20 rosas (maximo 10) se quedan
 * - eventos del calendario (CalendarEvents): un planeta descubierto en diciembre sigue con el Sapin de Noel al cargarlo en enero,
 *   uno de antes (sin eventos guardados) no lo tiene ni en diciembre; el sitio de la nave; un generador mas reciente que este
 * - bloques de remplazo en el terreno: la celda tiene el suyo, y al romperlo suelta el suyo con su nombre (WorldData.localId)
 * - bioma desconocido (quitado, o de una version con mas biomas): Terres Rouges en la partida, el universo, la lista y las filas
 *   de planetas del servidor, con los cambios en su sitio
 * La poda de los cambios (World.prune) necesita el mundo: la prueba "print prune" de devrun (port/dev/poda.txt).
 * Solo corre con GALAXY55_DATA: sin ella escribiria en las partidas de verdad (%APPDATA%). Sale con 1 si algo falla.
 */
@:access(SaveArchive)
class SaveTest {

	static var checks = 0;
	static var fails = 0;
	static var THUMB = haxe.io.Bytes.ofString("PNG de prueba");
	static var FIXTURES = "port/headless/fixtures";

	static function main() {
		var data = Sys.getEnv("GALAXY55_DATA");
		if( data == null || data == "" ) {
			Sys.println("SaveTest necesita GALAXY55_DATA (carpeta de datos de prueba, p. ej. port/out/testdata): no se toca %APPDATA%");
			Sys.exit(1);
		}
		if( !sys.FileSystem.exists(FIXTURES) ) {
			Sys.println("SaveTest se lanza desde la raiz del repo (falta " + FIXTURES + ")");
			Sys.exit(1);
		}
		// sin bucle de juego: que el centinela de hxd.System (30 s sin tick) no corte la prueba
		hxd.System.allowTimeout = false;
		var t0 = haxe.Timer.stamp(), times = [];
		for( f in [{ n : "tablas", f : tables }, { n : "ida y vuelta", f : roundTrip }, { n : "desconocidos", f : unknownNames },
			{ n : "migracion", f : migration }, { n : "recuperacion", f : recovery }, { n : "mejoras", f : upgrades },
			{ n : "eventos", f : calendarEvents }, { n : "remplazo en el terreno", f : replacementCells }, { n : "bioma desconocido", f : unknownBiome },
			{ n : "servidor", f : serverRecord }, { n : "mapa de otros jugadores", f : foreignMapIds }, { n : "mapa ajeno hostil", f : foreignHostile },
			{ n : "ajustes", f : settingsBounds }] ) {
			var t = haxe.Timer.stamp();
			try f.f() catch( e : Dynamic ) check(f.n + ": sin excepciones", false, Std.string(e) + haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
			times.push(f.n + " " + Std.int((haxe.Timer.stamp() - t) * 1000));
		}
		Sys.println("SaveTest: " + checks + " comprobaciones, " + fails + " fallos (" + Std.int((haxe.Timer.stamp() - t0) * 1000) + " ms: " + times.join(", ") + ")");
		Sys.exit(fails == 0 ? 0 : 1);
	}

	// ---------------------------------------------------------------- utilidades

	static function check( what : String, ok : Bool, ?detail : String ) {
		checks++;
		if( ok ) return;
		fails++;
		Sys.println("FALLO " + what + (detail != null ? " (" + detail + ")" : ""));
	}

	static function same( what : String, a : Dynamic, b : Dynamic ) {
		var ca = canon(a), cb = canon(b);
		if( ca == cb ) {
			checks++;
			return;
		}
		var i = 0;
		while( i < ca.length && i < cb.length && ca.charAt(i) == cb.charAt(i) ) i++;
		var from = i > 80 ? i - 80 : 0;
		check(what, false, "difieren en " + i + ": ..." + ca.substr(from, 160) + "\n   frente a ..." + cb.substr(from, 160));
	}

	/** JSON con los campos en orden y sin los nulos: dos partidas iguales hechas por caminos distintos dan lo mismo */
	static function canon( v : Dynamic ) : String {
		if( v == null ) return "null";
		if( Std.isOfType(v, String) ) return haxe.Json.stringify(v);
		if( Std.isOfType(v, Bool) || Std.isOfType(v, Int) || Std.isOfType(v, Float) ) return Std.string(v);
		if( Std.isOfType(v, Array) ) return "[" + [for( x in (v : Array<Dynamic>) ) canon(x)].join(",") + "]";
		var fields = Reflect.fields(v);
		fields.sort(Reflect.compare);
		return "{" + [for( f in fields ) if( Reflect.field(v, f) != null ) f + ":" + canon(Reflect.field(v, f))].join(",") + "}";
	}

	/** la partida para comparar: sin lo que no se guarda, las celdas cambiadas como lista ordenada y la nave del hangar descomprimida */
	static function norm( info : SaveInfo ) : Dynamic {
		var o : Dynamic = haxe.Json.parse(haxe.Json.stringify(info));
		for( f in ["id", "hangar", "mothership", "unknownCharges", "listOnly", "unreadable", "inSpace", "oldGeneration", "legacy"] )
			Reflect.deleteField(o, f);
		o.edits = cellList(info.edits);
		o.shipEdits = cellList(info.shipEdits);
		if( info.uni != null ) for( i in 0...info.uni.planets.length ) o.uni.planets[i].edits = cellList(info.uni.planets[i].edits);
		if( info.shipData != null ) o.shipData = haxe.zip.Uncompress.run(haxe.crypto.Base64.decode(info.shipData)).toHex();
		return o;
	}

	static function cellList( e : Array<Int> ) : Array<String> {
		if( e == null ) return [];
		var m = new Map<Int, Int>();
		var i = 0;
		while( i + 1 < e.length ) {
			m.set(e[i], e[i + 1]);
			i += 2;
		}
		var keys = [for( k in m.keys() ) k];
		keys.sort(function(a, b) return a - b);
		return [for( k in keys ) k + "=" + m.get(k)];
	}

	/** celda de un planeta de 128 * chunks (World: (x + y * size) << ZBITS | z) */
	static inline function cell( x : Int, y : Int, z : Int, chunks = 1 ) return ((x + y * Const.SIZE * chunks) << World.ZBITS) | z;

	static inline function idx( k : BlockKind ) return Block.get(k).index;

	static function name( gi : Int ) return SaveNames.nameOfIndex(gi);

	/** el valor guardado de una celda (edits: pares [celda, bloque | nivel << 16]); null si no esta */
	static function editAt( e : Array<Int>, key : Int ) : Null<Int> {
		var r : Null<Int> = null, i = 0;
		while( i + 1 < e.length ) {
			if( e[i] == key ) r = e[i + 1];
			i += 2;
		}
		return r;
	}

	static function exists( p : String ) return sys.FileSystem.exists(p);

	// ---------------------------------------------------------------- tablas

	static function tables() {
		var names = Type.getEnumConstructs(BlockKind);
		var table = SaveNames.legacyTable(SaveNames.lineage());
		// los bloques quitados de BlockKind siguen en la tabla, en su sitio: las partidas .json los llevan con ese numero
		var mine = [for( n in table ) if( names.indexOf(n) >= 0 ) n];
		var removed = [for( n in table ) if( names.indexOf(n) < 0 ) n];
		var prefix = names.length >= mine.length;
		if( prefix ) for( i in 0...mine.length ) if( names[i] != mine[i] ) {
			prefix = false;
			check("tabla " + SaveNames.lineage() + " = BlockKind", false, i + ": " + mine[i] + " / " + names[i]);
			break;
		}
		check("la tabla de " + SaveNames.lineage() + " sin los " + removed.length + " quitados es el principio de BlockKind (" + mine.length + " de "
			+ names.length + ")", prefix);
		var lost = [for( n in removed ) if( !SaveNames.isUnknown(SaveNames.resolve(n)) || SaveNames.nameOf(SaveNames.resolve(n)) != n ) n];
		check("los quitados se leen como bloques de remplazo con su nombre", lost.length == 0, lost.join(","));
		check("upstream: 300 = BKubeMystery", SaveNames.UPSTREAM[300] == "BKubeMystery");
		check("fork: 300..302 = Grey Haven y BKubeMystery", SaveNames.FORK.slice(300, 303).join(",") == "BKubeGreyHavenTreeTrunk,BKubeGreyHavenSand,BKubeMystery");
		check("fork = upstream con los dos de Grey Haven", SaveNames.FORK.length == SaveNames.UPSTREAM.length + 2);
		var charges = Type.getEnumConstructs(ChargeKind);
		check("cargas de antes = principio de ChargeKind", charges.slice(0, SaveNames.LEGACY_CHARGES.length).join(",") == SaveNames.LEGACY_CHARGES.join(","));
		// cada bloque con su nombre y vuelta
		var bad = [for( n in names ) if( SaveNames.resolve(n).index != Type.enumIndex(Type.createEnum(BlockKind, n)) ) n];
		check("cada BlockKind se lee por su nombre", bad.length == 0, bad.join(","));
	}

	// ---------------------------------------------------------------- ida y vuelta

	/** la nave del hangar mas pequena: 2x1x2 y sus 4 celdas */
	static function tinyShip( ids : Array<Int> ) : String {
		var raw = haxe.io.Bytes.alloc(3 + ids.length * 2);
		raw.set(0, 2);
		raw.set(1, 1);
		raw.set(2, 2);
		for( i in 0...ids.length ) raw.setUInt16(3 + i * 2, ids[i]);
		return haxe.crypto.Base64.encode(haxe.zip.Compress.run(raw, 9));
	}

	/** una partida con algo en cada sitio que guarda bloques o cargas (con los valores que pone SaveData.fromObject) */
	static function rich( title : String ) : SaveInfo {
		var info = SaveData.create(title, 4242, "BIMoon", 2, true);
		var big = idx(BKubeMystery), last = Type.getEnumConstructs(BlockKind).length - 1;
		var ed = SaveNames.resolve("editor:savetest#2").index;
		info.inv.t[0] = { k : big, n : 3 };
		info.inv.t[1] = { k : last, n : 1 };
		info.inv.t[2] = { k : ed, n : 4 };
		info.inv.charges = [{ c : 1, n : 12 }, { c : 3, n : 2 }];
		info.edits = [cell(1, 2, 60, 2), idx(BLamp), cell(3, 4, 61, 2), 0, cell(5, 6, 62, 2), idx(BWater) | (5 << 16), cell(255, 255, 63, 2), big,
			-1, 40, -2, 3];
		info.shipEdits = [cell(10, 10, 5), idx(BShipHull), cell(11, 10, 5), ed];
		info.uni = { seed : 4242, planetId : 7, pos : [3, 1], start : { seed : 4242, biome : "BIMoon", size : 2 }, planets : [
				{ id : 2, edits : [cell(9, 9, 50), idx(BRock), cell(9, 9, 51), last], shipAt : { x : 30, y : 40 }, genVersion : 0, seed : 99, biome : "BIAutumn", size : 1,
					events : ["christmas", "evento_futuro"] },
				{ id : 5, edits : [], genVersion : gen.Generator.VERSION, seed : 123, biome : "BIMoon", size : 3 },
			], licenses : [0, 2], main : 0, mainChanges : 1, abandoned : [], gone : [4], traveled : 12.5 };
		info.chests = [{ key : "p7:1,2,3", t : [{ k : big, n : 2 }, null, { k : idx(BWood), n : 9 }, null] }, { key : "s:4,5,6", t : [null, null, null, null] }];
		info.storage = StorageData.empty();
		info.storage.t[0] = { k : ed, n : 1 };
		info.storage.charges = [{ c : 0, n : 4 }];
		info.deathDrops = [{ id : 1, key : "p7", x : 10.5, y : 11.5, z : 70, t : [{ k : last, n : 2 }], charges : [{ c : 2, n : 1 }] }];
		info.market = Market.create();
		info.market.items.push({ key : "b" + big, bought : 3, sold : 1 });
		info.market.items.push({ key : "c2", bought : 1, sold : 0 });
		info.tuto = { step : 3, spots : [1, 2, 3, idx(BLamp), 4, 5, 6, big] };
		info.shipAt = { x : 12, y : 34 };
		info.events = ["christmas"];
		info.shipData = tinyShip([idx(BShipHull), 0, big, ed]);
		info.playSeconds = 3600.5;
		info.px = 100.25;
		info.py = 50.5;
		info.pz = 70;
		info.life = 80;
		info.kub = Kubindex.empty();
		info.kub.seen = ["BRock"];
		info.dropOnDeath = true;
		info.upgrades = ["prueba"];
		info.contracts = @:privateAccess SaveData.readContracts(null);
		return info;
	}

	static function roundTrip() {
		var info = rich("Ida y vuelta");
		var b = SaveArchive.encode(info, THUMB);
		check("el archivo es un zip entero (check)", SaveArchive.check(b));
		var back = SaveArchive.decode(b, info.id);
		same("ida y vuelta en memoria", norm(back), norm(info));
		var o = SaveTool.toObject(b);
		var blocks : Array<String> = o.game.blocks;
		check("tabla de bloques: cada nombre una vez", [for( n in blocks ) if( blocks.indexOf(n) != blocks.lastIndexOf(n) ) n].length == 0);
		for( n in ["BEmpty", "BKubeMystery", "editor:savetest#2", Type.getEnumConstructs(BlockKind)[Type.getEnumConstructs(BlockKind).length - 1]] )
			check("tabla de bloques con " + n, blocks.indexOf(n) >= 0);
		check("precios del robot por nombre", [for( it in (o.game.market.items : Array<Dynamic>) ) it.key].indexOf("b:BKubeMystery") >= 0);
		check("entradas del zip", [for( e in (o.entries : Array<Dynamic>) ) e.name].join(",") == "meta.json,thumb.png,game.json,planets/current.bin,planets/2.bin,planets/5.bin,ship.bin,shipdata.bin",
			[for( e in (o.entries : Array<Dynamic>) ) e.name].join(","));
		// por disco
		check("guardar", SaveData.write(info, THUMB), SaveData.lastError);
		var disk = SaveData.read(info.id);
		check("leer", disk != null, SaveData.lastError);
		same("ida y vuelta por disco", norm(disk), norm(info));
		var l = [for( x in SaveData.list() ) if( x.id == info.id ) x];
		check("en la lista, solo con meta.json", l.length == 1 && l[0].listOnly == true && l[0].name == info.name && l[0].seed == 4242
			&& l[0].biome == "BIMoon" && l[0].sizeChunks == 2 && l[0].creative == true && l[0].playSeconds == info.playSeconds);
		check("miniatura", SaveData.thumb(info.id) != null && SaveData.thumb(info.id).compare(THUMB) == 0);
		// planeta actual de la version de ahora y uno visitado de la 0: Ancienne partie (meta.json y la lista)
		check("con un planeta de la version 0: antigua", SaveData.isOldGeneration(info) && l[0].oldGeneration == true);
		var fresh = SaveData.create("Nueva", 1, "BIAutumn", 1);
		check("partida nueva: no es antigua", !SaveData.isOldGeneration(fresh) && SaveArchive.meta(fresh).oldGeneration == false);
		fresh.genVersion = gen.Generator.MIN_VERSION;
		check("planeta de la version mas antigua que sigue: no es antigua", gen.Generator.MIN_VERSION < gen.Generator.VERSION
			&& !SaveData.isOldGeneration(fresh) && SaveArchive.meta(fresh).oldGeneration == false);
		// guardado automatico (sin miniatura): deja la que habia; el anterior pasa a .bak
		var before = info.playSeconds;
		info.playSeconds += 10;
		check("guardar otra vez", SaveData.write(info, null), SaveData.lastError);
		check("la miniatura se queda", SaveData.thumb(info.id).compare(THUMB) == 0);
		var path = SaveData.archivePath(info.id);
		check("el anterior en .bak", exists(path + ".bak") && SaveArchive.decode(sys.io.File.getBytes(path + ".bak"), info.id).playSeconds == before);
		check("sin .tmp", !exists(path + ".tmp"));
		// renombrar: la misma fecha, miniatura y planetas
		var prev = SaveData.read(info.id);
		check("renombrar", SaveData.edit(info.id, "Renombrada", false), SaveData.lastError);
		var after = SaveData.read(info.id);
		check("nombre y opcion nuevos", after.name == "Renombrada" && after.dropOnDeath == false);
		check("misma fecha de guardado", after.saved == prev.saved);
		check("misma miniatura", SaveData.thumb(info.id).compare(THUMB) == 0);
		after.name = prev.name;
		after.dropOnDeath = prev.dropOnDeath;
		same("renombrar no cambia lo demas", norm(after), norm(prev));
		// al jugarla (GalaxyApp.startGame): los kubes del editor de la partida, en creativo y en aventura
		for( creative in [true, false] ) {
			var p = SaveData.read(info.id);
			p.creative = creative;
			var err = try {
				EditorKubes.attach(p);
				null;
			} catch( e : Dynamic ) Std.string(e);
			check("EditorKubes.attach en " + (creative ? "creativo" : "aventura"), err == null, err);
			check("el kube del editor sin cargar sigue con su nombre (" + (creative ? "creativo" : "aventura") + ")", name(p.inv.t[2].k) == "editor:savetest#2");
		}
		// modificar una partida que ya no se puede leer (cortada, sin copias): falla y dice por que (GalaxyApp lo avisa)
		var b = sys.io.File.getBytes(path);
		sys.io.File.saveBytes(path, b.sub(0, b.length >> 1));
		for( e in [".tmp", ".bak"] ) if( exists(path + e) ) sys.FileSystem.deleteFile(path + e);
		var edited = SaveData.edit(info.id, "No deberia", true);
		check("modificar una cortada: falla con su motivo", !edited && SaveData.lastError != null && SaveData.lastError.length > 0, SaveData.lastError);
		// con su servidor (se creo una partida multijugador con ella: saves/<id>.serveur) y el de otra partida al lado
		var srv = SaveData.serverDir(info.id), other = SaveData.serverDir(info.id + "x");
		sys.FileSystem.createDirectory(srv + "/sub");
		sys.io.File.saveContent(srv + "/serveur.json", "{}");
		sys.io.File.saveContent(srv + "/sub/a.txt", "a");
		sys.FileSystem.createDirectory(other);
		sys.io.File.saveContent(other + "/serveur.json", "{}");
		SaveData.delete(info.id);
		check("borrada (.g55, .bak)", !exists(path) && !exists(path + ".bak"));
		check("borrada con la carpeta de su servidor (.serveur)", !exists(srv));
		check("la carpeta del servidor de otra partida se queda", exists(other + "/serveur.json"));
		sys.FileSystem.deleteFile(other + "/serveur.json");
		sys.FileSystem.deleteDirectory(other);
	}

	// ---------------------------------------------------------------- nombres desconocidos

	static function unknownNames() {
		var a = SaveNames.resolve("BDesconocidoA"), b = SaveNames.resolve("BDesconocidoB");
		check("mismo nombre, mismo bloque de remplazo", SaveNames.resolve("BDesconocidoA") == a && a != b);
		check("de remplazo, con su nombre", SaveNames.isUnknown(a) && SaveNames.placeholderName(a) == "BDesconocidoA" && name(a.index) == "BDesconocidoA");
		check("un kube del editor sin cargar no es desconocido", !SaveNames.isUnknown(SaveNames.resolve("editor:savetest#1")));
		var info = SaveData.create("Desconocidos", 5, "BIAutumn", 1, true);
		info.inv.t[0] = { k : a.index, n : 7 };
		info.edits = [cell(1, 1, 60), b.index, cell(2, 2, 61), a.index | (2 << 16)];
		info.market = Market.create();
		info.market.items.push({ key : "b" + b.index, bought : 1, sold : 0 });
		check("guardar", SaveData.write(info, null), SaveData.lastError);
		// jugarla: leerla, cambiar otras cosas y guardarla
		var p = SaveData.read(info.id);
		var r = UnknownBlocks.count(p);
		check("contados: 7 en casillas y 2 celdas", r.items == 7 && r.world == 2 && r.names.join(",") == "BDesconocidoA,BDesconocidoB",
			r.items + " " + r.world + " " + r.names.join(","));
		p.inv.t[1] = { k : idx(BWood), n : 1 };
		p.edits = p.edits.concat([cell(3, 3, 62), idx(BLamp)]);
		p.playSeconds += 60;
		check("guardar tras jugar", SaveData.write(p, null), SaveData.lastError);
		var o = SaveTool.toObject(sys.io.File.getBytes(SaveData.archivePath(info.id)));
		check("inventario: sigue con su nombre", o.game.inv.t[0].k == "BDesconocidoA" && o.game.inv.t[1].k == "BWood");
		var cur : Dynamic = [for( pl in (o.planets : Array<Dynamic>) ) if( pl.entry == "planets/current.bin" ) pl][0];
		var cells = [for( c in (cur.cells : Array<Dynamic>) ) c.x + "," + c.y + "," + c.z + "=" + c.b + (c.level != null ? "/" + c.level : "")];
		cells.sort(Reflect.compare);
		check("terreno: siguen con su nombre", cells.join(" ") == "1,1,60=BDesconocidoB 2,2,61=BDesconocidoA/2 3,3,62=BLamp", cells.join(" "));
		check("precios: sigue con su nombre", [for( it in (o.game.market.items : Array<Dynamic>) ) it.key].indexOf("b:BDesconocidoB") >= 0);
		// una carga que esta version no conoce: se quita al leer y se cuenta
		var bytes = sys.io.File.getBytes(SaveData.archivePath(info.id));
		var l = SaveArchive.items(bytes);
		var g : Dynamic = haxe.Json.parse(SaveArchive.data(bytes, SaveArchive.find(l, "game.json")).toString());
		var cn : Array<String> = g.charges;
		var first = (g.inv.charges : Array<Dynamic>)[0];
		var lostName = cn[first.c], lostN : Int = first.n;
		cn[first.c] = "CDesconocida";
		var list : Array<SaveArchive.OutItem> = [for( it in l ) it.name == "game.json"
			? { name : "game.json", deflate : true, data : haxe.io.Bytes.ofString(haxe.Json.stringify(g)) }
			: { name : it.name, raw : { item : it, from : bytes } }];
		var d = SaveArchive.decode(SaveArchive.zip(list, Date.now()), info.id);
		check("carga desconocida quitada y contada (" + lostName + " x" + lostN + ")", d.unknownCharges == lostN
			&& [for( c in d.inv.charges ) if( SaveNames.chargeName(c.c) == lostName ) c].length == 0 && UnknownBlocks.count(d).items == 7 + lostN);
		SaveData.delete(info.id);
	}

	// ---------------------------------------------------------------- migracion

	static function migration() {
		var fx = FIXTURES + "/legacy_mixta.json";
		for( lineage in ["upstream", "fork"] ) {
			var t = SaveNames.legacyTable(lineage);
			var info = SaveData.readLegacy(fx, "fx", lineage);
			var want = [t[300], t[301], t[302]];
			var what = "migrar con " + lineage + " (" + want.join(", ") + ")";
			check(what + ": inventario", [for( i in 0...3 ) name(info.inv.t[i].k)].join(",") == want.join(","), [for( i in 0...3 ) name(info.inv.t[i].k)].join(","));
			check(what + ": un bloque de siempre", name(info.inv.t[3].k) == t[5] && info.inv.t[3].n == 10);
			check(what + ": terreno", name(editAt(info.edits, 1000)) == want[0] && name(editAt(info.edits, 2000)) == want[1] && name(editAt(info.edits, 3000)) == want[2]);
			check(what + ": agua con nivel y mar", editAt(info.edits, 4000) == (idx(BWater) | (3 << 16)) && editAt(info.edits, -1) == 40 && editAt(info.edits, -2) == 3);
			check(what + ": nave", name(editAt(info.shipEdits, 500)) == want[1]);
			check(what + ": planeta visitado", name(editAt(info.uni.planets[0].edits, 10)) == want[2]);
			check(what + ": cantina", name(info.chests[0].t[0].k) == want[0]);
			check(what + ": precios", name(Std.parseInt(info.market.items[0].key.substr(1))) == want[0] && info.market.items[1].key == "c1");
			check(what + ": tutorial", name(info.tuto.spots[3]) == want[1]);
			check(what + ": cargas", [for( c in info.inv.charges ) SaveNames.chargeName(c.c) + "x" + c.n].join(",") == "CYellowx5,CBonusx2");
			check(what + ": kubes del editor (editorKubes)", name(editAt(info.edits, 5000)) == "editor:prueba#1" && name(info.inv.t[4].k) == "editor:prueba#2" && info.inv.t[4].n == 7);
			// y su .g55 sale igual
			same(what + ": ida y vuelta", norm(SaveArchive.decode(SaveArchive.encode(info, null), "fx")), norm(info));
		}
		// en la carpeta: .json y .png de antes -> .g55, con copia en saves/backups; y otra vez con la otra tabla
		var id = "savetest_migrar", mine = SaveNames.lineage(), other = mine == "fork" ? "upstream" : "fork";
		sys.io.File.copy(fx, SaveData.jsonPath(id));
		sys.io.File.saveBytes(SaveData.thumbPath(id), THUMB);
		var l = [for( x in SaveData.list() ) if( x.id == id ) x];
		check("la de antes en la lista", l.length == 1 && l[0].legacy == true && l[0].name == "Partida de antes");
		check("la de antes: antigua (version 0)", l[0].oldGeneration == true);
		var m = SaveData.read(id);
		check("migrada al leerla", m != null, SaveData.lastError);
		var bk = SaveData.backupDir();
		check(".json y .png a saves/backups", exists(SaveData.archivePath(id)) && !exists(SaveData.jsonPath(id)) && !exists(SaveData.thumbPath(id))
			&& exists(bk + "/" + id + ".json") && exists(bk + "/" + id + ".png"));
		check("con su miniatura", SaveData.thumb(id) != null && SaveData.thumb(id).compare(THUMB) == 0);
		check("con la tabla de " + mine, m != null && name(m.inv.t[0].k) == SaveNames.legacyTable(mine)[300]);
		l = [for( x in SaveData.list() ) if( x.id == id ) x];
		check("en la lista como .g55", l.length == 1 && l[0].legacy == null && l[0].listOnly == true && l[0].name == "Partida de antes");
		var m2 = try SaveData.migrate(id, other) catch( e : Dynamic ) null;
		check("otra vez con la tabla de " + other, m2 != null && name(m2.inv.t[0].k) == SaveNames.legacyTable(other)[300]);
		check("y se lee asi", name(SaveData.read(id).inv.t[0].k) == SaveNames.legacyTable(other)[300]);
		SaveData.delete(id);
		for( e in [".json", ".png"] ) if( exists(bk + "/" + id + e) ) sys.FileSystem.deleteFile(bk + "/" + id + e);
		// lo que falta toma su valor de siempre; lo mal formado es un error con el nombre del campo
		var min = SaveData.readLegacy(FIXTURES + "/legacy_minima.json", "min", mine);
		same("lo que falta: inventario inicial", min.inv, Inv.defaults());
		check("lo que falta: sin universo ni cambios", min.uni == null && min.edits.length == 0 && min.name == "min" && min.sizeChunks == 1);
		var err = try {
			SaveData.readLegacy(FIXTURES + "/legacy_mal.json", "mal", mine);
			null;
		} catch( e : SaveError ) e.msg;
		check("mal formado: error con el campo", err != null && err.indexOf("inv") >= 0, err);
		id = "savetest_mal";
		sys.io.File.copy(FIXTURES + "/legacy_mal.json", SaveData.jsonPath(id));
		l = [for( x in SaveData.list() ) if( x.id == id ) x];
		check("mal formada: ilegible en la lista", l.length == 1 && l[0].unreadable != null && l[0].unreadable.indexOf("inv") >= 0, l.length == 1 ? l[0].unreadable : null);
		check("mal formada: no se abre", SaveData.read(id) == null && SaveData.lastError.indexOf("inv") >= 0, SaveData.lastError);
		check("mal formada: no se toca", exists(SaveData.jsonPath(id)) && !exists(SaveData.archivePath(id)));
		SaveData.delete(id);
	}

	// ---------------------------------------------------------------- mejoras de la ESCorp

	static function upgrades() {
		var info = rich("Mejoras");
		info.upgrades = [EscorpUpgrades.KEEP_COMET, EscorpUpgrades.KEEP_MAIN];
		info.upgradesOff = [EscorpUpgrades.KEEP_COMET];
		info.keepMainPlanet = info.uni.main;
		info.upgradeLevels = new haxe.DynamicAccess<Int>();
		info.upgradeLevels.set(EscorpUpgrades.STORAGE_SLOTS, 8);
		info.upgradeLevels.set(EscorpUpgrades.STORAGE_CHARGES, 2);
		info.upgradeLevels.set(EscorpUpgrades.BUOY, 4);
		info.upgradeLevels.set(EscorpUpgrades.LICENSES, 3);
		var st = StorageData.ensure(info);
		check("stockage con los 8 niveles: 20 casillas", st.t.length == 20, "" + st.t.length);
		st.t[17] = { k : idx(BWood), n : 5 };
		// 20 rosas en el inventario: una partida de antes del maximo de 10
		var pink = Type.enumIndex(CPink);
		info.inv.charges = [for( c in info.inv.charges ) if( c.c != pink ) c];
		info.inv.charges.push({ c : pink, n : 20 });
		var j = SaveData.fromObject(haxe.Json.parse(haxe.Json.stringify(info)), info.id);
		same("mejoras: ida y vuelta por JSON (servidor)", norm(j), norm(info));
		var back = SaveArchive.decode(SaveArchive.encode(info, THUMB), info.id);
		same("mejoras: ida y vuelta por el .g55", norm(back), norm(info));
		check("mejoras: niveles, bouees e interruptores tras el .g55", EscorpUpgrades.level(back, EscorpUpgrades.STORAGE_SLOTS) == 8
			&& EscorpUpgrades.buoys(back) == 4 && EscorpUpgrades.has(back, EscorpUpgrades.KEEP_MAIN) && EscorpUpgrades.isOn(back, EscorpUpgrades.KEEP_MAIN)
			&& EscorpUpgrades.has(back, EscorpUpgrades.KEEP_COMET) && !EscorpUpgrades.isOn(back, EscorpUpgrades.KEEP_COMET)
			&& Licenses.max(back) == Licenses.MAX + 3);
		check("stockage de 20: cada pila en su casilla", back.storage.t.length == 20 && back.storage.t[17] != null && back.storage.t[17].n == 5
			&& back.storage.t[16] == null && back.storage.t[0] != null);
		check("stockage: los contadores de 2 niveles", StorageData.chargeMax(back).join(",") == "72,36,6,-1", StorageData.chargeMax(back).join(","));
		check("20 rosas en el inventario (maximo 10): se quedan", Lambda.exists(back.inv.charges, c -> c.c == pink && c.n == 20));
		// partida de antes: sin los campos de las mejoras, todo a 0 y lo de serie
		var o : Dynamic = haxe.Json.parse(haxe.Json.stringify(info));
		for( f in ["upgrades", "upgradeLevels", "upgradesOff", "keepMainPlanet"] ) Reflect.deleteField(o, f);
		o.storage = { t : [null, { k : idx(BWood), n : 3 }, null, null], charges : [] };
		var old = SaveData.fromObject(o, "antes");
		check("partida de antes: sin mejoras", EscorpUpgrades.level(old, EscorpUpgrades.STORAGE_SLOTS) == 0 && EscorpUpgrades.buoys(old) == 0
			&& !EscorpUpgrades.has(old, EscorpUpgrades.KEEP_MAIN) && old.keepMainPlanet == null && old.upgradesOff == null);
		check("partida de antes: stockage, contadores y licencias de serie", StorageData.blockSlots(old) == 4
			&& StorageData.chargeMax(old).join(",") == "24,12,2,-1" && Licenses.max(old) == Licenses.MAX);
		check("partida de antes: su stockage igual", old.storage.t.length == 4 && old.storage.t[1] != null && old.storage.t[1].n == 3);
		// mal formado: error con el nombre del campo
		o.upgradeLevels = [1, 2];
		var err = try {
			SaveData.fromObject(o, "mal");
			null;
		} catch( e : SaveError ) e.msg;
		check("upgradeLevels mal formado: error con el campo", err != null && err.indexOf("upgradeLevels") >= 0, err);
		// KEEP_MAIN va con su planeta: con otro principal ya no vale (Licenses.setMain la quita; aqui, una partida tocada a mano)
		back.uni.main = 2;
		check("KEEP_MAIN de otro planeta principal: no vale", !EscorpUpgrades.has(back, EscorpUpgrades.KEEP_MAIN));
	}

	// ---------------------------------------------------------------- eventos del calendario

	/** genera un planeta de una vez */
	static function generate( w : WorldData ) : WorldData {
		while( !w.genStep(haxe.Timer.stamp(), 1000) ) {}
		return w;
	}

	static function hasTree( w : WorldData ) return Lambda.exists(w.anomalies(), a -> a.n == "christmastree");

	/**
	 * Eventos del calendario (CalendarEvents): un planeta guarda los de su primera generacion (SaveInfo.events, UniPlanet.events,
	 * como su version del generador) y se genera siempre con ellos, no con la fecha de hoy. El sitio de la nave (shipAt) del planeta
	 * actual y de los visitados, y un planeta de un generador mas reciente que este (isNewerGeneration)
	 */
	static function calendarEvents() {
		var keep = CalendarEvents.forcedDay;
		CalendarEvents.forcedDay = 1215;
		// semilla 5, BIMars de 1: con christmas tiene el sapin (port/headless/gen_ref.txt)
		var info = SaveData.create("Navidad", 5, "BIMars", 1, true);
		check("eventos: partida nueva en diciembre, su planeta con christmas", info.events != null && info.events.join(",") == "christmas", Std.string(info.events));
		info.shipAt = { x : 40, y : 50 };
		info.uni = { seed : 5, planetId : 0, pos : [2, 0], start : { seed : 5, biome : "BIMars", size : 1 }, planets : [
				{ id : 3, edits : [], genVersion : gen.Generator.VERSION, events : ["christmas"], shipAt : { x : 7, y : 8 }, seed : 5, biome : "BIMars", size : 1 },
				{ id : 4, edits : [], genVersion : 2, seed : 6, biome : "BIMoon", size : 1 },
			], licenses : [0, 3, 4] };
		check("eventos: guardar", SaveData.write(info, null), SaveData.lastError);
		CalendarEvents.forcedDay = 105;
		var back = SaveData.read(info.id);
		check("eventos: en enero la partida sigue con christmas (planeta actual y visitado)", back != null && back.events != null && back.events.join(",") == "christmas"
			&& back.uni.planets[0].events != null && back.uni.planets[0].events.join(",") == "christmas" && back.uni.planets[1].events == null);
		check("eventos: el sitio de la nave del planeta actual y del visitado", back != null && back.shipAt != null && back.shipAt.x == 40 && back.shipAt.y == 50
			&& back.uni.planets[0].shipAt != null && back.uni.planets[0].shipAt.x == 7 && back.uni.planets[1].shipAt == null);
		var dec = generate(new WorldData(back.seed, back.biome, back.sizeChunks, back.edits, null, SaveData.genVersion(back.genVersion), back.events));
		check("eventos: en enero el sapin sigue en su mundo", hasTree(dec));
		check("eventos: KubData lista el sapin (un planeta de la partida lo tiene)", CalendarEvents.inSave(back, "christmas")
			&& !CalendarEvents.isActive("christmas"));
		// una partida de antes: sus planetas no guardaban eventos (null), no les sale ni en diciembre
		CalendarEvents.forcedDay = 1215;
		var o : Dynamic = haxe.Json.parse(haxe.Json.stringify(back));
		Reflect.deleteField(o, "events");
		for( p in (o.uni.planets : Array<Dynamic>) ) Reflect.deleteField(p, "events");
		var old = SaveData.fromObject(o, "antes");
		check("eventos: partida de antes, sin eventos guardados", old.events == null && old.uni.planets[0].events == null && !CalendarEvents.inSave(old, "christmas"));
		var oldWorld = generate(new WorldData(old.seed, old.biome, old.sizeChunks, old.edits, null, SaveData.genVersion(old.genVersion), old.events));
		check("eventos: planeta de antes, en diciembre sin sapin (el terreno de siempre)", !hasTree(oldWorld) && oldWorld.cellHash() != dec.cellHash());
		// los ids que esta version no conoce se guardan tal cual (los de una version mas reciente)
		back.events = ["christmas", "evento_futuro"];
		var j = SaveArchive.decode(SaveArchive.encode(back, null), back.id);
		check("eventos: un id desconocido se guarda tal cual", j.events.join(",") == "christmas,evento_futuro");
		SaveData.delete(info.id);
		CalendarEvents.forcedDay = keep;
		// un planeta de un generador mas reciente que este (otra version o linea del juego): se avisa y se genera con el de ahora
		var newer = SaveData.create("Mas reciente", 5, "BIMars", 1, true);
		check("generador: partida de ahora, no es mas reciente", !SaveData.isNewerGeneration(newer));
		newer.genVersion = gen.Generator.VERSION + 1;
		check("generador: planeta actual de una version posterior: mas reciente", SaveData.isNewerGeneration(newer) && !SaveData.isOldGeneration(newer));
		newer.genVersion = gen.Generator.VERSION;
		newer.uni = { seed : 5, planetId : 0, pos : [2, 0], start : { seed : 5, biome : "BIMars", size : 1 }, planets : [{ id : 2, edits : [], genVersion : gen.Generator.VERSION + 1 }] };
		check("generador: planeta visitado de una version posterior: mas reciente", SaveData.isNewerGeneration(newer));
		var cur = generate(new WorldData(5, "BIMars", 1, null, null, gen.Generator.VERSION));
		var fut = generate(new WorldData(5, "BIMars", 1, null, null, gen.Generator.VERSION + 1));
		check("generador: una version posterior se genera con la de ahora", @:privateAccess fut.gen.version == gen.Generator.VERSION && fut.cellHash() == cur.cellHash());
	}

	/**
	 * Un bloque de remplazo (nombre desconocido, o kube del editor en aventura) en los cambios del terreno: la celda tiene el suyo y
	 * no el BKubeMystery de siempre, asi al romperlo suelta el suyo, que se guarda con su nombre (antes se perdia: WorldData.localId)
	 */
	static function replacementCells() {
		var r = SaveNames.resolve("BDesconocidoRoto"), ed = SaveNames.placeholderFor("editor:savetest#3");
		var w = generate(new WorldData(5, "BIAutumn", 1, [cell(10, 10, 100), r.index, cell(11, 10, 100), ed.index], null, gen.Generator.VERSION));
		var b = w.block(10, 10, 100), e = w.block(11, 10, 100);
		check("remplazo en el terreno: la celda tiene el suyo", b == r && e == ed, (b == null ? "aire" : name(b.index)) + " " + (e == null ? "aire" : name(e.index)));
		var drop = b == null ? null : b.getDrop(), edrop = e == null ? null : e.getDrop();
		check("remplazo en el terreno: al romperlo suelta el suyo, con su nombre", drop != null && name(drop.b.index) == "BDesconocidoRoto"
			&& edrop != null && name(edrop.b.index) == "editor:savetest#3");
		// puesto otra vez (desde el inventario) y guardado: con su nombre; un bloque de siempre sigue siendo el de su BlockKind
		w.setBlock(10, 10, 100, null);
		w.setBlock(12, 10, 100, r);
		w.setBlock(13, 10, 100, Block.get(BKubeMystery));
		check("remplazo puesto otra vez: el suyo", w.block(12, 10, 100) == r && w.block(13, 10, 100) == Block.get(BKubeMystery)
			&& w.block(13, 10, 100) != r);
		var e2 = w.editsFlat();
		check("remplazo puesto otra vez: se guarda el suyo", editAt(e2, cell(12, 10, 100)) == r.index && editAt(e2, cell(13, 10, 100)) == idx(BKubeMystery),
			editAt(e2, cell(12, 10, 100)) + " " + editAt(e2, cell(13, 10, 100)));
		savedEditsOutside();
	}

	/**
	 * Cambios guardados fuera del mundo (una partida rota o hecha a mano): no se ponen, como los del servidor (NetSanitize.netEdits),
	 * y los de dentro si. Antes una clave de mas de size * size columnas escribia fuera de WorldData.cells (el juego se cerraba al
	 * cargar la partida)
	 */
	static function savedEditsOutside() {
		var size = Const.SIZE, lamp = idx(BLamp), far = 0xFFFE;
		var w = try generate(new WorldData(5, "BIAutumn", 1, [cell(10, 10, 100), lamp, size * size << World.ZBITS, lamp, (size * size + 7) << World.ZBITS | 3, lamp,
			0x7FFFFFF0, lamp, cell(11, 10, 100), far, cell(12, 10, 100), lamp | (3 << 16), -1, 40], null, gen.Generator.VERSION)) catch( e : Dynamic ) {
			check("cambios guardados fuera del mundo: sin excepciones", false, Std.string(e));
			null;
		}
		if( w == null ) return;
		var e = w.editsFlat();
		var outside = [for( i in 0...e.length >> 1 ) if( e[i * 2] >= 0 && e[i * 2] >> World.ZBITS >= size * size ) e[i * 2]];
		check("cambios guardados fuera del mundo: no se ponen", outside.length == 0, outside.join(","));
		check("cambios guardados fuera del mundo: los de dentro si", w.block(10, 10, 100) == Block.get(BLamp) && editAt(e, cell(12, 10, 100)) == lamp | (3 << 16));
		check("cambios guardados con un bloque que no existe: aire", w.block(11, 10, 100) == null && editAt(e, cell(11, 10, 100)) != far);
	}

	// ---------------------------------------------------------------- recuperacion

	static function recovery() {
		var id = "savetest_recuperar", path = SaveData.archivePath(id);
		// v1 en .bak (el de antes), v2 en .g55, v3 en .tmp (el ultimo, sin renombrar)
		var v = [for( i in 1...4 ) {
			var x = SaveData.create("v" + i, i, "BIAutumn", 1, true);
			x.id = id;
			SaveArchive.encode(x, null);
		}];
		var state = ["falta", "entero", "cortado"];
		for( g in 0...3 ) for( t in 0...3 ) for( k in 0...3 ) {
			if( g == 0 && t == 0 && k == 0 ) continue;
			SaveData.delete(id);
			function put( p : String, s : Int, b : haxe.io.Bytes ) {
				if( s == 1 ) sys.io.File.saveBytes(p, b) else if( s == 2 ) sys.io.File.saveBytes(p, b.sub(0, b.length >> 1));
			}
			put(path, g, v[1]);
			put(path + ".tmp", t, v[2]);
			put(path + ".bak", k, v[0]);
			var want = t == 1 ? "v3" : g == 1 ? "v2" : k == 1 ? "v1" : null;
			var what = "recuperar (.g55 " + state[g] + ", .tmp " + state[t] + ", .bak " + state[k] + ")";
			var l = [for( x in SaveData.list() ) if( x.id == id ) x];
			check(what + ": en la lista como " + (want == null ? "ilegible" : want), l.length == 1 && (want == null ? l[0].unreadable != null : l[0].name == want),
				l.length == 1 ? l[0].name + " " + l[0].unreadable : l.length + " filas");
			var r = SaveData.read(id);
			check(what + ": se lee " + (want == null ? "nada" : want), want == null ? r == null : r != null && r.name == want, r == null ? SaveData.lastError : r.name);
			if( want == null ) continue;
			var b = exists(path) ? sys.io.File.getBytes(path) : null;
			check(what + ": queda en .g55", b != null && SaveArchive.check(b) && SaveArchive.decode(b, id).name == want);
			check(what + ": sin .tmp", !exists(path + ".tmp"));
			check(what + ": se vuelve a leer igual", SaveData.read(id) != null && SaveData.read(id).name == want);
		}
		SaveData.delete(id);
		zipSizes();
	}

	/**
	 * Un .g55 con tamanos falsos en su directorio central (SaveArchive.sizeMax): se ve como ilegible en la lista y no se lee, sin
	 * reservar lo que dice. Antes, con 2 GiB en meta.json, el juego se quedaba sin memoria al abrir la lista de partidas
	 */
	static function zipSizes() {
		var id = "savetest_tamanos", path = SaveData.archivePath(id);
		var x = rich("Tamanos");
		x.id = id;
		var good = SaveArchive.encode(x, THUMB);
		// las entradas del directorio central y, con patched, una copia con value en at (20: csize, 24: usize) en las de names
		function entries( b : haxe.io.Bytes, f : String -> Int -> Void ) {
			var e = b.length - 22;
			while( b.getInt32(e) != 0x06054B50 ) e--;
			var p = b.getInt32(e + 16);
			for( _ in 0...b.getUInt16(e + 10) ) {
				var nl = b.getUInt16(p + 28);
				f(b.getString(p + 46, nl), p);
				p += 46 + nl + b.getUInt16(p + 30) + b.getUInt16(p + 32);
			}
		}
		function patched( names : Array<String>, at : Int, value : Int ) : haxe.io.Bytes {
			var b = good.sub(0, good.length);
			entries(b, function( n, p ) if( names.indexOf(n) >= 0 ) b.setInt32(p + at, value));
			return b;
		}
		var bigOnes = [];
		entries(good, function( n, _ ) if( n != "meta.json" && n != "thumb.png" ) bigOnes.push(n));
		var cases = [
			{ what : "meta.json de 2 GiB", b : patched(["meta.json"], 24, 0x7FFFFFF0) },
			{ what : "meta.json de tamano negativo", b : patched(["meta.json"], 24, -5) },
			{ what : "meta.json de 2 MiB", b : patched(["meta.json"], 24, 2 << 20) },
			{ what : "miniatura de 2 MiB", b : patched(["thumb.png"], 24, 2 << 20) },
			{ what : "game.json de 2 GiB", b : patched(["game.json"], 24, 0x7FFFFFF0) },
			{ what : "planets/current.bin de 100 MiB", b : patched(["planets/current.bin"], 24, 100 << 20) },
			{ what : "meta.json comprimido de 2 GiB", b : patched(["meta.json"], 20, 0x7FFFFFF0) },
			{ what : bigOnes.length + " entradas de 64 MiB", b : patched(bigOnes, 24, 64 << 20) },
		];
		check("zip: " + bigOnes.length + " entradas aparte de meta.json y la miniatura (mas de 256 MiB con 64 MiB cada una)", bigOnes.length >= 4, bigOnes.join(","));
		for( c in cases ) {
			SaveData.delete(id);
			sys.io.File.saveBytes(path, c.b);
			var l = try [for( s in SaveData.list() ) if( s.id == id ) s] catch( e : Dynamic ) null;
			check("zip con " + c.what + ": ilegible en la lista", l != null && l.length == 1 && l[0].unreadable != null, l == null ? "excepcion" : l.length == 1 ? l[0].name : "" + l.length);
			check("zip con " + c.what + ": no se lee", SaveData.read(id) == null && !SaveArchive.check(c.b));
			if( c.what.indexOf("miniatura") >= 0 ) check("zip con " + c.what + ": sin miniatura", (try SaveData.thumb(id) catch( e : Dynamic ) null) == null);
		}
		SaveData.delete(id);
		sys.io.File.saveBytes(path, good);
		var l = [for( s in SaveData.list() ) if( s.id == id ) s];
		var r = SaveData.read(id);
		check("zip normal: en la lista y se lee", l.length == 1 && l[0].unreadable == null && r != null && r.name == "Tamanos" && SaveData.thumb(id) != null);
		SaveData.delete(id);
	}

	// ---------------------------------------------------------------- ajustes

	/**
	 * settings.json roto o editado a mano (Settings.load): sensibilidad, volumen y limite de FPS de los que dejan Opciones, campo de
	 * vision de 30 a 120; lo que no es un numero deja el de antes
	 */
	static function settingsBounds() {
		var path = Settings.dir() + "/settings.json";
		var before = exists(path) ? sys.io.File.getContent(path) : null;
		function load( json : String ) : String {
			sys.io.File.saveContent(path, json);
			Settings.fov = 70;
			Settings.mouseSens = 1;
			Settings.volume = 80;
			Settings.maxFps = 0;
			Settings.load();
			return "fov=" + Settings.fov + " sens=" + Settings.mouseSens + " vol=" + Settings.volume + " fps=" + Settings.maxFps;
		}
		var got = load('{"fov":100000,"mouseSens":-50,"volume":1e9,"maxFps":-5}');
		check("ajustes muy grandes o negativos: dentro de lo que dejan Opciones", Settings.fov == Settings.FOV_MAX && Settings.mouseSens == Settings.SENS_MIN
			&& Settings.volume == 100 && Settings.maxFps == 0, got);
		got = load('{"fov":-3,"mouseSens":1e300,"volume":-20,"maxFps":7}');
		check("ajustes muy pequenos: dentro de lo que dejan Opciones", Settings.fov == Settings.FOV_MIN && Settings.mouseSens == Settings.SENS_MAX
			&& Settings.volume == 0 && Settings.maxFps == 0, got);
		got = load('{"fov":"x","mouseSens":true,"volume":[1],"maxFps":"60"}');
		check("ajustes que no son numeros: los de antes", Settings.fov == 70 && Settings.mouseSens == 1 && Settings.volume == 80 && Settings.maxFps == 0, got);
		got = load('{"fov":90,"mouseSens":1.7,"volume":35,"maxFps":144}');
		check("ajustes de Opciones: tal cual", Settings.fov == 90 && Settings.mouseSens == 1.7 && Settings.volume == 35 && Settings.maxFps == 144, got);
		if( before == null ) sys.FileSystem.deleteFile(path) else sys.io.File.saveContent(path, before);
	}

	// ---------------------------------------------------------------- multijugador

	/**
	 * Multijugador: los ids en el mapa de los sistemas de otros jugadores (ForeignMap) son los mismos con cualquier orden de la
	 * lista del servidor (SForeign: cambia al reiniciar y con cada planeta guardado) y con una galaxia mas o menos. La nave guardada
	 * junto a uno de sus planetas (uni.pos) aparecia junto al sistema de otro jugador
	 */
	static function foreignMapIds() {
		function galaxy( pub : String, owner : String, seed : Int ) : Msg.NetForeign {
			var d = ExpData.ExpOffline.make(seed);
			var p = d.systems[0].planets[0];
			return { pub : pub, owner : owner, seed : seed, startSeed : 0, startBiome : "", startSize : 0, gone : [],
				planets : [{ pid : p.id, status : Type.enumIndex(ExpData.ExpPlanetStatus.PVisit), guest : false }] };
		}
		var a = galaxy("a1b2c3d4e5f60718", "Geodude", 111), b = galaxy("ffee000011112222", "Switool", 222);
		var c = galaxy("0000aaaa0000bbbb", "Autre", 333);
		var pa = a.planets[0].pid;
		var id1 = ForeignMap.mapIdOf([a, b], a.pub, pa);
		var id2 = ForeignMap.mapIdOf([b, a], a.pub, pa);
		var id3 = ForeignMap.mapIdOf([c, b, a], a.pub, pa);
		check("mapa ajeno: el planeta de otro jugador tiene el mismo id con la lista en otro orden y con otra galaxia",
			id1 >= 0 && id1 == id2 && id1 == id3, id1 + " " + id2 + " " + id3);
		// la nave guardada junto a el: con la lista en otro orden, junto al de esa galaxia
		var d = ExpData.ExpOffline.make(1, null, null, [2, id1]);
		ForeignMap.inject(d, [c, b, a]);
		var at = switch( d.shipPos ) { case PPlanet(id): ForeignMap.target(id); default: null; };
		var sys = null;
		for( s in d.systems ) for( p in s.planets ) if( p.id == id1 ) sys = s;
		check("mapa ajeno: la nave guardada junto a un planeta de otro jugador sigue junto a el con la lista en otro orden",
			at != null && at.pub == a.pub && at.pid == pa && sys != null && sys.name.indexOf("Geodude") >= 0, at == null ? "-" : at.pub + " " + (sys == null ? "-" : sys.name));
		// los ids de antes (BASE + el orden de la lista) que guardan unas partidas no caen en ningun sistema de ahora
		var low = true;
		for( s in d.systems ) if( ForeignMap.isForeign(s.id) && s.id < ForeignMap.BASE + 1000 ) low = false;
		check("mapa ajeno: los ids nuevos no se cruzan con los de antes", low);
		lanReplies();
	}

	/**
	 * Multijugador: el mapa de otros jugadores con lo que manda un servidor roto u hostil. NetSanitize.foreign deja igual la lista
	 * de un servidor de verdad y quita lo que no manda ninguno: la misma galaxia dos veces, mas planetas de los que tiene y
	 * galaxias mas alla de FOREIGN_SYSTEMS (2000 galaxias de 1000 sistemas desaparecidos caben en una trama y el mapa tardaba
	 * minutos). ForeignMap.inject da los huecos de siempre, sin mirar cada vez todos los ocupados, y acaba con todos ocupados
	 * (antes buscaba un hueco libre sin fin)
	 */
	static function foreignHostile() {
		var visit = Type.enumIndex(ExpData.ExpPlanetStatus.PVisit);
		function galaxy( pub : String, seed : Int, gone : Int, planets : Int ) : Msg.NetForeign {
			return { pub : pub, owner : "P" + seed, seed : seed, startSeed : 0, startBiome : "", startSize : 0,
				gone : [for( i in 0...gone ) i == 0 ? 0 : ExpData.ExpOffline.SYSTEMS + i - 1],
				planets : [for( i in 0...planets ) { pid : (i >> 2) * 10 + (i & 3), status : visit, guest : false }] };
		}
		function pubs( l : Array<Msg.NetForeign> ) return [for( f in l ) f.pub].join(",");
		var real = [galaxy("ffee000011112222", 2, 3, 12), galaxy("a1b2c3d4e5f60718", 1, 0, NetSanitize.FOREIGN_PLANETS), galaxy("0000aaaa0000bbbb", 3, 0, 4)];
		var out = NetSanitize.foreign(real);
		check("mapa ajeno hostil: la lista de un servidor de verdad queda igual", out.length == 3 && out[0] == real[0] && out[1] == real[1] && out[2] == real[2], pubs(out));
		out = NetSanitize.foreign([real[1], galaxy(real[1].pub, 9, 0, 4), galaxy("bbbb", 4, 0, 1024)]);
		check("mapa ajeno hostil: cada galaxia una vez (la primera) y con " + NetSanitize.FOREIGN_PLANETS + " planetas como mucho",
			out.length == 2 && out[0] == real[1] && out[1].pub == "bbbb" && out[1].planets.length == NetSanitize.FOREIGN_PLANETS, pubs(out));
		var nulls = galaxy("dddd", 6, 0, 1);
		nulls.planets = null;
		check("mapa ajeno hostil: sin mas desaparecidos de los que caben en Msg ni listas nulas",
			NetSanitize.foreign([galaxy("cccc", 5, NetSanitize.GONE_MAX + 1, 1), nulls, null]).length == 0 && NetSanitize.foreign(null).length == 0);
		var big = [for( i in 0...Msg.PLAYERS_MAX ) galaxy(StringTools.hex(i, 16), i, 0, 4)];
		check("mapa ajeno hostil: la lista mas larga sin desaparecidos que cabe en Msg, entera", NetSanitize.foreign(big).length == big.length);
		// 2000 galaxias de 1000 desaparecidos, en otro orden (7919 es primo): las que caben, por orden de id publico
		var heavy = [for( i in 0...2000 ) galaxy(StringTools.hex((i * 7919) % 2000, 16), i, 1000, 4)];
		var kept = NetSanitize.foreign(heavy);
		heavy.reverse();
		var kept2 = NetSanitize.foreign(heavy);
		var total = 0;
		for( f in kept ) total += ExpData.ExpOffline.SYSTEMS + f.gone.length;
		var names = [for( f in kept ) f.pub], names2 = [for( f in kept2 ) f.pub];
		names.sort(Reflect.compare);
		names2.sort(Reflect.compare);
		var fit = Std.int(NetSanitize.FOREIGN_SYSTEMS / (ExpData.ExpOffline.SYSTEMS + 1000));
		check("mapa ajeno hostil: con muchos desaparecidos, las galaxias que caben en " + NetSanitize.FOREIGN_SYSTEMS + " sistemas, las mismas en cualquier orden",
			kept.length == fit && total <= NetSanitize.FOREIGN_SYSTEMS && names.join(",") == names2.join(",")
			&& names.join(",") == [for( i in 0...fit ) StringTools.hex(i, 16)].join(","), kept.length + " " + total + " " + names.slice(0, 3));
		@:privateAccess {
			// la misma galaxia muchas veces (inject no la quita, solo acaba), con sus huecos al final: los que da mirarlos uno tras otro
			var pub = null, k = 0;
			while( pub == null ) {
				var p = StringTools.hex(k++, 16);
				if( ForeignMap.slotOf(p, 0) >= ForeignMap.SLOTS - 25 ) pub = p;
			}
			var g = galaxy(pub, 77, 0, NetSanitize.FOREIGN_PLANETS), copies = 300;
			var d = ExpData.ExpOffline.make(1);
			ForeignMap.inject(d, [for( _ in 0...copies ) g]);
			var used = new Map<Int, Bool>(), want = [];
			var fd = ExpData.ExpOffline.make(g.seed);
			for( _ in 0...copies ) for( s in fd.systems ) {
				var slot = ForeignMap.slotOf(pub, s.id);
				while( used.exists(slot) ) slot = (slot + 1) % ForeignMap.SLOTS;
				used.set(slot, true);
				want.push(ForeignMap.FIRST + slot);
			}
			var got = [for( s in d.systems ) if( ForeignMap.isForeign(s.id) ) s.id];
			check("mapa ajeno hostil: la misma galaxia " + copies + " veces, los huecos de siempre (dando la vuelta al final)",
				got.length == want.length && got.join(",") == want.join(","), got.length + " / " + want.length);
			// mas sistemas que huecos: todos ocupados y el resto fuera
			d = ExpData.ExpOffline.make(1);
			ForeignMap.inject(d, [for( _ in 0...Std.int(ForeignMap.SLOTS / ExpData.ExpOffline.SYSTEMS) + 1 ) g]);
			var n = 0;
			for( s in d.systems ) if( ForeignMap.isForeign(s.id) ) n++;
			check("mapa ajeno hostil: con mas sistemas que huecos, inject acaba con todos ocupados", n == ForeignMap.SLOTS, "" + n);
		}
	}

	/**
	 * Respuestas a la sonda de la red local (ServerProbe.pump) de alguien que contesta lo que quiere: un puerto en el que no se puede
	 * entrar no cuenta, como mucho LAN_MAX partidas (las que ya no contestan dejan su sitio) y el nombre sin invisibles ni cambios
	 * de sentido (SafeText.clean). Antes cada puerto era una partida mas, sin limite
	 */
	static function lanReplies() {
		var fake = new sys.net.UdpSocket();
		fake.bind(new sys.net.Host("127.0.0.1"), 0);
		fake.setBlocking(false);
		var probe = new MultiServers.ServerProbe();
		probe.probe("127.0.0.1", fake.host().port);
		var from = new sys.net.Address(), buf = haxe.io.Bytes.alloc(64), n = -1, t0 = haxe.Timer.stamp();
		while( n < 0 && haxe.Timer.stamp() - t0 < 3 ) {
			n = try fake.readFrom(buf, 0, buf.length, from) catch( e : Dynamic ) -1;
			if( n < 0 ) Sys.sleep(0.01);
		}
		check("red local: la sonda llega", n == 4 && buf.getString(0, 4) == "G55?");
		function reply( port : Int, name : String ) {
			var b = haxe.io.Bytes.ofString("G55!" + haxe.Json.stringify({ port : port, name : name, version : GameVersion.VERSION, players : 1 }));
			fake.sendTo(b, 0, b.length, from);
		}
		function pump() for( _ in 0...30 ) {
			probe.pump();
			Sys.sleep(0.005);
		}
		for( p in [0, -1, 65536, 100000] ) reply(p, "Puerto " + p);
		reply(39999, "‮etirepmi​ Partida⁦");
		for( i in 0...60 ) reply(40000 + i, "Partida " + i);
		pump();
		var keys = [for( k in probe.lan.keys() ) k];
		var bad = [for( k in keys ) { var p = Std.parseInt(k.substr(k.lastIndexOf(":") + 1)); if( p < 1 || p > 65535 ) k; }].filter(k -> k != null);
		check("red local: sin puertos en los que no se puede entrar", bad.length == 0 && probe.results.get("127.0.0.1:0") == null, bad.join(" "));
		check("red local: como mucho " + MultiServers.ServerProbe.LAN_MAX + " partidas", keys.length == MultiServers.ServerProbe.LAN_MAX, "" + keys.length);
		var odd = probe.results.get("127.0.0.1:39999");
		check("red local: el nombre sin invisibles ni cambios de sentido", odd != null && odd.name.indexOf("‮") < 0 && odd.name.indexOf("​") < 0
			&& odd.name.indexOf("⁦") < 0 && odd.name.indexOf("Partida") >= 0, odd == null ? "-" : odd.name);
		// las que ya no contestan dejan su sitio a una nueva
		for( k in keys ) probe.results.get(k).seen -= 60;
		reply(41000, "Nueva");
		pump();
		check("red local: una nueva entra en lugar de las que ya no contestan", probe.lan.exists("127.0.0.1:41000") && Lambda.count(probe.lan) <= MultiServers.ServerProbe.LAN_MAX,
			"" + Lambda.count(probe.lan));
		probe.dispose();
		fake.close();
	}

	/** la partida que manda el servidor (SRecord) con bloques y cargas que este juego no tiene: NetSanitize.sanitizeRecord */
	// ---------------------------------------------------------------- bioma desconocido

	static function unknownBiome() {
		var info = rich("Bioma desconocido"), future = "BIBiomaFuturo", def = SaveNames.DEFAULT_BIOME;
		info.biome = future;
		info.uni.start.biome = future;
		info.uni.planets[1].biome = future;
		var back = SaveArchive.decode(SaveArchive.encode(info, THUMB), info.id);
		check("bioma desconocido: el planeta actual pasa a Terres Rouges", back.biome == def, back.biome);
		check("bioma desconocido: el de salida y el visitado tambien", back.uni.start.biome == def && back.uni.planets[1].biome == def);
		check("bioma desconocido: los conocidos no cambian", back.uni.planets[0].biome == "BIAutumn" && SaveNames.biome("BIMoon") == "BIMoon"
			&& SaveNames.biome(null) == null);
		check("bioma desconocido: los cambios de los planetas siguen", cellList(back.edits).join(",") == cellList(info.edits).join(",")
			&& cellList(back.uni.planets[1].edits).join(",") == cellList(info.uni.planets[1].edits).join(","));
		check("guardar", SaveData.write(info, THUMB), SaveData.lastError);
		var l = [for( x in SaveData.list() ) if( x.id == info.id ) x];
		check("bioma desconocido: Terres Rouges en la lista", l.length == 1 && l[0].biome == def, l.length == 1 ? l[0].biome : null);
		var p = SaveData.peek(info.id);
		check("bioma desconocido: Terres Rouges al abrirla", p != null && p.biome == def && p.uni.start.biome == def, SaveData.lastError);
		SaveData.delete(info.id);
		// servidor: las filas de planetas (SqliteStore aqui, PgStore en Node)
		var path = Sys.getEnv("GALAXY55_DATA") + "/savetest_bioma.db";
		if( exists(path) ) sys.FileSystem.deleteFile(path);
		var db = new ServerDb(path);
		inline function row( gkey : String, pid : Int, biome : String ) : ServerDb.PlanetRow
			return { gkey : gkey, owner : "u", galaxy : "g", pid : pid, seed : 5, biome : biome, size : 1, gen : 1, shipAt : "", access : "", events : "" };
		db.putPlanet(row("g:1", 1, future));
		db.putPlanet(row("g:2", 2, "BIMoon"));
		var r = db.getPlanet("g:1");
		check("servidor: planeta con un bioma que no conoce: Terres Rouges", r != null && r.biome == def, r == null ? null : r.biome);
		var all = [for( p in db.allPlanets() ) p.gkey + "=" + p.biome];
		all.sort(Reflect.compare);
		check("servidor: y en la lista de planetas", all.join(",") == "g:1=" + def + ",g:2=BIMoon", all.join(","));
		db.close();
		sys.FileSystem.deleteFile(path);
		planetSizes();
	}

	/**
	 * Un tamano de planeta que no es de 1 a 8 (SaveData.CHUNKS_MAX, como en la red) en la partida, en meta.json o en el universo:
	 * ilegible en la lista y no se abre. Antes se abria y WorldData reservaba un mundo de ese lado (sin memoria)
	 */
	static function planetSizes() {
		var id = "savetest_tamano_planeta", path = SaveData.archivePath(id);
		function put( f : SaveInfo -> Void ) : SaveInfo {
			var x = rich("Tamano");
			x.id = id;
			f(x);
			SaveData.delete(id);
			sys.io.File.saveBytes(path, SaveArchive.encode(x, THUMB));
			return x;
		}
		function listed() return [for( s in SaveData.list() ) if( s.id == id ) s];
		for( n in [1, SaveData.CHUNKS_MAX] ) {
			put(x -> { x.sizeChunks = n; x.uni.start.size = n; x.uni.planets[0].size = n; });
			var l = listed(), r = SaveData.read(id);
			check("planeta de " + n + " trozos: se lee", l.length == 1 && l[0].unreadable == null && l[0].sizeChunks == n && r != null && r.sizeChunks == n
				&& r.uni.start.size == n && r.uni.planets[0].size == n, SaveData.lastError);
		}
		for( n in [0, -1, SaveData.CHUNKS_MAX + 1, 200, 0x7FFFFFFF] ) {
			put(x -> x.sizeChunks = n);
			var l = listed();
			check("planeta de " + n + " trozos: ilegible en la lista", l.length == 1 && l[0].unreadable != null);
			check("planeta de " + n + " trozos: no se abre", SaveData.read(id) == null);
		}
		put(x -> x.uni.start.size = 200);
		check("planeta de salida de 200 trozos: no se abre", SaveData.read(id) == null);
		put(x -> x.uni.planets[1].size = 200);
		check("planeta visitado de 200 trozos: no se abre", SaveData.read(id) == null);
		// solo meta.json (la lista no abre game.json)
		var x = put(x -> {});
		var b = SaveArchive.encode(x, THUMB), l = SaveArchive.items(b);
		var meta : Dynamic = haxe.Json.parse(SaveArchive.data(b, SaveArchive.find(l, "meta.json")).toString());
		meta.sizeChunks = 200;
		var game = SaveArchive.data(b, SaveArchive.find(l, "game.json"));
		var out = new haxe.io.BytesOutput(), entries = new haxe.ds.List<haxe.zip.Entry>();
		for( e in [{ n : "meta.json", d : haxe.io.Bytes.ofString(haxe.Json.stringify(meta)) }, { n : "game.json", d : game }, { n : "planets/current.bin", d : SaveArchive.data(b, SaveArchive.find(l, "planets/current.bin")) }] )
			entries.add({ fileName : e.n, fileSize : e.d.length, fileTime : Date.now(), compressed : false, dataSize : e.d.length, data : e.d, crc32 : haxe.crypto.Crc32.make(e.d) });
		new haxe.zip.Writer(out).write(entries);
		SaveData.delete(id);
		sys.io.File.saveBytes(path, out.getBytes());
		var lm = listed();
		check("meta.json con un planeta de 200 trozos: ilegible en la lista", lm.length == 1 && lm[0].unreadable != null);
		SaveData.delete(id);
	}

	static function serverRecord() {
		var r = SaveData.create("Servidor", 1, "BIAutumn", 1);
		var rock = Block.get(BRock).index, kube = KubeCore.blocksFor(KubeCore.MAX - 1)[0].index;
		// mas alla de los kubes del editor (reserveAll): un bloque de remplazo del servidor o un numero cualquiera
		var far = kube + 5000;
		r.inv.t[0] = { k : far, n : 3 };
		r.inv.t[1] = { k : rock, n : 2 };
		r.inv.t[2] = { k : kube, n : 1 };
		r.inv.charges = [{ c : 9, n : 1 }, { c : 0, n : 4 }];
		r.storage = StorageData.empty();
		r.storage.t[0] = { k : -4, n : 1 };
		r.edits = [5, far | (3 << 16), -1, 7, 9, rock];
		r.market = { time : 0, items : [{ key : "b" + far, bought : 1. }] };
		NetSanitize.sanitizeRecord(r);
		var mystery = Block.get(BKubeMystery).index;
		check("servidor: casilla con un bloque que no existe: Kube misterioso", r.inv.t[0].k == mystery && r.inv.t[0].n == 3, "" + r.inv.t[0].k);
		check("servidor: las casillas buenas y los kubes del editor siguen", r.inv.t[1].k == rock && r.inv.t[2].k == kube);
		check("servidor: el stockage tambien", r.storage.t[0].k == mystery);
		check("servidor: sin cargas que no existen", r.inv.charges.length == 1 && r.inv.charges[0].c == 0 && r.inv.charges[0].n == 4);
		check("servidor: celda con un bloque que no existe: aire (con su nivel)", r.edits.join(",") == [5, 3 << 16, -1, 7, 9, rock].join(","), r.edits.join(","));
		check("servidor: el mercado no se toca", r.market.items[0].key == "b" + far);
		// un bioma que no existe o un tamano que no es de planeta: no se puede jugar
		var bad = SaveData.create("Servidor", 1, "BIAutumn", 1);
		bad.biome = "BINoSuchBiome";
		check("servidor: partida con un bioma que no existe: no se juega", !NetSanitize.sanitizeRecord(bad));
		bad = SaveData.create("Servidor", 1, "BIAutumn", 1);
		bad.sizeChunks = 400;
		check("servidor: partida con un tamano que no es de planeta: no se juega", !NetSanitize.sanitizeRecord(bad));

		// cambios de SPlanetData y de la partida: celdas fuera del mundo fuera; claves del mar tal cual (WorldData las acota)
		var side = NetSanitize.worldCells(2, "BIAutumn"), last = ((side * side - 1) << WorldData.ZBITS) | 127;
		var e = NetSanitize.netEdits([last, rock, last + 1, rock, 0x7FFFFFFF, rock, -1, 9999, 3, far], side);
		check("servidor: cambios fuera del mundo fuera, bloque que no existe a aire", e.join(",") == [last, rock, -1, 9999, 3, 0].join(","), e.join(","));
		check("servidor: las cometas tienen su tamano", NetSanitize.worldCells(1, "BICometCinder") == CometRules.SIZE);
		var world = new WorldData(1, "BIAutumn", 2, NetSanitize.netEdits([last + (1 << WorldData.ZBITS), rock, last, rock], side));
		var gen = try { while( !world.genStep(haxe.Timer.stamp(), 1000) ) {} null; } catch( x : Dynamic ) Std.string(x);
		check("servidor: el mundo se hace con los cambios que quedan", gen == null && world.block(side - 1, side - 1, 127) == Block.get(BRock), gen);

		// la nave del servidor (SRecord, SPatch "ship")
		function ship( sx : Int, sy : Int, sz : Int, ids : Array<Int> ) {
			var raw = haxe.io.Bytes.alloc(3 + sx * sy * sz * 2);
			raw.set(0, sx);
			raw.set(1, sy);
			raw.set(2, sz);
			for( i in 0...ids.length ) {
				raw.set(3 + i * 2, ids[i] & 0xFF);
				raw.set(4 + i * 2, ids[i] >> 8);
			}
			return haxe.crypto.Base64.encode(haxe.zip.Compress.run(raw, 9));
		}
		var entry = Type.enumIndex(BShipEntry);
		var def = haxe.crypto.Base64.encode(Const.DEFAULT_SHIP);
		check("servidor: la nave de serie vale", NetSanitize.netShipData(def) == def);
		var ok = ship(2, 1, 2, [entry, rock, rock, 0]);
		check("servidor: una nave buena queda igual", NetSanitize.netShipData(ok) == ok);
		var mapped = NetSanitize.netShipData(ship(2, 1, 2, [entry, far, rock, 0]));
		check("servidor: un bloque de la nave que no existe pasa a aire", mapped == ship(2, 1, 2, [entry, 0, rock, 0]));
		check("servidor: nave sin entrada: no", NetSanitize.netShipData(ship(2, 1, 2, [rock, rock, rock, rock])) == null);
		check("servidor: nave mas grande que el hangar: no", NetSanitize.netShipData(ship(Hangar.SX + 1, 1, 1, [entry])) == null);
		var cut = haxe.io.Bytes.alloc(5);
		cut.set(0, 4);
		cut.set(1, 4);
		cut.set(2, 4);
		check("servidor: nave cortada o que no es zlib: no", NetSanitize.netShipData(haxe.crypto.Base64.encode(haxe.zip.Compress.run(cut, 9))) == null
			&& NetSanitize.netShipData("no es una nave") == null);
		var rs = SaveData.create("Servidor", 1, "BIAutumn", 1);
		rs.shipData = ship(2, 1, 2, [rock, rock, rock, rock]);
		check("servidor: partida con una nave sin entrada: la de serie", NetSanitize.sanitizeRecord(rs) && rs.shipData == null);
		// los bloques del tutorial (tuto.spots): dentro de su mundo y con bloques que existen; si no, sin ellos
		var yellow = Block.get(BYellowCrystalLight).index, side = 1 << Const.BITS;
		var tg = SaveData.create("Servidor", 1, "BIAutumn", 1);
		tg.tuto = { step : 3, spots : [5, 6, 7, yellow, side - 1, 0, WorldData.HEIGHT - 1, yellow] };
		check("servidor: tutorial con sus bloques en su mundo: igual", NetSanitize.sanitizeRecord(tg) && tg.tuto.spots.join(",") == [5, 6, 7, yellow, side - 1, 0, WorldData.HEIGHT - 1, yellow].join(","));
		for( bad in [[100000, 0, 5, yellow], [side, 0, 5, yellow], [-1, 0, 5, yellow], [0, 0, WorldData.HEIGHT, yellow], [0, 0, 5, far], [0, 0, 5]] ) {
			tg.tuto = { step : 3, spots : bad };
			check("servidor: tutorial con " + bad.join(",") + ": sin sus bloques", NetSanitize.sanitizeRecord(tg) && tg.tuto.spots == null);
		}
		check("servidor: los sitios del tutorial que no son una lista de enteros: no", NetSanitize.tutoSpots("[1,2,3,4]", side) == null
			&& NetSanitize.tutoSpots([1.5, 2, 3, yellow], side) == null && NetSanitize.tutoSpots({ x : 1 }, side) == null && NetSanitize.tutoSpots([], side).length == 0);

		// contratos (SPatch "contracts")
		var c = SaveData.parseContracts(haxe.Json.parse('{"slot":3,"done":[1],"active":[{"block":"BRock","n":5,"reward":20,"slot":3,"index":2},{"block":"BNoSuchBlock","n":1,"reward":1}]}'));
		check("servidor: contratos buenos (sin los de un bloque que no existe)", c != null && c.slot == 3 && c.done.join(",") == "1" && c.abandoned.length == 0
			&& c.active.length == 1 && c.active[0].block == "BRock" && c.active[0].index == 2);
		var broken = true;
		for( j in ['{"slot":"x","done":[]}', '{"slot":1,"done":5}', '{"slot":1,"done":["a"]}', '{"slot":1,"done":[],"active":[{"block":"BRock"}]}', '7', '"texto"'] )
			if( SaveData.parseContracts(haxe.Json.parse(j)) != null ) broken = false;
		check("servidor: contratos mal formados: no", broken);
		// como mucho tantos en curso como lineas tiene un tablero (NetSanitize.contracts): el panel hacia una linea por cada uno
		var max = Contracts.config.count;
		function contractsJson( n : Int ) return '{"slot":3,"done":[1],"abandoned":[],"active":['
			+ [for( i in 0...n ) '{"block":"BRock","n":5,"reward":20,"given":1,"slot":3,"index":' + (i % max) + '}'].join(",") + ']}';
		var few = NetSanitize.contracts(haxe.Json.parse(contractsJson(max))), lots = NetSanitize.contracts(haxe.Json.parse(contractsJson(12000)));
		check("servidor: contratos en curso, los de un tablero: igual; miles: los de un tablero", few != null && few.active.length == max
			&& haxe.Json.stringify(few) == haxe.Json.stringify(SaveData.parseContracts(haxe.Json.parse(contractsJson(max))))
			&& lots != null && lots.active.length == max && lots.slot == 3 && lots.done.join(",") == "1");
		check("servidor: contratos que no tienen esa forma: no", NetSanitize.contracts(haxe.Json.parse('5')) == null
			&& NetSanitize.contracts(haxe.Json.parse('{"slot":"x","done":[]}')) == null);

		// los otros campos que manda el servidor (SPatch, NetSanitize): con su forma, tal cual; si no, null (antes HashLink lanzaba al
		// tomar un campo de un numero o un texto en vez de una lista, y el juego se cerraba)
		var ship = ShipChests.key(1, 2, 3), mystery = Block.get(BKubeMystery).index;
		var ch = NetSanitize.chests(haxe.Json.parse('[{"key":"' + ship + '","t":[{"k":' + rock + ',"n":2},null,{"k":' + far + ',"n":1}]},{"key":"p0:1,1,1","t":[]}]'));
		check("servidor: cantinas de la nave (SPatch chests): las de la nave, kube misterioso por lo que no existe", ch != null && ch.length == 1 && ch[0].key == ship
			&& ch[0].t.length == 3 && ch[0].t[0].k == rock && ch[0].t[0].n == 2 && ch[0].t[1] == null && ch[0].t[2].k == mystery && ch[0].t[2].n == 1);
		var long = [for( _ in 0...NetSanitize.SLOTS_MAX + 1 ) "null"].join(",");
		var bad = [];
		for( j in ['[1]', '["x"]', '[{"key":"' + ship + '","t":[5]}]', '[{"key":"' + ship + '","t":[{"k":"x","n":1}]}]', '[{"key":5,"t":[]}]',
			'[{"key":"' + ship + '","t":"x"}]', '[{"key":"' + ship + '","t":[' + long + ']}]'] ) {
			var l = NetSanitize.chests(haxe.Json.parse(j));
			if( l == null || l.length != 0 ) bad.push(j.substr(0, 60));
		}
		for( j in ['5', '"x"', '{"length":3}'] ) if( NetSanitize.chests(haxe.Json.parse(j)) != null ) bad.push(j);
		check("servidor: cantinas que no tienen esa forma: no", bad.length == 0, bad.join(" "));
		var st = NetSanitize.storage(haxe.Json.parse('{"t":[{"k":' + rock + ',"n":2},null],"charges":[{"c":1,"n":5},{"c":9,"n":1}]}'));
		check("servidor: stockage (SPatch storage): igual, sin las cargas que no existen", st != null && st.t.length == 2 && st.t[0].k == rock && st.t[0].n == 2
			&& st.t[1] == null && st.charges.length == 1 && st.charges[0].c == 1 && st.charges[0].n == 5);
		var mk = NetSanitize.market(haxe.Json.parse('{"time":10,"items":[{"key":"b3","bought":1.5,"sold":0}]}'));
		check("servidor: mercado (SPatch market): igual", mk != null && mk.time == 10 && mk.items.length == 1 && mk.items[0].key == "b3" && mk.items[0].bought == 1.5 && mk.items[0].sold == 0);
		var sp = NetSanitize.special(haxe.Json.parse('{"given":4,"done":true}'));
		check("servidor: contrato especial (SPatch special): igual", sp != null && sp.given == 4 && sp.done);
		var es = NetSanitize.escorp(haxe.Json.parse('{"upgrades":["anomaly_detector"],"levels":{"storage_slots":8,"buoy":200},"off":["anomaly_detector"],"keepMain":3}'));
		check("servidor: mejoras (SPatch escorp): igual", es != null && es.upgrades.join(",") == "anomaly_detector" && es.levels.get("storage_slots") == 8
			&& es.levels.get("buoy") == 200 && es.off.join(",") == "anomaly_detector" && es.keepMain == 3);
		var es0 = NetSanitize.escorp(haxe.Json.parse('{"upgrades":[],"levels":{"storage_slots":30000000,"licenses":-2,"buoy":5},"off":[],"keepMain":null}'));
		check("servidor: mejoras con un nivel fuera de su tope: ese a 0", es0 != null && !es0.levels.exists("storage_slots") && !es0.levels.exists("licenses")
			&& es0.levels.get("buoy") == 5 && es0.keepMain == null);
		var mp = NetSanitize.mainPlanet(haxe.Json.parse('{"main":3,"mainTime":1000.5,"mainChanges":2}')), mp0 = NetSanitize.mainPlanet(haxe.Json.parse('{"main":null}'));
		check("servidor: planeta principal (SPatch main): igual", mp != null && mp.main == 3 && mp.mainTime == 1000.5 && mp.mainChanges == 2
			&& mp0 != null && mp0.main == null && mp0.mainTime == null);
		var li = NetSanitize.licenses(haxe.Json.parse('{"licenses":[0,3],"main":0,"abandoned":[5],"gone":[2]}')), li0 = NetSanitize.licenses(haxe.Json.parse('{"licenses":[0],"main":null}'));
		check("servidor: licencias (SPatch licenses): igual", li != null && li.licenses.join(",") == "0,3" && li.main == 0 && li.abandoned.join(",") == "5"
			&& li.gone.join(",") == "2" && li0 != null && li0.licenses.join(",") == "0" && li0.main == null && li0.abandoned == null && li0.gone == null);
		var gone = [for( i in 0...NetSanitize.GONE_MAX + 1 ) i].join(",");
		bad = [];
		for( j in ['5', '"x"', '[]', '{"t":"abc","charges":[]}', '{"t":[5],"charges":[]}', '{"t":[],"charges":[5]}', '{"t":[],"charges":{"length":2000000000}}', '{"t":[]}',
			'{"t":[' + long + '],"charges":[]}'] )
			if( NetSanitize.storage(haxe.Json.parse(j)) != null ) bad.push("storage " + j.substr(0, 60));
		for( j in ['5', '"x"', '{"time":"x","items":[]}', '{"time":0,"items":"x"}', '{"time":0,"items":[5]}', '{"time":0}'] )
			if( NetSanitize.market(haxe.Json.parse(j)) != null ) bad.push("market " + j);
		for( j in ['5', '"x"', '{"given":"x","done":false}'] )
			if( NetSanitize.special(haxe.Json.parse(j)) != null ) bad.push("special " + j);
		for( j in ['5', '{"upgrades":"x"}', '{"levels":{"storage_slots":"x"}}', '{"levels":[1]}', '{"keepMain":"x"}'] )
			if( NetSanitize.escorp(haxe.Json.parse(j)) != null ) bad.push("escorp " + j);
		for( j in ['5', '{"main":"x"}', '{"main":0,"mainTime":"x"}', '{"main":-3}'] )
			if( NetSanitize.mainPlanet(haxe.Json.parse(j)) != null ) bad.push("main " + j);
		for( j in ['5', '{"licenses":"x"}', '{"licenses":["x"]}', '{"abandoned":"x"}', '{"abandoned":{"length":1000000000}}', '{"licenses":[-7]}', '{"main":-1}',
			'{"gone":[' + gone + ']}'] )
			if( NetSanitize.licenses(haxe.Json.parse(j)) != null ) bad.push("licenses " + j.substr(0, 60));
		check("servidor: stockage, mercado, contrato especial, mejoras, principal y licencias que no tienen esa forma: no", bad.length == 0, bad.join(" | "));

		// la partida del servidor (SRecord) con lo que no cabe en sus mensajes: sin ello. Antes la barra hacia una casilla por cada
		// una (millones), ExpOffline.make no acababa con unos 2000 sistemas desaparecidos, Liberar una licencia negativa lanzaba, la
		// Base de datos se recorria por cada ficha y desde muy arriba se bajaba una a una hasta la nave
		var fine = SaveData.create("Servidor", 1, "BIAutumn", 1);
		fine.storage = StorageData.empty();
		fine.chests = [{ key : ship, t : [{ k : rock, n : 1 }, null, null, null] }];
		fine.upgradeLevels = new haxe.DynamicAccess<Int>();
		fine.upgradeLevels.set("storage_slots", 8);
		fine.uni = { seed : 1, planetId : 3, pos : [0, 30, 30], start : { seed : 1, biome : "BIAutumn", size : 1 }, planets : [], licenses : [0, 3], main : 0,
			abandoned : [5], gone : [2] };
		fine.kub = Kubindex.empty();
		fine.kub.got = ["BRock"];
		fine.market = { time : 0, items : [] };
		fine.contracts = { slot : 3, done : [], abandoned : [], active : [for( i in 0...max ) { block : "BRock", n : 5, reward : 20, given : 1, slot : 3, index : i }] };
		fine.px = 10.5;
		fine.py = 20.5;
		fine.pz = 135.5;
		var before = haxe.Json.stringify(fine);
		check("servidor: partida normal: igual", NetSanitize.sanitizeRecord(fine) && haxe.Json.stringify(fine) == before);
		var huge = SaveData.create("Servidor", 1, "BIAutumn", 1);
		huge.inv.t = [for( _ in 0...100000 ) null];
		huge.inv.charges = [for( _ in 0...1000 ) { c : 0, n : 1 }];
		huge.storage = StorageData.empty();
		huge.storage.t = [for( _ in 0...100000 ) null];
		huge.chests = [{ key : ship, t : [for( _ in 0...1000 ) null] }];
		huge.upgradeLevels = new haxe.DynamicAccess<Int>();
		huge.upgradeLevels.set("storage_slots", 30000000);
		huge.upgradeLevels.set("buoy", 7);
		huge.uni = { seed : 1, planetId : 3, pos : [0, 30, 30], start : { seed : 1, biome : "BIAutumn", size : 1 }, planets : [], licenses : [0, -7, 3], main : -3,
			abandoned : [-1, 4], gone : [for( i in 0...2000 ) i == 0 ? 0 : ExpData.ExpOffline.SYSTEMS + i - 1] };
		huge.kub = Kubindex.empty();
		huge.kub.got = [for( i in 0...100000 ) "x" + i];
		huge.px = 10.5;
		huge.pz = 1e9;
		huge.contracts = { slot : 3, done : [], abandoned : [], active : [for( i in 0...5000 ) { block : "BRock", n : 5, reward : 20, given : 1, slot : 3, index : i % 3 }] };
		check("servidor: partida con lo que no cabe en sus mensajes: sin ello", NetSanitize.sanitizeRecord(huge) && huge.inv.t.length == NetSanitize.SLOTS_MAX
			&& huge.inv.charges.length == NetSanitize.CHARGES_MAX && huge.storage.t.length == NetSanitize.SLOTS_MAX && huge.chests[0].t.length == NetSanitize.SLOTS_MAX
			&& !huge.upgradeLevels.exists("storage_slots") && huge.upgradeLevels.get("buoy") == 7 && huge.uni.gone.length == 0 && huge.uni.licenses.join(",") == "0,3"
			&& huge.uni.abandoned.join(",") == "4" && huge.uni.main == null && huge.kub.got.length == 0 && huge.px == -1 && huge.py == -1 && huge.pz == -1
			&& huge.contracts.active.length == max);
		// Licenses.migrate: una partida sin licencias con cientos de miles de planetas (antes, con indexOf, minutos)
		var planets = [for( i in 0...200000 ) '{"id":' + (i + 1) + ',"edits":[]}'].join(",");
		var t0 = haxe.Timer.stamp();
		var many = SaveData.parse(haxe.Json.parse('{"version":1,"seed":1,"biome":"BIAutumn","sizeChunks":1,"uni":{"seed":1,"planetId":0,"pos":[0,30,30],'
			+ '"start":{"seed":1,"biome":"BIAutumn","size":1},"planets":[' + planets + ']}}'), "x");
		check("servidor: partida con 200000 planetas sin licencias: todas, deprisa", many != null && many.uni.licenses.length == 200001 && haxe.Timer.stamp() - t0 < 5,
			Std.int((haxe.Timer.stamp() - t0) * 1000) + " ms");
	}
}
