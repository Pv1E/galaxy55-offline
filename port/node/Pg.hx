import js.lib.Promise;

/** Lo que el servidor usa de node-postgres (paquete npm "pg") */
@:jsRequire("pg", "Pool")
extern class PgPool {
	function new( ?config : Dynamic );
	function connect() : Promise<PgClient>;
	function query( text : String, ?values : Array<Dynamic> ) : Promise<PgResult>;
	function end() : Promise<Dynamic>;
	function on( event : String, cb : Dynamic -> Void ) : Void;
}

extern class PgClient {
	function query( text : String, ?values : Array<Dynamic> ) : Promise<PgResult>;
	/** err: la conexion no vuelve al grupo (se cierra) */
	function release( ?err : Dynamic ) : Void;
}

/** lo que las paginas usan del grupo (WebStore, KubeGalleryStore): el PgGate que les deja solo una parte de sus conexiones */
typedef PgQueries = {
	function connect() : Promise<PgClient>;
	function query( text : String, ?values : Array<Dynamic> ) : Promise<PgResult>;
}

typedef PgResult = {
	var rows : Array<Dynamic>;
	var rowCount : Int;
}
