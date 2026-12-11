/* AURI · REDES (parte 1)
   Redes opcionales dentro de un libro: la autoría crea personajes y publicaciones (hechas a mano) y quien lee las ve al
   final de cada capítulo, con un botón «Redes». Va aparte de app.js, como desk.js, y usa sus funciones globales.
   Datos: supabase/123_redes.sql (redes_books, redes_chars, redes_posts). */
(function () {
  'use strict';
  const $1 = (s, r) => (r || document).querySelector(s);
  const store = {
    get(k, f) { try { const v = AST.getItem(k); return v ? JSON.parse(v) : f; } catch (e) { return f; } },
    set(k, v) { try { AST.setItem(k, JSON.stringify(v)); } catch (e) { /* sin espacio: no se guarda, no pasa nada */ } }
  };
  const K_SEEN = 'auri.redes.seen', K_LIKE = 'auri.redes.likes';
  const uid = sid => sUuid(sid);
  /** Por ahora solo la Owner y las cuentas de prueba que ella habilite (mismo acceso que la tienda). Para abrirlo a todo el mundo: que esto devuelva true */
  const on = () => typeof passOn === 'function' && passOn();
  const closed = () => `<main class="page"><p class="helper">${t('Esta función todavía no está disponible.')}</p></main>`;
  const META = {};                                   // sid → { on, at }   (¿el libro tiene redes activas?)
  const NEWP = {};                                   // sid:n → true si hay publicaciones de ese capítulo
  let FD = { sid: '', n: 0, ok: false, chars: [], posts: [], unl: [], err: '', at: 0 }, FDL = false;        // lo que ve quien lee
  let ED = { sid: '', ok: false, on: true, chars: [], posts: [], err: '', at: 0 }, EDL = false;    // lo que edita la autoría
  const repaintIf = prefix => { if ((location.hash || '').startsWith(prefix)) { try { KEEP = true; } catch (e) { /* */ } render(); } };

  /* ---- marcadores TN/TA/TP… dentro de los textos de redes (solo si el libro usa tarjeta de personaje lector) ---- */
  function fillText(sid, text) {
    const st = findStory(sid), s = String(text == null ? '' : text);
    if (!st || !st.useReaderCharacter) return s;
    return fillHE(fillTN(s, (S.character && S.character.name) || t('Lectora')), S.character, true);       // en Redes, «ta» en minúscula también cuenta
  }
  const nl2 = s => esc(s).replace(/\n/g, '<br>');

  /* ---- avatares ---- */
  const palette = ['#8C6BD9', '#2F3E8F', '#D9645F', '#2E7D6B', '#E0873F', '#C95E7C'];
  const avBg = c => palette[(String(c.name || '').length + String(c.handle || 'a').charCodeAt(0)) % palette.length];
  const avHTML = (c, size) => c.avatar
    ? `<img class="rs-av" style="width:${size}px;height:${size}px" src="${esc(c.avatar)}" alt="" loading="lazy" draggable="false">`
    : `<span class="rs-av rs-av-i" style="width:${size}px;height:${size}px;background:${avBg(c)};font-size:${Math.round(size * .42)}px" aria-hidden="true">${esc(String(c.name || '?').trim().charAt(0).toUpperCase())}</span>`;

  /* ---- iconos ---- */
  const IC = {
    back: '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15 18l-6-6 6-6"></path></svg>',
    heart: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 20s-7-4.4-9-9.2C1.6 7.4 3.8 4 7.2 4c2 0 3.7 1.1 4.8 2.8C13.1 5.1 14.8 4 16.8 4 20.2 4 22.4 7.4 21 10.8 19 15.6 12 20 12 20z"></path></svg>',
    plus: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 5v14M5 12h14"></path></svg>',
    img: '<svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="16" rx="3"></rect><circle cx="9" cy="10" r="2"></circle><path d="M21 16l-5-5-9 9"></path></svg>',
    app: '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="4" y="3.5" width="16" height="17" rx="3.5"></rect><circle cx="9" cy="9" r="1.6"></circle><path d="M7.5 15.5l3-3 2.5 2.5 3-3.5"></path></svg>'
  };

  /* =================================================================
     QUIEN LEE · botón al final del capítulo
     ================================================================= */
  const seenOf = sid => store.get(K_SEEN, {})[sid] || [];
  const markSeen = (sid, n) => { const all = store.get(K_SEEN, {}), l = all[sid] || []; if (!l.includes(n)) { all[sid] = [...l, n].slice(-400); store.set(K_SEEN, all); } };

  /** Hueco que se rellena solo si el libro tiene redes activas; va dentro del pie del capítulo */
  window.redesSlot = (sid, idx) => { if (!on()) return ''; setTimeout(() => redesFill(sid, idx + 1), 0); return `<div class="rs-slot" data-rs-sid="${esc(sid)}" data-rs-n="${idx + 1}"></div>`; };
  async function redesFill(sid, n) {
    const u = uid(sid); if (!u || !cloud()) return;
    const paint = () => {
      const el = $1(`.rs-slot[data-rs-sid="${CSS.escape(sid)}"][data-rs-n="${n}"]`); if (!el || !META[sid] || !META[sid].on) return;
      const fresh = !!NEWP[sid + ':' + n] && !seenOf(sid).includes(n);
      el.innerHTML = `<a class="button secondary rs-btn" data-dir="next" href="#/redes/${esc(sid)}/${n}">${IC.app}<span>${t('Redes')}</span>${fresh ? `<i class="rs-dot" role="img" aria-label="${esc(t('Hay publicaciones nuevas'))}"></i>` : ''}</a>`;
    };
    try {
      if (!META[sid] || Date.now() - META[sid].at > 120000) {
        const r = await sbApi('/rest/v1/redes_books?select=enabled&story_id=eq.' + u);
        META[sid] = { on: !!(r.ok && Array.isArray(r.data) && r.data[0] && r.data[0].enabled), at: Date.now() };
      }
      if (!META[sid].on) return;
      if (NEWP[sid + ':' + n] === undefined) {
        const r2 = await sbApi('/rest/v1/redes_posts?select=id&story_id=eq.' + u + '&chapter=eq.' + n + '&limit=1');
        NEWP[sid + ':' + n] = !!(r2.ok && Array.isArray(r2.data) && r2.data.length);
      }
      paint();
    } catch (e) { /* sin conexión: simplemente no aparece el botón */ }
  }
  /** Etiqueta «Tiene redes» en la ficha del libro */
  window.redesChip = async sid => {
    const u = uid(sid); if (!on() || !u || !cloud()) return;
    try {
      if (!META[sid] || Date.now() - META[sid].at > 120000) {
        const r = await sbApi('/rest/v1/redes_books?select=enabled&story_id=eq.' + u);
        META[sid] = { on: !!(r.ok && Array.isArray(r.data) && r.data[0] && r.data[0].enabled), at: Date.now() };
      }
      const host = $1('.rs-chip-host'); if (host && META[sid].on && !host.querySelector('.rs-chip')) host.insertAdjacentHTML('beforeend', `<span class="tag rs-chip">${esc(t('Tiene redes'))}</span>`);
    } catch (e) { /* nada */ }
  };

  /* =================================================================
     QUIEN LEE · feed y perfiles
     ================================================================= */
  async function loadFeed(sid, n) {
    const u = uid(sid); if (!u) { FD = { at: Date.now(), sid, n, ok: true, chars: [], posts: [], err: t('Este libro todavía no está en la nube.') }; return repaintIf('#/redes/' + sid); }
    try {
      const [a, b, c, d] = await Promise.all([
        sbApi('/rest/v1/redes_books?select=enabled&story_id=eq.' + u),
        sbApi('/rest/v1/redes_chars?select=*&story_id=eq.' + u + '&order=pos,created_at'),
        sbApi('/rest/v1/redes_posts?select=*&story_id=eq.' + u + '&chapter=lte.' + n + '&order=chapter.desc,pos.desc&limit=60'),
        sbApi('/rest/v1/redes_unlocks?select=chapter&story_id=eq.' + u).catch(() => ({ ok: false }))]);
      const unl = d && d.ok && Array.isArray(d.data) ? d.data.map(x => x.chapter) : [];
      if (!a.ok || !b.ok || !c.ok) FD = { at: Date.now(), sid, n, ok: true, chars: [], posts: [], err: /redes_/.test(JSON.stringify([a.data, b.data, c.data])) ? t('Falta correr el SQL 123 en Supabase.') : t('No se pudo cargar. Revisa tu conexión.') };
      else { FD = { at: Date.now(), sid, n, ok: true, chars: b.data, posts: c.data, err: '', unl, on: !!(a.data[0] && a.data[0].enabled) }; markSeen(sid, n); NEWP[sid + ':' + n] = c.data.some(p => p.chapter === n); }
    } catch (e) { FD = { at: Date.now(), sid, n, ok: true, chars: [], posts: [], err: t('No se pudo cargar. Revisa tu conexión.') }; }
    repaintIf('#/redes/' + sid);
  }
  /* ---- fotos borrosas: se desbloquean por capítulo (permanente) ---- */
  const AD_ON = false;                     // el anuncio sigue apagado hasta tener dominio propio y red de anuncios (ver docs); al prenderlo aparece el botón en la hoja
  const GEM_COST = 8;                      // cuartos de gema = 2 gemas
  const isVip = () => { try { return typeof vipOn === 'function' && vipOn(S.user); } catch (e) { return false; } };
  const locked = p => !!p.image && !isVip() && !isMine(FD.sid) && !(FD.unl || []).includes(p.chapter);
  function unlockSheet(ch) {
    const m = sheet(`<h2>${t('Fotos del capítulo {n}', { n: ch })}</h2>
      <p class="helper">${t('Desbloquea todas las fotos de este capítulo. Es para siempre.')}</p>
      ${AD_ON ? `<button type="button" class="button secondary" data-ad>${t('Ver un anuncio')}</button>` : ''}
      <button type="button" class="button" data-gems>${t('Usar 2 gemas')}</button>
      <p class="helper" data-bal></p><p class="error-line" data-err role="alert"></p>
      <div class="row-btns"><button type="button" class="button ghost" data-no>${t('Ahora no')}</button></div>`);
    const err = $1('[data-err]', m), go = $1('[data-gems]', m);
    const have = () => { const w = (typeof WALLET !== 'undefined' && WALLET) || {}; return (w.cyan || 0) + (w.purple || 0); };
    const paint = () => { $1('[data-bal]', m).textContent = t('Tienes {n} gemas.', { n: qFmt(have()) }); go.disabled = have() < GEM_COST; };
    paint(); if (typeof walletLoad === 'function') walletLoad().then(paint).catch(() => {});
    m.addEventListener('click', async e => {
      if (e.target === m || e.target.closest('[data-no]')) return m.remove();
      if (!e.target.closest('[data-gems]') || go.disabled) return;
      if (typeof isGuest === 'function' && isGuest()) { err.textContent = t('Inicia sesión para desbloquear.'); return; }
      go.disabled = true; err.textContent = '';
      const r = await sbApi('/rest/v1/rpc/redes_unlock', { method: 'POST', body: { p_story: uid(FD.sid), p_chapter: ch } });
      if (!r.ok) { err.textContent = rpcMsg(r); go.disabled = false; return; }
      if (!(FD.unl || []).includes(ch)) FD.unl = [...(FD.unl || []), ch];
      document.querySelectorAll('.modal .rs-in').forEach(x => { const mm = x.closest('.modal'); if (mm) mm.remove(); });
      m.remove(); if (typeof walletLoad === 'function') walletLoad(); toast(t('Fotos desbloqueadas.')); repaintIf('#/redes/' + FD.sid);
    });
  }
  const likesMap = () => store.get(K_LIKE, {});
  const likeCount = p => (p.likes || 0) + (likesMap()[p.id] ? 1 : 0);
  const fmtN = n => n >= 1000000 ? (n / 1000000).toFixed(1).replace('.0', '') + ' M' : n >= 10000 ? Math.round(n / 1000) + ' mil' : n >= 1000 ? (n / 1000).toFixed(1).replace('.0', '').replace('.', ',') + ' mil' : String(n);
  function postHTML(sid, p, ch) {
    const c = FD.chars.find(x => x.id === p.char_id); if (!c) return '';
    const liked = !!likesMap()[p.id];
    return `<article class="rs-post" id="rs-p-${esc(p.id)}">
      <a class="rs-who" href="#/redes/${esc(sid)}/${FD.n}/${esc(c.id)}" data-dir="next">${avHTML(c, 40)}<span><b>${esc(c.name)}</b><small>@${esc(c.handle)}${p.when_txt ? ' · ' + esc(p.when_txt) : ''}</small></span></a>
      ${p.body ? `<p class="rs-text">${nl2(fillText(sid, p.body))}</p>` : ''}
      ${p.image ? (locked(p) ? `<div class="rs-photo lock"><img src="${esc(p.image)}" alt="" loading="lazy" draggable="false"><button type="button" class="button rs-unl" data-rs-act="unlock" data-ch="${p.chapter}">${t('Ver fotos del capítulo {n}', { n: p.chapter })}</button></div>` : `<div class="rs-photo"><img src="${esc(p.image)}" alt="" loading="lazy" draggable="false"></div>`) : ''}
      <div class="rs-acts"><button type="button" class="rs-like ${liked ? 'on' : ''}" data-rs-like="${esc(p.id)}" aria-pressed="${liked}" aria-label="${esc(t('Me gusta'))}">${IC.heart}<span>${fmtN(likeCount(p))}</span></button></div>
    </article>`;
  }
  const bar = (title, sub, back) => `<header class="rs-top"><a class="rs-back" data-dir="back" href="${esc(back)}" aria-label="${esc(t('Volver'))}">${IC.back}</a><div class="rs-tt"><b>${esc(title)}</b>${sub ? `<small>${esc(sub)}</small>` : ''}</div></header>`;

  window.redesView = (sid, n, charId) => {
    if (!on()) return closed();
    n = Math.max(1, parseInt(n, 10) || 1);
    const st = findStory(sid), back = `#/story/${sid}/${n}`;
    if (!FD.ok || FD.sid !== sid || FD.n !== n) return `<div class="rs">${bar(t('Redes'), st ? st.title : '', back)}<p class="rs-msg">${t('Cargando…')}</p></div>`;
    if (FD.err) return `<div class="rs">${bar(t('Redes'), st ? st.title : '', back)}<p class="rs-msg">${esc(FD.err)}</p></div>`;
    if (FD.on === false) return `<div class="rs">${bar(t('Redes'), st ? st.title : '', back)}<p class="rs-msg">${t('Este libro no tiene redes.')}</p></div>`;
    if (charId) return profileHTML(sid, n, charId, st);
    const chips = FD.chars.length ? `<div class="rs-people" role="list" aria-label="${esc(t('Personajes'))}">${FD.chars.map(c => `<a role="listitem" class="rs-person" href="#/redes/${esc(sid)}/${n}/${esc(c.id)}" data-dir="next">${avHTML(c, 56)}<span>${esc(c.name.split(' ')[0])}</span></a>`).join('')}</div>` : '';
    const list = FD.posts.length ? FD.posts.map(p => postHTML(sid, p)).join('') : `<p class="rs-msg">${t('Todavía no hay publicaciones hasta este capítulo.')}</p>`;
    return `<div class="rs">${bar(t('Redes'), (st ? st.title + ' · ' : '') + t('Cap. {n}', { n }), back)}${chips}<div class="rs-feed">${list}</div>${editBar(sid)}</div>`;
  };
  const isMine = sid => { const s = (S.stories || []).find(x => x.id === sid); return !!s; };
  const editBar = (sid, charId) => isMine(sid) ? `<div class="rs-own"><small>${t('Solo la autoría ve este botón')}</small><a class="button rs-add" href="#/rs-edit/${esc(sid)}${charId ? '/post/' + esc(charId) : ''}" data-dir="next">${IC.plus}${t('Agregar publicación')}</a></div>` : '';
  function profileHTML(sid, n, charId, st) {
    const c = FD.chars.find(x => x.id === charId);
    if (!c) return `<div class="rs">${bar(t('Redes'), '', `#/redes/${sid}/${n}`)}<p class="rs-msg">${t('No se encontró este personaje.')}</p></div>`;
    const mine = FD.posts.filter(p => p.char_id === c.id);
    const tiles = mine.length ? `<div class="rs-grid">${mine.map(p => `<button type="button" class="rs-tile" data-rs-open="${esc(p.id)}" aria-label="${esc(t('Abrir publicación'))}">${p.image ? `<img class="${locked(p) ? 'lock' : ''}" src="${esc(p.image)}" alt="" loading="lazy" draggable="false">` : `<span>${esc(fillText(sid, p.body).slice(0, 90))}</span>`}</button>`).join('')}</div>` : `<p class="rs-msg">${t('Todavía no tiene publicaciones hasta este capítulo.')}</p>`;
    return `<div class="rs">${bar('@' + c.handle, '', `#/redes/${sid}/${n}`)}
      <section class="rs-prof"><div class="rs-ph">${avHTML(c, 88)}<div class="rs-stat"><b>${mine.length}</b><small>${t('Publicaciones')}</small></div></div>
      <h2>${esc(c.name)}</h2>${c.bio ? `<p class="rs-bio">${nl2(fillText(sid, c.bio))}</p>` : ''}
      <p class="rs-sub">${st ? t('Personaje de {title}', { title: st.title }) : ''}</p></section>${tiles}${editBar(sid, c.id)}</div>`;
  }
  window.redesLoad = (sid, n) => {
    if (!on()) return;
    n = Math.max(1, parseInt(n, 10) || 1);
    if (FD.sid === sid && FD.n === n && FD.ok && Date.now() - FD.at < 20000) return;       // ya está cargado: así no se vuelve a pedir en cada dibujo
    if (FDL) return; if (FD.sid !== sid || FD.n !== n) FD = { sid, n, ok: false, chars: [], posts: [], err: '', at: 0 };
    FDL = true; loadFeed(sid, n).finally(() => { FDL = false; });
  };

  /* =================================================================
     LA AUTORÍA · pantalla de edición (#/rs-edit/<libro>)
     ================================================================= */
  window.redesEntry = W => {
    if (!on() || !W || !W.id) return '';
    return `<section class="panel ch-entry"><div><strong>${t('Redes')}</strong><div class="helper">${t('Publicaciones de tus personajes, a mano, al final de cada capítulo. Es opcional.')}</div></div><a class="button secondary" href="#/rs-edit/${esc(W.id)}" data-dir="next">${t('Configurar')}</a></section>`;
  };
  async function loadEdit(sid) {
    const u = uid(sid); if (!u) { ED = { at: Date.now(), sid, ok: true, on: false, chars: [], posts: [], err: t('Primero publica o guarda el libro en la nube.') }; return repaintIf('#/rs-edit/' + sid); }
    try {
      const [a, b, c] = await Promise.all([
        sbApi('/rest/v1/redes_books?select=enabled&story_id=eq.' + u),
        sbApi('/rest/v1/redes_chars?select=*&story_id=eq.' + u + '&order=pos,created_at'),
        sbApi('/rest/v1/redes_posts?select=*&story_id=eq.' + u + '&order=chapter.desc,pos.desc&limit=100')]);
      if (!a.ok || !b.ok || !c.ok) ED = { at: Date.now(), sid, ok: true, on: false, chars: [], posts: [], err: /redes_/.test(JSON.stringify([a.data, b.data, c.data])) ? t('Falta correr el SQL 123 en Supabase.') : t('No se pudo cargar. Revisa tu conexión.') };
      else ED = { at: Date.now(), sid, ok: true, on: !(a.data[0] && a.data[0].enabled === false) && !!a.data[0], chars: b.data, posts: c.data, err: '' };
    } catch (e) { ED = { at: Date.now(), sid, ok: true, on: false, chars: [], posts: [], err: t('No se pudo cargar. Revisa tu conexión.') }; }
    repaintIf('#/rs-edit/' + sid);
  }
  window.redesEditLoad = (sid, c, d) => {
    if (!on()) return;
    if (ED.sid === sid && ED.ok && Date.now() - ED.at < 60000) return;
    if (EDL) return; if (ED.sid !== sid) ED = { sid, ok: false, on: true, chars: [], posts: [], err: '', at: 0 };
    EDL = true; loadEdit(sid).then(() => { if (c === 'post' && d && !$1('.modal')) { const ch = ED.chars.find(x => x.id === d); if (ch) postSheet(null, ch.id); } }).finally(() => { EDL = false; });
  };
  window.redesEditView = sid => {
    if (!on()) return closed();
    const st = (S.stories || []).find(x => x.id === sid);
    const head = `<main class="page"><p><a class="link-btn" data-dir="back" href="#/write/${esc(sid)}">← ${t('Volver al libro')}</a></p><h1>${t('Redes')}</h1><p class="helper">${st ? esc(st.title) : ''}</p>`;
    if (!st) return head + `<p class="error-line">${t('No se encontró este libro en tu cuenta.')}</p></main>`;
    if (!ED.ok || ED.sid !== sid) return head + `<p class="helper">${t('Cargando…')}</p></main>`;
    if (ED.err) return head + `<p class="error-line">${esc(ED.err)}</p></main>`;
    const nameOf = id => (ED.chars.find(c => c.id === id) || {}).name || '';
    return head + `
    <section class="panel"><div class="toggle-line"><div><strong>${t('Mostrar el botón «Redes» a quien lee')}</strong><div class="helper">${t('Aparece al final de cada capítulo. Si lo apagas, tus publicaciones se guardan pero nadie las ve.')}</div></div>
      <button type="button" role="switch" class="switch" aria-checked="${ED.on}" data-rs-act="toggle" aria-label="${esc(t('Mostrar el botón «Redes» a quien lee'))}"></button></div></section>
    <section class="panel"><h3 style="margin-bottom:8px">${t('Personajes')} <span class="helper" style="display:inline">· ${ED.chars.length}/12</span></h3>
      ${ED.chars.map(c => `<div class="rs-ed-row">${avHTML(c, 44)}<div class="rs-ed-t"><b>${esc(c.name)}</b><small>@${esc(c.handle)}</small></div><button type="button" class="button ghost sm" data-rs-act="char" data-id="${esc(c.id)}">${t('Editar')}</button></div>`).join('') || `<p class="helper">${t('Aún no hay personajes. Crea uno para poder publicar.')}</p>`}
      <button type="button" class="button secondary" style="margin-top:10px" data-rs-act="char" ${ED.chars.length >= 12 ? 'disabled' : ''}>${t('Agregar personaje')}</button></section>
    <section class="panel"><h3 style="margin-bottom:8px">${t('Publicaciones')}</h3>
      <button type="button" class="button" data-rs-act="post" ${ED.chars.length ? '' : 'disabled'}>${t('Agregar publicación')}</button>
      ${ED.chars.length ? '' : `<p class="helper">${t('Primero crea un personaje.')}</p>`}
      ${ED.posts.map(p => `<div class="rs-ed-row">${p.image ? `<img class="rs-ed-th" src="${esc(p.image)}" alt="" loading="lazy">` : `<span class="rs-ed-th rs-ed-tx" aria-hidden="true">Aa</span>`}<div class="rs-ed-t"><b>${esc(nameOf(p.char_id))}</b><small>${t('Cap. {n}', { n: p.chapter })}${p.when_txt ? ' · ' + esc(p.when_txt) : ''}</small><small>${esc((p.body || '').slice(0, 60))}</small></div><button type="button" class="button ghost sm" data-rs-act="post" data-id="${esc(p.id)}">${t('Editar')}</button></div>`).join('')}</section></main>`;
  };

  /* ---- hojas de edición ---- */
  const sheet = html => { const m = document.createElement('div'); m.className = 'modal sheet'; m.innerHTML = `<div class="modal-box rs-sheet" role="dialog" aria-modal="true">${html}</div>`; document.body.appendChild(m); return m; };
  const slug = s => String(s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9_.]+/g, '').slice(0, 24);
  function charSheet(id) {
    const cur = ED.chars.find(c => c.id === id) || null; let avatar = cur ? cur.avatar : '';
    const m = sheet(`<h2>${cur ? t('Editar personaje') : t('Nuevo personaje')}</h2>
      <div class="rs-avrow"><span data-av>${avHTML({ name: cur ? cur.name : '?', handle: cur ? cur.handle : 'a', avatar }, 64)}</span><label class="button secondary sm">${t('Subir foto')}<input type="file" accept="image/*" data-file hidden></label></div>
      <label class="rs-f"><span>${t('Nombre')}</span><input class="field" id="rs-name" maxlength="40" value="${esc(cur ? cur.name : '')}" autocomplete="off"></label>
      <label class="rs-f"><span>${t('Usuario')}</span><input class="field" id="rs-handle" maxlength="24" value="${esc(cur ? cur.handle : '')}" autocomplete="off" autocapitalize="none" spellcheck="false"><small class="helper">${t('Letras sin tildes, números, _ o .')}</small></label>
      <label class="rs-f"><span>${t('Descripción')}</span><textarea class="textarea" id="rs-bio" maxlength="200" rows="3">${esc(cur ? cur.bio : '')}</textarea></label>
      <p class="error-line" data-err role="alert"></p>
      <div class="row-btns"><button type="button" class="button" data-ok>${t('Guardar')}</button><button type="button" class="button ghost" data-no>${t('Cancelar')}</button>${cur ? `<button type="button" class="button danger" data-del>${t('Eliminar')}</button>` : ''}</div>`);
    const err = $1('[data-err]', m), q = s => $1(s, m);
    q('#rs-name').addEventListener('input', () => { const h = q('#rs-handle'); if (!cur && !h.dataset.touched) h.value = slug(q('#rs-name').value); });
    q('#rs-handle').addEventListener('input', () => { q('#rs-handle').dataset.touched = '1'; });
    q('[data-file]').addEventListener('change', e => { const f = e.target.files[0]; if (!f) return; err.textContent = t('Subiendo…');
      cropPhoto(f, 240, 240, async d => { const u = await sbUpImg(d); err.textContent = ''; if (!u) return (err.textContent = t('No se pudo subir la foto. Revisa tu conexión e inténtalo de nuevo.')); avatar = u; q('[data-av]').innerHTML = avHTML({ name: q('#rs-name').value || '?', handle: 'a', avatar }, 64); }); });
    m.addEventListener('click', async e => {
      if (e.target === m || e.target.closest('[data-no]')) return m.remove();
      if (e.target.closest('[data-del]')) {
        if (!confirm(t('¿Eliminar este personaje y todas sus publicaciones?'))) return;
        const r = await sbApi('/rest/v1/redes_chars?id=eq.' + cur.id, { method: 'DELETE', headers: { Prefer: 'return=minimal' } }); if (!r.ok) return (err.textContent = t('No se pudo guardar.'));
        ED.chars = ED.chars.filter(c => c.id !== cur.id); ED.posts = ED.posts.filter(p => p.char_id !== cur.id); NEWP && Object.keys(NEWP).forEach(k => delete NEWP[k]); FD.at = 0; m.remove(); return repaintIf('#/rs-edit/'); }
      if (e.target.closest('[data-ok]')) {
        const name = q('#rs-name').value.trim(), handle = slug(q('#rs-handle').value) || slug(name);
        if (!name) return (err.textContent = t('Ponle un nombre al personaje.'));
        if (handle.length < 2) return (err.textContent = t('El usuario necesita al menos 2 caracteres.'));
        const body = { name, handle, bio: q('#rs-bio').value.trim().slice(0, 200), avatar };
        const r = cur ? await sbApi('/rest/v1/redes_chars?id=eq.' + cur.id, { method: 'PATCH', headers: { Prefer: 'return=representation' }, body })
          : await sbApi('/rest/v1/redes_chars', { method: 'POST', headers: { Prefer: 'return=representation' }, body: { ...body, story_id: uid(ED.sid), pos: ED.chars.length } });
        if (!r.ok || !Array.isArray(r.data) || !r.data[0]) { const j = JSON.stringify(r.data || ''); return (err.textContent = /Máximo/.test(j) ? t('Máximo 12 personajes por libro.') : /duplicate|unique|23505/.test(j) ? t('Ese usuario ya existe en este libro.') : t('No se pudo guardar.')); }
        ED.chars = cur ? ED.chars.map(c => c.id === cur.id ? r.data[0] : c) : [...ED.chars, r.data[0]]; FD.at = 0; m.remove(); repaintIf('#/rs-edit/');
      }
    });
  }
  function postSheet(id, preChar) {
    const cur = ED.posts.find(p => p.id === id) || null; let image = cur ? cur.image : '';
    const st = (S.stories || []).find(x => x.id === ED.sid), last = st && st.chapters ? Math.max(1, st.chapters.length) : 1;
    const m = sheet(`<h2>${cur ? t('Editar publicación') : t('Nueva publicación')}</h2>
      <label class="rs-f"><span>${t('Personaje')}</span><select class="field" id="rs-char">${ED.chars.map(c => `<option value="${esc(c.id)}" ${(cur ? cur.char_id : preChar) === c.id ? 'selected' : ''}>${esc(c.name)}</option>`).join('')}</select></label>
      <div class="rs-up"><button type="button" class="rs-drop" data-pick>${IC.img}<span data-picktxt>${image ? t('Cambiar foto') : t('Subir foto (opcional)')}</span></button><input type="file" accept="image/*" data-file hidden><span data-prev>${image ? `<img class="rs-ed-th" src="${esc(image)}" alt="">` : ''}</span>${image ? `<button type="button" class="link-btn" data-rmimg>${t('Quitar foto')}</button>` : ''}</div>
      <label class="rs-f"><span>${t('¿De qué trata?')}</span><textarea class="textarea" id="rs-body" maxlength="600" rows="4">${esc(cur ? cur.body : '')}</textarea>${st && st.useReaderCharacter ? `<small class="helper">${t('Puedes usar TN, TA, TP… En minúscula también cuentan y se ven en minúscula. Ojo: un «ta» suelto (por «está») también se cambia.')}</small>` : ''}</label>
      <div class="rs-two"><label class="rs-f"><span>${t('Fecha en la historia')}</span><input class="field" id="rs-when" maxlength="30" placeholder="${esc(t('Ej. 14 mar · 22:40'))}" value="${esc(cur ? cur.when_txt : '')}"></label>
        <label class="rs-f"><span>${t('Capítulo')}</span><input class="field" id="rs-chap" type="number" inputmode="numeric" min="1" max="9999" value="${cur ? cur.chapter : last}"></label></div>
      <label class="rs-f"><span>${t('Me gusta (opcional)')}</span><input class="field" id="rs-likes" type="number" inputmode="numeric" min="0" max="9999999" value="${cur ? cur.likes : 0}"></label>
      <p class="helper">${t('Aparece desde ese capítulo en adelante, en el feed y en el perfil del personaje.')}</p>
      <p class="error-line" data-err role="alert"></p>
      <div class="row-btns"><button type="button" class="button" data-ok>${t('Publicar')}</button><button type="button" class="button ghost" data-no>${t('Cancelar')}</button>${cur ? `<button type="button" class="button danger" data-del>${t('Eliminar')}</button>` : ''}</div>`);
    const err = $1('[data-err]', m), q = s => $1(s, m);
    const prev = () => { q('[data-prev]').innerHTML = image ? `<img class="rs-ed-th" src="${esc(image)}" alt="">` : ''; q('[data-picktxt]').textContent = image ? t('Cambiar foto') : t('Subir foto (opcional)'); };
    q('[data-pick]').addEventListener('click', () => q('[data-file]').click());
    q('[data-file]').addEventListener('change', e => { const f = e.target.files[0]; if (!f) return; err.textContent = t('Subiendo…');
      fitPhoto(f, 1080, 1350, async d => { const u = await sbUpImg(d); err.textContent = ''; if (!u) return (err.textContent = t('No se pudo subir la foto. Revisa tu conexión e inténtalo de nuevo.')); image = u; prev(); }, .8); });
    m.addEventListener('click', async e => {
      if (e.target === m || e.target.closest('[data-no]')) return m.remove();
      if (e.target.closest('[data-rmimg]')) { image = ''; e.target.closest('[data-rmimg]').remove(); return prev(); }
      if (e.target.closest('[data-del]')) {
        if (!confirm(t('¿Eliminar esta publicación?'))) return;
        const r = await sbApi('/rest/v1/redes_posts?id=eq.' + cur.id, { method: 'DELETE', headers: { Prefer: 'return=minimal' } }); if (!r.ok) return (err.textContent = t('No se pudo guardar.'));
        ED.posts = ED.posts.filter(p => p.id !== cur.id); Object.keys(NEWP).forEach(k => delete NEWP[k]); FD.at = 0; m.remove(); return repaintIf('#/rs-edit/'); }
      if (e.target.closest('[data-ok]')) {
        const body = q('#rs-body').value.trim(), chapter = Math.max(1, Math.min(9999, parseInt(q('#rs-chap').value, 10) || 1)), likes = Math.max(0, Math.min(9999999, parseInt(q('#rs-likes').value, 10) || 0));
        if (!body && !image) return (err.textContent = t('Escribe algo o sube una foto.'));
        const row = { char_id: q('#rs-char').value, chapter, body, image, when_txt: q('#rs-when').value.trim().slice(0, 30), likes };
        const r = cur ? await sbApi('/rest/v1/redes_posts?id=eq.' + cur.id, { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: row })
          : await sbApi('/rest/v1/redes_posts', { method: 'POST', headers: { Prefer: 'return=representation' }, body: { ...row, story_id: uid(ED.sid), pos: Date.now() % 1000000000 } });
        if (!r.ok || !Array.isArray(r.data) || !r.data[0]) return (err.textContent = /Máximo/.test(JSON.stringify(r.data || '')) ? t('Máximo 300 publicaciones por libro.') : t('No se pudo guardar.'));
        ED.posts = cur ? ED.posts.map(p => p.id === cur.id ? r.data[0] : p) : [r.data[0], ...ED.posts]; ED.posts.sort((a, b) => b.chapter - a.chapter || b.pos - a.pos);
        Object.keys(NEWP).forEach(k => delete NEWP[k]); FD.at = 0; m.remove(); repaintIf('#/rs-edit/');
      }
    });
  }

  /* ---- eventos ---- */
  document.addEventListener('click', async ev => {
    const lk = ev.target.closest('[data-rs-like]');
    if (lk) { const id = lk.dataset.rsLike, m = likesMap(); if (m[id]) delete m[id]; else m[id] = 1; store.set(K_LIKE, m);
      const p = FD.posts.find(x => x.id === id); lk.classList.toggle('on', !!m[id]); lk.setAttribute('aria-pressed', String(!!m[id])); if (p) lk.querySelector('span').textContent = fmtN(likeCount(p)); return; }
    const op = ev.target.closest('[data-rs-open]');
    if (op) { const p = FD.posts.find(x => x.id === op.dataset.rsOpen); if (!p) return; const m = sheet(`<div class="rs rs-in">${postHTML(FD.sid, p)}</div><div class="row-btns"><button type="button" class="button ghost" data-no>${t('Cerrar')}</button></div>`); m.addEventListener('click', e => { if (e.target === m || e.target.closest('[data-no]')) m.remove(); else { const a = e.target.closest('[data-rs-like]'); if (a) { const id = a.dataset.rsLike, mm = likesMap(); if (mm[id]) delete mm[id]; else mm[id] = 1; store.set(K_LIKE, mm); a.classList.toggle('on', !!mm[id]); a.querySelector('span').textContent = fmtN(likeCount(p)); } } }); return; }
    const b = ev.target.closest('[data-rs-act]'); if (!b) return;
    const a = b.dataset.rsAct;
    if (a === 'unlock') return unlockSheet(parseInt(b.dataset.ch, 10) || 1);
    if (a === 'char') return charSheet(b.dataset.id || null);
    if (a === 'post') return postSheet(b.dataset.id || null);
    if (a === 'toggle') {
      const on = !ED.on, u = uid(ED.sid); b.disabled = true;
      const r = await sbApi('/rest/v1/redes_books', { method: 'POST', headers: { Prefer: 'return=minimal,resolution=merge-duplicates' }, body: { story_id: u, enabled: on, updated_at: new Date().toISOString() } });
      b.disabled = false; if (!r.ok) return toast(t('No se pudo guardar.'));
      ED.on = on; FD.at = 0; delete META[ED.sid]; repaintIf('#/rs-edit/');
    }
  });
})();
