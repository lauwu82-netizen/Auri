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
    eventos: '<rect x="4" y="5" width="16" height="15" rx="3"/><path d="M4 10h16M9 3v4M15 3v4"/>',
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
    users: '<circle cx="9" cy="8" r="3.4"/><path d="M2.8 20c.4-3.6 3-5.6 6.2-5.6s5.8 2 6.2 5.6"/><circle cx="17" cy="9" r="2.6"/><path d="M17.2 14.4c2.3.2 3.7 1.9 4 4.6"/>',
    grid: '<rect x="4" y="4" width="6.5" height="6.5" rx="1.6"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.6"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.6"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.6"/>',
    reply: '<path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 6 6v3"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    trash: '<path d="M4 7h16"/><path d="M9 7V5a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/><path d="M6 7l1 12a1 1 0 0 0 1 1h8a1 1 0 0 0 1-1l1-12"/><path d="M10 11v5M14 11v5"/>',
  };
  const svg = (k, s, lab) => `<svg viewBox="0 0 24 24" width="${s || 22}" height="${s || 22}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" ${lab ? `role="img" aria-label="${E(lab)}"` : 'aria-hidden="true"'}>${IC[k]}</svg>`;
  function E(s) { return String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])); }
  const Q = (s, r) => (r || document).querySelector(s);
  /* Hay dos equipos de moderación: español (canales «avisos», «chat»…) e inglés (canales «en-avisos», «en-chat»…) */
  const TEAM = id => String(id || '').startsWith('en-') ? 'en' : 'es';
  const BASE = id => String(id || '').replace(/^en-/, '');
  const isEv = id => BASE(id) === 'eventos';
  const CH0 = [['avisos', true], ['reglas', true], ['trabajo', true], ['chat', false], ['dudas', false], ['eventos', true]];
  const chOf = tm => CH0.map(([b, o]) => [tm === 'en' ? 'en-' + b : b, o]);
  const CHALL = chOf('es').concat(chOf('en'));
  let CHANS = chOf('es');
  const NAME = id => ({ avisos: t('Avisos'), reglas: t('Reglas'), trabajo: t('Trabajo'), chat: t('Chat'), dudas: t('Dudas'), eventos: t('Eventos') }[BASE(id)] || id);
  const ROLE = r => ({ OWNER: t('Owner'), ADMIN: t('Administración'), MODERATOR: t('Moderación') }[r] || '');
  const MC = { ch: 'avisos', msgs: {}, more: {}, unread: {}, tot: 0, ann: false, annOk: false, draft: {}, urls: {}, at: 0, full: 0, busy: false, uTick: 0, isl: false, reply: {}, mem: null, memBy: {}, memAt: 0, mn: [], ev: null, evImg: '', err: {}, team: 'es', myTeam: '', teamBy: {}, teams: undefined };
  const staffOn = () => typeof isStaff === 'function' && isStaff() && cloud() && !!sbSes();
  const me = () => (sbSes() || {}).uid || '';
  const isAdm = () => roleOf(S.user) === 'ADMIN';
  const ownerOnly = id => { const c = CHALL.find(x => x[0] === id); return !!(c && c[1]); };
  const canWrite = id => !ownerOnly(id) || isOwner() || (isAdm() && MC.ann);
  const canAll = () => isOwner() || isAdm();
  const canPin = () => isOwner() || (isAdm() && MC.ann);
  const onChat = () => /^#\/modchat(\/|$)/.test(location.hash);
  const repaintAll = () => { if (onChat()) { try { KEEP = true; } catch (e) { /* */ } render(); } };
  const hm = iso => { try { return new Date(iso).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }); } catch (e) { return ''; } };
  const dayKey = iso => { const d = new Date(iso); return d.getFullYear() + '-' + d.getMonth() + '-' + d.getDate(); };
  const dayLab = iso => { const d = new Date(iso), n = new Date(), y = new Date(Date.now() - 864e5);
    if (dayKey(iso) === dayKey(n)) return t('Hoy'); if (dayKey(iso) === dayKey(y)) return t('Ayer');
    try { return d.toLocaleDateString([], { day: 'numeric', month: 'long' }); } catch (e) { return ''; } };

  /* ---------- datos ---------- */
  const SEL0 = 'id,channel,user_id,body,kind,ref,card,img,pinned,created_at,edited_at,profiles(name,username,role)', SEL1 = SEL0 + ',reply_to,mod_reactions(user_id,emoji)';
  const SEL2 = 'id,channel,user_id,body,kind,ref,card,img,pinned,created_at,edited_at', SELS = [SEL1, SEL0, SEL2]; let SELI = 0;                                                         // si Supabase aún no tiene la SQL 172, se pide sin reacciones ni respuestas
  /** Pide los mensajes; si Supabase rechaza la consulta completa prueba con una más simple (y guarda el motivo si todo falla) */
  async function getM(f, ch) {
    let r; for (let i = SELI; i < SELS.length; i++) { r = await sbApi(f(SELS[i])); if (r.ok) { SELI = i; if (ch) delete MC.err[ch]; return r; } if (r.status === 401 || r.status === 403) break; }
    if (ch) MC.err[ch] = (r && r.status ? r.status + ' · ' : '') + clip(rpcMsg(r), 140); return r;
  }
  async function load(ch) {
    const r = await getM(S0 => `/rest/v1/mod_messages?select=${S0}&channel=eq.${ch}&order=created_at.desc&limit=100`, ch);
    if (!r.ok || !Array.isArray(r.data)) return false;
    const rows = r.data.slice().reverse(), old = MC.msgs[ch] || [];
    const keep = rows.length >= 100 ? old.filter(m => m.created_at < rows[0].created_at) : [];
    if (MC.more[ch] === undefined) MC.more[ch] = rows.length >= 100;
    MC.msgs[ch] = keep.concat(rows); return true;
  }
  async function poll(ch) {
    const l = MC.msgs[ch]; if (!l) return load(ch);
    const last = l.length ? l[l.length - 1].created_at : '';
    const r = await getM(S0 => `/rest/v1/mod_messages?select=${S0}&channel=eq.${ch}&order=created_at.asc&limit=100${last ? '&created_at=gt.' + encodeURIComponent(last) : ''}`);
    if (!r.ok || !Array.isArray(r.data) || !r.data.length) return false;
    const ids = new Set(l.map(m => m.id)); r.data.forEach(m => { if (!ids.has(m.id)) l.push(m); }); return true;
  }
  async function older(ch) {
    const l = MC.msgs[ch] || []; if (!l.length) return;
    const r = await getM(S0 => `/rest/v1/mod_messages?select=${S0}&channel=eq.${ch}&order=created_at.desc&limit=100&created_at=lt.${encodeURIComponent(l[0].created_at)}`);
    if (!r.ok || !Array.isArray(r.data)) return;
    MC.msgs[ch] = r.data.slice().reverse().concat(l); if (r.data.length < 100) MC.more[ch] = false;
    const box = Q('#mc-msgs'), h = box ? box.scrollHeight : 0; paint(true); if (box) box.scrollTop = box.scrollHeight - h;
  }
  async function loadUnread() {
    if (!staffOn()) return;
    if (MC.teams === undefined) await loadMembers();
    const r = await sbApi('/rest/v1/rpc/mod_unread', { method: 'POST', body: {} });
    if (!r.ok || !Array.isArray(r.data)) return;
    const u = {}; let tot = 0; r.data.forEach(x => { u[x.channel] = x.n; tot += x.n; });
    const ch = JSON.stringify(u) !== JSON.stringify(MC.unread); MC.unread = u; MC.tot = tot; const m = await loadMentions(); return ch || m;
  }
  /* miembros del equipo (para @menciones, la lista de miembros y los eventos) */
  async function loadMembers(force) {
    if (!staffOn()) return MC.mem || [];
    if (MC.mem && !force && Date.now() - MC.memAt < 300000) return MC.mem;
    const [r, q] = await Promise.all([sbApi('/rest/v1/profiles?select=id,name,username,role&role=in.(OWNER,ADMIN,MODERATOR)&order=name.asc&limit=200'), sbApi('/rest/v1/mod_team_members?select=user_id,team&limit=500')]);
    MC.teams = !!(q.ok && Array.isArray(q.data));                          // sin la SQL 176 no hay equipos
    if (MC.teams) { MC.teamBy = {}; q.data.forEach(x => { MC.teamBy[x.user_id] = x.team; }); MC.myTeam = MC.teamBy[me()] || 'es'; if (!isOwner()) LS.set(uk('mcteam'), MC.myTeam); }
    if (r.ok && Array.isArray(r.data)) {
      MC.mem = r.data; MC.memAt = Date.now(); MC.memBy = {}; r.data.forEach(x => { if (x.username) MC.memBy[String(x.username).toLowerCase()] = x; });
      try { if (typeof sbKnow === 'function') await sbKnow(r.data.map(x => x.id)); } catch (e) { /* */ }
    }
    return MC.mem || [];
  }
  const myTeam = () => MC.myTeam || LS.get(uk('mcteam'), 'es');
  const memT = () => (MC.mem || []).filter(x => x.role === 'OWNER' || (MC.teamBy[x.id] || 'es') === MC.team);
  const teamCnt = tm => { let u = 0, o = 0, x = 0; chOf(tm).forEach(([id]) => { u += MC.unread[id] || 0; const c = mnCnt(id); o += c.o; x += c.x; }); return { u, o, x }; };
  /* menciones sin leer (de todos los canales) */
  const mnOf = ch => MC.mn.filter(x => x.channel === ch);
  const mnCnt = ch => { const l = ch ? mnOf(ch) : MC.mn; return { o: l.filter(x => x.by_owner).length, x: l.filter(x => !x.by_owner).length }; };
  async function loadMentions() {
    if (!staffOn()) return false;
    const r = await sbApi('/rest/v1/mod_mentions?select=message_id,channel,by_owner,created_at,by:profiles!by_user(name)&read_at=is.null&order=created_at.asc&limit=200');
    if (!r.ok || !Array.isArray(r.data)) return false;
    const ch = JSON.stringify(r.data.map(x => x.message_id)) !== JSON.stringify(MC.mn.map(x => x.message_id)); MC.mn = r.data; mnAlert(); return ch;
  }
  /** Aviso en la isla de Auri cuando te mencionan (dorado y con prioridad si es la Owner) */
  function mnAlert() {
    const K = uk('mcmn'), seen = LS.get(K, ''); if (!seen) { LS.set(K, new Date().toISOString()); return; }
    const newest = MC.mn.reduce((a, x) => (x.created_at > a ? x.created_at : a), seen); if (newest !== seen) LS.set(K, newest);
    const fresh = MC.mn.filter(x => x.created_at > seen && !(onChat() && MC.ch === x.channel)); if (!fresh.length) return;
    const f = fresh.find(x => x.by_owner) || fresh[fresh.length - 1], who = f.by_owner ? t('Owner') : ((f.by || {}).name || t('Alguien'));
    if (typeof isleNote === 'function') isleNote(t('{n} te ha mencionado', { n: who }), t('en {c}', { c: NAME(f.channel) + (isOwner() && TEAM(f.channel) === 'en' ? ' · EN' : '') }), { gold: !!f.by_owner, href: '#/modchat/' + f.channel });
  }
  function mnRead(ids) {
    ids = ids.filter(id => MC.mn.some(x => x.message_id === id)); if (!ids.length) return;
    MC.mn = MC.mn.filter(x => !ids.includes(x.message_id)); ids.forEach(id => { const n = Q('#mc-m-' + id); if (n) { n.removeAttribute('data-mn'); n.classList.remove('mc-mnu'); } });
    paintRail(); paintMnb(); sbApi('/rest/v1/rpc/mod_mention_read', { method: 'POST', body: { p_ids: ids } });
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
  const EMO = ['👍', '❤️', '😂', '😮', '😢', '🙏'];
  const EMO_MORE = ['😀', '😁', '🥹', '😍', '🥰', '😘', '😎', '🤔', '😅', '😭', '😡', '🤯', '🥳', '😴', '🙌', '👏', '👌', '✌️', '🤝', '💪', '🔥', '✨', '🎉', '💜', '💙', '💚', '🧡', '💔', '👀', '✅', '❌', '⭐'];
  const bgGet = () => { try { const v = LS.get(uk('mcbg'), null); return v && typeof v.d === 'string' && v.d.indexOf('data:image/') === 0 ? v : null; } catch (e) { return null; } };
  const clip = (s, n) => { s = String(s || ''); return s.length > n ? s.slice(0, n - 1) + '…' : s; };
  const prevOf = m => m.kind === 'text' ? m.body : m.kind === 'image' ? t('Imagen') : (m.card || {}).title || '';
  function who(m) {
    const p = m.profiles || MC.mem && MC.mem.find(x => x.id === m.user_id) || {}, mine = m.user_id === me(), key = mine && S.user ? S.user : remoteKey(m.user_id), known = typeof getUsers === 'function' && !!getUsers()[key];
    return { p, mine, key, known, role: p.role || '', nm: (typeof uName === 'function' && known ? uName(key) : '') || p.name || p.username || '?' };
  }
  function groups(l) {
    const out = [];
    l.forEach(m => { const g = out[out.length - 1], pv = g && g.l[g.l.length - 1];
      if (g && g.uid === m.user_id && dayKey(pv.created_at) === dayKey(m.created_at) && new Date(m.created_at) - new Date(pv.created_at) < 300000) g.l.push(m); else out.push({ uid: m.user_id, l: [m] }); });
    return out;
  }
  function quoteHTML(m) {
    if (!m.reply_to) return '';
    const o = findMsg(m.reply_to), w = o ? who(o) : null;
    return `<button type="button" class="mc-q" data-mc="qjump" data-id="${E(m.reply_to)}"><b>${E(w ? w.nm : t('Mensaje anterior'))}</b><span>${E(o ? clip(prevOf(o), 90) : t('Ya no está disponible'))}</span></button>`;
  }
  function rxHTML(m) {
    const l = m.mod_reactions || []; if (!l.length) return '';
    const by = {}; l.forEach(x => { (by[x.emoji] = by[x.emoji] || []).push(x.user_id); });
    return `<div class="mc-rx">${Object.keys(by).map(e => `<button type="button" class="mc-rc ${by[e].includes(me()) ? 'me' : ''}" data-mc="rx" data-id="${E(m.id)}" data-e="${E(e)}" aria-pressed="${by[e].includes(me())}" aria-label="${E(e + ' ' + by[e].length)}"><span>${E(e)}</span><b>${by[e].length}</b></button>`).join('')}</div>`;
  }
  /** @usuario dentro de un texto: se resalta si es alguien del equipo (dorado si lo escribe la Owner) */
  const MN_RE = /(^|[^A-Za-z0-9_.@])@([A-Za-z0-9_.]{3,20})/g;
  function mnText(h, m) {
    if (!MC.mem) return h; const ow = ((m.profiles || {}).role) === 'OWNER';
    return h.replace(MN_RE, (all, pre, u) => { const un = u.replace(/\.+$/, ''), all2 = un.toLowerCase() === 'todos', x = all2 ? { id: me() } : MC.memBy[un.toLowerCase()]; if (!x) return all;
      return `${pre}<span class="mc-mn${ow ? ' ow' : ''}${x.id === me() ? ' me' : ''}">@${E(un)}</span>${E(u.slice(un.length))}`; });
  }
  const hasAll = tx => canAll() && /(^|[^A-Za-z0-9_.@])@todos(?![A-Za-z0-9_])/i.test(tx);
  const mnIds = tx => { const ids = new Set(); let m; MN_RE.lastIndex = 0; while ((m = MN_RE.exec(tx))) { const x = MC.memBy[m[2].replace(/\.+$/, '').toLowerCase()]; if (x && x.id !== me()) ids.add(x.id); } return [...ids].slice(0, 10); };
  function bubHTML(m, last) {
    const w = who(m); let body = '';
    if (m.kind === 'image' && m.img) body = `<img class="mc-img" data-mcimg="${E(m.img)}" data-mc="zoom" alt="">`;
    else if (m.kind === 'book' || m.kind === 'report') {
      const c = m.card || {}, ok = /^#\/(moderation|story)\//.test(c.href || '') || c.href === '#/moderation';
      body = `${m.body ? `<p class="mc-t">${E(m.body).replace(/\n/g, '<br>')}</p>` : ''}<a class="mc-card" ${ok ? `href="${E(c.href)}" data-dir="next"` : ''}><span class="mc-card-ic">${svg(m.kind === 'book' ? 'book' : 'flag', 20)}</span><span class="mc-card-tx"><small>${m.kind === 'book' ? t('Libro en revisión') : t('Reporte')}</small><b>${E(c.title || '')}</b>${c.sub ? `<small>${E(c.sub)}</small>` : ''}</span><span class="mc-card-go">${t('Abrir')}</span></a>`;
    } else body = `<p class="mc-t">${mnText(E(m.body), m).replace(/\n/g, '<br>')}${m.edited_at ? ` <small class="mc-ed">${t('(editado)')}</small>` : ''}</p>`;
    const unr = MC.mn.some(x => x.message_id === m.id);
    return `<div class="mc-m${unr ? ' mc-mnu' : ''}" id="mc-m-${E(m.id)}" data-id="${E(m.id)}"${unr ? ' data-mn="1"' : ''}><div class="dm-bs mc-bs" data-mcb="${E(m.id)}" ${typeof dmSkAttrs === 'function' ? dmSkAttrs(w.mine ? S.user : remoteKey(m.user_id)) : ''}><div class="cr-b ${w.mine ? 'me' : 'them'}${last ? ' tail' : ''} mc-bub ${m.kind === 'image' ? 'img' : ''} ${m.kind}">${quoteHTML(m)}${body}${m.pinned ? `<span class="mc-pi" aria-label="${E(t('Fijado'))}">${svg('pin', 12)}</span>` : ''}</div></div>${rxHTML(m)}</div>`;
  }
  function groupHTML(g) {
    const w = who(g.l[0]), n = g.l.length;
    return `<div class="mc-g"><a class="mc-av2 dm-av" href="#/user/${encodeURIComponent(w.key)}" data-dir="next" aria-label="${E(w.nm)}">${typeof framedAvatar === 'function' && w.known ? framedAvatar(w.key, 's38') : `<span class="mc-av ${avCls(w.role)}" aria-hidden="true">${E(w.nm.slice(0, 1).toUpperCase())}</span>`}</a>
      <div class="mc-gc"><div class="mc-mh"><b class="mc-nm"${typeof nfAttr === 'function' && w.known ? nfAttr(w.key) : ''}>${E(w.nm)}</b>${w.role ? `<span class="mc-role ${avCls(w.role)}">${E(ROLE(w.role))}</span>` : ''}<time>${E(hm(g.l[0].created_at))}</time></div>${g.l.map((m, i) => bubHTML(m, i === n - 1)).join('')}</div></div>`;
  }
  function paint(force) {
    const box = Q('#mc-msgs'); if (!box) return; const ch = MC.ch, l = MC.msgs[ch];
    if (isEv(ch)) return paintEvents(force);
    if (!l) { box.innerHTML = MC.err[ch] ? `<div class="mc-empty mc-fail"><p>${t('No se pudo cargar el chat.')}</p><small>${E(MC.err[ch])}</small><button type="button" class="button" data-mc="retry">${t('Reintentar')}</button></div>` : `<p class="mc-empty">${t('Cargando…')}</p>`; box.dataset.sig = ''; return; }
    const sig = ch + '|' + MC.more[ch] + '|' + l.map(m => m.id + (m.pinned ? 'p' : '') + (m.edited_at || '') + (m.reply_to || '') + (m.mod_reactions || []).map(x => x.user_id.slice(0, 4) + x.emoji).join('')).join(',') + (MC.mem ? '|m' : '') + '|' + MC.mn.map(x => x.message_id.slice(0, 6)).join('');
    if (!force && box.dataset.sig === sig) return;
    const first = !box.dataset.sig || box.dataset.ch !== ch, near = box.scrollHeight - box.scrollTop - box.clientHeight < 140;
    let out = MC.more[ch] ? `<button type="button" class="mc-older" data-mc="older">${t('Ver mensajes anteriores')}</button>` : '', day = '';
    if (!l.length) out += `<p class="mc-empty">${t('Todavía no hay mensajes en este canal.')}</p>`;
    groups(l).forEach(g => { const k = dayKey(g.l[0].created_at); if (k !== day) { day = k; out += `<div class="mc-day">${E(dayLab(g.l[0].created_at))}</div>`; } out += groupHTML(g); });
    box.innerHTML = out; box.dataset.sig = sig; box.dataset.ch = ch;
    if (first || near) box.scrollTop = box.scrollHeight;
    fillImgs(); paintPin(); paintMnb(); mnObserve();
  }
  function paintPin() {
    const b = Q('#mc-pin'); if (!b) return; const ps = (MC.msgs[MC.ch] || []).filter(m => m.pinned);
    if (!ps.length) { b.innerHTML = ''; return; }
    const m = ps[ps.length - 1];
    b.innerHTML = `<button type="button" class="mc-pinbar" data-mc="pinjump" data-id="${E(m.id)}">${svg('pin', 18)}<span><small>${t('Mensaje fijado')}${ps.length > 1 ? ' · +' + (ps.length - 1) : ''}</small><b>${E(clip(prevOf(m), 120))}</b></span></button>`;
  }
  const unrPaint = c => { if (!c) return; paintRail(); paintMnb(); if (onChat() && !isEv(MC.ch)) paint(false); };
  const chipsHTML = ch => { const n = MC.unread[ch] || 0, c = mnCnt(ch); return (n && ch !== MC.ch ? `<b class="mc-bd">${n > 99 ? '99+' : n}</b>` : '') + (c.o ? `<b class="mc-at ow" aria-label="${E(t('Menciones de la Owner'))}"><i>@</i>${c.o}</b>` : '') + (c.x ? `<b class="mc-at" aria-label="${E(t('Menciones'))}"><i>@</i>${c.x}</b>` : ''); };
  /** Selector ES / EN (solo la Owner): un punto avisa si hay algo sin leer en el otro equipo */
  function teamHTML() {
    if (!isOwner() || !MC.teams) return ''; const oth = MC.team === 'es' ? 'en' : 'es', c = teamCnt(oth), dot = c.u || c.o || c.x;
    return ['es', 'en'].map(tm => `<a class="mc-tmb${tm === MC.team ? ' on' : ''}" href="#/modchat/${tm === 'en' ? 'en-' : ''}${BASE(MC.ch)}" ${tm === MC.team ? 'aria-current="true"' : ''} aria-label="${E(tm === 'en' ? t('Equipo en inglés') : t('Equipo en español'))}">${tm.toUpperCase()}${tm !== MC.team && dot ? `<i class="mc-tmd${c.o ? ' ow' : ''}"></i>` : ''}</a>`).join('');
  }
  function paintRail() {
    const r = Q('#mc-isl'); if (!r) return; const tb = Q('#mc-tm'); if (tb) tb.innerHTML = teamHTML();
    r.querySelectorAll('[data-ch]').forEach(a => { const c = a.querySelector('[data-chips]'); if (c) c.innerHTML = chipsHTML(a.dataset.ch); });
    const dot = Q('#mc-cb-dot'); if (dot) { const els = CHANS.filter(([id]) => id !== MC.ch); dot.hidden = !els.some(([id]) => MC.unread[id] || mnCnt(id).o || mnCnt(id).x); dot.classList.toggle('ow', els.some(([id]) => mnCnt(id).o > 0)); }
  }
  /** Botoncito de arroba con número: te lleva a las menciones de este canal, en orden */
  function paintMnb() {
    const b = Q('#mc-mnb'); if (!b) return; const c = mnCnt(MC.ch), n = c.o + c.x; b.hidden = !n; b.classList.toggle('ow', c.o > 0); b.innerHTML = n ? `<i>@</i>${n}` : '';
    b.setAttribute('aria-label', t('Ir a la siguiente mención ({n})', { n }));
  }
  async function loadFrom(ch, ts) {
    const r = await getM(S0 => `/rest/v1/mod_messages?select=${S0}&channel=eq.${ch}&order=created_at.asc&limit=200&created_at=gte.${encodeURIComponent(ts)}`);
    if (r.ok && Array.isArray(r.data) && r.data.length) { MC.msgs[ch] = r.data; MC.more[ch] = true; }
  }
  async function mnGo() {
    const l = mnOf(MC.ch); if (!l.length) return; const x = l[0]; let n = Q('#mc-m-' + x.message_id);
    if (!n) { await loadFrom(MC.ch, x.created_at); paint(true); n = Q('#mc-m-' + x.message_id); }
    if (!n) { mnRead([x.message_id]); return toast(t('Ese mensaje ya no está.')); }
    n.scrollIntoView({ block: 'center' }); n.classList.add('flash'); setTimeout(() => n.classList.remove('flash'), 1600); mnRead([x.message_id]);
  }
  let MNIO = null;
  function mnObserve() {                                                   // una mención que ya estás viendo se marca como leída
    if (MNIO) { MNIO.disconnect(); MNIO = null; } const box = Q('#mc-msgs'); if (!box || !('IntersectionObserver' in window)) return;
    MNIO = new IntersectionObserver(es => { const ids = es.filter(e => e.isIntersecting).map(e => e.target.dataset.id); if (ids.length) setTimeout(() => { if (onChat()) mnRead(ids.filter(id => { const n = Q('#mc-m-' + id); return n && n.hasAttribute('data-mn'); })); }, 2500); }, { root: box, threshold: .6 });
    box.querySelectorAll('.mc-m[data-mn]').forEach(n => MNIO.observe(n));
  }
  /* ---------- @ para mencionar: lista de miembros en formato glosario ---------- */
  const fold = x => String(x || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
  const nmOf = x => x.name || x.username || '';
  function avOf(uid, x) {
    const key = uid === me() && S.user ? S.user : remoteKey(uid), known = typeof getUsers === 'function' && !!getUsers()[key];
    return { key, known, av: typeof framedAvatar === 'function' && known ? framedAvatar(key, 's30') : `<span class="mc-av ${avCls(x.role)}" aria-hidden="true">${E(nmOf(x).slice(0, 1).toUpperCase() || '?')}</span>` };
  }
  function mnPanel(q) {
    const qq = fold(q), mem = memT().filter(x => x.id !== me()), srt = (a, b) => fold(nmOf(a)).localeCompare(fold(nmOf(b)));
    const pre = mem.filter(x => !qq || fold(nmOf(x)).startsWith(qq) || fold(x.username).startsWith(qq)).sort(srt);
    const con = qq ? mem.filter(x => !pre.includes(x) && (fold(nmOf(x)).includes(qq) || fold(x.username).includes(qq))).sort(srt) : [];
    const lt = x => { const c = fold(nmOf(x)).charAt(0).toUpperCase(); return /[A-Z]/.test(c) ? c : '#'; };
    const rows = (l, hl) => { let last = '', out = ''; l.forEach(x => { const c = lt(x); if (c !== last) { last = c; out += `<div class="mc-gl${hl ? ' on' : ''}" data-l="${c}">${c}</div>`; }
      const a = avOf(x.id, x); out += `<button type="button" class="mc-mrw" data-mc="mn-pick" data-u="${E(x.username || '')}">${a.av}<span class="mc-mi"><b>${E(nmOf(x))}</b><small>@${E(x.username || '')}</small></span>${x.role && x.role !== 'MODERATOR' ? `<span class="mc-role ${avCls(x.role)}">${E(ROLE(x.role))}</span>` : ''}</button>`; }); return out; };
    const letters = [...new Set(pre.map(lt))], todos = canAll() && (!qq || 'todos'.startsWith(qq)) ? `<button type="button" class="mc-mrw mc-all" data-mc="mn-pick" data-u="todos"><span class="mc-av ow" aria-hidden="true">@</span><span class="mc-mi"><b>todos</b><small>${E(t('Avisar a todo el equipo'))}</small></span></button>` : '';
    if (!pre.length && !con.length && !todos) return `<p class="mc-mp-e">${t('No hay miembros con ese nombre.')}</p>`;
    return `<div class="mc-mp-h">${t('Mencionar a un miembro')}</div><div class="mc-mp-w"><div class="mc-mp-b" id="mc-mp-b">${todos}${rows(pre, true)}${con.length ? `<div class="mc-mp-s">${E(t('También contienen «{q}»', { q }))}</div>${rows(con, false)}` : ''}</div>${letters.length > 1 ? `<div class="mc-mp-r" aria-hidden="true">${letters.map(c => `<button type="button" tabindex="-1" data-mc="mn-l" data-l="${c}">${c}</button>`).join('')}</div>` : ''}</div>`;
  }
  function mnCheck() {
    const ta = Q('#mc-in'), f = Q('#mc-foot'); if (!ta || !f) return; let p = Q('#mc-mp');
    const m = /(^|\s)@([^\s@]{0,20})$/.exec(ta.value.slice(0, ta.selectionStart || 0));
    if (!m || isEv(MC.ch) || !canWrite(MC.ch)) { if (p) p.remove(); const nb = Q('#mc-mnb'); if (nb) nb.classList.remove('off'); return; }
    if (!MC.mem) { loadMembers().then(() => mnCheck()); return; }
    if (!p) { p = document.createElement('div'); p.id = 'mc-mp'; p.className = 'mc-mp'; p.addEventListener('pointerdown', ev => ev.preventDefault()); f.prepend(p); }
    p.innerHTML = mnPanel(m[2]); const nb = Q('#mc-mnb'); if (nb) nb.classList.add('off');
  }
  function mnPick(u) {
    const ta = Q('#mc-in'); if (!ta || !u) return; const pos = ta.selectionStart || ta.value.length, before = ta.value.slice(0, pos), after = ta.value.slice(pos), nb = before.replace(/@([^\s@]{0,20})$/, '@' + u + ' ');
    ta.value = nb + after; MC.draft[MC.ch] = ta.value; ta.focus(); try { ta.setSelectionRange(nb.length, nb.length); } catch (e) { /* */ } const p = Q('#mc-mp'); if (p) p.remove(); const mb = Q('#mc-mnb'); if (mb) mb.classList.remove('off');
  }
  function footHTML() {
    const ch = MC.ch;
    if (isEv(ch)) return canEv() ? `<button type="button" class="button mc-evnew" data-mc="evnew">${svg('plus', 18)}<span>${t('Crear evento')}</span></button>` : `<div class="mc-lock">${svg('lock', 18)}<span>${t('Solo la Owner y administradores publican eventos')}</span></div>`;
    if (!canWrite(ch)) return `<div class="mc-lock">${svg('lock', 18)}<span>${isAdm() ? t('Solo la Owner puede escribir aquí, o quien ella autorice.') : t('Solo la Owner puede escribir aquí')}</span></div>`;
    const rp = MC.reply[ch] && findMsg(MC.reply[ch]), rw = rp && who(rp);
    return `${rp ? `<div class="mc-rp"><span class="mc-rpi">${svg('reply', 16)}</span><div><b>${E(t('Respondiendo a {n}', { n: rw.nm }))}</b><small>${E(clip(prevOf(rp), 90))}</small></div><button type="button" class="mc-rpx" data-mc="rpx" aria-label="${E(t('Cancelar respuesta'))}">${svg('x', 16)}</button></div>` : ''}
      <div class="mc-comp"><button type="button" class="mc-cb" data-mc="pick" aria-label="${E(t('Enviar una imagen'))}">${svg('img', 20)}</button><input type="file" id="mc-file" accept="image/*" hidden>
      <textarea id="mc-in" class="mc-in" rows="1" maxlength="2000" placeholder="${E(canWrite(ch) && ownerOnly(ch) ? t('Escribe un aviso…') : t('Escribe un mensaje…'))}" aria-label="${E(t('Mensaje'))}">${E(MC.draft[ch] || '')}</textarea>
      <button type="button" class="mc-send" data-mc="send" aria-label="${E(t('Enviar'))}">${svg('send', 20)}</button></div>`;
  }
  function bgHTML() {
    const b = bgGet(); if (!b) return '<div class="mc-bg0" aria-hidden="true"></div>';
    const u = `style="background-image:url('${b.d}')"`;
    return `<div class="mc-bgl" ${u} aria-hidden="true"></div>${b.fx ? `<div class="mc-bgb" ${u} aria-hidden="true"></div>` : ''}<div class="mc-bgd" style="--d:${(Math.min(60, +b.dim || 0)) / 100}" aria-hidden="true"></div>`;
  }
  function view(b) {
    if (!staffOn()) return `<main class="page"><p class="helper" style="padding:24px">${t('Solo el equipo de moderación puede entrar aquí.')}</p><a class="button" href="#/">${t('Volver')}</a></main>`;
    const tm = isOwner() ? (CHALL.some(c => c[0] === b) ? TEAM(b) : LS.get(uk('mcteam'), 'es')) : (MC.teams === false ? 'es' : myTeam());
    const bs = CHALL.some(c => c[0] === b) ? BASE(b) : 'avisos'; if (tm !== MC.team) { MC.ev = null; MC.evSig = ''; }
    MC.team = tm; CHANS = chOf(tm); MC.ch = (tm === 'en' ? 'en-' : '') + bs; const ch = MC.ch; MC.isl = false; if (isOwner()) LS.set(uk('mcteam'), tm);
    const others = CHANS.some(([id]) => id !== ch && (MC.unread[id] || mnCnt(id).o || mnCnt(id).x)), ownMn = CHANS.some(([id]) => id !== ch && mnCnt(id).o);
    return `<main class="mc${bgGet() ? ' has-bg' : ''}" id="mc">${bgHTML()}
      <header class="mc-top"><button type="button" class="mc-cb" data-mc="isl" id="mc-isb" aria-label="${E(t('Canales'))}" aria-expanded="false" aria-controls="mc-isl">${svg('grid', 20)}<i class="mc-cd${ownMn ? ' ow' : ''}" id="mc-cb-dot" ${others ? '' : 'hidden'}></i></button>
        <h1 class="mc-h1">${E(NAME(ch))}${ownerOnly(ch) && !canWrite(ch) ? `<span class="mc-h1l" aria-label="${E(t('Solo lectura'))}">${svg('lock', 14)}</span>` : ''}</h1><span class="mc-sp"></span><div class="mc-tm" id="mc-tm">${teamHTML()}</div>
        <button type="button" class="mc-cb" data-mc="members" aria-label="${E(t('Miembros del equipo'))}">${svg('users', 20)}</button>
        <button type="button" class="mc-cb" data-mc="opts" aria-label="${E(t('Opciones del chat'))}">${svg('gear', 20)}</button></header>
      <div class="mc-scrim" data-mc="isl" hidden></div>
      <nav class="mc-isl" id="mc-isl" aria-label="${E(t('Canales'))}" aria-hidden="true">
        ${CHANS.map(([id]) => `<a class="mc-ch ${id === ch ? 'on' : ''}" href="#/modchat/${id}" data-ch="${id}" tabindex="-1" ${id === ch ? 'aria-current="page"' : ''}><span class="mc-ri">${svg(BASE(id), 20)}</span><span class="mc-rn">${E(NAME(id))}</span><span class="mc-chips" data-chips>${chipsHTML(id)}</span></a>`).join('')}<a class="mc-ch mc-out" href="#/messages" data-dir="prev" tabindex="-1"><span class="mc-ri">${svg('back', 20)}</span><span class="mc-rn">${t('Salir')}</span></a></nav>
      <div id="mc-pin"></div><div class="mc-msgs" id="mc-msgs" aria-live="polite"></div><button type="button" class="mc-mnb" id="mc-mnb" data-mc="mngo" hidden></button><footer class="mc-foot" id="mc-foot">${footHTML()}</footer></main>`;
  }
  async function after() {
    if (!staffOn()) return; const ch = MC.ch;
    paint(true); loadAnn(); loadMembers().then(() => {
      if (!onChat() || MC.ch !== ch) return;
      if (!isOwner() && MC.teams && TEAM(ch) !== myTeam()) { location.replace('#/modchat/' + (myTeam() === 'en' ? 'en-' : '') + BASE(ch)); return; }   // cada quien solo entra a su equipo
      const tb = Q('#mc-tm'); if (tb) tb.innerHTML = teamHTML(); paint(true); paintMnb(); });
    if (isEv(ch)) { await loadEvents(); if (onChat() && MC.ch === ch) { paint(true); markRead(ch); } loadUnread().then(unrPaint); return; }
    const ok = await load(ch); MC.at = Date.now(); if (location.hash.indexOf('#/modchat') === 0 && MC.ch === ch) { paint(true); if (ok) markRead(ch); } loadUnread().then(unrPaint);
  }

  /* ---------- hojas (menús desde abajo) ---------- */
  function sheet(html, cls) {
    closeSheet(); const m = document.createElement('div'); m.className = 'modal mc-sheet ' + (cls || ''); m.id = 'mc-sh';
    m.innerHTML = `<div class="modal-box mc-box" role="dialog" aria-modal="true"><span class="mc-grab" aria-hidden="true"></span>${html}</div>`;
    m.addEventListener('click', ev => { if (ev.target === m) closeSheet(); }); document.body.appendChild(m); return m;
  }
  const closeSheet = () => { const m = Q('#mc-sh'); if (m) m.remove(); };
  const opt = (a, ic, lab, id, bad) => `<button type="button" class="mc-opt ${bad ? 'bad' : ''}" data-mc="${a}" data-id="${E(id || '')}">${svg(ic, 22)}<span>${E(lab)}</span></button>`;
  const findMsg = id => { for (const k in MC.msgs) { const m = (MC.msgs[k] || []).find(x => x.id === id); if (m) return m; } return null; };
  const closeOv = () => { const o = Q('#mc-ov'); if (o) { o.classList.remove('in'); setTimeout(() => o.remove(), 160); } };
  /** Cuadro de mantener presionado (también lo usan los chats individuales): todo se desenfoca y queda el mensaje con reacciones arriba y acciones abajo.
   *  cfg: { html, right, mr:[emojis míos], acts:[[clave, icono, texto, rojo]], onReact(e), onAct(clave), onMore() } */
  function ovShow(el, cfg) {
    closeOv(); const r = el.getBoundingClientRect(), vw = window.innerWidth, vh = window.innerHeight, o = document.createElement('div'); o.id = 'mc-ov'; o.className = 'mc-ov';
    o.innerHTML = `<div class="mc-ov-bg"></div><div class="mc-ov-in" id="mc-ovi" style="left:${Math.max(10, Math.min(r.left, vw - 60))}px;top:${r.top}px">
      <div class="mc-eb" role="group" aria-label="${E(t('Reacciones'))}">${EMO.map(e => `<button type="button" class="${cfg.mr.includes(e) ? 'on' : ''}" data-e="${E(e)}" aria-label="${E(e)}">${e}</button>`).join('')}<button type="button" class="mc-eb-p" data-more aria-label="${E(t('Más reacciones'))}">${svg('plus', 18)}</button></div>
      <div class="mc-ov-msg">${cfg.html || el.outerHTML}</div>
      <div class="mc-am" role="menu">${cfg.acts.map(([a, ic, lab, bad]) => `<button type="button" role="menuitem" class="${bad ? 'bad' : ''}" data-a="${E(a)}"><span>${E(lab)}</span>${svg(ic, 19)}</button>`).join('')}</div></div>`;
    document.body.appendChild(o);
    o.addEventListener('click', ev => {
      const b = ev.target.closest('button'); if (!b) { if (ev.target.classList.contains('mc-ov-bg')) closeOv(); return; }
      if (b.dataset.e) { closeOv(); cfg.onReact(b.dataset.e); } else if (b.hasAttribute('data-more')) { closeOv(); emojiSheet(cfg.mr, cfg.onReact); } else if (b.dataset.a) { closeOv(); cfg.onAct(b.dataset.a); }
    });
    const box = Q('#mc-ovi', o), cl = Q('.mc-ov-msg', o), eb = Q('.mc-eb', o), top0 = 8 + (parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--sat')) || 0);
    cl.style.maxWidth = Math.min(vw - 24, 360) + 'px';
    let h = box.offsetHeight, top = r.top - eb.offsetHeight - 10; const maxH = vh - 40;
    if (h > maxH) { cl.style.maxHeight = Math.max(80, maxH - eb.offsetHeight - Q('.mc-am', o).offsetHeight - 24) + 'px'; h = box.offsetHeight; }
    top = Math.max(top0 + 36, Math.min(top, vh - 14 - h)); box.style.top = top + 'px';
    const w = box.offsetWidth; box.style.left = Math.max(10, Math.min(cfg.right ? r.right - w : r.left, vw - w - 10)) + 'px';
    if (cfg.right) box.style.alignItems = 'flex-end';
    requestAnimationFrame(() => o.classList.add('in'));
    try { if (navigator.vibrate) navigator.vibrate(8); } catch (e) { /* */ }
  }
  function emojiSheet(mr, cb) {
    sheet(`<h2>${t('Reacciones')}</h2><div class="mc-eg" id="mc-eg">${EMO.concat(EMO_MORE).map(e => `<button type="button" class="${mr.includes(e) ? 'on' : ''}" data-e="${E(e)}" aria-label="${E(e)}">${e}</button>`).join('')}</div>`);
    const g = Q('#mc-eg'); if (g) g.addEventListener('click', ev => { const b = ev.target.closest('button'); if (b && b.dataset.e) { closeSheet(); cb(b.dataset.e); } });
  }
  window.mcOv = ovShow;
  function overlay(id, el) {
    const m = findMsg(id); if (!m || !el) return;
    const mine = m.user_id === me(), okw = canWrite(m.channel), txt = m.kind === 'text';
    const acts = [['reply', 'reply', t('Responder')]];
    if (txt) acts.push(['copy', 'copy', t('Copiar')]);
    if (canPin()) acts.push(['pin', 'pin', m.pinned ? t('Quitar de fijados') : t('Fijar')]);
    if (txt && (isOwner() || (mine && okw))) acts.push(['edit', 'edit', t('Editar')]);
    if (isOwner() || (mine && okw)) acts.push(['del', 'trash', t('Eliminar'), 1]);
    ovShow(el, { right: false, mr: (m.mod_reactions || []).filter(x => x.user_id === me()).map(x => x.emoji), acts, onReact: e => react(id, e), onAct: a => act(a, id) });
  }
  async function react(id, e) {
    closeOv(); closeSheet(); const m = findMsg(id); if (!m) return; const l = m.mod_reactions = m.mod_reactions || [], i = l.findIndex(x => x.user_id === me() && x.emoji === e), had = i >= 0;
    if (!had && l.filter(x => x.user_id === me()).length >= 5) return toast(t('Puedes poner hasta 5 reacciones por mensaje'));
    if (had) l.splice(i, 1); else l.push({ user_id: me(), emoji: e }); paint(true);
    const r = await sbApi('/rest/v1/rpc/mod_react', { method: 'POST', body: { p_id: id, p_emoji: e } });
    if (!r.ok) { const j = l.findIndex(x => x.user_id === me() && x.emoji === e); if (had) { if (j < 0) l.push({ user_id: me(), emoji: e }); } else if (j >= 0) l.splice(j, 1); paint(true); toast(rpcMsg(r)); }
  }
  async function act(a, id) {
    const m = findMsg(id); closeOv(); if (!m) return closeSheet();
    if (a === 'reply') { MC.reply[m.channel] = id; const f = Q('#mc-foot'); if (f) { f.innerHTML = footHTML(); const ta = Q('#mc-in'); if (ta) ta.focus(); } }
    else if (a === 'pin') { const r = await sbApi('/rest/v1/rpc/mod_pin', { method: 'POST', body: { p_id: id, p_pin: !m.pinned } }); closeSheet(); if (!r.ok) return toast(rpcMsg(r)); m.pinned = !m.pinned; paint(true); }
    else if (a === 'copy') { closeSheet(); try { navigator.clipboard.writeText(m.body).then(() => toast(t('Copiado')), () => toast(t('No se pudo copiar.'))); } catch (e) { toast(t('No se pudo copiar.')); } }
    else if (a === 'edit') { sheet(`<h2>${t('Editar mensaje')}</h2><textarea id="mc-ed" class="textarea" maxlength="2000" rows="5">${E(m.body)}</textarea><p class="error-line" id="mc-err" role="alert"></p><button type="button" class="button" style="width:100%" data-mc="edit2" data-id="${E(id)}">${t('Guardar')}</button>`); }
    else if (a === 'del') { closeSheet(); dialog('¿Eliminar este mensaje?', 'Se borrará para todo el equipo y no se puede deshacer.', 'Eliminar', 'Cancelar', async () => { const r = await sbApi('/rest/v1/rpc/mod_delete', { method: 'POST', body: { p_id: id } }); if (!r.ok) return toast(rpcMsg(r)); if (m.img) dropImg(m.img); const l = MC.msgs[m.channel]; l.splice(l.indexOf(m), 1); paint(true); }); }
  }
  /** Opciones del chat: fondo propio (solo en este dispositivo) y, para la Owner, permisos */
  function opts() {
    sheet(`<h2>${t('Opciones del chat')}</h2>${opt('wall', 'img', t('Cambiar el fondo'))}${bgGet() ? opt('wallrm', 'trash', t('Quitar el fondo'), '', true) : ''}${isOwner() ? opt('perm', 'gear', t('Permisos del chat')) : ''}`);
  }
  /** Lista de miembros del equipo (Owner, administradores y moderadores) */
  async function members() {
    sheet(`<h2>${MC.team === 'en' ? t('Equipo en inglés') : t('Equipo de moderación')}</h2><div id="mc-mem"><p class="helper">${t('Cargando…')}</p></div>`);
    await loadMembers(true); const box = Q('#mc-mem'); if (!box) return;
    if (!MC.mem) { box.innerHTML = `<p class="helper">${t('No se pudo cargar.')}</p>`; return; }
    const rows = memT(); try { if (typeof sbKnow === 'function') await sbKnow(rows.map(x => x.id)); } catch (e) { /* */ }
    const draw = () => { const sec = (role, lab) => { const l = memT().filter(x => x.role === role); if (!l.length) return '';
      return `<h3 class="mc-mt">${E(lab)} · ${l.length}</h3>` + l.map(x => { const key = x.id === me() && S.user ? S.user : remoteKey(x.id), known = typeof getUsers === 'function' && !!getUsers()[key], tgt = MC.team === 'en' ? 'es' : 'en';
        return `<div class="mc-mrx"><a class="mc-mr" href="#/user/${encodeURIComponent(key)}" data-dir="next">${typeof framedAvatar === 'function' && known ? framedAvatar(key, 's38') : `<span class="mc-av ${avCls(x.role)}" aria-hidden="true">${E((x.name || '?').slice(0, 1).toUpperCase())}</span>`}<span class="mc-mi"><b${typeof nfAttr === 'function' && known ? nfAttr(key) : ''}>${E(x.name || x.username || '?')}</b><small>@${E(x.username || '')}</small></span></a>${isOwner() && MC.teams && x.role !== 'OWNER' ? `<button type="button" class="mc-tsw" data-tm="${x.id}" data-t="${tgt}">${t('Pasar a {t}', { t: tgt.toUpperCase() })}</button>` : ''}</div>`; }).join(''); };
      box.innerHTML = (sec('OWNER', t('Owner')) + sec('ADMIN', t('Administradores')) + sec('MODERATOR', t('Moderadores'))) || `<p class="helper">${t('Todavía no hay miembros.')}</p>`; };
    draw();
    box.addEventListener('click', async ev => {
      const bt = ev.target.closest('[data-tm]');
      if (bt) { bt.disabled = true; const r = await sbApi('/rest/v1/rpc/mod_set_team', { method: 'POST', body: { p_user: bt.dataset.tm, p_team: bt.dataset.t } }); if (!r.ok) { bt.disabled = false; return toast(rpcMsg(r)); }
        MC.teamBy[bt.dataset.tm] = bt.dataset.t; draw(); toast(t('Equipo cambiado')); return; }
      if (ev.target.closest('a')) closeSheet(); });
  }
  function wallPick() {
    sheet(`<h2>${t('Fondo del chat')}</h2><p class="helper">${t('Solo tú verás este fondo, en este dispositivo.')}</p><label class="button" style="display:block;text-align:center;cursor:pointer">${t('Elegir imagen')}<input type="file" accept="image/*" hidden data-mcw></label>`);
  }
  function wallEdit(src) {
    const b = bgGet(), fx = b ? !!b.fx : true, dim = b ? +b.dim || 0 : 15;
    const ov = `<div class="cv-dim" style="--d:${dim / 100}"></div><div class="dm-bge-ov" ${typeof csAttrs === 'function' ? csAttrs({ bg: '' }) : ''}><div class="cr-msgs"><div class="cr-day">${t('Hoy')}</div><div class="cr-b them tail">${t('¿Sigues despierta?')}</div><div class="cr-b me tail">${t('Sí, ¿qué pasó?')}</div></div></div>`;
    coverEditor(src, d => { try { LS.set(uk('mcbg'), { d, fx: wallEdit.ex.fx, dim: wallEdit.ex.dim }); } catch (e) { return toast(t('No se pudo guardar el fondo.')); } toast(t('Fondo guardado')); repaintAll(); }, 0, 0, {
      w: 540, h: 960, q: .78, blur: true, title: t('Fondo del chat'), ratio: t('Así se verá con los mensajes.'), info: t('Solo tú verás este fondo, en este dispositivo.'), overlay: ov,
      extra: `<label class="dm-bge-r"><input type="checkbox" data-fx ${fx ? 'checked' : ''}><span>${t('Efecto borroso arriba')}</span></label><label class="cv-zoom"><span>${t('Oscurecer')}</span><input type="range" min="0" max="60" step="1" value="${dim}" data-dim aria-label="${E(t('Oscurecer'))}"></label>`,
      collect: m => (wallEdit.ex = { fx: m.querySelector('[data-fx]').checked, dim: +m.querySelector('[data-dim]').value }),
      setup: m => { const bl = m.querySelector('.cv-bl'), dm = m.querySelector('.cv-dim'); if (bl) bl.hidden = !fx;
        m.querySelector('[data-fx]').onchange = e => { if (bl) bl.hidden = !e.target.checked; }; m.querySelector('[data-dim]').oninput = e => dm && dm.style.setProperty('--d', e.target.value / 100); } });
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
  async function post(ch, body, kind, ref, card, img, reply, mentions, all) {
    const b = { p_channel: ch, p_body: body || '', p_kind: kind || 'text', p_ref: ref || '', p_card: card || null, p_img: img || null, ...(reply ? { p_reply: reply } : {}), ...(mentions && mentions.length ? { p_mentions: mentions } : {}), ...(all ? { p_all: true } : {}) };
    let r = await sbApi('/rest/v1/rpc/mod_post', { method: 'POST', body: b });
    if (!r.ok && all && r.status === 404) { delete b.p_all; r = await sbApi('/rest/v1/rpc/mod_post', { method: 'POST', body: b }); }   // aún sin la SQL 175
    if (!r.ok) { toast(rpcMsg(r)); return false; } return true;
  }
  async function send() {
    const ta = Q('#mc-in'); if (!ta || MC.busy) return; const tx = ta.value.trim(); if (!tx) return;
    const ch = MC.ch, rp = MC.reply[ch]; MC.busy = true; const ok = await post(ch, tx, 'text', '', null, null, rp, mnIds(tx), hasAll(tx)); MC.busy = false; if (!ok) return; const mp = Q('#mc-mp'); if (mp) mp.remove();
    ta.value = ''; MC.draft[ch] = ''; ta.style.height = ''; if (rp) { MC.reply[ch] = ''; const f = Q('#mc-foot'); if (f) f.innerHTML = footHTML(); } await poll(MC.ch); paint(true); const b = Q('#mc-msgs'); if (b) b.scrollTop = b.scrollHeight;
  }
  function pickImg(file) {
    if (!file) return; toast(t('Enviando imagen…'));
    fitPhoto(file, 1400, 1400, async d => {
      const path = await uploadImg(d); if (!path) return toast(t('No se pudo subir la imagen. Revisa tu conexión e inténtalo de nuevo.'));
      if (!(await post(MC.ch, '', 'image', '', null, path, MC.reply[MC.ch]))) { dropImg(path); return; } if (MC.reply[MC.ch]) { MC.reply[MC.ch] = ''; const f = Q('#mc-foot'); if (f) f.innerHTML = footHTML(); }
      await poll(MC.ch); paint(true); const b = Q('#mc-msgs'); if (b) b.scrollTop = b.scrollHeight;
    }, .82);
  }
  /** Desde Moderación: manda un libro o un reporte al chat (tarjeta con botón para abrirlo) */
  function share(kind, ref, card) {
    if (!staffOn()) return; const opts = CHANS.filter(([id]) => canWrite(id)).map(([id]) => id);
    sheet(`<h2>${kind === 'book' ? t('Enviar libro al chat') : t('Enviar reporte al chat')}</h2><div class="mc-cardprev"><span class="mc-card-ic">${svg(kind === 'book' ? 'book' : 'flag', 20)}</span><span class="mc-card-tx"><b>${E(card.title)}</b>${card.sub ? `<small>${E(card.sub)}</small>` : ''}</span></div>
      <label class="mc-lb" for="mc-sc">${t('Canal')}</label><select id="mc-sc" class="field">${opts.map(id => `<option value="${id}" ${BASE(id) === 'chat' ? 'selected' : ''}>${E(NAME(id))}</option>`).join('')}</select>
      <label class="mc-lb" for="mc-sn">${t('Mensaje (opcional)')}</label><textarea id="mc-sn" class="textarea" rows="3" maxlength="500" placeholder="${E(t('Ej: ¿qué opinan? Yo lo aprobaría.'))}"></textarea>
      <button type="button" class="button" style="width:100%;margin-top:12px" data-mc="share2" data-kind="${E(kind)}" data-ref="${E(ref)}" data-card="${E(JSON.stringify(card))}">${t('Enviar')}</button>`);
  }

  /* ---------- eventos del equipo ---------- */
  const canEv = () => isOwner() || isAdm();
  async function loadEvents() {
    if (!staffOn()) return false;
    const r = await sbApi('/rest/v1/mod_events?select=id,title,body,img,starts_at,created_by,created_at,mod_event_rsvps(user_id,answer)&order=starts_at.asc&limit=100' + (MC.teams ? '&team=eq.' + MC.team : ''));
    if (!r.ok || !Array.isArray(r.data)) return false;
    const sig = JSON.stringify(r.data), ch = sig !== MC.evSig; MC.evSig = sig; MC.ev = r.data; return ch;
  }
  const evWhen = iso => { try { return new Date(iso).toLocaleString([], { weekday: 'long', day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' }); } catch (e) { return ''; } };
  const evMem = uid => (MC.mem || []).find(x => x.id === uid) || {};
  const evAns = (e, uid) => ((e.mod_event_rsvps || []).find(x => x.user_id === uid) || {}).answer || '';
  function evCard(e) {
    const past = new Date(e.starts_at).getTime() < Date.now(), rs = e.mod_event_rsvps || [], my = evAns(e, me()), yes = rs.filter(x => x.answer === 'yes');
    const stack = yes.slice(0, 5).map(x => avOf(x.user_id, evMem(x.user_id)).av).join('');
    const btn = (a, lab) => `<button type="button" class="mc-rs${my === a ? ' on' : ''} ${a}" data-mc="evans" data-id="${E(e.id)}" data-a="${a}" aria-pressed="${my === a}">${E(lab)}</button>`;
    return `<article class="mc-ev${past ? ' past' : ''}" data-ev="${E(e.id)}">
      ${e.img ? `<img class="mc-evi" data-mcimg="${E(e.img)}" data-mc="zoom" alt="">` : ''}
      <div class="mc-evb"><div class="mc-evh"><time class="mc-evd" datetime="${E(e.starts_at)}">${svg('eventos', 16)}<span>${E(evWhen(e.starts_at))}</span></time>${past ? `<span class="mc-evp">${t('Finalizado')}</span>` : ''}</div>
        <h3 class="mc-evt">${E(e.title)}</h3>${e.body ? `<p class="mc-evx">${E(e.body).replace(/\n/g, '<br>')}</p>` : ''}
        ${past ? '' : `<div class="mc-rsb" role="group" aria-label="${E(t('Tu respuesta'))}">${btn('yes', t('Asistiré'))}${btn('maybe', t('Tal vez'))}${btn('no', t('No asistiré'))}</div>`}
        <button type="button" class="mc-evl" data-mc="evlist" data-id="${E(e.id)}"><span class="mc-stack">${stack}</span><span class="mc-evn">${t('{n} asistirán', { n: yes.length })}</span><span class="mc-evv">${t('Ver lista')}</span></button>
        ${isOwner() || e.created_by === me() ? `<button type="button" class="mc-evdel" data-mc="evdel" data-id="${E(e.id)}">${svg('trash', 15)}<span>${t('Eliminar evento')}</span></button>` : ''}</div></article>`;
  }
  function paintEvents(force) {
    const box = Q('#mc-msgs'); if (!box) return; const l = MC.ev;
    if (!l) { box.innerHTML = `<p class="mc-empty">${t('Cargando…')}</p>`; box.dataset.sig = ''; return; }
    const sig = 'ev|' + (MC.mem ? 'm' : '') + '|' + MC.evSig; if (!force && box.dataset.sig === sig && box.dataset.ch === 'eventos') return;
    const now = Date.now(), up = l.filter(e => new Date(e.starts_at).getTime() >= now), ps = l.filter(e => new Date(e.starts_at).getTime() < now).reverse(), keep = box.scrollTop;
    box.innerHTML = (l.length ? up.concat(ps).map(evCard).join('') : `<p class="mc-empty">${t('Todavía no hay eventos.')}</p>`); box.dataset.sig = sig; box.dataset.ch = 'eventos'; box.scrollTop = keep;
    fillImgs(); const pb = Q('#mc-pin'); if (pb) pb.innerHTML = ''; paintMnb();
  }
  async function evAnswer(id, a) {
    const e = (MC.ev || []).find(x => x.id === id); if (!e || new Date(e.starts_at) < Date.now()) return; const l = e.mod_event_rsvps = e.mod_event_rsvps || [], i = l.findIndex(x => x.user_id === me()), prev = i >= 0 ? l[i].answer : '';
    if (prev === a) return; if (i >= 0) l[i].answer = a; else l.push({ user_id: me(), answer: a }); MC.evSig = JSON.stringify(MC.ev); paintEvents(true);
    const r = await sbApi('/rest/v1/rpc/mod_event_answer', { method: 'POST', body: { p_event: id, p_answer: a } });
    if (!r.ok) { const j = l.findIndex(x => x.user_id === me()); if (prev) { if (j >= 0) l[j].answer = prev; } else if (j >= 0) l.splice(j, 1); MC.evSig = JSON.stringify(MC.ev); paintEvents(true); toast(rpcMsg(r)); }
  }
  async function evList(id) {
    const e = (MC.ev || []).find(x => x.id === id); if (!e) return; if (!MC.mem) await loadMembers();
    const mem = memT(), sec = (lab, l) => !l.length ? '' : `<h3 class="mc-mt">${E(lab)} · ${l.length}</h3>` + l.map(x => { const a = avOf(x.id, x);
      return `<a class="mc-mr" href="#/user/${encodeURIComponent(a.key)}" data-dir="next">${a.av}<span class="mc-mi"><b>${E(nmOf(x))}</b><small>@${E(x.username || '')}</small></span></a>`; }).join('');
    const by = a => mem.filter(x => evAns(e, x.id) === a);
    const html = sec(t('Asistirán'), by('yes')) + sec(t('Tal vez'), by('maybe')) + sec(t('No asistirán'), by('no')) + sec(t('Sin responder'), mem.filter(x => !evAns(e, x.id)));
    const m = sheet(`<h2>${E(e.title)}</h2>${html || `<p class="helper">${t('Todavía no hay miembros.')}</p>`}`); m.addEventListener('click', ev => { if (ev.target.closest('a')) closeSheet(); });
  }
  function evNew() {
    MC.evImg = '';
    sheet(`<h2>${t('Crear evento')}</h2>
      <label class="mc-lb" for="mc-et">${t('Título')}</label><input id="mc-et" class="field" maxlength="120" autocomplete="off">
      <label class="mc-lb" for="mc-eb">${t('Descripción')}</label><textarea id="mc-eb" class="textarea" rows="4" maxlength="1500"></textarea>
      <label class="mc-lb">${t('Imagen')}</label><label class="mc-evimg" for="mc-evf"><span id="mc-evpv">${svg('img', 22)}</span><span>${t('Elegir imagen')}</span></label><input type="file" id="mc-evf" accept="image/*" hidden data-mcev>
      <label class="mc-lb" for="mc-ed2">${t('Fecha y hora')}</label><input type="datetime-local" id="mc-ed2" class="field">
      <p class="error-line" id="mc-err" role="alert"></p><button type="button" class="button" style="width:100%" data-mc="evpub">${t('Publicar evento')}</button>`);
  }
  async function evPub(btn) {
    const ti = (Q('#mc-et').value || '').trim(), bo = (Q('#mc-eb').value || '').trim(), dt = Q('#mc-ed2').value, er = Q('#mc-err'), d = new Date(dt);
    if (!ti) { er.textContent = t('Escribe un título.'); return; } if (!dt || isNaN(d)) { er.textContent = t('Elige la fecha y la hora.'); return; }
    btn.disabled = true; let path = '';
    if (MC.evImg) { path = await uploadImg(MC.evImg); if (!path) { btn.disabled = false; er.textContent = t('No se pudo subir la imagen. Revisa tu conexión e inténtalo de nuevo.'); return; } }
    const r = await sbApi('/rest/v1/rpc/mod_event_create', { method: 'POST', body: { p_title: ti, p_body: bo, p_img: path || null, p_starts: d.toISOString(), ...(MC.teams ? { p_team: MC.team } : {}) } });
    btn.disabled = false; if (!r.ok) { if (path) dropImg(path); er.textContent = rpcMsg(r); return; }
    MC.evImg = ''; closeSheet(); toast(t('Evento publicado')); await loadEvents(); paintEvents(true);
  }
  function evDel(id) {
    dialog('¿Eliminar este evento?', 'Se borrará para todo el equipo y no se puede deshacer.', 'Eliminar', 'Cancelar', async () => {
      const r = await sbApi('/rest/v1/rpc/mod_event_delete', { method: 'POST', body: { p_id: id } }); if (!r.ok) return toast(rpcMsg(r));
      if (typeof r.data === 'string' && r.data) dropImg(r.data); MC.ev = (MC.ev || []).filter(x => x.id !== id); MC.evSig = JSON.stringify(MC.ev); paintEvents(true); toast(t('Evento eliminado'));
    });
  }

  /* ---------- clics ---------- */
  document.addEventListener('click', async ev => {
    const el = ev.target.closest && ev.target.closest('[data-mc]'); if (!el) return; const a = el.dataset.mc, id = el.dataset.id;
    if (a === 'isl') island(!MC.isl);
    else if (a === 'mngo') mnGo();
    else if (a === 'retry') { MC.full = Date.now(); const ch = MC.ch; await load(ch); if (MC.ch === ch) paint(true); }
    else if (a === 'mn-pick') mnPick(el.dataset.u);
    else if (a === 'mn-l') { const b = Q('#mc-mp-b'), g = b && b.querySelector('.mc-gl.on[data-l="' + el.dataset.l + '"]'); if (b && g) b.scrollTop = g.offsetTop - b.offsetTop; }
    else if (a === 'evnew') evNew();
    else if (a === 'evpub') evPub(el);
    else if (a === 'evans') evAnswer(id, el.dataset.a);
    else if (a === 'evlist') evList(id);
    else if (a === 'evdel') evDel(id);
    else if (a === 'send') send();
    else if (a === 'pick') { const f = Q('#mc-file'); if (f) f.click(); }
    else if (a === 'rx') react(id, el.dataset.e);
    else if (a === 'opts') opts();
    else if (a === 'members') members();
    else if (a === 'wall') wallPick();
    else if (a === 'wallrm') { try { LS.set(uk('mcbg'), null); } catch (e) { /* */ } closeSheet(); toast(t('Fondo quitado')); repaintAll(); }
    else if (a === 'rpx') { MC.reply[MC.ch] = ''; const f = Q('#mc-foot'); if (f) f.innerHTML = footHTML(); }
    else if (a === 'qjump') { const n = Q('#mc-m-' + id); if (n) { n.scrollIntoView({ block: 'center' }); n.classList.add('flash'); setTimeout(() => n.classList.remove('flash'), 1600); } else toast(t('Ese mensaje es más antiguo. Carga los anteriores para verlo.')); }
    else if (['reply', 'pin', 'copy', 'edit', 'del'].includes(a)) act(a, id);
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
  document.addEventListener('change', ev => { const w = ev.target && ev.target.matches && ev.target.matches('[data-mcw]') ? ev.target : null; if (w) { const f = w.files[0]; w.value = ''; if (!f || !f.type.startsWith('image/')) return; const fr = new FileReader(); fr.onload = () => { closeSheet(); wallEdit(fr.result); }; fr.readAsDataURL(f); return; }
    if (ev.target && ev.target.matches && ev.target.matches('[data-mcev]')) { const f = ev.target.files[0]; ev.target.value = ''; if (!f || !f.type.startsWith('image/')) return; fitPhoto(f, 1400, 1400, d => { MC.evImg = d; const pv = Q('#mc-evpv'); if (pv) pv.innerHTML = `<img src="${E(d)}" alt="">`; }, .82); return; }
    if (ev.target && ev.target.id === 'mc-file') { const f = ev.target.files[0]; ev.target.value = ''; pickImg(f); } });
  document.addEventListener('input', ev => { const e = ev.target; if (e && e.id === 'mc-in') { MC.draft[MC.ch] = e.value; e.style.height = 'auto'; e.style.height = Math.min(e.scrollHeight, 140) + 'px'; mnCheck(); } });
  document.addEventListener('selectionchange', () => { const a = document.activeElement; if (a && a.id === 'mc-in') mnCheck(); });


  /* ---------- isla de canales ---------- */
  function island(on) {
    const m = Q('#mc'); if (!m) return; MC.isl = !!on; m.classList.toggle('isl-open', MC.isl);
    const i = Q('#mc-isl'), b = Q('#mc-isb'), sc = Q('.mc-scrim'); if (i) { i.setAttribute('aria-hidden', String(!MC.isl)); i.querySelectorAll('a').forEach(a => a.tabIndex = MC.isl ? 0 : -1); }
    if (b) b.setAttribute('aria-expanded', String(MC.isl)); if (sc) sc.hidden = !MC.isl;
  }
  /* ---------- mantener presionado ---------- */
  const pressEl = n => { const b = onChat() ? n.closest('.mc-bs') : n.closest('#dm-msgs') ? n.closest('.cr-b[data-mid]') : null; return b && (b.dataset.mcb || b.dataset.mid) ? b : null; };
  const open = (id, el) => { if (el.dataset.mcb) overlay(id, el); else if (typeof dmPress === 'function') dmPress(el); };
  let PR = null, SUP = 0;
  const prClear = () => { if (PR) { clearTimeout(PR.t1); clearTimeout(PR.t2); if (PR.el) PR.el.classList.remove('press'); PR = null; } };
  document.addEventListener('pointerdown', ev => {
    if ((ev.pointerType === 'mouse' && ev.button !== 0) || !ev.target.closest || ev.target.closest('#mc-ov')) return; const b = pressEl(ev.target); if (!b) return; prClear();
    PR = { x: ev.clientX, y: ev.clientY, el: b, id: b.dataset.mcb || b.dataset.mid, t1: setTimeout(() => { if (PR && PR.el) PR.el.classList.add('press'); }, 140), t2: setTimeout(() => { if (!PR) return; const x = PR; prClear(); SUP = Date.now(); open(x.id, x.el); }, 460) };
  });
  document.addEventListener('pointermove', ev => { if (PR && Math.hypot(ev.clientX - PR.x, ev.clientY - PR.y) > 10) prClear(); });
  ['pointerup', 'pointercancel', 'scroll'].forEach(n => document.addEventListener(n, prClear, true));
  document.addEventListener('click', ev => { if (Date.now() - SUP < 700) { ev.preventDefault(); ev.stopPropagation(); SUP = 0; } }, true);
  document.addEventListener('contextmenu', ev => { const b = ev.target.closest && pressEl(ev.target); if (b) { ev.preventDefault(); prClear(); SUP = Date.now(); open(b.dataset.mcb || b.dataset.mid, b); } });
  document.addEventListener('keydown', ev => { if (ev.key === 'Escape') { closeOv(); closeSheet(); if (MC.isl) island(false); } });

  /* ---------- sondeo: pocas veces y solo lo necesario ---------- */
  setInterval(async () => {
    if (document.visibilityState === 'hidden' || !staffOn()) return;
    if (onChat()) {
      const ch = MC.ch;
      if (isEv(ch)) { if (Date.now() - MC.full > 15000) { MC.full = Date.now(); const c = await loadEvents(); loadUnread().then(unrPaint); if (c && MC.ch === ch && !Q('#mc-sh')) paintEvents(false); } return; }
      if (!MC.msgs[ch]) { if (Date.now() - MC.full > 12000) { MC.full = Date.now(); await load(ch); if (MC.ch === ch) paint(true); } return; }
      const n0 = MC.msgs[ch].length, full = Date.now() - MC.full > 15000;
      if (full) { MC.full = Date.now(); await load(ch); loadUnread().then(unrPaint); } else await poll(ch);
      if (MC.ch === ch) { const grew = MC.msgs[ch].length > n0; paint(false); if (grew) markRead(ch); }
    } else if (++MC.uTick % 5 === 0) { const c = await loadUnread(); if (c && /^#\/messages\/?$/.test(location.hash)) { KEEP = true; render(); } }
  }, 4000);
  window.addEventListener('hashchange', () => { if (/^#\/messages\/?$/.test(location.hash) && staffOn()) loadUnread().then(c => { if (c && /^#\/messages\/?$/.test(location.hash)) { KEEP = true; render(); } }); });

  window.mcView = view; window.mcAfter = after; window.mcShare = share;
  const rowChips = tm => { const c = teamCnt(tm), n = c.u; return `<span class="mc-chips row">${n ? `<b class="mc-bd" aria-label="${E(t('Sin leer'))}">${n > 99 ? '99+' : n}</b>` : ''}${c.o ? `<b class="mc-at ow" aria-label="${E(t('Menciones de la Owner'))}"><i>@</i>${c.o}</b>` : ''}${c.x ? `<b class="mc-at" aria-label="${E(t('Menciones'))}"><i>@</i>${c.x}</b>` : ''}</span>`; };
  window.mcRow = () => {
    if (!staffOn()) return '';
    const row = (tm, href, nm) => `<a class="dm-item mc-row" href="${href}" data-dir="next"><span class="mc-rowic">${svg('chat', 22)}</span><span class="dm-it"><b>${nm}${MC.teams ? `<span class="mc-tag">${tm.toUpperCase()}</span>` : ''}</b><small>${tm === 'en' ? t('Chat del equipo en inglés') : t('Chat del equipo de moderación')}</small></span><span class="dm-meta">${rowChips(tm)}<span class="mc-pinic" title="${E(t('Fijado'))}">${svg('pin', 16)}</span></span></a>`;
    if (isOwner() && MC.teams) return `<div class="set-list mc-list">${row('es', '#/modchat/avisos', t('Moderadores'))}${row('en', '#/modchat/en-avisos', t('Moderators'))}</div>`;
    const tm = MC.teams ? myTeam() : 'es';
    return `<div class="set-list mc-list">${row(tm, '#/modchat' + (tm === 'en' ? '/en-avisos' : ''), tm === 'en' ? t('Moderators') : t('Moderadores'))}</div>`;
  };
})();
