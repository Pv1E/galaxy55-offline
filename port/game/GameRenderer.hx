import World.ChunkMesh;

/**
 * Renderer del juego (anadido del port): el de Heaps (h3d.scene.fwd.Renderer) con la pasada opaca ordenada de cerca a lejos.
 * Heaps solo agrupa esa pasada por material (SortByMaterial: capa, shader, textura) y dentro de cada grupo deja el orden de la
 * escena, el de creacion de las mallas: los trozos del planeta (terreno, hojas) salian en un orden cualquiera, y los lejanos que
 * un trozo cercano iba a tapar se pintaban antes y se calculaban enteros (niebla, textura) para nada. Un planeta con muchas hojas
 * (Arboleda: 530 000 triangulos de hojas a la vista, los pixeles de varias capas de hojas encima unos de otros) lo pagaba. Ahora
 * dentro de cada grupo van primero los trozos mas cercanos a la camara (ChunkMesh.key, que calcula World.cullChunks), asi la prueba
 * de profundidad descarta lo de detras antes de pintarlo. Mismas mallas, mismos materiales y mismo resultado: solo cambia el orden.
 * Solo los trozos del mundo tienen clave (ChunkMesh); el resto de los objetos tiene 0 y va primero dentro de su grupo, como antes
 * (orden estable).
 * --nochunksort lo desactiva, para comparar.
 */
class GameRenderer extends h3d.scene.fwd.Renderer {

	/** mas que cualquier distancia (World.VIEW_RADIUS 180, una vuelta entera del planeta) */
	static inline var CUTOUT = 1e6;

	public static var sortChunks = Sys.args().indexOf("--nochunksort") < 0;

	override function renderPass( p : h3d.pass.Output, passes : h3d.pass.PassList, ?sort : h3d.pass.PassList -> Void ) {
		if( sort == null && sortChunks && p == defaultPass ) sort = nearToFar;
		p.draw(passes, sort);
	}

	/** SortByMaterial (capa, shader, textura) mas el modo de caras, y dentro de cada grupo de cerca a lejos */
	function nearToFar( passes : h3d.pass.PassList ) {
		for( p in passes ) {
			var m = Std.downcast(p.obj, ChunkMesh);
			// la clave: distancia, mas CUTOUT si descarta pixeles (va despues de lo opaco)
			p.depth = m == null ? 0. : m.key + (m.cutout ? CUTOUT : 0.);
		}
		passes.sort(function( a, b ) {
			if( a.pass.layer != b.pass.layer ) return a.pass.layer - b.pass.layer;
			var ka = a.depth >= CUTOUT, kb = b.depth >= CUTOUT;
			if( ka != kb ) return ka ? 1 : -1;
			if( a.shader.id != b.shader.id ) return a.shader.id - b.shader.id;
			if( a.texture != b.texture ) return a.texture - b.texture;
			var ca = a.pass.culling.getIndex(), cb = b.pass.culling.getIndex();
			if( ca != cb ) return ca - cb;
			return a.depth < b.depth ? -1 : (a.depth > b.depth ? 1 : 0);
		});
	}
}
