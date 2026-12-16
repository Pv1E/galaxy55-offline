// Site de Galaxy55 (version web) : langue (fr, en, es), menu selon la session Eternaltwin, galerie. Pour index.html (/ et /play).
(function() {
	"use strict";

	var T = {
		fr: {
			"nav.about": "Présentation",
			"nav.play": "Jouer",
			"nav.discord": "Discord",
			"nav.kubes": "Kubes",
			"account.as": "Connecté : ",
			"account.logout": "Déconnexion",
			"home.playnow": "Jouer maintenant !",
			"home.follow": "Suivre :",
			"home.source": "Code source",
			"shot.autumn": "Terres Rouges",
			"shot.acidforest": "Forêt acide",
			"shot.mars": "Sables arides",
			"shot.winterpeaks": "Sommets enneigés",
			"shot.canyon": "Terres Rouges",
			"shot.acidforest2": "Forêt acide",
			"future.title": "L'aventure Galaxy55",
			"step1.tag": "Explorer",
			"step1.title": "Votre première planète",
			"step1.b1": "atterrissez sur une planète",
			"step1.b2": "creusez et posez des kubes",
			"step1.b3": "montez avec le jetpack",
			"step2.tag": "Miner",
			"step2.title": "Le laser de minage",
			"step2.b1": "chargez votre laser",
			"step2.b2": "minez les roches dures",
			"step2.b3": "vendez vos minerais à l'ESCorp",
			"step3.tag": "Construire",
			"step3.title": "Votre vaisseau",
			"step3.b1": "construisez votre propre vaisseau",
			"step3.b2": "fabriquez des kubes au synthétiseur",
			"step3.b3": "rangez vos blocs dans le stockage",
			"step4.tag": "Voyager",
			"step4.title": "La carte stellaire",
			"step4.b1": "décollez depuis l'ordinateur de bord",
			"step4.b2": "visitez d'autres systèmes",
			"step4.b3": "posez-vous sur les comètes",
			"step5.tag": "En ligne",
			"step5.title": "Le monde Eternaltwin",
			"step5.b1": "chaque joueur a ses propres planètes",
			"step5.b2": "jouez en multijoueur ou en solitaire",
			"step5.b3": "discutez avec les autres joueurs",
			"step6.tag": "Nouveau",
			"step6.title": "Nouveautés",
			"step6.b1": "un monde créatif avec tous les blocs à volonté",
			"step6.b2": "jusqu'à trois mondes solitaires, en aventure ou en créatif",
			"step6.b3": "dessinez vos kubes dans l'éditeur",
			"about.title": "Une aventure dans l'espace",
			"about.h1": "Explorez Galaxy55",
			"about.p1": "Le climat de la Terre s'est effondré. Sous les glaces de l'Antarctique, on a fini par trouver un portail laissé par les Anciens, et il s'ouvre sur une autre galaxie : Galaxy55.",
			"about.p2": "Des explorateurs s'y lancent, chacun pour ses raisons : la fortune, la gloire, l'aventure, ou les secrets des Anciens.",
			"about.h2": "Seul ou à plusieurs",
			"about.p3": "Les planètes sont enregistrées sur le serveur Eternaltwin. Chacun joue seul ou ouvre ses planètes à ses amis pour construire avec eux.",
			"about.p4": "En plus, jusqu'à trois mondes solitaires, en aventure ou en créatif.",
			"news.title": "Nouveautés",
			"news1.date": "Décembre 2026",
			"news1.title": "Galaxy55 revient dans le navigateur",
			"news1.text": "Plus besoin de Flash ni d'installation : connexion avec le compte Eternaltwin, la partie est enregistrée sur le serveur.",
			"news2.date": "Version 1.1",
			"news2.title": "Le jeu existe aussi sur PC",
			"news2.text": "Une version à télécharger pour Windows, Linux et macOS, avec un serveur pour héberger ses propres parties.",
			"news2.link": "Voir sur GitHub",
			"footer.credits": "Galaxy55 © Motion Twin, sous licence CC BY-NC-SA 4.0. Remis en ligne par la communauté Eternaltwin.",
			"play.warn": "Connexion à Eternaltwin requise pour jouer.",
			"play.login": "Se connecter avec Eternaltwin",
			"play.loginbox": "Un compte Eternaltwin est nécessaire pour jouer",
			"play.fullscreen": "[+] Plein écran",
			"play.loading": "Chargement…",
			"play.loadingdata": "Chargement des sauvegardes…",
			"play.saving": "Sauvegarde…",
			"login.denied": "Connexion refusée sur Eternaltwin.",
			"login.expired": "La connexion a expiré, merci de réessayer.",
			"login.error": "La connexion à Eternaltwin a échoué. Merci de réessayer plus tard.",
			"login.disabled": "La connexion n'est pas disponible pour le moment.",
			"error": "Erreur : ",
			"controls.title": "Commandes",
			"c.move": "se déplacer",
			"c.or": "ou",
			"c.jump": "sauter ; maintenu en l'air, le jetpack",
			"c.action": "creuser ou poser",
			"c.synth": "synthétiseur",
			"c.wheel": "molette",
			"c.slots": "choisir une case",
			"c.digger": "le laser ; maintenu, la liste des joueurs",
			"c.inv": "inventaire",
			"c.drop": "jeter",
			"c.chat": "discuter",
			"c.helmet": "casque",
			"c.coords": "coordonnées",
			"c.shot": "capture d'écran",
			"c.save": "sauvegarder",
			"c.pause": "pause",
			"k.space": "Espace",
			"k.esc": "Échap",
			"k.enter": "Entrée",
			"c.left": "clic gauche",
			"c.right": "clic droit",
			"c.change": "Les touches se changent dans Options > Commandes.",
			"c.touch": "Sur mobile : le pouce gauche pour avancer, glissez ailleurs pour regarder, touchez une case de la barre pour la choisir.",
			"tips.title": "Bon à savoir",
			"tips.3": "Les parties, en ligne comme en solitaire, sont enregistrées sur le compte Eternaltwin.",
			"tips.4": "Les kubes de l'éditeur sont enregistrés dans le navigateur. Le bouton Télécharger de l'éditeur permet d'en garder une copie.",
			"tips.5": "Le jeu demande un navigateur récent avec WebGL 2 (Firefox, Chrome, Edge, Safari).",
			"kubes.title": "Les kubes des joueurs",
			"kubes.intro": "Créés dans l'éditeur de kubes du jeu et validés par l'équipe. Pour proposer les vôtres : bouton « Proposer à la galerie » de l'éditeur.",
			"kubes.latest": "Derniers",
			"kubes.random": "Au hasard",
			"kubes.popular": "Populaires",
			"kubes.search": "Kube ou auteur…",
			"kubes.nomatch": "Aucun kube trouvé.",
			"kubes.by": "par",
			"kubes.empty": "Aucun kube pour l'instant.",
			"kubes.more": "Voir plus",
			"kubes.shuffle": "Mélanger",
			"kubes.mine": "À vous",
			"kubes.like": "J'aime",
			"kubes.login": "Connectez-vous avec votre compte Eternaltwin pour aimer des kubes.",
			"kubes.loginlink": "Se connecter",
			"kubes.error": "La galerie ne répond pas. Réessayez dans un instant.",
			"kubes.impl.planned": "Ajout prévu",
			"kubes.impl.declined": "Ajout non prévu",
			"kubes.impl.done": "Implémenté",
			"kubes.view": "Voir en 3D",
			"kubes.tile": "Mosaïque",
			"kubes.spin": "Rotation auto",
			"kubes.close": "Fermer"
		},
		en: {
			"nav.about": "About",
			"nav.play": "Play",
			"nav.discord": "Discord",
			"nav.kubes": "Kubes",
			"account.as": "Logged in: ",
			"account.logout": "Log out",
			"home.playnow": "Play now!",
			"home.follow": "Follow:",
			"home.source": "Source code",
			"shot.autumn": "Autumn",
			"shot.acidforest": "Acid forest",
			"shot.mars": "Mars",
			"shot.winterpeaks": "Winter peaks",
			"shot.canyon": "Autumn",
			"shot.acidforest2": "Acid forest",
			"future.title": "The Galaxy55 adventure",
			"step1.tag": "Explore",
			"step1.title": "Your first planet",
			"step1.b1": "land on a planet",
			"step1.b2": "dig and place kubes",
			"step1.b3": "fly up with the jetpack",
			"step2.tag": "Mine",
			"step2.title": "The mining laser",
			"step2.b1": "charge your laser",
			"step2.b2": "mine hard rocks",
			"step2.b3": "sell your minerals to ESCorp",
			"step3.tag": "Build",
			"step3.title": "Your ship",
			"step3.b1": "build your own ship",
			"step3.b2": "make kubes with the synthesizer",
			"step3.b3": "keep your blocks in the storage",
			"step4.tag": "Travel",
			"step4.title": "The star map",
			"step4.b1": "take off from the on-board computer",
			"step4.b2": "visit other systems",
			"step4.b3": "land on comets",
			"step5.tag": "Online",
			"step5.title": "The Eternaltwin world",
			"step5.b1": "every player has their own planets",
			"step5.b2": "play in multiplayer or alone",
			"step5.b3": "chat with the other players",
			"step6.tag": "New",
			"step6.title": "What's new",
			"step6.b1": "a creative world with every block you want",
			"step6.b2": "up to three solo worlds, adventure or creative",
			"step6.b3": "draw your kubes in the editor",
			"about.title": "An adventure in space",
			"about.h1": "Explore Galaxy55",
			"about.p1": "Earth's climate has collapsed. Under the Antarctic ice, a portal left by the Ancients was finally found, and it opens onto another galaxy: Galaxy55.",
			"about.p2": "Explorers are heading out there, each for their own reasons: fortune, fame, adventure, or the secrets of the Ancients.",
			"about.h2": "Alone or together",
			"about.p3": "Your planets are saved on the Eternaltwin server. Play alone, or open them to your friends and build with them.",
			"about.p4": "You can also create up to three solo worlds, adventure or creative.",
			"news.title": "News",
			"news1.date": "December 2026",
			"news1.title": "Galaxy55 is back in your browser",
			"news1.text": "No Flash, nothing to install: log in with your Eternaltwin account and your game is saved on the server.",
			"news2.date": "Version 1.1",
			"news2.title": "The game is also on PC",
			"news2.text": "A download for Windows, Linux and macOS, with a server to host your own games.",
			"news2.link": "See it on GitHub",
			"footer.credits": "Galaxy55 © Motion Twin, under the CC BY-NC-SA 4.0 license. Brought back online by the Eternaltwin community.",
			"play.warn": "An Eternaltwin login is required to play.",
			"play.login": "Log in with Eternaltwin",
			"play.loginbox": "You need an Eternaltwin account to play",
			"play.fullscreen": "[+] Full screen",
			"play.loading": "Loading…",
			"play.loadingdata": "Loading your saves…",
			"play.saving": "Saving…",
			"login.denied": "Login declined on Eternaltwin.",
			"login.expired": "The login expired, please try again.",
			"login.error": "Logging in with Eternaltwin failed. Please try again later.",
			"login.disabled": "Logging in is not available right now.",
			"error": "Error: ",
			"controls.title": "Controls",
			"c.move": "move",
			"c.or": "or",
			"c.jump": "jump; held in the air, the jetpack",
			"c.action": "dig or place",
			"c.synth": "synthesizer",
			"c.wheel": "wheel",
			"c.slots": "pick a slot",
			"c.digger": "the laser; held, the player list",
			"c.inv": "inventory",
			"c.drop": "drop",
			"c.chat": "chat",
			"c.helmet": "helmet",
			"c.coords": "coordinates",
			"c.shot": "screenshot",
			"c.save": "save",
			"c.pause": "pause",
			"k.space": "Space",
			"k.esc": "Esc",
			"k.enter": "Enter",
			"c.left": "left click",
			"c.right": "right click",
			"c.change": "Keys can be changed in Options > Controls.",
			"c.touch": "On mobile: left thumb to move, swipe elsewhere to look, tap a slot in the bar to pick it.",
			"tips.title": "Good to know",
			"tips.3": "Games, online and solo, are saved on the Eternaltwin account.",
			"tips.4": "Editor kubes are stored in the browser. The editor's Download button keeps a copy.",
			"tips.5": "The game needs a recent browser with WebGL 2 (Firefox, Chrome, Edge, Safari).",
			"kubes.title": "Players' kubes",
			"kubes.intro": "Made in the game's kube editor and approved by the team. To share yours, use “Submit to gallery” in the editor.",
			"kubes.latest": "Latest",
			"kubes.random": "Random",
			"kubes.popular": "Popular",
			"kubes.search": "Kube or author…",
			"kubes.nomatch": "No kube found.",
			"kubes.by": "by",
			"kubes.empty": "No kubes yet.",
			"kubes.more": "Show more",
			"kubes.shuffle": "Shuffle",
			"kubes.mine": "Yours",
			"kubes.like": "Like",
			"kubes.login": "Log in with your Eternaltwin account to like kubes.",
			"kubes.loginlink": "Log in",
			"kubes.error": "The gallery is not answering. Try again in a moment.",
			"kubes.impl.planned": "Planned",
			"kubes.impl.declined": "Not planned",
			"kubes.impl.done": "Implemented",
			"kubes.view": "View in 3D",
			"kubes.tile": "Tiling",
			"kubes.spin": "Auto-rotate",
			"kubes.close": "Close"
		},
		es: {
			"nav.about": "Presentación",
			"nav.play": "Jugar",
			"nav.discord": "Discord",
			"nav.kubes": "Kubes",
			"account.as": "Conectado: ",
			"account.logout": "Salir",
			"home.playnow": "¡Jugar ahora!",
			"home.follow": "Síguenos:",
			"home.source": "Código fuente",
			"shot.autumn": "Otoño",
			"shot.acidforest": "Bosque ácido",
			"shot.mars": "Marte",
			"shot.winterpeaks": "Cumbres nevadas",
			"shot.canyon": "Otoño",
			"shot.acidforest2": "Bosque ácido",
			"future.title": "La aventura Galaxy55",
			"step1.tag": "Explorar",
			"step1.title": "Tu primer planeta",
			"step1.b1": "aterriza en un planeta",
			"step1.b2": "excava y pon kubes",
			"step1.b3": "sube con el jetpack",
			"step2.tag": "Minar",
			"step2.title": "El láser de minería",
			"step2.b1": "carga tu láser",
			"step2.b2": "mina las rocas duras",
			"step2.b3": "vende tus minerales a la ESCorp",
			"step3.tag": "Construir",
			"step3.title": "Tu nave",
			"step3.b1": "construye tu propia nave",
			"step3.b2": "fabrica kubes con el sintetizador",
			"step3.b3": "guarda tus bloques en el almacén",
			"step4.tag": "Viajar",
			"step4.title": "El mapa estelar",
			"step4.b1": "despega desde el ordenador de a bordo",
			"step4.b2": "visita otros sistemas",
			"step4.b3": "aterriza en los cometas",
			"step5.tag": "En línea",
			"step5.title": "El mundo de Eternaltwin",
			"step5.b1": "cada jugador tiene sus propios planetas",
			"step5.b2": "juega en multijugador o en solitario",
			"step5.b3": "habla con los demás jugadores",
			"step6.tag": "Nuevo",
			"step6.title": "Novedades",
			"step6.b1": "un mundo creativo con todos los bloques que quieras",
			"step6.b2": "hasta tres mundos solitarios, en aventura o en creativo",
			"step6.b3": "dibuja tus kubes en el editor",
			"about.title": "Una aventura en el espacio",
			"about.h1": "Explora Galaxy55",
			"about.p1": "El clima de la Tierra se ha hundido. Bajo el hielo de la Antártida apareció por fin un portal dejado por los Antiguos, y se abre a otra galaxia: Galaxy55.",
			"about.p2": "Los exploradores se lanzan a ella, cada uno por sus motivos: la fortuna, la fama, la aventura o los secretos de los Antiguos.",
			"about.h2": "Solo o con otros",
			"about.p3": "Los planetas se guardan en el servidor de Eternaltwin. Cada uno juega solo o abre sus planetas a sus amigos para construir con ellos.",
			"about.p4": "Además, hasta tres mundos solitarios, en aventura o en creativo.",
			"news.title": "Novedades",
			"news1.date": "Diciembre de 2026",
			"news1.title": "Galaxy55 vuelve al navegador",
			"news1.text": "Sin Flash y sin instalar nada: conexión con la cuenta de Eternaltwin, y la partida se guarda en el servidor.",
			"news2.date": "Versión 1.1",
			"news2.title": "El juego también está en PC",
			"news2.text": "Una versión descargable para Windows, Linux y macOS, con un servidor para alojar partidas propias.",
			"news2.link": "Verlo en GitHub",
			"footer.credits": "Galaxy55 © Motion Twin, con licencia CC BY-NC-SA 4.0. Vuelve a estar en línea gracias a la comunidad de Eternaltwin.",
			"play.warn": "Hace falta conectarse a Eternaltwin para jugar.",
			"play.login": "Conectarse con Eternaltwin",
			"play.loginbox": "Hace falta una cuenta de Eternaltwin para jugar",
			"play.fullscreen": "[+] Pantalla completa",
			"play.loading": "Cargando…",
			"play.loadingdata": "Cargando las partidas…",
			"play.saving": "Guardando…",
			"login.denied": "Conexión rechazada en Eternaltwin.",
			"login.expired": "La conexión ha caducado, hay que volver a intentarlo.",
			"login.error": "La conexión con Eternaltwin ha fallado. Hay que intentarlo más tarde.",
			"login.disabled": "La conexión no está disponible por ahora.",
			"error": "Error: ",
			"controls.title": "Controles",
			"c.move": "moverse",
			"c.or": "o",
			"c.jump": "saltar; mantenido en el aire, el jetpack",
			"c.action": "excavar o colocar",
			"c.synth": "sintetizador",
			"c.wheel": "rueda",
			"c.slots": "elegir una casilla",
			"c.digger": "el láser; mantenido, la lista de jugadores",
			"c.inv": "inventario",
			"c.drop": "tirar",
			"c.chat": "hablar",
			"c.helmet": "casco",
			"c.coords": "coordenadas",
			"c.shot": "captura de pantalla",
			"c.save": "guardar",
			"c.pause": "pausa",
			"k.space": "Espacio",
			"k.esc": "Esc",
			"k.enter": "Intro",
			"c.left": "clic izquierdo",
			"c.right": "clic derecho",
			"c.change": "Las teclas se cambian en Opciones > Controles.",
			"c.touch": "En el móvil: el pulgar izquierdo para avanzar, desliza en otro sitio para mirar, toca una casilla de la barra para elegirla.",
			"tips.title": "Conviene saber",
			"tips.3": "Las partidas, en línea y en solitario, se guardan en la cuenta de Eternaltwin.",
			"tips.4": "Los kubes del editor se guardan en el navegador. El botón Descargar del editor permite conservar una copia.",
			"tips.5": "El juego necesita un navegador reciente con WebGL 2 (Firefox, Chrome, Edge, Safari).",
			"kubes.title": "Los kubes de los jugadores",
			"kubes.intro": "Hechos en el editor de kubes del juego y validados por el equipo. Para proponer los tuyos: botón «Proponer a la galería» del editor.",
			"kubes.latest": "Últimos",
			"kubes.random": "Al azar",
			"kubes.popular": "Populares",
			"kubes.search": "Kube o autor…",
			"kubes.nomatch": "No se ha encontrado ningún kube.",
			"kubes.by": "de",
			"kubes.empty": "Todavía no hay kubes.",
			"kubes.more": "Ver más",
			"kubes.shuffle": "Mezclar",
			"kubes.mine": "Tuyo",
			"kubes.like": "Me gusta",
			"kubes.login": "Conéctate con tu cuenta de Eternaltwin para darle me gusta a los kubes.",
			"kubes.loginlink": "Conectarse",
			"kubes.error": "La galería no responde. Vuelve a intentarlo en un momento.",
			"kubes.impl.planned": "Previsto",
			"kubes.impl.declined": "No previsto",
			"kubes.impl.done": "Implementado",
			"kubes.view": "Ver en 3D",
			"kubes.tile": "Mosaico",
			"kubes.spin": "Girar solo",
			"kubes.close": "Cerrar"
		}
	};

	function pickLang() {
		var saved = null;
		try { saved = localStorage.getItem("g55.lang"); } catch( e ) {}
		if( saved && T[saved] ) return saved;
		var nav = (navigator.language || "en").slice(0, 2).toLowerCase();
		return T[nav] ? nav : "en";
	}

	var lang = pickLang();
	function t( k ) { return T[lang][k] != null ? T[lang][k] : (T.en[k] != null ? T.en[k] : k); }

	function apply() {
		document.documentElement.lang = lang;
		var els = document.querySelectorAll("[data-t]");
		for( var i = 0; i < els.length; i++ ) els[i].textContent = t(els[i].getAttribute("data-t"));
		var langs = document.querySelectorAll("[data-lang]");
		for( var j = 0; j < langs.length; j++ ) langs[j].classList.toggle("on", langs[j].getAttribute("data-lang") === lang);
	}

	function setLang( l ) {
		if( !T[l] ) return;
		lang = l;
		try { localStorage.setItem("g55.lang", l); } catch( e ) {}
		apply();
		if( window.G55.onLang ) window.G55.onLang(l);
	}

	// la session de Eternaltwin (GET /api/session): arriba, la cuenta con Deconnexion (sin cuenta, se entra desde /play)
	var session = null;
	var sessionReady = fetch("/api/session", { credentials: "same-origin", cache: "no-store" }).then(function( r ) {
		if( !r.ok ) return null;
		return r.json();
	}).catch(function() { return null; }).then(function( o ) {
		session = o;
		var user = o && o.user;
		var acc = document.getElementById("account");
		if( acc ) {
			acc.style.display = user ? "" : "none";
			if( user ) document.getElementById("account-name").textContent = user.name;
		}
		return o;
	});

	// Deconnexion: d'abord ce que le jeu a encore a envoyer sur le compte (avec la session), au plus 8 s, puis la sortie
	function logout() {
		var out = document.getElementById("logout");
		if( out ) out.disabled = true;
		window.G55.leaving = true;
		var saved = Promise.resolve();
		if( window.G55.beforeLogout ) try { saved = Promise.resolve(window.G55.beforeLogout()); } catch( e ) {}
		var wait = new Promise(function( done ) { setTimeout(done, 8000); });
		Promise.race([saved.catch(function() {}), wait]).then(function() {
			return fetch("/api/logout", { method: "POST", credentials: "same-origin" });
		}).catch(function() {}).then(function() { location.href = "/"; });
	}

	// galeria: la miniatura elegida pasa a la imagen grande, con su leyenda
	function gallery() {
		var main = document.getElementById("shot-main");
		// en /play la galerie esta escondida: sin cargar sus imagenes
		if( !main || document.documentElement.className == "on-play" ) return;
		var cap = document.getElementById("shot-caption");
		var thumbs = document.querySelectorAll(".media .thumbs button");
		function show( b ) {
			for( var i = 0; i < thumbs.length; i++ ) thumbs[i].classList.toggle("on", thumbs[i] === b);
			main.src = "/site/img/shots/" + b.getAttribute("data-shot") + ".jpg";
			cap.setAttribute("data-t", "shot." + b.getAttribute("data-shot"));
			cap.textContent = t("shot." + b.getAttribute("data-shot"));
		}
		for( var i = 0; i < thumbs.length; i++ ) thumbs[i].onclick = function() { show(this); };
		if( thumbs.length ) show(thumbs[0]);
	}

	window.G55 = { t: t, lang: function() { return lang; }, setLang: setLang, session: function() { return sessionReady; }, onLang: null, beforeLogout: null, leaving: false };

	document.addEventListener("DOMContentLoaded", function() {
		apply();
		gallery();
		var langs = document.querySelectorAll("[data-lang]");
		for( var i = 0; i < langs.length; i++ ) langs[i].onclick = function( e ) { e.preventDefault(); setLang(this.getAttribute("data-lang")); };
		var out = document.getElementById("logout");
		if( out ) out.onclick = logout;
	});
})();
