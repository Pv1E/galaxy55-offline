// Galaxy55 (version web): lo que aun sale cuando se cierra la pestana del juego. Al cerrarse, la pagina (WebAccountStore) manda
// con fetch keepalive lo que cabe (64 Kio entre todo) y le pasa aqui lo demas: una partida guardada mas grande. Un service worker
// sigue vivo mientras dura su fetch (waitUntil), aunque la pagina ya no este. No controla ninguna pagina (su ambito no es el de
// ninguna) y no intercepta nada: solo manda lo que le pasa la pagina del juego, a /api/files.
"use strict";

self.addEventListener("install", function() {
	self.skipWaiting();
});

self.addEventListener("message", function( e ) {
	var m = e.data;
	if( !m || m.type !== "put" || typeof m.url !== "string" || m.url.indexOf("/api/files/") !== 0 || !(m.body instanceof ArrayBuffer) ) return;
	e.waitUntil(fetch(m.url, { method: "PUT", headers: m.headers, body: m.body, credentials: "same-origin", cache: "no-store" }).catch(function() {}));
});
