-- Colaboradoras, parte 4: colecciones de colaboracion (compra directa con dinero real).
-- * Una coleccion es de UNA creadora: tiene titulo, precio en USD, ventana de venta (fechas) y los adornos que desbloquea.
-- * Se compra con PayPal (no con AuriCoins). Al pagar se desbloquean todos sus adornos; si se reembolsa, se retiran.
-- * La creadora recibe un porcentaje (por defecto 30%) de lo que queda despues de la comision de PayPal.
--   El porcentaje y la comision quedan guardados en cada venta, asi que un cambio posterior no afecta ventas anteriores.
-- * El registro de ventas solo se agrega; no guarda quien compro.
-- * El codigo de creadora (SQL 145) sigue funcionando aparte sobre estas compras.
-- Aqui tambien se actualizan pay_credit y pay_reverse (copia de la version del SQL 111 con el tipo nuevo).

alter table public.payments add column if not exists fee numeric(8,2);
alter table public.payments drop constraint if exists payments_kind_check;
alter table public.payments add constraint payments_kind_check check (kind in ($q$gemas$q$, $q$monedas$q$, $q$vip$q$, $q$pase$q$, $q$coleccion$q$));

create table if not exists public.collab_collections (
  id text primary key check (id ~ '^[a-z0-9-]{3,40}$'),
  creator uuid not null references public.profiles(id) on delete restrict,
  title text not null check (char_length(title) between 1 and 80),
  usd numeric(8,2) not null check (usd >= 0.99),
  grants text[] not null check (cardinality(grants) > 0),
  starts date not null,
  ends date not null check (ends >= starts),
  share_pct int not null default 30 check (share_pct between 0 and 100),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.collab_collections enable row level security;
revoke all on public.collab_collections from anon, authenticated;

create table if not exists public.collab_collection_ledger (
  id bigint generated always as identity primary key,
  order_id text not null,
  entry text not null check (entry in ($q$sale$q$, $q$refund$q$)),
  creator uuid not null references public.profiles(id) on delete cascade,
  collection_id text not null,
  usd numeric(8,2) not null,
  fee numeric(8,2) not null default 0,
  pct int not null,
  share numeric(8,2) not null,
  created_at timestamptz not null default now(),
  unique (order_id, entry)
);
create index if not exists collab_collection_ledger_idx on public.collab_collection_ledger (creator, created_at desc);
alter table public.collab_collection_ledger enable row level security;
revoke all on public.collab_collection_ledger from anon, authenticated;
create or replace function public.collab_collection_ledger_lock() returns trigger
language plpgsql as $fn$
begin
  raise exception 'El registro de colecciones solo se puede agregar, no cambiar';
end $fn$;
drop trigger if exists collab_collection_ledger_nochange on public.collab_collection_ledger;
create trigger collab_collection_ledger_nochange before update or delete on public.collab_collection_ledger
  for each row execute function public.collab_collection_ledger_lock();

-- Al confirmarse el pago: desbloquea y registra. Al reembolsarse: retira y descuenta.
create or replace function public.payments_collection_effects() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare c public.collab_collections; s public.collab_collection_ledger; sh numeric(8,2);
begin
  if new.kind <> $q$coleccion$q$ then return new; end if;
  select * into c from public.collab_collections where id = new.item;
  if not found then return new; end if;
  if old.status = $q$created$q$ and new.status = $q$paid$q$ then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set items = (select coalesce(array_agg(distinct x), array[]::text[]) from unnest(coalesce(items, array[]::text[]) || c.grants) as x) where id = new.uid;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    sh := round(greatest(new.usd - coalesce(new.fee, 0), 0) * c.share_pct / 100.0, 2);
    insert into public.collab_collection_ledger (order_id, entry, creator, collection_id, usd, fee, pct, share)
      values (new.order_id, $q$sale$q$, c.creator, c.id, new.usd, coalesce(new.fee, 0), c.share_pct, sh) on conflict do nothing;
  elsif new.status = $q$refunded$q$ and old.status in ($q$paid$q$, $q$disputed$q$) then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set items = (select coalesce(array_agg(x), array[]::text[]) from unnest(coalesce(items, array[]::text[])) as x where not (x = any(c.grants))) where id = new.uid;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    select * into s from public.collab_collection_ledger where order_id = new.order_id and entry = $q$sale$q$;
    if found then
      insert into public.collab_collection_ledger (order_id, entry, creator, collection_id, usd, fee, pct, share)
        values (new.order_id, $q$refund$q$, s.creator, s.collection_id, s.usd, s.fee, s.pct, s.share) on conflict do nothing;
    end if;
  end if;
  return new;
end $fn$;
drop trigger if exists payments_collection_effects_t on public.payments;
create trigger payments_collection_effects_t after update of status on public.payments
  for each row when (old.status is distinct from new.status) execute function public.payments_collection_effects();

-- Colecciones a la venta hoy (hora de Caracas), con el credito de la creadora y si ya la tienes
create or replace function public.collections_list() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare me uuid := auth.uid(); v jsonb; d date := (now() at time zone $q$America/Caracas$q$)::date; have text[];
begin
  if me is null then return $q$[]$q$::jsonb; end if;
  select coalesce(items, array[]::text[]) into have from public.profiles where id = me;
  select coalesce(jsonb_agg(jsonb_build_object(
      $q$id$q$, c.id, $q$title$q$, c.title, $q$usd$q$, c.usd, $q$grants$q$, to_jsonb(c.grants), $q$ends$q$, c.ends,
      $q$creator_name$q$, coalesce(cp.credit_name, p.name), $q$creator_link$q$, cp.credit_link,
      $q$owned$q$, c.grants <@ coalesce(have, array[]::text[])
    ) order by c.ends, c.title), $q$[]$q$::jsonb) into v
  from public.collab_collections c join public.profiles p on p.id = c.creator left join public.collab_profiles cp on cp.user_id = c.creator
  where c.active and d between c.starts and c.ends;
  return v;
end $fn$;
revoke all on function public.collections_list() from public, anon;
grant execute on function public.collections_list() to authenticated;

-- Panel de colaboracion: ventas de colecciones y lo que le corresponde (la colaboradora ve lo suyo; la Owner todo)
create or replace function public.collab_collection_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare v jsonb;
begin
  if auth.uid() is null then raise exception $q$No has iniciado sesion$q$; end if;
  if not (public.is_owner() or exists (select 1 from public.profiles where id = auth.uid() and collab)) then raise exception $q$No tienes permiso$q$; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      $q$uid$q$, p.id,
      $q$units$q$, (select count(*) filter (where l.entry = $q$sale$q$) - count(*) filter (where l.entry = $q$refund$q$) from public.collab_collection_ledger l where l.creator = p.id),
      $q$usd$q$, (select coalesce(sum(case when l.entry = $q$sale$q$ then l.usd else -l.usd end), 0) from public.collab_collection_ledger l where l.creator = p.id),
      $q$share$q$, (select coalesce(sum(case when l.entry = $q$sale$q$ then l.share else -l.share end), 0) from public.collab_collection_ledger l where l.creator = p.id),
      $q$cols$q$, coalesce((select jsonb_agg(jsonb_build_object($q$id$q$, c.id, $q$title$q$, c.title, $q$usd$q$, c.usd, $q$pct$q$, c.share_pct, $q$starts$q$, c.starts, $q$ends$q$, c.ends, $q$active$q$, c.active,
                                  $q$units$q$, (select count(*) filter (where l.entry = $q$sale$q$) - count(*) filter (where l.entry = $q$refund$q$) from public.collab_collection_ledger l where l.collection_id = c.id)) order by c.starts desc)
                            from public.collab_collections c where c.creator = p.id), $q$[]$q$::jsonb),
      $q$months$q$, coalesce((select jsonb_agg(jsonb_build_object($q$m$q$, x.m, $q$units$q$, x.n, $q$share$q$, x.s) order by x.m desc)
                          from (select to_char(l.created_at at time zone $q$America/Caracas$q$, $q$YYYY-MM$q$) m,
                                       count(*) filter (where l.entry = $q$sale$q$) - count(*) filter (where l.entry = $q$refund$q$) n,
                                       sum(case when l.entry = $q$sale$q$ then l.share else -l.share end) s
                                from public.collab_collection_ledger l where l.creator = p.id group by 1 order by 1 desc limit 12) x), $q$[]$q$::jsonb)
    )), $q$[]$q$::jsonb) into v
  from public.profiles p
  where p.collab and (public.is_owner() or p.id = auth.uid());
  return v;
end $fn$;
revoke all on function public.collab_collection_stats() from public, anon;
grant execute on function public.collab_collection_stats() to authenticated;

create or replace function public.pay_credit(p_order text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare p public.payments; b int;
begin
  select * into p from public.payments where order_id = p_order for update;
  if not found then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$no existe$q$); end if;
  if p.status = $q$paid$q$ then return jsonb_build_object($q$ok$q$, true, $q$already$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount); end if;
  if p.status <> $q$created$q$ then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$estado$q$); end if;
  perform public._wallet_ensure(p.uid);
  if p.gift_to is not null then
    insert into public.purchase_gifts (from_uid, to_uid, order_id, kind, amount, item) values (p.uid, p.gift_to, p.order_id, p.kind, p.amount, p.item);
    b := coalesce((select value from public.vn_config where key = $q$gift_bonus_gems$q$), 20)::int * 4;
    if b > 0 then
      update public.wallets set purple = purple + b, updated_at = now() where uid = p.uid;
      insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$purple$q$, b, $q$bono por regalar$q$, $q$pay:$q$ || p.order_id);
    end if;
    insert into public.notifications (user_id, type, from_user, extra, href) values (p.gift_to, $q$sys$q$, p.uid, $q$¡Te regalaron algo! Reclámalo en Recompensas.$q$, $q$#/rewards$q$);
    update public.payments set status = $q$paid$q$, paid_at = now() where order_id = p_order;
    return jsonb_build_object($q$ok$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount, $q$gift$q$, true);
  end if;
  if p.kind = $q$gemas$q$ then
    update public.wallets set cyan = cyan + p.amount * 4, updated_at = now() where uid = p.uid;
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, p.amount * 4, $q$compra$q$, $q$pay:$q$ || p.order_id);
  elsif p.kind = $q$coleccion$q$ then
    null;   -- lo desbloquea y lo registra el disparador payments_collection_effects
  elsif p.kind = $q$pase$q$ then
    insert into public.pass_owned (uid, season, track) values (p.uid, split_part(p.item, $q$:$q$, 2), split_part(p.item, $q$:$q$, 1)) on conflict do nothing;
  elsif p.kind = $q$vip$q$ then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set vip_until = greatest(coalesce(vip_until, now()), now()) + make_interval(days => p.amount) where id = p.uid;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    b := public._vip_bonus(p.amount) * 4;
    if b > 0 then
      update public.wallets set cyan = cyan + b, updated_at = now() where uid = p.uid;
      insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, b, $q$bono por comprar VIP$q$, $q$pay:$q$ || p.order_id);
    end if;
  else
    update public.wallets set coins = coins + p.amount, updated_at = now() where uid = p.uid;
    insert into public.coin_ledger (uid, delta, reason, ref) values (p.uid, p.amount, $q$compra$q$, $q$pay:$q$ || p.order_id);
  end if;
  update public.payments set status = $q$paid$q$, paid_at = now() where order_id = p_order;
  return jsonb_build_object($q$ok$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount);
end $fn$;
revoke all on function public.pay_credit(text) from public, anon, authenticated;
grant execute on function public.pay_credit(text) to service_role;

create or replace function public.pay_reverse(p_capture text, p_action text, p_amount numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare p public.payments; ratio numeric; qty int; have int; take int; bq int;
begin
  select * into p from public.payments where capture_id = p_capture for update;
  if not found then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$pago no encontrado$q$); end if;
  if p_action = $q$dispute$q$ then
    if p.status = $q$paid$q$ then update public.payments set status = $q$disputed$q$ where order_id = p.order_id; end if;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$disputed$q$);
  end if;
  if p_action = $q$restore$q$ then
    if p.status = $q$disputed$q$ then update public.payments set status = $q$paid$q$ where order_id = p.order_id; end if;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$paid$q$);
  end if;
  if p_action <> $q$refund$q$ then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$accion$q$); end if;
  if p.status = $q$refunded$q$ then return jsonb_build_object($q$ok$q$, true, $q$already$q$, true); end if;
  if p.status not in ($q$paid$q$, $q$disputed$q$) then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$estado$q$); end if;
  ratio := case when p_amount is null then 1 else least(1, greatest(0, p_amount / p.usd)) end;
  qty := ceil(p.amount * ratio)::int * case when p.kind = $q$gemas$q$ then 4 else 1 end;
  if p.kind = $q$coleccion$q$ then
    update public.payments set status = $q$refunded$q$, shortfall = 0 where order_id = p.order_id;   -- el disparador retira la coleccion y descuenta a la creadora
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, 0, $q$shortfall$q$, 0);
  end if;
  if p.gift_to is not null then
    if p.uid is not null then
      perform public._wallet_ensure(p.uid);
      select purple into have from public.wallets where uid = p.uid for update;
      bq := least(coalesce(have, 0), coalesce((select value from public.vn_config where key = $q$gift_bonus_gems$q$), 20)::int * 4);
      if bq > 0 then
        update public.wallets set purple = purple - bq, updated_at = now() where uid = p.uid;
        insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$purple$q$, -bq, $q$reembolso de regalo$q$, $q$payrev:$q$ || p.order_id);
      end if;
    end if;
    if exists (select 1 from public.purchase_gifts where order_id = p.order_id and claimed_at is null) then
      delete from public.purchase_gifts where order_id = p.order_id;
      update public.payments set status = $q$refunded$q$, shortfall = 0 where order_id = p.order_id;
      return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, 0, $q$shortfall$q$, 0);
    end if;
    p.uid := p.gift_to;
  end if;
  if p.uid is null then
    update public.payments set status = $q$refunded$q$, shortfall = 0 where order_id = p.order_id;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, 0, $q$shortfall$q$, 0);
  end if;
  if p.kind = $q$pase$q$ then
    delete from public.pass_owned where uid = p.uid and season = split_part(p.item, $q$:$q$, 2) and track = split_part(p.item, $q$:$q$, 1);
    update public.payments set status = $q$refunded$q$, shortfall = 0 where order_id = p.order_id;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, 0, $q$shortfall$q$, 0);
  end if;
  if p.kind = $q$vip$q$ then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set vip_until = greatest(now(), vip_until - make_interval(days => qty)) where id = p.uid and vip_until is not null;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    bq := ceil(public._vip_bonus(p.amount) * 4 * ratio)::int; take := 0;
    if bq > 0 then
      perform public._wallet_ensure(p.uid);
      select cyan into have from public.wallets where uid = p.uid for update;
      take := least(coalesce(have, 0), bq);
      if take > 0 then
        update public.wallets set cyan = cyan - take, updated_at = now() where uid = p.uid;
        insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, -take, $q$reembolso de VIP$q$, $q$payrev:$q$ || p.order_id);
      end if;
    end if;
    update public.payments set status = $q$refunded$q$, shortfall = bq - take where order_id = p.order_id;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, take, $q$shortfall$q$, bq - take);
  end if;
  perform public._wallet_ensure(p.uid);
  if p.kind = $q$gemas$q$ then
    select cyan into have from public.wallets where uid = p.uid for update;
    take := least(coalesce(have, 0), qty);
    if take > 0 then
      update public.wallets set cyan = cyan - take, updated_at = now() where uid = p.uid;
      insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, -take, $q$reembolso de compra$q$, $q$payrev:$q$ || p.order_id);
    end if;
  else
    select coins into have from public.wallets where uid = p.uid for update;
    take := least(coalesce(have, 0), qty);
    if take > 0 then
      update public.wallets set coins = coins - take, updated_at = now() where uid = p.uid;
      insert into public.coin_ledger (uid, delta, reason, ref) values (p.uid, -take, $q$reembolso de compra$q$, $q$payrev:$q$ || p.order_id);
    end if;
  end if;
  update public.payments set status = $q$refunded$q$, shortfall = qty - take where order_id = p.order_id;
  return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, take, $q$shortfall$q$, qty - take);
end $fn$;
revoke all on function public.pay_reverse(text, text, numeric) from public, anon, authenticated;
grant execute on function public.pay_reverse(text, text, numeric) to service_role;
