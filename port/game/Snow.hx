/**
 * Copos de la imagen (Snow): cuatro vertices por copo (posicion, normal y color con alfa), en un FloatBuffer y un buffer de la
 * tarjeta que se quedan de una imagen a otra (como PartsPrim), con los indices de cuadros compartidos de Heaps.
 */
private class SnowPrim extends h3d.prim.Primitive {
	public static inline var STRIDE = 10;
	static var format : hxd.BufferFormat;
	public var data = new hxd.FloatBuffer();
	/** copos de esta imagen */
	public var quads = 0;
	public var dirty = false;
	public var bounds = new h3d.col.Bounds();
	var maxQuads : Int;

	public function new( maxQuads : Int ) {
		this.maxQuads = maxQuads;
		data.grow(maxQuads * 4 * STRIDE);
	}

	override function alloc( engine : h3d.Engine ) {
		dispose();
		// DirectX exige la entrada 'normal' del shader aunque no se use (OpenGL la descarta)
		if( format == null ) format = hxd.BufferFormat.POS3D.append("normal", DVec3).append("color", DVec4);
		buffer = new h3d.Buffer(maxQuads * 4, format, [Dynamic]);
		dirty = true;
	}

	override function render( engine : h3d.Engine ) {
		if( quads == 0 ) return;
		if( buffer == null || buffer.isDisposed() ) alloc(engine);
		if( dirty ) {
			buffer.uploadFloats(data, 0, quads * 4);
			dirty = false;
		}
		engine.renderQuadBuffer(buffer, 0, quads * 2);
	}

	override function triCount() return quads * 2;

	override function vertexCount() return quads * 4;

	override function getBounds() return bounds;
}

/**
	Nieve que cae en el mundo (anadido de este port: el juego original no la tiene).

	Cada copo tiene una posicion fija en el mundo: cae despacio y se mece, pero no se mueve cuando
	el jugador camina, vuela o gira. El campo de copos es una red periodica alrededor de la camara
	(un copo que sale por un lado reaparece por el otro lado, lejos y atenuado), asi hay siempre nieve
	sin un numero enorme de particulas.

	Cambio del port: cada copo es un cuadrado de la escena 3D, de cara a la camara, que se dibuja despues
	de lo opaco y sin escribir la profundidad. Lo tapa lo que tiene delante como a cualquier cosa de la
	escena (la prueba de profundidad, pixel a pixel): bloques de cualquier forma, jugadores, la nave; se ve
	a traves del cristal y de los huecos de las hojas. Antes era un cuadrado 2D encima de todo, oculto si
	uno de 7 puntos de la linea de la camara al copo, a saltos de un 14 % de la distancia, caia en algo
	macizo: un bloque mas fino que el salto no lo tapaba y se veia nevar a traves del tronco y las hojas
	de un sapin. Baja con la curvatura del planeta como el terreno (Sky.FogShader): de lejos salia
	demasiado alto.
**/
class Snow {

	static inline var N = 1100;
	/** tamano de la red de copos alrededor de la camara (en x e y, el lado que cabe un numero entero de veces en el planeta mas cercano a LX: gridSize) */
	static inline var LX = 44.;
	static inline var LZ = 26.;
	/** distancia de atenuacion en el borde de la red */
	static inline var FADE = 6.;

	var mesh : h3d.scene.Mesh;
	var prim : SnowPrim;
	var bx = new Array<Float>();
	var by = new Array<Float>();
	var bz = new Array<Float>();
	var vs = new Array<Float>();
	var sp = new Array<Float>();
	var sf = new Array<Float>();
	var sz = new Array<Float>();
	var t = 0.;
	/** Dev (snowtime): t fijo, los copos quietos; null = avanza con dt */
	public var devTime : Null<Float>;
	var pt = new h3d.Vector();
	/**
	 * nieve solo sobre una zona (anadido del port: la de una anomalia con efecto snow, Structures): la red de copos se centra en
	 * x, y, z en vez de en la camara, y solo se ven los copos a menos de r bloques de x, y (atenuados en el borde). null = la red
	 * sigue a la camara (el planeta de nieve)
	 */
	public var area : { x : Float, y : Float, z : Float, r : Float };
	/** atenuacion en el borde de area */
	static inline var AREA_FADE = 3.;
	/** altura del bloque macizo mas alto de cada columna (no nieva bajo techo ni en cuevas); se recalcula cada medio segundo */
	var roof = new Map<Int, Int>();
	var roofAge = 0.;

	/** lo pone GalaxyApp en cada imagen; con true, update coloca los copos en la escena del mundo que nieva */
	public var visible(default, set) = false;

	/**
	 * Lado de la red en x e y: el planeta da la vuelta (GameView.clampPos: al cruzar su borde la camara salta de un lado al
	 * otro), asi que la red tiene que repetirse un numero entero de veces en su tamano. Cambio del port: con 44 en un planeta
	 * de 128, 256 o 384 bloques, al cruzar el borde todos los copos se corrian 4 bloques (128 = 2 x 44 + 40) y se veia nevar
	 * de otra manera de golpe. Ahora 42.67 (128 / 3) en todos ellos y 48 en una cometa (96 / 2)
	 */
	static inline function gridSize( size : Int ) : Float {
		return size / Math.max(1, Math.round(size / LX));
	}

	public function new() {
		for( i in 0...N ) {
			// en x e y, la parte de la red (0..1, por gridSize); en z, bloques
			bx.push(Math.random());
			by.push(Math.random());
			bz.push(Math.random() * LZ);
			// caida de 1.6 a 3.4 bloques por segundo; copos mas grandes caen un poco mas rapido
			var s = 0.05 + Math.random() * Math.random() * 0.12;
			sz.push(s);
			vs.push(1.6 + (s - 0.05) / 0.12 * 1.0 + Math.random() * 0.8);
			sp.push(Math.random() * 6.28);
			sf.push(0.5 + Math.random() * 0.9);
		}
	}

	function set_visible( v : Bool ) {
		if( !v && mesh != null ) mesh.visible = false;
		return visible = v;
	}

	/** blancos con su alfa, despues de lo opaco (pasada alpha, capa 0: tras el agua, el cielo y el hielo, World.LAYER_*) */
	function makeMesh() {
		prim = new SnowPrim(N);
		var mat = h3d.mat.Material.create();
		mat.shadows = false;
		mat.mainPass.enableLights = false;
		mat.mainPass.culling = None;
		mat.mainPass.addShader(new h3d.shader.VertexColorAlpha());
		mat.blendMode = Alpha;
		mat.mainPass.depthWrite = false;
		mat.mainPass.setPassName("alpha");
		mesh = new h3d.scene.Mesh(prim, mat);
	}

	/** posicion periodica: el valor mas cercano a c que es congruente con u modulo l */
	static inline function wrap( u : Float, c : Float, l : Float ) : Float {
		var d = (u - c) % l;
		if( d < -l * 0.5 ) d += l;
		else if( d > l * 0.5 ) d -= l;
		return c + d;
	}

	/**
	 * Donde no hay copos: dentro de lo macizo (collidePoint) y del agua, que no choca. Por el agua, en la burbuja de una braise
	 * solidificada bajo el mar nevaba.
	 */
	static function stops( world : World, x : Float, y : Float, z : Float ) : Bool {
		if( world.collidePoint(x, y, z) ) return true;
		if( z < 0 || z >= World.HEIGHT ) return false;
		var b = world.block(Math.floor(x), Math.floor(y), Std.int(z));
		return b != null && b.hasProp(PLiquid);
	}

	/**
		cam: camara 3D ya colocada; world: el mundo en el que nieva (su escena, su curvatura y sus techos).
		visW/visH: tamano de la ventana en coordenadas de la escena 2D (el de los copos en pantalla va en esas unidades).
	**/
	public function update( dt : Float, cam : h3d.Camera, world : World, visW : Float, visH : Float ) {
		if( !visible ) return;
		if( mesh == null ) makeMesh();
		if( mesh.parent != world.root ) world.root.addChild(mesh);
		mesh.visible = true;
		t = devTime != null ? devTime : t + dt;
		roofAge += dt;
		if( roofAge > 0.5 ) {
			roofAge = 0;
			roof = new Map();
		}
		cam.update();
		var cx = cam.pos.x, cy = cam.pos.y, cz = cam.pos.z;
		var fx = cam.target.x - cx, fy = cam.target.y - cy, fz = cam.target.z - cz;
		var fl = Math.sqrt(fx * fx + fy * fy + fz * fz);
		prim.quads = 0;
		if( fl < 1e-6 ) return;
		fx /= fl;
		fy /= fl;
		fz /= fl;
		// ejes de la pantalla en el mundo (como Parts): el cuadrado del copo queda de cara a la camara
		var rx = fy, ry = -fx, rl = Math.sqrt(rx * rx + ry * ry);
		if( rl < 1e-6 ) {
			rx = 1;
			ry = 0;
		} else {
			rx /= rl;
			ry /= rl;
		}
		var ux = ry * fz, uy = -rx * fz, uz = rx * fy - ry * fx;
		var focal = (visH * 0.5) / Math.tan(cam.fovY * Math.PI / 360);
		// la de Sky.FogShader: todo lo del mundo baja con el cuadrado de su distancia horizontal a la camara
		var curve = world.sky.fog.curve;
		var d = prim.data, o = 0, n = 0;
		var bounds = prim.bounds;
		bounds.empty();

		// centro de la red: la camara o la zona (area)
		var ax = area != null ? area.x : cx, ay = area != null ? area.y : cy, az = area != null ? area.z : cz;
		var lx = gridSize(world.size);
		for( i in 0...N ) {
			// posicion sin envolver (caida y balanceo) y despues envuelta alrededor del centro
			var ux0 = bx[i] * lx + Math.sin(t * sf[i] + sp[i]) * 0.4;
			var uy0 = by[i] * lx + Math.cos(t * sf[i] * 0.8 + sp[i]) * 0.4;
			var uz0 = bz[i] - t * vs[i];
			var wx = wrap(ux0, ax, lx), wy = wrap(uy0, ay, lx), wz = wrap(uz0, az, LZ);

			var dx = wx - cx, dy = wy - cy, dz = wz - cz;
			// atenuar cerca del borde de la red (o de la zona)
			var fade = if( area != null ) {
				var hx = wx - ax, hy = wy - ay;
				Math.min(1, Math.min((area.r - Math.sqrt(hx * hx + hy * hy)) / AREA_FADE, (LZ * 0.5 - Math.abs(wz - az)) / FADE));
			} else Math.min(1, Math.min((lx * 0.5 - Math.abs(dx)) / FADE, Math.min((lx * 0.5 - Math.abs(dy)) / FADE, (LZ * 0.5 - Math.abs(dz)) / FADE)));
			if( fade <= 0 ) continue;
			// donde se dibuja: bajado por la curvatura
			var vz = wz - (dx * dx + dy * dy) * curve;
			var depth = dx * fx + dy * fy + (vz - cz) * fz;
			if( depth < 0.4 ) continue;
			cam.project(wx, wy, vz, visW, visH, false, pt);
			if( pt.x < -10 || pt.x > visW + 10 || pt.y < -10 || pt.y > visH + 10 ) continue;
			// no nieva bajo techo: si hay algo macizo encima del copo en su columna, se oculta. Tampoco bajo el agua (stops)
			var fx0 = Math.floor(wx), fy0 = Math.floor(wy);
			var key = fx0 * 8192 + fy0;
			var top = roof.get(key);
			if( top == null ) {
				top = -1;
				var zz = World.HEIGHT - 1;
				while( zz >= 0 ) {
					if( stops(world, fx0 + 0.5, fy0 + 0.5, zz + 0.5) ) {
						top = zz;
						break;
					}
					zz--;
				}
				roof.set(key, top);
			}
			if( wz < top + 1 ) continue;
			if( stops(world, wx, wy, wz) ) continue;
			// el mismo tamano en pantalla que antes (1.6 a 10 en la escena 2D), pasado al mundo a esa profundidad
			var px = Math.max(1.6, Math.min(10, sz[i] * 2 * focal / depth));
			var h = px * 0.5 * depth / focal;
			var a = 0.92 * fade;
			for( k in 0...4 ) {
				var sx = (k & 1) == 0 ? -h : h, sy = (k & 2) == 0 ? -h : h;
				var px3 = wx + rx * sx + ux * sy, py3 = wy + ry * sx + uy * sy, pz3 = vz + uz * sy;
				d[o] = px3;
				d[o + 1] = py3;
				d[o + 2] = pz3;
				d[o + 3] = -fx;
				d[o + 4] = -fy;
				d[o + 5] = -fz;
				d[o + 6] = 1;
				d[o + 7] = 1;
				d[o + 8] = 1;
				d[o + 9] = a;
				o += SnowPrim.STRIDE;
			}
			bounds.addPos(wx - h, wy - h, vz - h);
			bounds.addPos(wx + h, wy + h, vz + h);
			n++;
		}
		prim.quads = n;
		// se sube al dibujarla (SnowPrim.render)
		prim.dirty = true;
		if( n == 0 ) mesh.visible = false;
	}

	public function dispose() {
		if( mesh != null ) {
			mesh.remove();
			mesh = null;
			prim = null;
		}
	}
}
