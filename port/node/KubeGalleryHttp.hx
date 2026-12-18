import js.lib.Promise;
import js.node.buffer.Buffer;
import js.node.http.IncomingMessage;
import js.node.http.ServerResponse;
import KubeGalleryStore;
import WebStore;

/**
 * Las peticiones de la galeria de kubes (anadido del port), en /api/kubes:
 * - GET /api/kubes?view=latest|random|popular&offset=n&q=texto: los kubes validados (pagina /kubes; q: buscar en su nombre y en el del
 *   autor); GET /api/kubes/<id>/image: su imagen;
 *   GET /api/kubes/<id>/model: su forma y las caras que dibuja, para la vista 3D de la pagina (kubeview.js; el staff ve las mismas
 *   en GET /api/kubes/staff/<id>/<cur|old>.model antes de validar); POST y DELETE
 *   /api/kubes/<id>/like: el like de la cuenta (uno por cuenta, no a los suyos).
 * - GET /api/kubes/mine: lo que la cuenta ha mandado (el editor ensena su estado); POST /api/kubes/mine/<archivo>: manda un kube
 *   del editor ({ charter: true, desc, kube, image, back }: la descripcion y, en base64, el .kube, su imagen y la del otro lado y
 *   de abajo, para el staff); DELETE /api/kubes/mine/<archivo>: lo retira de la pagina. Un jugador no puede mandar un bloque del juego
 *   tal cual ni un kube con el nombre de algo del juego (KubeOriginality), ni mas de DAILY kubes al dia; el staff si.
 * - Staff (GALAXY55_OPERATORS), comprobado aqui en cada peticion: GET /api/kubes/staff.js, la pagina de moderacion (solo se le
 *   manda a el: no esta entre los archivos del sitio); GET /api/kubes/staff?list=pending|refused|online|withdrawn&q=texto; GET
 *   /api/kubes/staff/<id>/<cur|old>.<png|kube> y <cur|old>-back.png (el otro lado y abajo); POST /api/kubes/staff/<id> { action: approve|refuse|unrefuse|impl, version, impl };
 *   POST /api/kubes/staff/<id> { action: delete, version }: borra de la base un kube retirado o rechazado (nada se borra solo).
 */
@:access(NodeHttp)
class KubeGalleryHttp {

	/** el archivo de un kube en el editor del jugador (EditorKubes.idOf, KubeCore.ID_MAX) */
	static var FILE = ~/^[a-z0-9_.\-]{1,40}$/;
	static var ID = ~/^[1-9][0-9]{0,8}$/;
	/** el cuerpo de un envio: el .kube y la imagen en base64 */
	static inline var MAX_BODY = 1200 << 10;

	var http : NodeHttp;
	var store : KubeGalleryStore;
	var isOperator : String -> Bool;
	/** los kubes del servidor: sus nombres ya estan en el juego */
	var serverKubes : Void -> Array<KubeCore.NetKube>;

	public function new( http : NodeHttp, store : KubeGalleryStore, isOperator : String -> Bool, serverKubes : Void -> Array<KubeCore.NetKube> ) {
		this.http = http;
		this.store = store;
		this.isOperator = isOperator;
		this.serverKubes = serverKubes;
	}

	static inline function sendJson( res : ServerResponse, code : Int, o : Dynamic ) NodeHttp.sendJson(res, code, o);

	static inline function sendError( res : ServerResponse, code : Int, error : String, message : String, ?extra : Dynamic ) NodeHttp.sendError(res, code, error, message, extra);

	static function notFound( res : ServerResponse ) {
		sendError(res, 404, "not_found", "unknown endpoint");
		return null;
	}

	static function offsetOf( query : Map<String, String> ) : Int {
		var o = Std.parseInt(query.get("offset"));
		return o == null || o < 0 ? 0 : Std.int(Math.min(o, 100000));
	}

	/** path: lo que sigue a /api/kubes ("", "/12/image", "/mine/roca"...) */
	public function route( req : IncomingMessage, res : ServerResponse, method : String, path : String, query : String ) : Null<Promise<Dynamic>> {
		var parts = path.split("/");
		parts.shift();
		var q = NodeHttp.queryParams(query);
		if( path == "" ) {
			if( !http.allow(res, method, ["GET"]) ) return null;
			var view = q.get("view");
			if( view != "random" && view != "popular" ) view = "latest";
			return http.sessionOf(req).then(function( s : WebSession ) {
				return store.list(view, offsetOf(q), s == null ? null : s.etwinId, q.get("q"));
			}).then(function( r ) {
				sendJson(res, 200, { view : view, kubes : r.kubes, more : r.more });
				return null;
			});
		}
		switch( parts[0] ) {
			case "mine": return mine(req, res, method, parts);
			case "staff.js": return staffScript(req, res, method, parts);
			case "staff": return staff(req, res, method, parts, q);
			default:
		}
		if( parts.length != 2 || !ID.match(parts[0]) ) return notFound(res);
		var id = Std.parseInt(parts[0]);
		switch( parts[1] ) {
			case "image":
				if( !http.allow(res, method, ["GET"]) ) return null;
				return store.publicFile(id, "image").then(function( png : Null<Buffer> ) {
					if( png == null ) sendError(res, 404, "not_found", "no such kube");
					else sendImage(res, png, false);
					return null;
				});
			case "model":
				if( !http.allow(res, method, ["GET"]) ) return null;
				return store.publicFile(id, "data").then(function( data : Null<Buffer> ) {
					var k = data == null ? null : readKube(data, "kube" + id);
					if( k == null ) sendError(res, 404, "not_found", "no such kube");
					else sendModel(res, k);
					return null;
				});
			case "like":
				if( !http.allow(res, method, ["POST", "DELETE"]) ) return null;
				return http.withSession(req, res, s -> store.like(id, s.etwinId, method == "POST").then(function( likes : Null<Int> ) {
					if( likes == null ) sendError(res, 403, "cannot_like", "this kube cannot be liked");
					else sendJson(res, 200, { likes : likes, liked : method == "POST" });
					return null;
				}));
			default:
				return notFound(res);
		}
	}

	static function sendImage( res : ServerResponse, png : Buffer, staff : Bool ) {
		res.statusCode = 200;
		res.setHeader("Content-Type", "image/png");
		res.setHeader("Content-Length", Std.string(png.length));
		res.setHeader("X-Content-Type-Options", "nosniff");
		// la direccion lleva la version (?v=): una version nueva es otra direccion. La del staff no se guarda
		res.setHeader("Cache-Control", staff ? "no-store" : "public, max-age=3600");
		res.end(png);
	}

	/**
	 * Lo que dibuja la vista 3D de la pagina (KubeView, como la vista previa del editor): la forma, el render, la caja, la luz y las
	 * caras (en base64, como en KubeCore.NetKube). Ni el .kube ni su receta: descargarlo es cosa del staff. Solo las caras que la
	 * forma dibuja (used), las que el staff ha visto al validar (staff: la pagina de moderacion, sin cache); las demas van vacias
	 */
	static function sendModel( res : ServerResponse, k : KubeCore.NetKube, staff = false ) {
		var used = KubeCore.SHAPES[k.shape].faces;
		var faces = haxe.io.Bytes.alloc(k.faces.length);
		for( f in used ) faces.blit(f * KubeCore.FACE_BYTES, k.faces, f * KubeCore.FACE_BYTES, KubeCore.FACE_BYTES);
		var body = Buffer.from(haxe.Json.stringify({ shape : k.shape, render : k.render, box : k.box, light : k.light, reach : k.reach,
			faces : haxe.crypto.Base64.encode(faces), used : used }));
		res.statusCode = 200;
		res.setHeader("Content-Type", "application/json; charset=utf-8");
		res.setHeader("Content-Length", Std.string(body.length));
		// como la imagen: la direccion lleva la version (?v=). La del staff no se guarda
		if( staff ) NodeHttp.noStore(res);
		else res.setHeader("Cache-Control", "public, max-age=3600");
		res.end(body);
	}

	// ---------------------------------------------------------------- el jugador

	function mine( req : IncomingMessage, res : ServerResponse, method : String, parts : Array<String> ) : Null<Promise<Dynamic>> {
		if( parts.length == 1 ) {
			if( !http.allow(res, method, ["GET"]) ) return null;
			return http.withSession(req, res, s -> store.mine(s.etwinId).then(function( r ) {
				sendJson(res, 200, { kubes : r.kubes, today : r.today, limit : KubeGalleryStore.DAILY });
				return null;
			}));
		}
		if( parts.length != 2 || !FILE.match(parts[1]) ) return notFound(res);
		var file = parts[1];
		if( !http.allow(res, method, ["POST", "DELETE"]) ) return null;
		if( method == "DELETE" )
			return http.withSession(req, res, s -> store.withdraw(s.etwinId, file).then(function( ok : Bool ) {
				if( !ok ) sendError(res, 404, "not_found", "this kube was never sent");
				else {
					res.statusCode = 204;
					NodeHttp.noStore(res);
					res.end();
				}
				return null;
			}), true);
		var length = Std.parseInt(req.headers.get("content-length"));
		if( length != null && length > MAX_BODY ) {
			tooLarge(res);
			return null;
		}
		return http.withSession(req, res, s -> NodeHttp.readBody(req, MAX_BODY).then(function( body : Null<Buffer> ) : Promise<Dynamic> {
			if( body == null ) {
				tooLarge(res);
				return Promise.resolve(null);
			}
			var o : Dynamic = try haxe.Json.parse(body.toString()) catch( e : Dynamic ) null;
			if( o == null || !Std.isOfType(o.kube, String) || !Std.isOfType(o.image, String) ) {
				sendError(res, 400, "bad_request", "expected { charter, kube, image }");
				return Promise.resolve(null);
			}
			// la charte de la galerie, aceptada en el editor antes de mandar
			if( o.charter != true ) {
				sendError(res, 400, "charter", "the gallery charter must be accepted");
				return Promise.resolve(null);
			}
			var data = Buffer.from((o.kube : String), "base64"), image = Buffer.from((o.image : String), "base64");
			// la vista del otro lado y de abajo (un juego de antes no la manda)
			var back = Std.isOfType(o.back, String) ? Buffer.from((o.back : String), "base64") : null;
			if( data.length > KubeGalleryStore.MAX_KUBE || image.length > KubeGalleryStore.MAX_IMAGE || (back != null && back.length > KubeGalleryStore.MAX_IMAGE) ) {
				tooLarge(res);
				return Promise.resolve(null);
			}
			var k = readKube(data, file);
			if( k == null ) {
				sendError(res, 400, "invalid_kube", "not a kube from the editor");
				return Promise.resolve(null);
			}
			if( !validImage(image) || (back != null && !validImage(back)) ) {
				sendError(res, 400, "invalid_image", "the preview must be a PNG of " + KubeGalleryStore.IMAGE_SIDE + " px at most");
				return Promise.resolve(null);
			}
			var author = NodeHttp.accountName(s.name);
			// una linea, sin caracteres de control (los saltos de linea pasan a espacios)
			var desc = Std.isOfType(o.desc, String) ? SafeText.clean(o.desc, KubeGalleryStore.MAX_DESC) : "";
			var staff = isOperator(s.etwinId);
			// un kube de la galeria es original: ni un bloque del juego tal cual, ni el nombre de algo del juego (el staff si puede)
			if( !staff && KubeOriginality.isCopy(k) ) {
				sendError(res, 400, "not_original", "this kube is a block of the game: it must be original");
				return Promise.resolve(null);
			}
			return (staff ? Promise.resolve(null) : store.sentName(s.etwinId, file)).then(function( sent : Null<String> ) : Promise<Null<GallerySendResult>> {
				// el nombre ya mandado sigue valiendo (lo que el staff anade al juego desde la galeria toma su nombre)
				if( !staff && k.name != sent && KubeOriginality.nameTaken(k, serverKubes()) ) {
					sendError(res, 400, "name_taken", "this name is already in the game");
					return Promise.resolve(null);
				}
				return store.send(s.etwinId, author, file, k.name, desc, data, image, back, staff);
			}).then(function( r : Null<GallerySendResult> ) {
				if( r == null ) return null;
				switch( r ) {
					case Sent(m):
						http.log("web: " + SafeText.clean(author, 64) + " sent the kube " + file + " to the gallery (" + m.id + ")");
						sendJson(res, 200, { kube : m, changed : true });
					case Unchanged(m):
						sendJson(res, 200, { kube : m, changed : false });
					case DailyLimit(max):
						sendError(res, 429, "daily_limit", "at most " + max + " kubes a day", { limit : max });
				}
				return null;
			});
		}), true);
	}

	static function tooLarge( res : ServerResponse ) {
		res.setHeader("Connection", "close");
		sendError(res, 413, "too_large", "a kube is at most " + KubeGalleryStore.MAX_KUBE + " bytes", { maxKube : KubeGalleryStore.MAX_KUBE });
	}

	/**
	 * el .kube mandado, leido como los de la carpeta del servidor (KubeCore.fromKubeFile): pocos archivos, sin data descriptor, y nada
	 * descomprimido mas alla de lo que dicen el zip y los png (se para ahi). null si no es un kube del editor
	 */
	static function readKube( data : Buffer, file : String ) : Null<KubeCore.NetKube> {
		if( data.length == 0 ) return null;
		return KubeCore.fromKubeFile(data.hxToBytes(), file);
	}

	/** la imagen del kube (la vista previa del editor): un PNG de 16 a IMAGE_SIDE px que se lee entero, con tope (KubeCore.readPng) */
	static function validImage( data : Buffer ) : Bool {
		if( data.length < 8 ) return false;
		try {
			KubeCore.readPng(data.hxToBytes(), 16, KubeGalleryStore.IMAGE_SIDE);
			return true;
		} catch( e : Dynamic ) {
			return false;
		}
	}

	// ---------------------------------------------------------------- staff

	/** f solo para el staff (GALAXY55_OPERATORS); a los demas, 404: el staff no se nota desde fuera */
	function withStaff( req : IncomingMessage, res : ServerResponse, f : WebSession -> Promise<Dynamic> ) : Promise<Dynamic> {
		return http.sessionOf(req).then(function( s : WebSession ) : Promise<Dynamic> {
			if( s == null || !isOperator(s.etwinId) ) {
				notFound(res);
				return Promise.resolve(null);
			}
			return f(s);
		});
	}

	function staffScript( req : IncomingMessage, res : ServerResponse, method : String, parts : Array<String> ) : Null<Promise<Dynamic>> {
		if( parts.length != 1 ) return notFound(res);
		if( !http.allow(res, method, ["GET"]) ) return null;
		return withStaff(req, res, function( _ ) {
			var js = Buffer.from(haxe.Resource.getString("kubes-staff.js"));
			res.statusCode = 200;
			res.setHeader("Content-Type", "text/javascript; charset=utf-8");
			res.setHeader("Content-Length", Std.string(js.length));
			NodeHttp.noStore(res);
			res.end(js);
			return Promise.resolve(null);
		});
	}

	/**
	 * las imagenes de una version las hace el editor del jugador, aparte del .kube: .model son las caras del propio .kube (lo que
	 * ensenan la vista 3D de la pagina y el juego), que el staff ve antes de validar
	 */
	static var VERSION_FILE = ~/^(cur|old)(\.kube|\.png|-back\.png|\.model)$/;

	function staff( req : IncomingMessage, res : ServerResponse, method : String, parts : Array<String>, q : Map<String, String> ) : Null<Promise<Dynamic>> {
		if( parts.length == 1 ) {
			if( !http.allow(res, method, ["GET"]) ) return null;
			var list = q.get("list");
			if( ["refused", "online", "withdrawn"].indexOf(list) < 0 ) list = "pending";
			return withStaff(req, res, _ -> store.staffList(list, offsetOf(q), q.get("q")).then(function( r ) {
				sendJson(res, 200, { list : list, kubes : r.kubes, more : r.more, counts : r.counts, impls : KubeGalleryStore.IMPLS });
				return null;
			}));
		}
		if( parts.length < 2 || parts.length > 3 || !ID.match(parts[1]) ) return notFound(res);
		var id = Std.parseInt(parts[1]);
		if( parts.length == 3 ) {
			if( !VERSION_FILE.match(parts[2]) ) return notFound(res);
			if( !http.allow(res, method, ["GET"]) ) return null;
			var which = VERSION_FILE.matched(1), ext = VERSION_FILE.matched(2);
			return withStaff(req, res, _ -> store.staffVersion(id, which).then(function( v ) {
				if( v == null ) {
					sendError(res, 404, "not_found", "no such version");
					return null;
				}
				if( ext == ".png" ) {
					sendImage(res, v.image, true);
					return null;
				}
				if( ext == "-back.png" ) {
					if( v.back == null ) sendError(res, 404, "not_found", "no back view for this version");
					else sendImage(res, v.back, true);
					return null;
				}
				if( ext == ".model" ) {
					var k = readKube(v.data, v.file);
					if( k == null ) sendError(res, 404, "not_found", "this version is not a readable kube");
					else sendModel(res, k, true);
					return null;
				}
				res.statusCode = 200;
				res.setHeader("Content-Type", "application/zip");
				res.setHeader("Content-Length", Std.string(v.data.length));
				// el archivo del jugador (letras, cifras, - _ .) y su numero de envio
				res.setHeader("Content-Disposition", 'attachment; filename="' + v.file + "-v" + v.version + '.kube"');
				NodeHttp.noStore(res);
				res.end(v.data);
				return null;
			}));
		}
		if( !http.allow(res, method, ["POST"]) ) return null;
		return withStaff(req, res, s -> NodeHttp.readBody(req, 4096).then(function( body : Null<Buffer> ) : Promise<Dynamic> {
			var o : Dynamic = body == null ? null : try haxe.Json.parse(body.toString()) catch( e : Dynamic ) null;
			var action : String = o == null ? null : o.action;
			if( action == "delete" ) return staffDelete(res, s, id, o);
			var p : Promise<GalleryActionResult> = null;
			switch( action ) {
				case "approve", "refuse", "unrefuse":
					if( !Std.isOfType(o.version, Int) ) {
						sendError(res, 400, "bad_request", "expected { action, version }");
						return Promise.resolve(null);
					}
					p = store.decide(id, o.version, action, s.etwinId);
				case "impl":
					if( !Std.isOfType(o.impl, String) || KubeGalleryStore.IMPLS.indexOf(o.impl) < 0 ) {
						sendError(res, 400, "bad_request", "impl: one of " + KubeGalleryStore.IMPLS.join(", "));
						return Promise.resolve(null);
					}
					p = store.setImpl(id, o.impl);
				default:
					sendError(res, 400, "bad_request", "action: approve, refuse, unrefuse, impl or delete");
					return Promise.resolve(null);
			}
			return p.then(function( r : GalleryActionResult ) {
				switch( r ) {
					case Done:
						http.log("web: " + SafeText.clean(NodeHttp.accountName(s.name), 64) + " (staff) " + action + (action == "impl" ? " " + o.impl : "") + " on gallery kube " + id);
						sendJson(res, 200, { ok : true });
					case NotFound:
						sendError(res, 404, "not_found", "no such kube");
					case Changed:
						sendError(res, 409, "changed", "the kube changed in the meantime: reload the list");
				}
				return null;
			});
		}));
	}

	/**
	 * { action: delete, version }: el staff borra un kube retirado o rechazado, la version que ha visto (KubeGalleryStore.staffDelete).
	 * 409 si el kube ha cambiado o esta en la pagina o en espera; 404 si ya no esta
	 */
	function staffDelete( res : ServerResponse, s : WebSession, id : Int, o : Dynamic ) : Promise<Dynamic> {
		if( !Std.isOfType(o.version, Int) ) {
			sendError(res, 400, "bad_request", "expected { action, version }");
			return Promise.resolve(null);
		}
		return store.staffDelete(id, o.version).then(function( r : GalleryDeleteResult ) {
			switch( r ) {
				case Deleted(file, author, name):
					// lo que era: en la base ya no queda nada
					http.log("web: " + SafeText.clean(NodeHttp.accountName(s.name), 64) + " (staff) deleted gallery kube " + id + " (" + SafeText.clean(name, 64)
						+ ", " + file + ".kube of " + SafeText.clean(author, 64) + ")");
					sendJson(res, 200, { ok : true });
				case Gone:
					sendError(res, 404, "not_found", "no such kube");
				case Moved:
					sendError(res, 409, "changed", "the kube changed in the meantime: reload the list");
				case Kept:
					sendError(res, 409, "not_deletable", "only a withdrawn or refused kube can be deleted");
			}
			return null;
		});
	}
}
