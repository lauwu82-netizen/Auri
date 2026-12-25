/* CHAT DE MODERADORES · canales Avisos, Reglas, Trabajo, Chat y Dudas, solo para el equipo (Owner, administración y moderación).
   Va aparte de app.js para no tocar nada de lo público. La seguridad real está en Supabase (supabase/171_chat_moderadores.sql):
   quién lee, quién escribe en cada canal, quién fija mensajes y el almacén privado de imágenes se deciden allí, no aquí. */
(function () {
  'use strict';
  const IC = {
    avisos: '<path d="M3 11v2a1 1 0 0 0 1 1h2l5 4V6L6 10H4a1 1 0 0 0-1 1z"/><path d="M15 9a4 4 0 0 1 0 6"/><path d="M18 6.5a8 8 0 0 1 0 11"/>',
    reglas: '<path d="M5 4h13a1 1 0 0 1 1 1v14H6a1 1 0 0 0-1 1z"/><path d="M5 20V5"/>',
    trabajo: '<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M9 7V5a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/><path d="M3 13h18"/>',
    chat: '<path d="M4 5h16a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H9l-5 4V6a1 1 0 0 1 1-1z"/>',
    dudas: '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.4-1 .9-1 1.7"/><circle cx="12" cy="17" r=".6"/>',
    lock: '<rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
    pin: '<path d="M9 4h6l-1 6 3 3H7l3-3z"/><path d="M12 13v7"/>',
    back: '<path d="M15 5l-7 7 7 7"/>',
    send: '<path d="M4 12l16-8-6 16-3-7z"/>',
    img: '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="1.6"/><path d="M21 16l-5-5-8 8"/>',
    dots: '<circle cx="12" cy="5" r="1.4"/><circle cx="12" cy="12" r="1.4"/><circle cx="12" cy="19" r="1.4"/>',
    gear: '<path d="M4 6h9M17 6h3M4 12h3M11 12h9M4 18h11M19 18h1"/><circle cx="15" cy="6" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="17" cy="18" r="2"/>',
    book: '<path d="M5 4h13a1 1 0 0 1 1 1v14H6a1 1 0 0 0-1 1z"/><path d="M5 20V5"/>',
    flag: '<path d="M5 21V4"/><path d="M5 4h11l-2 4 2 4H5"/>',
    copy: '<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M16 8V5a1 1 0 0 0-1-1H5a1 1 0 0 0-1 1v10a1 1 0 0 0 1 1h3"/>',
    edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="M13.5 6.5l4 4"/>',
    trash: '<path d="M4 7h16"/><path d="M9 7V5a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/><path d="M6 7l1 12a1 1 0 0 0 1 1h8a1 1 0 0 0 1-1l1-12"/><path d="M10 11v5M14 11v5"/>',
  };
  const svg = (k, s, lab) => `<svg viewBox="0 0 24 24" width="${s || 22}" height="${s || 22}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" ${lab ? `role="img" aria-label="${E(lab)}"` : 'aria-hidden="true"'}>${IC[k]}</svg>`;
  function E(s) { return String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])); }
  const Q = (s, r) => (r || document).querySelector(s);
  const CHANS = [['avisos', true], ['reglas', true], ['trabajo', true], ['chat', false], ['dudas', false]];
  const NAME = id => ({ avisos: t('Avisos'), reglas: t('Reglas'), trabajo: t('Trabajo'), chat: t('Chat'), dudas: t('Dudas') }[id] || id);
  const ROLE = r => ({ OWNER: t('Owner'), ADMIN: t('Administración'), MODERATOR: t('Moderación') }[r] || '');
  const MC = { ch: 'avisos', msgs: {}, more: {}, unread: {}, tot: 0, ann: false, annOk: false, draft: {}, urls: {}, at: 0, full: 0, busy: false, uTick: 0 };
  const staffOn = () => typeof isStaff === 'function' && isStaff() && cloud() && !!sbSes();
  const me = () => (sbSes() || {}).uid || '';
  const isAdm = () => roleOf(S.user) === 'ADMIN';
  const ownerOnly = id => { const c = CHANS.find(x => x[0] === id); return !!(c && c[1]); };
  const canWrite = id => !ownerOnly(id) || isOwner() || (isAdm() && MC.ann);
  const canPin = () => isOwner() || (isAdm() && MC.ann);
  const onChat = () => /^#\/modchat(\/|$)/.test(location.hash);
  const repaintAll = () => { if (onChat()) { try { KEEP = true; } catch (e) { /* */ } render(); } };
  const hm = iso => { try { return new Date(iso).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }); } catch (e) { return ''; } };
  const dayKey = iso => { const d = new Date(iso); return d.getFullYear() + '-' + d.getMonth() + '-' + d.getDate(); };
  const dayLab = iso => { const d = new Date(iso), n = new Date(), y = new Date(Date.now() - 864e5);
    if (dayKey(iso) === dayKey(n)) return t('Hoy'); if (dayKey(iso) === dayKey(y)) return t('Ayer');
    try { return d.toLocaleDateString([], { day: 'numeric', month: 'long' }); } catch (e) { return ''; } };

  /* ---------- datos ---------- */
  const SEL = 'id,channel,user_id,body,kind,ref,card,img,pinned,created_at,edited_at,profiles(name,username,role)';
  async function load(ch) {
    const r = await sbApi(`/rest/v1/mod_messages?select=${SEL}&channel=eq.${ch}&order=created_at.desc&limit=100`);
    if (!r.ok || !Array.isArray(r.data)) return false;
    const rows = r.data.slice().reverse(), old = MC.msgs[ch] || [];
    const keep = rows.length >= 100 ? old.filter(m => m.created_at < rows[0].created_at) : [];
    if (MC.more[ch] === undefined) MC.more[ch] = rows.length >= 100;
    MC.msgs[ch] = keep.concat(rows); return true;
  }
  async function poll(ch) {
    const l = MC.msgs[ch]; if (!l) return load(ch);
    const last = l.length ? l[l.length - 1].created_at : '';
    const r = await sbApi(`/rest/v1/mod_messages?select=${SEL}&channel=eq.${ch}&order=created_at.asc&limit=100${last ? '&created_at=gt.' + encodeURIComponent(last) : ''}`);
    if (!r.ok || !Array.isArray(r.data) || !r.data.length) return false;
    const ids = new Set(l.map(m => m.id)); r.data.forEach(m => { if (!ids.has(m.id)) l.push(m); }); return true;
  }
  async function older(ch) {
    const l = MC.msgs[ch] || []; if (!l.length) return;
    const r = await sbApi(`/rest/v1/mod_messages?select=${SEL}&channel=eq.${ch}&order=created_at.desc&limit=100&created_at=lt.${encodeURIComponent(l[0].created_at)}`);
    if (!r.ok || !Array.isArray(r.data)) return;
    MC.msgs[ch] = r.data.slice().reverse().concat(l); if (r.data.length < 100) MC.more[ch] = false;
    const box = Q('#mc-msgs'), h = box ? box.scrollHeight : 0; paint(true); if (box) box.scrollTop = box.scrollHeight - h;
  }
  async function loadUnread() {
    if (!staffOn()) return;
    const r = await sbApi('/rest/v1/rpc/mod_unread', { method: 'POST', body: {} });
    if (!r.ok || !Array.isArray(r.data)) return;
    const u = {}; let tot = 0; r.data.forEach(x => { u[x.channel] = x.n; tot += x.n; });
    const ch = JSON.stringify(u) !== JSON.stringify(MC.unread); MC.unread = u; MC.tot = tot; return ch;
  }
  async function loadAnn() {
    if (MC.annOk || !staffOn()) return; const r = await sbApi('/rest/v1/mod_chat_perms?select=announce&user_id=eq.' + me());
    if (r.ok && Array.isArray(r.data)) { MC.ann = !!(r.data[0] && r.data[0].announce); MC.annOk = true; if (isAdm()) repaintAll(); }
  }
  const markRead = ch => { sbApi('/rest/v1/rpc/mod_mark_read', { method: 'POST', body: { p_channel: ch } }).then(() => { if (MC.unread[ch]) { MC.tot -= MC.unread[ch]; MC.unread[ch] = 0; paintRail(); } }); };

  /* ---------- imágenes (almacén privado: se piden con un enlace firmado que caduca) ---------- */
  async function signImg(path) {
    if (MC.urls[path]) return MC.urls[path];
    try {
      const tok = await sbToken(); if (!tok) return '';
      const r = await fetch(SB_URL + '/storage/v1/object/sign/mod-chat/' + path.split('/').map(encodeURIComponent).join('/'), { method: 'POST', headers: { apikey: SB_KEY, Authorization: 'Bearer ' + tok, 'Content-Type': 'application/json' }, body: JSON.stringify({ expiresIn: 3600 }) });
      if (!r.ok) return ''; const j = await r.json(); if (!j.signedURL) return '';
      return (MC.urls[path] = SB_URL + '/storage/v1' + j.signedURL);
    } catch (e) { return ''; }
  }
  function fillImgs() { document.querySelectorAll('img[data-mcimg]:not([src])').forEach(async im => { const u = await signImg(im.dataset.mcimg); if (u) im.src = u; else im.alt = t('No se pudo cargar la imagen.'); }); }
  async function uploadImg(dataUrl) {
    const blob = await (await fetch(dataUrl)).blob(); if (!blob.size || blob.size > 3145728) return '';
    const tok = await sbToken(); if (!tok) return '';
    const path = me() + '/' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8) + '.jpg';
    const r = await fetch(SB_URL + '/storage/v1/object/mod-chat/' + path, { method: 'POST', headers: { apikey: SB_KEY, Authorization: 'Bearer ' + tok, 'Content-Type': 'image/jpeg' }, body: blob });
    return r.ok ? path : '';
  }
  async function dropImg(path) { try { const tok = await sbToken(); if (tok && path) await fetch(SB_URL + '/storage/v1/object/mod-chat/' + path, { method: 'DELETE', headers: { apikey: SB_KEY, Authorization: 'Bearer ' + tok } }); } catch (e) { /* */ } }

  /* ---------- dibujo ---------- */
  const avCls = r => r === 'OWNER' ? 'ow' : r === 'ADMIN' ? 'ad' : 'mo';
  function msgHTML(m) {
    const p = m.profiles || {}, role = p.role || '', mine = m.user_id === me(), key = mine && S.user ? S.user : remoteKey(m.user_id), nm = (typeof uName === 'function' && getUsers()[key] ? uName(key) : '') || p.name || p.username || '?';
    let body = '';
    if (m.kind === 'image' && m.img) body = `<img class="mc-img" data-mcimg="${E(m.img)}" data-mc="zoom" alt="">`;
    else if (m.kind === 'book' || m.kind === 'report') {
      const c = m.card || {}, ok = /^#\/(moderation|story)\//.test(c.href || '') || c.href === '#/moderation';
      body = `${m.body ? `<p class="mc-t">${E(m.body).replace(/\n/g, '<br>')}</p>` : ''}<a class="mc-card" ${ok ? `href="${E(c.href)}" data-dir="next"` : ''}><span class="mc-card-ic">${svg(m.kind === 'book' ? 'book' : 'flag', 20)}</span><span class="mc-card-tx"><small>${m.kind === 'book' ? t('Libro en revisión') : t('Reporte')}</small><b>${E(c.title || '')}</b>${c.sub ? `<small>${E(c.sub)}</small>` : ''}</span><span class="mc-card-go">${t('Abrir')}</span></a>`;
    } else body = `<p class="mc-t">${E(m.body).replace(/\n/g, '<br>')}${m.edited_at ? ` <small class="mc-ed">${t('(editado)')}</small>` : ''}</p>`;
    return `<div class="mc-m" id="mc-m-${E(m.id)}"><a class="mc-av2 dm-av" href="#/user/${encodeURIComponent(key)}" data-dir="next" aria-label="${E(nm)}">${typeof framedAvatar === 'function' && getUsers()[key] ? framedAvatar(key, 's38') : `<span class="mc-av ${avCls(role)}" aria-hidden="true">${E(nm.slice(0, 1).toUpperCase())}</span>`}</a>
      <div class="mc-mb"><div class="mc-mh"><b class="mc-nm"${typeof nfAttr === 'function' && getUsers()[key] ? nfAttr(key) : ''}>${E(nm)}</b>${role ? `<span class="mc-role ${avCls(role)}">${E(ROLE(role))}</span>` : ''}<time>${E(hm(m.created_at))}</time>${m.pinned ? `<span class="mc-pinned">${svg('pin', 13)}${t('Fijado')}</span>` : ''}
      <button type="button" class="mc-dots" data-mc="menu" data-id="${E(m.id)}" aria-label="${E(t('Opciones del mensaje'))}">${svg('dots', 18)}</button></div>
      <div class="dm-bs mc-bs" ${typeof dmSkAttrs === 'function' ? dmSkAttrs(mine ? S.user : remoteKey(m.user_id)) : ''}><div class="cr-b ${mine ? 'me' : 'them'} tail mc-bub ${m.kind === 'image' ? 'img' : ''} ${m.kind}">${body}</div></div></div></div>`;
  }
  function paint(force) {
    const box = Q('#mc-msgs'); if (!box) return; const ch = MC.ch, l = MC.msgs[ch];
    if (!l) { box.innerHTML = `<p class="mc-empty">${t('Cargando…')}</p>`; box.dataset.sig = ''; return; }
    const sig = ch + '|' + MC.more[ch] + '|' + l.map(m => m.id + (m.pinned ? 'p' : '') + (m.edited_at || '')).join(',');
    if (!force && box.dataset.sig === sig) return;
    const first = !box.dataset.sig || box.dataset.ch !== ch, near = box.scrollHeight - box.scrollTop - box.clientHeight < 140;
    let out = MC.more[ch] ? `<button type="button" class="mc-older" data-mc="older">${t('Ver mensajes anteriores')}</button>` : '', day = '';
    if (!l.length) out += `<p class="mc-empty">${t('Todavía no hay mensajes en este canal.')}</p>`;
    l.forEach(m => { const k = dayKey(m.created_at); if (k !== day) { day = k; out += `<div class="mc-day">${E(dayLab(m.created_at))}</div>`; } out += msgHTML(m); });
    box.innerHTML = out; box.dataset.sig = sig; box.dataset.ch = ch;
    if (first || near) box.scrollTop = box.scrollHeight;
    fillImgs(); paintPin();
  }
  function paintPin() {
    const b = Q('#mc-pin'); if (!b) return; const ps = (MC.msgs[MC.ch] || []).filter(m => m.pinned);
    if (!ps.length) { b.innerHTML = ''; return; }
    const m = ps[ps.length - 1], tx = m.kind === 'text' ? m.body : m.kind === 'image' ? t('Imagen') : (m.card || {}).title || '';
    b.innerHTML = `<button type="button" class="mc-pinbar" data-mc="pinjump" data-id="${E(m.id)}">${svg('pin', 18)}<span><small>${t('Mensaje fijado')}${ps.length > 1 ? ' · +' + (ps.length - 1) : ''}</small><b>${E(String(tx).slice(0, 120))}</b></span></button>`;
  }
  function paintRail() {
    const r = Q('#mc-rail'); if (!r) return;
    r.querySelectorAll('[data-ch]').forEach(a => { const n = MC.unread[a.dataset.ch] || 0, on = a.dataset.ch === MC.ch; let b = a.querySelector('.mc-bd'); if (n && !on) { if (!b) { b = document.createElement('b'); b.className = 'mc-bd'; a.querySelector('.mc-ri').appendChild(b); } b.textContent = n > 99 ? '99+' : n; } else if (b) b.remove(); });
  }
  function footHTML() {
    const ch = MC.ch;
    if (!canWrite(ch)) return `<div class="mc-lock">${svg('lock', 18)}<span>${isAdm() ? t('Solo la Owner puede escribir aquí, o quien ella autorice.') : t('Solo la Owner puede escribir aquí')}</span></div>`;
    return `<div class="mc-comp"><button type="button" class="mc-ib" data-mc="pick" aria-label="${E(t('Enviar una imagen'))}">${svg('img', 22)}</button><input type="file" id="mc-file" accept="image/*" hidden>
      <textarea id="mc-in" class="mc-in" rows="1" maxlength="2000" placeholder="${E(canWrite(ch) && ownerOnly(ch) ? t('Escribe un aviso…') : t('Escribe un mensaje…'))}" aria-label="${E(t('Mensaje'))}">${E(MC.draft[ch] || '')}</textarea>
      <button type="button" class="mc-send" data-mc="send" aria-label="${E(t('Enviar'))}">${svg('send', 20)}</button></div>`;
  }
  function view(b) {
    if (!staffOn()) return `<main class="page"><p class="helper" style="padding:24px">${t('Solo el equipo de moderación puede entrar aquí.')}</p><a class="button" href="#/">${t('Volver')}</a></main>`;
    MC.ch = CHANS.some(c => c[0] === b) ? b : 'avisos'; const ch = MC.ch;
    const sub = ownerOnly(ch) ? (canWrite(ch) ? t('Puedes escribir aquí') : t('Solo lectura')) : t('Todo el equipo puede escribir');
    return `<main class="mc" id="mc"><nav class="mc-rail" id="mc-rail" aria-label="${E(t('Canales'))}"><a class="mc-back" href="#/messages" data-dir="prev" aria-label="${E(t('Volver'))}">${svg('back', 22)}</a><span class="mc-sep"></span>
      ${CHANS.map(([id], i) => `${id === 'chat' ? '<span class="mc-sep"></span>' : ''}<a class="mc-ch ${id === ch ? 'on' : ''}" href="#/modchat/${id}" data-ch="${id}" ${id === ch ? 'aria-current="page"' : ''}><span class="mc-ri">${svg(id, 22)}${MC.unread[id] && id !== ch ? `<b class="mc-bd">${MC.unread[id] > 99 ? '99+' : MC.unread[id]}</b>` : ''}</span><span class="mc-rn">${E(NAME(id))}</span></a>`).join('')}</nav>
      <section class="mc-main"><header class="mc-head"><div><h1>${E(NAME(ch))}</h1><small>${ownerOnly(ch) && !canWrite(ch) ? svg('lock', 12) + ' ' : ''}${E(sub)}</small></div>${isOwner() ? `<button type="button" class="mc-ib" data-mc="perm" aria-label="${E(t('Permisos del chat'))}">${svg('gear', 22)}</button>` : ''}</header>
      <div id="mc-pin"></div><div class="mc-msgs" id="mc-msgs" aria-live="polite"></div><footer class="mc-foot" id="mc-foot">${footHTML()}</footer></section></main>`;
  }
  async function after() {
    if (!staffOn()) return; const ch = MC.ch;
    paint(true); loadAnn(); const ok = await load(ch); MC.at = Date.now(); if (location.hash.indexOf('#/modchat') === 0 && MC.ch === ch) { if (ok) paint(true); markRead(ch); } loadUnread().then(c => c && paintRail());
  }

  /* ---------- hojas (menús desde abajo) ---------- */
  function sheet(html, cls) {
    closeSheet(); const m = document.createElement('div'); m.className = 'modal mc-sheet ' + (cls || ''); m.id = 'mc-sh';
    m.innerHTML = `<div class="modal-box mc-box" role="dialog" aria-modal="true"><span class="mc-grab" aria-hidden="true"></span>${html}</div>`;
    m.addEventListener('click', ev => { if (ev.target === m) closeSheet(); }); document.body.appendChild(m); return m;
  }
  const closeSheet = () => { const m = Q('#mc-sh'); if (m) m.remove(); };
  const opt = (a, ic, lab, id, bad) => `<button type="button" class="mc-opt ${bad ? 'bad' : ''}" data-mc="${a}" data-id="${E(id || '')}">${svg(ic, 22)}<span>${E(lab)}</span></button>`;
  const findMsg = id => { for (const k in MC.msgs) { const m = MC.msgs[k].find(x => x.id === id); if (m) return m; } return null; };
  function menu(id) {
    const m = findMsg(id); if (!m) return; const mine = m.user_id === me(), okw = canWrite(m.channel), txt = m.kind === 'text';
    const prev = m.kind === 'text' ? m.body : m.kind === 'image' ? t('Imagen') : (m.card || {}).title || '';
    sheet(`<p class="mc-prev">${E(String(prev).slice(0, 140))}</p>${canPin() ? opt('pin', 'pin', m.pinned ? t('Quitar de fijados') : t('Fijar mensaje'), id) : ''}${txt ? opt('copy', 'copy', t('Copiar texto'), id) : ''}${txt && (isOwner() || (mine && okw)) ? opt('edit', 'edit', t('Editar mensaje'), id) : ''}${isOwner() || (mine && okw) ? opt('del', 'trash', t('Eliminar'), id, true) : ''}`);
  }
  async function act(a, id) {
    const m = findMsg(id); if (!m) return closeSheet();
    if (a === 'pin') { const r = await sbApi('/rest/v1/rpc/mod_pin', { method: 'POST', body: { p_id: id, p_pin: !m.pinned } }); closeSheet(); if (!r.ok) return toast(rpcMsg(r)); m.pinned = !m.pinned; paint(true); }
    else if (a === 'copy') { closeSheet(); try { navigator.clipboard.writeText(m.body).then(() => toast(t('Copiado')), () => toast(t('No se pudo copiar.'))); } catch (e) { toast(t('No se pudo copiar.')); } }
    else if (a === 'edit') { sheet(`<h2>${t('Editar mensaje')}</h2><textarea id="mc-ed" class="textarea" maxlength="2000" rows="5">${E(m.body)}</textarea><p class="error-line" id="mc-err" role="alert"></p><button type="button" class="button" style="width:100%" data-mc="edit2" data-id="${E(id)}">${t('Guardar')}</button>`); }
    else if (a === 'del') { closeSheet(); dialog('¿Eliminar este mensaje?', 'Se borrará para todo el equipo y no se puede deshacer.', 'Eliminar', 'Cancelar', async () => { const r = await sbApi('/rest/v1/rpc/mod_delete', { method: 'POST', body: { p_id: id } }); if (!r.ok) return toast(rpcMsg(r)); if (m.img) dropImg(m.img); const l = MC.msgs[m.channel]; l.splice(l.indexOf(m), 1); paint(true); }); }
  }
  async function perms() {
    const m = sheet(`<h2>${t('Permisos del chat')}</h2><p class="helper">${t('Por defecto solo tú escribes en Avisos, Reglas y Trabajo. Aquí puedes dar ese permiso a quien tú quieras de la administración.')}</p><div id="mc-pl"><p class="helper">${t('Cargando…')}</p></div>`);
    const [a, p] = await Promise.all([sbApi('/rest/v1/profiles?role=eq.ADMIN&select=id,name,username&order=name.asc'), sbApi('/rest/v1/mod_chat_perms?select=user_id,announce')]);
    const box = Q('#mc-pl', m); if (!box) return; if (!a.ok || !Array.isArray(a.data)) { box.innerHTML = `<p class="helper">${t('No se pudo cargar.')}</p>`; return; }
    const on = new Set((p.ok && Array.isArray(p.data) ? p.data : []).filter(x => x.announce).map(x => x.user_id));
    box.innerHTML = a.data.length ? a.data.map(u => `<div class="mc-pr"><div><b>${E(u.name || u.username)}</b><small>@${E(u.username || '')} · ${t('Administración')}</small></div>
      <button type="button" role="switch" class="mc-sw ${on.has(u.id) ? 'on' : ''}" aria-checked="${on.has(u.id)}" aria-label="${E(t('Puede escribir en Avisos, Reglas y Trabajo'))}" data-mc="tog" data-id="${E(u.id)}"><i></i></button></div><p class="mc-prh">${t('Puede escribir en Avisos, Reglas y Trabajo')}</p>`).join('')
      : `<p class="helper">${t('Todavía no hay personas en la administración.')}</p>`;
  }

  /* ---------- enviar ---------- */
  async function post(ch, body, kind, ref, card, img) {
    const r = await sbApi('/rest/v1/rpc/mod_post', { method: 'POST', body: { p_channel: ch, p_body: body || '', p_kind: kind || 'text', p_ref: ref || '', p_card: card || null, p_img: img || null } });
    if (!r.ok) { toast(rpcMsg(r)); return false; } return true;
  }
  async function send() {
    const ta = Q('#mc-in'); if (!ta || MC.busy) return; const tx = ta.value.trim(); if (!tx) return;
    MC.busy = true; const ok = await post(MC.ch, tx, 'text'); MC.busy = false; if (!ok) return;
    ta.value = ''; MC.draft[MC.ch] = ''; ta.style.height = ''; await poll(MC.ch); paint(true); const b = Q('#mc-msgs'); if (b) b.scrollTop = b.scrollHeight;
  }
  function pickImg(file) {
    if (!file) return; toast(t('Enviando imagen…'));
    fitPhoto(file, 1400, 1400, async d => {
      const path = await uploadImg(d); if (!path) return toast(t('No se pudo subir la imagen. Revisa tu conexión e inténtalo de nuevo.'));
      if (!(await post(MC.ch, '', 'image', '', null, path))) { dropImg(path); return; }
      await poll(MC.ch); paint(true); const b = Q('#mc-msgs'); if (b) b.scrollTop = b.scrollHeight;
    }, .82);
  }
  /** Desde Moderación: manda un libro o un reporte al chat (tarjeta con botón para abrirlo) */
  function share(kind, ref, card) {
    if (!staffOn()) return; const opts = CHANS.filter(([id]) => canWrite(id)).map(([id]) => id);
    sheet(`<h2>${kind === 'book' ? t('Enviar libro al chat') : t('Enviar reporte al chat')}</h2><div class="mc-cardprev"><span class="mc-card-ic">${svg(kind === 'book' ? 'book' : 'flag', 20)}</span><span class="mc-card-tx"><b>${E(card.title)}</b>${card.sub ? `<small>${E(card.sub)}</small>` : ''}</span></div>
      <label class="mc-lb" for="mc-sc">${t('Canal')}</label><select id="mc-sc" class="field">${opts.map(id => `<option value="${id}" ${id === 'chat' ? 'selected' : ''}>${E(NAME(id))}</option>`).join('')}</select>
      <label class="mc-lb" for="mc-sn">${t('Mensaje (opcional)')}</label><textarea id="mc-sn" class="textarea" rows="3" maxlength="500" placeholder="${E(t('Ej: ¿qué opinan? Yo lo aprobaría.'))}"></textarea>
      <button type="button" class="button" style="width:100%;margin-top:12px" data-mc="share2" data-kind="${E(kind)}" data-ref="${E(ref)}" data-card="${E(JSON.stringify(card))}">${t('Enviar')}</button>`);
  }

  /* ---------- eventos ---------- */
  document.addEventListener('click', async ev => {
    const el = ev.target.closest && ev.target.closest('[data-mc]'); if (!el) return; const a = el.dataset.mc, id = el.dataset.id;
    if (a === 'send') send();
    else if (a === 'pick') { const f = Q('#mc-file'); if (f) f.click(); }
    else if (a === 'menu') menu(id);
    else if (['pin', 'copy', 'edit', 'del'].includes(a)) act(a, id);
    else if (a === 'edit2') { const v = (Q('#mc-ed').value || '').trim(), er = Q('#mc-err'); if (!v) { er.textContent = t('Escribe algo.'); return; }
      el.disabled = true; const r = await sbApi('/rest/v1/rpc/mod_edit', { method: 'POST', body: { p_id: id, p_body: v } }); el.disabled = false; if (!r.ok) { er.textContent = rpcMsg(r); return; }
      const m = findMsg(id); if (m) { m.body = v; m.edited_at = new Date().toISOString(); } closeSheet(); paint(true); }
    else if (a === 'older') { el.disabled = true; older(MC.ch); }
    else if (a === 'pinjump') { const n = Q('#mc-m-' + id); if (n) { n.scrollIntoView({ block: 'center' }); n.classList.add('flash'); setTimeout(() => n.classList.remove('flash'), 1600); } }
    else if (a === 'zoom') { const src = el.src; if (src) { const m = document.createElement('div'); m.className = 'modal mc-zoom'; m.innerHTML = `<img src="${E(src)}" alt=""><button type="button" class="icon-btn close-x" aria-label="${E(t('Cerrar'))}">✕</button>`; m.addEventListener('click', () => m.remove()); document.body.appendChild(m); } }
    else if (a === 'perm') perms();
    else if (a === 'tog') { const on = el.getAttribute('aria-checked') !== 'true'; el.disabled = true; const r = await sbApi('/rest/v1/rpc/mod_set_announce', { method: 'POST', body: { p_user: id, p_on: on } }); el.disabled = false; if (!r.ok) return toast(rpcMsg(r)); el.setAttribute('aria-checked', on); el.classList.toggle('on', on); }
    else if (a === 'share2') { const ch = Q('#mc-sc').value, note = (Q('#mc-sn').value || '').trim(); el.disabled = true;
      let card = {}; try { card = JSON.parse(el.dataset.card); } catch (e) { /* */ }
      const ok = await post(ch, note, el.dataset.kind, el.dataset.ref, card); el.disabled = false; if (!ok) return; closeSheet(); toast(t('Enviado al chat de moderadores')); MC.msgs[ch] = undefined; delete MC.more[ch]; loadUnread(); }
  });
  document.addEventListener('change', ev => { if (ev.target && ev.target.id === 'mc-file') { const f = ev.target.files[0]; ev.target.value = ''; pickImg(f); } });
  document.addEventListener('input', ev => { const e = ev.target; if (e && e.id === 'mc-in') { MC.draft[MC.ch] = e.value; e.style.height = 'auto'; e.style.height = Math.min(e.scrollHeight, 140) + 'px'; } });

  /* ---------- sondeo: pocas veces y solo lo necesario ---------- */
  setInterval(async () => {
    if (document.visibilityState === 'hidden' || !staffOn()) return;
    if (onChat()) {
      const ch = MC.ch; if (!MC.msgs[ch]) return; const n0 = MC.msgs[ch].length, full = Date.now() - MC.full > 30000;
      if (full) { MC.full = Date.now(); await load(ch); loadUnread().then(c => c && paintRail()); } else await poll(ch);
      if (MC.ch === ch) { const grew = MC.msgs[ch].length > n0; paint(false); if (grew) markRead(ch); }
    } else if (++MC.uTick % 15 === 0) { const c = await loadUnread(); if (c && /^#\/messages\/?$/.test(location.hash)) { KEEP = true; render(); } }
  }, 4000);
  window.addEventListener('hashchange', () => { if (/^#\/messages\/?$/.test(location.hash) && staffOn()) loadUnread().then(c => { if (c && /^#\/messages\/?$/.test(location.hash)) { KEEP = true; render(); } }); });

  window.mcView = view; window.mcAfter = after; window.mcShare = share;
  window.mcRow = () => !staffOn() ? '' : `<div class="set-list mc-list"><a class="dm-item mc-row" href="#/modchat" data-dir="next"><span class="mc-rowic">${svg('chat', 22)}</span><span class="dm-it"><b>${t('Moderadores')}</b><small>${t('Chat del equipo de moderación')}</small></span><span class="dm-meta">${MC.tot ? `<i class="dm-dot" aria-label="${E(t('Sin leer'))}"></i>` : ''}<span class="mc-pinic" title="${E(t('Fijado'))}">${svg('pin', 16)}</span></span></a></div>`;
})();
