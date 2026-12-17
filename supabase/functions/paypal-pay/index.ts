// Publicada automáticamente desde GitHub
// =====================================================================
// AURI · Edge Function "paypal-pay"
// Cobra AuriGems y AuriCoins con PayPal. El precio lo decide ESTA función (nunca la app) y las gemas
// solo se suman cuando PayPal confirma el pago. Acciones:
//   create  → crea la orden en PayPal      { action:'create', kind:'gemas'|'monedas', usd:5, consent:true }
//   capture → confirma el pago y acredita  { action:'capture', order_id }
// Secretos: PAYPAL_CLIENT_ID, PAYPAL_CLIENT_SECRET, PAYPAL_ENV (sandbox | live)
// =====================================================================

type Env = Record<string, string | undefined>;
const CORS = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });

/** Paquetes: precio en USD → cantidad total (base + extra). Debe coincidir con SHOP_PACKS de la app. */
export const PACKS: Record<number, { gemas: number; monedas: number }> = {
  1.99: { gemas: 50, monedas: 100 }, 4.99: { gemas: 140, monedas: 280 }, 9.99: { gemas: 290, monedas: 580 },
  24.99: { gemas: 750, monedas: 1500 }, 49.99: { gemas: 1550, monedas: 3100 }, 99.99: { gemas: 3250, monedas: 6500 },
};

/** Planes VIP: precio en USD y días que dura (pago único por periodo, sin renovación automática). Debe coincidir con VIP_PLANS de la app. */
export const VIP: Record<string, { usd: number; days: number; name: string }> = {
  semana: { usd: 1.49, days: 7, name: 'VIP semanal' }, mes: { usd: 3.99, days: 30, name: 'VIP mensual' }, anio: { usd: 34.99, days: 365, name: 'VIP anual' },
};

/** Precio de cada pase (lector o escritor) en USD. Debe coincidir con PASS_USD de la app. */
export const PASS_USD = 4.99;

/** Comprueba (en la base de datos) a quién se regala: existe, no es la misma cuenta, no hay bloqueo y es del mismo rango de edad. */
async function giftCheck(url: string, H: Record<string, string>, buyer: string, username: string): Promise<{ ok?: boolean; uid?: string; error?: string }> {
  const r = await fetch(`${url}/rest/v1/rpc/gift_check`, { method: 'POST', headers: H, body: JSON.stringify({ p_buyer: buyer, p_username: username }) });
  return r.ok ? await r.json().catch(() => ({ error: 'gift' })) : { error: 'gift' };
}

let LAST = '';   // motivo del último fallo con PayPal (sin claves), para poder mostrarlo
async function token(env: Env, base: string): Promise<string | null> {
  const r = await fetch(base + '/v1/oauth2/token', { method: 'POST', headers: { Authorization: 'Basic ' + btoa(`${env.PAYPAL_CLIENT_ID}:${env.PAYPAL_CLIENT_SECRET}`), 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'grant_type=client_credentials' });
  if (!r.ok) { const tx = await r.text(); console.error('paypal token', r.status, tx); let nm = ''; try { const j = JSON.parse(tx); nm = String(j.error || '') + ' ' + String(j.error_description || ''); } catch { nm = ''; } LAST = `token ${r.status} ${nm}`.trim() + ` (${env.PAYPAL_ENV || 'sandbox'}, id ${String(env.PAYPAL_CLIENT_ID || '').slice(0, 4)}…${String(env.PAYPAL_CLIENT_ID || '').length})`; return null; }
  return (await r.json()).access_token || null;
}

export async function handle(req: Request, env: Env): Promise<Response> {
  try { return await run(req, env); }
  catch (e) { console.error('paypal-pay', e); return json({ error: 'exception' }, 500); }
}

async function run(req: Request, env: Env): Promise<Response> {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (req.method !== 'POST') return json({ error: 'method' }, 405);
  const URL_ = env.SUPABASE_URL, ANON = env.SUPABASE_ANON_KEY, SVC = env.SUPABASE_SERVICE_ROLE_KEY;
  if (!URL_ || !ANON || !SVC || !env.PAYPAL_CLIENT_ID || !env.PAYPAL_CLIENT_SECRET) return json({ error: 'config' }, 500);
  const base = env.PAYPAL_ENV === 'live' ? 'https://api-m.paypal.com' : 'https://api-m.sandbox.paypal.com';
  const ur = await fetch(URL_ + '/auth/v1/user', { headers: { apikey: ANON, Authorization: req.headers.get('Authorization') || '' } });
  if (!ur.ok) return json({ error: 'auth' }, 401);
  const user = await ur.json();
  let body: { action?: string; kind?: string; plan?: string; usd?: number; consent?: boolean; order_id?: string; gift_to?: string } = {};
  try { body = await req.json(); } catch { return json({ error: 'body' }, 400); }
  const H = { apikey: SVC, Authorization: 'Bearer ' + SVC, 'Content-Type': 'application/json' };

  // Por ahora solo la Owner y las cuentas de prueba (tester:store) pueden pagar
  const pr = await fetch(`${URL_}/rest/v1/profiles?id=eq.${user.id}&select=role,items`, { headers: H });
  const prof = pr.ok ? ((await pr.json())[0] || {}) : {};
  if (prof.role !== 'OWNER' && !(prof.items || []).includes('tester:store')) return json({ error: 'closed' }, 403);

  if (body.action === 'create' && body.kind === 'pase') {
    if (body.consent !== true) return json({ error: 'consent' }, 400);
    const track = body.plan === 'writer' ? 'writer' : body.plan === 'reader' ? 'reader' : ''; if (!track) return json({ error: 'pack' }, 400);
    let giftUid: string | null = null;
    if (body.gift_to) { const g = await giftCheck(URL_, H, user.id, String(body.gift_to)); if (!g.ok || !g.uid) return json({ error: 'gift_user', detail: g.error || '' }, 400); giftUid = g.uid; }
    const day = new Date().toISOString().slice(0, 10);
    const sq = await fetch(`${URL_}/rest/v1/pass_seasons?starts=lte.${day}&ends=gte.${day}&select=id,name&order=starts.desc&limit=1`, { headers: H });
    const season = sq.ok ? ((await sq.json())[0] || null) : null; if (!season) return json({ error: 'season' }, 400);
    const oq = await fetch(`${URL_}/rest/v1/pass_owned?uid=eq.${giftUid || user.id}&season=eq.${encodeURIComponent(season.id)}&track=eq.${track}&select=uid`, { headers: H });
    if (oq.ok && ((await oq.json()) || []).length) return json({ error: 'owned' }, 409);
    const tk = await token(env, base); if (!tk) return json({ error: 'paypal', detail: LAST }, 502);
    const o = await fetch(base + '/v2/checkout/orders', { method: 'POST', headers: { Authorization: 'Bearer ' + tk, 'Content-Type': 'application/json' },
      body: JSON.stringify({ intent: 'CAPTURE', purchase_units: [{ amount: { currency_code: 'USD', value: PASS_USD.toFixed(2) }, description: `Auri: Pase de ${track === 'writer' ? 'escritor' : 'lector'} · ${season.name}`.slice(0, 120) }] }) });
    if (!o.ok) { const tx = await o.text(); console.error('paypal create', o.status, tx); return json({ error: 'paypal', detail: `orden ${o.status}` }, 502); }
    const oj = await o.json();
    const ins = await fetch(URL_ + '/rest/v1/payments', { method: 'POST', headers: { ...H, Prefer: 'return=minimal' }, body: JSON.stringify({ order_id: oj.id, uid: user.id, kind: 'pase', usd: PASS_USD, amount: 1, item: `${track}:${season.id}`, gift_to: giftUid, consent_at: new Date().toISOString() }) });
    if (!ins.ok) { console.error('payments insert', ins.status, await ins.text()); return json({ error: 'db' }, 500); }
    return json({ id: oj.id });
  }

  if (body.action === 'create' && body.kind === 'coleccion') {
    if (body.consent !== true) return json({ error: 'consent' }, 400);
    if (body.gift_to) return json({ error: 'gift_user', detail: 'Las colecciones de colaboración todavía no se pueden regalar.' }, 400);
    const cid = String(body.collection || '');
    const day = new Date(Date.now() - 4 * 3600 * 1000).toISOString().slice(0, 10);   // fecha en Caracas (UTC-4)
    const cq = await fetch(`${URL_}/rest/v1/collab_collections?id=eq.${encodeURIComponent(cid)}&active=eq.true&starts=lte.${day}&ends=gte.${day}&select=id,title,usd,grants`, { headers: H });
    const col = cq.ok ? ((await cq.json())[0] || null) : null; if (!col) return json({ error: 'collection' }, 404);
    const have: string[] = prof.items || [];
    if ((col.grants as string[]).every(k => have.includes(k))) return json({ error: 'owned' }, 409);
    const usdC = Number(col.usd);
    const tk = await token(env, base); if (!tk) return json({ error: 'paypal', detail: LAST }, 502);
    const o = await fetch(base + '/v2/checkout/orders', { method: 'POST', headers: { Authorization: 'Bearer ' + tk, 'Content-Type': 'application/json' },
      body: JSON.stringify({ intent: 'CAPTURE', purchase_units: [{ amount: { currency_code: 'USD', value: usdC.toFixed(2) }, description: `Auri: Colección ${col.title}`.slice(0, 120) }] }) });
    if (!o.ok) { const tx = await o.text(); console.error('paypal create', o.status, tx); return json({ error: 'paypal', detail: `orden ${o.status}` }, 502); }
    const oj = await o.json();
    const ins = await fetch(URL_ + '/rest/v1/payments', { method: 'POST', headers: { ...H, Prefer: 'return=minimal' }, body: JSON.stringify({ order_id: oj.id, uid: user.id, kind: 'coleccion', usd: usdC, amount: 1, item: col.id, consent_at: new Date().toISOString() }) });
    if (!ins.ok) { console.error('payments insert', ins.status, await ins.text()); return json({ error: 'db' }, 500); }
    return json({ id: oj.id });
  }

  if (body.action === 'create') {
    const isVip = body.kind === 'vip', plan = isVip ? VIP[String(body.plan || '')] : null;
    const kind = isVip ? 'vip' : body.kind === 'monedas' ? 'monedas' : body.kind === 'gemas' ? 'gemas' : '', usd = isVip && plan ? plan.usd : Number(body.usd), pack = isVip ? null : PACKS[usd];
    if (!kind || (isVip ? !plan : !pack)) return json({ error: 'pack' }, 400);
    if (body.consent !== true) return json({ error: 'consent' }, 400);
    let giftUid: string | null = null;
    if (body.gift_to) { const g = await giftCheck(URL_, H, user.id, String(body.gift_to)); if (!g.ok || !g.uid) return json({ error: 'gift_user', detail: g.error || '' }, 400); giftUid = g.uid; }
    const tk = await token(env, base); if (!tk) return json({ error: 'paypal', detail: LAST }, 502);
    const amount = isVip && plan ? plan.days : pack![kind as 'gemas' | 'monedas'];
    const o = await fetch(base + '/v2/checkout/orders', { method: 'POST', headers: { Authorization: 'Bearer ' + tk, 'Content-Type': 'application/json' },
      body: JSON.stringify({ intent: 'CAPTURE', purchase_units: [{ amount: { currency_code: 'USD', value: usd.toFixed(2) }, description: kind === 'vip' && plan ? `Auri: ${plan.name}` : kind === 'gemas' ? `Auri: ${amount} AuriGems` : `Auri: ${amount} AuriCoins` }] }) });
    if (!o.ok) { const tx = await o.text(); console.error('paypal create', o.status, tx); let nm = ''; try { const j = JSON.parse(tx); nm = String(j.name || '') + ' ' + String(j.message || '') + ' ' + JSON.stringify((j.details || []).map((d: { issue?: string }) => d.issue)); } catch { nm = ''; } return json({ error: 'paypal', detail: `orden ${o.status} ${nm}`.slice(0, 300) }, 502); }
    const oj = await o.json();
    const ins = await fetch(URL_ + '/rest/v1/payments', { method: 'POST', headers: { ...H, Prefer: 'return=minimal' }, body: JSON.stringify({ order_id: oj.id, uid: user.id, kind, usd, amount, gift_to: giftUid, consent_at: new Date().toISOString() }) });
    if (!ins.ok) { console.error('payments insert', ins.status, await ins.text()); return json({ error: 'db' }, 500); }
    return json({ id: oj.id });
  }

  if (body.action === 'capture') {
    const id = String(body.order_id || ''); if (!id) return json({ error: 'order' }, 400);
    const pq = await fetch(`${URL_}/rest/v1/payments?order_id=eq.${encodeURIComponent(id)}&uid=eq.${user.id}&select=*`, { headers: H });
    const pay = pq.ok ? ((await pq.json())[0] || null) : null;
    if (!pay) return json({ error: 'order' }, 404);
    if (pay.status === 'paid') return json({ ok: true, kind: pay.kind, amount: pay.amount, already: true });
    const tk = await token(env, base); if (!tk) return json({ error: 'paypal', detail: LAST }, 502);
    const c = await fetch(`${base}/v2/checkout/orders/${encodeURIComponent(id)}/capture`, { method: 'POST', headers: { Authorization: 'Bearer ' + tk, 'Content-Type': 'application/json' }, body: '{}' });
    const cj = await c.json().catch(() => ({}));
    const cap = cj && cj.purchase_units && cj.purchase_units[0] && cj.purchase_units[0].payments && cj.purchase_units[0].payments.captures && cj.purchase_units[0].payments.captures[0];
    // Se comprueba con PayPal que de verdad se completó y que el monto es el del paquete
    if (!c.ok || cj.status !== 'COMPLETED' || !cap || cap.status !== 'COMPLETED' || cap.amount.currency_code !== 'USD' || Number(cap.amount.value) !== Number(pay.usd)) {
      console.error('paypal capture', c.status, JSON.stringify(cj).slice(0, 400));
      return json({ error: 'not_completed' }, 402);
    }
    if (cap && cap.id) await fetch(`${URL_}/rest/v1/payments?order_id=eq.${encodeURIComponent(id)}`, { method: 'PATCH', headers: { ...H, Prefer: 'return=minimal' }, body: JSON.stringify({ capture_id: String(cap.id), fee: Number((cap.seller_receivable_breakdown && cap.seller_receivable_breakdown.paypal_fee && cap.seller_receivable_breakdown.paypal_fee.value) || 0) }) });   // para poder reembolsar luego
    const r = await fetch(`${URL_}/rest/v1/rpc/pay_credit`, { method: 'POST', headers: H, body: JSON.stringify({ p_order: id }) });
    const rj = r.ok ? await r.json().catch(() => null) : null;
    if (!rj || !rj.ok) { console.error('pay_credit', r.status, JSON.stringify(rj)); return json({ error: 'credit' }, 500); }
    return json({ ok: true, kind: rj.kind, amount: rj.amount });
  }
  return json({ error: 'action' }, 400);
}

// deno-lint-ignore no-explicit-any
const D = (globalThis as any).Deno;
if (D && D.serve) D.serve((req: Request) => handle(req, D.env.toObject()));
