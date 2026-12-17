-- Colaboradoras, parte 3: codigos de creadora.
-- * Cada colaboradora tiene un codigo (lo elige ella o la Owner).
-- * Quien compra puede "apoyar" un codigo: se guarda y se usa en todas sus compras con dinero real
--   (gemas, monedas, VIP, pases). No se puede usar el codigo propio.
-- * Bono para quien compra: 20 gemas cian en sus primeras 3 compras con codigo (editable en vn_config:
--   code_bonus_gems y code_bonus_max). Desde la cuarta el codigo sigue apoyando a la creadora, sin bono.
-- * Un reembolso quita el bono y descuenta la venta del registro de la creadora.
-- * El registro de la creadora solo se agrega (no se edita ni se borra) y no guarda quien compro.

insert into public.vn_config (key, value, note) values
  ($q$code_bonus_gems$q$, 20, $q$Gemas cian de bono por compra con codigo de creadora$q$),
  ($q$code_bonus_max$q$, 3, $q$Cuantas compras por cuenta reciben el bono del codigo$q$)
on conflict (key) do nothing;

create table if not exists public.creator_codes (
  code text primary key check (code ~ '^[A-Z0-9]{3,20}$'),
  creator uuid not null unique references public.profiles(id) on delete cascade,
  active boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.creator_codes enable row level security;
revoke all on public.creator_codes from anon, authenticated;

create table if not exists public.code_support (
  uid uuid primary key references public.profiles(id) on delete cascade,
  code text not null references public.creator_codes(code) on update cascade on delete cascade,
  set_at timestamptz not null default now()
);
alter table public.code_support enable row level security;
revoke all on public.code_support from anon, authenticated;

alter table public.payments add column if not exists code text;
alter table public.payments add column if not exists code_creator uuid references public.profiles(id) on delete set null;

create table if not exists public.code_bonus (
  order_id text primary key,
  uid uuid not null references public.profiles(id) on delete cascade,
  creator uuid references public.profiles(id) on delete set null,
  quarters int not null,
  created_at timestamptz not null default now(),
  reversed_at timestamptz
);
alter table public.code_bonus enable row level security;
revoke all on public.code_bonus from anon, authenticated;

-- Registro de la creadora: solo se agrega. Una venta suma, un reembolso resta.
create table if not exists public.collab_code_ledger (
  id bigint generated always as identity primary key,
  creator uuid not null references public.profiles(id) on delete cascade,
  order_id text not null,
  entry text not null check (entry in ($q$sale$q$, $q$refund$q$)),
  pay_kind text not null,
  usd numeric(8,2) not null check (usd > 0),
  created_at timestamptz not null default now(),
  unique (order_id, entry)
);
create index if not exists collab_code_ledger_idx on public.collab_code_ledger (creator, created_at desc);
alter table public.collab_code_ledger enable row level security;
revoke all on public.collab_code_ledger from anon, authenticated;
create or replace function public.collab_code_ledger_lock() returns trigger
language plpgsql as $fn$
begin
  raise exception 'El registro de codigos solo se puede agregar, no cambiar';
end $fn$;
drop trigger if exists collab_code_ledger_nochange on public.collab_code_ledger;
create trigger collab_code_ledger_nochange before update or delete on public.collab_code_ledger
  for each row execute function public.collab_code_ledger_lock();

-- Elegir el codigo (la colaboradora el suyo, o la Owner el de cualquiera). Vacio = quitarlo.
create or replace function public.collab_code_set(p_uid uuid, p_code text, p_active boolean default true) returns void
language plpgsql security definer set search_path = public as $fn$
declare c text := upper(btrim(coalesce(p_code, $q$$q$)));
begin
  if auth.uid() is null then raise exception $q$No has iniciado sesion$q$; end if;
  if not (public.is_owner() or auth.uid() = p_uid) then raise exception $q$No tienes permiso$q$; end if;
  if not exists (select 1 from public.profiles where id = p_uid and collab) then raise exception $q$Esa cuenta no es colaboradora$q$; end if;
  if c = $q$$q$ then delete from public.creator_codes where creator = p_uid; return; end if;
  if c !~ '^[A-Z0-9]{3,20}$' then raise exception $q$El codigo debe tener de 3 a 20 letras o numeros, sin espacios$q$; end if;
  if exists (select 1 from public.creator_codes where code = c and creator <> p_uid) then raise exception $q$Ese codigo ya esta en uso$q$; end if;
  if exists (select 1 from public.creator_codes where creator = p_uid) then
    update public.creator_codes set code = c, active = coalesce(p_active, true) where creator = p_uid;
  else
    insert into public.creator_codes (code, creator, active) values (c, p_uid, coalesce(p_active, true));
  end if;
end $fn$;
revoke all on function public.collab_code_set(uuid, text, boolean) from public, anon;
grant execute on function public.collab_code_set(uuid, text, boolean) to authenticated;

-- Lo que ve quien compra: a quien apoya
create or replace function public.code_support_get() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare r jsonb; me uuid := auth.uid();
begin
  if me is null then return null; end if;
  select jsonb_build_object($q$code$q$, s.code, $q$name$q$, coalesce(cp.credit_name, p.name)) into r
  from public.code_support s join public.creator_codes k on k.code = s.code and k.active
       join public.profiles p on p.id = k.creator left join public.collab_profiles cp on cp.user_id = k.creator
  where s.uid = me;
  return r;
end $fn$;
revoke all on function public.code_support_get() from public, anon;
grant execute on function public.code_support_get() to authenticated;

-- Apoyar un codigo (o quitarlo con vacio)
create or replace function public.code_support_set(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare c text := upper(btrim(coalesce(p_code, $q$$q$))); k public.creator_codes; me uuid := auth.uid();
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  if c = $q$$q$ then delete from public.code_support where uid = me; return null; end if;
  select * into k from public.creator_codes where code = c and active;
  if not found then raise exception $q$Ese codigo no existe$q$; end if;
  if k.creator = me then raise exception $q$No puedes usar tu propio codigo$q$; end if;
  insert into public.code_support (uid, code) values (me, c) on conflict (uid) do update set code = excluded.code, set_at = now();
  return public.code_support_get();
end $fn$;
revoke all on function public.code_support_set(text) from public, anon;
grant execute on function public.code_support_set(text) to authenticated;

-- Al crearse un pago, se le pone el codigo que apoya quien compra (si sigue activo y no es el suyo)
create or replace function public.payments_code_fill() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare k public.creator_codes;
begin
  select k2.* into k from public.code_support s join public.creator_codes k2 on k2.code = s.code and k2.active
   where s.uid = new.uid and k2.creator <> new.uid;
  if found then new.code := k.code; new.code_creator := k.creator; end if;
  return new;
end $fn$;
drop trigger if exists payments_code_fill_t on public.payments;
create trigger payments_code_fill_t before insert on public.payments
  for each row execute function public.payments_code_fill();

-- Cuando el pago se confirma o se reembolsa: registro de la creadora y bono de gemas cian
create or replace function public.payments_code_effects() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare n int; mx int; b int; have int; take int; cb public.code_bonus; nm text;
begin
  if new.code_creator is null then return new; end if;
  if old.status = $q$created$q$ and new.status = $q$paid$q$ then
    insert into public.collab_code_ledger (creator, order_id, entry, pay_kind, usd) values (new.code_creator, new.order_id, $q$sale$q$, new.kind, new.usd) on conflict do nothing;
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
    insert into public.collab_code_ledger (creator, order_id, entry, pay_kind, usd) values (new.code_creator, new.order_id, $q$refund$q$, new.kind, new.usd) on conflict do nothing;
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

-- Estadisticas de codigos para el panel: solo cuentas, sin quien compro. Colaboradora = lo suyo; Owner = todo.
create or replace function public.collab_code_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare v jsonb;
begin
  if auth.uid() is null then raise exception $q$No has iniciado sesion$q$; end if;
  if not (public.is_owner() or exists (select 1 from public.profiles where id = auth.uid() and collab)) then raise exception $q$No tienes permiso$q$; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'uid', p.id,
      'code', (select k.code from public.creator_codes k where k.creator = p.id),
      'supporters', (select count(*) from public.code_support s join public.creator_codes k on k.code = s.code where k.creator = p.id),
      'orders', (select count(*) filter (where l.entry = $q$sale$q$) - count(*) filter (where l.entry = $q$refund$q$) from public.collab_code_ledger l where l.creator = p.id),
      'usd', (select coalesce(sum(case when l.entry = $q$sale$q$ then l.usd else -l.usd end), 0) from public.collab_code_ledger l where l.creator = p.id),
      'months', coalesce((select jsonb_agg(jsonb_build_object($q$m$q$, x.m, $q$orders$q$, x.o, $q$usd$q$, x.u) order by x.m desc)
                          from (select to_char(l.created_at at time zone $q$America/Caracas$q$, $q$YYYY-MM$q$) m,
                                       count(*) filter (where l.entry = $q$sale$q$) - count(*) filter (where l.entry = $q$refund$q$) o,
                                       sum(case when l.entry = $q$sale$q$ then l.usd else -l.usd end) u
                                from public.collab_code_ledger l where l.creator = p.id group by 1 order by 1 desc limit 12) x), $q$[]$q$::jsonb)
    )), $q$[]$q$::jsonb) into v
  from public.profiles p
  where p.collab and (public.is_owner() or p.id = auth.uid());
  return v;
end $fn$;
revoke all on function public.collab_code_stats() from public, anon;
grant execute on function public.collab_code_stats() to authenticated;
