// Boton del medio del raton sobre el juego en el navegador (anadido del port, fix/hangar-middle-click). Copia el bloque apuntado
// (Keys "copy"); sin preventDefault, Chrome, Edge y Firefox en Windows empiezan con el el desplazamiento automatico de la pagina (la
// pagina /play baja: controles y consejos debajo del juego) y la tecla siguiente solo lo para, el juego no la ve. Aqui, con un
// Chrome sin ventana y eventos de verdad (Input.dispatchMouseEvent del protocolo DevTools: un clic del medio de confianza, que si
// arranca el desplazamiento automatico): clic del medio en el centro del juego, el raton baja 200 px y dos veces Z.
// Uso, desde la raiz del repo, tras powershell -File port\tools\web.ps1: node port/dev/web_clic_central.js [port/out/web]
// (CHROME = otro chrome.exe). Sirve la carpeta el mismo (play.html?--nologin: sin cuenta, solo en localhost)
"use strict";
const http = require("http");
const fs = require("fs");
const path = require("path");
const os = require("os");
const { spawn } = require("child_process");

const webDir = path.resolve(process.argv[2] || "port/out/web");
const chrome = process.env.CHROME || ["C:/Program Files/Google/Chrome/Application/chrome.exe", "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
	"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "/usr/bin/google-chrome", "/usr/bin/chromium"].find(p => fs.existsSync(p));
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".json": "application/json", ".png": "image/png", ".jpg": "image/jpeg",
	".ico": "image/x-icon" };
let fails = 0;

function check( name, ok, info ) {
	if( ok ) console.log("ok   " + name);
	else {
		fails++;
		console.log("MAL  " + name + (info === undefined ? "" : " (" + info + ")"));
	}
}

const sleep = ms => new Promise(r => setTimeout(r, ms));

// la carpeta del juego web en un puerto libre de 127.0.0.1 (/play como play.html)
function serve() {
	return new Promise(function( done ) {
		const srv = http.createServer(function( req, res ) {
			let p = decodeURIComponent(new URL(req.url, "http://x").pathname);
			if( p == "/" || p == "/play" ) p = "/play.html";
			const f = path.join(webDir, p);
			if( !f.startsWith(webDir) || !fs.existsSync(f) || fs.statSync(f).isDirectory() ) {
				res.writeHead(404);
				res.end();
				return;
			}
			res.writeHead(200, { "Content-Type": TYPES[path.extname(f)] || "application/octet-stream" });
			fs.createReadStream(f).pipe(res);
		});
		srv.listen(0, "127.0.0.1", () => done(srv));
	});
}

async function main() {
	if( !chrome ) throw "sin Chrome (CHROME=ruta de chrome.exe)";
	if( !fs.existsSync(path.join(webDir, "galaxy55.js")) ) throw "sin " + path.join(webDir, "galaxy55.js") + " (powershell -File port\\tools\\web.ps1)";
	const srv = await serve();
	const prof = fs.mkdtempSync(path.join(os.tmpdir(), "g55-clic-"));
	const cp = spawn(chrome, ["--headless=new", "--remote-debugging-port=0", "--user-data-dir=" + prof, "--window-size=1280,800", "--no-first-run", "--mute-audio",
		"about:blank"], { stdio: ["ignore", "ignore", "pipe"] });
	const wsUrl = await new Promise(function( done ) {
		let buf = "";
		cp.stderr.on("data", function( d ) {
			buf += d;
			const m = /DevTools listening on (ws:\/\/\S+)/.exec(buf);
			if( m ) done(m[1]);
		});
	});
	const list = await (await fetch(wsUrl.replace("ws://", "http://").replace(/\/devtools\/.*/, "/json/list"))).json();
	const ws = new WebSocket(list.find(t => t.type == "page").webSocketDebuggerUrl);
	await new Promise(r => ws.onopen = r);
	let id = 0;
	const pending = new Map();
	ws.onmessage = function( e ) {
		const m = JSON.parse(e.data);
		if( m.id && pending.has(m.id) ) {
			pending.get(m.id)(m);
			pending.delete(m.id);
		}
	};
	const send = (method, params) => new Promise(function( done ) {
		pending.set(++id, done);
		ws.send(JSON.stringify({ id: id, method: method, params: params || {} }));
	});
	const js = async expr => {
		const r = await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true });
		return r.result && r.result.result ? r.result.result.value : undefined;
	};
	try {
		await send("Page.navigate", { url: "http://127.0.0.1:" + srv.address().port + "/play.html?--nologin" });
		let ready = false;
		for( let i = 0; i < 120 && !ready; i++ ) {
			await sleep(500);
			ready = await js("typeof window.galaxy55Frames == 'function' && document.getElementById('status').textContent == ''") === true;
		}
		check("web: el juego arranca (play.html?--nologin)", ready);
		await sleep(1500);
		// lo que llega: teclas al canvas y, al final de la propagacion, si el mousedown quedo con preventDefault
		const r = JSON.parse(await js(`(function() {
			window.__clic = { keys: [], prevented: null };
			var c = document.getElementById("webgl");
			c.addEventListener("keydown", function( e ) { __clic.keys.push(e.key); });
			window.addEventListener("mousedown", function( e ) { if( e.button == 1 ) __clic.prevented = e.defaultPrevented; });
			c.focus();
			return JSON.stringify(c.getBoundingClientRect());
		})()`));
		check("web: la pagina /play baja (el desplazamiento automatico tendria donde ir)", await js("document.documentElement.scrollHeight > innerHeight") === true);
		const x = Math.round(r.left + r.width / 2), y = Math.round(r.top + r.height / 2);
		await send("Input.dispatchMouseEvent", { type: "mouseMoved", x: x, y: y });
		await send("Input.dispatchMouseEvent", { type: "mousePressed", x: x, y: y, button: "middle", buttons: 4, clickCount: 1 });
		await sleep(50);
		await send("Input.dispatchMouseEvent", { type: "mouseReleased", x: x, y: y, button: "middle", buttons: 0, clickCount: 1 });
		for( let i = 1; i <= 10; i++ ) {
			await send("Input.dispatchMouseEvent", { type: "mouseMoved", x: x, y: y + i * 20, buttons: 0 });
			await sleep(60);
		}
		await sleep(800);
		const scrolled = await js("scrollY");
		for( let i = 0; i < 2; i++ ) {
			await send("Input.dispatchKeyEvent", { type: "keyDown", key: "z", code: "KeyZ", windowsVirtualKeyCode: 90, text: "z" });
			await send("Input.dispatchKeyEvent", { type: "keyUp", key: "z", code: "KeyZ", windowsVirtualKeyCode: 90 });
			await sleep(200);
		}
		const got = JSON.parse(await js("JSON.stringify(__clic)"));
		check("web: el mousedown del boton del medio lleva preventDefault", got.prevented === true, got.prevented);
		check("web: tras el clic del medio la pagina no se desplaza sola", scrolled === 0, "scrollY " + scrolled);
		check("web: las dos Z de despues llegan al juego", got.keys.length == 2, got.keys.length + " de 2");
	} finally {
		ws.close();
		cp.kill();
		srv.close();
	}
	console.log(fails == 0 ? "todo ok" : fails + " MAL");
	setTimeout(() => process.exit(fails == 0 ? 0 : 1), 300);
}

main().catch(function( e ) {
	console.error(e);
	process.exit(1);
});
