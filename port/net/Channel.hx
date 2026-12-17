import haxe.io.Bytes;

/**
 * Tramas del multijugador sobre un Transport (anadido del port): longitud (varint) y contenido. Tras el saludo (setKeys) cada
 * trama va cifrada y firmada con secretbox (XSalsa20-Poly1305), una clave por sentido y un contador por trama como nonce: una
 * trama cambiada, repetida o fuera de orden no se abre y cierra la conexion.
 */
class Channel {

	/** mensaje mas grande que se acepta (antes de cifrar); SPlanetData puede ir mas alla (Msg.PLANET_FRAME) */
	public static inline var MAX_FRAME = 4 << 20;
	/** antes de entrar (saludo, CLogin): los mensajes son de unos cientos de bytes */
	public static inline var HELLO_FRAME = 4 << 10;

	public var transport(default, null) : Transport;
	/**
	 * trama mas grande que se acepta al recibir (sin la etiqueta del cifrado). Pequena hasta entrar (cambio del port: una conexion
	 * que aun no ha dicho quien es no hace guardar 4 MiB al otro lado); la sube quien la usa (GameServer.login, NetClient)
	 */
	public var maxIn = HELLO_FRAME;
	/**
	 * bytes que se abren por segundo como mucho (anadido del port; null = sin limite): el servidor con cada jugador (GameServer).
	 * Se mira con la trama entera, antes de descifrarla: la que no cabe espera en el tampon y no se lee mas del transporte hasta
	 * tomarla (el otro lado espera). Su rafaga tiene que caber la trama mas grande (maxIn + Nacl.TAG). Sin el, un cliente hacia
	 * descifrar todas las tramas de 1 MiB que mandaba antes de que nada lo limitara
	 */
	public var inRate : Handshake.TokenBucket;
	/** una trama entera espera su turno (inRate) */
	var held = false;
	var inBuf = Bytes.alloc(1 << 12);
	/** lo llegado y aun sin leer va de inPos a inLen (se lee avanzando inPos: mover el resto tras cada trama era cuadratico) */
	var inPos = 0;
	var inLen = 0;
	var sendKey : Bytes;
	var recvKey : Bytes;
	var sendCtr = 0;
	var recvCtr = 0;
	var header = Bytes.alloc(5);
	/** buffers de trabajo del cifrado y nonces, reutilizados en cada trama (cambio del port: antes ~12 buffers nuevos por trama) */
	var box = new Nacl.SecretBox();
	var sendNonce = zeroNonce();
	var recvNonce = zeroNonce();
	public var bytesIn(default, null) = 0;
	public var bytesOut(default, null) = 0;
	public var encrypted(get, never) : Bool;

	public function new( t : Transport ) {
		transport = t;
	}

	inline function get_encrypted() return sendKey != null;

	public function setKeys( send : Bytes, recv : Bytes ) {
		sendKey = send;
		recvKey = recv;
		sendCtr = 0;
		recvCtr = 0;
	}

	static function zeroNonce() : Bytes {
		var n = Bytes.alloc(Nacl.NONCE);
		n.fill(0, Nacl.NONCE, 0);
		return n;
	}

	/** el nonce de la trama ctr (los 20 bytes de despues siguen a cero) */
	static inline function nonce( n : Bytes, ctr : Int ) : Bytes {
		n.setInt32(0, ctr);
		return n;
	}

	/**
	 * el contador de 32 bits va a dar la vuelta (2^32 tramas en un sentido): un nonce repetido con la misma clave descubriria los
	 * mensajes, asi que se cierra antes (el ultimo valor, -1, no se usa). Teorico: semanas de conexion seguida como poco
	 */
	static inline function exhausted( ctr : Int ) return ctr == -1;

	/** false si el mensaje pasa de max (no se manda nada: quien llama corta la conexion, antes se lanzaba en medio del juego) */
	public function send( msg : Bytes, max = MAX_FRAME ) : Bool {
		if( transport.closed ) return true;
		if( msg.length > max ) return false;
		if( sendKey != null && exhausted(sendCtr) ) {
			close("too many frames (nonce counter)");
			return true;
		}
		var payload = sendKey == null ? msg : box.seal(msg, nonce(sendNonce, sendCtr++), sendKey);
		var n = payload.length, h = 0;
		while( n >= 0x80 ) {
			header.set(h++, (n & 0x7F) | 0x80);
			n >>>= 7;
		}
		header.set(h++, n);
		transport.send(header.sub(0, h));
		transport.send(payload);
		bytesOut += h + payload.length;
		return true;
	}

	/** el siguiente mensaje completo llegado (null si no hay); cierra la conexion si algo no cuadra */
	public function receive() : Null<Bytes> {
		// cerrada, se siguen dando las tramas ya llegadas (el aviso de cierre del servidor llega justo antes del cierre). Con una
		// trama que espera su turno (inRate), o con una trama entera ya en el tampon, lo que sigue se queda en el transporte (cambio
		// del port: antes se leia mas en cada llamada y el tampon guardaba todo lo que el otro lado mandaba de golpe)
		var b = transport.closed || held || inLen - inPos >= maxIn + Nacl.TAG + 5 ? null : transport.read();
		if( b != null ) {
			bytesIn += b.length;
			if( inLen + b.length > inBuf.length ) {
				// sitio: lo ya leido del principio se aprovecha; si no basta, un tampon mayor
				var live = inLen - inPos;
				if( live + b.length > inBuf.length ) {
					var nb = Bytes.alloc(Std.int(Math.max(inBuf.length * 2, live + b.length)));
					nb.blit(0, inBuf, inPos, live);
					inBuf = nb;
				} else inBuf.blit(0, inBuf, inPos, live);
				inPos = 0;
				inLen = live;
			}
			inBuf.blit(inLen, b, 0, b.length);
			inLen += b.length;
		}
		if( inPos >= inLen ) {
			inPos = inLen = 0;
			return null;
		}
		var n = 0, shift = 0, p = inPos;
		while( true ) {
			if( p >= inLen ) return null;
			var c = inBuf.get(p++);
			n |= (c & 0x7F) << shift;
			if( c & 0x80 == 0 ) break;
			shift += 7;
			if( shift > 28 ) {
				drop("invalid frame length");
				return null;
			}
		}
		var limit = maxIn + (recvKey != null ? Nacl.TAG : 0);
		if( n > limit || n < 0 ) {
			drop("frame too large (" + n + ")");
			return null;
		}
		if( inLen - p < n ) return null;
		if( inRate != null && !inRate.take(n) ) {
			held = true;
			return null;
		}
		held = false;
		var payload = inBuf.sub(p, n);
		inPos = p + n;
		if( inPos >= inLen ) inPos = inLen = 0;
		if( recvKey == null ) return payload;
		if( exhausted(recvCtr) ) {
			inLen = 0;
			transport.close("too many frames (nonce counter)");
			return null;
		}
		var msg = box.open(payload, 0, payload.length, nonce(recvNonce, recvCtr++), recvKey);
		if( msg == null ) {
			drop("frame tampered with or out of order");
			return null;
		}
		return msg;
	}

	/** algo no cuadra: se olvida lo llegado (y su tampon) y se cierra */
	function drop( why : String ) {
		inPos = inLen = 0;
		inBuf = Bytes.alloc(16);
		transport.close(why);
	}

	public function flush() transport.flush();

	public function close( reason : String ) {
		transport.flush();
		transport.close(reason);
	}
}
