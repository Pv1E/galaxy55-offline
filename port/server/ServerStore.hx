import haxe.io.Bytes;
import ServerDb.PlanetRow;
import ServerDb.PlayerRow;

/**
 * Donde guarda el servidor (anadido del port, servidor de Eternaltwin): SQLite en HashLink (SqliteStore, el juego del anfitrion y
 * el servidor dedicado) o PostgreSQL en Node (PgStore). ServerDb lleva lo comun (tabla de nombres de los bloques, uids al azar,
 * cambios del terreno empaquetados) y le pide a esto las filas. Todo es sincrono: PgStore lo tiene todo en memoria y escribe
 * detras, en orden, transaccion a transaccion.
 */
interface ServerStore {
	function begin() : Void;
	function commit() : Void;
	function rollback() : Void;
	function close() : Void;

	function meta( k : String ) : Null<String>;
	function setMeta( k : String, v : String ) : Void;

	function findIdentity( kind : String, value : String ) : Null<String>;
	function addIdentity( kind : String, value : String, uid : String ) : Void;

	function insertPlayer( uid : String, pseudo : String, display : String, now : Float, pub : String ) : Void;
	function getPlayer( uid : String ) : Null<PlayerRow>;
	function pubOf( uid : String ) : Null<String>;
	function uidOfPub( pub : String ) : Null<String>;
	function setNames( uid : String, pseudo : String, display : String, now : Float ) : Void;
	function setRecord( uid : String, json : String ) : Void;
	function displayTaken( display : String, exceptUid : String ) : Bool;
	function uidOfDisplay( name : String ) : Null<String>;
	function playerCount() : Int;
	function playerUids() : Array<String>;
	/** todos los jugadores sin su partida: uid, nombre y ultima entrada (Administracion) */
	function playerInfos() : Array<{ uid : String, display : String, last : Float }>;

	function allPlanets() : Array<PlanetRow>;
	function getPlanet( gkey : String ) : Null<PlanetRow>;
	function putPlanet( p : PlanetRow ) : Void;
	function deletePlanet( gkey : String ) : Void;

	/** los trozos guardados de los cambios del terreno de un planeta, por orden de trozo */
	function editData( gkey : String ) : Array<Bytes>;
	function editKeys() : Array<{ gkey : String, chunk : Int }>;
	function editChunk( gkey : String, chunk : Int ) : Null<Bytes>;
	/** data null: se borra */
	function setEditChunk( gkey : String, chunk : Int, data : Null<Bytes> ) : Void;

	function loadChests( gkey : String ) : Map<String, String>;
	function saveChest( gkey : String, ckey : String, data : Null<String> ) : Void;
	function chestPlanets() : Array<String>;

	/** panneaux en bois con texto de un planeta (ServerSigns): clave "x,y,z" -> sus lineas en JSON */
	function loadSigns( gkey : String ) : Map<String, String>;
	/** data null: se borra */
	function saveSign( gkey : String, skey : String, data : Null<String> ) : Void;

	function loadLoot( gkey : String ) : Map<Int, String>;
	function saveLoot( gkey : String, id : Int, data : Null<String> ) : Void;
	function lootPlanets() : Array<String>;
}
