/**
 * Sys del navegador (anadido del port, solo en port/web.hxml): lo que el juego pide a Sys, sin proceso ni consola. Los
 * argumentos salen de la URL (?--date=2026-12-24&--frametime) y solo en localhost: en el sitio no hay trucos por la URL.
 * El tiempo es el del navegador, los mensajes van a la consola y dormir no hace nada (no se puede parar la pagina).
 */
class Sys {

	static var argList : Array<String>;
	static var env : Map<String, String> = ["GALAXY55_DATA" => "/data"];

	public static function print( v : Dynamic ) : Void js.Browser.console.log(Std.string(v));

	public static function println( v : Dynamic ) : Void js.Browser.console.log(Std.string(v));

	public static function args() : Array<String> {
		if( argList == null ) {
			argList = [];
			// tambien en el worker (self.location es la del archivo del worker: su ?... lo pone WebMain)
			var loc : Dynamic = js.Lib.global.location;
			if( loc != null && (loc.hostname == "localhost" || loc.hostname == "127.0.0.1" || loc.hostname == "[::1]") ) {
				var q = new js.html.URLSearchParams(loc.search);
				q.forEach(function( v : String, k : String ) argList.push(v == "" ? k : k + "=" + v));
			}
		}
		return argList.copy();
	}

	public static function getEnv( s : String ) : String return env.get(s);

	public static function putEnv( s : String, v : Null<String> ) : Void {
		if( v == null ) env.remove(s) else env.set(s, v);
	}

	public static function environment() : Map<String, String> return env.copy();

	public static function sleep( seconds : Float ) : Void {}

	public static function setTimeLocale( loc : String ) : Bool return false;

	public static function getCwd() : String return "/";

	public static function setCwd( s : String ) : Void {}

	public static function systemName() : String return "Web";

	public static function command( cmd : String, ?args : Array<String> ) : Int return 1;

	/** no hay proceso que cerrar: corta lo que se esta haciendo (solo lo usan las pruebas y los errores fatales) */
	public static function exit( code : Int ) : Void throw new haxe.Exception("exit " + code);

	public static function time() : Float return Date.now().getTime() / 1000;

	public static function cpuTime() : Float return js.Lib.global.performance.now() / 1000;

	public static function executablePath() : String return "";

	public static function programPath() : String return "";

	public static function getChar( echo : Bool ) : Int return 0;

	public static function stdin() : haxe.io.Input throw new haxe.exceptions.NotImplementedException("no stdin in a browser");

	public static function stdout() : haxe.io.Output return new WebConsoleOutput(false);

	public static function stderr() : haxe.io.Output return new WebConsoleOutput(true);
}

/** salida a la consola del navegador, por lineas */
private class WebConsoleOutput extends haxe.io.Output {

	var error : Bool;
	var line = new StringBuf();

	public function new( error : Bool ) {
		this.error = error;
	}

	override public function writeByte( c : Int ) : Void {
		if( c == "\n".code ) flush() else line.addChar(c);
	}

	override public function writeString( s : String, ?encoding : haxe.io.Encoding ) : Void {
		var parts = s.split("\n");
		for( i in 0...parts.length ) {
			line.add(parts[i]);
			if( i < parts.length - 1 ) flush();
		}
	}

	override public function flush() : Void {
		var s = line.toString();
		line = new StringBuf();
		if( s == "" ) return;
		if( error ) js.Browser.console.error(s) else js.Browser.console.log(s);
	}

	override public function close() : Void flush();
}
