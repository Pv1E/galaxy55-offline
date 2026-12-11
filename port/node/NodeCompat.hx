#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;

/**
 * Lo que cambia de HashLink a Node (anadido del port, servidor de Eternaltwin): en HashLink un campo Int, Float o Bool sin valor
 * empieza en 0 o false (como en Flash, donde se escribio el juego); en JavaScript empieza en undefined, y el primer += da NaN (el
 * generador de planetas paraba en su primer paso: curPosition). `--macro NodeCompat.init()` les da su 0 o false a todos los
 * campos del juego (no a los de la libreria estandar ni a los externos), como en HashLink.
 */
class NodeCompat {

	public static function init() {
		haxe.macro.Compiler.addGlobalMetadata("", "@:build(NodeCompat.zeroFields())", true, true, false);
	}

	public static function zeroFields() : Array<Field> {
		var ref = Context.getLocalClass();
		if( ref == null ) return null;
		var c = ref.get();
		if( c.isExtern || c.isInterface || isStd(c.pos) ) return null;
		var fields = Context.getBuildFields();
		for( f in fields ) {
			switch( f.kind ) {
			case FFun(fn) if( fn.expr != null ):
				fn.expr = intMath(fn.expr);
			case FVar(t, e) if( e != null ):
				f.kind = FVar(t, intMath(e));
			case FProp(get, set, t, e) if( e != null ):
				f.kind = FProp(get, set, t, intMath(e));
			default:
			}
			if( f.access != null && (f.access.indexOf(AFinal) >= 0 || f.access.indexOf(AInline) >= 0) ) continue;
			switch( f.kind ) {
			case FVar(t, null) if( t != null ):
				var e = zeroOf(t, f.pos);
				if( e != null ) f.kind = FVar(t, e);
			case FProp(get, set, t, null) if( t != null && hasStorage(f, get, set) ):
				var e = zeroOf(t, f.pos);
				if( e != null ) f.kind = FProp(get, set, t, e);
			default:
			}
		}
		return fields;
	}

	/**
	 * Math.ceil, floor y round dan un Int de verdad, como en HashLink ((int)ceil(d), (int)floor(d), (int)floor(d + 0.5)): en
	 * JavaScript daban -0 (Math.ceil(-0.3)), y 1 / -0 es -Infinity donde HashLink tiene +Infinity (Generator.line: los troncos de
	 * los arboles del bosque acido salian por otro lado); y Math.round(0.49999999999999994) daba 0 donde HashLink da 1
	 */
	static function intMath( e : Expr ) : Expr {
		return switch( e.expr ) {
		// navegador (-D web): un Vector de Int, Float o Bool empieza a 0 o false como en HashLink (en JavaScript es un Array de
		// undefined); solo cuando el tipo esta escrito, new Vector<Int>(n): los demas casos ya se rellenan antes de leerse
		case ENew(tp, [n]) if( Context.defined("web") && tp.name == "Vector" && tp.params != null && tp.params.length == 1 ):
			var zero = switch( tp.params[0] ) {
				case TPType(TPath({ pack : [], name : "Int" })): macro 0;
				case TPType(TPath({ pack : [], name : "Float" })): macro 0.;
				case TPType(TPath({ pack : [], name : "Bool" })): macro false;
				default: null;
			}
			var made = { expr : ENew(tp, [intMath(n)]), pos : e.pos };
			if( zero == null ) made else macro @:pos(e.pos) {
				var __zv = $made;
				for( __zi in 0...__zv.length ) __zv[__zi] = $zero;
				__zv;
			}
		case ECall({ expr : EField({ expr : EConst(CIdent("Math")) }, name, _) }, [a]) if( name == "ceil" || name == "floor" ):
			var arg = intMath(a);
			var call = { expr : ECall({ expr : EField(macro Math, name), pos : e.pos }, [arg]), pos : e.pos };
			macro @:pos(e.pos) ($call | 0);
		case ECall({ expr : EField({ expr : EConst(CIdent("Math")) }, "round", _) }, [a]):
			var arg = intMath(a);
			macro @:pos(e.pos) (Math.floor($arg + 0.5) | 0);
		default:
			haxe.macro.ExprTools.map(e, intMath);
		}
	}

	static function isStd( pos : haxe.macro.Expr.Position ) : Bool {
		var file = StringTools.replace(Context.getPosInfos(pos).file, "\\", "/");
		if( file.indexOf("/std/") >= 0 || file.indexOf("/hxnodejs/") >= 0 ) return true;
		// navegador: Heaps, format y la capa del navegador van como son (sus campos ya empiezan como deben en JavaScript)
		return Context.defined("web") && (file.indexOf("/haxelib/") >= 0 || file.indexOf("/heaps/") >= 0 || file.indexOf("port/web/") >= 0);
	}

	/** una propiedad con campo de verdad (default o null en un lado, o @:isVar) */
	static function hasStorage( f : Field, get : String, set : String ) : Bool {
		if( f.meta != null ) for( m in f.meta ) if( m.name == ":isVar" ) return true;
		return get == "default" || get == "null" || set == "default" || set == "null";
	}

	static function zeroOf( t : ComplexType, pos : Position ) : Null<Expr> {
		switch( t ) {
		case TPath({ pack : [], name : "Int", params : [] }), TPath({ pack : [], name : "UInt", params : [] }):
			return macro @:pos(pos) 0;
		case TPath({ pack : [], name : "Float", params : [] }):
			return macro @:pos(pos) 0.;
		case TPath({ pack : [], name : "Bool", params : [] }):
			return macro @:pos(pos) false;
		case TPath({ pack : [], name : "Null" }), TPath({ pack : [], name : "Dynamic" }), TFunction(_), TAnonymous(_):
			return null;
		default:
		}
		var ty = try Context.resolveType(t, pos) catch( e : Dynamic ) null;
		if( ty == null ) return null;
		return switch( baseOf(ty, 0) ) {
		case "Int": macro @:pos(pos) cast 0;
		case "Float": macro @:pos(pos) cast 0.;
		case "Bool": macro @:pos(pos) cast false;
		default: null;
		}
	}

	/** Int, Float o Bool bajo los typedefs y los abstracts (un enum abstract sobre Int); null si es otra cosa o Null<T> */
	static function baseOf( t : Type, depth : Int ) : Null<String> {
		if( depth > 10 ) return null;
		return switch( t ) {
		case TLazy(f): baseOf(f(), depth + 1);
		case TType(r, params):
			var d = r.get();
			if( d.pack.length == 0 && d.name == "Null" ) null else baseOf(Context.follow(t, true), depth + 1);
		case TAbstract(r, params):
			var a = r.get();
			if( a.pack.length == 0 ) switch( a.name ) {
				case "Int", "UInt": return "Int";
				case "Float": return "Float";
				case "Bool": return "Bool";
				case "Null": return null;
				default:
			}
			if( a.meta.has(":coreType") ) null else baseOf(a.type, depth + 1);
		default: null;
		}
	}
}
#end
