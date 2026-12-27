/* Recorrido de bienvenida de Auri (se apoya en supabase/178_recorrido_bienvenida.sql).
   Es una capa sobre la app: tarjeta de Auri abajo, foco sobre la isla, «Saltar» siempre visible y progreso guardado.
   Al terminar o saltar se entrega el regalo de fundador (si la ventana está abierta); solo quien termina recibe 6 gemas moradas. */
(function () {
  'use strict';
  const STEPS = [
    { k: 'hola' },
    { k: 'isla', ring: true },
    { k: 'biblio', go: '#/library' },
    { k: 'oc', go: '#/profile' },
    { k: 'modos' },
    { k: 'perfil', go: '#/profile/edit' },
    { k: 'escribir', go: '#/write' },
    { k: 'seguro' },
    { k: 'fin' }
  ];
  let ST = null, LOADED = false, EL = null, POLL = 0;
  const K = x => 'auri.tour.' + x + '.' + (S.user || '');
  const giftOn = () => !!(FND && FND.open && S.user && !hasItem(S.user, 'badge:fundador'));
  const cloudOn = () => cloud() && sbSes();
  const save = i => { if (ST && !ST.replay && cloudOn()) sbApi('/rest/v1/rpc/tour_step', { method: 'POST', body: { p_step: i } }); };

  /* ---- textos de cada paso ---- */
  function copy(k) {
    const g = giftOn() && !(ST && ST.replay);
    if (k === 'hola') return { h: t('Hola, soy Auri'), p: g ? t('Te acompaño en un recorrido por la app. Dura unos 2 minutos y al final te espera un regalo de fundador.') : t('Te acompaño en un recorrido por la app. Dura unos 2 minutos y puedes salir cuando quieras.'), nx: t('Empezar recorrido') };
    if (k === 'isla') return { h: t('Toca mi isla'), p: t('Es el botón de arriba. Desde ahí abres tus misiones, recompensas, mensajes, notificaciones y ajustes. Pruébalo ahora.'), act: t('Abrir o cerrar el menú') };
    if (k === 'biblio') return { h: t('Guarda lo que quieras leer'), p: t('En cualquier libro toca guardar para añadirlo a tu biblioteca. Ahí queda tu progreso de cada capítulo.'), act: t('Ver mi biblioteca') };
    if (k === 'oc') return { h: t('Crea tu primer personaje'), p: t('Muchas historias usan TN (tu nombre) y TA (tu apellido). Con un personaje, Auri los reemplaza sola mientras lees. Se crean en tu perfil y eliges con cuál leer desde «Leer como…».'), demo: true, act: t('Ir a mi perfil') };
    if (k === 'modos') return { h: t('Tres formas de leer'), p: '', list: [[t('Normal'), t('El texto limpio, como un libro.')], [t('Chat'), t('La historia como una conversación.')], [t('Novela visual'), t('Personajes, fondos y diálogos. Algunos capítulos cuestan gemas moradas.')]] };
    if (k === 'perfil') return { h: t('Haz tu perfil tuyo'), p: t('Cambia tu marco, elige tus insignias y escribe tu biografía.'), act: t('Editar mi perfil') };
    if (k === 'escribir') return { h: t('Escribe tu primer libro'), p: t('Desde Escribir creas una historia y subes capítulos. Si te atascas, el asistente de Auri te ayuda con ideas y correcciones.'), act: t('Ir a Escribir') };
    if (k === 'seguro') return { h: t('Una comunidad segura'), p: t('Puedes reportar contenido, bloquear a alguien o quitar lo que no quieres ver. El contenido +18 solo lo ven personas mayores de edad que lo activan.') };
    const rp = ST && ST.replay;
    return { h: rp ? t('Eso fue todo') : (g ? t('Lo lograste. Este es tu regalo de fundador') : t('Lo lograste')), p: rp ? t('Puedes repetir el recorrido cuando quieras desde Ajustes.') : '', gift: g, bonus: !rp, nx: rp ? t('Terminar') : (g ? t('Recibir mi regalo') : t('Terminar')) };
  }

  /* ---- dibujo ---- */
  function ringHTML() {
    const h = document.querySelector('#isle .isle-head'); if (!h) return '';
    let r = h.getBoundingClientRect(); if (!r.width) return '';
    if (ISLE_ST && ISLE_ST.open) { const b = document.querySelector('#isle .isle-body'), q = b && b.getBoundingClientRect(); if (q && q.width) r = { left: Math.min(r.left, q.left), top: Math.min(r.top, q.top), right: Math.max(r.right, q.right), bottom: Math.max(r.bottom, q.bottom) }; }
    const p = 8; return `<i class="tour-ring" style="left:${Math.round(r.left - p)}px;top:${Math.round(r.top - p)}px;width:${Math.round(r.right - r.left + p * 2)}px;height:${Math.round(r.bottom - r.top + p * 2)}px"></i>`;
  }
  const dots = () => `<div class="tour-dots" role="img" aria-label="${esc(t('Paso {i} de {n}', { i: ST.i + 1, n: STEPS.length }))}">${STEPS.map((_, i) => `<i class="${i === ST.i ? 'on' : i < ST.i ? 'ok' : ''}"></i>`).join('')}</div>`;
  const auri = () => mascot('tour-auri').replace('role="img"', 'aria-hidden="true" role="presentation"');
  function body(c) {
    let x = '';
    if (c.demo) x += `<div class="tour-demo"><span class="from">TN TA ${t('miró el cielo y sonrió.')}</span><span class="to"><mark>Luna Rivas</mark> ${t('miró el cielo y sonrió.')}</span></div>`;
    if (c.list) x += `<ul class="tour-list">${c.list.map(([a, b]) => `<li><b>${esc(a)}</b><span>${esc(b)}</span></li>`).join('')}</ul>`;
    if (c.gift) x += `<ul class="tour-list gift"><li><b>${esc(BADGES.fundador[0])}</b><span>${t('Insignia para tu perfil')}</span></li><li><b>${t('Chat Retro 2000')}</b><span>${t('Estilo exclusivo de chat')}</span></li>${['cq:orquidea', 'cq:luna', 'cq:origen'].map(k => `<li><b>${esc(t(CQ[k][0]))}</b><span>${t('Marco de perfil')}</span></li>`).join('')}</ul>`;
    if (c.bonus) x += `<div class="tour-extra"><small>${t('Extra por terminar el recorrido')}</small>${Date.now() >= Date.parse('2027-02-01T00:00:00-04:00') ? `<b>${t('Experiencia para tu pase')}</b><span>${t('Sube de nivel más rápido en el pase de lector y en el de escritor.')}</span>` : `<b>${t('6 gemas moradas')}</b><span>${t('Alcanzan para leer un capítulo de novela visual gratis.')}</span>`}</div>`;
    return x;
  }
  function paint() {
    if (!ST) { if (EL) { EL.remove(); EL = null; } clearInterval(POLL); POLL = 0; return; }
    if (!EL) { EL = document.createElement('div'); EL.id = 'tour'; document.body.appendChild(EL); EL.addEventListener('click', onClick); }
    const s = STEPS[ST.i], c = copy(s.k), last = ST.i === STEPS.length - 1;
    clearInterval(POLL); POLL = 0;
    if (!ST.show) {
      const hide = /^#\/(story\/[^/]+\/|vnr)/.test(location.hash);
      EL.className = 'tour tour-mini'; EL.hidden = hide;
      EL.innerHTML = ST.pill === false ? '' : `<button type="button" class="tour-pill" data-t="resume">${t('Continuar recorrido')}</button><button type="button" class="tour-pillx" data-t="pillx" aria-label="${esc(t('Ocultar'))}">✕</button>`;
      return;
    }
    EL.hidden = false; EL.className = 'tour';
    const ring = s.ring ? ringHTML() : '';
    if (s.ring) POLL = setInterval(() => { const o = !!(ISLE_ST && ISLE_ST.open); if (o !== ST.isleOpen) { ST.isleOpen = o; paint(); } }, 350);
    const nx = c.nx || t('Siguiente');
    const card = ST.confirm
      ? `<div class="tour-card tour-sheet" role="dialog" aria-modal="true" aria-label="${esc(t('¿Saltar el recorrido?'))}"><h2>${t('¿Saltar el recorrido?')}</h2><p>${giftOn() && !ST.replay ? t('Recibirás tu regalo de fundador igual. Y si quieres, puedes repetir el recorrido cuando quieras desde Ajustes.') : t('Puedes repetirlo cuando quieras desde Ajustes.')}</p>${ST.replay ? '' : `<p class="tour-warn">${t('Te perderás la explicación de la isla, los personajes y los modos de lectura, y el extra de gemas por terminar.')}</p>`}
          <div class="tour-btns col"><button type="button" class="button" data-t="skipno">${t('Seguir con el recorrido')}</button><button type="button" class="button ghost" data-t="skipyes" ${ST.busy ? 'disabled' : ''}>${giftOn() && !ST.replay ? t('Saltar y recibir mi regalo') : t('Saltar recorrido')}</button></div></div>`
      : `<div class="tour-card" role="dialog" aria-modal="true" aria-label="${esc(c.h)}"><div class="tour-top">${ST.i ? `<button type="button" class="tour-back" data-t="back" aria-label="${esc(t('Atrás'))}">‹</button>` : ''}${dots()}<button type="button" class="tour-skip" data-t="skip">${t('Saltar')}</button></div>
          <div class="tour-main">${auri()}<div class="tour-tx"><h2>${esc(c.h)}</h2>${c.p ? `<p>${esc(c.p)}</p>` : ''}</div></div>${body(c)}
          <div class="tour-btns col">${c.act ? `<button type="button" class="button secondary" data-t="${s.ring ? 'isle' : 'try'}">${esc(c.act)}</button>` : ''}<div class="tour-btns"><button type="button" class="button ghost" data-t="later">${t('Seguir después')}</button><button type="button" class="button" data-t="${last ? 'end' : 'next'}" ${ST.busy ? 'disabled' : ''}>${esc(nx)}</button></div></div></div>`;
    EL.innerHTML = (ST.confirm ? '<div class="tour-scrim"></div>' : (ring || '<div class="tour-scrim"></div>')) + card;
    const f = EL.querySelector(ST.confirm ? '[data-t="skipno"]' : '[data-t="next"],[data-t="end"]'); if (f && ST.focus !== ST.i + (ST.confirm ? 100 : 0)) { ST.focus = ST.i + (ST.confirm ? 100 : 0); try { f.focus({ preventScroll: true }); } catch (e) { } }
  }

  /* ---- acciones ---- */
  const closeIsle = () => { try { if (ISLE_ST && ISLE_ST.open) isleToggle(false); } catch (e) { } ST && (ST.isleOpen = false); };
  async function finish(skipped) {
    if (!ST || ST.busy) return;
    if (ST.replay) { ST = null; closeIsle(); return paint(); }
    ST.busy = true; paint();
    let res = null;
    if (cloudOn()) {
      const r = await sbApi('/rest/v1/rpc/tour_finish', { method: 'POST', body: { p_skipped: !!skipped } });
      if (!r.ok) { if (ST) { ST.busy = false; paint(); } return toast(rpcMsg(r)); }
      res = r.data && typeof r.data === 'object' ? r.data : {};
    }
    LS.set(K('done'), true); closeIsle(); ST = null; paint();
    if (res) { await passRefresh(); if (res.gift) founderShow(); if (res.purple > 0) toast(t('Recibiste {n} gemas moradas', { n: res.purple })); else if (res.xp > 0) toast(t('Recibiste experiencia para tu pase')); }
  }
  function onClick(e) {
    const b = e.target.closest('[data-t]'); if (!b || !ST) return; const a = b.dataset.t;
    if (a === 'next') { closeIsle(); ST.i = Math.min(ST.i + 1, STEPS.length - 1); ST.focus = -1; save(ST.i); paint(); }
    else if (a === 'back') { closeIsle(); ST.i = Math.max(ST.i - 1, 0); ST.focus = -1; save(ST.i); paint(); }
    else if (a === 'isle') { isleToggle(!(ISLE_ST && ISLE_ST.open)); ST.isleOpen = !!(ISLE_ST && ISLE_ST.open); paint(); }
    else if (a === 'try') { const g = STEPS[ST.i].go; closeIsle(); ST.i = Math.min(ST.i + 1, STEPS.length - 1); ST.show = false; save(ST.i); paint(); location.hash = g; }
    else if (a === 'later') { closeIsle(); ST.show = false; if (!ST.replay) LS.set(K('later'), true); save(ST.i); paint(); }
    else if (a === 'skip') { ST.confirm = true; paint(); }
    else if (a === 'skipno') { ST.confirm = false; paint(); }
    else if (a === 'skipyes') finish(true);
    else if (a === 'end') finish(false);
    else if (a === 'resume') { ST.show = true; ST.focus = -1; paint(); }
    else if (a === 'pillx') { ST.pill = false; paint(); }
  }
  document.addEventListener('keydown', e => { if (e.key === 'Escape' && ST && ST.show) { if (ST.confirm) ST.confirm = false; else { closeIsle(); ST.show = false; } paint(); } });
  const stale = () => { if (ST && ST.u !== S.user) { ST = null; LOADED = false; paint(); return true; } return false; };
  window.addEventListener('hashchange', () => { if (!stale() && ST && !ST.show) paint(); });
  window.addEventListener('resize', () => { if (ST && ST.show && STEPS[ST.i].ring) paint(); });
  document.addEventListener('click', e => { if (e.target.closest('[data-tour-start]')) window.tourStart(); });

  /* ---- arranque ---- */
  window.tourStart = function () {                       // repetir el recorrido (desde Ajustes): no entrega nada de nuevo
    if (!S.user || isGuest()) return;
    ST = { i: 0, show: true, replay: true, u: S.user }; LOADED = true; location.hash = '#/'; paint();
  };
  async function load() {
    if (LOADED || !S.user || isGuest()) return; LOADED = true;
    if (LS.get(K('done'), false)) return founderAuto();
    let st = { done: false, step: 0 };
    if (cloudOn()) {
      const r = await sbApi('/rest/v1/rpc/tour_status', { method: 'POST', body: {} });
      if (!r.ok) return;                                  // todavía sin el SQL 178: no se molesta a nadie
      if (r.data && typeof r.data === 'object') st = r.data;
      await founderLoad();
    }
    if (st.done) { LS.set(K('done'), true); return founderAuto(); }
    ST = { i: Math.max(0, Math.min(+st.step || 0, STEPS.length - 1)), show: false, u: S.user };
    ST.show = ST.i === 0 && !LS.get(K('later'), false);
    paint();
  }
  window.tourAuto = function () { if (stale()) return; if (!LOADED) load(); else if (ST && EL && !EL.isConnected) { EL = null; paint(); } };
  window.tourReset = function () { LOADED = false; ST = null; paint(); };      // al cerrar sesión
})();
