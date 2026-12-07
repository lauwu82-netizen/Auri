/* AURI DESK (partes 1 y 2) · herramienta privada de la Owner para guardar ideas, bugs y tareas.
   Va aparte de app.js para no tocar nada de lo público. La seguridad real está en Supabase (RLS: solo la Owner). */
(function () {
  'use strict';
  const KINDS = [['bug', 'Bug', '#F87171'], ['idea', 'Idea', '#FBBF24'], ['mejora', 'Mejora', '#34D399'], ['funcion', 'Nueva función', '#8B5CF6'], ['diseno', 'Diseño', '#F472B6'], ['mant', 'Mantenimiento', '#60A5FA'], ['otro', 'Otro', '#B8B3D6']];
  const CATS = ['Lectura', 'Perfiles', 'Tienda', 'Chat', 'Novela visual', 'Comunidad', 'Escritura', 'Sistema', 'Pagos', 'Moderación'];
  const PRIOS = [['critica', 'Crítica'], ['alta', 'Alta'], ['media', 'Media'], ['baja', 'Baja']];
  const SECS = { pend: ['pendiente', 'Pendientes', 'Lo que todavía no empiezas.'], proc: ['proceso', 'En proceso', 'Lo que estás haciendo ahora.'], done: ['completada', 'Completados', 'Todo lo que ya terminaste.'], arch: ['archivada', 'Archivados', 'Lo descartado o que ya no necesita seguimiento.'] };
  const kindOf = k => KINDS.find(x => x[0] === k) || KINDS[6];
  const DK = { rows: null, err: '', at: 0, loading: false, q: '', kind: '', att: {}, withAtt: false };
  const E = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const $1 = (s, r) => (r || document).querySelector(s);
  const onDesk = () => /^#\/desk(\/|$)/.test(location.hash);
  const repaint = () => { if (onDesk()) { try { KEEP = true; } catch (e) { /* */ } render(); } };
  const dShort = iso => { try { return new Date(iso).toLocaleDateString('es', { day: 'numeric', month: 'short' }); } catch (e) { return ''; } };
  const dLong = iso => { try { return new Date(iso).toLocaleString('es', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }); } catch (e) { return ''; } };
  const toastD = m => { try { toast(m); } catch (e) { /* */ } };
  const parseTags = s => [...new Set(String(s || '').split(/[,#\n]/).map(x => x.trim()).filter(Boolean))].slice(0, 20);
  const cleanUrl = u => { u = String(u || '').trim(); if (!u) return ''; if (!/^[a-z][a-z0-9+.-]*:/i.test(u)) u = 'https://' + u; return /^https?:\/\//i.test(u) ? u : ''; };

  /* ---------- datos ---------- */
  async function load(force) {
    if (!isOwner() || DK.loading || (!force && DK.rows && Date.now() - DK.at < 20000)) return;
    DK.loading = true;
    const r = await sbApi('/rest/v1/dev_tasks?select=*&order=created_at.desc&limit=2000');
    const ra = r.ok ? await sbApi('/rest/v1/dev_task_attachments?select=task_id&limit=5000') : null;
    if (ra && ra.ok && Array.isArray(ra.data)) { DK.att = {}; ra.data.forEach(a => { DK.att[a.task_id] = (DK.att[a.task_id] || 0) + 1; }); }
    DK.loading = false; DK.at = Date.now();
    if (r.ok && Array.isArray(r.data)) { DK.rows = r.data; DK.err = ''; } else { DK.rows = DK.rows || []; DK.err = r.net ? 'net' : 'sql'; }
    repaint();
  }
  const byId = id => (DK.rows || []).find(x => x.id === id);
  async function create(p) {
    const r = await sbApi('/rest/v1/dev_tasks', { method: 'POST', headers: { Prefer: 'return=representation' }, body: p });
    if (r.ok && Array.isArray(r.data) && r.data[0]) { DK.rows = [r.data[0], ...(DK.rows || [])]; return r.data[0]; }
    toastD(r.net ? 'No hay conexión. Inténtalo de nuevo.' : 'No se pudo guardar. ¿Ya corriste el SQL 118?'); return null;
  }
  async function patch(id, ch, quiet) {
    const row = byId(id); if (!row) return false;
    const old = {}; Object.keys(ch).forEach(k => { old[k] = row[k]; });
    const now = new Date().toISOString(); Object.assign(row, ch, { updated_at: now });
    if ('status' in ch) row.done_at = ch.status === 'completada' ? now : null;
    if (!quiet) repaint();
    const r = await sbApi('/rest/v1/dev_tasks?id=eq.' + encodeURIComponent(id), { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: ch });
    if (r.ok && Array.isArray(r.data) && r.data[0]) { Object.assign(row, r.data[0]); return true; }
    Object.assign(row, old); toastD(r.net ? 'No hay conexión. No se guardó el cambio.' : 'No se pudo guardar el cambio.'); repaint(); return false;
  }
  async function remove(id) {
    const at = await attList(id);
    if (at.length) await sbApi('/storage/v1/object/desk', { method: 'DELETE', body: { prefixes: at.map(a => a.path) } });
    const r = await sbApi('/rest/v1/dev_tasks?id=eq.' + encodeURIComponent(id), { method: 'DELETE' });
    if (r.ok) { DK.rows = (DK.rows || []).filter(x => x.id !== id); delete DK.att[id]; return true; }
    toastD('No se pudo eliminar.'); return false;
  }
  async function history(id) {
    const r = await sbApi('/rest/v1/dev_task_history?task_id=eq.' + encodeURIComponent(id) + '&select=*&order=at.desc&limit=200');
    return r.ok && Array.isArray(r.data) ? r.data : [];
  }
  async function addNote(id, text) {
    const r = await sbApi('/rest/v1/dev_task_history', { method: 'POST', headers: { Prefer: 'return=representation' }, body: { task_id: id, kind: 'note', text } });
    if (r.ok) { const row = byId(id); if (row) row.updated_at = new Date().toISOString(); return true; }
    toastD('No se pudo guardar la nota.'); return false;
  }

  /* ---------- imágenes y archivos (bucket privado "desk") ---------- */
  const isImg = m => /^image\//.test(m || '');
  async function attList(id) {
    const r = await sbApi('/rest/v1/dev_task_attachments?task_id=eq.' + encodeURIComponent(id) + '&select=*&order=created_at.desc');
    return r.ok && Array.isArray(r.data) ? r.data : [];
  }
  async function signAll(list) {                       // enlaces temporales (1 hora) para ver los archivos privados
    const out = {}; if (!list.length) return out;
    const r = await sbApi('/storage/v1/object/sign/desk', { method: 'POST', body: { expiresIn: 3600, paths: list.map(a => a.path) } });
    if (r.ok && Array.isArray(r.data)) r.data.forEach(x => { if (x && x.signedURL) out[x.path] = SB_URL + '/storage/v1' + x.signedURL; });
    return out;
  }
  async function shrink(file) {                        // las capturas de iPhone pesan mucho: se reducen antes de subir
    if (!/^image\/(png|jpeg|webp|heic|heif)$/i.test(file.type) && !/\.(png|jpe?g|webp|heic|heif)$/i.test(file.name)) return file;
    try {
      const bmp = await createImageBitmap(file), k = Math.min(1, 1800 / Math.max(bmp.width, bmp.height));
      const c = document.createElement('canvas'); c.width = Math.round(bmp.width * k); c.height = Math.round(bmp.height * k);
      const x = c.getContext('2d'); x.fillStyle = '#fff'; x.fillRect(0, 0, c.width, c.height); x.drawImage(bmp, 0, 0, c.width, c.height);
      const blob = await new Promise(res => c.toBlob(res, 'image/jpeg', 0.86));
      return blob && blob.size < file.size ? new File([blob], file.name.replace(/\.[^.]+$/, '') + '.jpg', { type: 'image/jpeg' }) : file;
    } catch (e) { return file; }
  }
  async function upload(id, file0) {
    const file = await shrink(file0);
    if (file.size > 10485760) { toastD('«' + file0.name + '» pesa más de 10 MB.'); return false; }
    const tok = await sbToken(); if (!tok) return false;
    const safe = file.name.replace(/[^A-Za-z0-9._-]+/g, '_').slice(-60) || 'archivo', path = id + '/' + (crypto.randomUUID ? crypto.randomUUID() : Date.now() + '' + Math.random().toString(36).slice(2)) + '-' + safe;
    let up; try { up = await fetch(SB_URL + '/storage/v1/object/desk/' + path, { method: 'POST', headers: { apikey: SB_KEY, Authorization: 'Bearer ' + tok, 'Content-Type': file.type || 'application/octet-stream' }, body: file }); } catch (e) { toastD('No hay conexión. No se subió el archivo.'); return false; }
    if (!up.ok) { toastD('No se pudo subir «' + file0.name + '». ¿Ya corriste el SQL 119?'); return false; }
    const r = await sbApi('/rest/v1/dev_task_attachments', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: { task_id: id, path, name: file0.name.slice(0, 120), mime: file.type || '', size: file.size } });
    if (!r.ok) { await sbApi('/storage/v1/object/desk', { method: 'DELETE', body: { prefixes: [path] } }); toastD('No se pudo guardar el archivo.'); return false; }
    DK.att[id] = (DK.att[id] || 0) + 1; return true;
  }
  const sizeTxt = n => n > 1048576 ? (n / 1048576).toFixed(1) + ' MB' : Math.max(1, Math.round(n / 1024)) + ' KB';
  function attHTML(list, urls) {
    if (!list.length) return '<p class="dk-sub small">Aún no hay archivos. Toca el botón de arriba para adjuntar capturas, diseños o documentos.</p>';
    return '<div class="dk-atts">' + list.map(a => {
      const u = urls[a.path] || '';
      const body = isImg(a.mime) && u ? `<button type="button" class="dk-thumb" data-dk="view" data-u="${E(u)}" data-n="${E(a.name)}"><img src="${E(u)}" alt="${E(a.name)}" loading="lazy"></button>`
        : `<a class="dk-file" href="${E(u)}" target="_blank" rel="noopener noreferrer"><b>${E((a.name.split('.').pop() || 'ARCH').slice(0, 4).toUpperCase())}</b><span>${E(a.name)}</span><small>${sizeTxt(a.size)}</small></a>`;
      return `<div class="dk-att">${body}<button type="button" class="dk-attx" data-dk="datt" data-id="${a.task_id}" data-a="${a.id}" data-p="${E(a.path)}" aria-label="Quitar archivo">✕</button></div>`;
    }).join('') + '</div>';
  }
  async function fillAtt(id) {
    const list = await attList(id), urls = await signAll(list), box = $1('#dk-atts');
    if (box && $1('#dk-ft') && $1('#dk-ft').dataset.id === id) box.innerHTML = attHTML(list, urls);
  }
  function viewer(u, n) {
    const m = document.createElement('div'); m.className = 'dk-ov dk-view'; m.style.zIndex = 175;
    m.innerHTML = `<div class="dk-vbox"><div class="dk-vbar"><span>${E(n)}</span><a href="${E(u)}" target="_blank" rel="noopener noreferrer">Abrir aparte</a><button type="button" aria-label="Cerrar">✕</button></div><img src="${E(u)}" alt="${E(n)}"></div>`;
    m.addEventListener('click', ev => { if (ev.target === m || ev.target.closest('button')) m.remove(); });
    document.body.appendChild(m);
  }

  /* ---------- aviso con "Deshacer" ---------- */
  let snackT = 0;
  function snack(msg, undo) {
    const old = $1('#dk-snack'); if (old) old.remove(); clearTimeout(snackT);
    const el = document.createElement('div'); el.id = 'dk-snack'; el.className = 'dk-snack'; el.setAttribute('role', 'status');
    el.innerHTML = `<span>${E(msg)}</span>${undo ? '<button type="button" data-dk="undo">Deshacer</button>' : ''}`;
    document.body.appendChild(el);
    if (undo) $1('[data-dk=undo]', el).onclick = () => { el.remove(); undo(); };
    snackT = setTimeout(() => el.remove(), 6000);
  }

  /* ---------- piezas de pantalla ---------- */
  const kindChip = k => { const [, l, c] = kindOf(k); return `<span class="dk-kind" style="--k:${c}">${E(l)}</span>`; };
  function card(x) {
    const st = x.status, open = st === 'pendiente' || st === 'proceso';
    const check = open ? `<button type="button" class="dk-check" data-dk="done" data-id="${x.id}" aria-label="Marcar como terminada" title="Marcar como terminada"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="m5 12.5 4.5 4.5L19 7.5"/></svg></button>` : `<span class="dk-check on" aria-hidden="true"><svg viewBox="0 0 24 24"><path d="m5 12.5 4.5 4.5L19 7.5"/></svg></span>`;
    const act = st === 'pendiente' ? `<button type="button" class="dk-mini" data-dk="start" data-id="${x.id}">Empezar</button>` : st === 'completada' ? `<button type="button" class="dk-mini" data-dk="reopen" data-id="${x.id}">Reabrir</button>` : st === 'archivada' ? `<button type="button" class="dk-mini" data-dk="restore" data-id="${x.id}">Restaurar</button>` : '';
    const pr = x.prio === 'critica' ? '<span class="dk-pr crit">Crítica</span>' : x.prio === 'alta' ? '<span class="dk-pr">Alta</span>' : '';
    const tags = (x.tags || []).slice(0, 4).map(g => `<span class="dk-tag">#${E(g)}</span>`).join('');
    const date = st === 'completada' && x.done_at ? 'Terminada ' + dShort(x.done_at) : dShort(x.created_at);
    return `<div class="dk-card${st === 'completada' ? ' is-done' : ''}" data-dk="open" data-id="${x.id}" tabindex="0" role="button">${check}
      <div class="dk-main"><div class="dk-meta">${kindChip(x.kind)}${pr}${x.cat ? `<span class="dk-cat">${E(x.cat)}</span>` : ''}</div>
      <h3>${E(x.title || 'Sin título')}</h3>${x.body ? `<p>${E(x.body).slice(0, 140)}</p>` : ''}
      <div class="dk-foot">${tags}<span class="dk-date">${E(date)}</span>${(x.links || []).length ? '<span class="dk-date">· enlaces</span>' : ''}${DK.att[x.id] ? `<span class="dk-date">· ${DK.att[x.id]} ${DK.att[x.id] === 1 ? 'adjunto' : 'adjuntos'}</span>` : ''}</div></div>${act}</div>`;
  }
  const tabs = (sec, n) => {
    const t = (href, label, cnt, on) => `<a class="dk-tab${on ? ' on' : ''}" href="${href}" data-dir="next"${on ? ' aria-current="page"' : ''}>${label}${cnt != null ? `<b>${cnt}</b>` : ''}</a>`;
    return `<nav class="dk-tabs" aria-label="Secciones de Auri Desk">${t('#/desk', 'Inicio', null, !sec)}${Object.entries(SECS).map(([k, v]) => t('#/desk/' + k, v[1], n[v[0]] || 0, sec === k)).join('')}</nav>`;
  };
  const counts = () => { const n = {}; (DK.rows || []).forEach(x => { n[x.status] = (n[x.status] || 0) + 1; }); return n; };
  const weekAgo = () => Date.now() - 7 * 864e5;

  function homeView(n) {
    const rows = DK.rows || [];
    if (!rows.length) return `<div class="dk-empty"><b>Todavía no hay nada anotado</b><p>Toca <em>+ Captura rápida</em> y guarda tu primera idea o bug. Después podrás ordenarla con calma.</p></div>`;
    const bugs = rows.filter(x => x.kind === 'bug' && (x.status === 'pendiente' || x.status === 'proceso')).length;
    const wk = rows.filter(x => x.status === 'completada' && x.done_at && new Date(x.done_at).getTime() > weekAgo()).length;
    const big = (k, label, num, sub) => `<a class="dk-stat" href="#/desk/${k}" data-dir="next"><b>${num}</b><span>${label}</span>${sub ? `<small>${sub}</small>` : ''}</a>`;
    const urgent = rows.filter(x => (x.prio === 'critica' || x.prio === 'alta') && (x.status === 'pendiente' || x.status === 'proceso')).slice(0, 3);
    const doing = rows.filter(x => x.status === 'proceso').slice(0, 4);
    const recent = rows.filter(x => x.status === 'pendiente').slice(0, 5);
    const sec = (h, list) => list.length ? `<h2 class="dk-h">${h}</h2><div class="dk-list">${list.map(card).join('')}</div>` : '';
    return `<div class="dk-stats">${big('pend', 'Pendientes', n.pendiente || 0, bugs ? bugs + (bugs === 1 ? ' bug' : ' bugs') : '')}${big('proc', 'En proceso', n.proceso || 0, '')}${big('done', 'Completados', n.completada || 0, wk ? wk + ' esta semana' : '')}${big('arch', 'Archivados', n.archivada || 0, '')}</div>
      ${sec('Para atender primero', urgent)}${sec('En lo que estás', doing)}${sec('Anotado hace poco', recent)}`;
  }
  function listRows(status) {
    const q = DK.q.trim().toLowerCase();
    return (DK.rows || []).filter(x => x.status === status && (!DK.kind || x.kind === DK.kind) && (!DK.withAtt || DK.att[x.id]) && (!q || [x.title, x.body, x.cat, (x.tags || []).join(' ')].join(' ').toLowerCase().includes(q)))
      .sort((a, b) => status === 'completada' ? String(b.done_at).localeCompare(String(a.done_at)) : (['critica', 'alta', 'media', 'baja'].indexOf(a.prio) - ['critica', 'alta', 'media', 'baja'].indexOf(b.prio)) || String(b.created_at).localeCompare(String(a.created_at)));
  }
  function listHTML(sec) {
    const [st, , hint] = SECS[sec], rows = listRows(st), all = (DK.rows || []).filter(x => x.status === st).length;
    if (!rows.length) return all ? `<div class="dk-empty"><b>No hay resultados</b><p>Prueba con otra palabra o quita el filtro.</p></div>`
      : `<div class="dk-empty"><b>${{ pendiente: 'No tienes nada pendiente', proceso: 'No hay nada en proceso', completada: 'Todavía no has terminado nada', archivada: 'No hay nada archivado' }[st]}</b><p>${{ pendiente: 'Usa <em>+ Captura rápida</em> para guardar una idea o un bug.', proceso: 'Toca <em>Empezar</em> en una tarea pendiente y aparecerá aquí.', completada: 'Cuando toques el círculo ✓ de una tarea, se guarda aquí con su fecha.', archivada: 'Lo descartado se guarda aquí; nunca se borra solo.' }[st]}</p></div>`;
    return rows.map(card).join('');
  }
  function listView(sec) {
    const [, title, hint] = SECS[sec];
    return `<h2 class="dk-h">${title}</h2><p class="dk-sub">${hint}</p>
      <input id="dk-q" class="dk-search" type="search" placeholder="Buscar en ${title.toLowerCase()}…" value="${E(DK.q)}" aria-label="Buscar">
      <div class="dk-chips" id="dk-kinds">${chipsKinds()}</div><div class="dk-list" id="dk-list">${listHTML(sec)}</div>`;
  }
  const chipsKinds = () => `<button type="button" class="dk-chip${DK.kind ? '' : ' on'}" data-dk="fk" data-v="">Todos</button>` + KINDS.map(k => `<button type="button" class="dk-chip${DK.kind === k[0] ? ' on' : ''}" data-dk="fk" data-v="${k[0]}">${k[1]}</button>`).join('') + `<button type="button" class="dk-chip${DK.withAtt ? ' on' : ''}" data-dk="fa">Con adjuntos</button>`;

  function view(sec) {
    if (!isOwner()) return `<main class="page">${empty('Solo para la Owner', 'Esta pantalla no está disponible.')}</main>`;
    sec = SECS[sec] ? sec : '';
    const n = counts();
    let body;
    if (DK.rows == null) body = '<p class="dk-sub">Cargando…</p>';
    else if (DK.err) body = `<div class="dk-empty"><b>${DK.err === 'net' ? 'No hay conexión' : 'Falta preparar Auri Desk'}</b><p>${DK.err === 'net' ? 'Revisa tu internet e inténtalo otra vez.' : 'Corre el SQL 118 en Supabase y vuelve a entrar.'}</p><button type="button" class="dk-mini" data-dk="reload">Reintentar</button></div>`;
    else body = sec ? listView(sec) : homeView(n);
    return `<main class="page dk"><a class="dk-back" href="#/profile/edit" data-dir="prev">‹ Volver</a>
      <header class="dk-top"><h1>Auri Desk</h1><p>Tu espacio privado para ideas, bugs y tareas. Solo tú lo ves.</p></header>
      ${tabs(sec, n)}${body}</main>
      <button type="button" class="dk-fab" data-dk="quick"><span aria-hidden="true">+</span> Captura rápida</button>`;
  }

  /* ---------- ventanas (captura rápida y ficha) ---------- */
  function sheet(html, cls) {
    closeSheet();
    const m = document.createElement('div'); m.className = 'dk-ov'; m.id = 'dk-sheet';
    m.innerHTML = `<div class="dk-sheet ${cls || ''}" role="dialog" aria-modal="true">${html}</div>`;
    m.addEventListener('mousedown', ev => { if (ev.target === m) closeSheet(); });
    document.body.appendChild(m); document.body.classList.add('dk-lock'); return m;
  }
  function closeSheet() { const m = $1('#dk-sheet'); if (m) m.remove(); document.body.classList.remove('dk-lock'); }
  const kindBtns = (cur, attr) => KINDS.map(k => `<button type="button" class="dk-chip${cur === k[0] ? ' on' : ''}" data-dk="${attr}" data-v="${k[0]}" style="--k:${k[2]}">${k[1]}</button>`).join('');
  const catOpts = cur => `<option value="">Sin categoría</option>` + CATS.concat(cur && !CATS.includes(cur) ? [cur] : []).map(c => `<option${c === cur ? ' selected' : ''}>${E(c)}</option>`).join('');

  function quick() {
    const st = { kind: 'idea' };
    const m = sheet(`<div class="dk-sh-top"><h2>Captura rápida</h2><button type="button" class="dk-x" data-dk="close" aria-label="Cerrar">✕</button></div>
      <p class="dk-sub">Anótalo en segundos y sigue con lo tuyo. Los detalles los completas después.</p>
      <textarea id="dk-qt" class="dk-ta" rows="4" placeholder="¿Qué se te ocurrió o qué falló?" maxlength="4000"></textarea>
      <div class="dk-lab">¿Qué es?</div><div class="dk-chips wrap" id="dk-qk">${kindBtns('idea', 'qk')}</div>
      <div class="dk-lab">Categoría (opcional)</div><select id="dk-qc" class="dk-in">${catOpts('')}</select>
      <div class="dk-lab">Imagen (opcional)</div><label class="dk-attach" id="dk-qfl">Adjuntar captura o imagen<input id="dk-qf" type="file" multiple accept="image/*" hidden></label>
      <div class="dk-lab">Enlace (opcional)</div><input id="dk-ql" class="dk-in" type="url" inputmode="url" placeholder="Pega un enlace si tienes uno" autocomplete="off">
      <button type="button" class="dk-big" data-dk="qsave">Guardar</button><p class="dk-sub small">Se guarda en Pendientes. Después puedes añadir más archivos desde la ficha de la tarea.</p>`);
    m._st = st; setTimeout(() => { const t = $1('#dk-qt', m); if (t) t.focus(); }, 60);
  }

  async function qsave(m) {
    const raw = ($1('#dk-qt', m).value || '').trim(), link = cleanUrl($1('#dk-ql', m).value);
    if (!raw && !link) { toastD('Escribe algo o pega un enlace.'); return; }
    const first = (raw || link).split('\n')[0].trim(), title = first.length > 90 ? first.slice(0, 87) + '…' : first, body = raw.length > title.length || raw.includes('\n') ? raw : '';
    const btn = $1('[data-dk=qsave]', m); btn.disabled = true;
    const row = await create({ title, body, kind: m._st.kind, cat: $1('#dk-qc', m).value, links: link ? [{ url: link, label: '' }] : [] });
    if (!row) { btn.disabled = false; return; }
    const files = [...($1('#dk-qf', m).files || [])]; let ok = 0;
    if (files.length) { btn.textContent = 'Subiendo imágenes…'; for (const f of files) if (await upload(row.id, f)) ok++; }
    closeSheet(); repaint(); snack(ok ? 'Guardado con ' + ok + (ok === 1 ? ' imagen' : ' imágenes') : (files.length ? 'Guardado, pero no se subieron las imágenes' : 'Guardado en Pendientes'));
  }

  async function ficha(id) {
    const x = byId(id); if (!x) return;
    const m = sheet(fichaHTML(x), 'tall');
    const h = await history(id); if (!$1('#dk-sheet') || $1('#dk-sheet') !== m) return;
    const box = $1('#dk-hist', m); if (box) box.innerHTML = histHTML(h);
    fillAtt(id);
  }
  const statName = { pendiente: 'Pendiente', proceso: 'En proceso', completada: 'Completada', archivada: 'Archivada' };
  function histHTML(h) {
    if (!h.length) return '<p class="dk-sub small">Aún no hay movimientos.</p>';
    return h.map(e => {
      const txt = e.kind === 'note' ? E(e.text) : e.kind === 'created' ? 'Tarea creada' : 'Cambió de ' + (e.text || '').split(' > ').map(s => (statName[s] || s).toLowerCase()).join(' a ');
      return `<div class="dk-h-i${e.kind === 'note' ? ' note' : ''}"><small>${E(dLong(e.at))}</small><div>${txt}</div></div>`;
    }).join('');
  }
  function fichaHTML(x) {
    const st = x.status;
    const main = st === 'completada' ? `<button type="button" class="dk-big alt" data-dk="reopen" data-id="${x.id}">Reabrir esta tarea</button>`
      : st === 'archivada' ? `<button type="button" class="dk-big alt" data-dk="restore" data-id="${x.id}">Restaurar a pendientes</button>`
        : `<button type="button" class="dk-big" data-dk="done" data-id="${x.id}">✓ Marcar como terminada</button>`;
    const seg = Object.entries(statName).map(([k, v]) => `<button type="button" class="dk-seg${st === k ? ' on' : ''}" data-dk="setst" data-id="${x.id}" data-v="${k}">${v}</button>`).join('');
    const links = (x.links || []).map((l, i) => `<div class="dk-link"><a href="${E(l.url)}" target="_blank" rel="noopener noreferrer">${E(l.label || l.url)}</a><button type="button" data-dk="dlink" data-id="${x.id}" data-i="${i}" aria-label="Quitar enlace">✕</button></div>`).join('');
    return `<div class="dk-sh-top"><h2>Tarea</h2><button type="button" class="dk-x" data-dk="close" aria-label="Cerrar">✕</button></div>
      ${main}<div class="dk-segs" role="group" aria-label="Estado">${seg}</div>
      <div class="dk-lab">Título</div><input id="dk-ft" class="dk-in" data-f="title" data-id="${x.id}" value="${E(x.title)}" maxlength="200">
      <div class="dk-lab">Descripción</div><textarea id="dk-fb" class="dk-ta" rows="5" data-f="body" data-id="${x.id}" placeholder="Detalles, cómo pasó, qué quieres lograr…">${E(x.body)}</textarea>
      <div class="dk-lab">Imágenes y archivos</div><label class="dk-attach">Adjuntar imagen o archivo<input id="dk-af" type="file" multiple accept="image/*,.pdf,.doc,.docx,.txt,.zip" hidden></label><div id="dk-atts" class="dk-attbox"><p class="dk-sub small">Cargando…</p></div>
      <div class="dk-lab">Tipo</div><div class="dk-chips wrap">${kindBtns(x.kind, 'fkind')}</div>
      <div class="dk-lab">Prioridad</div><div class="dk-chips wrap">${PRIOS.map(p => `<button type="button" class="dk-chip${x.prio === p[0] ? ' on' : ''}" data-dk="fprio" data-id="${x.id}" data-v="${p[0]}">${p[1]}</button>`).join('')}</div>
      <div class="dk-lab">Categoría</div><select class="dk-in" data-f="cat" data-id="${x.id}">${catOpts(x.cat)}</select>
      <div class="dk-lab">Etiquetas <small>(separadas por coma)</small></div><input class="dk-in" data-f="tags" data-id="${x.id}" value="${E((x.tags || []).join(', '))}" placeholder="ej: iphone, perfil">
      <div class="dk-lab">Enlaces</div>${links}<div class="dk-addrow"><input id="dk-nl" class="dk-in" type="url" inputmode="url" placeholder="Pega un enlace"><button type="button" class="dk-mini" data-dk="alink" data-id="${x.id}">Añadir</button></div>
      <div class="dk-lab">Notas y novedades</div><div class="dk-addrow"><textarea id="dk-nn" class="dk-ta" rows="2" placeholder="Escribe una novedad de esta tarea"></textarea><button type="button" class="dk-mini" data-dk="anote" data-id="${x.id}">Añadir</button></div>
      <div id="dk-hist" class="dk-hist"><p class="dk-sub small">Cargando historial…</p></div>
      <p class="dk-sub small">Creada ${E(dLong(x.created_at))} · Modificada ${E(dLong(x.updated_at))}${x.done_at ? ' · Terminada ' + E(dLong(x.done_at)) : ''}</p>
      <button type="button" class="dk-del" data-dk="del" data-id="${x.id}">Eliminar esta tarea</button>`;
  }
  const refreshFicha = (id) => { const x = byId(id), m = $1('#dk-sheet'); if (!x || !m) return; const sc = $1('.dk-sheet', m), y = sc ? sc.scrollTop : 0; ficha(id); setTimeout(() => { const s2 = $1('#dk-sheet .dk-sheet'); if (s2) s2.scrollTop = y; }, 30); };

  /* ---------- acciones ---------- */
  async function setStatus(id, status, msg) {
    const x = byId(id); if (!x || x.status === status) return;
    const prev = x.status;
    const ok = await patch(id, { status }); if (!ok) return;
    if ($1('#dk-sheet') && $1('#dk-sheet [data-dk=close]') && $1('#dk-ft') && $1('#dk-ft').dataset.id === id) refreshFicha(id);
    snack(msg || ('Movida a ' + statName[status].toLowerCase()), () => { patch(id, { status: prev }).then(() => { if ($1('#dk-ft')) refreshFicha(id); }); });
  }
  const ACT = {
    close: () => closeSheet(),
    quick: () => quick(),
    reload: () => { DK.err = ''; DK.rows = null; repaint(); load(true); },
    open: el => ficha(el.dataset.id),
    done: el => { const id = el.dataset.id; closeSheet(); setStatus(id, 'completada', 'Terminada ✓'); },
    start: el => setStatus(el.dataset.id, 'proceso', 'Empezaste esta tarea'),
    reopen: el => { const id = el.dataset.id; closeSheet(); setStatus(id, 'pendiente', 'Reabierta: vuelve a Pendientes'); },
    restore: el => { const id = el.dataset.id; closeSheet(); setStatus(id, 'pendiente', 'Restaurada en Pendientes'); },
    setst: el => setStatus(el.dataset.id, el.dataset.v),
    fk: el => { DK.kind = el.dataset.v || ''; const b = $1('#dk-kinds'); if (b) b.innerHTML = chipsKinds(); paintList(); },
    fa: () => { DK.withAtt = !DK.withAtt; const b = $1('#dk-kinds'); if (b) b.innerHTML = chipsKinds(); paintList(); },
    view: el => viewer(el.dataset.u, el.dataset.n),
    datt: async el => { const r = await sbApi('/rest/v1/dev_task_attachments?id=eq.' + encodeURIComponent(el.dataset.a), { method: 'DELETE' }); if (!r.ok) { toastD('No se pudo quitar el archivo.'); return; } await sbApi('/storage/v1/object/desk', { method: 'DELETE', body: { prefixes: [el.dataset.p] } }); DK.att[el.dataset.id] = Math.max(0, (DK.att[el.dataset.id] || 1) - 1); fillAtt(el.dataset.id); repaint(); },
    qk: el => { const m = $1('#dk-sheet'); m._st.kind = el.dataset.v; $1('#dk-qk', m).innerHTML = kindBtns(m._st.kind, 'qk'); },
    qsave: () => qsave($1('#dk-sheet')),
    fkind: el => { const id = $1('#dk-ft').dataset.id; patch(id, { kind: el.dataset.v }).then(() => refreshFicha(id)); },
    fprio: el => { patch(el.dataset.id, { prio: el.dataset.v }).then(() => refreshFicha(el.dataset.id)); },
    alink: async el => { const x = byId(el.dataset.id), u = cleanUrl($1('#dk-nl').value); if (!u) { toastD('Pega un enlace válido (empieza con http).'); return; } if (await patch(x.id, { links: [...(x.links || []), { url: u, label: '' }] })) refreshFicha(x.id); },
    dlink: async el => { const x = byId(el.dataset.id); if (await patch(x.id, { links: (x.links || []).filter((_, i) => i !== +el.dataset.i) })) refreshFicha(x.id); },
    anote: async el => { const t = ($1('#dk-nn').value || '').trim(); if (!t) return; if (await addNote(el.dataset.id, t)) { $1('#dk-nn').value = ''; refreshFicha(el.dataset.id); } },
    del: el => { const id = el.dataset.id; confirmBox('¿Eliminar esta tarea?', async () => { if (await remove(id)) { closeSheet(); repaint(); snack('Tarea eliminada'); } }); },
  };
  function paintList() {
    const l = $1('#dk-list'); if (!l) return; const sec = location.hash.split('/')[2];
    if (SECS[sec]) l.innerHTML = listHTML(sec);
  }
  document.addEventListener('click', ev => {
    const el = ev.target.closest && ev.target.closest('[data-dk]'); if (!el || !ACT[el.dataset.dk]) return;
    if (!isOwner()) return; ev.preventDefault(); ev.stopPropagation(); ACT[el.dataset.dk](el);
  });
  document.addEventListener('keydown', ev => {
    if (ev.key === 'Escape' && $1('#dk-sheet')) closeSheet();
    const c = ev.target && ev.target.classList && ev.target.classList.contains('dk-card');
    if (c && (ev.key === 'Enter' || ev.key === ' ')) { ev.preventDefault(); ACT.open(ev.target); }
  });
  document.addEventListener('input', ev => { if (ev.target && ev.target.id === 'dk-q') { DK.q = ev.target.value; paintList(); } });
  document.addEventListener('change', async ev => {
    const el0 = ev.target;
    if (el0 && el0.id === 'dk-qf') { const l = $1('#dk-qfl'); if (l) l.firstChild.nodeValue = el0.files.length ? el0.files.length + (el0.files.length === 1 ? ' imagen elegida' : ' imágenes elegidas') : 'Adjuntar captura o imagen'; return; }
    if (el0 && el0.id === 'dk-af' && isOwner()) {
      const id = $1('#dk-ft') && $1('#dk-ft').dataset.id, files = [...el0.files]; el0.value = ''; if (!id || !files.length) return;
      const box = $1('#dk-atts'); if (box) box.innerHTML = '<p class="dk-sub small">Subiendo…</p>';
      let ok = 0; for (const f of files) if (await upload(id, f)) ok++;
      await fillAtt(id); repaint(); if (ok) toastD(ok === 1 ? 'Archivo adjuntado' : ok + ' archivos adjuntados'); return;
    }
    const el = ev.target; if (!el || !el.dataset || !el.dataset.f || !isOwner()) return;
    const id = el.dataset.id, f = el.dataset.f, x = byId(id); if (!x) return;
    let v = el.value; if (f === 'title') { v = v.trim(); if (!v) { el.value = x.title; return; } } if (f === 'tags') v = parseTags(v);
    if (JSON.stringify(v) === JSON.stringify(x[f])) return;
    if (await patch(id, { [f]: v }, true)) { toastD('Guardado'); repaint(); }
  });

  window.deskView = view; window.deskLoad = load;
})();
