import js.node.Net;
import js.node.net.Server;
import js.node.net.Socket;

/**
 * El puerto TCP del servidor en Node: las conexiones llegan por eventos y esperan a que GameServer.accept las recoja (unas pocas
 * por vuelta, como en HashLink). Un puerto ocupado se sabe despues de abrirlo: onError.
 */
class NodeListener {

	var server : Server;
	var waiting = new Array<Socket>();
	var closed = false;
	/** sin recoger como mucho: las de mas se cierran enseguida (un aluvion de conexiones) */
	static inline var WAITING_MAX = 256;

	function new() {
	}

	public static function open( host : String, port : Int, onListening : Void -> Void, onError : Dynamic -> Void ) : NodeListener {
		var l = new NodeListener();
		l.server = Net.createServer(function( s : Socket ) {
			if( l.closed || l.waiting.length >= WAITING_MAX ) {
				s.destroy();
				return;
			}
			// errores antes de recogerla: sin manejador, Node pararia el proceso
			s.on("error", function( _ ) {});
			l.waiting.push(s);
		});
		l.server.on("error", onError);
		l.server.listen(port, host, onListening);
		return l;
	}

	/** la siguiente conexion llegada (null si no hay) */
	public function accept() : Null<NodeTransport> {
		while( waiting.length > 0 ) {
			var s = waiting.shift();
			if( s.destroyed ) continue;
			return new NodeTransport(s);
		}
		return null;
	}

	public function close() {
		closed = true;
		for( s in waiting ) s.destroy();
		waiting = [];
		server.close();
	}
}
