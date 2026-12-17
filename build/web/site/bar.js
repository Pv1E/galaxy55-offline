// Barre Eternaltwin (version web) : la barre du haut des jeux d'Eternaltwin (LaBrute, DinoRPG, CroqueMotel), écrite pour Galaxy55.
// A gauche le portail et les autres jeux ; à droite les langues et la connexion, ou le pseudo qui ouvre le tiroir du compte (compte
// Eternaltwin, Jouer, Kubes, Nouveautés, Modération pour le staff, Déconnexion, langues). Après site.js (window.G55), sur index.html.
(function() {
	"use strict";
	var G = window.G55;
	if( !G ) return;
	var t = G.t;
	function $( id ) { return document.getElementById(id); }
	var bar = $("etwBar"), drawer = $("etw-drawer"), backdrop = $("etw-backdrop"), user = $("etw-user"), newsTile = $("etw-news-tile");
	if( !bar || !drawer ) return;

	// el cajon: se cierra con un clic en el fondo, con Echap o con el boton de arriba; el foco vuelve al pseudo
	function open( on ) {
		drawer.classList.toggle("open", on);
		drawer.setAttribute("aria-hidden", on ? "false" : "true");
		backdrop.hidden = !on;
		user.setAttribute("aria-expanded", on ? "true" : "false");
		if( on ) $("etw-close").focus();
		else if( drawer.contains(document.activeElement) ) user.focus();
	}
	function isOpen() { return drawer.classList.contains("open"); }
	user.onclick = function() { open(!isOpen()); };
	$("etw-close").onclick = function() { open(false); };
	backdrop.onclick = function() { open(false); };
	document.addEventListener("keydown", function( e ) {
		if( e.key == "Escape" && isOpen() ) { e.preventDefault(); open(false); }
	});

	// Jouer y Kubes: en su propia pagina, el enlace no la vuelve a cargar (la partida sigue), solo cierra el cajon
	var links = drawer.querySelectorAll("a.etwTile[href^='/']");
	for( var i = 0; i < links.length; i++ ) links[i].addEventListener("click", function( e ) {
		var a = this;
		if( a.id == "etw-staff" ) {
			// la moderacion de la galeria: la pestana del staff de /kubes (kubes-staff.js), o /kubes#moderation desde otra pagina
			if( location.pathname == "/kubes" && G.kubesStaff ) { e.preventDefault(); G.kubesStaff.show(); open(false); }
			return;
		}
		if( a.getAttribute("href") == location.pathname ) { e.preventDefault(); open(false); }
	});

	// las novedades: site/news.json (las mas nuevas primero). Una pastilla mientras la ultima no se ha leido (fecha en localStorage)
	var news = null, seen = null;
	try { seen = localStorage.getItem("g55.newsSeen"); } catch( e ) {}
	function unread() {
		if( !news || !news.length ) return 0;
		if( seen == null ) return 1;
		var n = 0;
		while( n < news.length && news[n].date > seen ) n++;
		return n;
	}
	function badges() {
		var n = unread(), bs = bar.querySelectorAll(".etwBadge"), bt = drawer.querySelectorAll(".etwBadge"), all = [];
		for( var i = 0; i < bs.length; i++ ) all.push(bs[i]);
		for( var j = 0; j < bt.length; j++ ) all.push(bt[j]);
		for( var k = 0; k < all.length; k++ ) {
			all[k].hidden = n == 0;
			all[k].textContent = String(n);
			all[k].setAttribute("aria-label", t("bar.unread").replace("{n}", n));
		}
	}
	function day( d ) {
		try { return new Intl.DateTimeFormat(G.lang(), { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(d + "T00:00:00Z")); }
		catch( e ) { return d; }
	}
	function renderNews() {
		var list = $("etw-news-list");
		list.textContent = "";
		if( !news ) return;
		var lang = G.lang();
		for( var i = 0; i < news.length; i++ ) {
			var e = news[i], lines = e[lang] || e.en || [];
			var h = document.createElement("h4");
			if( e.version ) h.appendChild(document.createTextNode(t("bar.version").replace("{v}", e.version) + " · "));
			var d = document.createElement("span");
			d.className = "date";
			d.textContent = day(e.date);
			h.appendChild(d);
			var ul = document.createElement("ul");
			for( var j = 0; j < lines.length; j++ ) {
				var li = document.createElement("li");
				li.textContent = lines[j];
				ul.appendChild(li);
			}
			list.appendChild(h);
			list.appendChild(ul);
		}
	}
	function loadNews() {
		fetch("/site/news.json", { credentials: "same-origin", cache: "no-cache" }).then(function( r ) {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( o ) {
			if( !Array.isArray(o) ) return;
			news = o.filter(function( e ) { return e && typeof e.date == "string"; });
			renderNews();
			badges();
		}).catch(function() {});
	}
	newsTile.onclick = function() {
		var box = $("etw-news"), on = box.hidden;
		box.hidden = !on;
		newsTile.setAttribute("aria-expanded", on ? "true" : "false");
		if( on && news && news.length ) {
			seen = news[0].date;
			try { localStorage.setItem("g55.newsSeen", seen); } catch( e ) {}
			badges();
		}
	};

	var onLang = G.onLang;
	G.onLang = function( l ) {
		if( onLang ) onLang(l);
		renderNews();
		badges();
	};

	// la sesion: el portal (ETERNALTWIN_URL del servidor, o el publico), y segun la cuenta el pseudo o la conexion
	G.session().then(function( s ) {
		var portal = s && typeof s.portal == "string" && /^https?:\/\//.test(s.portal) ? s.portal.replace(/\/+$/, "") : "https://eternaltwin.org";
		$("etw-portal").href = portal + "/";
		var u = s && s.user, flags = $("etw-flags");
		if( u ) {
			$("etw-name").textContent = u.name;
			$("etw-dname").textContent = u.name;
			$("etw-account").href = portal + "/users/" + encodeURIComponent(u.id);
			$("etw-staff").hidden = s.staff !== true;
			$("etw-langs").appendChild(flags);
			user.hidden = false;
			loadNews();
		} else if( s && s.login ) {
			var login = $("etw-login");
			login.href = s.login + "?next=" + encodeURIComponent(location.pathname);
			login.hidden = false;
		}
		flags.hidden = false;
	});
})();
