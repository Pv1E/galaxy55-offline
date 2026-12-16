// Page Kubes (/kubes) : les kubes des joueurs validés par l'équipe (GET /api/kubes), avec un like par compte. Pour le staff, le
// serveur ajoute la modération (/api/kubes/staff.js, envoyé à lui seul).
(function() {
	"use strict";
	if( document.documentElement.className.split(" ").indexOf("on-kubes") < 0 ) return;
	var G = window.G55;
	var t = G.t;
	var grid = document.getElementById("kubes-grid");
	var note = document.getElementById("kubes-note");
	var more = document.getElementById("kubes-more");
	var tabs = document.getElementById("kubes-tabs");
	var view = "latest", offset = 0, cards = [], session = null, loading = 0, noteKey = null;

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

	function loginUrl() { return "/oauth/login?next=" + encodeURIComponent("/kubes"); }

	function card( k ) {
		var c = el("div", "kubeCard");
		var pic = el("div", "pic");
		var img = el("img");
		img.src = "/api/kubes/" + k.id + "/image?v=" + k.version;
		img.alt = k.name;
		img.loading = "lazy";
		pic.appendChild(img);
		c.appendChild(pic);
		if( k.mine ) c.appendChild(el("span", "mine", t("kubes.mine")));
		c.appendChild(el("div", "name", k.name));
		var by = el("div", "by", t("kubes.by") + " ");
		by.appendChild(el("b", null, k.author));
		c.appendChild(by);
		if( k.impl ) c.appendChild(el("div", "impl " + k.impl, t("kubes.impl." + k.impl)));
		var user = session && session.user;
		var like = el(user ? "button" : "a", "like" + (k.liked ? " on" : ""), String(k.likes));
		like.title = user ? t("kubes.like") : t("kubes.login");
		if( !user ) like.href = loginUrl();
		else {
			like.type = "button";
			if( k.mine ) like.disabled = true;
			else like.onclick = function() { toggleLike(k, like); };
		}
		c.appendChild(document.createElement("div")).appendChild(like);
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
			b.textContent = String(k.likes);
			b.classList.toggle("on", k.liked);
		});
	}

	function render() {
		grid.textContent = "";
		for( var i = 0; i < cards.length; i++ ) grid.appendChild(card(cards[i]));
	}

	function load( append ) {
		var id = ++loading;
		if( !append ) offset = 0;
		more.disabled = true;
		fetch("/api/kubes?view=" + view + "&offset=" + offset, { credentials: "same-origin", cache: "no-store" }).then(function( r ) {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( o ) {
			if( id != loading ) return;
			cards = append ? cards.concat(o.kubes) : o.kubes;
			offset = cards.length;
			render();
			setNote(cards.length == 0 ? "kubes.empty" : null);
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

	var onLang = G.onLang;
	G.onLang = function( l ) {
		if( onLang ) onLang(l);
		render();
		setNote(noteKey);
		more.textContent = t(view == "random" ? "kubes.shuffle" : "kubes.more");
	};

	G.session().then(function( s ) {
		session = s;
		var login = document.getElementById("nav-login");
		if( login && s && s.login ) login.href = s.login + "?next=" + encodeURIComponent("/kubes");
		// la pagina de moderacion: el servidor solo se la manda al staff
		if( s && s.staff === true ) {
			var sc = document.createElement("script");
			sc.src = "/api/kubes/staff.js";
			document.body.appendChild(sc);
		}
		showView("latest");
	});
})();
