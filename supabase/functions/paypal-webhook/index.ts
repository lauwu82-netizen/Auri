// Publicada automáticamente desde GitHub
// =====================================================================
// AURI · Edge Function "paypal-webhook"
// PayPal avisa aquí cuando un pago se reembolsa, se revierte o entra en disputa.
// Antes de hacer nada se comprueba con PayPal que el aviso es verdadero (firma).
// Secretos: PAYPAL_CLIENT_ID, PAYPAL_CLIENT_SECRET, PAYPAL_ENV, PAYPAL_WEBHOOK_ID
// =====================================================================

type Env = Record<string, string | undefined>;
const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'Content-Type': 'application/json' } });

export async function handle(req: Request, env: Env): Promise<Response> {
  try { return await run(req, env); }
  catch (e) { console.error('paypal-webhook', e); return json({ error: 'exception' }, 500); }       // PayPal reintenta si damos error
}

async function run(req: Request, env: Env): Promise<Response> {
  if (req.method !== 'POST') return json({ error: 'method' }, 405);
  const URL_ = env.SUPABASE_URL, SVC = env.SUPABASE_SERVICE_ROLE_KEY;
  if (!URL_ || !SVC || !env.PAYPAL_CLIENT_ID || !env.PAYPAL_CLIENT_SECRET || !env.PAYPAL_WEBHOOK_ID) return json({ error: 'config' }, 500);
  const base = env.PAYPAL_ENV === 'live' ? 'https://api-m.paypal.com' : 'https://api-m.sandbox.paypal.com';
  const raw = await req.text(); let ev: any;
  try { ev = JSON.parse(raw); } catch { return json({ error: 'body' }, 400); }

  // 0) Solo nos importan reembolsos, reversiones y disputas: lo demás se ignora sin molestar a PayPal
  const WANT = ['PAYMENT.CAPTURE.REFUNDED', 'PAYMENT.CAPTURE.REVERSED', 'PAYMENT.CAPTURE.DENIED', 'CUSTOMER.DISPUTE.CREATED', 'CUSTOMER.DISPUTE.RESOLVED'];
  if (!WANT.includes(String(ev.event_type || ''))) return json({ ignored: String(ev.event_type || '') });

  // 1) Verificar la firma con PayPal (si no es de verdad, se ignora)
  const tr = await fetch(base + '/v1/oauth2/token', { method: 'POST', headers: { Authorization: 'Basic ' + btoa(`${env.PAYPAL_CLIENT_ID}:${env.PAYPAL_CLIENT_SECRET}`), 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'grant_type=client_credentials' });
  if (!tr.ok) { console.error('webhook token', tr.status); return json({ error: 'paypal' }, 500); }
  const tk = (await tr.json()).access_token, h = (k: string) => req.headers.get(k) || '';
  const vr = await fetch(base + '/v1/notifications/verify-webhook-signature', { method: 'POST', headers: { Authorization: 'Bearer ' + tk, 'Content-Type': 'application/json' },
    body: JSON.stringify({ auth_algo: h('paypal-auth-algo'), cert_url: h('paypal-cert-url'), transmission_id: h('paypal-transmission-id'), transmission_sig: h('paypal-transmission-sig'), transmission_time: h('paypal-transmission-time'), webhook_id: env.PAYPAL_WEBHOOK_ID, webhook_event: ev }) });
  const vj = vr.ok ? await vr.json().catch(() => ({})) : {};
  if (vj.verification_status !== 'SUCCESS') { console.error('webhook firma no válida', vr.status, JSON.stringify(vj)); return json({ error: 'firma' }, 400); }

  // 2) Qué pasó y sobre qué pago (capture id)
  const type = String(ev.event_type || ''), r = ev.resource || {};
  let capture = '', action = '', amount: number | null = null;
  if (type === 'PAYMENT.CAPTURE.REFUNDED') {
    const up = (r.links || []).find((l: { rel?: string }) => l.rel === 'up');
    capture = (up && String(up.href).split('/').pop()) || (r.supplementary_data && r.supplementary_data.related_ids && r.supplementary_data.related_ids.capture_id) || '';
    action = 'refund'; amount = r.amount && r.amount.value ? Number(r.amount.value) : null;
  } else if (type === 'PAYMENT.CAPTURE.REVERSED' || type === 'PAYMENT.CAPTURE.DENIED') { capture = String(r.id || ''); action = 'refund'; }
  else if (type === 'CUSTOMER.DISPUTE.CREATED') { capture = String((r.disputed_transactions && r.disputed_transactions[0] && r.disputed_transactions[0].seller_transaction_id) || ''); action = 'dispute'; }
  else if (type === 'CUSTOMER.DISPUTE.RESOLVED') {
    capture = String((r.disputed_transactions && r.disputed_transactions[0] && r.disputed_transactions[0].seller_transaction_id) || '');
    action = r.dispute_outcome && r.dispute_outcome.outcome_code === 'RESOLVED_BUYER_FAVOUR' ? 'refund' : 'restore';   // si gana la persona compradora, se devuelve el dinero
  } else return json({ ignored: type });
  if (!capture || !action) { console.error('webhook sin capture', type); return json({ ignored: 'sin pago' }); }

  // 3) Aplicar en la base de datos
  const rr = await fetch(`${URL_}/rest/v1/rpc/pay_reverse`, { method: 'POST', headers: { apikey: SVC, Authorization: 'Bearer ' + SVC, 'Content-Type': 'application/json' }, body: JSON.stringify({ p_capture: capture, p_action: action, p_amount: amount }) });
  const rj = rr.ok ? await rr.json().catch(() => null) : null;
  if (!rj) { console.error('pay_reverse', rr.status); return json({ error: 'db' }, 500); }
  if (!rj.ok) console.error('pay_reverse no aplicado', JSON.stringify(rj));        // por ejemplo, un pago que no es de Auri: se ignora sin reintentar
  return json({ ok: true, type, result: rj });
}

// deno-lint-ignore no-explicit-any
const D = (globalThis as any).Deno;
if (D && D.serve) D.serve((req: Request) => handle(req, D.env.toObject()));
