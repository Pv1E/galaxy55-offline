// Seguridad del servidor de Eternaltwin (anadido del port, fix/chat-safety): lo que llega de fuera por HTTP y WebSocket, contra un
// servidor en marcha (node build/server.js, con su .env). Redirecciones de /oauth/login y /oauth/callback (next= solo una ruta de
// esta pagina), rutas de /api/files (.., barras, caracteres reservados de Windows, nombres muy largos, NUL), archivos fuera de la
// carpeta web, peticiones de otro origen o sin Origin y una trama WebSocket de 5 MiB (se corta esa conexion, el servidor sigue). Con la base del
// .env de la carpeta de trabajo (GALAXY55_DATABASE_URL y GALAXY55_DATABASE_SCHEMA), tambien una sesion cuyo nombre de Eternaltwin
// lleva una baliza y un U+202E: /api/session lo da sin el U+202E (las paginas lo ponen con textContent).
// Uso, desde la raiz del repo: node port/dev/web_seguridad.js [http://localhost:50152]
"use strict";
const http = require("http");
const crypto = require("crypto");
const fs = require("fs");
const WebSocket = require("ws");

// el .env de la carpeta de trabajo, como el servidor (KEY=valor por linea)
const dotenv = {};
try {
	for( const l of fs.readFileSync(".env", "utf8").split(/\r?\n/) ) {
		const m = /^\s*([A-Z0-9_]+)\s*=\s*(.*)$/.exec(l);
		if( m ) dotenv[m[1]] = m[2];
	}
} catch( e ) {}

const base = new URL(process.argv[2] || "http://localhost:" + (process.env.PORT || 50140));
let fails = 0;

function check( name, ok, info ) {
	if( ok ) console.log("ok   " + name);
	else {
		fails++;
		console.log("MAL  " + name + (info === undefined ? "" : " (" + info + ")"));
	}
}

// una peticion sin seguir redirecciones: { status, headers, body }
function get( path, headers, method ) {
	return new Promise(function( done, fail ) {
		const req = http.request({ host: base.hostname, port: base.port, path: path, method: method || "GET", headers: headers || {} }, function( res ) {
			let body = "";
			res.setEncoding("utf8");
			res.on("data", function( d ) { body += d; });
			res.on("end", function() { done({ status: res.statusCode, headers: res.headers, body: body }); });
		});
		req.on("error", fail);
		req.end();
	});
}

function cookieValue( res, prefix ) {
	for( const c of res.headers["set-cookie"] || [] ) {
		const kv = c.split(";")[0], eq = kv.indexOf("=");
		if( kv.substr(0, eq).endsWith(prefix) ) return { name: kv.substr(0, eq), value: kv.substr(eq + 1) };
	}
	return null;
}

async function main() {
	const st = await get("/api/status");
	check("web: el servidor contesta", st.status === 200, st.status);

	// next= de /oauth/login: lo que va en la cookie del estado, para volver despues de entrar
	const hostile = ["//evil.example", "/\\evil.example", "https://evil.example/", "javascript:alert(1)", "/\tevil", "/\r\nSet-Cookie: x=1",
		"/\u00e9", "evil.example", "/" + "a".repeat(600)];
	let saved = 0;
	for( const n of hostile ) {
		const r = await get("/oauth/login?next=" + encodeURIComponent(n));
		const c = cookieValue(r, "g55_oauth");
		const next = c == null ? null : Buffer.from(c.value.split(".")[1] || "", "base64url").toString();
		if( r.status === 302 && next === "/" ) saved++;
		else console.log("     next=" + JSON.stringify(n) + " -> " + r.status + " " + JSON.stringify(next));
	}
	check("web: /oauth/login: un next= que no es una ruta de esta pagina vuelve a /", saved === hostile.length, saved + "/" + hostile.length);
	const ok = await get("/oauth/login?next=" + encodeURIComponent("/play.html?x=1"));
	const okc = cookieValue(ok, "g55_oauth");
	check("web: /oauth/login: una ruta de esta pagina se guarda", okc != null && Buffer.from(okc.value.split(".")[1], "base64url").toString() === "/play.html?x=1");
	// la vuelta con una cookie hecha a mano que apunta fuera: Location siempre local (y un state que no ha dado /oauth/login
	// caduca sin llamar a Eternaltwin)
	const forged = "S1." + Buffer.from("//evil.example/x").toString("base64url");
	const cb = await get("/oauth/callback?state=S1&error=access_denied", { Cookie: (okc ? okc.name : "g55_oauth") + "=" + forged });
	check("web: /oauth/callback con una cookie que apunta fuera: vuelve a esta pagina", cb.status === 302 && /^\/\?login=expired$/.test(cb.headers.location || ""),
		cb.status + " " + cb.headers.location);

	// rutas de /api/files: solo saves/<id>.g55, settings.json e identite.g55 (y nunca se tocan archivos: van a PostgreSQL)
	const paths = { "saves%2F..%2F..%2Fx.g55": 403, "..%2F..%2Fsettings.json": 403, "saves/..%5C..%5Cx.g55": 403, "saves%5Cx.g55": 403,
		"saves/a.g55%00.txt": 400, ["saves/" + "a".repeat(65) + ".g55"]: 403, "saves/con%3Aaux.g55": 403, "saves/x%7C.g55": 403,
		"kubes/x.kube": 403, "saves/CON.g55": 401, "settings.json": 401 };
	let right = 0;
	for( const p in paths ) {
		const r = await get("/api/files/" + p);
		if( r.status === paths[p] ) right++;
		else console.log("     /api/files/" + p + " -> " + r.status + " (esperado " + paths[p] + ")");
	}
	check("web: /api/files: rutas raras rechazadas antes de mirar la sesion", right === Object.keys(paths).length, right + "/" + Object.keys(paths).length);
	const out = ["/..%2F..%2Fpackage.json", "/%2e%2e/%2e%2e/.env", "/..%5C..%5C.env", "/site/..%2F..%2F..%2F.env"];
	let blocked = 0;
	for( const p of out ) {
		const r = await get(p);
		if( r.status === 403 || r.status === 404 ) blocked++;
		else console.log("     " + p + " -> " + r.status + " " + r.body.substr(0, 60));
	}
	check("web: nada fuera de la carpeta web", blocked === out.length, blocked + "/" + out.length);
	const xo = await get("/api/logout", { Origin: "https://evil.example" }, "POST");
	check("web: una peticion que cambia algo desde otra web: rechazada", xo.status === 403, xo.status);
	// sin Origin tampoco (los navegadores lo mandan siempre con POST, PUT y DELETE)
	const no = await get("/api/logout", {}, "POST");
	check("web: una peticion que cambia algo sin Origin: rechazada", no.status === 403, no.status);

	// una trama WebSocket de 5 MiB (mas de maxPayload): se cierra esa conexion (1009), el servidor sigue
	const code = await new Promise(function( done ) {
		const ws = new WebSocket("ws://" + base.host + "/ws");
		ws.on("open", function() { ws.send(Buffer.alloc(5 << 20)); });
		ws.on("close", function( c ) { done(c); });
		ws.on("error", function() {});
		setTimeout(function() { done("sin cerrar"); ws.terminate(); }, 10000);
	});
	check("web: trama WebSocket de 5 MiB: cortada", code === 1009 || code === 1006, code);
	// y antes de entrar, una de 64 KiB (el saludo cabe en 4 KiB)
	const code2 = await new Promise(function( done ) {
		const ws = new WebSocket("ws://" + base.host + "/ws");
		ws.on("open", function() {
			const b = Buffer.alloc(64 << 10);
			b[0] = 0xFF; b[1] = 0xFF; b[2] = 0x03;
			ws.send(b);
		});
		ws.on("close", function( c ) { done(c); });
		ws.on("error", function() {});
		setTimeout(function() { done("sin cerrar"); ws.terminate(); }, 10000);
	});
	check("web: trama de 64 KiB antes de entrar: cortada", typeof code2 === "number", code2);
	// el nombre de la cuenta en las paginas: una sesion hecha a mano en la base
	const dbUrl = process.env.GALAXY55_DATABASE_URL || dotenv.GALAXY55_DATABASE_URL;
	if( dbUrl ) {
		const { Client } = require("pg");
		const schema = process.env.GALAXY55_DATABASE_SCHEMA || dotenv.GALAXY55_DATABASE_SCHEMA;
		const db = new Client({ connectionString: dbUrl, options: schema ? "-c search_path=" + schema : undefined });
		await db.connect();
		const token = "seguridad" + crypto.randomBytes(24).toString("hex").substr(0, 34);
		const hash = crypto.createHash("sha256").update(token).digest();
		await db.query("INSERT INTO web_sessions (token_hash, etwin_id, display, created, expires) VALUES ($1, $2, $3, now(), now() + interval '1 hour')",
			[hash, "seguridad-test", "<img src=x onerror=alert(1)>\u202Elive\nAdmin"]);
		const sr = await get("/api/session", { Cookie: "g55_session=" + token });
		await db.query("DELETE FROM web_sessions WHERE token_hash = $1", [hash]);
		await db.end();
		const name = sr.status === 200 ? JSON.parse(sr.body).user.name : null;
		check("web: nombre de la cuenta sin cambio de sentido ni salto de linea (la baliza, tal cual)", name === "<img src=x onerror=alert(1)>live Admin", JSON.stringify(name));
	} else console.log("--   web: sin GALAXY55_DATABASE_URL, no se prueba el nombre de la cuenta");
	const again = await get("/api/status");
	check("web: el servidor sigue", again.status === 200, again.status);
	console.log(fails === 0 ? "FIN OK" : "FALLOS: " + fails);
	process.exit(fails === 0 ? 0 : 1);
}

main().catch(function( e ) {
	console.log("MAL  web: " + e);
	process.exit(1);
});
