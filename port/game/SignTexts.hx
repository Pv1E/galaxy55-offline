import Common;
import Ui;

/** un panneau con texto del mundo: su celda, sus lineas y, cerca de la camara, su malla */
private class SignEntry {
	public var x : Int;
	public var y : Int;
	public var z : Int;
	public var lines : Array<String>;
	/** clave del texto en la cache (las tres lineas juntas) */
	public var key : String;
	public var mesh : h3d.scene.Mesh;
	public var mat : h3d.mat.Material;
	/** el bloque para el que se hizo la malla (otro giro, otra malla) */
	public var block : Block;
	public function new() {}
}

/** la textura de un texto, con cuantos panneaux la usan */
private class SignTexture {
	public var tex : h3d.mat.Texture;
	public var lines : Array<String>;
	public var uses = 0;
	/** perdida con el contexto (WebGL): se vuelve a pintar en update */
	public var lost = false;
	public function new() {}
}

/**
 * El texto de los panneaux en bois (anadido del port, Sign): pintado en la cara de delante de la tabla, en perspectiva, como un
 * dibujo del mundo (no un texto que mira a la camara). Ligero:
 * - cada texto distinto se pinta una sola vez en una textura (h2d.Object.drawTo) que comparten los panneaux con el mismo texto,
 *   con letras mas grandes si caben (paint) y mipmaps: de lejos se ve borroso, no a trozos;
 * - cada panneau con texto a menos de VIEW bloques de la camara es un cuadrado con esa textura pegado a su cara (Sign.textQuad),
 *   con la curvatura y la niebla del terreno (Sky.FogShader) y la luz de su celda; mas lejos no hay malla;
 * - la textura perdida con el contexto (navegador) se vuelve a pintar (lost, isDisposed).
 * Un panneau que ya no esta en su celda (roto, explotado, cambiado por otro) se olvida aqui (onStale: en solo, sale de la partida).
 */
class SignTexts {

	/** bloques: mas lejos el texto no se lee y no se dibuja */
	public static inline var VIEW = 20.;
	/** textura de un texto: la cara entera de la tabla (30 x 16 pixeles de la casilla, 8 por pixel) */
	static inline var TW = 256;
	static inline var TH = 128;
	/** dentro del marco de la tabla (un pixel de la casilla) */
	static inline var INNER_W = 232;
	static inline var INNER_H = 116;
	/** alto de una linea de la fuente, sin escala */
	static inline var LINE_H = 16;
	/** escalas de la fuente en la textura, de la mayor a la normal (2: 15 caracteres y 3 lineas): enteras, pixeles iguales */
	static var SCALES = [4, 3, 2];
	static inline var INK = 0x1C1006;

	var world : World;
	var root : h3d.scene.Object;
	var signs = new Map<Int, SignEntry>();
	var textures = new Map<String, SignTexture>();
	/** en solo: un panneau ya no esta en su celda (se quita de SaveInfo.signs) */
	public var onStale : Int -> Int -> Int -> Void;
	/** pruebas (print signs): texturas pintadas y repintadas tras perder el contexto */
	public var drawn(default, null) = 0;
	public var redrawn(default, null) = 0;

	public function new( world : World ) {
		this.world = world;
		root = new h3d.scene.Object(world.root);
	}

	inline function cell( x : Int, y : Int, z : Int ) return ((x + y * world.size) << WorldData.ZBITS) | z;

	/** el texto del panneau de (x, y, z) (lineas ya limpias); vacio: se quita */
	public function set( x : Int, y : Int, z : Int, lines : Array<String> ) {
		var k = cell(x, y, z);
		remove(x, y, z);
		if( Sign.isBlank(lines) ) return;
		var e = new SignEntry();
		e.x = x;
		e.y = y;
		e.z = z;
		e.lines = Sign.clean(lines);
		e.key = e.lines.join("\n");
		signs.set(k, e);
	}

	/** las lineas del panneau de (x, y, z), o null */
	public function get( x : Int, y : Int, z : Int ) : Array<String> {
		var e = signs.get(cell(x, y, z));
		return e == null ? null : e.lines;
	}

	public function remove( x : Int, y : Int, z : Int ) {
		var k = cell(x, y, z);
		var e = signs.get(k);
		if( e == null ) return;
		hide(e);
		signs.remove(k);
	}

	public function clear() {
		for( e in signs ) hide(e);
		signs = new Map();
	}

	public function count() : Int {
		var n = 0;
		for( _ in signs ) n++;
		return n;
	}

	/** cada imagen: lo que esta cerca de la camara se dibuja, lo de lejos no; lo que ya no es un panneau se olvida */
	public function update( camX : Float, camY : Float, camZ : Float ) {
		for( t in textures )
			if( t.tex != null && (t.lost || t.tex.isDisposed()) ) {
				paint(t);
				redrawn++;
			}
		var size = world.size;
		var stale = null;
		for( k => e in signs ) {
			var b = world.block(e.x, e.y, e.z);
			if( !Sign.isSign(b) ) {
				if( stale == null ) stale = [];
				stale.push(e);
				continue;
			}
			var ox = e.x + size * Math.round((camX - e.x - 0.5) / size), oy = e.y + size * Math.round((camY - e.y - 0.5) / size);
			var dx = ox + 0.5 - camX, dy = oy + 0.5 - camY, dz = e.z + 0.5 - camZ;
			// un poco mas lejos para quitarla que para ponerla: en el borde no se rehace en cada paso
			var d2 = dx * dx + dy * dy + dz * dz, far = e.mesh == null ? VIEW : VIEW + 2;
			var near = d2 < far * far;
			if( !near ) {
				hide(e);
				continue;
			}
			if( e.mesh == null || e.block != b ) show(e, b);
			e.mesh.setPosition(ox, oy, e.z);
			var l = Math.min(1.3, world.lightAt(e.x, e.y, e.z) / World.LBASE);
			e.mat.color.set(l, l, l, 1);
		}
		if( stale != null )
			for( e in stale ) {
				remove(e.x, e.y, e.z);
				if( onStale != null ) onStale(e.x, e.y, e.z);
			}
	}

	function show( e : SignEntry, b : Block ) {
		hide(e);
		var q = Sign.textQuad(b);
		if( q == null ) return;
		var pts = [for( i in 0...4 ) new h3d.col.Point(q[i * 3], q[i * 3 + 1], q[i * 3 + 2])];
		var uvs = [new h3d.prim.UV(0, 0), new h3d.prim.UV(1, 0), new h3d.prim.UV(0, 1), new h3d.prim.UV(1, 1)];
		var prim = new h3d.prim.Quads(pts, uvs);
		prim.addNormals();
		var t = texture(e);
		var mat = h3d.mat.Material.create(t.tex);
		mat.shadows = false;
		mat.mainPass.enableLights = false;
		mat.mainPass.culling = None;
		mat.mainPass.addShader(world.sky.fog);
		// mezclado (no killAlpha): con los mipmaps los trazos de lejos son semitransparentes y no deben desaparecer
		mat.blendMode = Alpha;
		e.mat = mat;
		e.mesh = new h3d.scene.Mesh(prim, mat, root);
		e.block = b;
	}

	function hide( e : SignEntry ) {
		if( e.mesh == null ) return;
		e.mesh.primitive.dispose();
		e.mesh.remove();
		e.mesh = null;
		e.mat = null;
		e.block = null;
		var t = textures.get(e.key);
		if( t != null && --t.uses <= 0 ) {
			t.tex.dispose();
			textures.remove(e.key);
		}
	}

	/** la textura del texto del panneau, pintada la primera vez (la comparten los panneaux con el mismo texto) */
	function texture( e : SignEntry ) : SignTexture {
		var t = textures.get(e.key);
		if( t == null ) {
			t = new SignTexture();
			t.lines = e.lines;
			t.tex = new h3d.mat.Texture(TW, TH, [Target, MipMapped]);
			t.tex.filter = Nearest;
			t.tex.mipMap = Linear;
			t.tex.wrap = Clamp;
			// perdida con el contexto: transparente hasta que update la vuelve a pintar (no se pinta en medio de una imagen)
			t.tex.realloc = function() {
				t.lost = true;
				t.tex.clear(0, 0);
			};
			paint(t);
			drawn++;
			textures.set(e.key, t);
		}
		t.uses++;
		return t;
	}

	/**
	 * las lineas centradas, en tinta oscura sobre fondo transparente, del tamano mas grande que quepa en la tabla (SCALES: un texto
	 * corto, en letras grandes); con la escala normal, una linea mas ancha que la tabla se estrecha. Las lineas vacias de arriba y de
	 * abajo no cuentan (una sola linea en el medio, centrada); las del medio dejan su hueco
	 */
	function paint( t : SignTexture ) {
		t.lost = false;
		var first = -1, last = -1;
		for( i in 0...t.lines.length )
			if( t.lines[i] != "" ) {
				if( first < 0 ) first = i;
				last = i;
			}
		var o = new h2d.Object();
		if( first >= 0 ) {
			var texts = [];
			var widest = 0.;
			for( i in first...last + 1 ) {
				var txt = new h2d.Text(Theme.font, o);
				txt.text = Theme.shown(t.lines[i]);
				txt.textColor = INK;
				texts.push(txt);
				widest = Math.max(widest, txt.textWidth);
			}
			var span = last - first + 1, scale = SCALES[SCALES.length - 1];
			for( s in SCALES )
				if( widest * s <= INNER_W && span * LINE_H * s <= INNER_H ) {
					scale = s;
					break;
				}
			var top = Math.round((TH - span * LINE_H * scale) * 0.5);
			for( i in 0...texts.length ) {
				var txt = texts[i], w = txt.textWidth * scale;
				txt.setScale(scale);
				if( w > INNER_W ) {
					txt.scaleX = scale * INNER_W / w;
					w = INNER_W;
				}
				txt.x = Math.round((TW - w) * 0.5);
				txt.y = top + i * LINE_H * scale;
				// trazo mas grueso (medio pixel de la fuente a la derecha): se lee mejor de lejos
				var bold = new h2d.Text(Theme.font, o);
				bold.text = txt.text;
				bold.textColor = INK;
				bold.scaleX = txt.scaleX;
				bold.scaleY = txt.scaleY;
				bold.x = txt.x + Math.max(1, Math.round(scale * 0.5));
				bold.y = txt.y;
			}
		}
		t.tex.clear(0, 0);
		o.drawTo(t.tex);
		h3d.Engine.getCurrent().driver.generateMipMaps(t.tex);
	}

	/** pruebas (signlost): como al perder el contexto del navegador, cada textura se vacia y update la repinta */
	public function devLose() {
		for( t in textures ) if( t.tex.realloc != null ) t.tex.realloc();
	}

	/** pruebas (print signs) */
	public function devInfo() : String {
		var shown = 0, tex = 0;
		for( e in signs ) if( e.mesh != null ) shown++;
		for( _ in textures ) tex++;
		return count() + " con texto, " + shown + " dibujados, " + tex + " texturas (" + drawn + " pintadas, " + redrawn + " repintadas)";
	}

	/** se cambia de mundo o se sale */
	public function dispose() {
		clear();
		for( t in textures ) t.tex.dispose();
		textures = new Map();
		root.remove();
	}
}
