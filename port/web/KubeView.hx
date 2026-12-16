import js.Browser;
import js.html.CanvasElement;
import js.html.PointerEvent;
import js.html.WheelEvent;

/**
 * La vista 3D de un kube en la pagina /kubes (anadido del port): kubeview.js (port/kubeview.hxml), aparte del juego. Dibuja el kube
 * como la vista previa del editor de kubes (KubeEditor.rebuildPreview: la misma malla de IconMesh y los mismos materiales), con lo
 * que manda GET /api/kubes/<id>/model (KubeGalleryHttp.sendModel). Gira sola hasta que se coge: se gira con el raton o el dedo, la
 * rueda acerca y aleja, y el mosaico pone 2 x 2 x 2 o 3 x 3 x 3 kubes juntos, como en el editor.
 *
 * kubes.js la usa por window.G55KubeView: open(canvas, url, done) (siempre el mismo canvas; done(false) si no se ha podido),
 * close() (deja de dibujar), setTiles(n), setSpin(on), state() -> { tiles, spin }.
 */
class KubeView {

	static inline var S = KubeData.SIZE;
	/** los del editor (KubeEditor.ZOOMS), sin los mas cercanos: aqui no se pinta */
	static var ZOOMS = [0.5, 0.67, 0.8, 1., 1.25, 1.5, 2., 2.5, 3.];
	static inline var ZOOM1 = 3;
	/** el fondo de la vista previa del editor */
	static inline var BACK = 0xFF101828;

	static var view : KubeView;

	var canvas : CanvasElement;
	var engine : h3d.Engine;
	var scene : h3d.scene.Scene;
	var cellBox : h3d.scene.Graphics;
	var strip : h3d.mat.Texture;
	var stripPix : hxd.Pixels;
	var meshes : Array<h3d.scene.Mesh> = [];
	var kube : Null<KubeData>;
	var ready = false;
	var shown = false;
	var tiles = 1;
	var yaw = -Math.PI / 4;
	var pitch = 0.53;
	var zoom = ZOOM1;
	var spin = true;
	var drag : Null<{ id : Int, x : Float, y : Float, yaw : Float, pitch : Float }>;
	var last = 0.;
	/** la ultima peticion: la respuesta de un kube abierto antes se tira */
	var request = 0;

	static function main() {
		js.Lib.global.G55KubeView = {
			open : function( canvas : CanvasElement, url : String, done : Bool -> Void ) {
				if( view == null ) view = new KubeView(canvas);
				view.open(url, done);
			},
			close : function() if( view != null ) view.shown = false,
			setTiles : function( n : Int ) if( view != null ) view.setTiles(n),
			setSpin : function( on : Bool ) if( view != null ) view.spin = on,
			state : function() return view == null ? null : { tiles : view.tiles, spin : view.spin },
		};
	}

	function new( canvas : CanvasElement ) {
		this.canvas = canvas;
		var win = new hxd.Window(canvas);
		win.setCurrent();
		// el contexto WebGL con antialiasing (MSAA): las aristas del kube sin escalones
		h3d.Engine.ANTIALIASING = 4;
		engine = @:privateAccess new h3d.Engine();
		engine.backgroundColor = BACK;
		engine.onReady = setup;
		engine.init();
		// el raton y el dedo, directamente en el canvas: la pagina no se desplaza mientras se gira el kube
		canvas.style.touchAction = "none";
		canvas.addEventListener("pointerdown", function( e : PointerEvent ) {
			if( drag != null ) return;
			canvas.setPointerCapture(e.pointerId);
			drag = { id : e.pointerId, x : e.clientX, y : e.clientY, yaw : yaw, pitch : pitch };
			spin = false;
			changed();
			e.preventDefault();
		});
		canvas.addEventListener("pointermove", function( e : PointerEvent ) {
			if( drag == null || e.pointerId != drag.id ) return;
			// el kube sigue al raton, como en el editor; la misma vuelta para el mismo gesto, sea cual sea el tamano del canvas
			var k = 0.012 * 206 / Math.max(100, canvas.clientWidth);
			yaw = drag.yaw + (e.clientX - drag.x) * k;
			pitch = Math.max(-1.4, Math.min(1.4, drag.pitch + (e.clientY - drag.y) * k));
		});
		function release( e : PointerEvent ) if( drag != null && e.pointerId == drag.id ) drag = null;
		canvas.addEventListener("pointerup", release);
		canvas.addEventListener("pointercancel", release);
		canvas.addEventListener("wheel", function( e : WheelEvent ) {
			if( e.deltaY == 0 ) return;
			e.preventDefault();
			zoom = Std.int(Math.max(0, Math.min(ZOOMS.length - 1, zoom + (e.deltaY < 0 ? 1 : -1))));
		}, { passive : false });
	}

	function setup() {
		scene = new h3d.scene.Scene();
		stripPix = hxd.Pixels.alloc(S * KubeData.FACES.length, S, RGBA);
		strip = h3d.mat.Texture.fromPixels(stripPix);
		strip.filter = Nearest;
		// las aristas de la casilla, como en el editor
		cellBox = new h3d.scene.Graphics(scene);
		cellBox.lineStyle(1, Ui.Theme.CYAN, 0.35);
		for( e in [[0, 0, 0, 1, 0, 0], [1, 0, 0, 1, 1, 0], [1, 1, 0, 0, 1, 0], [0, 1, 0, 0, 0, 0], [0, 0, 1, 1, 0, 1], [1, 0, 1, 1, 1, 1],
			[1, 1, 1, 0, 1, 1], [0, 1, 1, 0, 0, 1], [0, 0, 0, 0, 0, 1], [1, 0, 0, 1, 0, 1], [1, 1, 0, 1, 1, 1], [0, 1, 0, 0, 1, 1]] ) {
			cellBox.moveTo(e[0], e[1], e[2]);
			cellBox.lineTo(e[3], e[4], e[5]);
		}
		ready = true;
		if( kube != null ) rebuild();
		hxd.System.setLoop(frame);
	}

	function open( url : String, done : Bool -> Void ) {
		var id = ++request;
		shown = true;
		Browser.window.fetch(url, ({ credentials : "same-origin" } : Dynamic)).then(function( r : js.html.Response ) {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( o : Dynamic ) {
			if( id != request ) return;
			var faces = haxe.crypto.Base64.decode(o.faces);
			if( faces.length != KubeData.FACES.length * KubeCore.FACE_BYTES || o.shape < 0 || o.shape >= KubeData.SHAPES.length ) throw "model";
			kube = KubeData.fromNet({ id : "", name : "", names : [], recipe : null, shape : o.shape, render : o.render, box : o.box,
				light : o.light, reach : o.reach, noCollide : false, faces : faces });
			tiles = 1;
			yaw = -Math.PI / 4;
			pitch = 0.53;
			zoom = ZOOM1;
			spin = true;
			drag = null;
			if( ready ) rebuild();
			done(true);
		}).catchError(function( _ ) if( id == request ) done(false));
	}

	function setTiles( n : Int ) {
		tiles = Std.int(Math.max(1, Math.min(3, n)));
		if( ready && kube != null ) rebuild();
	}

	/** el boton Rotation auto de la pagina se pone al dia cuando se coge el kube */
	function changed() {
		var f : Dynamic = js.Lib.global.G55KubeView.onChange;
		if( f != null ) f();
	}

	/** la malla del kube con su forma, como KubeEditor.rebuildPreview: las caras del .kube estan como en el atlas */
	function rebuild() {
		for( m in meshes ) {
			m.remove();
			m.primitive.dispose();
		}
		meshes = [];
		var n = KubeData.FACES.length;
		for( f in 0...n ) {
			var px = kube.faces[f];
			for( y in 0...S ) for( x in 0...S ) stripPix.setPixel(f * S + x, y, px[y * S + x]);
		}
		strip.uploadPixels(stripPix);
		cellBox.setScale(tiles);
		var b = kube.previewBlock(false);
		var poly = IconMesh.tiled(b, tiles);
		if( poly == null ) return;
		// casilla i de la fila 0 del atlas (64 de ancho) -> casilla i de la tira (8 de ancho)
		for( uv in poly.uvs ) {
			uv.u *= 64 / n;
			uv.v *= 64;
		}
		function material( culling : h3d.mat.Data.Face, killAlpha : Float ) {
			var mat = h3d.mat.Material.create(strip);
			mat.shadows = false;
			mat.mainPass.enableLights = false;
			mat.mainPass.culling = culling;
			mat.mainPass.addShader(new h3d.shader.VertexColor());
			if( killAlpha > 0 ) {
				mat.textureShader.killAlpha = true;
				mat.textureShader.killAlphaThreshold = killAlpha;
			}
			return mat;
		}
		switch( b.type ) {
		case BTFull:
			meshes.push(new h3d.scene.Mesh(poly, material(None, 0), scene));
		case BTAlpha:
			// las tres pasadas del cristal del mundo (World.AlphaCut), como en el editor
			function cut( threshold : Float ) {
				var mat = material(Back, 0);
				mat.mainPass.addShader(new World.AlphaCut(threshold));
				return mat;
			}
			meshes.push(new h3d.scene.Mesh(poly, cut(0.9), scene));
			var depth = cut(0.25);
			depth.mainPass.setPassName("alpha");
			World.keepColor(depth.mainPass);
			depth.mainPass.layer = World.LAYER_ALPHA_DEPTH;
			meshes.push(new h3d.scene.Mesh(poly, depth, scene));
			var mat = cut(0);
			mat.blendMode = Alpha;
			mat.mainPass.depthWrite = false;
			mat.mainPass.setPassName("alpha");
			mat.mainPass.depthTest = LessEqual;
			mat.mainPass.layer = World.LAYER_ALPHA;
			meshes.push(new h3d.scene.Mesh(poly, mat, scene));
		default:
			meshes.push(new h3d.scene.Mesh(poly, material(None, 0.5), scene));
		}
	}

	function frame() {
		var now = haxe.Timer.stamp(), dt = Math.min(0.1, now - last);
		last = now;
		if( !shown || !ready || kube == null ) return;
		@:privateAccess hxd.Window.getInstance().checkResize();
		if( spin && drag == null ) yaw += dt * 0.6;
		// la camara del editor (KubeEditor.setupCamera), siempre hacia el centro del mosaico
		var cam = scene.camera, z = ZOOMS[zoom], c = tiles * 0.5;
		cam.orthoBounds = null;
		cam.fovY = 2 * Math.atan(Math.tan(15 * Math.PI / 180) / Math.max(1, z)) * 180 / Math.PI;
		cam.zNear = 0.1;
		cam.zFar = 50;
		var d = 3.4 * tiles / Math.min(1, z);
		cam.target.set(c, c, c);
		cam.pos.set(c + d * Math.cos(pitch) * Math.cos(yaw), c + d * Math.cos(pitch) * Math.sin(yaw), c + d * Math.sin(pitch));
		cam.up.set(0, 0, 1);
		engine.render(scene);
	}
}
