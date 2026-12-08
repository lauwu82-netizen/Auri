/* AURI DESK (partes 1 y 2) · herramienta privada de la Owner para guardar ideas, bugs y tareas.
   Va aparte de app.js para no tocar nada de lo público. La seguridad real está en Supabase (RLS: solo la Owner). */
(function () {
  'use strict';
  const KINDS = [['bug', 'Bug', '#F87171'], ['idea', 'Idea', '#FBBF24'], ['mejora', 'Mejora', '#34D399'], ['funcion', 'Nueva función', '#8B5CF6'], ['diseno', 'Diseño', '#F472B6'], ['mant', 'Mantenimiento', '#60A5FA'], ['otro', 'Otro', '#B8B3D6']];
  const CATS = ['Lectura', 'Perfiles', 'Tienda', 'Chat', 'Novela visual', 'Comunidad', 'Escritura', 'Sistema', 'Pagos', 'Moderación'];
  const PRIOS = [['critica', 'Crítica'], ['alta', 'Alta'], ['media', 'Media'], ['baja', 'Baja']];
  const SECS = { pend: ['pendiente', 'Pendientes', 'Lo que todavía no empiezas.'], proc: ['proceso', 'En proceso', 'Lo que estás haciendo ahora.'], done: ['completada', 'Completados', 'Todo lo que ya terminaste.'], arch: ['archivada', 'Archivados', 'Lo descartado o que ya no necesita seguimiento.'] };
  const kindOf = k => KINDS.find(x => x[0] === k) || KINDS[6];
  const RP = { rows: null, names: {} };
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
    const rr = r.ok ? await sbApi('/rest/v1/bug_reports?status=in.(open,seen,working)&select=*&order=created_at.desc&limit=200') : null;
    if (rr && rr.ok && Array.isArray(rr.data)) { RP.rows = rr.data; try { const ids = await sbKnow(rr.data.map(x => x.by).filter(Boolean)); rr.data.forEach(x => { const k = ids.key(x.by); RP.names[x.by] = k ? uName(k) : ''; }); } catch (e) { /* */ } } else RP.rows = RP.rows || [];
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
    if (r.ok && Array.isArray(r.data) && r.data[0]) { Object.assign(row, r.data[0]); if (ch.status === 'completada' && row.report_id) sbApi('/rest/v1/bug_reports?id=eq.' + encodeURIComponent(row.report_id), { method: 'PATCH', headers: { Prefer: 'return=minimal' }, body: { status: 'resolved' } }); return true; }
    Object.assign(row, old); toastD(r.net ? 'No hay conexión. No se guardó el cambio.' : 'No se pudo guardar el cambio.'); repaint(); return false;
  }
  async function remove(id) {
    const at = await attList(id);
    if (at.length) await sbApi('/storage/v1/object/desk', { method: 'DELETE', body: { prefixes: at.map(a => a.path) } });
    const rid = (byId(id) || {}).report_id;
    const r = await sbApi('/rest/v1/dev_tasks?id=eq.' + encodeURIComponent(id), { method: 'DELETE' });
    if (r.ok && rid) await sbApi('/rest/v1/bug_reports?id=eq.' + encodeURIComponent(rid), { method: 'DELETE', headers: { Prefer: 'return=minimal' } });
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
      <div class="dk-main"><div class="dk-meta">${kindChip(x.kind)}${pr}${x.cat ? `<span class="dk-cat">${E(x.cat)}</span>` : ''}${x.report_id ? '<span class="dk-cat">De una persona usuaria</span>' : ''}</div>
      <h3>${E(x.title || 'Sin título')}</h3>${x.body ? `<p>${E(x.body).slice(0, 140)}</p>` : ''}
      <div class="dk-foot">${tags}<span class="dk-date">${E(date)}</span>${(x.links || []).length ? '<span class="dk-date">· enlaces</span>' : ''}${DK.att[x.id] ? `<span class="dk-date">· ${DK.att[x.id]} ${DK.att[x.id] === 1 ? 'adjunto' : 'adjuntos'}</span>` : ''}</div></div>${act}</div>`;
  }
  const tabs = (sec, n) => {
    const t = (href, label, cnt, on) => `<a class="dk-tab${on ? ' on' : ''}" href="${href}" data-dir="next"${on ? ' aria-current="page"' : ''}>${label}${cnt != null ? `<b>${cnt}</b>` : ''}</a>`;
    return `<nav class="dk-tabs" aria-label="Secciones de Auri Desk">${t('#/desk', 'Inicio', null, !sec)}${Object.entries(SECS).map(([k, v]) => t('#/desk/' + k, v[1], n[v[0]] || 0, sec === k)).join('')}${t('#/desk/rep', 'Reportes', (RP.rows || []).length || null, sec === 'rep')}${t('#/desk/legal', 'Legales', (LG.rows || []).length || null, sec === 'legal')}${t('#/desk/act', 'Actividad', null, sec === 'act')}</nav>`;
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
    const nrep = (RP.rows || []).length, repBanner = nrep ? `<a class="dk-focusbtn rp-ban" href="#/desk/rep" data-dir="next"><b>${nrep}</b><span>${nrep === 1 ? 'reporte nuevo de una persona usuaria' : 'reportes nuevos de personas usuarias'}</span><i aria-hidden="true">›</i></a>` : '';
    return `${repBanner}<div class="dk-stats">${big('pend', 'Pendientes', n.pendiente || 0, bugs ? bugs + (bugs === 1 ? ' bug' : ' bugs') : '')}${big('proc', 'En proceso', n.proceso || 0, '')}${big('done', 'Completados', n.completada || 0, wk ? wk + ' esta semana' : '')}${big('arch', 'Archivados', n.archivada || 0, '')}</div>
      ${sec('Para atender primero', urgent)}${sec('En lo que estás', doing)}${sec('Anotado hace poco', recent)}${homeExtra()}`;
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
      ${sec === 'pend' || sec === 'proc' ? '<button type="button" class="dk-mini" data-dk="copylist" style="margin:0 0 10px">Copiar lista para Claude</button>' : ''}<input id="dk-q" class="dk-search" type="search" placeholder="Buscar en ${title.toLowerCase()}…" value="${E(DK.q)}" aria-label="Buscar">
      <div class="dk-chips" id="dk-kinds">${chipsKinds()}</div><div class="dk-list" id="dk-list">${listHTML(sec)}</div>`;
  }
  const chipsKinds = () => `<button type="button" class="dk-chip${DK.kind ? '' : ' on'}" data-dk="fk" data-v="">Todos</button>` + KINDS.map(k => `<button type="button" class="dk-chip${DK.kind === k[0] ? ' on' : ''}" data-dk="fk" data-v="${k[0]}">${k[1]}</button>`).join('') + `<button type="button" class="dk-chip${DK.withAtt ? ' on' : ''}" data-dk="fa">Con adjuntos</button>`;

  function view(sec) {
    if (!isOwner()) return `<main class="page">${empty('Solo para la Owner', 'Esta pantalla no está disponible.')}</main>`;
    sec = SECS[sec] || sec === 'legal' || sec === 'act' || sec === 'rep' ? sec : '';
    const n = counts();
    let body;
    if (sec === 'legal') body = legalView();
    else if (sec === 'rep') body = DK.rows == null ? '<p class="dk-sub">Cargando…</p>' : DK.err ? '<div class="dk-empty"><b>Falta preparar Auri Desk</b></div>' : repView();
    else if (sec === 'act') body = DK.err ? '<div class="dk-empty"><b>Falta preparar Auri Desk</b></div>' : actView();
    else if (DK.rows == null) body = '<p class="dk-sub">Cargando…</p>';
    else if (DK.err) body = `<div class="dk-empty"><b>${DK.err === 'net' ? 'No hay conexión' : 'Falta preparar Auri Desk'}</b><p>${DK.err === 'net' ? 'Revisa tu internet e inténtalo otra vez.' : 'Corre el SQL 118 en Supabase y vuelve a entrar.'}</p><button type="button" class="dk-mini" data-dk="reload">Reintentar</button></div>`;
    else body = sec ? listView(sec) : homeView(n);
    return `<main class="page dk"><a class="dk-back" href="#/profile/edit" data-dir="prev">‹ Volver</a>
      <header class="dk-top"><h1>Auri Desk</h1><p>Tu espacio privado para ideas, bugs, tareas y textos legales. Solo tú lo ves.</p></header>
      ${sec === 'legal' || sec === 'act' || sec === 'rep' ? '' : `<button type="button" class="dk-focusbtn" data-dk="focus"><b>Tareas</b><span>${openCount() ? openCount() + ' por hacer · los bugs primero' : 'Nada por hacer'}</span><i aria-hidden="true">›</i></button>`}${tabs(sec, n)}${body}</main>
      ${sec === 'legal' || sec === 'rep' ? '' : '<button type="button" class="dk-fab" data-dk="quick"><span aria-hidden="true">+</span> Captura rápida</button>'}`;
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
      ${repBlock(x)}<div class="dk-lab">Imágenes y archivos</div><label class="dk-attach">Adjuntar imagen o archivo<input id="dk-af" type="file" multiple accept="image/*,.pdf,.doc,.docx,.txt,.zip" hidden></label><div id="dk-atts" class="dk-attbox"><p class="dk-sub small">Cargando…</p></div>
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
    if (c && (ev.key === 'Enter' || ev.key === ' ')) { ev.preventDefault(); const a = ACT[ev.target.dataset.dk]; if (a) a(ev.target); }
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


  /* ---------- REPORTES de personas usuarias (bandeja) ---------- */
  const RKIND = { error: ['Algo no funciona', 'bug'], visual: ['Algo se ve mal', 'bug'], sugerencia: ['Sugerencia', 'idea'], otro: ['Otro', 'otro'] };
  const okImg = u => typeof u === 'string' && /^(data:image\/|https:\/\/)/.test(u);
  const imgsHTML = (list, n) => list.filter(okImg).map((u, i) => `<button type="button" class="dk-thumb" data-dk="view" data-u="${E(u)}" data-n="${E((n || 'Captura') + ' ' + (i + 1))}"><img src="${E(u)}" alt="Captura ${i + 1}" loading="lazy"></button>`).join('');
  const repImgs = x => (x.report_imgs || []).filter(okImg).length ? `<div class="fo-img"><div class="dk-atts">${imgsHTML(x.report_imgs)}</div></div>` : '';
  const repBlock = x => x.report_id || (x.report_imgs || []).length ? `<div class="dk-lab">Reporte de una persona usuaria${x.report_by ? ' · ' + E(x.report_by) : ''}</div>${repImgs(x)}${x.report_screen ? `<p class="dk-sub small">Pantalla: ${E(x.report_screen)}</p>` : ''}${x.report_meta ? `<details class="lg-ver"><summary>Datos técnicos</summary><p class="dk-sub small" style="overflow-wrap:anywhere">${E(x.report_meta)}</p></details>` : ''}` : '';
  const rbyId = id => (RP.rows || []).find(x => x.id === id);
  function repCard(r) {
    const k = RKIND[r.kind] || RKIND.otro, n = (r.imgs || []).filter(okImg).length;
    return `<div class="dk-card rp-card" data-dk="ropen" data-id="${E(r.id)}" tabindex="0" role="button"><div class="dk-main"><div class="dk-meta"><span class="dk-kind" style="--k:${kindOf(k[1])[2]}">${E(k[0])}</span><span class="dk-cat">${E(dShort(r.created_at))}</span></div>
      <p class="rp-tx">${E(r.text).slice(0, 220)}</p><div class="dk-foot"><span class="dk-date">${E(RP.names[r.by] || 'Persona usuaria')}</span>${n ? `<span class="dk-date">· ${n} ${n === 1 ? 'captura' : 'capturas'}</span>` : ''}</div>
      <div class="rp-acts"><button type="button" class="dk-mini ok" data-dk="racc" data-id="${E(r.id)}">Aceptar</button><button type="button" class="dk-mini" data-dk="rrej" data-id="${E(r.id)}">Rechazar</button></div></div></div>`;
  }
  function repView() {
    const rows = RP.rows || [];
    return `<h2 class="dk-h">Reportes</h2><p class="dk-sub">Errores e ideas que envían las personas desde la app. Si aceptas uno, pasa a tus tareas; si lo rechazas, queda en Archivados.</p>
      ${rows.length ? `<div class="dk-list">${rows.map(repCard).join('')}</div>` : '<div class="dk-empty"><b>No hay reportes nuevos</b><p>Cuando alguien envíe un error o una idea desde la app, aparecerá aquí.</p></div>'}`;
  }
  function repOpen(id) {
    const r = rbyId(id); if (!r) return; const k = RKIND[r.kind] || RKIND.otro, im = imgsHTML(r.imgs || []);
    sheet(`<div class="dk-sh-top"><h2>Reporte</h2><button type="button" class="dk-x" data-dk="close" aria-label="Cerrar">✕</button></div>
      ${im ? `<div class="fo-img"><div class="dk-atts">${im}</div></div>` : ''}
      <div class="dk-meta"><span class="dk-kind" style="--k:${kindOf(k[1])[2]}">${E(k[0])}</span><span class="dk-cat">${E(dLong(r.created_at))}</span></div>
      <p class="fo-b">${E(r.text)}</p><p class="dk-sub small">De: ${E(RP.names[r.by] || 'persona usuaria')}${r.screen ? ' · Pantalla: ' + E(r.screen) : ''}</p>
      ${r.meta ? `<details class="lg-ver"><summary>Datos técnicos</summary><p class="dk-sub small" style="overflow-wrap:anywhere">${E(r.meta)}</p></details>` : ''}
      <div class="fo-bar"><button type="button" class="dk-big" data-dk="racc" data-id="${E(r.id)}">Aceptar: pasa a mis tareas</button></div>
      <button type="button" class="dk-big alt" data-dk="rrej" data-id="${E(r.id)}">Rechazar: va a Archivados</button>
      <button type="button" class="dk-del" data-dk="rdel" data-id="${E(r.id)}">Eliminar reporte</button>`, 'tall');
  }
  async function repDecide(id, ok) {
    const r = rbyId(id); if (!r) return;
    const first = String(r.text || '').split('\n')[0].trim(), title = first.length > 90 ? first.slice(0, 87) + '…' : first || 'Reporte sin texto', k = RKIND[r.kind] || RKIND.otro;
    const t = await create({ title, body: r.text.length > title.length || r.text.includes('\n') ? r.text : '', kind: k[1], status: ok ? 'pendiente' : 'archivada', report_id: r.id, report_imgs: (r.imgs || []).filter(okImg), report_screen: r.screen || '', report_meta: r.meta || '', report_by: RP.names[r.by] || '' });
    if (!t) return;
    const u = await sbApi('/rest/v1/bug_reports?id=eq.' + encodeURIComponent(id), { method: 'PATCH', headers: { Prefer: 'return=minimal' }, body: { status: ok ? 'accepted' : 'rejected' } });
    if (!u.ok) { await sbApi('/rest/v1/dev_tasks?id=eq.' + encodeURIComponent(t.id), { method: 'DELETE' }); DK.rows = DK.rows.filter(x => x.id !== t.id); toastD('No se pudo guardar. ¿Ya corriste el SQL 121?'); return; }
    RP.rows = RP.rows.filter(x => x.id !== id); closeSheet(); repaint();
    snack(ok ? 'Aceptado: ya está en tus tareas' : 'Rechazado: quedó en Archivados', async () => {
      await sbApi('/rest/v1/dev_tasks?id=eq.' + encodeURIComponent(t.id), { method: 'DELETE' }); DK.rows = DK.rows.filter(x => x.id !== t.id);
      await sbApi('/rest/v1/bug_reports?id=eq.' + encodeURIComponent(id), { method: 'PATCH', headers: { Prefer: 'return=minimal' }, body: { status: 'open' } }); RP.rows = [r, ...RP.rows]; repaint();
    });
  }
  Object.assign(ACT, {
    ropen: el => repOpen(el.dataset.id),
    racc: el => repDecide(el.dataset.id, true),
    rrej: el => repDecide(el.dataset.id, false),
    rdel: el => { const id = el.dataset.id; confirmBox('¿Eliminar este reporte?', async () => { const r = await sbApi('/rest/v1/bug_reports?id=eq.' + encodeURIComponent(id), { method: 'DELETE', headers: { Prefer: 'return=minimal' } }); if (!r.ok) { toastD('No se pudo eliminar.'); return; } RP.rows = RP.rows.filter(x => x.id !== id); closeSheet(); repaint(); snack('Reporte eliminado'); }); },
  });

  /* ---------- MODO TAREAS: una tarea por pantalla, bugs primero ---------- */
  const FO = { ids: [], i: 0, done: 0 };
  const foQueue = () => { const pr = ['critica', 'alta', 'media', 'baja']; return (DK.rows || []).filter(x => x.status === 'pendiente' || x.status === 'proceso').sort((a, b) => ((b.kind === 'bug') - (a.kind === 'bug')) || (pr.indexOf(a.prio) - pr.indexOf(b.prio)) || String(a.created_at).localeCompare(String(b.created_at))).map(x => x.id); };
  const openCount = () => (DK.rows || []).filter(x => x.status === 'pendiente' || x.status === 'proceso').length;
  async function foStart() {
    if (DK.rows == null) await load(true);
    FO.ids = foQueue(); FO.i = 0; FO.done = 0; foShow();
  }
  function foShow() {
    const id = FO.ids[FO.i], x = id && byId(id), tot = FO.ids.length;
    if (!x) {
      sheet(`<div class="dk-sh-top"><h2>Tareas</h2><button type="button" class="dk-x" data-dk="close" aria-label="Cerrar">✕</button></div>
        <div class="dk-empty"><b>${tot ? 'Llegaste al final de la lista' : 'No tienes tareas por hacer'}</b><p>${FO.done ? 'Terminaste ' + FO.done + (FO.done === 1 ? ' tarea' : ' tareas') + ' en esta tanda.' : 'Cuando guardes algo con Captura rápida, aparecerá aquí.'}</p></div>
        <button type="button" class="dk-big" data-dk="close">Volver a Auri Desk</button>`, 'tall focus'); repaint(); return;
    }
    const prev = $1('#dk-sheet .dk-sheet'), y = 0;
    const links = (x.links || []).map(l => `<a class="dk-flink" href="${E(l.url)}" target="_blank" rel="noopener noreferrer">${E(l.label || l.url)}</a>`).join('');
    const tags = (x.tags || []).map(g => `<span class="dk-tag">#${E(g)}</span>`).join('');
    const done = x.status === 'completada';
    const m = sheet(`<div class="dk-sh-top"><h2>Tarea ${FO.i + 1} de ${tot}</h2><button type="button" class="dk-x" data-dk="close" aria-label="Cerrar">✕</button></div>
      ${repImgs(x)}<div id="fo-img" data-id="${x.id}" class="fo-img"></div>
      <div class="dk-meta">${kindChip(x.kind)}${x.prio === 'critica' ? '<span class="dk-pr crit">Crítica</span>' : x.prio === 'alta' ? '<span class="dk-pr">Alta</span>' : ''}${x.cat ? `<span class="dk-cat">${E(x.cat)}</span>` : ''}${x.status === 'proceso' ? '<span class="dk-cat">En proceso</span>' : ''}</div>
      <h3 class="fo-t">${E(x.title || 'Sin título')}</h3>
      ${x.body ? `<p class="fo-b">${E(x.body)}</p>` : ''}
      ${tags ? `<div class="dk-foot">${tags}</div>` : ''}${links ? `<div class="fo-links">${links}</div>` : ''}
      <div class="fo-nav"><button type="button" class="dk-mini" data-dk="foprev"${FO.i ? '' : ' disabled'}>‹ Anterior</button><button type="button" class="dk-mini" data-dk="fofull" data-id="${x.id}">Abrir ficha</button><button type="button" class="dk-mini" data-dk="fonext">Saltar ›</button></div>
      <div class="fo-bar"><button type="button" class="dk-big" data-dk="fodone" data-id="${x.id}"${done ? ' disabled' : ''}>${done ? 'Ya está terminada' : '✓ Terminado'}</button></div>`, 'tall focus');
    attList(x.id).then(async list => { const urls = await signAll(list), box = $1('#fo-img'); if (box && box.dataset.id === x.id) box.innerHTML = list.length ? attHTML(list, urls).replace(/<button type="button" class="dk-attx"[^>]*>.*?<\/button>/g, '') : ''; });
  }
  Object.assign(ACT, {
    focus: () => foStart(),
    foprev: () => { if (FO.i > 0) { FO.i--; foShow(); } },
    fonext: () => { FO.i++; foShow(); },
    fodone: el => { const id = el.dataset.id; FO.done++; FO.i++; setStatus(id, 'completada', 'Terminada ✓').then(() => foShow()); },
    fofull: el => { const id = el.dataset.id; closeSheet(); ficha(id); },
  });

  /* ---------- ACTIVIDAD e INICIO (parte 5) ---------- */
  const AC = { items: null, at: 0, loading: false, err: false };
  async function loadAct(force) {
    if (!isOwner() || AC.loading || (!force && AC.items && Date.now() - AC.at < 20000)) return;
    AC.loading = true;
    const [h, n] = await Promise.all([sbApi('/rest/v1/dev_task_history?select=*&order=at.desc&limit=150'), sbApi('/rest/v1/legal_notes?select=*&order=at.desc&limit=150')]);
    AC.loading = false; AC.at = Date.now();
    if (!h.ok && !n.ok) { AC.err = true; AC.items = AC.items || []; repaint(); return; }
    AC.err = false;
    const items = [];
    (h.ok ? h.data : []).forEach(e => { const x = byId(e.task_id); if (!x) return; const t = '«' + (x.title || 'Sin título').slice(0, 70) + '»';
      items.push({ at: e.at, ic: e.kind === 'note' ? 'nota' : e.kind === 'created' ? 'nuevo' : 'estado', t: e.kind === 'created' ? 'Creaste ' + t : e.kind === 'note' ? 'Nota en ' + t + ': ' + (e.text || '').slice(0, 120) : t + ': ' + (e.text || '').split(' > ').map(z => (statName[z] || z).toLowerCase()).join(' → '), go: 'open', id: e.task_id, src: 'Tareas' }); });
    (n.ok ? n.data : []).forEach(e => { const d = lrow(e.slug); if (!d) return; const t = '«' + d.title.slice(0, 70) + '»';
      items.push({ at: e.at, ic: e.kind === 'observacion' ? 'abogada' : e.kind === 'estado' ? 'estado' : 'nota', t: e.kind === 'observacion' ? 'Observación de la abogada en ' + t + ': ' + e.text.slice(0, 120) : e.kind === 'estado' ? t + ': ' + e.text.split(' > ').map(z => lst(z)[1].toLowerCase()).join(' → ') : 'Nota en ' + t + ': ' + e.text.slice(0, 120), go: 'lopen', id: e.slug, src: 'Legales' }); });
    AC.items = items.sort((a, b) => String(b.at).localeCompare(String(a.at))).slice(0, 200); repaint();
  }
  const dayLabel = iso => { const d = new Date(iso), t = new Date(), k = x => x.getFullYear() * 400 + x.getMonth() * 32 + x.getDate(), y = new Date(t.getTime() - 864e5); return k(d) === k(t) ? 'Hoy' : k(d) === k(y) ? 'Ayer' : d.toLocaleDateString('es', { weekday: 'long', day: 'numeric', month: 'long' }); };
  function actView() {
    if (AC.items == null || DK.rows == null) return '<p class="dk-sub">Cargando…</p>';
    let h = `<h2 class="dk-h">Actividad</h2><p class="dk-sub">Lo último que ha pasado en tus tareas y en Legales, de lo más nuevo a lo más viejo.</p>`;
    if (AC.err) return h + '<div class="dk-empty"><b>No se pudo cargar</b><p>Revisa tu conexión e inténtalo de nuevo.</p><button type="button" class="dk-mini" data-dk="areload">Reintentar</button></div>';
    if (!AC.items.length) return h + '<div class="dk-empty"><b>Todavía no hay actividad</b><p>Aquí aparecerá cada tarea creada, terminada o con notas, y los cambios en Legales.</p></div>';
    let last = '';
    AC.items.forEach(e => { const dl = dayLabel(e.at); if (dl !== last) { h += `<h3 class="ac-day">${E(dl)}</h3>`; last = dl; }
      h += `<button type="button" class="ac-row" data-dk="${e.go === 'open' ? 'aopen' : 'lopen'}" ${e.go === 'open' ? 'data-id' : 'data-slug'}="${E(e.id)}"><span class="ac-ic ${e.ic}" aria-hidden="true"></span><span class="ac-tx">${E(e.t)}<small>${E(e.src)} · ${E(new Date(e.at).toLocaleTimeString('es', { hour: '2-digit', minute: '2-digit' }))}</small></span></button>`; });
    return h;
  }
  function homeExtra() {
    const rows = DK.rows || [], wk = weekAgo(), open = rows.filter(x => x.status === 'pendiente' || x.status === 'proceso');
    const cr = rows.filter(x => new Date(x.created_at).getTime() > wk).length, dn = rows.filter(x => x.done_at && new Date(x.done_at).getTime() > wk).length;
    const byK = KINDS.map(k => [k, open.filter(x => x.kind === k[0]).length]).filter(a => a[1]);
    const mx = Math.max(1, ...byK.map(a => a[1]));
    const bars = byK.length ? `<h2 class="dk-h">Por hacer, por tipo</h2><div class="ac-bars">${byK.map(([k, c]) => `<div class="ac-b"><span>${E(k[1])}</span><i><u style="width:${c / mx * 100}%;background:${k[2]}"></u></i><b>${c}</b></div>`).join('')}</div>` : '';
    const lg = LG.rows && LG.rows.length ? (() => { const a = LG.rows.filter(x => x.status !== 'descartado'), ap = a.filter(x => x.status === 'aprobado').length, rev = a.filter(x => ['pendiente_revision', 'enviado', 'con_observaciones', 'cambios_realizados'].includes(x.status)).length, sin = a.filter(x => x.status === 'sin_redactar').length;
      return `<a class="dk-stat ac-lg" href="#/desk/legal" data-dir="next"><span>Legales</span><b>${ap} de ${a.length}</b><small>aprobados por la abogada · ${rev} en revisión · ${sin} sin redactar</small></a>`; })() : '';
    return `<h2 class="dk-h">Esta semana</h2><div class="dk-stats ac-wk"><div class="dk-stat"><b>${cr}</b><span>Anotadas</span></div><div class="dk-stat"><b>${dn}</b><span>Terminadas</span></div></div>${bars}${lg ? '<h2 class="dk-h">Legales</h2>' + lg : ''}
      <a class="dk-mini ac-more" href="#/desk/act" data-dir="next">Ver toda la actividad ›</a>`;
  }
  Object.assign(ACT, { aopen: el => ficha(el.dataset.id), areload: () => { AC.items = null; repaint(); loadAct(true); } });

  /* ---------- copiar la lista para pasársela a Claude ---------- */
  function listText() {
    const ids = foQueue(), pr = { critica: 'crítica', alta: 'alta', media: 'media', baja: 'baja' };
    return 'TAREAS DE AURI DESK (' + ids.length + ', bugs primero)\n\n' + ids.map((id, i) => { const x = byId(id);
      return (i + 1) + '. [' + kindOf(x.kind)[1] + ' · prioridad ' + (pr[x.prio] || x.prio) + (x.cat ? ' · ' + x.cat : '') + (x.status === 'proceso' ? ' · en proceso' : '') + '] ' + x.title + (x.body ? '\n   ' + x.body.replace(/\n/g, '\n   ') : '') + ((x.links || []).length ? '\n   Enlaces: ' + x.links.map(l => l.url).join(' ') : '') + (DK.att[x.id] ? '\n   (tiene ' + DK.att[x.id] + ' adjunto(s): mándame la captura)' : '') + ((x.report_imgs || []).length ? '\n   (reporte de usuaria con ' + x.report_imgs.length + ' captura(s))' : '') + (x.report_screen ? '\n   Pantalla: ' + x.report_screen : ''); }).join('\n\n');
  }
  Object.assign(ACT, { copylist: () => {
    const tx = listText(), m = sheet(`<div class="dk-sh-top"><h2>Lista para Claude</h2><button type="button" class="dk-x" data-dk="close" aria-label="Cerrar">✕</button></div><p class="dk-sub">Toca <em>Copiar</em> y pégalo en el chat. Las capturas no van en el texto: mándalas aparte.</p><textarea id="dk-cp" class="dk-ta" rows="12" readonly>${E(tx)}</textarea><button type="button" class="dk-big" data-dk="copyok">Copiar</button>`, 'tall');
    $1('#dk-cp', m).addEventListener('focus', ev => ev.target.select());
  }, copyok: async () => { const ta = $1('#dk-cp'); try { await navigator.clipboard.writeText(ta.value); toastD('Copiado'); } catch (e) { ta.focus(); ta.select(); try { document.execCommand('copy'); toastD('Copiado'); } catch (e2) { toastD('Selecciona el texto y cópialo'); } } } });

  /* ---------- LEGALES (parte 4) ---------- */
  const LST = [['sin_redactar', 'Sin redactar', '#B8B3D6'], ['borrador', 'Borrador', '#FBBF24'], ['pendiente_revision', 'Pendiente de revisión', '#F59E0B'], ['enviado', 'Enviado a la abogada', '#60A5FA'], ['con_observaciones', 'Con observaciones', '#F472B6'], ['cambios_realizados', 'Cambios realizados', '#8B5CF6'], ['aprobado', 'Aprobado por la abogada', '#34D399'], ['descartado', 'Descartado', '#6B6890']];
  const LGRP = [['para_abogada', 'Borradores pendientes para la abogada', 'Textos redactados que ella aún tiene que revisar o responder.'], ['edicion', 'Edición de artículos', 'Textos que ella ya revisó y en los que se aplicaron sus comentarios; falta que confirme.'], ['en_app', 'Ya en la app, sin revisión legal formal', 'Lo que hoy ven las personas dentro de Auri. Sigue siendo borrador.'], ['por_redactar', 'Por redactar', 'Lo que está planeado y aún no tiene texto.'], ['apoyo', 'Apoyo y contexto', 'Glosario, preguntas y listas de trabajo.']];
  const JURS = ['Latinoamérica', 'Estados Unidos', 'Canadá', 'España'];
  const lst = s => LST.find(x => x[0] === s) || LST[1];
  const LG = { rows: null, err: '', at: 0, loading: false, q: '', st: '', cat: '', jur: '', tab: 'resumen', det: {} };
  const lrow = s => (LG.rows || []).find(x => x.slug === s);
  async function loadLegal(force) {
    if (!isOwner() || LG.loading || (!force && LG.rows && Date.now() - LG.at < 20000)) return;
    LG.loading = true;
    const r = await sbApi('/rest/v1/legal_docs?select=*&order=ord.asc&limit=500');
    LG.loading = false; LG.at = Date.now();
    if (r.ok && Array.isArray(r.data)) { LG.rows = r.data; LG.err = ''; } else { LG.rows = LG.rows || []; LG.err = r.net ? 'net' : 'sql'; }
    repaint();
  }
  async function lpatch(slug, ch) {
    const row = lrow(slug); if (!row) return false;
    const old = {}; Object.keys(ch).forEach(k => { old[k] = row[k]; }); Object.assign(row, ch);
    const r = await sbApi('/rest/v1/legal_docs?slug=eq.' + encodeURIComponent(slug), { method: 'PATCH', headers: { Prefer: 'return=representation' }, body: ch });
    if (r.ok && Array.isArray(r.data) && r.data[0]) { Object.assign(row, r.data[0]); return true; }
    Object.assign(row, old); toastD(r.net ? 'No hay conexión. No se guardó el cambio.' : 'No se pudo guardar el cambio.'); return false;
  }
  async function ldet(slug) {
    const [n, v] = await Promise.all([sbApi('/rest/v1/legal_notes?slug=eq.' + encodeURIComponent(slug) + '&select=*&order=at.desc&limit=300'), sbApi('/rest/v1/legal_versions?slug=eq.' + encodeURIComponent(slug) + '&select=id,version,at,body&order=at.desc&limit=30')]);
    LG.det[slug] = { notes: n.ok && Array.isArray(n.data) ? n.data : [], vers: v.ok && Array.isArray(v.data) ? v.data : [] };
    return LG.det[slug];
  }
  const today = () => { const d = new Date(); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); };
  const dDay = s => { if (!s) return ''; try { return new Date(s + 'T12:00:00').toLocaleDateString('es', { day: 'numeric', month: 'short', year: 'numeric' }); } catch (e) { return s; } };
  const inl = s => E(s).replace(/\*\*(.+?)\*\*/g, '<b>$1</b>').replace(/\*(?!\s)(.+?)\*/g, '<i>$1</i>');
  function mdHTML(src) {                                  // markdown sencillo: títulos, listas, tablas, citas y negritas
    const L = String(src || '').split('\n'); let o = '', i = 0;
    const list = () => { const ord = /^\d+\.\s/.test(L[i]), tag = ord ? 'ol' : 'ul'; let h = '<' + tag + '>'; while (i < L.length && (ord ? /^\d+\.\s/.test(L[i]) : /^[-*]\s/.test(L[i]))) { h += '<li>' + inl(L[i].replace(ord ? /^\d+\.\s/ : /^[-*]\s/, '')) + '</li>'; i++; } return h + '</' + tag + '>'; };
    while (i < L.length) {
      const l = L[i];
      if (!l.trim()) { i++; continue; }
      let m;
      if ((m = l.match(/^(#{1,6})\s+(.*)$/))) { o += '<h4 class="lg-h' + Math.min(m[1].length, 4) + '">' + inl(m[2]) + '</h4>'; i++; }
      else if (/^[-*]\s/.test(l) || /^\d+\.\s/.test(l)) o += list();
      else if (/^>/.test(l)) { let q = []; while (i < L.length && /^>/.test(L[i])) { q.push(L[i].replace(/^>\s?/, '')); i++; } o += '<blockquote>' + q.map(inl).join('<br>') + '</blockquote>'; }
      else if (/^\|/.test(l)) { const rows = []; while (i < L.length && /^\|/.test(L[i])) { rows.push(L[i]); i++; } const cells = r => r.replace(/^\||\|$/g, '').split('|').map(c => c.trim()); const body = rows.filter(r => !/^\|[\s:|-]+\|?$/.test(r)); o += '<div class="lg-tw"><table>' + body.map((r, k) => '<tr>' + cells(r).map(c => (k ? '<td>' : '<th>') + inl(c) + (k ? '</td>' : '</th>')).join('') + '</tr>').join('') + '</table></div>'; }
      else { let p = []; while (i < L.length && L[i].trim() && !/^(#{1,6}\s|[-*]\s|\d+\.\s|>|\|)/.test(L[i])) { p.push(L[i]); i++; } o += '<p>' + p.map(inl).join('<br>') + '</p>'; }
    }
    return o || '<p class="dk-sub small">Nada escrito todavía.</p>';
  }
  const stChip = s => { const [, l, c] = lst(s); return `<span class="dk-kind" style="--k:${c}">${E(l)}</span>`; };
  function lprogress(rows) {
    const act = rows.filter(x => x.status !== 'descartado'), n = act.length || 1;
    const ap = act.filter(x => x.status === 'aprobado').length, by = s => act.filter(x => x.status === s).length;
    const sin = by('sin_redactar'), rev = act.filter(x => ['pendiente_revision', 'enviado', 'con_observaciones', 'cambios_realizados'].includes(x.status)).length, bor = by('borrador');
    const seg = (c, k) => k ? `<i style="width:${k / n * 100}%;background:${c}"></i>` : '';
    return `<div class="lg-prog"><div class="lg-pt"><b>${ap}</b> de ${act.length} aprobados por la abogada</div>
      <div class="lg-bar" role="img" aria-label="${ap} aprobados, ${rev} en revisión, ${bor} borradores, ${sin} sin redactar">${seg('#34D399', ap)}${seg('#8B5CF6', rev)}${seg('#FBBF24', bor)}${seg('#4B4770', sin)}</div>
      <div class="lg-leg"><span><i style="background:#34D399"></i>Aprobados ${ap}</span><span><i style="background:#8B5CF6"></i>En revisión con la abogada ${rev}</span><span><i style="background:#FBBF24"></i>Borrador ${bor}</span><span><i style="background:#4B4770"></i>Sin redactar ${sin}</span></div>
      <p class="dk-sub small">Redactado no es lo mismo que aprobado: solo cuenta como aprobado lo que registres con nombre y fecha de la abogada.</p></div>`;
  }
  function lfiltered() {
    const q = LG.q.trim().toLowerCase();
    return (LG.rows || []).filter(x => (!LG.st || x.status === LG.st) && (!LG.cat || x.cat === LG.cat) && (!LG.jur || (x.jur || '').includes(LG.jur) || (x.jur_pending || '').includes(LG.jur)) && (!q || [x.title, x.summary, x.cat, x.body].join(' ').toLowerCase().includes(q)));
  }
  function lcard(x) {
    const miss = (x.gaps || '').split('\n').filter(l => /^[-*]/.test(l)).length;
    const jur = x.jur ? `<span class="dk-date">Aplica: ${E(x.jur)}</span>` : '<span class="dk-date">Jurisdicción sin definir</span>';
    const pend = x.jur_pending ? `<span class="dk-date">· Falta: ${E(x.jur_pending)}</span>` : '';
    return `<div class="dk-card lg-card" data-dk="lopen" data-slug="${E(x.slug)}" tabindex="0" role="button"><div class="dk-main"><div class="dk-meta">${stChip(x.status)}${x.cat ? `<span class="dk-cat">${E(x.cat)}</span>` : ''}${x.version ? `<span class="dk-cat">${E(x.version)}</span>` : ''}</div>
      <h3>${E(x.title)}</h3><p>${E(x.summary).slice(0, 150)}</p>
      <div class="dk-foot">${jur}${pend}${miss ? `<span class="dk-date">· ${miss} por resolver</span>` : ''}${x.sent_at ? `<span class="dk-date">· Enviado ${E(dDay(x.sent_at))}</span>` : ''}${x.approved_at ? `<span class="dk-date">· Aprobado ${E(dDay(x.approved_at))}</span>` : ''}</div></div></div>`;
  }
  function llist() {
    const rows = lfiltered(); if (!rows.length) return '<div class="dk-empty"><b>No hay resultados</b><p>Prueba con otra palabra o quita algún filtro.</p></div>';
    return LGRP.map(([g, h, hint]) => { const r = rows.filter(x => x.grp === g); return r.length ? `<h2 class="dk-h">${h} <small>${r.length}</small></h2><p class="dk-sub small">${hint}</p><div class="dk-list">${r.map(lcard).join('')}</div>` : ''; }).join('');
  }
  function lchips() {
    const cats = [...new Set((LG.rows || []).map(x => x.cat).filter(Boolean))].sort();
    return `<div class="dk-chips" id="lg-st"><button type="button" class="dk-chip${LG.st ? '' : ' on'}" data-dk="lfs" data-v="">Todos</button>${LST.map(s => `<button type="button" class="dk-chip${LG.st === s[0] ? ' on' : ''}" data-dk="lfs" data-v="${s[0]}" style="--k:${s[2]}">${s[1]}</button>`).join('')}</div>
      <div class="lg-sel"><select class="dk-in" id="lg-cat" aria-label="Categoría"><option value="">Todas las categorías</option>${cats.map(c => `<option${LG.cat === c ? ' selected' : ''}>${E(c)}</option>`).join('')}</select>
      <select class="dk-in" id="lg-jur" aria-label="Jurisdicción"><option value="">Todas las jurisdicciones</option>${JURS.map(c => `<option${LG.jur === c ? ' selected' : ''}>${c}</option>`).join('')}</select></div>`;
  }
  function legalView() {
    if (LG.rows == null) return '<p class="dk-sub">Cargando…</p>';
    if (LG.err) return `<div class="dk-empty"><b>${LG.err === 'net' ? 'No hay conexión' : 'Falta preparar Legales'}</b><p>${LG.err === 'net' ? 'Revisa tu internet e inténtalo otra vez.' : 'Corre el SQL 120 en Supabase y vuelve a entrar.'}</p><button type="button" class="dk-mini" data-dk="lreload">Reintentar</button></div>`;
    if (!LG.rows.length) return '<div class="dk-empty"><b>Todavía no hay documentos</b><p>El SQL 120 ya está, pero los textos aún no se sincronizan. Pídele a Claude que los sincronice.</p></div>';
    return `<h2 class="dk-h">Legales</h2><p class="dk-sub">Todos los textos legales de Auri: lo que ya está en la app, los borradores para la abogada y lo que falta redactar.</p>
      <div id="lg-prog">${lprogress(LG.rows)}</div><input id="lg-q" class="dk-search" type="search" placeholder="Buscar en legales…" value="${E(LG.q)}" aria-label="Buscar">${lchips()}<div id="lg-list">${llist()}</div>`;
  }
  const LTABS = [['resumen', 'Resumen'], ['texto', 'Texto'], ['app', 'En la app'], ['falta', 'Falta'], ['abogada', 'Abogada'], ['notas', 'Notas']];
  function lficha(slug) {
    const x = lrow(slug); if (!x) return;
    const m = sheet(lfichaHTML(x), 'tall'); m.dataset.slug = slug;
    ldet(slug).then(() => { if ($1('#dk-sheet') === m) lpane(slug); });
  }
  function lfichaHTML(x) {
    return `<div class="dk-sh-top"><h2>${E(x.title)}</h2><button type="button" class="dk-x" data-dk="close" aria-label="Cerrar">✕</button></div>
      <div class="dk-meta">${stChip(x.status)}${x.version ? `<span class="dk-cat">${E(x.version)}</span>` : ''}</div>
      <nav class="dk-tabs lg-tabs" id="lg-tabs">${LTABS.map(t => `<button type="button" class="dk-tab${LG.tab === t[0] ? ' on' : ''}" data-dk="ltab" data-v="${t[0]}">${t[1]}</button>`).join('')}</nav><div id="lg-pane"></div>`;
  }
  function lpane(slug) {
    const x = lrow(slug), p = $1('#lg-pane'); if (!x || !p) return; const d = LG.det[slug] || { notes: [], vers: [] }, t = LG.tab;
    const tabs = $1('#lg-tabs'); if (tabs) tabs.innerHTML = LTABS.map(k => `<button type="button" class="dk-tab${t === k[0] ? ' on' : ''}" data-dk="ltab" data-v="${k[0]}">${k[1]}</button>`).join('');
    let h = '';
    if (t === 'resumen') {
      const seg = LST.filter(s => s[0] !== 'aprobado').map(s => `<button type="button" class="dk-seg${x.status === s[0] ? ' on' : ''}" data-dk="lsetst" data-slug="${E(x.slug)}" data-v="${s[0]}">${s[1]}</button>`).join('');
      h = `<p>${E(x.summary)}</p>
        <div class="dk-lab">Estado</div><div class="dk-segs">${seg}</div>
        ${x.status === 'aprobado' ? `<div class="lg-ok">Aprobado por <b>${E(x.approved_by || 'sin nombre')}</b>${x.approved_at ? ' el ' + E(dDay(x.approved_at)) : ''}.</div>` : `<button type="button" class="dk-big alt" data-dk="lapprove" data-slug="${E(x.slug)}">Registrar aprobación de la abogada</button><p class="dk-sub small">Solo úsalo cuando ella lo haya confirmado de verdad. Queda guardado quién y cuándo.</p>`}
        <div class="dk-lab">Jurisdicción</div><p>Aplica: <b>${E(x.jur || 'sin definir')}</b>${x.jur_pending ? `<br>Falta revisar para: <b>${E(x.jur_pending)}</b>` : ''}</p>
        <div class="dk-lab">Revisión</div><p>Revisora: ${E(x.reviewer || 'sin asignar')}<br>Enviado: ${x.sent_at ? E(dDay(x.sent_at)) : 'aún no'}<br>Categoría: ${E(x.cat)}<br>Última modificación: ${E(dLong(x.updated_at))}</p>`;
    } else if (t === 'texto') h = `<p class="dk-sub small">Texto propuesto, tal como se escribió. Las observaciones de la abogada están aparte (pestaña Abogada).</p><div class="lg-md">${mdHTML(x.body)}</div>`;
    else if (t === 'app') h = x.app_body ? `<p class="dk-sub small">Esto es lo que dice hoy la app (resumen del texto vigente).</p><div class="lg-md">${mdHTML(x.app_body)}</div>` : '<div class="dk-empty"><b>No está en la app todavía</b><p>Este texto aún no se muestra a las personas dentro de Auri.</p></div>';
    else if (t === 'falta') h = `${x.changes_req ? `<div class="dk-lab">Cambios pedidos</div><div class="lg-md">${mdHTML(x.changes_req)}</div>` : ''}${x.changes_done ? `<div class="dk-lab">Cambios ya hechos</div><div class="lg-md">${mdHTML(x.changes_done)}</div>` : ''}<div class="dk-lab">Información que falta o decisiones abiertas</div>${x.gaps ? `<div class="lg-md">${mdHTML(x.gaps)}</div>` : '<p class="dk-sub small">No hay nada registrado como faltante.</p>'}`;
    else if (t === 'abogada') {
      const mine = d.notes.filter(n => n.kind === 'observacion');
      h = `<div class="dk-lab">Comentarios registrados en el documento</div>${x.obs ? `<div class="lg-md">${mdHTML(x.obs)}</div>` : '<p class="dk-sub small">Aún no hay comentarios de la abogada sobre este texto.</p>'}
        <div class="dk-lab">Observaciones que tú registraste</div>${mine.length ? mine.map(n => `<div class="dk-h-i note"><small>${E(dLong(n.at))}</small><div>${E(n.text)}</div></div>`).join('') : '<p class="dk-sub small">Ninguna todavía.</p>'}
        <div class="dk-lab">Registrar observación de la abogada</div><div class="dk-addrow"><textarea id="lg-obs" class="dk-ta" rows="3" placeholder="Escribe lo que ella dijo, con sus palabras"></textarea><button type="button" class="dk-mini" data-dk="lobs" data-slug="${E(x.slug)}">Añadir</button></div>
        <p class="dk-sub small">Se guarda aparte del texto original, con fecha. Si estaba enviado, pasa a «Con observaciones».</p>`;
    } else {
      const mine = d.notes.filter(n => n.kind !== 'observacion');
      h = `<div class="dk-lab">Mis notas privadas</div><div class="dk-addrow"><textarea id="lg-nn" class="dk-ta" rows="2" placeholder="Una nota para ti"></textarea><button type="button" class="dk-mini" data-dk="lnote" data-slug="${E(x.slug)}">Añadir</button></div>
        ${mine.length ? mine.map(n => `<div class="dk-h-i${n.kind === 'nota' ? ' note' : ''}"><small>${E(dLong(n.at))}</small><div>${n.kind === 'nota' ? E(n.text) : 'Estado: ' + n.text.split(' > ').map(s => lst(s)[1].toLowerCase()).join(' a ')}</div></div>`).join('') : '<p class="dk-sub small">Sin movimientos.</p>'}
        <div class="dk-lab">Registro de cambios en el documento</div><div class="lg-md">${mdHTML(x.log)}</div>
        <div class="dk-lab">Versiones anteriores del texto</div>${d.vers.length ? d.vers.map(v => `<details class="lg-ver"><summary>${E(v.version || 'versión')} · ${E(dLong(v.at))}</summary><div class="lg-md">${mdHTML(v.body)}</div></details>`).join('') : '<p class="dk-sub small">Todavía no hay versiones anteriores; se guardan solas cuando el texto cambia.</p>'}`;
    }
    p.innerHTML = h;
  }
  async function lsetStatus(slug, st) {
    const x = lrow(slug); if (!x || x.status === st) return;
    const ch = { status: st }; if (x.status === 'aprobado') { ch.approved_at = null; ch.approved_by = ''; } if (st === 'enviado' && !x.sent_at) ch.sent_at = today();
    if (await lpatch(slug, ch)) { await ldet(slug); const m = $1('#dk-sheet'); if (m && m.dataset.slug === slug) { $1('.dk-sheet', m).innerHTML = lfichaHTML(x); lpane(slug); } repaint(); toastD('Estado actualizado'); }
  }
  function lapprove(slug) {
    const x = lrow(slug), box = $1('#lg-pane'); if (!x || !box) return;
    box.innerHTML = `<div class="dk-lab">Quién aprobó</div><input id="lg-ab" class="dk-in" value="${E(x.reviewer)}" placeholder="Nombre de la abogada"><div class="dk-lab">Fecha en que lo aprobó</div><input id="lg-ad" class="dk-in" type="date" value="${today()}">
      <label class="lg-chk"><input type="checkbox" id="lg-ac"> Confirmo que la abogada aprobó esta versión del texto</label><button type="button" class="dk-big" data-dk="lapprove2" data-slug="${E(slug)}">Guardar aprobación</button><button type="button" class="dk-mini" data-dk="ltab" data-v="resumen">Cancelar</button>`;
  }
  Object.assign(ACT, {
    lopen: el => lficha(el.dataset.slug),
    lreload: () => { LG.err = ''; LG.rows = null; repaint(); loadLegal(true); },
    lfs: el => { LG.st = el.dataset.v || ''; const v = $1('#lg-st'); if (v) v.outerHTML = lchips().split('<div class="lg-sel">')[0]; paintLegal(); },
    ltab: el => { LG.tab = el.dataset.v; const m = $1('#dk-sheet'); if (m && m.dataset.slug) lpane(m.dataset.slug); },
    lsetst: el => lsetStatus(el.dataset.slug, el.dataset.v),
    lapprove: el => lapprove(el.dataset.slug),
    lapprove2: async el => {
      const by = ($1('#lg-ab').value || '').trim(), dt = $1('#lg-ad').value;
      if (!by || !dt) { toastD('Escribe el nombre y la fecha.'); return; } if (!$1('#lg-ac').checked) { toastD('Marca la casilla de confirmación.'); return; }
      const s = el.dataset.slug; if (await lpatch(s, { status: 'aprobado', approved_by: by, approved_at: dt, reviewer: by })) { await ldet(s); const m = $1('#dk-sheet'); if (m) { $1('.dk-sheet', m).innerHTML = lfichaHTML(lrow(s)); LG.tab = 'resumen'; lpane(s); } repaint(); snack('Aprobación registrada'); }
    },
    lobs: async el => {
      const t = ($1('#lg-obs').value || '').trim(); if (!t) return; const s = el.dataset.slug;
      const r = await sbApi('/rest/v1/legal_notes', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: { slug: s, kind: 'observacion', text: t } });
      if (!r.ok) { toastD('No se pudo guardar.'); return; }
      const x = lrow(s); if (x && ['enviado', 'pendiente_revision'].includes(x.status)) await lpatch(s, { status: 'con_observaciones' });
      await ldet(s); const m = $1('#dk-sheet'); if (m) { $1('.dk-sheet', m).innerHTML = lfichaHTML(lrow(s)); lpane(s); } repaint(); toastD('Observación registrada');
    },
    lnote: async el => {
      const t = ($1('#lg-nn').value || '').trim(); if (!t) return; const s = el.dataset.slug;
      const r = await sbApi('/rest/v1/legal_notes', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: { slug: s, kind: 'nota', text: t } });
      if (!r.ok) { toastD('No se pudo guardar la nota.'); return; } await ldet(s); lpane(s);
    },
  });
  function paintLegal() { const l = $1('#lg-list'); if (l) l.innerHTML = llist(); }
  document.addEventListener('input', ev => { if (ev.target && ev.target.id === 'lg-q') { LG.q = ev.target.value; paintLegal(); } });
  document.addEventListener('change', ev => { const e = ev.target; if (!e) return; if (e.id === 'lg-cat') { LG.cat = e.value; paintLegal(); } else if (e.id === 'lg-jur') { LG.jur = e.value; paintLegal(); } });

  window.deskView = view; window.deskLoad = () => { const h = location.hash; if (/^#\/desk\/legal/.test(h)) loadLegal(); else if (/^#\/desk\/act/.test(h)) load().then(() => loadLegal()).then(() => loadAct()); else { load(); loadLegal(); } };
})();
