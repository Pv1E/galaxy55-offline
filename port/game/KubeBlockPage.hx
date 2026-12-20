import Common;
import Ui;
import IconMesh.Icons;
import KubeCore.KubeRecipe;
import KubeEditor.KButton;
import KubeEditor.KChoice;

/** un .kube de la carpeta, para los ingredientes: su nombre, sus nombres en cada idioma, su receta y su miniatura */
private typedef KubeFile = { path : String, name : String, names : Array<String>, recipe : KubeRecipe, thumb : h2d.Tile };

/**
 * Pagina Bloque del editor de kubes (anadido del port): lo que no es el dibujo. El nombre en cada idioma (vacio: el nombre
 * principal, el de la columna derecha), si se fabrica en el sintetizador (craftable) y su receta: las capas de abajo arriba, cada
 * una con su bloque (del juego o otro kube del editor) y su forma (uno solo, una linea, un cuadrado: las de CraftSchema), y
 * cuantos da. El ingrediente de la capa elegida se escoge con un clic en la lista de la izquierda (KubeEditor). Debajo, lo que
 * pasara en el juego: receta lista, ingrediente que falta (kube borrado: la receta no vale mientras falte), capas que no pueden ir
 * unas sobre otras (KubeRecipes.layout) o la misma disposicion que otra receta.
 */
class KubeBlockPage extends h2d.Object {

	static inline var X = 312;
	static inline var W = 576;
	static inline var ROW_Y = 286;
	static inline var ROW_H = 58;
	/** las formas de capa que se eligen, en orden: [forma, lado] */
	static var SHAPES = [[KubeCore.SINGLE, 1], [KubeCore.LINE, 2], [KubeCore.LINE, 3], [KubeCore.LINE, 4], [KubeCore.SQUARE, 2], [KubeCore.SQUARE, 3]];
	/** idiomas de los nombres, en el orden en que se ensenan: frances (el del juego original), ingles, espanol */
	static var LANG_ORDER = [2, 1, 0];

	var ed : KubeEditor;
	var atlas : h3d.mat.Texture;
	var inputs = new Array<h2d.TextInput>();
	var hints = new Array<h2d.Text>();
	var craftButton : KButton;
	var rows : h2d.Object;
	var addButton : KButton;
	var countChoice : KChoice;
	var status : h2d.Text;
	/** capa elegida: la que toma el ingrediente del proximo clic en la lista (-1 = ninguna: el clic anade una) */
	public var selected(default, null) = -1;
	var files = new Map<String, KubeFile>();

	public function new( parent : h2d.Object, ed : KubeEditor, atlas : h3d.mat.Texture ) {
		super(parent);
		this.ed = ed;
		this.atlas = atlas;
		var bg = new h2d.Graphics(this);
		Theme.rect(bg, X - 6, 60, W + 12, 644, Theme.PANEL, 0.9);

		Theme.text(this, Lang.t("kube.names"), 1.3, Theme.TEXT, X, 68);
		var hint = Theme.text(this, Lang.t("kube.names.hint"), 1.2, Theme.DIM, 0, 70);
		hint.x = X + W - hint.textWidth * hint.scaleX;
		for( r in 0...LANG_ORDER.length ) {
			var lang = LANG_ORDER[r], y = 92 + r * 34;
			Theme.rect(bg, X, y, W, 30, 0xFFFFFF, 0.05);
			Theme.text(this, Lang.LABELS[lang], 1.4, Theme.DIM, X + 10, y + 5);
			// el nombre principal, en gris, cuando la casilla esta vacia
			var h = Theme.text(this, "", 1.6, Theme.DISABLED, X + 130, y + 1);
			hints[lang] = h;
			var t = new h2d.TextInput(Theme.font, this);
			t.setScale(1.6);
			t.textColor = Theme.CYAN;
			t.x = X + 130;
			t.y = y + 1;
			t.inputWidth = Std.int((W - 140) / 1.6);
			Theme.joinMarks(t);
			KubeEditor.keepEsc(t);
			t.onChange = function() {
				var v = SafeText.cut(t.text, KubeData.NAME_MAX);
				if( v != t.text ) t.text = v;
				if( ed.kube.names[lang] != v ) {
					ed.kube.names[lang] = v;
					ed.markChanged();
				}
				refreshHints();
			};
			inputs[lang] = t;
		}

		craftButton = new KButton(this, Lang.t("kube.craftable"), W, 30, 1.4);
		craftButton.setPosition(X, 200);
		craftButton.onClick = function() {
			var k = ed.kube;
			k.craftable = !k.craftable;
			if( k.craftable && k.recipe == null ) k.recipe = { count : 1, layers : [] };
			ed.markChanged();
			refresh();
		};
		Theme.text(this, Lang.t("kube.recipe"), 1.3, Theme.TEXT, X, 246);
		// lo que da: el kube mismo, cuantos (bajo las capas, a la derecha del boton que anade una)
		countChoice = new KChoice(this, Lang.t("kube.recipe.count"), [for( i in 1...KubeCore.COUNT_MAX + 1 ) "" + i], 230, 28);
		countChoice.setPosition(X + W - 230, ROW_Y + KubeCore.LAYERS_MAX * ROW_H + 2);
		countChoice.onChange = function(i) {
			recipe().count = i + 1;
			ed.markChanged();
			refreshStatus();
		};
		rows = new h2d.Object(this);
		addButton = new KButton(this, Lang.t("kube.recipe.add"), 220, 28, 1.3);
		addButton.setPosition(X, ROW_Y + KubeCore.LAYERS_MAX * ROW_H + 2);
		addButton.onClick = function() {
			var r = recipe();
			if( r.layers.length >= KubeCore.LAYERS_MAX ) return;
			r.layers.push({ shape : KubeCore.SINGLE, size : 1, ref : "" });
			selected = r.layers.length - 1;
			ed.markChanged();
			refresh();
		};
		status = Theme.text(this, "", 1.25, Theme.TEXT, X, ROW_Y + KubeCore.LAYERS_MAX * ROW_H + 40);
		status.maxWidth = W / status.scaleX;
	}

	/** la receta del kube (una vacia si no tiene) */
	function recipe() : KubeRecipe {
		if( ed.kube.recipe == null ) ed.kube.recipe = { count : 1, layers : [] };
		return ed.kube.recipe;
	}

	/**
	 * se escribe en un nombre (el editor no toma las teclas de sus herramientas). Cambio del port: el campo con el foco, no un
	 * contador: h2d.TextInput llama a onFocus dos veces por clic y a onFocusLost una, y tras un clic el editor creia que se seguia
	 * escribiendo (sin herramientas, Ctrl+S ni Esc hasta volver a abrirlo)
	 */
	public function typing() {
		for( t in inputs ) if( t != null && t.hasFocus() ) return true;
		return false;
	}

	public function blurInputs() for( t in inputs ) t.blur();

	/** otro kube, o la pagina se vuelve a ensenar: los nombres, los kubes de la carpeta y la receta */
	public function setKube() {
		var k = ed.kube;
		for( i in 0...inputs.length ) inputs[i].text = k.names[i];
		var r = k.recipe;
		selected = r == null ? -1 : firstEmpty(r);
		reloadFiles();
		refresh();
	}

	/** la primera capa sin bloque, o la ultima */
	static function firstEmpty( r : KubeRecipe ) : Int {
		for( i in 0...r.layers.length ) if( r.layers[i].ref == "" ) return i;
		return r.layers.length - 1;
	}

	/** relee los .kube de la carpeta (sus nombres y miniaturas): al ensenar la pagina, al guardar o borrar un kube */
	public function reloadFiles() {
		files = new Map();
		for( p in KubeData.list() ) {
			var id = EditorKubes.idOf(p);
			if( files.exists(id) ) continue;
			var info = KubeData.peek(p);
			if( info == null ) continue;
			files.set(id, { path : p, name : info.name, names : info.names, recipe : info.recipe, thumb : info.thumb == null ? null : h2d.Tile.fromPixels(info.thumb) });
		}
	}

	/** el nombre principal ha cambiado: el de las casillas vacias */
	public function refreshHints() {
		for( i in 0...inputs.length ) {
			hints[i].text = ed.kube.name;
			hints[i].visible = inputs[i].text == "";
		}
	}

	public function refresh() {
		var k = ed.kube;
		refreshHints();
		craftButton.selected = k.craftable;
		var r = k.recipe;
		var n = r == null ? 0 : r.layers.length;
		if( selected >= n ) selected = n - 1;
		countChoice.set(r == null ? 0 : r.count - 1);
		addButton.visible = n < KubeCore.LAYERS_MAX;
		rows.removeChildren();
		for( i in 0...n ) drawRow(i, r.layers[i]);
		refreshStatus();
	}

	function drawRow( i : Int, l : KubeCore.KubeLayer ) {
		var row = new h2d.Object(rows);
		row.setPosition(X, ROW_Y + i * ROW_H);
		var g = new h2d.Graphics(row);
		var sel = i == selected;
		Theme.rect(g, 0, 0, W, ROW_H - 4, sel ? Theme.ACCENT : 0xFFFFFF, sel ? 0.18 : 0.05);
		if( sel ) Theme.rect(g, 0, 0, 3, ROW_H - 4, Theme.ACCENT);
		var it = new h2d.Interactive(W, ROW_H - 4, row);
		it.onClick = function(_) {
			selected = i;
			refresh();
		};
		Theme.text(row, "" + (i + 1), 1.8, sel ? Theme.ACCENT : Theme.DIM, 12, 12);
		drawFootprint(g, 36, 3, l);
		// el bloque: su icono y su nombre, o lo que falta
		var b = blockOf(l.ref), f = fileOf(l.ref);
		var label = "", color = Theme.TEXT;
		if( l.ref == "" ) {
			label = Lang.t("kube.recipe.pick");
			color = Theme.ACCENT;
			Theme.rect(g, 94, 3, 48, 48, 0xFFFFFF, 0.06);
		} else if( KubeCore.refKube(l.ref) != null ) {
			if( f == null ) {
				label = KubeCore.refKube(l.ref);
				color = Theme.DANGER;
				Theme.rect(g, 94, 3, 48, 48, Theme.DANGER, 0.2);
			} else {
				label = KubeCore.localName(f.name, f.names, Lang.cur);
				if( f.thumb != null ) {
					var bmp = new h2d.Bitmap(f.thumb, row);
					bmp.smooth = true;
					bmp.setScale(48 / f.thumb.width);
					bmp.setPosition(94, 3);
				}
			}
		} else if( b != null ) {
			label = b.getName();
			Icons.bitmap(row, b, 48, atlas).setPosition(94, 3);
		} else {
			label = l.ref;
			color = Theme.DANGER;
		}
		var t = Theme.text(row, label, 1.35, color, 150, 6);
		t.maxWidth = 220 / t.scaleX;
		var sub = KubeCore.refKube(l.ref) != null ? "kube : " + KubeCore.refKube(l.ref) : "";
		if( sub != "" ) Theme.text(row, sub, 1.1, Theme.DIM, 150, 30);
		var choice = new KChoice(row, "", [for( s in SHAPES ) shapeLabel(s[0], s[1])], 190, 26);
		choice.setPosition(W - 236, 14);
		choice.set(shapeIndex(l.shape, l.size));
		choice.onChange = function(c) {
			l.shape = SHAPES[c][0];
			l.size = SHAPES[c][1];
			selected = i;
			ed.markChanged();
			refresh();
		};
		var del = new KButton(row, "×", 34, 26, 1.6);
		del.setPosition(W - 40, 14);
		del.onClick = function() removeLayer(i);
	}

	function removeLayer( i : Int ) {
		recipe().layers.splice(i, 1);
		if( selected >= i && selected > 0 ) selected--;
		ed.markChanged();
		refresh();
	}

	/** las celdas que ocupa la capa (de 11 px, en un cuadro de 48): un bloque, una linea o un cuadrado */
	static function drawFootprint( g : h2d.Graphics, x : Float, y : Float, l : KubeCore.KubeLayer ) {
		var w = l.shape == KubeCore.SINGLE ? 1 : l.size, h = l.shape == KubeCore.SQUARE ? l.size : 1, c = 11;
		var ox = x + (48 - w * c) * 0.5, oy = y + (48 - h * c) * 0.5;
		for( cx in 0...w ) for( cy in 0...h ) Theme.rect(g, ox + cx * c, oy + cy * c, c - 2, c - 2, l.ref == "" ? Theme.DIM : Theme.CYAN, 0.8);
	}

	static function shapeLabel( shape : Int, size : Int ) : String {
		return switch( shape ) {
			case KubeCore.LINE: Lang.t("kube.recipe.line").split("%n%").join("" + size);
			case KubeCore.SQUARE: Lang.t("kube.recipe.square").split("%n%").join("" + size);
			default: Lang.t("kube.recipe.single");
		}
	}

	static function shapeIndex( shape : Int, size : Int ) : Int {
		for( i in 0...SHAPES.length ) if( SHAPES[i][0] == shape && SHAPES[i][1] == size ) return i;
		return 0;
	}

	/** el bloque del juego de un ingrediente (null si es un kube del editor o no vale) */
	static function blockOf( ref : String ) : Block {
		if( ref == "" || KubeCore.refKube(ref) != null ) return null;
		var k = try Type.createEnum(BlockKind, ref) catch( e : Dynamic ) null;
		var b = k == null ? null : Block.get(k);
		return KubeRecipes.ingredientOk(b) ? b : null;
	}

	/** el .kube de un ingrediente que es otro kube del editor (null si no esta en la carpeta) */
	function fileOf( ref : String ) : KubeFile {
		var id = KubeCore.refKube(ref);
		return id == null ? null : files.get(id);
	}

	/** nombre de un ingrediente para los textos */
	function refName( ref : String ) : String {
		var b = blockOf(ref), f = fileOf(ref);
		return b != null ? b.getName() : f != null ? KubeCore.localName(f.name, f.names, Lang.cur) : KubeCore.refKube(ref) != null ? KubeCore.refKube(ref) : ref;
	}

	// ---------------------------------------------------------------- lo que pasara en el juego

	function refreshStatus() {
		var k = ed.kube, r = k.recipe;
		// el texto va del color de lo mas grave: error, aviso, receta lista, ayuda
		var lines = [], order = [Theme.DIM, Theme.CYAN, Theme.ACCENT, Theme.DANGER], color = Theme.DIM;
		function add( s : String, c : Int ) {
			lines.push(s);
			if( order.indexOf(c) > order.indexOf(color) ) color = c;
		}
		if( r == null || r.layers.length == 0 ) add(Lang.t("kube.recipe.empty"), Theme.DIM);
		else {
			var ok = true;
			for( i in 0...r.layers.length ) {
				var l = r.layers[i], n = "" + (i + 1);
				if( l.ref == "" ) {
					add(Lang.t("kube.recipe.noblock").split("%n%").join(n), Theme.DANGER);
					ok = false;
				} else if( KubeCore.refKube(l.ref) != null && fileOf(l.ref) == null ) {
					add(Lang.t("kube.recipe.missing").split("%n%").join(n).split("%k%").join(KubeCore.refKube(l.ref)), Theme.DANGER);
					ok = false;
				} else if( KubeCore.refKube(l.ref) == null && blockOf(l.ref) == null ) {
					add(Lang.t("kube.recipe.badblock").split("%k%").join(l.ref), Theme.DANGER);
					ok = false;
				}
			}
			var lay = KubeRecipes.layout(r);
			if( lay.bad >= 0 ) {
				add(Lang.t("kube.recipe.cantgo").split("%n%").join("" + (lay.bad + 1)), Theme.DANGER);
				ok = false;
			}
			if( ok ) {
				var clash = gameClash(r, lay.cells);
				if( clash != null ) add(Lang.t("kube.recipe.clash").split("%k%").join(clash), Theme.ACCENT);
				var other = kubeClash(r);
				if( other != null ) add(Lang.t("kube.recipe.clashkube").split("%k%").join(other), Theme.ACCENT);
				var parts = [for( l in r.layers ) KubeCore.layerCount(l) + " × " + refName(l.ref)];
				add(Lang.t("kube.recipe.ok").split("%l%").join(parts.join(" + ")).split("%n%").join("" + r.count).split("%k%").join(k.localName()), Theme.CYAN);
			}
		}
		if( !k.craftable && r != null && r.layers.length > 0 ) add(Lang.t("kube.recipe.off"), Theme.ACCENT);
		status.text = lines.join("\n");
		status.textColor = color;
	}

	/** la receta del juego que tiene la misma disposicion (solo si todos sus bloques son del juego), o null: su resultado */
	static function gameClash( r : KubeRecipe, cells : Array<{ x : Int, y : Int, z : Int }> ) : String {
		var e = new CraftEngine();
		for( p in cells ) {
			var b = blockOf(r.layers[p.z].ref);
			if( b == null ) return null;
			e.add(b, p.x, p.y, p.z);
		}
		for( q in Data.CRAFT ) if( e.check(q) ) return Data.craftOut(q).getName();
		return null;
	}

	/** otro kube de la carpeta que se fabrica con la misma receta (mismas capas), o null: su nombre */
	function kubeClash( r : KubeRecipe ) : String {
		var mine = ed.kube.file == null ? null : EditorKubes.idOf(ed.kube.file);
		inline function same( a : KubeRecipe, b : KubeRecipe ) {
			var eq = a.layers.length == b.layers.length;
			if( eq ) for( i in 0...a.layers.length ) {
				var x = a.layers[i], y = b.layers[i];
				if( x.shape != y.shape || x.size != y.size || x.ref != y.ref ) eq = false;
			}
			return eq;
		}
		for( id in files.keys() ) {
			var f = files.get(id);
			if( id != mine && f.recipe != null && same(f.recipe, r) ) return KubeCore.localName(f.name, f.names, Lang.cur);
		}
		return null;
	}

	// ---------------------------------------------------------------- ingredientes (clic en la lista del editor)

	/** un bloque de la lista Kubes del juego: el ingrediente de la capa elegida (false y aviso si no puede ir en el sintetizador) */
	public function pickBlock( b : Block ) : Bool {
		var m = b.getMain();
		if( !KubeRecipes.ingredientOk(m) ) {
			ed.message(Lang.t("kube.recipe.badblock").split("%k%").join(KubeData.blockName(b)), true);
			return false;
		}
		return pick(Type.enumConstructor(m.k));
	}

	/** un kube de Mis kubes: el ingrediente de la capa elegida (no el kube que se edita) */
	public function pickKube( path : String ) : Bool {
		var id = EditorKubes.idOf(path);
		if( ed.kube.file != null && EditorKubes.idOf(ed.kube.file) == id ) {
			ed.message(Lang.t("kube.recipe.self"), true);
			return false;
		}
		if( !files.exists(id) ) reloadFiles();
		return pick(KubeCore.KUBE_REF + id);
	}

	function pick( ref : String ) : Bool {
		var r = recipe();
		if( selected < 0 || selected >= r.layers.length ) {
			if( r.layers.length >= KubeCore.LAYERS_MAX ) {
				ed.message(Lang.t("kube.recipe.full").split("%n%").join("" + KubeCore.LAYERS_MAX), true);
				return false;
			}
			r.layers.push({ shape : KubeCore.SINGLE, size : 1, ref : ref });
			selected = r.layers.length - 1;
		} else
			r.layers[selected].ref = ref;
		// la siguiente capa sin bloque queda elegida para el proximo clic
		var next = -1;
		for( i in 0...r.layers.length ) if( r.layers[i].ref == "" ) { next = i; break; }
		if( next >= 0 ) selected = next;
		ed.markChanged();
		refresh();
		return true;
	}

	// ---------------------------------------------------------------- pruebas (Dev)

	public function devSelect( i : Int ) {
		selected = i;
		refresh();
	}

	public function devAdd() addButton.onClick();

	public function devRemove( i : Int ) removeLayer(i);

	public function devShape( i : Int, shape : String, size : Int ) {
		var l = recipe().layers[i];
		l.shape = KubeCore.LAYER_SHAPES.indexOf(shape);
		l.size = l.shape == KubeCore.SINGLE ? 1 : size;
		ed.markChanged();
		refresh();
	}

	public function devCount( n : Int ) {
		recipe().count = n;
		ed.markChanged();
		refresh();
	}

	public function devCraftable() craftButton.onClick();

	public function devName( lang : String, s : String ) {
		var t = inputs[KubeCore.LANGS.indexOf(lang)];
		t.text = s;
		t.onChange();
	}

	public function devInfo() : String {
		var k = ed.kube, r = k.recipe;
		return "bloque: nombres " + [for( i in 0...KubeCore.LANGS.length ) KubeCore.LANGS[i] + "=" + k.names[i]].join(" ") + " craftable " + k.craftable
			+ " capa " + selected + " receta " + (r == null ? "-" : "x" + r.count + " " + [for( l in r.layers ) KubeCore.LAYER_SHAPES[l.shape] + l.size + ":" + (l.ref == "" ? "?" : l.ref)].join(" | "))
			+ " estado: " + StringTools.replace(status.text, "\n", " / ");
	}
}
