import Common;

/** los pixeles ARGB de un atlas (64 casillas de 32 px de ancho): los de hxd.Pixels en el juego, los del png en el servidor */
typedef AtlasPixels = {
	var get : Int -> Int -> Int;
	var set : Int -> Int -> Int -> Void;
}

/**
 * Los parches del atlas de texturas (sacados de Atlas para que el servidor vea las caras de los bloques como el juego: la galeria
 * reconoce las copias de un bloque, KubeOriginality). Los mismos que Render.init() del original, y los del port:
 * - BFColor: los bloques sin textura reciben una casilla del final del atlas (4095, 4094, ...) rellena con su color.
 * - BFAlpha: se multiplica la opacidad de las casillas del bloque (una vez por casilla distinta).
 * Los bloques liquidos con BFAlpha usan la misma cascada de opacidad que el original.
 */
class AtlasPatch {

	static inline var LIQUID_ALPHA = 0.55;

	static function fillTile( px : AtlasPixels, tile : Int, argb : Int ) {
		var tx = (tile & 63) << 5, ty = (tile >> 6) << 5;
		for( y in 0...32 )
			for( x in 0...32 )
				px.set(tx + x, ty + y, argb);
	}

	static function scaleTile( px : AtlasPixels, b : Block, alpha : Float ) {
		var done = [];
		for( t in [b.tu, b.td, b.tlr] ) {
			if( t < 0 || t > 4095 || done.indexOf(t) >= 0 ) continue;
			done.push(t);
			var tx = (t & 63) << 5, ty = (t >> 6) << 5;
			for( y in 0...32 )
				for( x in 0...32 ) {
					var c = px.get(tx + x, ty + y);
					var a = Std.int((c >>> 24) * alpha);
					px.set(tx + x, ty + y, (a << 24) | (c & 0xFFFFFF));
				}
		}
	}

	/**
	 * Texturas de los bloques de la nave nodriza (anadido del port): versiones en gris de casillas del original,
	 * pintadas en casillas vacias del atlas (las que indica DataGen para BMother*).
	 */
	static function motherTiles( px : AtlasPixels ) {
		inline function tileOf( k : BlockKind ) return Block.get(k).tlr;
		var jobs = [
			{ dst : tileOf(BMotherHull), src : tileOf(BShedWall), k : 1.25, add : 8 },
			{ dst : tileOf(BMotherPanel), src : tileOf(BShipHull), k : 0.95, add : 0 },
			{ dst : tileOf(BMotherDark), src : tileOf(BShedWall), k : 0.6, add : 18 }, // gris oscuro como la pizarra profunda de Minecraft (antes se veia negro)
		];
		// blindaje amarillo y negro (para franjas de peligro): el mismo metal del casco, teñido
		var tints = [
			{ dst : tileOf(BMotherYellow), r : 1.0, g : 0.78, b : 0.08, k : 1.15, add : 40 },
			{ dst : tileOf(BMotherBlack), r : 1.0, g : 1.0, b : 1.04, k : 0.28, add : 6 },
		];
		var src = tileOf(BShipHull);
		for( t in tints ) {
			var sx = (src & 63) << 5, sy = (src >> 6) << 5;
			var dx = (t.dst & 63) << 5, dy = (t.dst >> 6) << 5;
			for( y in 0...32 )
				for( x in 0...32 ) {
					var c = px.get(sx + x, sy + y);
					var l = (((c >> 16) & 0xFF) * 0.3 + ((c >> 8) & 0xFF) * 0.59 + (c & 0xFF) * 0.11) * t.k + t.add;
					inline function ch( v : Float ) return Std.int(Math.max(0, Math.min(255, v)));
					px.set(dx + x, dy + y, 0xFF000000 | (ch(l * t.r) << 16) | (ch(l * t.g) << 8) | ch(l * t.b));
				}
		}
		// campo de fuerza de los hangares (añadido del port): deja pasar las naves pero no el vacio. Azul translucido con
		// rayos laser horizontales; las lineas son solo horizontales para que no se vean juntas de bloque
		var ft = tileOf(BMotherField);
		var fx0 = (ft & 63) << 5, fy0 = (ft >> 6) << 5;
		for( y in 0...32 )
			for( x in 0...32 ) {
				var c = switch( y & 7 ) {
					case 0: 0xC8B4F0FF;            // rayo
					case 1, 7: 0x7050C8FF;         // halo del rayo
					default: 0x302878E0;           // campo
				};
				px.set(fx0 + x, fy0 + y, c);
			}
		for( j in jobs ) {
			var sx = (j.src & 63) << 5, sy = (j.src >> 6) << 5;
			var dx = (j.dst & 63) << 5, dy = (j.dst >> 6) << 5;
			for( y in 0...32 )
				for( x in 0...32 ) {
					var c = px.get(sx + x, sy + y);
					var r = (c >> 16) & 0xFF, g = (c >> 8) & 0xFF, b = c & 0xFF;
					var l = Std.int(Math.min(255, (r * 0.3 + g * 0.59 + b * 0.11) * j.k + j.add));
					// un toque azulado, como el metal de las naves
					var lb = Std.int(Math.min(255, l * 1.06));
					px.set(dx + x, dy + y, 0xFF000000 | (l << 16) | (l << 8) | lb);
				}
		}
	}

	/** luminosidad del fondo (0x2D0D4C) y de las vetas (0x8B23D6) del cristal de la vitre teintee */
	static inline var GLASS_LO = 29.5;
	static inline var GLASS_HI = 86.;
	/** opacidad de las vitres de gema respecto a la teintee (mas claras: se ve a traves) y la de sus vetas, antes de esa escala */
	static inline var GEM_GLASS_ALPHA = 0.75;
	static inline var GEM_GLASS_STREAK = 230;

	/**
	 * Vitres blindees de gema (anadido del port): la vitre teintee (marco, brillos y vetas) con el cristal del color de la gema, del
	 * fondo (lo) a las vetas (hi), y mas transparente. El marco y los brillos blancos, iguales en la vitre blindee, no cambian.
	 */
	static function gemGlassTiles( px : AtlasPixels ) {
		inline function tileOf( k : BlockKind ) return Block.get(k).tlr;
		var tinted = tileOf(BShipGlassBlack), clear = tileOf(BShipGlass);
		var sx = (tinted & 63) << 5, sy = (tinted >> 6) << 5, cx = (clear & 63) << 5, cy = (clear >> 6) << 5;
		var gems = [
			{ dst : tileOf(BShipGlassRed), lo : 0xB0102A, hi : 0xFF6A80 },
			{ dst : tileOf(BShipGlassBlue), lo : 0x1848C0, hi : 0x7AB0FF },
			{ dst : tileOf(BShipGlassGreen), lo : 0x109030, hi : 0x70E890 },
			// rosa y no violeta: que no se confunda con la teintee
			{ dst : tileOf(BShipGlassPink), lo : 0xE0308C, hi : 0xFF9ACB },
		];
		for( t in gems ) {
			var dx = (t.dst & 63) << 5, dy = (t.dst >> 6) << 5;
			for( y in 0...32 )
				for( x in 0...32 ) {
					var c = px.get(sx + x, sy + y);
					if( c == px.get(cx + x, cy + y) ) {
						px.set(dx + x, dy + y, c);
						continue;
					}
					var l = ((c >> 16) & 0xFF) * 0.3 + ((c >> 8) & 0xFF) * 0.59 + (c & 0xFF) * 0.11;
					var f = Math.max(0, Math.min(1, (l - GLASS_LO) / (GLASS_HI - GLASS_LO)));
					inline function ch( s : Int ) return Std.int(((t.lo >> s) & 0xFF) * (1 - f) + ((t.hi >> s) & 0xFF) * f);
					var a = (c >>> 24) + (GEM_GLASS_STREAK - (c >>> 24)) * f;
					px.set(dx + x, dy + y, (Std.int(Math.min(255, a * GEM_GLASS_ALPHA)) << 24) | (ch(16) << 16) | (ch(8) << 8) | ch(0));
				}
		}
	}

	/** parchea el atlas recien leido del png; again: ya se asignaron las casillas de color (segunda vez), solo se repinta el atlas nuevo con las mismas casillas */
	public static function apply( px : AtlasPixels, again = false ) {
		motherTiles(px);
		gemGlassTiles(px);
		// el original empieza en 4095, que coincide con el valor "sin textura" (0xFFF) del mallador y dejaba invisible el primer bloque
		var lastTex = 4094;
		for( b in Block.all )
			for( f in b.flags )
				switch( f ) {
				case BFAlpha(alpha):
					if( b.hasFlag(BFLiquid) )
						alpha = switch( b.k ) {
							case BCascadeSource: 0.70;
							case BCascadeFall: 0.58;
							case BCascadeFall2: 0.46;
							case BCascadeFall3: 0.34;
							case BCascadeFall4: 0.22;
							default: LIQUID_ALPHA;
						};
					scaleTile(px, b, alpha);
				case BFColor(color, _):
					var use = false;
					if( b.tlr == 0xFFF || (again && b.tlr <= 4095 && b.tlr > 4000) ) use = true;
					if( b.tu == 0xFFF || (again && b.tu <= 4095 && b.tu > 4000) ) use = true;
					if( b.td == 0xFFF || (again && b.td <= 4095 && b.td > 4000) ) use = true;
					if( use ) {
						if( b.tlr == 0xFFF ) b.tlr = lastTex;
						if( b.tu == 0xFFF ) b.tu = lastTex;
						if( b.td == 0xFFF ) b.td = lastTex;
						fillTile(px, lastTex, 0xFF000000 | color);
						lastTex--;
					}
				default:
				}
	}
}
