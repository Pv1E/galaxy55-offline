import Common;

class Drop {
	public var x : Float;
	public var y : Float;
	public var z : Float;
	public var vx : Float;
	public var vy : Float;
	public var vz = 0.;
	/** cantidad (una pila entera al tirarla con R) */
	public var n = 1;
	public var block : Block;
	/** vida restante en unidades de 30 tmod (Dummy.time: 180 al soltarlo) */
	public var time = 180.;
	public var active = true;
	/** vista previa del sintetizador: quieto, no se recoge */
	public var fixed = false;
	/** contenedor del equipo dejado al morir o con Mayus+K (DeathDrops): lleva bloques y cargas, no `block` x `n` */
	public var loot : DeathDrops.DeathDropInfo;
	public var delay = 0.;
	public var light = 0.;
	/** multijugador (anadido del port): id del suelto en el servidor (-1 = solo de este juego) y recogida pedida sin respuesta */
	public var netId = -1;
	public var pending = false;
	/** multijugador: tiempo desde que se pidio sin respuesta (unidades de 1/32 s): pasado NET_ANSWER, se vuelve a ver y a pedir */
	public var pendingTime = 0.;
	/** multijugador: contenedor del equipo (NetLoot.container); lo que lleva lo sabe solo el servidor */
	public var container = false;
	/**
	 * multijugador: el servidor no le ha dejado cogerlo entero (no cabe, otro fue antes, aun no se podia): lo que llevaba el jugador
	 * entonces (Drops.invKey). No se vuelve a pedir hasta que eso cambie, se aleje o pase NET_RETRY (refusedTime)
	 */
	public var refused : String;
	public var refusedTime = 0.;
	public var obj : h3d.scene.Object;
	public var mat : h3d.mat.Material;

	public function new( x : Float, y : Float, z : Float, b : Block ) {
		this.x = x;
		this.y = y;
		this.z = z;
		this.block = b;
		vx = (Std.random(2) * 2 - 1) * Math.random() * 0.04;
		vy = (Std.random(2) * 2 - 1) * Math.random() * 0.04;
	}
}

/**
 * Bloques sueltos al romper (ent/Dummy.hx del original): caen con la misma fisica, se acercan al jugador
 * cuando esta a menos de 1.5 bloques y se recogen a menos de 0.4 si cabe en el inventario.
 */
class Drops {

	/** Render (dummies): todos los bloques sueltos a 0.3 de su tamano */
	static inline var SCALE = 0.3;
	/** multijugador: un suelto rechazado se vuelve a pedir como mucho cada 3 s (unidades de 1/32 s) aunque nada cambie */
	static inline var NET_RETRY = 96.;
	/**
	 * multijugador: una recogida pedida sin respuesta en 5 s (unidades de 1/32 s) se da por perdida (el servidor tira los mensajes
	 * de mas, GameServer.flood): el suelto se vuelve a ver y se pide otra vez. Pedir uno ya recogido no hace nada en el servidor
	 */
	static inline var NET_ANSWER = 160.;

	var list = new Array<Drop>();
	var world : World;
	var atlas : h3d.mat.Texture;

	public function new( world : World, atlas : h3d.mat.Texture ) {
		this.world = world;
		this.atlas = atlas;
	}

	public function add( x : Float, y : Float, z : Float, b : Block ) : Drop {
		var d = new Drop(x, y, z, b);
		// el Kube invisible y los que el recorte borraria enteros: translucidos como su icono (IconMesh.seeThrough), con sus 6 caras
		var clear = IconMesh.seeThrough(b);
		var poly = IconMesh.polygon(b, true, 1.0, clear);
		if( poly != null ) {
			var mat = h3d.mat.Material.create(atlas);
			mat.shadows = false;
			mat.mainPass.enableLights = false;
			mat.mainPass.culling = None;
			mat.mainPass.addShader(new h3d.shader.VertexColor());
			mat.mainPass.addShader(world.sky.fog);
			if( clear ) {
				mat.blendMode = Alpha;
				mat.mainPass.depthWrite = false;
			} else {
				mat.textureShader.killAlpha = true;
				mat.textureShader.killAlphaThreshold = 0.5;
			}
			d.mat = mat;
			d.obj = new h3d.scene.Object(world.root);
			d.obj.setScale(SCALE);
			// Render (dummies): centrado en x e y, apoyado por debajo (initTranslate(-0.5, -0.5) sin z). Un tableau gira sobre el
			// centro de su placa (Painting.center) y se apoya en su borde de abajo
			var m = new h3d.scene.Mesh(poly, mat, d.obj);
			var c = Painting.center(b);
			m.setPosition(-c.x, -c.y, b.wall >= 0 && b.size != null ? -b.size.z1 : 0);
		}
		d.light = world.lightAt(Std.int(x), Std.int(y), Std.int(z)) / World.LBASE;
		list.push(d);
		return d;
	}

	public function count() return list.length;

	/** la nave pilotada se ha movido (dx, dy) (anadido del port): los sueltos que estan en ella van con ella */
	public function shiftShip( dx : Float, dy : Float ) {
		for( d in list ) {
			if( d.z < World.SHIP_Z ) continue;
			d.x += dx;
			d.y += dy;
			if( d.obj != null ) d.obj.setPosition(d.x, d.y, d.z);
		}
	}

	/** pilotando, la nave gira y sus sueltos no (anadido del port): se ocultan durante el vuelo y vuelven al aterrizar */
	public function setShipVisible( on : Bool ) {
		for( d in list )
			if( d.z >= World.SHIP_Z && d.obj != null && d.delay <= 0 ) d.obj.visible = on;
	}

	public function remove( d : Drop ) {
		if( d.obj != null ) {
			for( c in d.obj.getMeshes() ) c.primitive.dispose();
			d.obj.remove();
		}
		list.remove(d);
	}

	/** multijugador: lo que lleva el jugador (casillas y cargas), para saber si ha cambiado desde que el servidor rechazo un suelto */
	public static function invKey( i : Inv ) : String {
		var b = new StringBuf();
		for( s in i.inv.t ) if( s == null ) b.add("-,") else b.add(s.k + ":" + s.n + ",");
		for( c in i.inv.charges ) b.add("c" + c.c + ":" + c.n + ",");
		return b.toString();
	}

	inline function collide( x : Float, y : Float, z : Float ) return world.collidePoint(x, y, z);

	inline function dist( a : Float, ref : Float ) : Float {
		var s = world.size;
		var d = (a - ref) % s;
		if( d < 0 ) d += s;
		if( d > s * 0.5 ) d -= s;
		return d;
	}

	/**
	 * Cambio del port: un suelto enterrado (un bloque puesto encima de el con otro solido encima, p. ej. al llenar una columna de
	 * la zona del sintetizador) sale a una celda de al lado libre, la mas cercana al jugador. En el original (Dummy.updatePos) subia
	 * atravesando todo lo de encima: en la nave acababa sobre el techo, fuera de alcance. Sin lado libre, en la nave va al jugador
	 * (alli solo el pone bloques, desde dentro); en el planeta sigue subiendo hasta salir, como antes.
	 */
	function unbury( d : Drop, g : GameView ) {
		var hz = d.z + 0.3;
		if( !collide(d.x, d.y, hz) || !collide(d.x, d.y, Math.floor(hz) + 1) ) return;
		var cx = Math.floor(d.x), cy = Math.floor(d.y);
		var best = -1., bx = 0, by = 0;
		for( o in [[1, 0], [-1, 0], [0, 1], [0, -1]] ) {
			var nx = cx + o[0], ny = cy + o[1];
			if( collide(nx + 0.5, ny + 0.5, hz) ) continue;
			var dx = dist(g.px, nx + 0.5), dy = dist(g.py, ny + 0.5);
			if( best < 0 || dx * dx + dy * dy < best ) {
				best = dx * dx + dy * dy;
				bx = nx;
				by = ny;
			}
		}
		if( best >= 0 ) {
			d.x = bx + 0.5;
			d.y = by + 0.5;
		} else if( d.z >= World.SHIP_Z && g.pz >= World.SHIP_Z ) {
			d.x = g.px;
			d.y = g.py;
			d.z = g.pz;
		}
	}

	/** reloj del juego en segundos (Game.time): todos los sueltos giran con el, a 1 rad/s (Render, dummies: mpos.rotate(fx.time)) */
	var clock = 0.;

	public function update( g : GameView, tmod : Float ) {
		var dt = tmod;
		clock += dt / 30;
		var i = 0;
		while( i < list.length ) {
			var d = list[i];
			d.time -= dt / 30;
			if( d.fixed ) {
				if( d.obj != null ) {
					// cambio del port: en la copia del planeta mas cercana al jugador, como la nave en la que esta (Ship.updateWrap)
					var s = world.size;
					d.obj.setPosition(d.x + s * Math.round((g.px - d.x) / s), d.y + s * Math.round((g.py - d.y) / s), d.z);
					d.obj.setRotation(0, 0, clock);
					d.obj.setScale(SCALE);
				}
				i++;
				continue;
			}
			if( d.delay > 0 ) {
				d.delay -= dt;
				if( d.obj != null ) d.obj.visible = false;
				i++;
				continue;
			}
			// multijugador: pedido al servidor (NetGame.sentPick), escondido y quieto hasta la respuesta. Antes esta linea lo volvia a
			// mostrar en cada fotograma: con la recogida perdida (mensajes de mas tirados por el servidor) quedaba a la vista, parado
			// donde estaba el jugador al pedirlo, y no se pedia nunca mas. Sin respuesta en NET_ANSWER, se vuelve a ver y a pedir
			if( d.pending ) {
				d.pendingTime += dt;
				if( d.pendingTime < NET_ANSWER ) {
					if( d.obj != null ) d.obj.visible = false;
					i++;
					continue;
				}
				d.pending = false;
			}
			if( d.obj != null ) d.obj.visible = true;
			// fisica (Dummy.updatePos)
			if( !collide(d.x, d.y, d.z - 0.01) )
				d.vz -= 0.01 * dt;
			else {
				d.active = true;
				if( d.vz < 0 ) d.vz *= Math.pow(0.3, dt);
				unbury(d, g);
				// cambio del port: solo se sube si se ha hundido en el suelo (el original subia mientras z - 0.01 chocase: se quedaba
				// 0.01 por encima, al fotograma siguiente ya no tocaba y volvia a caer, y en el suelo temblaba sin parar)
				var r = 0;
				while( r < 20 && (collide(d.x, d.y, d.z) || collide(d.x, d.y, d.z + 0.3)) ) {
					d.z += 0.01 * dt;
					r++;
				}
			}
			d.x += d.vx * dt;
			d.y += d.vy * dt;
			if( collide(d.x, d.y, d.z) ) {
				d.x -= d.vx * dt;
				d.y -= d.vy * dt;
				d.vx *= -0.6;
				d.vy *= -0.6;
			}
			d.z += d.vz * dt;
			var p = Math.pow(0.93, dt);
			d.vx *= p;
			d.vy *= p;
			d.vz *= p;
			if( d.x < 0 ) d.x += world.size else if( d.x >= world.size ) d.x -= world.size;
			if( d.y < 0 ) d.y += world.size else if( d.y >= world.size ) d.y -= world.size;

			// luz suavizada
			var tl = world.lightAt(Std.int(d.x), Std.int(d.y), Std.int(d.z)) / World.LBASE;
			d.light = d.light * 0.95 + tl * 0.05;

			// recogida (Dummy.update)
			var dx = dist(g.px, d.x), dy = dist(g.py, d.y);
			var h = g.viewZ * 0.5;
			var dz = (g.pz + h) - d.z;
			if( Math.abs(dz) > h ) {
				if( dz < 0 ) dz += h else dz -= h;
			} else
				dz = 0;
			var dd = Math.sqrt(dx * dx + dy * dy + dz * dz);
			var picked = false, got = false;
			// multijugador: el suelto es del servidor; al llegar al jugador se pide (NetGame.sentPick) y se esconde hasta la respuesta
			var net = g.net != null && d.netId >= 0;
			// rechazado por el servidor: quieto donde esta (como un contenedor que no cabe en solo) hasta que cambie el inventario, el
			// jugador se aleje o pase un rato. Antes se volvia a pedir en cada ida y vuelta (el anfitrion, en cada fotograma) y el
			// limite de mensajes del servidor acababa echando al jugador (al anfitrion: el servidor se paraba para todos)
			if( net && d.refused != null ) {
				d.refusedTime += dt;
				if( dd >= 1.5 || d.refusedTime >= NET_RETRY || invKey(g.inv) != d.refused ) d.refused = null;
			}
			// el contenedor del servidor: lo que lleva no se sabe aqui (lo dice el servidor al pedirlo)
			if( dd < 1.5 && d.active && d.refused == null && (net && d.container ? true : d.loot != null ? DeathDrops.canGet(g.inv, d.loot) : g.inv.canAddBlock(d.block)) ) {
				var s = 0.2 * dt / (dd * dd + 1e-6);
				// cambio del port: nada pasa de largo al jugador. Cerca de el s se dispara y en la imagen de la recogida el suelto
				// salia por el otro lado: no se veia si se recogia entero, pero lo que no cabe (el contenedor del equipo, una pila de
				// cargas por encima del maximo, bloques con el inventario casi lleno) acababa de 1 a 10 bloques. Se queda a sus pies
				if( s > 1 ) s = 1;
				d.x += dx * s;
				d.y += dy * s;
				d.z += dz * s;
				if( dd < 0.4 && net ) {
					// las recogidas van al ritmo que acepta el servidor (NetGame.canPick): las de mas esperan a sus pies. Antes salian
					// todas a la vez: en un monton (25 sueltos por gran cristal de hexalita) cientos en un segundo, el servidor tiraba
					// las de mas y acababa echando al jugador (Trop de messages)
					if( g.net.canPick() ) {
						d.pending = true;
						d.pendingTime = 0;
						if( d.obj != null ) d.obj.visible = false;
						g.net.sentPick(d.netId);
					}
				} else if( dd < 0.4 ) {
					if( d.loot != null ) {
						// SAddLoot: lo que cabe; si queda algo, el contenedor sigue ahi
						got = DeathDrops.take(g.inv, d.loot);
						picked = DeathDrops.isEmpty(d.loot);
						if( picked ) DeathDrops.done(g.info, d.loot);
					} else if( d.n <= 1 ) picked = g.inv.addBlock(d.block) >= 0;
					else {
						// cambio del port: una pila de un bloque-carga (Carga rosa...; en creativo puede estar en una casilla: L3 / clic
						// central) tirada con R, desde el inventario o al romper una cantina: addBlocks no acepta cargas (devuelve 0) y la pila
						// no se recogia nunca, hasta desaparecer. Como un solo bloque-carga (addBlock), cada uno da una carga, hasta el
						// maximo del contador; lo que no cabe se queda en el suelo
						var c = d.block.charge != null ? g.inv.addCharge(d.block.charge, d.n) : g.inv.addBlocks(d.block, d.n);
						d.n -= c;
						picked = d.n <= 0;
					}
				}
			}
			if( d.loot != null && !picked ) DeathDropsPlay.follow(g, d);
			if( picked || got ) Snd.play("pickupBlock", 0.3);
			if( picked || d.time <= 0 ) {
				if( d.obj != null ) {
					for( c in d.obj.getMeshes() ) c.primitive.dispose();
					d.obj.remove();
				}
				list.splice(i, 1);
				continue;
			}
			if( d.obj != null ) {
				var s = world.size;
				d.obj.setPosition(d.x + s * Math.round((g.px - d.x) / s), d.y + s * Math.round((g.py - d.y) / s), d.z);
				d.obj.setRotation(0, 0, clock);
				// en su ultimo segundo de vida se encoge hasta desaparecer (if( d.time < 1 ) mpos.scale(d.time, ...))
				d.obj.setScale(SCALE * Math.min(1, d.time));
				var l = Math.min(1.3, d.light);
				d.mat.color.set(l, l, l, 1);
			}
			i++;
		}
	}

	public function dispose() {
		for( d in list )
			if( d.obj != null ) {
				for( c in d.obj.getMeshes() ) c.primitive.dispose();
				d.obj.remove();
			}
		list = [];
	}
}
