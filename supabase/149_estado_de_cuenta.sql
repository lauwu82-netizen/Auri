-- Colaboradoras, parte 5: lo que le corresponde a cada creadora, estado de cuenta mensual y registro de pagos.
-- * Codigo de creadora: 5% (config code_pct) sobre lo que queda despues de la comision de PayPal. Se congela en cada venta.
-- * Registro de pagos hechos a cada creadora: solo se agrega (un error se corrige con un movimiento en negativo).
-- * Estado de cuenta por mes con detalle por venta; la colaboradora ve el suyo y la Owner el de todas. Sin datos de quien compro.
-- * payout_min: saldo minimo para pagar (referencia que se muestra en el estado de cuenta).

insert into public.vn_config (key, value, note) values
  ($q$code_pct$q$, 5, $q$Porcentaje del neto que recibe la creadora por compras con su codigo$q$),
  ($q$payout_min$q$, 10, $q$Saldo minimo en USD para pagar a una creadora$q$)
on conflict (key) do nothing;

alter table public.collab_code_ledger add column if not exists fee numeric(8,2) not null default 0;
alter table public.collab_code_ledger add column if not exists pct int not null default 0;
alter table public.collab_code_ledger add column if not exists share numeric(8,2) not null default 0;

create or replace function public.payments_code_effects() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare n int; mx int; b int; have int; take int; cb public.code_bonus; nm text; pct int; sl public.collab_code_ledger;
begin
  if new.code_creator is null then return new; end if;
  if old.status = $q$created$q$ and new.status = $q$paid$q$ then
    pct := coalesce((select value from public.vn_config where key = $q$code_pct$q$), 5)::int;
    insert into public.collab_code_ledger (creator, order_id, entry, pay_kind, usd, fee, pct, share)
      values (new.code_creator, new.order_id, $q$sale$q$, new.kind, new.usd, coalesce(new.fee, 0), pct, round(greatest(new.usd - coalesce(new.fee, 0), 0) * pct / 100.0, 2)) on conflict do nothing;
    mx := coalesce((select value from public.vn_config where key = $q$code_bonus_max$q$), 3)::int;
    b := coalesce((select value from public.vn_config where key = $q$code_bonus_gems$q$), 20)::int * 4;
    select count(*) into n from public.code_bonus where uid = new.uid and reversed_at is null;
    if b > 0 and n < mx and not exists (select 1 from public.code_bonus where order_id = new.order_id) then
      perform public._wallet_ensure(new.uid);
      update public.wallets set cyan = cyan + b, updated_at = now() where uid = new.uid;
      insert into public.gem_ledger (uid, kind, delta, reason, ref) values (new.uid, $q$cyan$q$, b, $q$bono por codigo de creadora$q$, $q$pay:$q$ || new.order_id);
      insert into public.code_bonus (order_id, uid, creator, quarters) values (new.order_id, new.uid, new.code_creator, b);
      select coalesce(cp.credit_name, p.name) into nm from public.profiles p left join public.collab_profiles cp on cp.user_id = p.id where p.id = new.code_creator;
      insert into public.notifications (user_id, type, from_user, extra, href) values (new.uid, $q$sys$q$, null, $q$Recibiste gemas cian de bono por apoyar a $q$ || coalesce(nm, $q$una creadora$q$) || $q$.$q$, $q$#/rewards$q$);
    end if;
  elsif new.status = $q$refunded$q$ and old.status in ($q$paid$q$, $q$disputed$q$) then
    select * into sl from public.collab_code_ledger where order_id = new.order_id and entry = $q$sale$q$;
    insert into public.collab_code_ledger (creator, order_id, entry, pay_kind, usd, fee, pct, share)
      values (new.code_creator, new.order_id, $q$refund$q$, new.kind, new.usd, coalesce(sl.fee, 0), coalesce(sl.pct, 0), coalesce(sl.share, 0)) on conflict do nothing;
    select * into cb from public.code_bonus where order_id = new.order_id and reversed_at is null for update;
    if found then
      perform public._wallet_ensure(cb.uid);
      select cyan into have from public.wallets where uid = cb.uid for update;
      take := least(coalesce(have, 0), cb.quarters);
      if take > 0 then
        update public.wallets set cyan = cyan - take, updated_at = now() where uid = cb.uid;
        insert into public.gem_ledger (uid, kind, delta, reason, ref) values (cb.uid, $q$cyan$q$, -take, $q$reembolso del bono de codigo$q$, $q$payrev:$q$ || new.order_id);
      end if;
      update public.code_bonus set reversed_at = now() where order_id = new.order_id;
    end if;
  end if;
  return new;
end $fn$;
drop trigger if exists payments_code_effects_t on public.payments;
create trigger payments_code_effects_t after update of status on public.payments
  for each row when (old.status is distinct from new.status) execute function public.payments_code_effects();

create table if not exists public.collab_payouts (
  id bigint generated always as identity primary key,
  creator uuid not null references public.profiles(id) on delete cascade,
  amount numeric(8,2) not null check (amount <> 0),
  paid_on date not null,
  method text not null default $q$PayPal$q$,
  reference text,
  note text,
  created_at timestamptz not null default now()
);
create index if not exists collab_payouts_idx on public.collab_payouts (creator, paid_on desc);
alter table public.collab_payouts enable row level security;
revoke all on public.collab_payouts from anon, authenticated;
create or replace function public.collab_payouts_lock() returns trigger
language plpgsql as $fn$
begin
  raise exception 'El registro de pagos solo se puede agregar; para corregir un error agrega un movimiento en negativo';
end $fn$;
drop trigger if exists collab_payouts_nochange on public.collab_payouts;
create trigger collab_payouts_nochange before update or delete on public.collab_payouts
  for each row execute function public.collab_payouts_lock();

create or replace function public.collab_payout_add(p_uid uuid, p_amount numeric, p_date date, p_ref text, p_note text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if not public.is_owner() then raise exception $q$Solo la Owner puede registrar pagos$q$; end if;
  if not exists (select 1 from public.profiles where id = p_uid and collab) then raise exception $q$Esa cuenta no es colaboradora$q$; end if;
  if p_amount is null or p_amount = 0 then raise exception $q$El monto no puede ser cero$q$; end if;
  insert into public.collab_payouts (creator, amount, paid_on, reference, note)
  values (p_uid, round(p_amount, 2), coalesce(p_date, (now() at time zone $q$America/Caracas$q$)::date), nullif(btrim(coalesce(p_ref, $q$$q$)), $q$$q$), nullif(btrim(coalesce(p_note, $q$$q$)), $q$$q$));
end $fn$;
revoke all on function public.collab_payout_add(uuid, numeric, date, text, text) from public, anon;
grant execute on function public.collab_payout_add(uuid, numeric, date, text, text) to authenticated;

-- Estado de cuenta de un mes (p_month = 'AAAA-MM'). La colaboradora ve el suyo; la Owner el de todas.
create or replace function public.collab_statement(p_month text) returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare v jsonb; m0 timestamptz; m1 timestamptz; mn numeric;
begin
  if auth.uid() is null then raise exception $q$No has iniciado sesion$q$; end if;
  if not (public.is_owner() or exists (select 1 from public.profiles where id = auth.uid() and collab)) then raise exception $q$No tienes permiso$q$; end if;
  if p_month !~ '^[0-9]{4}-(0[1-9]|1[0-2])$' then raise exception $q$Mes no valido$q$; end if;
  m0 := (p_month || $q$-01 00:00$q$)::timestamp at time zone $q$America/Caracas$q$;
  m1 := m0 + interval $q$1 month$q$;
  mn := coalesce((select value from public.vn_config where key = $q$payout_min$q$), 10);
  select coalesce(jsonb_agg(x.j order by x.nm), $q$[]$q$::jsonb) into v from (
    select coalesce(cp.credit_name, p.name) nm, jsonb_build_object(
      $q$uid$q$, p.id, $q$name$q$, coalesce(cp.credit_name, p.name),
      $q$lines$q$, coalesce((select jsonb_agg(jsonb_build_object($q$d$q$, to_char(z.ts at time zone $q$America/Caracas$q$, $q$YYYY-MM-DD$q$), $q$type$q$, z.type, $q$what$q$, z.what, $q$ref$q$, z.ref,
                                   $q$entry$q$, z.entry, $q$usd$q$, z.usd, $q$fee$q$, z.fee, $q$pct$q$, z.pct, $q$share$q$, z.share) order by z.ts)
                             from (select l.created_at ts, $q$coleccion$q$ type, l.collection_id what, l.order_id ref, l.entry, l.usd, l.fee, l.pct, l.share
                                     from public.collab_collection_ledger l where l.creator = p.id and l.created_at >= m0 and l.created_at < m1
                                   union all
                                   select l.created_at, $q$codigo$q$, l.pay_kind, l.order_id, l.entry, l.usd, l.fee, l.pct, l.share
                                     from public.collab_code_ledger l where l.creator = p.id and l.created_at >= m0 and l.created_at < m1) z), $q$[]$q$::jsonb),
      $q$col_share$q$, (select coalesce(sum(case when l.entry = $q$sale$q$ then l.share else -l.share end), 0) from public.collab_collection_ledger l where l.creator = p.id and l.created_at >= m0 and l.created_at < m1),
      $q$code_share$q$, (select coalesce(sum(case when l.entry = $q$sale$q$ then l.share else -l.share end), 0) from public.collab_code_ledger l where l.creator = p.id and l.created_at >= m0 and l.created_at < m1),
      $q$payouts$q$, coalesce((select jsonb_agg(jsonb_build_object($q$d$q$, o.paid_on, $q$amount$q$, o.amount, $q$method$q$, o.method, $q$ref$q$, o.reference, $q$note$q$, o.note) order by o.paid_on)
                             from public.collab_payouts o where o.creator = p.id and o.paid_on >= (m0 at time zone $q$America/Caracas$q$)::date and o.paid_on < (m1 at time zone $q$America/Caracas$q$)::date), $q$[]$q$::jsonb),
      $q$earned_total$q$, (select coalesce(sum(case when l.entry = $q$sale$q$ then l.share else -l.share end), 0) from public.collab_collection_ledger l where l.creator = p.id)
                        + (select coalesce(sum(case when l.entry = $q$sale$q$ then l.share else -l.share end), 0) from public.collab_code_ledger l where l.creator = p.id),
      $q$paid_total$q$, (select coalesce(sum(o.amount), 0) from public.collab_payouts o where o.creator = p.id),
      $q$min$q$, mn
    ) j
    from public.profiles p left join public.collab_profiles cp on cp.user_id = p.id
    where p.collab and (public.is_owner() or p.id = auth.uid())
  ) x;
  return v;
end $fn$;
revoke all on function public.collab_statement(text) from public, anon;
grant execute on function public.collab_statement(text) to authenticated;
