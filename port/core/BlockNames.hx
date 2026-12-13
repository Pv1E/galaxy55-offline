import Common;

/**
 * Bloques y nombres (anadido del port). Los nombres en los tres idiomas estan en DataGen (name en frances, nameEn, nameEs) y
 * Block.getName da el del idioma del juego (Names.lang); un bloque sin nombre propio lleva el de su bloque base
 * (Block.baseOf). Las tablas del original (NamesGen) solo estaban bien en espanol: la inglesa tenia la mitad en frances, "TODO"
 * y huecos, y a la francesa le faltaban 60; sus nombres buenos estan ahora en DataGen.
 */
class BlockNames {

	/** el bloque es un kube (de Kube o del editor: prefijo BKube de BlockKind), no un bloque de Galaxy 55 (antes KubeData.isKube) */
	public static function isKube( k : BlockKind ) : Bool return StringTools.startsWith(Std.string(k), "BKube");

	static var entries : Array<Block>;

	/**
	 * Ficha del Kubindex de un bloque (anadido del port): su bloque principal (cubierto, girado, abierto), el que le da nombre si
	 * no tiene uno propio (roca rota, lava que corre) y, entre los que se llaman igual (roca lunar rota, los dos fosiles, la nieve
	 * con una planta dentro), el primero. null = bloque interno, sin nombre en ningun idioma.
	 */
	public static function entry( b : Block ) : Block {
		if( entries == null ) {
			var own = [for( x in Block.all ) {
				var m = x.getMain(), n = 0;
				while( m != null && m.ownName(Names.ES) == null && n++ < 8 ) m = Block.baseOf(m);
				m != null && m.ownName(Names.ES) != null ? m : null;
			}];
			var first = new Map<String, Block>();
			for( m in own )
				if( m != null && (!first.exists(m.ownName(Names.ES)) || first.get(m.ownName(Names.ES)).index > m.index) ) first.set(m.ownName(Names.ES), m);
			entries = [for( m in own ) m == null ? null : first.get(m.ownName(Names.ES))];
		}
		return entries[b.index];
	}
}
