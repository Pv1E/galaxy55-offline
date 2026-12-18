// Moderacion de la galeria de kubes (pagina /kubes), para el staff (GALAXY55_OPERATORS): el servidor Node solo le manda este script a
// el (GET /api/kubes/staff.js, KubeGalleryHttp) y comprueba el rol en cada peticion. No esta entre los archivos del sitio. La busqueda
// es la de la pagina (kubes.js, G.kubesQuery): vale para la lista que se ve.
(function() {
	"use strict";
	var G = window.G55;
	var T = {
		fr: {
			"tab": "Modération",
			"pending": "À valider", "refused": "Refusés", "online": "En ligne", "withdrawn": "Retirés",
			"empty": "Rien ici.",
			"approve": "Valider", "refuse": "Refuser", "unrefuse": "Annuler le refus", "takedown": "Retirer de la page",
			"download": "Télécharger",
			"faces": "Faces du kube",
			"state.pending": "En attente", "state.approved": "Validé", "state.refused": "Refusé", "state.previous": "Version précédente",
			"online.version": "En ligne",
			"modified": "Modifié",
			"new": "Nouveau",
			"by": "par", "front": "Devant", "back": "Derrière et dessous", "nodesc": "pas de description", "file": "fichier", "likes": "likes", "sent": "envoyé le", "published": "publié le", "withdrawn.on": "retiré le",
			"impl": "Mise en jeu :", "impl.": "Pas décidé", "impl.planned": "Ajout prévu", "impl.declined": "Ajout non prévu", "impl.done": "Implémenté",
			"delete": "Supprimer", "delete.ask": "Supprimer définitivement ce kube ?", "cancel": "Annuler",
			"changed": "Ce kube a changé entre-temps : la liste est rechargée.",
			"gone": "Ce kube a déjà été supprimé.",
			"error": "Le serveur n'a pas pu le faire.",
			"more": "Voir plus"
		},
		en: {
			"tab": "Moderation",
			"pending": "To review", "refused": "Refused", "online": "Online", "withdrawn": "Withdrawn",
			"empty": "Nothing here.",
			"approve": "Approve", "refuse": "Refuse", "unrefuse": "Undo refusal", "takedown": "Take off the page",
			"download": "Download",
			"faces": "Kube faces",
			"state.pending": "Pending", "state.approved": "Approved", "state.refused": "Refused", "state.previous": "Previous version",
			"online.version": "Online",
			"modified": "Modified",
			"new": "New",
			"by": "by", "front": "Front", "back": "Back and bottom", "nodesc": "no description", "file": "file", "likes": "likes", "sent": "sent on", "published": "published on", "withdrawn.on": "withdrawn on",
			"impl": "In the game:", "impl.": "Not decided", "impl.planned": "Planned", "impl.declined": "Not planned", "impl.done": "Implemented",
			"delete": "Delete", "delete.ask": "Delete this kube for good?", "cancel": "Cancel",
			"changed": "This kube changed in the meantime: the list is reloaded.",
			"gone": "This kube was already deleted.",
			"error": "The server could not do it.",
			"more": "Show more"
		},
		es: {
			"tab": "Moderación",
			"pending": "Por validar", "refused": "Rechazados", "online": "Publicados", "withdrawn": "Retirados",
			"empty": "Nada por aquí.",
			"approve": "Validar", "refuse": "Rechazar", "unrefuse": "Anular el rechazo", "takedown": "Quitar de la página",
			"download": "Descargar",
			"faces": "Caras del kube",
			"state.pending": "Pendiente", "state.approved": "Validado", "state.refused": "Rechazado", "state.previous": "Versión anterior",
			"online.version": "Publicado",
			"modified": "Modificado",
			"new": "Nuevo",
			"by": "de", "front": "Delante", "back": "Detrás y abajo", "nodesc": "sin descripción", "file": "archivo", "likes": "me gusta", "sent": "enviado el", "published": "publicado el", "withdrawn.on": "retirado el",
			"impl": "En el juego:", "impl.": "Sin decidir", "impl.planned": "Previsto", "impl.declined": "No previsto", "impl.done": "Implementado",
			"delete": "Borrar", "delete.ask": "¿Borrar este kube para siempre?", "cancel": "Cancelar",
			"changed": "Este kube ha cambiado mientras tanto: se recarga la lista.",
			"gone": "Este kube ya se había borrado.",
			"error": "El servidor no ha podido hacerlo.",
			"more": "Ver más"
		}
	};
	function t( k ) { var l = T[G.lang()] || T.en; return l[k] != null ? l[k] : (T.en[k] != null ? T.en[k] : k); }

	var css = document.createElement("style");
	css.textContent = [
		".kubeTabs button.staff { margin-left: auto; }",
		"#kubes-staff .sub { margin: 0 4px 10px; }",
		"#kubes-staff .msg { margin: 0 4px 10px; color: #ffd76a; }",
		".staffKube { margin: 0 4px 10px; background: var(--slate); border-radius: 2px; box-shadow: 0 0 1px #000; padding: 8px 10px; color: var(--cream); }",
		".staffKube .head { display: flex; gap: 8px; align-items: baseline; flex-wrap: wrap; margin-bottom: 6px; }",
		".staffKube .head b { font: 700 20px/1.1 var(--cond); color: #fff; }",
		".staffKube .head .tag { padding: 0 6px; border-radius: 2px; background: var(--gold); color: #2a1406; font: bold 11px/16px Arial, sans-serif; }",
		".staffKube .head .tag.new { background: var(--key); color: #fff; }",
		".staffKube .versions { display: flex; gap: 10px; flex-wrap: wrap; }",
		".staffKube .ver { width: 392px; background: var(--box-dark); border-radius: 2px; padding: 6px; text-align: center; font-size: 11px; }",
		".staffKube .ver .views { display: flex; justify-content: center; gap: 4px; margin: 4px 0; }",
		".staffKube .ver figure { margin: 0; }",
		".staffKube .ver figcaption { font-size: 10px; opacity: 0.75; }",
		".staffKube .ver .noback { display: flex; align-items: center; justify-content: center; width: 186px; height: 186px; opacity: 0.6; }",
		".staffKube .ver.cur { box-shadow: 0 0 0 1px var(--gold); }",
		".staffKube .ver .st { font: 700 15px var(--cond); color: #fff; }",
		".staffKube .ver img { display: block; width: 186px; height: 186px; background: radial-gradient(#3d4448, #24282b 70%); }",
		".staffKube .ver .smallButton { margin-top: 4px; }",
		".staffKube .ver .desc { margin: 4px 2px; font-style: italic; color: #fff; overflow-wrap: anywhere; }",
		".staffKube .ver .desc.none { color: inherit; opacity: 0.6; }",
		".staffKube .ver .faces { margin: 4px 0; }",
		".staffKube .ver .faces .row { display: flex; justify-content: center; gap: 4px; flex-wrap: wrap; margin-top: 2px; min-height: 40px; }",
		".staffKube .ver .faces canvas { width: 40px; height: 40px; image-rendering: pixelated;",
		"	background: repeating-conic-gradient(#3d4448 0% 25%, #24282b 0% 50%) 0 0 / 10px 10px; }",
		".staffKube .info { margin: 6px 0; font-size: 11px; }",
		".staffKube .acts { display: flex; gap: 6px; align-items: center; flex-wrap: wrap; }",
		".staffKube .acts .bigButton { width: auto; display: inline-block; }",
		".staffKube .acts .bigButton.gold { font-size: 16px; padding: 4px 16px; }",
		".staffKube .acts .bigButton.danger { background: #b8372d; }",
		".staffKube .acts .bigButton.danger:hover { background: #cf4337; color: #fff; }",
		".staffKube .acts .confirm { display: inline-flex; gap: 6px; align-items: center; flex-wrap: wrap; }",
		".staffKube .acts .ask { font-weight: bold; color: #fff; }",
		".staffKube .impls { display: inline-flex; gap: 3px; flex-wrap: wrap; }",
		".staffKube .impls button { padding: 4px 10px; border: 0; border-radius: 2px; background: var(--box-dark); color: var(--cream); cursor: pointer;",
		"	font: bold 12px Arial, sans-serif; box-shadow: 0 0 1px #000; }",
		".staffKube .impls button:hover { color: var(--gold); }",
		".staffKube .impls button.on { color: #fff; cursor: default; background: var(--key); }",
		".staffKube .impls button.on.planned { background: #b9861f; }",
		".staffKube .impls button.on.declined { background: #b8372d; }",
		".staffKube .impls button.on.done { background: #3f9b2f; }"
	].join("\n");
	document.head.appendChild(css);

	var tabs = document.getElementById("kubes-tabs");
	var pub = document.getElementById("kubes-public");
	var tab = document.createElement("button");
	tab.type = "button";
	tab.className = "staff";
	tabs.appendChild(tab);
	var panel = document.createElement("div");
	panel.id = "kubes-staff";
	panel.style.display = "none";
	pub.parentNode.appendChild(panel);

	var list = "pending", data = null, offset = 0, msgKey = null;

	function el( tag, cls, text ) {
		var e = document.createElement(tag);
		if( cls ) e.className = cls;
		if( text != null ) e.textContent = text;
		return e;
	}

	function day( ms ) {
		return ms == null ? "" : new Date(ms).toLocaleString(G.lang(), { dateStyle: "short", timeStyle: "short" });
	}

	function show() {
		var bs = tabs.querySelectorAll("button");
		for( var i = 0; i < bs.length; i++ ) bs[i].classList.toggle("on", bs[i] === tab);
		pub.style.display = "none";
		panel.style.display = "";
		load(false);
	}

	G.kubesStaff = {
		hide: function() { panel.style.display = "none"; tab.classList.remove("on"); },
		shown: function() { return panel.style.display != "none"; },
		reload: function() { load(false); },
		show: show
	};
	tab.onclick = show;

	function load( append ) {
		if( !append ) offset = 0;
		var q = G.kubesQuery ? G.kubesQuery() : "";
		fetch("/api/kubes/staff?list=" + list + "&offset=" + offset + (q ? "&q=" + encodeURIComponent(q) : ""), { credentials: "same-origin", cache: "no-store" }).then(function( r ) {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( o ) {
			if( append && data ) o.kubes = data.kubes.concat(o.kubes);
			data = o;
			offset = o.kubes.length;
			render();
		}).catch(function() {
			msgKey = "error";
			render();
		});
	}

	function version( k, v, which ) {
		var box = el("div", "ver" + (which == "cur" ? " cur" : ""));
		var st = which == "old" && v.state == "approved" ? t("online.version") : t("state." + v.state);
		box.appendChild(el("div", "st", st + " · v" + v.version));
		// devant (la imagen de la pagina) y el otro lado con lo de abajo
		var views = el("div", "views");
		var parts = [["", "front"], ["-back", "back"]];
		for( var i = 0; i < parts.length; i++ ) {
			var fig = el("figure");
			if( parts[i][0] == "" || v.back ) {
				var img = el("img");
				img.src = "/api/kubes/staff/" + k.id + "/" + which + parts[i][0] + ".png?v=" + v.version;
				img.alt = v.name + " (" + t(parts[i][1]) + ")";
				fig.appendChild(img);
			} else fig.appendChild(el("div", "noback", "—"));
			fig.appendChild(el("figcaption", null, t(parts[i][1])));
			views.appendChild(fig);
		}
		box.appendChild(views);
		box.appendChild(faces(k, v, which));
		box.appendChild(el("div", null, v.name));
		box.appendChild(el("div", "desc" + (v.desc ? "" : " none"), v.desc || t("nodesc")));
		box.appendChild(el("div", null, t("sent") + " " + day(v.sent) + " · " + Math.ceil(v.size / 1024) + " Ko"));
		var dl = el("a", "smallButton", t("download"));
		dl.href = "/api/kubes/staff/" + k.id + "/" + which + ".kube";
		dl.setAttribute("download", "");
		box.appendChild(dl);
		return box;
	}

	// las caras del propio .kube, leidas por el servidor (.model): las que ensenan la vista 3D de la pagina y el juego. Las imagenes
	// de encima las hace el editor del jugador, aparte del .kube: no dicen lo que hay dentro
	function faces( k, v, which ) {
		var box = el("div", "faces");
		box.appendChild(el("div", null, t("faces")));
		var row = el("div", "row");
		box.appendChild(row);
		fetch("/api/kubes/staff/" + k.id + "/" + which + ".model?v=" + v.version, { credentials: "same-origin", cache: "no-store" }).then(function( r ) {
			if( !r.ok ) throw r.status;
			return r.json();
		}).then(function( m ) {
			var bytes = atob(m.faces), S = 32, FB = S * S * 4;
			m.used.forEach(function( f ) {
				var c = document.createElement("canvas");
				c.width = c.height = S;
				var cx = c.getContext("2d"), img = cx.createImageData(S, S);
				// cada pixel en ARGB de 32 bits (KubeCore), en little endian: b, g, r, a
				for( var i = 0; i < S * S; i++ ) {
					var o = f * FB + i * 4;
					img.data[i * 4] = bytes.charCodeAt(o + 2);
					img.data[i * 4 + 1] = bytes.charCodeAt(o + 1);
					img.data[i * 4 + 2] = bytes.charCodeAt(o);
					img.data[i * 4 + 3] = bytes.charCodeAt(o + 3);
				}
				cx.putImageData(img, 0, 0);
				row.appendChild(c);
			});
		}).catch(function() {
			row.appendChild(el("span", null, t("error")));
		});
		return box;
	}

	function act( k, body ) {
		msgKey = null;
		fetch("/api/kubes/staff/" + k.id, { method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) })
			.then(function( r ) {
				if( r.status == 409 ) msgKey = "changed";
				// otro moderador lo ha borrado antes
				else if( r.status == 404 && body.action == "delete" ) msgKey = "gone";
				else if( !r.ok ) msgKey = "error";
			}).catch(function() { msgKey = "error"; }).then(function() { load(false); });
	}

	function button( label, cls, f ) {
		var b = el("button", cls, label);
		b.type = "button";
		b.onclick = function() { b.disabled = true; f(); };
		return b;
	}

	function entry( k ) {
		var e = el("div", "staffKube");
		var head = el("div", "head");
		head.appendChild(el("b", null, k.cur.name));
		// una version validada espera a la que la sustituye: es una modificacion
		if( k.cur.state == "pending" ) head.appendChild(el("span", "tag" + (k.old && k.old.state == "approved" ? "" : " new"), t(k.old && k.old.state == "approved" ? "modified" : "new")));
		head.appendChild(el("span", null, t("by") + " " + k.author));
		e.appendChild(head);
		var vs = el("div", "versions");
		if( k.old ) vs.appendChild(version(k, k.old, "old"));
		vs.appendChild(version(k, k.cur, "cur"));
		e.appendChild(vs);
		var info = [t("file") + " " + k.file + ".kube", k.likes + " " + t("likes")];
		if( k.published != null ) info.push(t("published") + " " + day(k.published));
		if( k.withdrawn != null ) info.push(t("withdrawn.on") + " " + day(k.withdrawn));
		e.appendChild(el("div", "info", info.join(" · ")));
		var acts = el("div", "acts");
		if( k.withdrawn == null ) {
			var v = k.cur.version;
			if( k.cur.state == "pending" ) {
				acts.appendChild(button(t("approve"), "bigButton gold", function() { act(k, { action: "approve", version: v }); }));
				acts.appendChild(button(t("refuse"), "bigButton", function() { act(k, { action: "refuse", version: v }); }));
			} else if( k.cur.state == "refused" )
				acts.appendChild(button(t("unrefuse"), "bigButton", function() { act(k, { action: "unrefuse", version: v }); }));
			else if( k.cur.state == "approved" )
				acts.appendChild(button(t("takedown"), "bigButton", function() { act(k, { action: "refuse", version: v }); }));
		}
		// retirado por su autor, o rechazado sin version de antes en la pagina: el staff lo puede borrar (nada se borra solo), tras
		// confirmarlo aqui mismo
		if( k.withdrawn != null || (k.cur.state == "refused" && !(k.old && k.old.state == "approved")) ) {
			var cv = k.cur.version;
			var del = el("button", "bigButton danger", t("delete"));
			del.type = "button";
			del.onclick = function() {
				var ask = el("span", "confirm");
				ask.appendChild(el("span", "ask", t("delete.ask")));
				ask.appendChild(button(t("delete"), "bigButton danger", function() { act(k, { action: "delete", version: cv }); }));
				var no = el("button", "bigButton", t("cancel"));
				no.type = "button";
				no.onclick = function() { ask.parentNode.replaceChild(del, ask); del.focus(); };
				ask.appendChild(no);
				del.parentNode.replaceChild(ask, del);
				no.focus();
			};
			acts.appendChild(del);
		}
		// la puesta en el juego: un boton por estado, el actual marcado
		acts.appendChild(el("span", null, t("impl")));
		var impls = el("span", "impls");
		data.impls.forEach(function( impl ) {
			if( impl === k.impl ) {
				var cur = el("button", "on " + impl, t("impl." + impl));
				cur.type = "button";
				cur.setAttribute("aria-pressed", "true");
				impls.appendChild(cur);
			} else impls.appendChild(button(t("impl." + impl), null, function() { act(k, { action: "impl", impl: impl }); }));
		});
		acts.appendChild(impls);
		e.appendChild(acts);
		return e;
	}

	function render() {
		tab.textContent = t("tab");
		var pending = data && data.counts ? data.counts.pending : 0;
		if( pending ) tab.appendChild(el("span", "count", String(pending)));
		panel.textContent = "";
		var sub = el("div", "kubeTabs sub");
		["pending", "refused", "online", "withdrawn"].forEach(function( l ) {
			var b = el("button", l == list ? "on" : null, t(l));
			b.type = "button";
			if( data && data.counts ) b.appendChild(el("span", "count", String(data.counts[l])));
			b.onclick = function() { list = l; msgKey = null; load(false); };
			sub.appendChild(b);
		});
		panel.appendChild(sub);
		if( msgKey ) panel.appendChild(el("p", "msg", t(msgKey)));
		if( !data ) return;
		if( data.list != list ) return;
		if( data.kubes.length == 0 ) panel.appendChild(el("p", "kubesNote", t("empty")));
		for( var i = 0; i < data.kubes.length; i++ ) panel.appendChild(entry(data.kubes[i]));
		if( data.more ) {
			var p = el("p", "kubesMore");
			p.appendChild(button(t("more"), "smallButton", function() { load(true); }));
			panel.appendChild(p);
		}
	}

	var onLang = G.onLang;
	G.onLang = function( l ) {
		if( onLang ) onLang(l);
		render();
	};

	// el contador de la pestana: lo que espera una decision
	render();
	// /kubes#moderation: el enlace Moderation de la barra Eternaltwin (bar.js) desde otra pagina abre esta pestana
	if( location.hash == "#moderation" ) {
		show();
		try { history.replaceState(null, "", location.pathname + location.search); } catch( e ) {}
	}
	fetch("/api/kubes/staff?list=pending", { credentials: "same-origin", cache: "no-store" }).then(function( r ) {
		return r.ok ? r.json() : null;
	}).then(function( o ) {
		if( o && !data ) {
			data = o;
			render();
		}
	}).catch(function() {});
})();
