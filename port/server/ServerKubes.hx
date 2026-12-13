import Msg;
import GameServer.Session;

/**
 * Kubes del editor del servidor (anadido del port para el multijugador): los .kube de su carpeta (la del anfitrion, o
 * <datos>/kubes en el servidor dedicado), leidos sin el juego (KubeCore.fromKubeFile) y mandados a cada jugador al entrar en
 * bruto (SKubeDef). Cada uno tiene un numero fijo, apuntado en kubes.json junto a los datos del servidor: los bloques que se
 * ponen en el mundo, en los inventarios o en las cantinas (KubeCore.blocksFor(numero)) siguen siendo los mismos al volver a
 * arrancar aunque se anadan kubes; uno que ya no esta deja su numero vacio (aire). Como mucho KubeCore.MAX.
 */
class ServerKubes {

	public var list(default, null) : Array<KubeCore.NetKube> = [];
	/** el archivo de cada numero (kubes.json), tambien el de un kube que ya no esta: sus bloques se guardan con el (ServerNames) */
	public var ids(default, null) : Array<String> = [];
	var files : ServerFiles;
	/** los numeros de la ultima lectura de kubes.json (el archivo de cada numero) */
	var known : Array<String>;
	/**
	 * sin kubes del editor: los que habia en kubes.json quedan como aire (GameServer.officialKubesOnly, servidor de Eternaltwin,
	 * donde solo estan los bloques oficiales del juego)
	 */
	public var officialOnly = false;

	public function new( files : ServerFiles ) {
		this.files = files;
	}

	/**
	 * lee los .kube de dir (null: ninguno) y les da su numero (los conocidos, el suyo; los nuevos, a continuacion). Cambio del port:
	 * kubes.json que no se puede leer (bloqueado por otro programa) ya no deja los numeros por hacer de nuevo (los bloques del mundo
	 * pasaban a ser otros kubes, y se escribia asi): los de la ultima lectura, y si no hay, el servidor no arranca. Se escribe sin
	 * poder quedar a medias (ServerFiles.writeAtomic) y se lee lo que quedo de una escritura cortada (ServerFiles.readText)
	 */
	public function load( dir : String, orderFile : String ) {
		var order : Array<String> = [];
		var text = ServerFiles.readText(orderFile, true);
		if( text == null ) {
			if( known == null ) throw "kubes.json cannot be read (is another program using it?): the server does not start without its kube numbers";
			files.log("kubes.json cannot be read: keeping the kube numbers already known");
			order = known.copy();
		} else if( text != "" ) {
			try {
				var o : Dynamic = haxe.Json.parse(text);
				if( Std.isOfType(o, Array) ) order = [for( v in (o : Array<Dynamic>) ) Std.isOfType(v, String) ? (v : String) : ""];
				else throw "not a list";
			} catch( e : Dynamic ) {
				// estropeado a mano: se aparta (kubes.json.bad) y los numeros se hacen de nuevo, como antes
				try #if nodejs ServerFiles.writeAtomic(orderFile + ".bad", text) #else sys.io.File.saveContent(orderFile + ".bad", text) #end catch( _ : Dynamic ) {}
				files.log("kubes.json unreadable (" + e + "): kube numbers made again (the file is kept as kubes.json.bad)");
				order = [];
			}
		}
		var found = new Map<String, String>(), ids = [];
		#if nodejs
		// servidor de Eternaltwin: los .kube son filas de la tabla kubes (PgStore), id = nombre del archivo sin .kube
		var data = new Map<String, haxe.io.Bytes>();
		if( !officialOnly ) for( k in PgStore.current.kubes ) {
			var id = k.id.toLowerCase();
			if( !~/^[a-z0-9_.-]{1,40}$/.match(id) || found.exists(id) ) continue;
			found.set(id, id);
			data.set(id, k.data);
			ids.push(id);
		}
		inline function kubeBytes( id : String ) return data.get(id);
		#else
		inline function kubeBytes( id : String ) return sys.io.File.getBytes(found.get(id));
		if( !officialOnly && dir != null && sys.FileSystem.exists(dir) && sys.FileSystem.isDirectory(dir) ) {
			var names = sys.FileSystem.readDirectory(dir);
			names.sort(Reflect.compare);
			for( n in names ) {
				if( !StringTools.endsWith(n.toLowerCase(), ".kube") ) continue;
				var id = n.substr(0, n.length - 5).toLowerCase();
				if( !~/^[a-z0-9_.\-]{1,40}$/.match(id) || found.exists(id) ) continue;
				found.set(id, dir + "/" + n);
				ids.push(id);
			}
		}
		#end
		// los nuevos, por orden de nombre de archivo (ids sale ordenado de readDirectory)
		for( id in ids ) if( order.indexOf(id) < 0 && order.length < KubeCore.MAX ) order.push(id);
		this.ids = order;
		list = [];
		var loaded = 0;
		for( i in 0...order.length ) {
			var id = order[i];
			var k = !found.exists(id) ? null : try KubeCore.fromKubeFile(kubeBytes(id), id) catch( e : Dynamic ) null;
			list.push(k);
			var blocks = KubeCore.blocksFor(i);
			if( k != null ) {
				KubeCore.setupNet(blocks, k, function(_) return 0xFFF);
				loaded++;
			} else
				for( b in blocks ) KubeCore.reset(b, "-");
		}
		known = order.copy();
		// sus recetas (las de los que se fabrican) pasan al sintetizador del servidor, con el numero de cada kube (KubeRecipes)
		KubeRecipes.apply([for( i in 0...list.length ) if( list[i] != null ) { i : i, id : list[i].id, recipe : list[i].recipe }]);
		if( !ServerFiles.writeAtomic(orderFile, haxe.Json.stringify(order)) )
			files.log("cannot write kubes.json (" + ServerFiles.lastWriteError + "): the numbers of new kubes are not kept");
		if( loaded > 0 ) files.log(loaded + " editor kubes (" + #if nodejs "table kubes" #else dir #end + ")");
	}

	/** a un jugador que entra: los kubes (los que hay) y cuantos numeros */
	public function send( s : Session ) {
		for( i in 0...list.length ) if( list[i] != null ) s.send(SKubeDef(i, list[i]));
		s.send(SKubesEnd(list.length));
	}

	/** el bloque de un kube por su archivo y su variante (la partida de un jugador que traia kubes, ServerWorlds.importHost) */
	public function blockOf( id : String, variant : Int ) : Block {
		for( i in 0...list.length )
			if( list[i] != null && list[i].id == id ) {
				// variantes de su forma (EditorKubes.Slot.variants): la puerta, el tableau y la escalera 4, el plano 2, lo demas 1
				var s = KubeCore.SHAPES[list[i].shape].id, n = s == "door" || s == "painting" || s == "stairs" ? 4 : s == "plane" ? 2 : 1;
				return KubeCore.blocksFor(i)[variant >= 0 && variant < n ? variant : 0];
			}
		return null;
	}
}
