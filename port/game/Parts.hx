import Common;

private class Part {
	public var x : Float;
	public var y : Float;
	public var z : Float;
	public var vx : Float;
	public var vy : Float;
	public var vz : Float;
	public var life = 50.;
	public var light : Float;
	/** su columna (la del bloque, o donde esta el jugador que lo rompe): se dibuja en la copia del planeta donde ella queda mas
	    cerca del ojo (shownX) */
	public var ox : Float;
	public var oy : Float;
	/** 3 vertices: desplazamiento en pantalla (dx, dy) y uv */
	public var v : Array<Float>;
	public function new() {}
}

/**
 * Malla de todos los trozos (cambio del port): los floats de cada vertice (posicion, normal, uv y color, como Polygon) en un
 * FloatBuffer que se reutiliza de una imagen a otra. Antes cada imagen hacia un Polygon nuevo con un Point, un UV y un color por
 * vertice, mas sus normales y sus indices: unos 4 KB por trozo y por imagen, 1,5 a 1,8 MB por imagen durante los segundos que
 * siguen a fabricar con los bloques de la zona del sintetizador (cientos de trozos), y el recolector de memoria de HashLink pasaba
 * sin parar. La tarjeta recibe lo mismo que antes: los verts primeros vertices de data, con los indices compartidos de Heaps
 * (renderTriBuffer) en lugar de unos propios. El buffer de la tarjeta tambien se queda de una imagen a otra (como h2d.SpriteBatch):
 * crece hasta el mayor numero de trozos visto (MAX como mucho) y en cada imagen se sube encima lo nuevo; antes se hacia uno y se
 * soltaba en cada imagen. Se suelta con la malla (Parts.dispose, al salir del mundo).
 */
private class PartsPrim extends h3d.prim.Primitive {
	public static inline var STRIDE = 11;
	static var format : hxd.BufferFormat;
	public var data = new hxd.FloatBuffer();
	public var verts = 0;
	/** data ha cambiado desde la ultima subida a la tarjeta (Parts.update) */
	public var dirty = false;
	/** lo mas que puede llegar a tener el buffer de la tarjeta (los vertices de Parts.MAX trozos) */
	var maxVerts : Int;
	public var bounds = new h3d.col.Bounds();

	public function new( maxVerts : Int ) {
		this.maxVerts = maxVerts;
	}

	/** que quepan n vertices en data (solo crece: no se vuelve a pedir memoria en cada imagen) */
	public function reserve( n : Int ) {
		if( data.length < n * STRIDE ) data.grow(n * STRIDE);
	}

	/** buffer de la tarjeta para verts vertices: el doble del anterior hasta que quepan (768 al menos, maxVerts como mucho) */
	override function alloc( engine : h3d.Engine ) {
		var cap = buffer == null ? 0 : buffer.vertices;
		dispose();
		if( format == null ) format = hxd.BufferFormat.POS3D.append("normal", DVec3).append("uv", DVec2).append("color", DVec3);
		if( cap < 768 ) cap = 768;
		while( cap < verts ) cap <<= 1;
		if( cap > maxVerts ) cap = maxVerts;
		buffer = new h3d.Buffer(cap, format, [Dynamic]);
		dirty = true;
	}

	override function render( engine : h3d.Engine ) {
		if( verts == 0 ) return;
		if( buffer == null || buffer.isDisposed() || buffer.vertices < verts ) alloc(engine);
		if( dirty ) {
			buffer.uploadFloats(data, 0, verts);
			dirty = false;
		}
		engine.renderTriBuffer(buffer, 0, Std.int(verts / 3));
	}

	override function triCount() return Std.int(verts / 3);

	override function vertexCount() return verts;

	override function getBounds() return bounds;
}

/**
 * Trozos que saltan al romper un bloque, copia de r3d/Particles.hx del original (doBreak, doBreakParts, MovingPart):
 * 75 triangulos con un pedazo de la textura de la cara de la que salen, gravedad 0.009, y en el suelo se frenan y se gastan.
 * Como en PartShader, el triangulo mira siempre a la camara y su tamano se suma despues de proyectar (igual en todo el campo de vision).
 */
class Parts {

	var world : World;
	var mesh : h3d.scene.Mesh;
	var prim : PartsPrim;
	var mat : h3d.mat.Material;
	var list : Array<Part> = [];
	var partStep = 0;
	static inline var MAX = 20000;

	public function new( world : World, atlas : h3d.mat.Texture ) {
		this.world = world;
		mat = h3d.mat.Material.create(atlas);
		mat.shadows = false;
		mat.mainPass.enableLights = false;
		mat.mainPass.culling = None;
		mat.mainPass.addShader(new h3d.shader.VertexColor());
		mat.mainPass.addShader(world.sky.fog);
		mat.textureShader.killAlpha = true;
		// cambio del port: el original corta en 0.001, pero el png tiene texeles casi transparentes (alfa 1/255 a 6/255, blancos en
		// la hierba roja) que el mundo no muestra (corte 0.5) y aqui salian opacos: trozos blancos al romper las hierbas que el
		// port hace rompibles. Con 0.03 desaparecen; el hielo (alfa >= 0.28) no cambia y el cristal solo pierde sus pocos texeles de 6/255
		mat.textureShader.killAlphaThreshold = 0.03;
	}

	/**
	 * Particles.doBreak (count: intentos, 75 en el original). (refX, refY): donde esta el jugador que lo rompe (NetGame); los
	 * trozos van en su copia del planeta. Sin el, la del bloque: todos juntos, aunque la vuelta del planeta pase por el
	 */
	public function doBreak( x : Int, y : Int, z : Int, b : Block, count = 75, ?refX : Float, ?refY : Float ) {
		var ox : Float = refX == null ? x + 0.5 : refX, oy : Float = refY == null ? y + 0.5 : refY;
		// cambio del port: un tableau (BFOnWall) salta en trozos desde su placa, no desde toda la celda como un bloque
		if( b.wall >= 0 && b.size != null ) {
			var s = b.size;
			for( i in 0...Std.int(count / 3) ) {
				var fx = x + s.x1 + Math.random() * (s.x2 - s.x1), fy = y + s.y1 + Math.random() * (s.y2 - s.y1);
				var fz = z + s.z1 + Math.random() * (s.z2 - s.z1);
				if( world.lightAt(x, y, z) > 0 ) add(fx, fy, fz, b, x, y, z, 2., ox, oy);
			}
			return;
		}
		var h = b.getHeight();
		for( i in 0...count ) {
			var fx : Float = x, fy : Float = y, fz : Float = z;
			var face = Std.random(6);
			switch( face ) {
			case 0, 1:
				fy += Math.random();
				fz += Math.random() * h;
				fx += face;
			case 2, 3:
				fx += Math.random();
				fz += Math.random() * h;
				fy += face & 1;
			default:
				fx += Math.random();
				fy += Math.random();
				fz += face & 1;
			}
			if( world.lightAt(Math.floor(fx), Math.floor(fy), Math.floor(fz)) <= 0 ) continue;
			add(fx, fy, fz, b, x, y, z, 2., ox, oy);
		}
	}

	/** Game.update: un trozo en el punto de impacto del laser (doBreakParts con scale 1); (bx, by, bz) el bloque golpeado */
	public function doLaser( sx : Float, sy : Float, sz : Float, b : Block, bx : Int, by : Int, bz : Int ) {
		add(sx, sy, sz, b, bx, by, bz, 1., bx + 0.5, by + 0.5);
	}

	/** Particles.doBreakParts (la velocidad inicial que depende de la direccion se sustituye enseguida, como en el original) */
	function add( sx : Float, sy : Float, sz : Float, b : Block, bx : Int, by : Int, bz : Int, scale : Float, ox : Float, oy : Float ) {
		// cambio del port: como mucho MAX trozos a la vez (una cadena de bombas antiguas soltaba decenas de miles)
		if( list.length >= MAX ) return;
		var p = new Part();
		p.x = sx;
		p.y = sy;
		p.z = sz;
		p.ox = ox;
		p.oy = oy;
		p.light = Math.min(1.3, lightAt(sx, sy, sz) / World.LBASE);
		if( p.x % 1 > 0.01 ) {
			var d;
			do d = Math.random() * 0.3 - 0.25 while( Std.int(p.x) != Std.int(p.x + d) );
			p.x += d;
		}
		if( p.y % 1 > 0.01 ) {
			var d;
			do d = Math.random() * 0.3 - 0.25 while( Std.int(p.y) != Std.int(p.y + d) );
			p.y += d;
		}
		if( p.z % 1 > 0.01 ) {
			var d;
			do d = Math.random() * 0.3 - 0.25 while( Std.int(p.z) != Std.int(p.z + d) );
			p.z += d;
		}
		p.vx = Math.random() * 0.05 * (Std.random(2) * 2 - 1);
		p.vy = Math.random() * 0.05 * (Std.random(2) * 2 - 1);
		p.vz = Std.random(100) < 30 ? 0.05 + Math.random() * 0.05 : Math.random() * 0.05;

		var dx = p.x - bx, dy = p.y - by, dz = p.z - bz;
		var tex = b.tlr;
		if( dx == 0 || dx == 1 ) {
			dx = dy;
			dy = dz;
		} else if( dy == 0 || dy == 1 ) {
			dy = dz;
		} else
			tex = dz == 0 ? b.td : b.tu;
		if( tex < 0 || tex >= 0xFFF ) return;
		var size = (Math.random() * 0.15 + 0.05) * scale;
		var a = 0.;
		var tu = (tex & 63) / 64, tv = (tex >> 6) / 64;
		p.v = [];
		for( i in 0...3 ) {
			a += Math.random() * Math.PI / 2 + Math.PI / 3;
			var x = Math.cos(a) * size, y = Math.sin(a) * size;
			var tx = dx + x, ty = 1 - (dy + y);
			if( tx < 0 ) tx = 0 else if( tx > 1 ) tx = 1;
			if( ty < 0 ) ty = 0 else if( ty > 1 ) ty = 1;
			p.v.push(x * 0.7);
			p.v.push(y * 0.7);
			p.v.push(tu + tx / 64);
			p.v.push(tv + ty / 64);
		}
		list.push(p);
	}

	/** Level.getLightAt: dentro de un bloque cuenta tambien la luz de la celda de su cara mas cercana (los trozos del laser
	    salen en la cara del bloque golpeado, que no tiene luz) */
	function lightAt( x : Float, y : Float, z : Float ) : Int {
		var ix = Math.floor(x), iy = Math.floor(y), iz = Math.floor(z);
		var l = world.lightAt(ix, iy, iz);
		var b = world.block(ix, iy, iz);
		if( b == null ) return l;
		var h = b.getHeight();
		var distX = x - ix, dx = -1;
		if( distX >= 0.5 ) { distX = 1 - distX; dx = 1; }
		var distY = y - iy, dy = -1;
		if( distY >= 0.5 ) { distY = 1 - distY; dy = 1; }
		var distZ = z - iz, dz = -1;
		if( distZ >= h * 0.5 ) { distZ = h - distZ; dz = 1; }
		var x2 = ix, y2 = iy, z2 = iz;
		if( distX < distY ) {
			if( distX < distZ ) x2 += dx else z2 += dz;
		} else if( distY < distZ )
			y2 += dy;
		else
			z2 += dz;
		var l2 = world.lightAt(x2, y2, z2);
		return l2 > l ? l2 : l;
	}

	/** MovingPart.update y Particles.update; dt en tmod (30 por segundo) */
	public function update( dt : Float, cam : h3d.Camera, eyeX : Float, eyeY : Float ) {
		if( list.length == 0 ) {
			hide();
			return;
		}
		var partCount = Std.int(list.length / 1000) + 1;
		var wear = Math.max(1, Math.sqrt(list.length) / 8);
		var i = 0;
		while( i < list.length ) {
			var p = list[i];
			p.x += p.vx * dt;
			p.y += p.vy * dt;
			p.z += p.vz * dt;
			p.vz -= 0.009 * dt;
			if( (partStep++ % partCount) == 0 && world.collidePoint(p.x, p.y, p.z) ) {
				p.life -= wear * dt;
				p.vz = 0;
				p.vx *= Math.pow(0.95, dt);
				p.vy *= Math.pow(0.95, dt);
			}
			// cambio del port: con muchos trozos el choque se mira cada partCount pasos y alguno atravesaba el suelo y caia
			// para siempre; por debajo del mundo desaparece
			if( p.life <= 0 || p.z < 0 ) {
				list[i] = list[list.length - 1];
				list.pop();
				continue;
			}
			i++;
		}
		if( list.length == 0 ) {
			hide();
			return;
		}

		// ejes de la pantalla; tamano en el mundo = desplazamiento tras proyectar / escala de la proyeccion
		var fwd = cam.target.sub(cam.pos);
		fwd.normalize();
		var right = fwd.cross(new h3d.Vector(0, 0, 1));
		right.normalize();
		var up = right.cross(fwd);
		up.normalize();
		var ty = Math.tan(cam.fovY * Math.PI / 360);
		var tx = ty * cam.screenRatio;
		var s = world.size;
		if( prim == null ) {
			prim = new PartsPrim(MAX * 3);
			mesh = new h3d.scene.Mesh(prim, mat, world.root);
		}
		mesh.visible = true;
		var verts = list.length * 3;
		prim.reserve(verts);
		var d = prim.data, o = 0;
		var bounds = prim.bounds;
		bounds.empty();
		// DirectX exige la entrada 'normal' del shader aunque no se use (OpenGL la descarta): la del triangulo, que mira a la camara
		var nx = -fwd.x, ny = -fwd.y, nz = -fwd.z;
		for( p in list ) {
			var x = shownX(p, eyeX), y = shownY(p, eyeY);
			for( k in 0...3 ) {
				var ox = p.v[k * 4] * tx, oy = p.v[k * 4 + 1] * ty;
				var vx = x + right.x * ox + up.x * oy, vy = y + right.y * ox + up.y * oy, vz = p.z + right.z * ox + up.z * oy;
				d[o] = vx;
				d[o + 1] = vy;
				d[o + 2] = vz;
				d[o + 3] = nx;
				d[o + 4] = ny;
				d[o + 5] = nz;
				d[o + 6] = p.v[k * 4 + 2];
				d[o + 7] = p.v[k * 4 + 3];
				d[o + 8] = p.light;
				d[o + 9] = p.light;
				d[o + 10] = p.light;
				o += PartsPrim.STRIDE;
				bounds.addPos(vx, vy, vz);
			}
		}
		prim.verts = verts;
		// se sube al dibujarla (PartsPrim.render), una vez aunque se dibuje en varias pasadas
		prim.dirty = true;
	}

	/**
	 * donde se dibuja el trozo en x: junto a su columna (ox), en la copia del planeta de ella mas cercana al ojo. Antes cada trozo
	 * iba en la suya: un bloque roto justo en la vuelta del planeta salia la mitad a cada lado
	 */
	inline function shownX( p : Part, eyeX : Float ) : Float {
		var s = world.size;
		var o = p.ox + s * Math.round((eyeX - p.ox) / s);
		return p.x + s * Math.round((o - p.x) / s);
	}

	inline function shownY( p : Part, eyeY : Float ) : Float {
		var s = world.size;
		var o = p.oy + s * Math.round((eyeY - p.oy) / s);
		return p.y + s * Math.round((o - p.y) / s);
	}

	/** para las pruebas (print parts): cuantos hay y entre que x e y se dibujan, vistos desde (eyeX, eyeY) */
	public function devInfo( eyeX : Float, eyeY : Float ) : String {
		if( list.length == 0 ) return "trozos: 0";
		var x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
		for( p in list ) {
			var x = shownX(p, eyeX), y = shownY(p, eyeY);
			if( x < x0 ) x0 = x;
			if( x > x1 ) x1 = x;
			if( y < y0 ) y0 = y;
			if( y > y1 ) y1 = y;
		}
		inline function r( v : Float ) return Math.round(v * 10) / 10;
		return "trozos: " + list.length + " x " + r(x0) + ".." + r(x1) + " y " + r(y0) + ".." + r(y1);
	}

	/** sin trozos: la malla se queda en la escena, oculta y con su buffer, para la proxima vez */
	function hide() {
		if( prim != null ) prim.verts = 0;
		if( mesh != null ) mesh.visible = false;
	}

	public function dispose() {
		if( mesh != null ) {
			mesh.primitive.dispose();
			mesh.remove();
			mesh = null;
			prim = null;
		}
		list = [];
	}
}
