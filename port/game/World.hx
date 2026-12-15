import Common;

/**
	Olas del agua del original (planet.animWater, WaterShader0..2): cada vertice del agua baja
	(sin(x * width + t) * cos(y * width + t) + 1) * amp, con t = tiempo * 0.5 y amp = 0.3 * 0.5.
**/
class WaterWave extends hxsl.Shader {
	static var SRC = {
		var transformedPosition : Vec3;
		@param var time : Float;
		@param var width : Float;
		@param var amp : Float;
		function vertex() {
			transformedPosition.z -= (sin(transformedPosition.x * width + time) * cos(transformedPosition.y * width + time) + 1.0) * amp;
		}
	};
}

/**
	Como WaterShader0..2 del original (tpos.z += 0.00002, "prevent some z-fighting with alpha blocks"): el agua queda un poco
	mas lejos en profundidad. Sus caras contra el hielo, el cristal o las hojas estan en el mismo plano que las de esos bloques
	y, sin esto, el redondeo decidia cual ganaba en cada triangulo (triangulos oscuros y rayado en el hielo visto desde el agua).
**/
class WaterDepthBias extends hxsl.Shader {
	static var SRC = {
		var projectedPosition : Vec4;
		function vertex() {
			projectedPosition.z += 0.00002;
		}
	};
}

/**
	Cambio del port: el agua vista de refilon toma el color medio de su casilla (el ultimo nivel de Atlas.mipped, un texel por
	casilla). La textura del agua acida son bandas en diagonal; con el agua translucida, a ras de la superficie se estiraban en
	rayas finas y regulares sobre el fondo, como lluvia (en el original era opaca: su casilla no tiene transparencia). De cara
	se sigue viendo la textura.
	c: coseno del angulo entre la vista y la cara; la textura se va de 0.5 (60 grados) a 0.1 (84 grados). Antes de la niebla.
**/
class WaterGrazing extends hxsl.Shader {
	static var SRC = {
		@global var camera : {
			var position : Vec3;
		};
		var transformedPosition : Vec3;
		var transformedNormal : Vec3;
		var calculatedUV : Vec2;
		var pixelColor : Vec4;
		@param var texture : Sampler2D;
		@param var flatLod : Float;
		function fragment() {
			var c = abs(dot(normalize(camera.position - transformedPosition), transformedNormal));
			var k = 1.0 - smoothstep(0.1, 0.5, c);
			var t = texture.get(calculatedUV);
			var m = texture.getLod(calculatedUV, flatLod);
			pixelColor *= mix(vec4(1.0), m / max(t, vec4(1.0 / 255.0)), k);
		}
	};
}

/**
	Textura que corre por su casilla del atlas (BFScroll, anadido del port), como el agua y la lava de Kube (Level.updateTextures):
	4 veces por segundo y a saltos de 2 pixeles (uno de sus texturas de 16), hacia abajo en los lados. speed: pixeles por segundo.
	Cada fragmento vuelve a su casilla con fract, por eso va sin mipmaps: con ellos, donde la textura da la vuelta se elegiria
	el nivel mas pequeno y saldria una raya.
**/
class TileScroll extends hxsl.Shader {
	static var SRC = {
		@global var global : {
			var time : Float;
		};
		var calculatedUV : Vec2;
		@param var speed : Float;
		function fragment() {
			var shift = floor(floor(global.time * 4.0) * 0.25 * speed * 0.5) / 16.0;
			var c = calculatedUV * 64.0;
			var tile = floor(c);
			calculatedUV = (tile + vec2(c.x - tile.x, fract(c.y - tile.y - shift))) / 64.0;
		}
	};
}

/**
	Recorte por el alfa con el umbral como parametro, para las tres pasadas de los bloques BTAlpha (pixeles solidos, profundidad y
	color). Con textureShader.killAlpha, que es una constante de hxsl, cada pasada era otro programa GLSL, y OpenGL solo asegura
	la misma profundidad para el mismo programa: la pasada de color (depth LessEqual) podia quedar detras de la de profundidad.
	En un PC con "Mesa Intel(R) HD Graphics 4600 (HSW GT2)" (Mesa 25.2, crocus) la cascada no se veia. Con este shader las tres
	pasadas comparten programa y solo cambia el umbral (0 en la de color: no descarta nada).
**/
class AlphaCut extends hxsl.Shader {
	static var SRC = {
		var pixelColor : Vec4;
		@param var threshold : Float;
		function fragment() {
			if( pixelColor.a < threshold ) discard;
		}
	};

	public function new( threshold : Float ) {
		super();
		this.threshold = threshold;
	}
}

/**
 * Raiz de las mallas de un mundo, planeta o nave (anadido del port): en cada imagen, con la camara ya puesta (Scene.render la
 * actualiza antes de sync), World.cullChunks marca culled los trozos que caen fuera de su campo
 */
class ChunkRoot extends h3d.scene.Object {
	public var onSync : h3d.scene.RenderContext -> Void;
	override function sync( ctx : h3d.scene.RenderContext ) {
		if( onSync != null ) onSync(ctx);
		super.sync(ctx);
	}
}

/** Geometria acumulada de un chunk para un material. */
class MeshBuf {
	public var pts = new Array<h3d.col.Point>();
	public var uvs = new Array<h3d.prim.UV>();
	public var cols = new Array<h3d.col.Point>();
	public var idx = new hxd.IndexBuffer();
	public function new() {}
}

/**
 * Malla de un trozo mientras se construye (anadido del port, paso 5 de la refundicion): los floats de cada vertice tal como los
 * sube ChunkPrim (posicion, normal, uv y color: 11; el mismo orden que Polygon.getCPUBuffer) y sus indices, sin un objeto por
 * vertice. Antes cada cara eran 4 Point, 4 UV y 4 colores, y luego otra pasada para las normales y otra para los floats: mas de
 * la mitad del tiempo de las mallas en la carga. Lo que se sube a la tarjeta es lo mismo (las normales, que el shader no usa,
 * se suman por triangulo como Polygon.addNormals)
 */
class ChunkBuf {
	public static inline var STRIDE = 11;
	public var data = new hxd.FloatBuffer();
	public var idx = new hxd.IndexBuffer();
	public var verts = 0;
	public var bounds = new h3d.col.Bounds();
	public function new() {}

	/** un vertice (la normal se suma despues con sus triangulos: tri) */
	public inline function vertex( x : Float, y : Float, z : Float, u : Float, v : Float, c : Float ) {
		data.push(x);
		data.push(y);
		data.push(z);
		data.push(0.);
		data.push(0.);
		data.push(0.);
		data.push(u);
		data.push(v);
		data.push(c);
		data.push(c);
		data.push(c);
		bounds.addPos(x, y, z);
		verts++;
	}

	/** un triangulo: sus indices y su normal sumada en sus tres vertices (Polygon.addNormals) */
	public function tri( i0 : Int, i1 : Int, i2 : Int ) {
		idx.push(i0);
		idx.push(i1);
		idx.push(i2);
		var a = i0 * STRIDE, b = i1 * STRIDE, c = i2 * STRIDE;
		var ux = data[b] - data[a], uy = data[b + 1] - data[a + 1], uz = data[b + 2] - data[a + 2];
		var vx = data[c] - data[a], vy = data[c + 1] - data[a + 1], vz = data[c + 2] - data[a + 2];
		var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
		data[a + 3] += nx; data[a + 4] += ny; data[a + 5] += nz;
		data[b + 3] += nx; data[b + 4] += ny; data[b + 5] += nz;
		data[c + 3] += nx; data[c + 4] += ny; data[c + 5] += nz;
	}

	/** las normales de longitud 1 (como h3d.Vector.normalize), al acabar */
	public function finish() {
		var o = 3;
		for( i in 0...verts ) {
			var x = data[o], y = data[o + 1], z = data[o + 2];
			var k = x * x + y * y + z * z;
			k = k < hxd.Math.EPSILON2 ? 0 : 1 / Math.sqrt(k);
			data[o] = x * k;
			data[o + 1] = y * k;
			data[o + 2] = z * k;
			o += STRIDE;
		}
	}
}

/**
 * Lo que usa el mallado de un trozo mientras lo hace (anadido del port): antes eran campos de World. Cada hilo que hace trozos en
 * la carga tiene el suyo (World.startMeshJobs); el principal, World.meshCtx
 */
class MeshCtx {
	public var shv = [0., 0., 0., 0.];
	public var redFace = -1;
	public var redB : Array<Float>;
	/**
	 * addQuadL con lp: la luz de cada vertice se interpola entre las 4 esquinas de lp segun donde cae (escaleras, addStair). Sin
	 * esto, cada vertice toma la de una esquina de lp, como los bloques parciales del original (Builder.addCustomQuad)
	 */
	public var lightLerp = false;
	public var shc = [0., 0., 0., 0.];
	/** coordenadas de la casilla de la cara parcial en curso (addQuad4) y cuanto se meten hacia dentro (Stair.inset; 0 = nada) */
	public var redU = [0., 0., 0., 0.];
	public var redV = [0., 0., 0., 0.];
	public var redInset = 0.;
	/** las 12 coordenadas de una cara en un tampon que se reutiliza (addQuadL las usa enseguida): sin un Array por cara */
	public var quadA = [for( i in 0...12 ) 0.];
	public var quadB = [for( i in 0...12 ) 0.];
	/** caras hechas en el trozo en curso (World.faces las suma al subirlo) */
	public var faces = 0;
	public function new() {}
}

/** las mallas de un trozo ya hechas (World.fillChunk), por subir (World.emitChunk), y sus caras */
class ChunkMeshes {
	public var solid = new ChunkBuf();
	public var alpha = new ChunkBuf();
	/** caras de los cubos calados (BTTransp: hojas, hierbas, sintetizador), sin la cara de atras (emitMesh, tipo 7) */
	public var transp = new ChunkBuf();
	public var water = new ChunkBuf();
	public var waterTouch = new ChunkBuf();
	public var blend = new ChunkBuf();
	/** Kube invisible: caras que pintan el cielo, y caras de los cristales que lo revelan (emitInvisible) */
	public var invis = new ChunkBuf();
	public var mark = new ChunkBuf();
	/** caras de los bloques con BFScroll: un material por tipo y velocidad (TileScroll) */
	public var scrolls = new Array<{ kind : Int, speed : Float, buf : ChunkBuf }>();
	public var faces = 0;
	public function new() {}
}

#if hl
/**
 * Las mallas de la carga en otros hilos (anadido del port, World.startMeshJobs): cada uno hace el siguiente trozo sin hacer, con
 * su MeshCtx, y deja sus mallas en results; World las sube en orden, como antes, en el hilo principal (que tambien hace trozos
 * mientras espera)
 */
class MeshJobs {
	public var results : Array<ChunkMeshes>;
	public var error : Dynamic;
	public var cancel = false;
	var next = 0;
	var total : Int;
	var lock = new sys.thread.Mutex();

	public function new( total : Int ) {
		this.total = total;
		results = [for( i in 0...total ) null];
	}

	/** el siguiente trozo sin hacer, o -1 si ya no queda ninguno (o se ha cancelado o ha fallado) */
	public function claim() : Int {
		lock.acquire();
		var i = cancel || error != null || next >= total ? -1 : next++;
		lock.release();
		return i;
	}
}
#end

/**
 * Un objeto de malla de un trozo del mundo (anadido del port): con la distancia horizontal a la camara de su caja (key, la pone
 * World.cullChunks en cada imagen) para que GameRenderer pinte los trozos de cerca a lejos
 */
class ChunkMesh extends h3d.scene.Mesh {
	public var key = 0.;
	/** se descartan los pixeles transparentes (hojas, plantas): sus fragmentos no se pueden descartar antes de pintarlos, van despues de lo opaco */
	public var cutout : Bool;

	public function new( prim : h3d.prim.Primitive, mat : h3d.mat.Material, parent : h3d.scene.Object ) {
		super(prim, mat, parent);
		cutout = mat.textureShader != null && mat.textureShader.killAlpha;
	}
}

/**
 * Malla de un trozo del mundo (anadido del port): un Polygon que solo guarda los floats ya preparados (ofBuf: los de ChunkBuf; si
 * no, al subirse a la tarjeta suelta sus puntos, normales, uvs y colores), por si hubiera que volver a subirlos. Con los objetos
 * de todo el planeta vivos, cada pasada del recolector de memoria de HashLink tardaba decenas de ms (al construir los trozos en la
 * carga y al jugar)
 */
class ChunkPrim extends h3d.prim.Polygon {
	var data : hxd.FloatBuffer;
	var format : hxd.BufferFormat;
	var verts = 0;

	/** la malla de un ChunkBuf, ya con sus floats, su caja y sus indices (posicion, normal, uv, color: Polygon con los cuatro) */
	public static function ofBuf( b : ChunkBuf ) : ChunkPrim {
		var p = new ChunkPrim(null, b.idx);
		p.data = b.data;
		p.verts = b.verts;
		p.format = hxd.BufferFormat.POS3D.append("normal", DVec3).append("uv", DVec2).append("color", DVec3);
		p.bounds = b.bounds;
		return p;
	}

	override function alloc( engine : h3d.Engine ) {
		if( data == null ) {
			format = getBufferFormat();
			data = getCPUBuffer();
			verts = points.length;
			// la caja (getBounds) se calcula con los puntos y se queda guardada
			getBounds();
			points = null;
			normals = null;
			uvs = null;
			colors = null;
		}
		dispose();
		buffer = h3d.Buffer.ofFloats(data, format);
		if( idx != null )
			indexes = h3d.Indexes.alloc(idx);
	}

	override function vertexCount() return verts;
}

/** Una bajada del mar mientras se reparte su luz (World.reduceWater), que puede durar varios fotogramas. */
class SeaLight {
	public var z = 0;
	public var top = 0;
	public var lmax = 0;
	/** columnas con una celda quitada o con otra luz */
	public var chg : haxe.io.Bytes;
	/** por columna, la primera altura con aire hasta arriba (255 = sin calcular) */
	public var sky : haxe.io.Bytes;
	/** celdas ya repartidas, un bit por celda */
	public var seen : haxe.io.Bytes;
	/** columnas de la capa quitada que pueden estar al sol y por cual se va */
	public var cand : Array<Int>;
	public var ci = 0;
	public var lsun = 0;
	/** anillo actual del reparto (al principio, las semillas), el siguiente y su luz */
	public var cur : Array<Int>;
	public var next = new Array<Int>();
	public var i = 0;
	public var lvalue = 0.;
	public var removed = 0;
	public var sunCols = 0;
	public var cells = 0;
	public var frames = 0;
	public var time = 0.;
	public function new() {}
}

/**
	Un planeta: lo genera con los generadores originales y construye su geometria.
	Se carga por tandas (step) para poder mostrar una barra de progreso sin congelar la ventana.
	Los datos (celdas, cambios, agua) estan en WorldData (port/core, anadido del port para el multijugador); aqui la luz, las
	mallas y el cielo, que se enteran de los cambios por los ganchos de WorldData.
**/
class World extends WorldData {

	public static inline var CSIZE = WorldData.CSIZE;
	public static inline var ZBITS = WorldData.ZBITS;
	public static inline var HEIGHT = WorldData.HEIGHT;
	static inline var TE = 0.999;

	/**
	 * Curvatura del planeta. El original usa curve = 2 / totalSize (AbstractGame); el port la reduce (CURVE_K) porque se notaba
	 * demasiado. Se usa en el dibujo (Sky.FogShader) y al apuntar (GameView.pick), que tienen que coincidir.
	 */
	public static inline var CURVE_K = 0.6;
	public static inline function curve( size : Int ) : Float return CURVE_K * 2.0 / size;
	public var faces(default, null) = 0;
	public var failed(default, null) = false;
	public var progress(default, null) = 0.;
	public var root(default, null) : h3d.scene.Object;
	public var sky(default, null) : Sky;
	/** olas del agua (animWater del original); null en la nave y en el hangar. GameView avanza su tiempo */
	public var wave(default, null) : WaterWave;
	/** el agua de refilon con el color medio de su casilla (emitMesh); uno para todos los trozos */
	var waterGrazing : WaterGrazing;
	/** altura de las olas: animWater.scale * 0.5 */
	public static inline var WAVE_AMP = 0.3 * 0.5;
	var atlas : h3d.mat.Texture;
	var phase = 0;
	var chunk = 0;
	var meshes = new Array<ChunkMesh>();
	static inline var VIEW_RADIUS = 180.;
	var meshExtra = new Array<Array<ChunkMesh>>();
	var meshCx = new Array<Float>();
	var meshCy = new Array<Float>();
	/**
	 * casillas de meshes que han quedado libres al rehacer un trozo (anadido del port): las mallas nuevas las vuelven a usar. Antes
	 * cada trozo rehecho anadia las suyas al final y dejaba null en las de antes: el array solo crecia (en la nave, unas 70 casillas
	 * mas por cada fabricacion con los bloques de la zona del sintetizador) y cullChunks lo recorre entero en cada imagen (updateWrap,
	 * cada vez que se mueve la camara en el planeta)
	 */
	var freeMeshes = new Array<Int>();
	var curCx = 0.;
	var curCy = 0.;
	var wrapX = -1e9;
	var wrapY = -1e9;
	var genStarted : Float;

	/**
	 * --loadtime (anadido del port): lo que ha costado cada fase de la carga, en segundos, y cuantos pasos (step) ha llevado; se
	 * escribe al acabar (loadTime)
	 */
	public static var LOAD_TIME = Sys.args().indexOf("--loadtime") >= 0;
	/**
	 * --meshsum (anadido del port): suma (Adler-32) de todo lo que se sube de las mallas del mundo, en su orden, al acabar la carga
	 * (con --loadtime). Para comprobar que un cambio en el mallado no cambia nada
	 */
	static var MESH_SUM = Sys.args().indexOf("--meshsum") >= 0;
	var meshSumA = 1;
	var meshSumB = 0;
	/**
	 * Anadido del port (HashLink): el planeta se genera en otro hilo y la pantalla de carga sigue a su ritmo (antes, por tandas en
	 * cada imagen, un paso largo del generador la paraba hasta casi un segundo). --nothread lo hace como antes; --gencheck vuelve a
	 * generarlo en el hilo principal al acabar y dice si sale igual. Cada generador tiene su propio tampon (paso 2 de la
	 * refundicion): no comparte nada con el resto del juego mientras trabaja. El hilo lo lleva WorldData.genStep (genThread)
	 */
	public static var GEN_THREAD = #if hl Sys.args().indexOf("--nothread") < 0 #else false #end;
	var menuFog : Bool;

	// luz (Builder.relight del original): 0..15 por celda; LBASE = 10 equivale a luz plena
	public static inline var LBASE = 10;
	static inline var NOLIGHT = 8; // enumIndex(BTReduced): a partir de aqui el bloque no deja pasar la luz
	var light : haxe.io.Bytes;
	var idTag : Array<Int>;
	var sunP : Float;
	var sunF : Float;
	var lightIdx : Array<Int>;
	var lightInfos : Array<{ p : Int, f : Float, pw : Float }>;
	var mask : haxe.io.Bytes;
	var useMask = false;
	/** trozos que rehacer tras una bajada, los mas cercanos primero */
	var seaChunks = new Array<Int>();
	/** posicion de la camara (updateWrap): para rehacer primero lo que se ve */
	var viewX = 0.;
	var viewY = 0.;
	/** reparto de la luz de una bajada del mar que aun no ha acabado */
	var seaJob : SeaLight;
	var chunkMeshes : Array<Array<Int>>;
	var curList : Array<Int>;
	var immediate = new Array<Int>();
	var pendingRelight = new Array<Int>();
	var lightChunks = new Array<Int>();

	// la nave (ShipLogic/Level.extra del original): un volumen de 128x128x128 colgado sobre el planeta, desde z = SHIP_Z
	public static inline var SHIP_Z = WorldData.SHIP_Z;
	/** la nave de este planeta (solo en el mundo del planeta) */
	public var ship : World;
	/** altura desde la que entra el sol (-1 = desde arriba del todo); el hangar la pone bajo el techo (EditShip: planet.lightHeight) */
	public var lightTop = -1;
	var ownSky = true;

	/**
	 * genVersion: version del generador del planeta (SaveInfo.genVersion); null = la actual (gen.Generator.VERSION). events: los
	 * eventos del calendario de su primera generacion (SaveInfo.events); null = ninguno
	 */
	public function new( seed : Int, biomeName : String, sizeChunks : Int, parent : h3d.scene.Object, atlas : h3d.mat.Texture, menuFog = false, ?savedEdits : Array<Int>, ?shipData : ShipData.ShipDataInfo, ?sharedSky : Sky, ?genVersion : Null<Int>, ?events : Array<String> ) {
		var tNew = haxe.Timer.stamp();
		super(seed, biomeName, sizeChunks, savedEdits, shipData, genVersion, events);
		this.menuFog = menuFog;
		genThread = GEN_THREAD;
		this.atlas = atlas;
		chunkMeshes = [for( i in 0...(size >> 4) * (size >> 4) ) null];
		var croot = new ChunkRoot(parent);
		croot.onSync = cullChunks;
		root = croot;
		var biome : BiomeKind = Type.createEnum(BiomeKind, biomeName);
		// la nave comparte el cielo (niebla y curvatura) del planeta
		if( sharedSky != null ) {
			sky = sharedSky;
			ownSky = false;
		} else {
			sky = new Sky(root, biome, menuFog, size);
			sky.fog.curve = curve(size);
		}
		// animWater = { width : 0.5, scale : 0.3, speed : 0.5 }; Render.init ajusta width para que las olas cierren la vuelta
		// al planeta. La nave (sharedSky) no tiene agua que mover
		if( sharedSky == null ) {
			wave = new WaterWave();
			var w = 0.5;
			w -= ((w * size) % (Math.PI * 2)) / size;
			wave.width = w;
			wave.amp = Settings.waterWaves ? WAVE_AMP : 0;
			wave.time = 0;
		}
		var bd = Data.getBiome(biome);
		sunP = bd.sunPower;
		sunF = bd.sunFalloff == null ? 1 : bd.sunFalloff;
		genStarted = haxe.Timer.stamp();
		load.init = genStarted - tNew;
	}

	/** --loadtime: una linea con el tiempo de cada fase de la carga de este mundo (ms) */
	function loadTime() {
		if( !LOAD_TIME ) return;
		inline function t( v : Float ) return Std.int(v * 1000);
		var l = load;
		Sys.println("carga " + biomeName + (isShip ? " (nave)" : "") + (menuFog ? " (menu)" : "") + " " + size + ": inicio " + t(l.init)
			+ " ms, " + (isShip ? "celdas de la nave " : "generacion ") + t(l.gen) + " ms, celdas " + t(l.cells) + " ms, mar " + t(l.sea)
			+ " ms, cambios guardados " + t(l.edits) + " ms (" + l.editCells + " celdas), luz " + t(l.light) + " ms, mallas "
			+ t(l.mesh) + " ms (" + chunk + " trozos; de ellos " + t(l.meshEmit) + " ms en hacer y subir las mallas), en " + l.steps + " pasos; " + t(haxe.Timer.stamp() - genStarted)
			+ " ms desde el final del inicio" + (MESH_SUM ? ", suma de las mallas " + StringTools.hex(meshSumA, 4) + StringTools.hex(meshSumB, 4) : ""));
	}

	/** --meshsum: suma lo que se va a subir de una malla (su tipo, sus floats y sus indices) */
	function addMeshSum( m : ChunkBuf, kind : Int ) {
		var a = meshSumA, b = meshSumB;
		inline function add( v : Int ) {
			for( k in 0...4 ) {
				a = (a + ((v >>> (k * 8)) & 0xFF)) % 65521;
				b = (b + a) % 65521;
			}
		}
		add(kind);
		add(m.verts);
		for( i in 0...m.verts * ChunkBuf.STRIDE ) add(haxe.io.FPHelper.floatToI32(m.data[i]));
		for( i in 0...m.idx.length ) add(m.idx[i]);
		meshSumA = a;
		meshSumB = b;
	}

	override function shipWorld() : WorldData return ship;

	public inline function isReady() return phase >= 2;

	/** la luz de todo el mundo mientras se carga (lightTask), repartida entre los pasos, y lo que lleva gastado */
	var lighting : Void -> Bool;
	var lightSpent = 0.;

	/** avanza la luz hasta acabarla o hasta gastar el tiempo de este paso (empezado en t0); true si ha acabado */
	function lightSteps( t0 : Float, budgetMs : Float ) : Bool {
		var t1 = haxe.Timer.stamp();
		var more = true;
		while( more && (haxe.Timer.stamp() - t0) * 1000 < budgetMs )
			more = lighting();
		lightSpent += haxe.Timer.stamp() - t1;
		load.light = lightSpent;
		if( more ) return false;
		lighting = null;
		lightTime();
		return true;
	}

	/** --lighttime: lo que ha costado la luz de todo el mundo y su suma (Adler-32), para comprobar que no cambia */
	function lightTime() {
		if( Sys.args().indexOf("--lighttime") < 0 ) return;
		var ms = Std.int(lightSpent * 1000), a = 1, b = 0;
		for( i in 0...light.length ) {
			a = (a + light.get(i)) % 65521;
			b = (b + a) % 65521;
		}
		Sys.println("luz " + biomeName + (isShip ? " (nave)" : "") + " " + size + ": " + ms + " ms, suma "
			+ StringTools.hex(a, 4) + StringTools.hex(b, 4));
	}

	/** Avanza la carga durante budgetMs milisegundos; devuelve el progreso de 0 a 1. */
	public function step( budgetMs : Float ) : Float {
		if( unbounded ) budgetMs = 1e9;
		var t0 = haxe.Timer.stamp();
		if( phase < 2 ) load.steps++;
		if( phase == 0 ) {
			if( lighting == null ) {
				if( !genStep(t0, budgetMs) ) return progress = isShip ? 0.25 : gen.progress * 0.75;
				lighting = lightTask();
			}
			if( lightSteps(t0, budgetMs) ) phase = 1;
			return progress = 0.75;
		}
		if( phase == 1 ) {
			var n = size >> 4;
			var t1 = haxe.Timer.stamp();
			#if hl
			if( meshJobs == null && chunk == 0 && meshThreadCount() > 0 ) startMeshJobs(n * n);
			#end
			while( chunk < n * n ) {
				#if hl
				var j = meshJobs;
				if( j != null ) {
					var r = j.results[chunk];
					if( r == null ) {
						// el siguiente aun no esta: este hilo tambien hace uno mientras tanto (si queda alguno sin empezar)
						var i = j.claim();
						if( i < 0 ) {
							if( j.error != null ) throw j.error;
							break;
						}
						j.results[i] = fillChunk(meshCtx, i % n, Std.int(i / n));
					} else {
						j.results[chunk] = null;
						emitChunk(chunk % n, Std.int(chunk / n), r);
						chunk++;
					}
				} else
				#end
				{
					buildChunk(chunk % n, Std.int(chunk / n));
					chunk++;
				}
				if( (haxe.Timer.stamp() - t0) * 1000 >= budgetMs ) break;
			}
			load.mesh += haxe.Timer.stamp() - t1;
			if( chunk >= n * n ) {
				phase = 2;
				#if hl
				meshJobs = null;
				#end
				loadTime();
			}
			return progress = 0.75 + 0.25 * chunk / (n * n);
		}
		return progress = 1;
	}

	public function dispose() {
		// un hilo de generacion que no ha acabado para en el siguiente paso (el generador sigue vivo en el hasta entonces)
		genCancel = true;
		#if hl
		// y los de las mallas, al acabar el trozo que esten haciendo
		if( meshJobs != null ) meshJobs.cancel = true;
		#end
		if( ship != null ) ship.dispose();
		if( ownSky ) sky.dispose();
		for( m in meshes ) {
			if( m == null ) continue;
			m.remove();
			m.primitive.dispose();
		}
		for( ex in meshExtra )
			if( ex != null )
				for( c in ex ) if( c != null ) c.remove();
		meshExtra = [];
		meshes = [];
		meshCx = [];
		meshCy = [];
		freeMeshes = [];
		root.remove();
	}

	// ---------------------------------------------------------------- consulta de bloques (las de los datos, en WorldData)


	/**
	 * true si la cara contra este voxel se ve (aire o bloque que deja pasar la luz). Cambio del port: el Kube invisible tapa como
	 * un bloque lleno (lo que lo toca no tiene caras contra el; las suyas se pintan como el cielo)
	 */
	inline function open( x : Int, y : Int, z : Int ) : Bool {
		var id = voxel(x, y, z);
		return id == 0 || (tagOf(id) != BTFull && id != invisId);
	}

	// ---------------------------------------------------------------- Kube invisible (anadido del port)

	/**
	 * Kube invisible, como en Kube: a traves de el se ve el cielo aunque haya bloques detras, asi lo que encierra no se ve desde
	 * fuera (lo demas se ve como siempre en cuanto ningun Kube invisible lo tapa). Sus caras van a una malla aparte (INV_*) que
	 * se dibuja tres veces en la pasada "alpha", antes del agua:
	 * - LAYER_INVIS: el cielo de esa direccion (Sky.invisSky), escribiendo la profundidad, asi tapa todo lo de detras, y el bit
	 *   STENCIL_INVIS donde queda delante;
	 * - LAYER_INVIS_MARK: las caras de la vitre blindee teintee y de la glace noire marcan STENCIL_REVEAL donde estan delante de
	 *   lo que haya (solo el stencil);
	 * - LAYER_INVIS_REVEAL: con los dos bits, el Kube invisible como bajo una luz negra (Sky.invisReveal); el cristal se pinta
	 *   despues encima, como siempre.
	 */
	var invisId = -1;
	/** por id local: INV_NORMAL, INV_KUBE (el Kube invisible) o INV_REVEAL (vitre blindee teintee y glace noire, que lo revelan) */
	var invisRole : Array<Int> = [];
	static inline var INV_NORMAL = 0;
	static inline var INV_KUBE = 1;
	static inline var INV_REVEAL = 2;
	static inline var LAYER_INVIS = -9;
	static inline var LAYER_INVIS_MARK = -8;
	static inline var LAYER_INVIS_REVEAL = -7;
	static inline var STENCIL_INVIS = 1;
	static inline var STENCIL_REVEAL = 2;

	static function invisRoleOf( b : Block ) : Int {
		if( b == null ) return INV_NORMAL;
		return switch( b.k ) {
		case BKubeInvisible: INV_KUBE;
		case BShipGlassBlack, BBlackIce: INV_REVEAL;
		default: INV_NORMAL;
		}
	}

	/** true si alguna de las 6 celdas vecinas es un bloque que da luz (BFLight: neon, lamparas...) */
	function besideLamp( x : Int, y : Int, z : Int ) : Bool {
		return lightIdx[voxel(x - 1, y, z)] >= 0 || lightIdx[voxel(x + 1, y, z)] >= 0 || lightIdx[voxel(x, y - 1, z)] >= 0
			|| lightIdx[voxel(x, y + 1, z)] >= 0 || lightIdx[voxel(x, y, z - 1)] >= 0 || lightIdx[voxel(x, y, z + 1)] >= 0;
	}

	/** como Builder.hx del original: los bloques con alfa (hielo, cristal) dejan ver las caras de lo que hay detras */
	inline function openAlpha( x : Int, y : Int, z : Int ) : Bool {
		var id = voxel(x, y, z);
		if( id == 0 ) return true;
		var t = tagOf(id);
		return t != BTFull && t != BTAlpha;
	}

	/**
	 * openAlpha para las caras de los bloques con alfa que no son cascada (arena movediza, hielo, cristal). Cambio del port: la
	 * cascada cuenta como abierta, porque aqui baja de altura en cada paso (anadido del port) y por encima de su superficie se
	 * veia a traves del bloque; en el original era un bloque entero y la cara entre los dos no hacia falta
	 */
	inline function openAlphaNear( x : Int, y : Int, z : Int ) : Bool {
		return openAlpha(x, y, z) || liquidFam(voxel(x, y, z)) == 2;
	}

	/**
	 * Caras de la cascada. Cambio del port: tambien contra un bloque con alfa que no es cascada (cristal, hielo, arena movediza).
	 * Con openAlpha, como el original, una cascada rodeada de cristal no tenia ninguna cara a los lados y no se veia a traves
	 * del cristal; ahora la cara de la cascada y la del cristal (openAlphaNear) miran en sentidos contrarios y solo se ve una
	 */
	inline function openCascade( x : Int, y : Int, z : Int ) : Bool {
		var id = voxel(x, y, z);
		return openAlpha(x, y, z) || (tagOf(id) == BTAlpha && liquidFam(id) != 2);
	}

	/** Builder.isTransparentNot(p, BTWater) del original: ni bloque lleno ni agua (el aire cuenta como abierto) */
	inline function waterOpen( x : Int, y : Int, z : Int ) : Bool {
		var id = voxel(x, y, z);
		if( id == 0 ) return z > 0;
		var t = tagOf(id);
		return t != BTFull && t != BTWater;
	}

	// ---------------------------------------------------------------- luz

	/** diagnostico: recuento de celdas por bloque y tipo (solo para pruebas) */
	public function debugStats() : String {
		var counts = new Map<Int, Int>();
		for( i in 0...cells.length >> 1 ) {
			var id = cell(i);
			if( id != 0 ) counts.set(id, (counts.exists(id) ? counts.get(id) : 0) + 1);
		}
		var s = "";
		for( id in counts.keys() ) {
			var b = gen.blocks[id];
			s += id + ":" + (b == null ? "null" : Std.string(b.k) + "/" + Std.string(b.type)) + "=" + counts.get(id) + " ";
		}
		return s;
	}

	/** diagnostico: compara la luz actual con la de recalcular todo el planeta (solo para pruebas; la luz actual se queda) */
	public function debugLightCheck() : String {
		var cur = light;
		computeLight();
		var fresh = light;
		light = cur;
		var diff = 0, brighter = 0, maxd = 0, at = -1, seam = 0;
		for( p in 0...fresh.length ) {
			var d = cur.get(p) - fresh.get(p);
			if( d == 0 ) continue;
			diff++;
			if( d > 0 ) brighter++;
			var c = p >> ZBITS, x = c % size, y = Std.int(c / size);
			if( x < 12 || y < 12 || x >= size - 12 || y >= size - 12 ) seam++;
			if( (d < 0 ? -d : d) > maxd ) {
				maxd = d < 0 ? -d : d;
				at = p;
			}
		}
		var col = at >> ZBITS;
		return "celdas con otra luz " + diff + " (mas claras " + brighter + ", mas oscuras " + (diff - brighter) + ", junto a x = 0 o y = 0: " + seam + "), mayor diferencia " + maxd
			+ (at < 0 ? "" : " en " + (col % size) + "," + Std.int(col / size) + "," + (at & (HEIGHT - 1)));
	}

	/** añadido del port para la nave nodriza (hecha en Minecraft): caida de la luz de las lamparas por bloque (null = la de cada bloque) */
	public var lampFalloff : Null<Float> = null;
	/** añadido del port para la nave nodriza: luz minima en todo el mundo (0 = ninguna) */
	public var minLight = 0;

	/** luz de una celda (el mundo da la vuelta; por encima del techo es luz de sol plena) */
	public function lightAt( x : Int, y : Int, z : Int ) : Int {
		if( z >= SHIP_Z && ship != null ) {
			var lx = Std.int(shipLocal(x, shipDX)), ly = Std.int(shipLocal(y, shipDY));
			return lx >= ship.size || ly >= ship.size ? 0 : ship.lightAt(lx, ly, z - SHIP_Z);
		}
		if( z < 0 ) return 0;
		if( z >= HEIGHT ) return Std.int(sunP);
		if( x < 0 ) x += size else if( x >= size ) x -= size;
		if( y < 0 ) y += size else if( y >= size ) y -= size;
		return light.get(((x + y * size) << ZBITS) | z);
	}

	/**
	 * Copia de Builder.relight/processLight para todo el planeta: la luz de sol llena el aire hasta el primer bloque,
	 * se cuela de lado bajo los voladizos y se propaga por las cuevas con la caida de cada bioma;
	 * despues cada bloque luminoso (BFLight) ilumina su entorno.
	 */
	function computeLight() {
		var task = lightTask();
		while( task() ) {}
	}

	/**
	 * computeLight a trozos (anadido del port): de una vez tardaba 50-130 ms en la pantalla de carga de un planeta y casi un
	 * segundo en la de la nave nodriza. Cada llamada a la tarea hace un trozo (una fila de columnas al sol, unos miles de
	 * celdas de la onda, las lamparas de una fila) y devuelve false al acabar. Todo en el mismo orden que de una vez: la luz
	 * sale igual (--lighttime da su suma)
	 */
	function lightTask() : Void -> Bool {
		var n = size * size * HEIGHT;
		light = haxe.io.Bytes.alloc(n);
		idTag = [for( b in gen.blocks ) b == null ? 0 : Type.enumIndex(b.type)];
		var lmax = Std.int(sunP);
		var lsun = Std.int(sunP - sunF);
		if( lsun < 0 ) lsun = 0;
		var seeds = new Array<Int>();
		var top = lightTop >= 0 ? lightTop : HEIGHT - 1;
		var stage = 0, y = 0, p0 = 0;
		var wave : Void -> Bool = null;
		var infos = new Array<{ p : Int, f : Float }>();
		var lightIdx : Array<Int> = null, powers : Array<Float> = null;
		return function() {
			switch( stage ) {
			case 0:
				// luz de sol, una fila de columnas
				sunRow(y, lmax, lsun, top, seeds);
				if( ++y == size ) {
					stage = 1;
					wave = floodTask(seeds, sunP - sunF * 2, sunF);
				}
			case 1:
				if( wave() ) return true;
				// bloques luminosos
				lightIdx = [for( b in gen.blocks ) -1];
				for( i in 0...gen.blocks.length ) {
					var b = gen.blocks[i];
					if( b == null || b.special == null ) continue;
					switch( b.special ) {
					case BFLight(p, f):
						var ip = Std.int(p);
						if( ip > 15 ) ip = 15;
						lightIdx[i] = infos.length;
						infos.push({ p : ip, f : lampFalloff != null ? lampFalloff : (f == null ? 1.0 : f) });
					default:
					}
				}
				powers = [for( b in gen.blocks ) 0.];
				for( i in 0...gen.blocks.length ) {
					var b = gen.blocks[i];
					if( b == null || b.special == null ) continue;
					switch( b.special ) {
					case BFLight(p, _): powers[i] = p;
					default:
					}
				}
				stage = infos.length > 0 ? 2 : 3;
			case 2:
				// las lamparas de un cuarto de fila de columnas (en la nodriza, llena de lamparas, una fila entera pasaba de 50 ms)
				var end = p0 + (size * HEIGHT >> 2);
				lamps(p0, end, lightIdx, infos, powers);
				p0 = end;
				if( p0 >= n ) {
					stage = 3;
					p0 = 0;
				}
			default:
				if( minLight <= 0 || p0 >= n ) return false;
				var end = p0 + size * HEIGHT;
				for( p in p0...end )
					if( light.get(p) < minLight ) light.set(p, minLight);
				p0 = end;
			}
			return true;
		};
	}

	/** luz de sol de la fila y de columnas (lightTask) */
	function sunRow( y : Int, lmax : Int, lsun : Int, top : Int, seeds : Array<Int> ) {
		for( x in 0...size ) {
			var col = x + y * size;
			var base = col << ZBITS;
			var cxm = x == 0 ? col + size - 1 : col - 1;
			var cym = y == 0 ? col + size * (size - 1) : col - size;
			var z = top;
			while( z >= 0 ) {
				var p = base | z;
				var t = idTag[cell(p)];
				if( t != 0 ) {
					if( t < NOLIGHT ) {
						light.set(p, lsun);
						seeds.push(p);
					}
					break;
				}
				light.set(p, lmax);
				// la luz se cuela hacia los vecinos -x e -y que aun no la tienen
				var q = (cxm << ZBITS) | z;
				if( light.get(q) == 0 && idTag[cell(q)] < NOLIGHT ) {
					light.set(q, lsun);
					seeds.push(q);
				}
				q = (cym << ZBITS) | z;
				if( light.get(q) == 0 && idTag[cell(q)] < NOLIGHT ) {
					light.set(q, lsun);
					seeds.push(q);
				}
				z--;
			}
			// bajo el primer bloque: aire/bloques con luz directa a su lado
			while( z > 0 ) {
				var p = base | z;
				if( idTag[cell(p)] < NOLIGHT && (isSunAir((cxm << ZBITS) | z, lmax) || isSunAir((cym << ZBITS) | z, lmax)) ) {
					light.set(p, lsun);
					seeds.push(p);
				}
				z--;
			}
		}
	}

	/** las lamparas de las celdas p0 ... end - 1 (lightTask): cada una ilumina su entorno */
	function lamps( p0 : Int, end : Int, lightIdx : Array<Int>, infos : Array<{ p : Int, f : Float }>, powers : Array<Float> ) {
		for( p in p0...end ) {
			var id = cell(p);
			var li = lightIdx[id];
			if( li < 0 ) continue;
			var info = infos[li];
			if( light.get(p) >= info.p ) continue;
			light.set(p, info.p);
			flood([p], powers[id] - info.f, info.f);
		}
	}

	inline function isSunAir( p : Int, lmax : Int ) : Bool {
		return light.get(p) == lmax && idTag[cell(p)] == 0;
	}

	/** onda expansiva: cada anillo baja la luz en delta (Builder.processLight) */
	// listas de la inundacion reutilizadas (antes se creaba una por paso: con miles de luces, mucha basura y pausas)
	var floodA = new Array<Int>();
	var floodB = new Array<Int>();

	function flood( seeds : Array<Int>, lvalue : Float, delta : Float ) {
		var cur = seeds;
		var spare = floodA;
		while( true ) {
			var l = Std.int(lvalue);
			if( l > 15 ) l = 15;
			if( l <= 0 || cur.length == 0 ) break;
			var next = spare == cur ? (cur == floodA ? floodB : floodA) : spare;
			next.resize(0);
			for( p in cur )
				floodCell(p, l, next);
			spare = cur == floodA || cur == floodB ? cur : (next == floodA ? floodB : floodA);
			cur = next;
			lvalue -= delta;
		}
	}

	/** celdas de la onda de lightTask por llamada */
	static inline var FLOOD_CHUNK = 4096;

	/** flood a trozos (lightTask): FLOOD_CHUNK celdas del anillo por llamada, en el mismo orden; false al acabar */
	function floodTask( seeds : Array<Int>, lvalue : Float, delta : Float ) : Void -> Bool {
		var cur = seeds, next = new Array<Int>(), i = 0;
		var other = new Array<Int>();
		return function() {
			var l = Std.int(lvalue);
			if( l > 15 ) l = 15;
			if( l <= 0 || cur.length == 0 ) return false;
			var end = i + FLOOD_CHUNK;
			if( end > cur.length ) end = cur.length;
			floodRange(cur, i, end, l, next);
			i = end;
			if( i == cur.length ) {
				// el anillo siguiente
				var old = cur;
				cur = next;
				next = old == seeds ? other : old;
				next.resize(0);
				i = 0;
				lvalue -= delta;
			}
			return true;
		};
	}

	function floodRange( cur : Array<Int>, from : Int, to : Int, l : Int, next : Array<Int> ) {
		for( k in from...to )
			floodCell(cur[k], l, next);
	}

	/** un paso de la onda desde la celda p: sus 6 vecinas que tengan menos luz que l pasan a l y van a next */
	inline function floodCell( p : Int, l : Int, next : Array<Int> ) {
		var sz = size;
		var z = p & (HEIGHT - 1);
		var col = p >> ZBITS;
		var x = col % sz;
		var y = Std.int(col / sz);
		var c = x == 0 ? col + sz - 1 : col - 1;
		spread((c << ZBITS) | z, l, next);
		c = x == sz - 1 ? col - (sz - 1) : col + 1;
		spread((c << ZBITS) | z, l, next);
		c = y == 0 ? col + sz * (sz - 1) : col - sz;
		spread((c << ZBITS) | z, l, next);
		c = y == sz - 1 ? col - sz * (sz - 1) : col + sz;
		spread((c << ZBITS) | z, l, next);
		if( z > 0 ) spread(p - 1, l, next);
		if( z < HEIGHT - 1 ) spread(p + 1, l, next);
	}

	inline function spread( q : Int, l : Int, next : Array<Int> ) {
		if( light.get(q) < l && idTag[cell(q)] < NOLIGHT && (!useMask || mask.get(q >> ZBITS) != 0) ) {
			light.set(q, l);
			next.push(q);
		}
	}

	// ---------------------------------------------------------------- tablas por id (luz y tipo)

	override function resetTables() {
		idTag = [];
		lightIdx = [];
		lightInfos = [];
	}

	/** tablas de tipo y de luz de un id local de bloque */
	override function registerId( id : Int ) {
		while( idTag.length <= id ) idTag.push(0);
		while( lightIdx.length <= id ) lightIdx.push(-1);
		var b = gen.blocks[id];
		idTag[id] = b == null ? 0 : Type.enumIndex(b.type);
		while( invisRole.length <= id ) invisRole.push(INV_NORMAL);
		invisRole[id] = invisRoleOf(b);
		if( invisRole[id] == INV_KUBE ) invisId = id;
		lightIdx[id] = -1;
		if( b != null && b.special != null )
			switch( b.special ) {
			case BFLight(p, f):
				var ip = Std.int(p);
				if( ip > 15 ) ip = 15;
				lightIdx[id] = lightInfos.length;
				lightInfos.push({ p : ip, f : lampFalloff != null ? lampFalloff : (f == null ? 1.0 : f), pw : p });
			default:
			}
	}

	// ---------------------------------------------------------------- nivel del mar

	/*
	 * Bajada del mar (WorldData.reduceWater): el original rehace todas las celdas (cada una recalcula su luz al rehacerse). Aqui
	 * la luz solo cambia donde la capa quitada recibia el sol, con las mismas reglas que computeLight: el sol baja hasta el nuevo
	 * primer bloque, da luz de sol a los lados y se reparte desde ahi (stepSeaLight, en varios fotogramas si es mucho). Luego se
	 * rehacen solo los trozos con celdas quitadas o con otra luz y los que dan a ellos, los mas cercanos a la camara primero.
	 */
	var seaT0 = 0.;

	override function beforeSeaDrop() {
		// una bajada anterior a medias se termina antes
		while( seaJob != null ) stepSeaLight(1e9);
	}

	override function seaDropStart( z : Int ) {
		var cols = size * size;
		seaT0 = haxe.Timer.stamp();
		var j = seaJob = new SeaLight();
		j.z = z;
		j.top = lightTop >= 0 ? lightTop : HEIGHT - 1;
		j.lmax = Std.int(sunP);
		j.chg = haxe.io.Bytes.alloc(cols);
		j.sky = haxe.io.Bytes.alloc(cols);
		j.sky.fill(0, cols, 255);
		j.seen = haxe.io.Bytes.alloc((cols << ZBITS) >> 3);
		j.cand = [];
	}

	override function seaKept( col : Int, p : Int, id : Int ) {
		// agua del mar bajo un bloque en la nueva capa de arriba: con olas tiene cara de arriba (Builder.hx: anim && z == waterLevel)
		if( id != 0 && cell(p - 1) == seaId ) seaJob.chg.set(col, 1);
	}

	override function seaRemoved( col : Int, p : Int ) {
		var j = seaJob;
		j.removed++;
		j.chg.set(col, 1);
		// puede estar al sol si encima hay luz plena (la tiene todo el aire al sol); se mira en stepSeaLight
		if( j.z == j.top || light.get(p + 1) >= j.lmax ) j.cand.push(col);
	}

	override function seaDropEnd() {
		var j = seaJob;
		j.lsun = Std.int(sunP - sunF);
		if( j.lsun < 0 ) j.lsun = 0;
		j.cur = [];
		j.lvalue = sunP - sunF * 2;
		j.time = haxe.Timer.stamp() - seaT0;
		if( FLUSH_TIME ) Sys.println("flush: capa del mar quitada " + Std.int(j.time * 1000) + " ms");
		stepSeaLight(SEA_BUDGET);
	}

	/** primera altura desde la que la columna es aire hasta arriba (aire al sol), calculada una vez por bajada */
	inline function skyZ( col : Int ) : Int {
		var j = seaJob;
		var s = j.sky.get(col);
		if( s == 255 ) {
			var base = col << ZBITS;
			s = j.top + 1;
			while( s > 0 ) {
				var id = cell(base | (s - 1));
				if( id != 0 && idTag[id] != 0 ) break;
				s--;
			}
			j.sky.set(col, s);
		}
		return s;
	}

	/**
	 * Columna con la capa quitada al aire: el aire nuevo al sol tiene luz plena y da luz de sol a los lados como en
	 * computeLight, a -x y -y (la que se cuela) y a +x y +y (bajo el primer bloque), salvo de la ultima columna o fila a la
	 * primera, que computeLight recorre antes; el primer bloque, ahora mas abajo, tambien
	 */
	function seaSunColumn( col : Int ) {
		var j = seaJob;
		var x = col % size, y = Std.int(col / size);
		var base = col << ZBITS;
		var s = skyZ(col);
		j.sunCols++;
		for( k in s...j.z + 1 ) {
			var p = base | k;
			if( light.get(p) < j.lmax ) light.set(p, j.lmax);
			sunSide(((x == 0 ? size - 1 : x - 1) + y * size) << ZBITS | k);
			sunSide((x + (y == 0 ? size - 1 : y - 1) * size) << ZBITS | k);
			if( x < size - 1 ) sunSide(p + (1 << ZBITS));
			if( y < size - 1 ) sunSide(p + (size << ZBITS));
		}
		if( s > 0 ) sunSide(base | (s - 1));
	}

	/**
	 * Luz de sol de computeLight en una celda junto al aire al sol (o el primer bloque): semilla del reparto, aunque ya tenga
	 * mas luz de una lampara (en computeLight el sol va antes que las lamparas)
	 */
	function sunSide( q : Int ) {
		var j = seaJob;
		var t = idTag[cell(q)];
		if( t >= NOLIGHT || (j.seen.get(q >> 3) & (1 << (q & 7))) != 0 || (t == 0 && (q & (HEIGHT - 1)) >= skyZ(q >> ZBITS)) ) return;
		j.seen.set(q >> 3, j.seen.get(q >> 3) | (1 << (q & 7)));
		if( light.get(q) < j.lsun ) {
			light.set(q, j.lsun);
			j.chg.set(q >> ZBITS, 1);
		}
		j.cur.push(q);
	}

	/**
	 * El reparto de computeLight (flood) desde las semillas nuevas, anillo a anillo, durante budget segundos. Cruza tambien las
	 * celdas que ya tienen mas luz (de una lampara u otra semilla: en computeLight el sol se reparte antes que las lamparas) y
	 * no cruza el aire al sol; cada celda una vez, en el anillo mas cercano. Al acabar pone a rehacer los trozos tocados.
	 */
	function stepSeaLight( budget : Float ) {
		if( unbounded ) budget = 1e9;
		var j = seaJob;
		var ts = haxe.Timer.stamp();
		var sz = size, n = 0;
		// primero las semillas: las columnas de la capa quitada que ahora estan al aire hasta arriba
		while( j.ci < j.cand.length ) {
			var col = j.cand[j.ci++];
			if( skyZ(col) <= j.z ) seaSunColumn(col);
			if( (++n & 255) == 0 && haxe.Timer.stamp() - ts > budget ) {
				j.time += haxe.Timer.stamp() - ts;
				j.frames++;
				return;
			}
		}
		while( true ) {
			var l = Std.int(j.lvalue);
			if( l > 15 ) l = 15;
			if( l <= 0 || j.cur.length == 0 ) break;
			if( j.i >= j.cur.length ) {
				j.cur = j.next;
				j.next = [];
				j.i = 0;
				j.lvalue -= sunF;
				continue;
			}
			var p = j.cur[j.i++];
			var pz = p & (HEIGHT - 1);
			var col = p >> ZBITS;
			var x = col % sz, y = Std.int(col / sz);
			seaSpread(((x == 0 ? col + sz - 1 : col - 1) << ZBITS) | pz, l);
			seaSpread(((x == sz - 1 ? col - (sz - 1) : col + 1) << ZBITS) | pz, l);
			seaSpread(((y == 0 ? col + sz * (sz - 1) : col - sz) << ZBITS) | pz, l);
			seaSpread(((y == sz - 1 ? col - sz * (sz - 1) : col + sz) << ZBITS) | pz, l);
			if( pz > 0 ) seaSpread(p - 1, l);
			if( pz < HEIGHT - 1 ) seaSpread(p + 1, l);
			j.cells++;
			if( (++n & 1023) == 0 && haxe.Timer.stamp() - ts > budget ) {
				j.time += haxe.Timer.stamp() - ts;
				j.frames++;
				if( FLUSH_TIME ) Sys.println("flush: luz del mar " + Std.int((haxe.Timer.stamp() - ts) * 1000) + " ms");
				return;
			}
		}
		j.time += haxe.Timer.stamp() - ts;
		j.frames++;
		if( FLUSH_TIME ) Sys.println("flush: luz del mar " + Std.int((haxe.Timer.stamp() - ts) * 1000) + " ms (fin)");
		seaJob = null;
		// trozos que rehacer: los de las columnas tocadas y los que dan a ellas (caras y esquinas del agua en el borde)
		var nc = size >> 4;
		var queued = haxe.io.Bytes.alloc(nc * nc);
		for( id in seaChunks ) queued.set(id, 1);
		for( col in 0...size * size ) {
			if( j.chg.get(col) == 0 ) continue;
			var x = col % size, y = Std.int(col / size);
			for( dy in -1...2 )
				for( dx in -1...2 ) {
					var id = (wrapC(x + dx) >> 4) + (wrapC(y + dy) >> 4) * nc;
					if( queued.get(id) != 0 ) continue;
					queued.set(id, 1);
					seaChunks.push(id);
				}
		}
		var vx = viewX / CSIZE - 0.5, vy = viewY / CSIZE - 0.5;
		inline function dist( id : Int ) : Float {
			var dx = Math.abs(id % nc - vx), dy = Math.abs(Std.int(id / nc) - vy);
			if( dx > nc * 0.5 ) dx = nc - dx;
			if( dy > nc * 0.5 ) dy = nc - dy;
			return dx * dx + dy * dy;
		}
		seaChunks.sort(function(a, b) return Reflect.compare(dist(a), dist(b)));
		if( Dev.trace || FLUSH_TIME )
			Sys.println("mar: capa " + j.z + " quitada (" + j.removed + " celdas, " + j.sunCols + " al sol), nivel " + seaLevel + ", inundacion " + waterFlood
				+ "; luz " + Std.int(j.time * 1000) + " ms en " + j.frames + " fotogramas (" + j.cells + " celdas), " + seaChunks.length + " trozos que rehacer");
	}

	inline function seaSpread( q : Int, l : Int ) {
		var j = seaJob;
		var t = idTag[cell(q)];
		if( t < NOLIGHT && (j.seen.get(q >> 3) & (1 << (q & 7))) == 0 ) {
			var v = light.get(q);
			if( !(t == 0 && v >= j.lmax && (q & (HEIGHT - 1)) >= skyZ(q >> ZBITS)) ) {
				j.seen.set(q >> 3, j.seen.get(q >> 3) | (1 << (q & 7)));
				if( v < l ) {
					light.set(q, l);
					j.chg.set(q >> ZBITS, 1);
				}
				j.next.push(q);
			}
		}
	}

	/** WorldData.setWater: mismo bloque, otro nivel: solo hay que rehacer la malla */
	override function levelChanged( x : Int, y : Int ) {
		var n = size >> 4;
		for( dy in -1...2 )
			for( dx in -1...2 ) {
				var id = (wrapC(x + dx) >> 4) + (wrapC(y + dy) >> 4) * n;
				if( immediate.indexOf(id) < 0 ) immediate.push(id);
			}
	}

	/**
	 * Superficie inclinada de los liquidos que fluyen (anadido del port, como en Minecraft): familia 1 = agua (BTWater;
	 * el mar es fuente, el agua puesta fluye con niveles en waterLvl), familia 2 = cascada (fuente y Fall..Fall4).
	 */
	function liquidFam( id : Int ) : Int {
		if( id == 0 ) return 0;
		if( tagOf(id) == BTWater ) return 1;
		var b = gen.blocks[id];
		if( b == null ) return 0;
		return switch( b.k ) { case BCascadeSource, BCascadeFall, BCascadeFall2, BCascadeFall3, BCascadeFall4: 2; default: 0; };
	}

	inline function isWaterId( id : Int ) : Bool {
		return id != 0 && tagOf(id) == BTWater;
	}

	/** altura de la superficie de una celda (sin liquido encima): fuente 0.9 y cada paso 0.15 menos */
	function liquidCellH( x : Int, y : Int, z : Int, fam : Int ) : Float {
		var step = 0;
		if( fam == 1 ) {
			var v = waterLvl.get(cellKey(x, y, z));
			step = v == null || v >= 8 ? 0 : v;
		} else {
			var b = gen.blocks[voxel(x, y, z)];
			step = switch( b.k ) { case BCascadeFall: 1; case BCascadeFall2: 2; case BCascadeFall3: 3; case BCascadeFall4: 4; default: 0; };
		}
		return 0.9 - step * 0.15;
	}

	/** la celda se dibuja llena: con liquido igual encima, o agua del mar con un bloque encima (como el original) */
	function liquidFull( x : Int, y : Int, z : Int, fam : Int ) : Bool {
		var up = voxel(x, y, z + 1);
		if( liquidFam(up) == fam ) return true;
		return fam == 1 && up != 0 && !waterLvl.exists(cellKey(x, y, z));
	}

	/** altura de una esquina: media de las celdas de la familia que la tocan (1 si alguna tiene liquido encima) */
	function liquidCorner( cx : Int, cy : Int, z : Int, fam : Int ) : Float {
		var sum = 0., n = 0;
		for( d in 0...4 ) {
			var ix = cx - 1 + (d & 1), iy = cy - 1 + (d >> 1);
			if( liquidFam(voxel(ix, iy, z)) != fam ) continue;
			if( liquidFull(ix, iy, z, fam) ) return 1.;
			sum += liquidCellH(ix, iy, z, fam);
			n++;
		}
		return n == 0 ? 0.9 : sum / n;
	}

	/**
	 * caras de un liquido con la superficie inclinada; open dice que lados se ven. Con touch (el agua), las caras contra un
	 * bloque que no es aire (hielo, cristal, plantas, hojas, un bloque lleno sobre el mar con olas) van a touch y las demas,
	 * contra el aire, a m (ver emitMesh, tipos 2 y 6)
	 */
	function addLiquid( c : MeshCtx, m : ChunkBuf, b : Block, fam : Int, x : Int, y : Int, z : Int, open : Int -> Int -> Int -> Bool, su : Float, sd : Float, sx : Float, sy : Float, neg : Bool, ?touch : ChunkBuf ) {
		var fx = x, fy = y, fz = z;
		inline function side( nx, ny, nz ) return touch == null || voxel(nx, ny, nz) == 0 ? m : touch;
		var full = liquidFull(x, y, z, fam);
		var h00 = fz + (full ? 1. : liquidCorner(x, y, z, fam)), h10 = fz + (full ? 1. : liquidCorner(x + 1, y, z, fam));
		var h11 = fz + (full ? 1. : liquidCorner(x + 1, y + 1, z, fam)), h01 = fz + (full ? 1. : liquidCorner(x, y + 1, z, fam));
		// con olas, la capa de arriba del mar tiene su cara de arriba aunque haya un bloque lleno encima (Builder.hx del original:
		// anim && z == waterLevel): si no, al bajar la ola quedaba una franja sin agua bajo el borde del bloque.
		// La superficie inclinada queda por debajo de lo que haya encima, con aire entre los dos
		if( !full || open(x, y, z + 1) || (fam == 1 && wave != null && !isWaterId(voxel(x, y, z + 1)) && z == waterLevel()) )
			addQuadL(c, full ? side(x, y, z + 1) : m, [fx, fy, h00, fx + 1, fy, h10, fx + 1, fy + 1, h11, fx, fy + 1, h01], b.tu, su, neg, 0, 0, 1, x, y, z);
		if( open(x, y, z - 1) ) addQuadL(c, side(x, y, z - 1), [fx, fy + 1, fz, fx + 1, fy + 1, fz, fx + 1, fy, fz, fx, fy, fz], b.td, sd, neg, 0, 0, -1, x, y, z);
		if( open(x - 1, y, z) ) addQuadL(c, side(x - 1, y, z), [fx, fy + 1, fz, fx, fy, fz, fx, fy, h00, fx, fy + 1, h01], b.tlr, sx, neg, -1, 0, 0, x, y, z);
		if( open(x + 1, y, z) ) addQuadL(c, side(x + 1, y, z), [fx + 1, fy, fz, fx + 1, fy + 1, fz, fx + 1, fy + 1, h11, fx + 1, fy, h10], b.tlr, sx, neg, 1, 0, 0, x, y, z);
		if( open(x, y - 1, z) ) addQuadL(c, side(x, y - 1, z), [fx, fy, fz, fx + 1, fy, fz, fx + 1, fy, h10, fx, fy, h00], b.tlr, sy, neg, 0, -1, 0, x, y, z);
		if( open(x, y + 1, z) ) addQuadL(c, side(x, y + 1, z), [fx + 1, fy + 1, fz, fx, fy + 1, fz, fx, fy + 1, h01, fx + 1, fy + 1, h11], b.tlr, sy, neg, 0, 1, 0, x, y, z);
		if( full ) {
			// llena junto a liquido mas bajo: la pared entre las dos alturas, si no queda un hueco
			inline function lower( nx, ny ) return liquidFam(voxel(nx, ny, z)) == fam && !liquidFull(nx, ny, z, fam);
			var c00 = fz + liquidCorner(x, y, z, fam), c10 = fz + liquidCorner(x + 1, y, z, fam), c11 = fz + liquidCorner(x + 1, y + 1, z, fam), c01 = fz + liquidCorner(x, y + 1, z, fam);
			if( lower(x - 1, y) ) addQuadL(c, m, [fx, fy + 1, c01, fx, fy, c00, fx, fy, h00, fx, fy + 1, h01], b.tlr, sx, neg, -1, 0, 0, x, y, z);
			if( lower(x + 1, y) ) addQuadL(c, m, [fx + 1, fy, c10, fx + 1, fy + 1, c11, fx + 1, fy + 1, h11, fx + 1, fy, h10], b.tlr, sx, neg, 1, 0, 0, x, y, z);
			if( lower(x, y - 1) ) addQuadL(c, m, [fx, fy, c00, fx + 1, fy, c10, fx + 1, fy, h10, fx, fy, h00], b.tlr, sy, neg, 0, -1, 0, x, y, z);
			if( lower(x, y + 1) ) addQuadL(c, m, [fx + 1, fy + 1, c11, fx, fy + 1, c01, fx, fy + 1, h01, fx + 1, fy + 1, h11], b.tlr, sy, neg, 0, 1, 0, x, y, z);
		}
	}

	/** WorldData.setBlock ha cambiado la celda key: el trozo se rehace al momento; la luz y los vecinos, en los siguientes fotogramas */
	override function cellChanged( x : Int, y : Int, z : Int, key : Int ) {
		var n = size >> 4;
		for( dy in -1...2 )
			for( dx in -1...2 ) {
				var c = wrapC(x + dx) >> 4, d = wrapC(y + dy) >> 4;
				var id = c + d * n;
				if( immediate.indexOf(id) < 0 ) immediate.push(id);
			}
		// mientras tanto, un hueco nuevo toma la luz de su vecino mas claro (si no, se veria negro hasta recalcular)
		if( idTag[cell(key)] < NOLIGHT ) {
			var best = light.get(key);
			inline function nb( q : Int ) { var v = light.get(q); if( v > best ) best = v; }
			nb(((wrapC(x - 1) + y * size) << ZBITS) | z);
			nb(((wrapC(x + 1) + y * size) << ZBITS) | z);
			nb(((x + wrapC(y - 1) * size) << ZBITS) | z);
			nb(((x + wrapC(y + 1) * size) << ZBITS) | z);
			nb(key - 1);
			nb(key + 1);
			light.set(key, best);
		}
		pendingRelight.push(key);
		// la luz de la zona se recalcula cuando se deja de editar un momento: al excavar seguido (creativo) no se
		// recalcula en cada bloque, que en la nave nodriza (miles de luces) bajaba mucho los fotogramas
		editQuiet = 8;
	}

	var editQuiet = 0;

	/** Procesa lo pendiente tras editar: trozos inmediatos, una zona de luz y unos pocos trozos por fotograma. */
	static var FLUSH_TIME = Sys.args().indexOf("--flushtime") >= 0;
	public function flush() {
		var n = size >> 4;
		var tm = FLUSH_TIME && hasPending() ? haxe.Timer.stamp() : 0.;
		var nImm = immediate.length;
		while( immediate.length > 0 ) {
			var id = immediate.pop();
			buildChunk(id % n, Std.int(id / n));
		}
		if( tm > 0 ) { var t = haxe.Timer.stamp(); if( nImm > 0 ) Sys.println("flush: " + nImm + " trozos inmediatos " + Std.int((t - tm) * 1000) + " ms"); tm = t; }
		if( editQuiet > 0 ) editQuiet--;
		else if( pendingRelight.length > 0 ) {
			var key = pendingRelight.shift();
			var col = key >> ZBITS;
			var x = col % size, y = Std.int(col / size);
			// las ediciones cercanas entran en la misma zona: una sola pasada para todas
			var i = pendingRelight.length;
			while( i-- > 0 ) {
				var c2 = pendingRelight[i] >> ZBITS;
				var ddx = c2 % size - x, ddy = Std.int(c2 / size) - y;
				if( ddx > size >> 1 ) ddx -= size; else if( ddx < -(size >> 1) ) ddx += size;
				if( ddy > size >> 1 ) ddy -= size; else if( ddy < -(size >> 1) ) ddy += size;
				if( ddx >= -6 && ddx <= 6 && ddy >= -6 && ddy <= 6 ) pendingRelight.splice(i, 1);
			}
			// solo se rehacen los trozos donde la luz ha cambiado de verdad (antes, todos los de la zona)
			var changed = relightRegion(x, y, 12);
			if( tm > 0 ) { var t = haxe.Timer.stamp(); Sys.println("flush: luz de la zona " + Std.int((t - tm) * 1000) + " ms, trozos con cambios " + (changed == null ? -1 : changed.length)); tm = t; }
			if( changed == null )
				for( cy in (y - 12) >> 4...((y + 12) >> 4) + 1 )
					for( cx in (x - 12) >> 4...((x + 12) >> 4) + 1 ) {
						var wx = cx < 0 ? cx + n : (cx >= n ? cx - n : cx);
						var wy = cy < 0 ? cy + n : (cy >= n ? cy - n : cy);
						var id = wx + wy * n;
						if( lightChunks.indexOf(id) < 0 ) lightChunks.push(id);
					}
			else
				for( id in changed ) if( lightChunks.indexOf(id) < 0 ) lightChunks.push(id);
		}
		var k = 0;
		// uno por fotograma (en la nave nodriza cada trozo cuesta ~10 ms)
		while( lightChunks.length > 0 && k < 1 ) {
			var id = lightChunks.shift();
			buildChunk(id % n, Std.int(id / n));
			k++;
		}
		if( tm > 0 && k > 0 ) Sys.println("flush: " + k + " trozos de luz " + Std.int((haxe.Timer.stamp() - tm) * 1000) + " ms (quedan " + lightChunks.length + ")");
		// bajada del mar: primero se acaba de repartir la luz; luego los trozos tocados, al menos uno por fotograma y los que
		// quepan en SEA_BUDGET
		if( seaJob != null ) stepSeaLight(SEA_BUDGET);
		else if( seaChunks.length > 0 ) {
			var ts = haxe.Timer.stamp();
			k = 0;
			do {
				var id = seaChunks.shift();
				buildChunk(id % n, Std.int(id / n));
				k++;
			} while( seaChunks.length > 0 && (unbounded || haxe.Timer.stamp() - ts < SEA_BUDGET) );
			if( FLUSH_TIME ) Sys.println("flush: " + k + " trozos del mar " + Std.int((haxe.Timer.stamp() - ts) * 1000) + " ms (quedan " + seaChunks.length + ")");
		}
	}

	/** tiempo por fotograma para la luz y los trozos de una bajada del mar (s) */
	static inline var SEA_BUDGET = 0.006;
	/** --fixeddt (pruebas): la carga y los trabajos repartidos acaban en un paso, sin depender de lo deprisa que va la maquina */
	public static var unbounded = Lambda.exists(Sys.args(), a -> StringTools.startsWith(a, "--fixeddt="));

	public inline function hasPending() : Bool {
		return immediate.length > 0 || pendingRelight.length > 0 || lightChunks.length > 0 || seaChunks.length > 0 || seaJob != null;
	}

	/** Recalcula la luz de una zona (radio rIn) usando las fuentes de una zona mayor, como el original pero local. */
	/** devuelve los trozos cuya luz cambio (null = no se sabe: hay que rehacerlos todos) */
	function relightRegion( cx : Int, cy : Int, rIn : Int ) : Array<Int> {
		var rOut = rIn + 16;
		if( rOut * 2 + 1 >= size ) {
			computeLight();
			return null;
		}
		var changed = new Array<Int>();
		var nc = size >> 4;
		var span = rOut * 2 + 1;
		if( mask == null ) mask = haxe.io.Bytes.alloc(size * size);
		var saved = haxe.io.Bytes.alloc(span * span * HEIGHT);
		var cols = new Array<Int>();
		for( dy in -rOut...rOut + 1 )
			for( dx in -rOut...rOut + 1 ) {
				var col = wrapC(cx + dx) + wrapC(cy + dy) * size;
				cols.push(col);
				mask.set(col, 1);
			}
		for( i in 0...cols.length ) {
			var base = cols[i] << ZBITS;
			saved.blit(i * HEIGHT, light, base, HEIGHT);
			light.fill(base, HEIGHT, 0);
		}
		useMask = true;
		var lmax = Std.int(sunP);
		var lsun = Std.int(sunP - sunF);
		if( lsun < 0 ) lsun = 0;
		var seeds = new Array<Int>();
		var ts = FLUSH_TIME ? haxe.Timer.stamp() : 0.;
		for( col in cols ) sunColumn(col, lmax, lsun, seeds);
		flood(seeds, sunP - sunF * 2, sunF);
		if( FLUSH_TIME ) Sys.println("  sol " + Std.int((haxe.Timer.stamp() - ts) * 1000) + " ms");
		for( col in cols ) {
			var base = col << ZBITS;
			for( z in 1...HEIGHT ) {
				var p = base | z;
				var li = lightIdx[cell(p)];
				if( li < 0 ) continue;
				var info = lightInfos[li];
				if( light.get(p) >= info.p ) continue;
				light.set(p, info.p);
				// la caida de la nave nodriza se fija despues de crear el mundo: aqui igual que en computeLight
				var f = lampFalloff != null ? lampFalloff : info.f;
				flood([p], info.pw - f, f);
			}
		}
		if( FLUSH_TIME ) Sys.println("  lamparas " + Std.int((haxe.Timer.stamp() - ts) * 1000) + " ms");
		useMask = false;
		for( i in 0...cols.length ) {
			var dx = i % span - rOut, dy = Std.int(i / span) - rOut;
			if( dx > rIn || dx < -rIn || dy > rIn || dy < -rIn )
				light.blit(cols[i] << ZBITS, saved, i * HEIGHT, HEIGHT);
			else {
				var base = cols[i] << ZBITS;
				// la luz minima de la nave nodriza tambien al recalcular una zona (si no, al abrir una puerta todo se oscurecia)
				if( minLight > 0 )
					for( z in 0...HEIGHT ) if( light.get(base | z) < minLight ) light.set(base | z, minLight);
				var diff = false, sb = i * HEIGHT;
				for( z in 0...HEIGHT )
					if( light.get(base | z) != saved.get(sb + z) ) {
						diff = true;
						break;
					}
				if( diff ) {
					// la luz de una columna se ve en su trozo y, en los bordes, en los vecinos (caras que dan a ella)
					var col = cols[i];
					var x = col % size, y = Std.int(col / size);
					for( ddy in -1...2 )
						for( ddx in -1...2 ) {
							var id = (wrapC(x + ddx) >> 4) + (wrapC(y + ddy) >> 4) * nc;
							if( changed.indexOf(id) < 0 ) changed.push(id);
						}
				}
			}
			mask.set(cols[i], 0);
		}
		return changed;
	}

	/** luz de sol de una columna (misma logica que computeLight, para una zona) */
	function sunColumn( col : Int, lmax : Int, lsun : Int, seeds : Array<Int> ) {
		var x = col % size, y = Std.int(col / size);
		var base = col << ZBITS;
		var cxm = x == 0 ? col + size - 1 : col - 1;
		var cym = y == 0 ? col + size * (size - 1) : col - size;
		var okx = !useMask || mask.get(cxm) != 0;
		var oky = !useMask || mask.get(cym) != 0;
		var z = lightTop >= 0 ? lightTop : HEIGHT - 1;
		while( z >= 0 ) {
			var p = base | z;
			var t = idTag[cell(p)];
			if( t != 0 ) {
				if( t < NOLIGHT ) {
					light.set(p, lsun);
					seeds.push(p);
				}
				break;
			}
			light.set(p, lmax);
			if( okx ) {
				var q = (cxm << ZBITS) | z;
				if( light.get(q) == 0 && idTag[cell(q)] < NOLIGHT ) {
					light.set(q, lsun);
					seeds.push(q);
				}
			}
			if( oky ) {
				var q = (cym << ZBITS) | z;
				if( light.get(q) == 0 && idTag[cell(q)] < NOLIGHT ) {
					light.set(q, lsun);
					seeds.push(q);
				}
			}
			z--;
		}
		while( z > 0 ) {
			var p = base | z;
			if( idTag[cell(p)] < NOLIGHT && ((okx && isSunAir((cxm << ZBITS) | z, lmax)) || (oky && isSunAir((cym << ZBITS) | z, lmax))) ) {
				light.set(p, lsun);
				seeds.push(p);
			}
			z--;
		}
	}

	// ---------------------------------------------------------------- mallado

	/** lo que usa el mallado en este hilo (buildChunk; los otros hilos de la carga tienen el suyo) */
	var meshCtx = new MeshCtx();

	/**
	 * Cara con la luz del original (Builder.addQuad): cada vertice promedia la luz de las 4 celdas que lo rodean
	 * en el plano exterior de la cara, multiplicada por la sombra de la cara. Con BFNoShade (neg) no depende de la luz.
	 * (cx,cy,cz) es la celda del bloque y (ox,oy,oz) la normal de la cara; uniform usa solo la celda exterior.
	 */
	function addQuadL( c : MeshCtx, m : ChunkBuf, p : Array<Float>, tile : Int, shade : Float, neg : Bool, ox : Int, oy : Int, oz : Int, cx : Int, cy : Int, cz : Int, uniform = false, ?lp : Array<Float> ) {
		if( tile < 0 || tile >= 0xFFF ) return;
		if( neg ) {
			c.shv[0] = c.shv[1] = c.shv[2] = c.shv[3] = shade;
		} else if( uniform || (lp != null && lightAt(cx + ox, cy + oy, cz + oz) == 0) ) {
			var l : Float = lightAt(cx + ox, cy + oy, cz + oz);
			// cambio del port: si al lado hay otro bloque que no deja pasar la luz (p. ej. dos hierros juntos), la cara
			// salia negra; se usa la luz mas alta alrededor del bloque
			if( l == 0 ) {
				l = (Math.max(Math.max(lightAt(cx + 1, cy, cz), lightAt(cx - 1, cy, cz)), Math.max(Math.max(lightAt(cx, cy + 1, cz), lightAt(cx, cy - 1, cz)), Math.max(lightAt(cx, cy, cz + 1), lightAt(cx, cy, cz - 1)))));
			}
			l = l * shade / LBASE;
			c.shv[0] = c.shv[1] = c.shv[2] = c.shv[3] = l;
		} else {
			var nx = cx + ox, ny = cy + oy, nz = cz + oz;
			// lp: esquinas de la cara entera de la celda, para la luz de las caras de un bloque parcial (Builder.addCustomQuad:
			// la luz de cada esquina sale de las celdas vecinas, como en un bloque entero, aunque la cara sea mas pequena)
			var q = lp != null ? lp : p;
			for( k in 0...4 ) {
				var vx = Std.int(q[k * 3]), vy = Std.int(q[k * 3 + 1]), vz = Std.int(q[k * 3 + 2]);
				var s = 0;
				for( a in 0...2 )
					for( b in 0...2 ) {
						if( ox != 0 ) s += lightAt(nx, vy - a, vz - b);
						else if( oy != 0 ) s += lightAt(vx - a, ny, vz - b);
						else s += oz > 0 ? cornerLight(vx - a, vy - b, nz) : lightAt(vx - a, vy - b, nz);
					}
				c.shv[k] = s * shade * (0.25 / LBASE);
			}
			if( c.lightLerp && lp != null ) {
				for( k in 0...4 ) c.shc[k] = c.shv[k];
				// lp es un rectangulo: lp0, lp0 + e1, lp0 + e1 + e2, lp0 + e2
				var ax = lp[3] - lp[0], ay = lp[4] - lp[1], az = lp[5] - lp[2];
				var bx = lp[9] - lp[0], by = lp[10] - lp[1], bz = lp[11] - lp[2];
				var aa = ax * ax + ay * ay + az * az, bb = bx * bx + by * by + bz * bz;
				for( k in 0...4 ) {
					var rx = p[k * 3] - lp[0], ry = p[k * 3 + 1] - lp[1], rz = p[k * 3 + 2] - lp[2];
					var s = (rx * ax + ry * ay + rz * az) / aa, t = (rx * bx + ry * by + rz * bz) / bb;
					c.shv[k] = (1 - s) * (1 - t) * c.shc[0] + s * (1 - t) * c.shc[1] + s * t * c.shc[2] + (1 - s) * t * c.shc[3];
				}
			}
		}
		addQuad4(c, m, p, tile, oz > 0 ? FACE_UP : oz < 0 ? FACE_DOWN : FACE_SIDE);
	}

	/**
	 * Luz de una celda para la esquina de una cara. Cambio del port: un bloque parcial (BTReduced: lingotes de hierro o
	 * aluminio, placas...) no deja pasar la luz, como en el original, y las caras que la tomaban de el salian negras: el suelo
	 * entre cuatro lingotes juntos se veia oscuro. Se usa la luz mas alta alrededor de ese bloque, como sus propias caras (ERRORES #4).
	 * Solo para las caras de arriba (el suelo bajo el bloque): en paredes y techos se mantiene la sombra de contacto del original.
	 */
	function cornerLight( x : Int, y : Int, z : Int ) : Int {
		var l = lightAt(x, y, z);
		if( l != 0 ) return l;
		var b = block(x, y, z);
		if( b == null || b.type != BTReduced ) return 0;
		return Std.int(Math.max(Math.max(lightAt(x + 1, y, z), lightAt(x - 1, y, z)), Math.max(Math.max(lightAt(x, y + 1, z), lightAt(x, y - 1, z)), Math.max(lightAt(x, y, z + 1), lightAt(x, y, z - 1)))));
	}

	/** caras de addQuad4: la de arriba (+z), la de abajo (-z) y las de los lados */
	public static inline var FACE_UP = 0;
	public static inline var FACE_DOWN = 1;
	public static inline var FACE_SIDE = 2;

	/**
	 * Una cara con su casilla. Una cara entera lleva la casilla entera en el sentido del original (Builder.addQuad); el original y
	 * el port tienen la misma camara de mano izquierda (h3d.Camera del original con up = (0,0,-1), Heaps): mirando hacia +x, +y
	 * queda a la derecha. Arriba, lo de arriba de la casilla va hacia +x y su derecha hacia +y (la flecha del suelo del hangar
	 * apunta al morro de la nave); abajo, igual (vista desde abajo sale del reves, como en el original); en los lados, de pie y
	 * vista desde fuera al derecho. Los vertices llegan en el mismo orden para cada direccion (fillChunk, addLiquid): arriba
	 * (x,y) (x+1,y) (x+1,y+1) (x,y+1), abajo (x,y+1) (x+1,y+1) (x+1,y) (x,y) y, en los lados, los dos de abajo y luego los dos
	 * de arriba, de derecha a izquierda vistos desde fuera. Cambio respecto a antes: el port ponia la casilla con su izquierda
	 * hacia -x y lo de arriba hacia +y arriba y abajo, y con la izquierda y la derecha cambiadas en los lados: todas salian del
	 * reves (el EXIT del teletransportador se leia al reves, la flecha del hangar apuntaba al costado). Las caras de los bloques
	 * parciales (redFace) ya iban como el original (Builder.addCustomQuad).
	 */
	function addQuad4( c : MeshCtx, m : ChunkBuf, p : Array<Float>, tile : Int, face : Int ) {
		if( tile < 0 || tile >= 0xFFF ) return;
		var tx = tile & 63, ty = tile >> 6;
		var u0 = tx / 64 + (1 - TE) / 128, v0 = ty / 64 + (1 - TE) / 128;
		var u1 = u0 + TE / 64, v1 = v0 + TE / 64;
		var b = m.verts;
		if( c.redFace >= 0 ) {
			// bloque parcial (BTReduced): como Builder.addCustomQuad, la cara muestra un RECORTE de la casilla del tamano de la cara
			// (en bloques), desde su esquina superior izquierda, en vez de la casilla entera estirada
			for( k in 0...4 ) {
				var px = p[k * 3], py = p[k * 3 + 1], pz = p[k * 3 + 2];
				var u : Float, v : Float;
				switch( c.redFace ) {
				case 0, 1: u = py - c.redB[1]; v = c.redB[2] - px;
				case 2: u = py - c.redB[1]; v = c.redB[4] - pz;
				case 3: u = c.redB[3] - py; v = c.redB[4] - pz;
				case 4: u = c.redB[2] - px; v = c.redB[4] - pz;
				default: u = px - c.redB[0]; v = c.redB[4] - pz;
				}
				c.redU[k] = u;
				c.redV[k] = v;
			}
			if( c.redInset > 0 ) {
				Stair.inset(c.redU, c.redInset);
				Stair.inset(c.redV, c.redInset);
			}
			for( k in 0...4 ) m.vertex(p[k * 3], p[k * 3 + 1], p[k * 3 + 2], (tx + c.redU[k] * TE) / 64, (ty + c.redV[k] * TE) / 64, c.shv[k]);
			c.redFace = -1;
		} else if( face == FACE_UP ) {
			m.vertex(p[0], p[1], p[2], u0, v1, c.shv[0]);
			m.vertex(p[3], p[4], p[5], u0, v0, c.shv[1]);
			m.vertex(p[6], p[7], p[8], u1, v0, c.shv[2]);
			m.vertex(p[9], p[10], p[11], u1, v1, c.shv[3]);
		} else if( face == FACE_DOWN ) {
			m.vertex(p[0], p[1], p[2], u1, v1, c.shv[0]);
			m.vertex(p[3], p[4], p[5], u1, v0, c.shv[1]);
			m.vertex(p[6], p[7], p[8], u0, v0, c.shv[2]);
			m.vertex(p[9], p[10], p[11], u0, v1, c.shv[3]);
		} else {
			m.vertex(p[0], p[1], p[2], u1, v1, c.shv[0]);
			m.vertex(p[3], p[4], p[5], u0, v1, c.shv[1]);
			m.vertex(p[6], p[7], p[8], u0, v0, c.shv[2]);
			m.vertex(p[9], p[10], p[11], u1, v0, c.shv[3]);
		}
		// la diagonal se elige segun la luz para evitar costuras raras
		if( c.shv[0] + c.shv[2] >= c.shv[1] + c.shv[3] ) {
			m.tri(b, b + 1, b + 2);
			m.tri(b, b + 2, b + 3);
		} else {
			m.tri(b + 1, b + 2, b + 3);
			m.tri(b + 1, b + 3, b);
		}
		c.faces++;
	}

	/**
	 * Escalera (anadido del port, Stair): como un bloque parcial (BTReduced), pero con sus caras: las del borde de la celda se ven
	 * si el vecino deja verlas (open), la huella y la contrahuella del escalon siempre. Arriba y abajo, cada cara muestra su trozo
	 * de la casilla del bloque entero; en los lados, la de su pieza desde arriba (StairFace.top). La luz es la de las esquinas de la
	 * cara entera de la celda de ese lado, como las demas, pero repartida segun donde cae cada vertice (lightLerp): varias caras de
	 * un mismo lado casan sin costuras.
	 */
	function addStair( c : MeshCtx, m : ChunkBuf, b : Block, x : Int, y : Int, z : Int, su : Float, sd : Float, sx : Float, sy : Float, neg : Bool ) {
		var lamp = besideLamp(x, y, z);
		var fx : Float = x, fy : Float = y, fz : Float = z;
		c.lightLerp = true;
		c.redInset = Stair.UV_INSET;
		for( f in Stair.faces(b.stair) ) {
			var ox = Stair.FACE_DX[f.f], oy = Stair.FACE_DY[f.f], oz = Stair.FACE_DZ[f.f];
			if( f.edge && !open(x + ox, y + oy, z + oz) ) continue;
			var x1 = fx + f.x1, y1 = fy + f.y1, z1 = fz + f.z1, x2 = fx + f.x2, y2 = fy + f.y2, z2 = fz + f.z2;
			c.redB = [fx, fy, fx + 1, fy + 1, fz + f.top];
			c.redFace = f.f;
			switch( f.f ) {
			case 0: addQuadL(c, m, qp(c, x1, y1, z2, x2, y1, z2, x2, y2, z2, x1, y2, z2), b.tu, su, neg, 0, 0, 1, x, y, z, lamp, qp2(c, fx, fy, fz + 1, fx + 1, fy, fz + 1, fx + 1, fy + 1, fz + 1, fx, fy + 1, fz + 1));
			case 1: addQuadL(c, m, qp(c, x1, y2, z1, x2, y2, z1, x2, y1, z1, x1, y1, z1), b.td, sd, neg, 0, 0, -1, x, y, z, lamp, qp2(c, fx, fy + 1, fz, fx + 1, fy + 1, fz, fx + 1, fy, fz, fx, fy, fz));
			case 2: addQuadL(c, m, qp(c, x1, y2, z1, x1, y1, z1, x1, y1, z2, x1, y2, z2), b.tlr, sx, neg, -1, 0, 0, x, y, z, lamp, qp2(c, fx, fy + 1, fz, fx, fy, fz, fx, fy, fz + 1, fx, fy + 1, fz + 1));
			case 3: addQuadL(c, m, qp(c, x2, y1, z1, x2, y2, z1, x2, y2, z2, x2, y1, z2), b.tlr, sx, neg, 1, 0, 0, x, y, z, lamp, qp2(c, fx + 1, fy, fz, fx + 1, fy + 1, fz, fx + 1, fy + 1, fz + 1, fx + 1, fy, fz + 1));
			case 4: addQuadL(c, m, qp(c, x1, y1, z1, x2, y1, z1, x2, y1, z2, x1, y1, z2), b.tlr, sy, neg, 0, -1, 0, x, y, z, lamp, qp2(c, fx, fy, fz, fx + 1, fy, fz, fx + 1, fy, fz + 1, fx, fy, fz + 1));
			default: addQuadL(c, m, qp(c, x2, y2, z1, x1, y2, z1, x1, y2, z2, x2, y2, z2), b.tlr, sy, neg, 0, 1, 0, x, y, z, lamp, qp2(c, fx + 1, fy + 1, fz, fx, fy + 1, fz, fx, fy + 1, fz + 1, fx + 1, fy + 1, fz + 1));
			}
			c.redFace = -1;
		}
		c.lightLerp = false;
		c.redInset = 0;
	}

	inline function qp( mc : MeshCtx, a : Float, b : Float, c : Float, d : Float, e : Float, f : Float, g : Float, h : Float, i : Float, j : Float, k : Float, l : Float ) {
		var q = mc.quadA;
		q[0] = a; q[1] = b; q[2] = c; q[3] = d; q[4] = e; q[5] = f; q[6] = g; q[7] = h; q[8] = i; q[9] = j; q[10] = k; q[11] = l;
		return q;
	}
	inline function qp2( mc : MeshCtx, a : Float, b : Float, c : Float, d : Float, e : Float, f : Float, g : Float, h : Float, i : Float, j : Float, k : Float, l : Float ) {
		var q = mc.quadB;
		q[0] = a; q[1] = b; q[2] = c; q[3] = d; q[4] = e; q[5] = f; q[6] = g; q[7] = h; q[8] = i; q[9] = j; q[10] = k; q[11] = l;
		return q;
	}

	/** raices de las sombras de cada bloque del generador (shadeUp, shadeDown, shadeX, shadeY: 4 por numero local), una vez */
	var shadeTab : Array<Float> = [];
	inline function shadeIndex( id : Int ) : Int {
		if( (id << 2) >= shadeTab.length ) fillShades();
		return id << 2;
	}
	function fillShades() {
		for( i in (shadeTab.length >> 2)...gen.blocks.length ) {
			var b = gen.blocks[i];
			if( b == null ) {
				for( k in 0...4 ) shadeTab.push(1);
				continue;
			}
			shadeTab.push(Math.sqrt(b.shadeUp));
			shadeTab.push(Math.sqrt(b.shadeDown));
			shadeTab.push(Math.sqrt(b.shadeX));
			shadeTab.push(Math.sqrt(b.shadeY));
		}
	}

	/** modelos de Builder.hx (plantas en cruz, planos, columnas, cajas): se copia la geometria del original */
	function addModel( c : MeshCtx, m : ChunkBuf, b : Block, x : Int, y : Int, z : Int ) {
		var md = Models.of(b);
		var v = md.v;
		var n = Std.int(v.length / 24);
		// los modelos usan la luz de su propia celda (Builder: getLight(p) / LBASE)
		var lt = lightAt(x, y, z) / LBASE;
		for( q in 0...n ) {
			var sel = Std.int(v[q * 24 + 3]);
			var tile = !md.multi || sel == 0 ? b.tlr : (sel == 1 ? b.tu : b.td);
			if( tile < 0 || tile >= 0xFFF ) continue;
			var tx = tile & 63, ty = tile >> 6;
			var base = m.verts;
			for( k in 0...4 ) {
				var o = q * 24 + k * 6;
				var u = v[o + 3];
				var s = v[o + 5] * lt;
				m.vertex(x + v[o], y + v[o + 1], z + v[o + 2], tx / 64 + (1 - TE) / 128 + (u - Std.int(u)), ty / 64 + (1 - TE) / 128 + v[o + 4], s);
			}
			m.tri(base, base + 1, base + 2);
			m.tri(base + 2, base + 1, base + 3);
			c.faces++;
		}
	}

	/*
	 * Orden de los translucidos en la pasada "alpha": Heaps ordena por Pass.layer y luego por la distancia del objeto, pero
	 * todos los chunks estan en la misma posicion (sus vertices son absolutos; solo las copias de la vuelta al planeta se
	 * mueven), asi que la distancia no los ordenaba y el agua y el hielo de chunks distintos salian en un orden que cambiaba
	 * con la camara (cortes rectos en el borde de un chunk, hielo sumergido visible a ratos). Como en Render.hx del original:
	 * primero el agua de todos los chunks (sus caras contra el aire, su profundidad y sus caras contra otros bloques, ver
	 * emitMesh), luego las estrellas (Sky), la profundidad y el color del hielo; el resto de la pasada (capa 0) despues.
	 */
	static inline var LAYER_WATER = -6;
	static inline var LAYER_WATER_DEPTH = -5;
	static inline var LAYER_WATER_TOUCH = -4;
	public static inline var LAYER_SKY = -3;
	public static inline var LAYER_ALPHA_DEPTH = -2;
	public static inline var LAYER_ALPHA = -1;

	/**
	 * Pasada que solo escribe la profundidad o el stencil: el color queda como estaba con la mezcla Zero, One (0 * nuevo +
	 * 1 * lo que habia), con la mascara de color abierta. Antes era setColorMask(false, false, false, false), y en un PC con
	 * "Mesa Intel(R) HD Graphics 4600 (HSW GT2)" (Mesa 25.2, controlador crocus) la cascada salia de un negro puro, sin la
	 * niebla de lo lejano (nada de lo que pinta el mundo da ese negro), tambien a traves de las hojas, despues de un rato de
	 * juego. La pasada de profundidad con la mascara cerrada era lo unico que no usaba nada mas. En las demas tarjetas el
	 * resultado es el mismo.
	 */
	public static function keepColor( p : h3d.mat.Pass ) {
		p.blend(Zero, One);
	}

	function emitMesh( m : ChunkBuf, kind : Int, scroll = 0. ) {
		if( m.verts == 0 ) return;
		var ts = null;
		if( scroll != 0 ) {
			ts = new TileScroll();
			ts.speed = scroll;
		}
		// con normales (fillChunk): DirectX exige la entrada 'normal' del shader aunque no se use (OpenGL la descarta)
		if( MESH_SUM ) addMeshSum(m, kind);
		var poly = ChunkPrim.ofBuf(m);
		// sus buffers se crean y se suben ya, con el trozo (en la carga, dentro del tiempo de cada paso): si no, se hacian en el
		// primer dibujo, los de todo el planeta en la misma imagen (~280 buffers y 350-730 ms al aparecer el menu o el planeta)
		poly.alloc(h3d.Engine.getCurrent());
		if( kind == 4 || kind == 5 ) {
			emitInvisible(poly, kind == 5);
			return;
		}
		// con mipmaps como el original (DefShader, TransShader, WaterShader1); el hielo y el cristal sin ellos (AlphaShader1)
		var mat = h3d.mat.Material.create(kind == 3 || ts != null || Atlas.mipped == null ? atlas : Atlas.mipped);
		mat.shadows = false;
		mat.mainPass.enableLights = false;
		mat.mainPass.culling = None;
		mat.mainPass.addShader(new h3d.shader.VertexColor());
		if( (kind == 2 || kind == 6) && mat.texture == Atlas.mipped ) {
			// antes de sky.fog (mezcla el color con el del cielo)
			if( waterGrazing == null ) {
				waterGrazing = new WaterGrazing();
				waterGrazing.texture = Atlas.mipped;
				waterGrazing.flatLod = Atlas.MIP_LEVELS - 1;
			}
			mat.mainPass.addShader(waterGrazing);
		}
		mat.mainPass.addShader(sky.fog);
		if( ts != null ) mat.mainPass.addShader(ts);
		if( kind == 1 || kind == 7 ) {
			// bloques con alfa (hojas): se descartan los pixeles transparentes
			mat.textureShader.killAlpha = true;
			mat.textureShader.killAlphaThreshold = 0.5;
			// los cubos calados (BTTransp) sin la cara de atras, como el original (Render.hx: su material no cambia el culling por
			// defecto; solo BTModel2Side lo quita). Entre dos bloques de hojas cada uno tiene su cara, en el mismo plano: con las
			// dos dibujadas se pisaban a traves de los huecos (peines en los rincones, el suelo y las aristas, que se movian con la
			// camara); ahora de cada lado solo se ve la que mira hacia la camara. Por los huecos se ve lo que hay detras del bloque, no
			// su cara del fondo (como en el original). Los modelos, las plantas y los bloques parciales (tipo 1) siguen con las dos caras
			if( kind == 7 ) mat.mainPass.culling = Back;
		} else if( kind == 3 ) {
			// hielo, cristal, liquidos con alfa: mezcla con el alfa de la propia textura (el original usa AlphaShader)
			// orden del original (Render.hx: BTWater antes que BTAlpha): se dibujan despues del agua, asi el hielo sumergido queda detras de ella
			mat.blendMode = Alpha;
			mat.mainPass.depthWrite = false;
			mat.mainPass.setPassName("alpha");
			// el original dibuja BTAlpha con la cara trasera oculta (culling por defecto): sin esto se veian a traves del hielo
			// sus caras de atras y de abajo, oscuras (sombra de abajo y poca luz bajo el hielo), como manchas sobre el aire
			mat.mainPass.culling = Back;
			// solo la cara translucida mas cercana, como el original (pasada de profundidad y luego color con depth Equal)
			mat.mainPass.depthTest = LessEqual;
			mat.mainPass.layer = LAYER_ALPHA;
			// el mismo programa que las pasadas de los pixeles solidos y de profundidad (ver AlphaCut); umbral 0: no descarta nada
			mat.mainPass.addShader(new AlphaCut(0));
		} else if( kind == 2 || kind == 6 ) {
			// agua, translucida. Cambio del port: tres pasadas en vez de una que pintaba y escribia la profundidad. Asi, lo que se
			// veia a traves de varias caras de agua (un monton de agua sobre el mar, sus escalones, el agua contra el hielo o las
			// plantas sumergidas) dependia del orden de dibujo, que no esta ordenado (chunks en la misma posicion, caras en el orden
			// en que se construyen): donde la cara cercana salia antes tapaba las de detras (una capa, clara) y donde salia despues
			// se sumaban (mas oscura, o un cubo oscuro bajo el agua), con cortes rectos en el borde de los chunks y otro aspecto
			// segun hacia donde se mirara. Ahora:
			// - tipo 2, caras contra el aire (LAYER_WATER): todas, sin escribir la profundidad. Cada superficie que cruza la vista
			//   cuenta, en cualquier orden (capas casi del mismo color dan casi lo mismo): el agua gruesa vista de lado se ve mas llena;
			// - la profundidad de todas las caras (LAYER_WATER_DEPTH, waterDepth), como water0 del original;
			// - tipo 6, caras contra otro bloque (LAYER_WATER_TOUCH): solo donde son la cara de agua mas cercana (LessEqual, como
			//   water1 con depth Equal), asi las de un hielo o una planta sumergidos no se ven a traves de la superficie, y el agua
			//   detras de un cristal si. El original pintaba asi todas las caras, pero su agua era casi opaca
			mat.blendMode = Alpha;
			mat.color.a = 0.6;
			mat.mainPass.depthWrite = false;
			mat.mainPass.setPassName("alpha");
			if( kind == 6 ) mat.mainPass.depthTest = LessEqual;
			mat.mainPass.layer = kind == 2 ? LAYER_WATER : LAYER_WATER_TOUCH;
			if( wave != null ) mat.mainPass.addShader(wave);
			// despues de sky.fog, que escribe projectedPosition
			mat.mainPass.addShader(new WaterDepthBias());
			addChunkMesh(poly, waterDepth(mat.texture, ts));
		}
		if( kind == 3 ) {
			// pasada opaca de los pixeles solidos (marcos del cristal, bordes del hielo): escribe profundidad, asi las caras lejanas
			// no se pintan encima de las cercanas (la pasada translucida no puede ordenar triangulos)
			var cut = h3d.mat.Material.create(atlas);
			cut.shadows = false;
			cut.mainPass.enableLights = false;
			// cara trasera oculta como las otras pasadas de BTAlpha (y el original): si no, desde dentro de la nave se veia el marco
			// de la cara de fuera de una ventana, en el mismo plano que la cara de un neon pegado por fuera, y se pisaban segun el angulo
			cut.mainPass.culling = Back;
			cut.mainPass.addShader(new h3d.shader.VertexColor());
			cut.mainPass.addShader(sky.fog);
			if( ts != null ) cut.mainPass.addShader(ts);
			cut.mainPass.addShader(new AlphaCut(0.9));
			addChunkMesh(poly, cut);
			// profundidad de la cara translucida mas cercana (AlphaShader0 del original), antes del color: el mismo programa que el
			// color (AlphaCut), para que la profundidad coincida. El hielo tiene alfa >= 0.28 en toda su textura; el cristal
			// es casi todo < 0.25 y no la escribe, asi lo que hay detras de un cristal se sigue viendo
			var depth = h3d.mat.Material.create(atlas);
			depth.shadows = false;
			depth.mainPass.enableLights = false;
			depth.mainPass.culling = Back;
			depth.mainPass.addShader(new h3d.shader.VertexColor());
			depth.mainPass.addShader(sky.fog);
			if( ts != null ) depth.mainPass.addShader(ts);
			depth.mainPass.addShader(new AlphaCut(0.25));
			depth.mainPass.setPassName("alpha");
			keepColor(depth.mainPass);
			depth.mainPass.layer = LAYER_ALPHA_DEPTH;
			addChunkMesh(poly, depth);
		}
		addChunkMesh(poly, mat);
	}

	/**
	 * Profundidad de la cara de agua mas cercana (water0 del original): la de las caras contra otros bloques solo se pinta donde
	 * coincide, y las estrellas, el hielo y las cascadas, que van despues, quedan detras del agua. Los mismos shaders que las
	 * pasadas de color (olas, curvatura, sesgo), en el mismo orden: el mismo programa da la misma profundidad (ver AlphaCut). El
	 * color queda como estaba (keepColor).
	 */
	function waterDepth( tex : h3d.mat.Texture, ts : TileScroll ) : h3d.mat.Material {
		var depth = h3d.mat.Material.create(tex);
		depth.shadows = false;
		var p = depth.mainPass;
		p.enableLights = false;
		p.culling = None;
		p.addShader(new h3d.shader.VertexColor());
		if( tex == Atlas.mipped ) p.addShader(waterGrazing);
		p.addShader(sky.fog);
		if( ts != null ) p.addShader(ts);
		p.setPassName("alpha");
		keepColor(p);
		p.layer = LAYER_WATER_DEPTH;
		if( wave != null ) p.addShader(wave);
		p.addShader(new WaterDepthBias());
		return depth;
	}

	function addChunkMesh( poly : ChunkPrim, mat : h3d.mat.Material ) {
		var m = new ChunkMesh(poly, mat, root);
		var i = freeMeshes.pop();
		if( i == null ) {
			i = meshes.length;
			meshes.push(m);
			meshCx.push(curCx);
			meshCy.push(curCy);
		} else {
			meshes[i] = m;
			meshCx[i] = curCx;
			meshCy[i] = curCy;
		}
		if( curList != null ) curList.push(i);
	}

	/** material de una de las pasadas del Kube invisible (ver INV_*): con la curvatura de FogShader y su propio stencil */
	function invisMaterial( tex : h3d.mat.Texture, layer : Int ) : h3d.mat.Material {
		var mat = h3d.mat.Material.create(tex);
		mat.shadows = false;
		var p = mat.mainPass;
		p.enableLights = false;
		p.setPassName("alpha");
		p.layer = layer;
		p.depthTest = LessEqual;
		p.addShader(sky.fog);
		p.stencil = new h3d.mat.Stencil();
		return mat;
	}

	/**
	 * Mallas del Kube invisible (anadido del port, ver INV_*): las caras que pintan el cielo y despues, donde un cristal que lo
	 * revela queda delante, su aspecto bajo la luz negra; o (mark) las caras de esos cristales, que solo marcan el stencil.
	 */
	function emitInvisible( poly : ChunkPrim, mark : Bool ) {
		if( mark ) {
			var mk = invisMaterial(atlas, LAYER_INVIS_MARK);
			// como sus pasadas normales de BTAlpha: solo la cara de delante
			mk.mainPass.culling = Back;
			mk.mainPass.depthWrite = false;
			keepColor(mk.mainPass);
			mk.mainPass.stencil.setFunc(Always, STENCIL_REVEAL, 0xFF, STENCIL_REVEAL);
			mk.mainPass.stencil.setOp(Keep, Keep, Replace);
			addChunkMesh(poly, mk);
			return;
		}
		var tex = Atlas.mipped == null ? atlas : Atlas.mipped;
		// el cielo: opaco (la casilla del Kube invisible tiene alfa 0.25 en el atlas, BFAlpha, pero aqui no cuenta), escribe la
		// profundidad (tapa lo de detras) y STENCIL_INVIS
		var sk = invisMaterial(tex, LAYER_INVIS);
		sk.mainPass.culling = None;
		sk.mainPass.depthWrite = true;
		sk.mainPass.addShader(sky.invisSky);
		sk.mainPass.stencil.setFunc(Always, STENCIL_INVIS, 0xFF, STENCIL_INVIS);
		sk.mainPass.stencil.setOp(Keep, Keep, Replace);
		addChunkMesh(poly, sk);
		// visto a traves del cristal tintado o de la glace noire: solo donde estan los dos bits
		var rv = invisMaterial(tex, LAYER_INVIS_REVEAL);
		rv.mainPass.culling = None;
		rv.mainPass.depthWrite = false;
		sky.invisReveal.tex = tex;
		rv.mainPass.addShader(sky.invisReveal);
		rv.mainPass.stencil.setFunc(Equal, STENCIL_INVIS | STENCIL_REVEAL, STENCIL_INVIS | STENCIL_REVEAL, 0);
		rv.mainPass.stencil.setOp(Keep, Keep, Keep);
		addChunkMesh(poly, rv);
	}

	/**
	 * Anadido del port: los trozos fuera del campo de la camara no se dibujan (culled). Heaps no lo hace en la pasada principal:
	 * cada imagen mandaba a la tarjeta TODAS las mallas del planeta, tambien las de detras (tamano 3: 1286 mallas, y a ras de
	 * suelo solo se ven entre 350 y 550). Cada trozo se prueba con una esfera que contiene su caja ya bajada por la curvatura
	 * del planeta (Sky.FogShader: cada vertice baja distancia^2 * curve), contra los 4 planos de los lados de la camara: lo que
	 * se ve no cambia. La caja pasa antes a coordenadas del mundo con la posicion de la raiz: la de la nave se mueve y gira
	 * (Ship.placeRoot), la del planeta no
	 */
	function cullChunks( ctx : h3d.scene.RenderContext ) {
		var fr = ctx.camera.frustum;
		var ex = ctx.camera.pos.x, ey = ctx.camera.pos.y, k = sky.fog.curve;
		var t = root.getAbsPos();
		for( i in 0...meshes.length ) {
			var m = meshes[i];
			if( m != null ) m.culled = !chunkInView(m, fr, t, ex, ey, k);
			var e = i < meshExtra.length ? meshExtra[i] : null;
			if( e != null ) for( c in e ) if( c != null ) c.culled = !chunkInView(c, fr, t, ex, ey, k);
		}
	}

	var cullPt = new h3d.col.Point();

	function chunkInView( m : ChunkMesh, fr : h3d.col.Frustum, t : h3d.Matrix, ex : Float, ey : Float, k : Float ) : Bool @:privateAccess {
		var b = m.primitive.getBounds();
		if( b == null || b.isEmpty() ) return true;
		// centro de la caja en la raiz, y despues en el mundo; las mitades del giro de la caja salen de |t| (sin giro: las mismas)
		var lx = (b.xMin + b.xMax) * 0.5 + m.x, ly = (b.yMin + b.yMax) * 0.5 + m.y, lz = (b.zMin + b.zMax) * 0.5 + m.z;
		var ax = (b.xMax - b.xMin) * 0.5, ay = (b.yMax - b.yMin) * 0.5, az = (b.zMax - b.zMin) * 0.5;
		var cx = lx * t._11 + ly * t._21 + lz * t._31 + t._41;
		var cy = lx * t._12 + ly * t._22 + lz * t._32 + t._42;
		var cz = lx * t._13 + ly * t._23 + lz * t._33 + t._43;
		var hx = ax * Math.abs(t._11) + ay * Math.abs(t._21) + az * Math.abs(t._31);
		var hy = ax * Math.abs(t._12) + ay * Math.abs(t._22) + az * Math.abs(t._32);
		var bz = ax * Math.abs(t._13) + ay * Math.abs(t._23) + az * Math.abs(t._33);
		var r = Math.sqrt(hx * hx + hy * hy);
		var dx = cx - ex, dy = cy - ey;
		var d = Math.sqrt(dx * dx + dy * dy);
		// la distancia que ordena la pasada opaca de cerca a lejos (GameRenderer)
		m.key = d;
		var dn = d > r ? d - r : 0., df = d + r;
		// lo mas bajo y lo mas alto del trozo una vez curvado (las olas del agua: 1 de margen)
		var z0 = cz - bz - df * df * k - 1, z1 = cz + bz - dn * dn * k + 1;
		var hz = (z1 - z0) * 0.5;
		var rad = Math.sqrt(r * r + hz * hz) + 1;
		var p = cullPt;
		p.x = cx;
		p.y = cy;
		p.z = (z0 + z1) * 0.5;
		return fr.pleft.distance(p) >= -rad && fr.pright.distance(p) >= -rad && fr.ptop.distance(p) >= -rad && fr.pbottom.distance(p) >= -rad;
	}

	/**
	 * El planeta da la vuelta como en el original (AbstractGame.real/realDist): cada chunk se dibuja en la copia
	 * mas cercana a la camara, asi no hay borde del mundo y el horizonte sigue siendo terreno.
	 */
	public function updateWrap( x : Float, y : Float ) {
		viewX = x;
		viewY = y;
		if( !wraps || (x == wrapX && y == wrapY) ) return;
		wrapX = x;
		wrapY = y;
		var s = size;
		var r = VIEW_RADIUS + CSIZE;
		var r2 = r * r;
		// con el mundo mas pequeno que el alcance de la niebla hacen falta copias vecinas
		var extra = s * 0.5 < VIEW_RADIUS;
		if( extra && meshExtra.length < meshes.length )
			while( meshExtra.length < meshes.length ) meshExtra.push(null);
		for( i in 0...meshes.length ) {
			var m = meshes[i];
			if( m == null ) continue;
			var bx = Math.round((x - meshCx[i]) / s), by = Math.round((y - meshCy[i]) / s);
			m.x = s * bx;
			m.y = s * by;
			if( !extra ) continue;
			var ex = meshExtra[i];
			var k = 0;
			for( oy in -1...2 )
				for( ox in -1...2 ) {
					if( ox == 0 && oy == 0 ) continue;
					var dx = meshCx[i] + s * (bx + ox) - x, dy = meshCy[i] + s * (by + oy) - y;
					var show = dx * dx + dy * dy < r2;
					var c = ex != null ? ex[k] : null;
					if( show && c == null ) {
						if( ex == null ) ex = meshExtra[i] = [for( _ in 0...8 ) null];
						c = ex[k] = new ChunkMesh(m.primitive, m.material, root);
					}
					if( c != null ) {
						c.visible = show;
						c.x = s * (bx + ox);
						c.y = s * (by + oy);
					}
					k++;
				}
		}
	}

	/** BFScroll de cada bloque (0 = textura quieta), por Block.index */
	static var scrolls : Array<Float>;

	static function scrollOf( b : Block ) : Float {
		if( scrolls == null )
			scrolls = [for( x in Block.all ) {
				var s = 0.;
				if( x != null ) for( f in x.flags ) switch( f ) { case BFScroll(v): s = v; default: }
				s;
			}];
		return scrolls[b.index];
	}

	#if hl
	/** la carga de las mallas en otros hilos (startMeshJobs); null fuera de ella */
	var meshJobs : MeshJobs;
	static var meshThreads = -1;

	/**
	 * hilos que hacen las mallas en la carga, ademas de este: uno menos que los nucleos (NUMBER_OF_PROCESSORS; si no se sabe, 3),
	 * hasta 6 (todos se disputan el recolector de memoria de HashLink). --meshthreads=N para medir; 0 con --nothread, como antes
	 */
	static function meshThreadCount() : Int {
		if( meshThreads < 0 ) {
			var n : Null<Int> = null;
			for( a in Sys.args() ) if( StringTools.startsWith(a, "--meshthreads=") ) n = Std.parseInt(a.substr(14));
			if( n == null ) {
				var cores = Std.parseInt(Sys.getEnv("NUMBER_OF_PROCESSORS"));
				n = cores == null ? 3 : cores - 1;
				if( n > 6 ) n = 6;
			}
			meshThreads = !GEN_THREAD || n < 0 ? 0 : n;
		}
		return meshThreads;
	}

	/**
	 * Cambio del port: las mallas de la carga en otros hilos (en un planeta gigante, unos 5 s de calculo en el principal). Cada uno
	 * hace el siguiente trozo sin hacer (MeshJobs.claim) con su MeshCtx; step los sube en orden, como antes. Mientras, nada cambia
	 * el mundo (la luz ya esta hecha y la nave se carga despues)
	 */
	function startMeshJobs( total : Int ) {
		warmMeshCaches();
		var j = meshJobs = new MeshJobs(total);
		var n = size >> 4;
		for( t in 0...meshThreadCount() )
			sys.thread.Thread.create(function() {
				var c = new MeshCtx();
				try {
					var i = j.claim();
					while( i >= 0 ) {
						j.results[i] = fillChunk(c, i % n, Std.int(i / n));
						i = j.claim();
					}
				} catch( e : Dynamic ) j.error = e;
			});
	}

	/**
	 * lo que el mallado llena la primera vez que lo necesita (las sombras de cada bloque, los bloques que se desplazan, los modelos
	 * y las escaleras): antes de los hilos, que solo leen
	 */
	function warmMeshCaches() {
		for( id in 0...gen.blocks.length ) {
			shadeIndex(id);
			var b = gen.blocks[id];
			if( b == null ) continue;
			scrollOf(b);
			switch( b.type ) {
			case BTModel, BTModel2Side, BTSprite: Models.of(b);
			case BTReduced if( b.stair >= 0 ): Stair.faces(b.stair);
			default:
			}
			if( b.inBox != null ) Models.of(b.inBox);
		}
	}
	#end

	/** rehace las mallas de un trozo, en este hilo */
	function buildChunk( cx : Int, cy : Int ) {
		emitChunk(cx, cy, fillChunk(meshCtx, cx, cy));
	}

	/**
	 * sube las mallas de un trozo ya hechas (fillChunk) y quita las que tuviera (edicion). Cambio del port: buildChunk era las dos
	 * cosas; separadas, en la carga los trozos se hacen en otros hilos (startMeshJobs) y aqui se suben en el mismo orden
	 */
	function emitChunk( cx : Int, cy : Int, r : ChunkMeshes ) {
		// si el trozo ya existia (edicion), se quitan sus mallas antiguas
		var cid = cx + cy * (size >> 4);
		var old = chunkMeshes[cid];
		if( old != null )
			for( i in old ) {
				var om = meshes[i];
				if( om == null ) continue;
				var ex = i < meshExtra.length ? meshExtra[i] : null;
				if( ex != null ) {
					for( c in ex ) if( c != null ) c.remove();
					meshExtra[i] = null;
				}
				om.remove();
				om.primitive.dispose();
				meshes[i] = null;
				freeMeshes.push(i);
			}
		curList = [];
		chunkMeshes[cid] = curList;
		wrapX = -1e9;
		curCx = cx * CSIZE + CSIZE * 0.5;
		curCy = cy * CSIZE + CSIZE * 0.5;
		faces += r.faces;

		var te = haxe.Timer.stamp();
		emitMesh(r.solid, 0);
		emitMesh(r.alpha, 1);
		emitMesh(r.transp, 7);
		emitMesh(r.water, 2);
		emitMesh(r.waterTouch, 6);
		emitMesh(r.blend, 3);
		for( s in r.scrolls ) emitMesh(s.buf, s.kind, s.speed);
		emitMesh(r.invis, 4);
		emitMesh(r.mark, 5);
		load.meshEmit += haxe.Timer.stamp() - te;
	}

	/**
	 * las mallas de un trozo, sin subirlas (emitChunk). Solo lee el mundo y escribe en c y en lo que devuelve: en la carga se hace
	 * en otros hilos, cada uno con su c (startMeshJobs)
	 */
	function fillChunk( c : MeshCtx, cx : Int, cy : Int ) : ChunkMeshes {
		var r = new ChunkMeshes();
		var solidBuf = r.solid, alphaBuf = r.alpha, transpBuf = r.transp, waterBuf = r.water, waterTouchBuf = r.waterTouch, blendBuf = r.blend;
		var invisBuf = r.invis, markBuf = r.mark;
		var scrollBufs = r.scrolls;
		function scrollBuf( kind : Int, speed : Float ) : ChunkBuf {
			for( s in scrollBufs ) if( s.kind == kind && s.speed == speed ) return s.buf;
			var buf = new ChunkBuf();
			scrollBufs.push({ kind : kind, speed : speed, buf : buf });
			return buf;
		}
		c.faces = 0;

		for( y in cy * CSIZE...(cy + 1) * CSIZE )
			for( x in cx * CSIZE...(cx + 1) * CSIZE )
				// la capa 0 (roca madre, BBedrock: power -1, no se rompe) tambien se dibuja, como en Builder.hx del original: si
				// no, al excavar hasta el fondo se veia el vacio a traves. Su cara de abajo nunca sale: voxel() da roca madre bajo z = 0
				for( z in 0...HEIGHT ) {
					var id = voxel(x, y, z);
					if( id == 0 ) continue;
					var b = gen.blocks[id];
					if( b == null ) continue;
					var si = shadeIndex(id);
					var su = shadeTab[si], sd = shadeTab[si + 1], sx = shadeTab[si + 2], sy = shadeTab[si + 3];
					var fx = x, fy = y, fz = z;
					var neg = b.hasFlag(BFNoShade);
					var role = invisRole[id];
					switch( b.type ) {
					case BTWater:
						// Builder.hx del original: cada cara contra un vecino que no es lleno ni agua (isTransparentNot(p, BTWater))
						addLiquid(c, waterBuf, b, 1, x, y, z, waterOpen, su, sd, sx, sy, neg, waterTouchBuf);
					case BTAlpha if( liquidFam(id) == 2 ):
						// cascada: cada paso de Fall..Fall4 un poco mas bajo, superficie inclinada
						addLiquid(c, blendBuf, b, 2, x, y, z, openCascade, su, sd, sx, sy, neg);
					case BTFull, BTAlpha, BTTransp:
						var m = b.type == BTFull ? solidBuf : (b.type == BTAlpha ? blendBuf : transpBuf);
						var sp = scrollOf(b);
						if( sp != 0 ) m = scrollBuf(b.type == BTFull ? 0 : (b.type == BTAlpha ? 3 : 7), sp);
						// el Kube invisible pinta el cielo (emitInvisible), con caras tambien contra el cristal y el agua (open: todo lo que no es
						// un bloque lleno ni otro Kube invisible)
						if( role == INV_KUBE ) m = invisBuf;
						var al = b.type == BTAlpha && role != INV_KUBE;
						var oU = al ? openAlphaNear(x, y, z + 1) : open(x, y, z + 1);
						var oD = al ? openAlphaNear(x, y, z - 1) : open(x, y, z - 1);
						var oW = al ? openAlphaNear(x - 1, y, z) : open(x - 1, y, z);
						var oE = al ? openAlphaNear(x + 1, y, z) : open(x + 1, y, z);
						var oS = al ? openAlphaNear(x, y - 1, z) : open(x, y - 1, z);
						var oN = al ? openAlphaNear(x, y + 1, z) : open(x, y + 1, z);
						// anadido del port: la planta de un cubo de cristal (BFInBox), con su modelo y su textura. Tambien sin caras de
						// cristal: rodeado de otros cubos de cristal se ve a traves de ellos
						if( b.inBox != null ) addModel(c, alphaBuf, b.inBox, fx, fy, fz);
						if( !(oU || oD || oW || oE || oS || oN) ) continue;
						// la vitre teintee y la glace noire tambien marcan donde dejan ver los Kubes invisibles (emitInvisible)
						var reps = role == INV_REVEAL ? 2 : 1;
						for( r in 0...reps ) {
							if( r == 1 ) m = markBuf;
							if( oU ) addQuadL(c, m, qp(c, fx, fy, fz + 1, fx + 1, fy, fz + 1, fx + 1, fy + 1, fz + 1, fx, fy + 1, fz + 1), b.tu, su, neg, 0, 0, 1, x, y, z);
							if( oD ) addQuadL(c, m, qp(c, fx, fy + 1, fz, fx + 1, fy + 1, fz, fx + 1, fy, fz, fx, fy, fz), b.td, sd, neg, 0, 0, -1, x, y, z);
							if( oW ) addQuadL(c, m, qp(c, fx, fy + 1, fz, fx, fy, fz, fx, fy, fz + 1, fx, fy + 1, fz + 1), b.tlr, sx, neg, -1, 0, 0, x, y, z);
							if( oE ) addQuadL(c, m, qp(c, fx + 1, fy, fz, fx + 1, fy + 1, fz, fx + 1, fy + 1, fz + 1, fx + 1, fy, fz + 1), b.tlr, sx, neg, 1, 0, 0, x, y, z);
							if( oS ) addQuadL(c, m, qp(c, fx, fy, fz, fx + 1, fy, fz, fx + 1, fy, fz + 1, fx, fy, fz + 1), b.tlr, sy, neg, 0, -1, 0, x, y, z);
							if( oN ) addQuadL(c, m, qp(c, fx + 1, fy + 1, fz, fx, fy + 1, fz, fx, fy + 1, fz + 1, fx + 1, fy + 1, fz + 1), b.tlr, sy, neg, 0, 1, 0, x, y, z);
						}
					case BTModel, BTModel2Side, BTSprite:
						addModel(c, alphaBuf, b, fx, fy, fz);
					case BTReduced:
						if( b.stair >= 0 )
							addStair(c, alphaBuf, b, x, y, z, su, sd, sx, sy, neg);
						else if( b.size != null ) {
							// igual que el original: las caras de un bloque parcial se ven si no tapan todo el lado o si el vecino es transparente.
							// Luz por esquina como la cara entera (addCustomQuad); si la celda de al lado no tiene luz, la mas alta alrededor.
							// cambio del port: pegado a un bloque que da luz (un neon...), una sola luz por cara, la de la celda de al lado,
							// como antes: por esquina contaban la pared y el techo junto a la lampara (sin luz) y salia mucho mas oscuro
							var lamp = besideLamp(x, y, z);
							var s = b.size;
							var x1 = fx + s.x1, y1 = fy + s.y1, z1 = fz + s.z1, x2 = fx + s.x2, y2 = fy + s.y2, z2 = fz + s.z2;
							c.redB = [x1, y1, x2, y2, z2];
							if( s.z2 < 1 || open(x, y, z + 1) ) { c.redFace = 0; addQuadL(c, alphaBuf, qp(c, x1, y1, z2, x2, y1, z2, x2, y2, z2, x1, y2, z2), b.tu, su, neg, 0, 0, 1, x, y, z, lamp, qp2(c, fx, fy, fz + 1, fx + 1, fy, fz + 1, fx + 1, fy + 1, fz + 1, fx, fy + 1, fz + 1)); }
							if( s.z1 > 0 || open(x, y, z - 1) ) { c.redFace = 1; addQuadL(c, alphaBuf, qp(c, x1, y2, z1, x2, y2, z1, x2, y1, z1, x1, y1, z1), b.td, sd, neg, 0, 0, -1, x, y, z, lamp, qp2(c, fx, fy + 1, fz, fx + 1, fy + 1, fz, fx + 1, fy, fz, fx, fy, fz)); }
							if( s.x1 > 0 || open(x - 1, y, z) ) { c.redFace = 2; addQuadL(c, alphaBuf, qp(c, x1, y2, z1, x1, y1, z1, x1, y1, z2, x1, y2, z2), b.tlr, sx, neg, -1, 0, 0, x, y, z, lamp, qp2(c, fx, fy + 1, fz, fx, fy, fz, fx, fy, fz + 1, fx, fy + 1, fz + 1)); }
							if( s.x2 < 1 || open(x + 1, y, z) ) { c.redFace = 3; addQuadL(c, alphaBuf, qp(c, x2, y1, z1, x2, y2, z1, x2, y2, z2, x2, y1, z2), b.tlr, sx, neg, 1, 0, 0, x, y, z, lamp, qp2(c, fx + 1, fy, fz, fx + 1, fy + 1, fz, fx + 1, fy + 1, fz + 1, fx + 1, fy, fz + 1)); }
							if( s.y1 > 0 || open(x, y - 1, z) ) { c.redFace = 4; addQuadL(c, alphaBuf, qp(c, x1, y1, z1, x2, y1, z1, x2, y1, z2, x1, y1, z2), b.tlr, sy, neg, 0, -1, 0, x, y, z, lamp, qp2(c, fx, fy, fz, fx + 1, fy, fz, fx + 1, fy, fz + 1, fx, fy, fz + 1)); }
							if( s.y2 < 1 || open(x, y + 1, z) ) { c.redFace = 5; addQuadL(c, alphaBuf, qp(c, x2, y2, z1, x1, y2, z1, x1, y2, z2, x2, y2, z2), b.tlr, sy, neg, 0, 1, 0, x, y, z, lamp, qp2(c, fx + 1, fy + 1, fz, fx, fy + 1, fz, fx, fy + 1, fz + 1, fx + 1, fy + 1, fz + 1)); }
						}
					case BTExtended:
						// caras con texturas distintas empaquetadas de a 12 bits (BFTextures)
						if( open(x, y, z + 1) ) addQuadL(c, alphaBuf, qp(c, fx, fy, fz + 1, fx + 1, fy, fz + 1, fx + 1, fy + 1, fz + 1, fx, fy + 1, fz + 1), b.tu & 0xFFF, su, neg, 0, 0, 1, x, y, z);
						if( open(x, y, z - 1) ) addQuadL(c, alphaBuf, qp(c, fx, fy + 1, fz, fx + 1, fy + 1, fz, fx + 1, fy, fz, fx, fy, fz), b.td & 0xFFF, sd, neg, 0, 0, -1, x, y, z);
						if( open(x - 1, y, z) ) addQuadL(c, alphaBuf, qp(c, fx, fy + 1, fz, fx, fy, fz, fx, fy, fz + 1, fx, fy + 1, fz + 1), b.tlr & 0xFFF, sx, neg, -1, 0, 0, x, y, z);
						if( open(x + 1, y, z) ) addQuadL(c, alphaBuf, qp(c, fx + 1, fy, fz, fx + 1, fy + 1, fz, fx + 1, fy + 1, fz + 1, fx + 1, fy, fz + 1), b.tlr >> 12, sx, neg, 1, 0, 0, x, y, z);
						if( open(x, y - 1, z) ) addQuadL(c, alphaBuf, qp(c, fx, fy, fz, fx + 1, fy, fz, fx + 1, fy, fz + 1, fx, fy, fz + 1), b.tu >> 12, sy, neg, 0, -1, 0, x, y, z);
						if( open(x, y + 1, z) ) addQuadL(c, alphaBuf, qp(c, fx + 1, fy + 1, fz, fx, fy + 1, fz, fx, fy + 1, fz + 1, fx + 1, fy + 1, fz + 1), b.td >> 12, sy, neg, 0, 1, 0, x, y, z);
					default:
					}
				}

		// las normales de longitud 1 (antes en emitMesh): tambien en este hilo
		for( m in [solidBuf, alphaBuf, transpBuf, waterBuf, waterTouchBuf, blendBuf, invisBuf, markBuf] ) m.finish();
		for( s in scrollBufs ) s.buf.finish();
		r.faces = c.faces;
		return r;
	}
}
