// Page Kubes (/kubes) : les kubes des joueurs validés par l'équipe (GET /api/kubes), avec un like par compte. Un clic sur un kube
// ouvre sa fiche : sa description et sa vue 3D (kubeview.js, chargé au premier clic ; l'image si le navigateur n'a pas WebGL2).
// Pour le staff, le serveur ajoute la modération (/api/kubes/staff.js, envoyé à lui seul). La recherche (nom du kube ou de l'auteur)
// vaut pour la liste affichée : la galerie ou la modération (G.kubesQuery).
(function() {
	"use strict";
	if( document.documentElement.className.split(" ").indexOf("on-kubes") < 0 ) return;
	var G = window.G55;
	var t = G.t;
	var grid = document.getElementById("kubes-grid");
	var note = document.getElementById("kubes-note");
	var more = document.getElementById("kubes-more");
	var tabs = document.getElementById("kubes-tabs");
	var search = document.getElementById("kubes-search");
	var query = "", searchTimer = null;
	var view = "latest", offset = 0, cards = [], session = null, loading = 0, noteKey = null;
	// la fiche ouverte (null : fermée) et la vue 3D (chargée au premier clic)
	var sheet = null, shown = null, viewerWaiting = null;
	var hasGl = (function() { try { return !!document.createElement("canvas").getContext("webgl2"); } catch( e ) { return false; } })();

	function setNote( k ) {
		noteKey = k;
		note.textContent = k ? t(k) : "";
	}

	function el( tag, cls, text ) {
		var e = document.createElement(tag);
		if( cls ) e.className = cls;
		if( text != null ) e.textContent = text;
		return e;
	}

	/** la page de connexion Eternaltwin (null : connexion fermée sur ce serveur), retour sur /kubes */
	function loginUrl() { return session && session.login ? session.login + "?next=" + encodeURIComponent("/kubes") : null; }

	function imageUrl( k ) { return "/api/kubes/" + k.id + "/image?v=" + k.version; }

	function byLine( k ) {
		var by = el("div", "by", t("kubes.by") + " ");
		by.appendChild(el("b", null, k.author));
		return by;
	}

	/** le bouton like ; sans compte, seulement le nombre (la page dit comment se connecter) */
	function likeButton( k ) {
		if( !(session && session.user) ) return el("span", "likes", String(k.likes));
		var like = el("button", "like" + (k.liked ? " on" : ""), String(k.likes));
		like.title = t("kubes.like");
		like.type = "button";
		if( k.mine ) like.disabled = true;
		else like.onclick = function() { toggleLike(k, like); };
		return like;
	}

	/** les icônes carrées de la mise en jeu : coche (implémenté), horloge (ajout prévu), croix (ajout non prévu) */
	var IMPL_ICONS = {
		done: '<path d="M4.2 8.4l2.6 2.6 5-5.4" stroke="#fff" stroke-width="2" fill="none" stroke-linecap="round" stroke-linejoin="round"/>',
		planned: '<circle cx="8" cy="8" r="4.7" stroke="#2a1406" stroke-width="1.6" fill="none"/><path d="M8 5.4V8l1.9 1.2" stroke="#2a1406" stroke-width="1.6" fill="none" stroke-linecap="round"/>',
		declined: '<path d="M5.2 5.2l5.6 5.6M10.8 5.2l-5.6 5.6" stroke="#fff" stroke-width="2" stroke-linecap="round"/>'
	};

	/** la mise en jeu décidée par l'équipe, sous les likes */
	function implLine( k ) {
		var d = el("div", "impl " + k.impl);
		var icon = el("span", "icon");
		icon.innerHTML = '<svg viewBox="0 0 16 16" width="14" height="14" aria-hidden="true"><rect width="16" height="16" rx="3"/>' + IMPL_ICONS[k.impl] + '</svg>';
		d.appendChild(icon);
		d.appendChild(document.createTextNode(t("kubes.impl." + k.impl)));
		return d;
	}

	function card( k ) {
		var c = el("div", "kubeCard");
		// l'image et le nom ouvrent la fiche
		var pic = el("button", "pic");
		pic.type = "button";
		pic.title = t("kubes.view");
		pic.onclick = function() { openSheet(k); };
		var img = el("img");
		img.src = imageUrl(k);
		img.alt = k.name;
		img.loading = "lazy";
		pic.appendChild(img);
		c.appendChild(pic);
		if( k.mine ) c.appendChild(el("span", "mine", t("kubes.mine")));
		var name = el("div", "name", k.name);
		name.onclick = function() { openSheet(k); };
		c.appendChild(name);
		c.appendChild(byLine(k));
		c.appendChild(document.createElement("div")).appendChild(likeButton(k));
		if( IMPL_ICONS[k.impl] ) c.appendChild(implLine(k));
		return c;
	}

	function toggleLike( k, b ) {
		b.disabled = true;
		fetch("/api/kubes/" + k.id + "/like", { method: k.liked ? "DELETE" : "POST", credentials: "same-origin" }).then(function( r ) {
			return r.ok ? r.json() : null;
		}).catch(function() { return null; }).then(function( o ) {
			b.disabled = false;
			if( !o ) return;
			k.liked = o.liked;
			k.likes = o.likes;
			// la carte et la fiche montrent le même kube
			render();
			if( shown === k ) fillSheet();
		});
	}

	// ---- la fiche d'un kube

	/** la vue 3D (window.G55KubeView), chargée une fois ; f(null) si elle n'a pas pu se charger */
	function withViewer( f ) {
		if( window.G55KubeView ) return f(window.G55KubeView);
		if( viewerWaiting ) return viewerWaiting.push(f);
		viewerWaiting = [f];
		var sc = document.createElement("script");
		sc.src = document.getElementById("page-kubes").getAttribute("data-viewer") || "/kubeview.js";
		sc.onload = sc.onerror = function() {
			var w = viewerWaiting;
			viewerWaiting = null;
			for( var i = 0; i < w.length; i++ ) w[i](window.G55KubeView || null);
		};
		document.body.appendChild(sc);
	}

	function buildSheet() {
		var back = el("div", "kubeView");
		back.hidden = true;
		back.onclick = function( e ) { if( e.target === back ) closeSheet(); };
		var box = el("div", "kubeSheet");
		box.setAttribute("role", "dialog");
		box.setAttribute("aria-modal", "true");
		var close = el("button", "close", "\u00d7");
		close.type = "button";
		close.onclick = closeSheet;
		box.appendChild(close);
		var stage = el("div", "stage");
		var canvas = el("canvas");
		var still = el("img", "still");
		stage.appendChild(canvas);
		stage.appendChild(still);
		var tools = el("div", "tools");
		var tiles = el("button", "smallButton");
		tiles.type = "button";
		tiles.onclick = function() {
			var v = window.G55KubeView, st = v && v.state();
			if( st ) v.setTiles(st.tiles % 3 + 1);
			fillTools();
		};
		var spin = el("button", "smallButton");
		spin.type = "button";
		spin.onclick = function() {
			var v = window.G55KubeView, st = v && v.state();
			if( st ) v.setSpin(!st.spin);
			fillTools();
		};
		tools.appendChild(tiles);
		tools.appendChild(spin);
		var left = el("div", "left");
		left.appendChild(stage);
		left.appendChild(tools);
		box.appendChild(left);
		var info = el("div", "info");
		box.appendChild(info);
		back.appendChild(box);
		document.body.appendChild(back);
		document.addEventListener("keydown", function( e ) { if( shown && e.key == "Escape" ) closeSheet(); });
		sheet = { back: back, canvas: canvas, still: still, tools: tools, tiles: tiles, spin: spin, info: info, close: close };
	}

	function fillTools() {
		var v = window.G55KubeView, st = v && v.state() || { tiles: 1, spin: true };
		sheet.tiles.textContent = t("kubes.tile") + " " + st.tiles + "\u00d7" + st.tiles;
		sheet.spin.textContent = t("kubes.spin");
		sheet.spin.classList.toggle("on", st.spin);
	}

	function fillSheet() {
		var k = shown, info = sheet.info;
		info.textContent = "";
		info.appendChild(el("h3", null, k.name));
		info.appendChild(byLine(k));
		if( k.desc ) info.appendChild(el("p", "desc", k.desc));
		info.appendChild(document.createElement("div")).appendChild(likeButton(k));
		if( IMPL_ICONS[k.impl] ) info.appendChild(implLine(k));
		if( !(session && session.user) && loginUrl() ) {
			var hint = el("p", "loginHint", t("kubes.login") + " ");
			var a = el("a", null, t("kubes.loginlink"));
			a.href = loginUrl();
			hint.appendChild(a);
			info.appendChild(hint);
		}
		sheet.close.title = t("kubes.close");
		fillTools();
	}

	function openSheet( k ) {
		if( !sheet ) buildSheet();
		shown = k;
		fillSheet();
		// l'image tout de suite, la vue 3D par-dessus quand elle est prête
		sheet.still.src = imageUrl(k);
		sheet.still.alt = k.name;
		sheet.still.hidden = false;
		sheet.canvas.style.visibility = "hidden";
		sheet.canvas.style.display = hasGl ? "" : "none";
		sheet.tools.style.visibility = "hidden";
		sheet.back.hidden = false;
		document.documentElement.classList.add("kubeViewOpen");
		sheet.close.focus();
		if( !hasGl ) return;
		withViewer(function( v ) {
			if( shown !== k ) return;
			if( !v ) {
				sheet.canvas.style.display = "none";
				return;
			}
			v.onChange = fillTools;
			v.open(sheet.canvas, "/api/kubes/" + k.id + "/model?v=" + k.version, function( ok ) {
				if( shown !== k ) return;
				if( !ok ) {
					sheet.canvas.style.display = "none";
					return;
				}
				sheet.canvas.style.visibility = "";
				sheet.still.hidden = true;
				sheet.tools.style.visibility = "";
				fillTools();
			});
		});
	}

	function closeSheet() {
		if( !shown ) return;
		shown = null;
		sheet.back.hidden = true;
		document.documentElement.classList.remove("kubeViewOpen");
		if( window.G55KubeView ) window.G55KubeView.close();
	}

	function render() {
		grid.textContent = "";
		for( var i = 0; i < cards.length; i++ ) grid.appendChild(card(cards[i]));
	}

	function load( append ) {
		var id = ++loading;
		if( !append ) offset = 0;
		more.disabled = true;
		fetch("/api/kubes?view=" + view + "&offset=" + offset + (query ? "&q=" + encodeURIComponent(query) : ""), { credentials: "same-origin", cache: "no-store" }).then(function( r ) {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( o ) {
			if( id != loading ) return;
			cards = append ? cards.concat(o.kubes) : o.kubes;
			offset = cards.length;
			render();
			setNote(cards.length == 0 ? (query ? "kubes.nomatch" : "kubes.empty") : null);
			// al azar: otra tirada; si no, lo que sigue de la lista
			more.textContent = t(view == "random" ? "kubes.shuffle" : "kubes.more");
			more.parentNode.style.display = view == "random" ? (cards.length ? "" : "none") : (o.more ? "" : "none");
			more.disabled = false;
		}).catch(function() {
			if( id != loading ) return;
			setNote("kubes.error");
			more.disabled = false;
		});
	}

	function showView( v ) {
		view = v;
		var bs = tabs.querySelectorAll("button[data-view]");
		for( var i = 0; i < bs.length; i++ ) bs[i].classList.toggle("on", bs[i].getAttribute("data-view") === v);
		load(false);
	}

	var bs = tabs.querySelectorAll("button[data-view]");
	for( var i = 0; i < bs.length; i++ ) bs[i].onclick = function() {
		// la moderacion (staff) esconde la galeria mientras se usa
		document.getElementById("kubes-public").style.display = "";
		if( G.kubesStaff ) G.kubesStaff.hide();
		showView(this.getAttribute("data-view"));
	};
	more.onclick = function() { load(view != "random"); };

	// la recherche : un peu après la dernière touche, sur la liste affichée
	G.kubesQuery = function() { return query; };
	function translateSearch() {
		search.placeholder = t("kubes.search");
		search.setAttribute("aria-label", t("kubes.search"));
	}
	translateSearch();
	search.oninput = function() {
		clearTimeout(searchTimer);
		searchTimer = setTimeout(function() {
			var q = search.value.trim();
			if( q == query ) return;
			query = q;
			if( G.kubesStaff && G.kubesStaff.shown() ) G.kubesStaff.reload();
			else load(false);
		}, 250);
	};

	var onLang = G.onLang;
	G.onLang = function( l ) {
		if( onLang ) onLang(l);
		render();
		setNote(noteKey);
		more.textContent = t(view == "random" ? "kubes.shuffle" : "kubes.more");
		translateSearch();
		if( shown ) fillSheet();
	};

	G.session().then(function( s ) {
		session = s;
		// sans compte : pas de like, une ligne pour se connecter
		var login = document.getElementById("kubes-login");
		if( !(s && s.user) && loginUrl() ) {
			login.querySelector("a").href = loginUrl();
			login.hidden = false;
		}
		// la pagina de moderacion: el servidor solo se la manda al staff
		if( s && s.staff === true ) {
			var sc = document.createElement("script");
			sc.src = "/api/kubes/staff.js";
			document.body.appendChild(sc);
		}
		showView("latest");
	});
})();
