-- Pagos con PayPal: solo se guarda lo minimo (sin correo, nombre ni datos de tarjeta).
-- Las gemas/monedas se suman SOLO desde la funcion del servidor (pay_credit), nunca desde la app.
create table if not exists public.payments (
  order_id text primary key,
  uid uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ($q$gemas$q$, $q$monedas$q$)),
  usd int not null check (usd > 0),
  amount int not null check (amount > 0),
  status text not null default $q$created$q$ check (status in ($q$created$q$, $q$paid$q$, $q$failed$q$, $q$refunded$q$, $q$disputed$q$)),
  consent_at timestamptz not null,
  created_at timestamptz not null default now(),
  paid_at timestamptz
);
create index if not exists payments_uid_idx on public.payments (uid, created_at desc);
alter table public.payments enable row level security;
drop policy if exists pay_sel on public.payments;
create policy pay_sel on public.payments for select to authenticated using (uid = auth.uid() or public.is_owner());
revoke insert, update, delete on public.payments from anon, authenticated;

-- Acredita una compra ya confirmada por PayPal. Solo la puede llamar el servidor (service_role). No acredita dos veces.
create or replace function public.pay_credit(p_order text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare p public.payments;
begin
  select * into p from public.payments where order_id = p_order for update;
  if not found then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$no existe$q$); end if;
  if p.status = $q$paid$q$ then return jsonb_build_object($q$ok$q$, true, $q$already$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount); end if;
  if p.status <> $q$created$q$ then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$estado$q$); end if;
  perform public._wallet_ensure(p.uid);
  if p.kind = $q$gemas$q$ then
    update public.wallets set cyan = cyan + p.amount * 4, updated_at = now() where uid = p.uid;
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, p.amount * 4, $q$compra$q$, $q$pay:$q$ || p.order_id);
  else
    update public.wallets set coins = coins + p.amount, updated_at = now() where uid = p.uid;
    insert into public.coin_ledger (uid, delta, reason, ref) values (p.uid, p.amount, $q$compra$q$, $q$pay:$q$ || p.order_id);
  end if;
  update public.payments set status = $q$paid$q$, paid_at = now() where order_id = p_order;
  return jsonb_build_object($q$ok$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount);
end $fn$;
revoke all on function public.pay_credit(text) from public, anon, authenticated;
grant execute on function public.pay_credit(text) to service_role;
