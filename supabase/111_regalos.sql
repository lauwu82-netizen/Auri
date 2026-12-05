-- Regalar compras de dinero real a otra cuenta (gemas, monedas, VIP o pase). Quien regala recibe un bono de gemas MORADAS (editable: vn_config gift_bonus_gems).
-- La otra persona lo reclama en Recompensas > Regalos. Si hay reembolso: si no lo reclamo se borra el regalo; si ya lo reclamo se descuenta de su cuenta.
-- Es seguro correrlo mas de una vez.
insert into public.vn_config (key, value, note) values ($q$gift_bonus_gems$q$, 20, $q$Gemas moradas de bono para quien compra un regalo$q$) on conflict (key) do nothing;
alter table public.payments add column if not exists gift_to uuid references public.profiles(id) on delete set null;

create table if not exists public.purchase_gifts (
  id uuid primary key default gen_random_uuid(),
  from_uid uuid references public.profiles(id) on delete set null,
  to_uid uuid not null references public.profiles(id) on delete cascade,
  order_id text unique,
  kind text not null check (kind in ($q$gemas$q$, $q$monedas$q$, $q$vip$q$, $q$pase$q$)),
  amount int not null,
  item text,
  created_at timestamptz not null default now(),
  claimed_at timestamptz
);
create index if not exists pgifts_to on public.purchase_gifts (to_uid, claimed_at);
alter table public.purchase_gifts enable row level security;
drop policy if exists pgifts_sel on public.purchase_gifts;
create policy pgifts_sel on public.purchase_gifts for select to authenticated using (to_uid = auth.uid() or from_uid = auth.uid() or public.is_owner());
revoke insert, update, delete on public.purchase_gifts from anon, authenticated;

-- la funcion de pagos comprueba aqui a quien se regala (solo servidor)
create or replace function public.gift_check(p_buyer uuid, p_username text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare dest uuid; nm text;
begin
  select id, name into dest, nm from public.profiles where lower(username) = lower(btrim(replace(coalesce(p_username, $q$$q$), $q$@$q$, $q$$q$)));
  if dest is null then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$Ese usuario no existe$q$); end if;
  if dest = p_buyer then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$No puedes regalarte a ti$q$); end if;
  if exists (select 1 from public.blocks where kind = $q$block$q$ and ((blocker = dest and blocked = p_buyer) or (blocker = p_buyer and blocked = dest))) then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$No se puede regalar a esta cuenta$q$); end if;
  if public.is_adult(p_buyer) is distinct from public.is_adult(dest) then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$Solo se puede regalar entre cuentas del mismo rango de edad$q$); end if;
  return jsonb_build_object($q$ok$q$, true, $q$uid$q$, dest, $q$name$q$, nm);
end $fn$;
revoke all on function public.gift_check(uuid, text) from public, anon, authenticated;
grant execute on function public.gift_check(uuid, text) to service_role;

-- mis regalos (recibidos y enviados)
create or replace function public.my_pgifts() returns jsonb
language plpgsql security definer stable set search_path = public as $fn$
declare me uuid := auth.uid();
begin
  if me is null then return $q$[]$q$::jsonb; end if;
  return coalesce((select jsonb_agg(x order by (x->>$q$created$q$)::timestamptz desc) from (
    select jsonb_build_object($q$id$q$, g.id, $q$dir$q$, case when g.to_uid = me then $q$in$q$ else $q$out$q$ end, $q$kind$q$, g.kind, $q$amount$q$, g.amount, $q$item$q$, g.item,
      $q$created$q$, g.created_at, $q$claimed$q$, g.claimed_at, $q$other_name$q$, p.name, $q$other_username$q$, p.username) as x
    from public.purchase_gifts g left join public.profiles p on p.id = case when g.to_uid = me then g.from_uid else g.to_uid end
    where g.to_uid = me or g.from_uid = me order by g.created_at desc limit 60) q), $q$[]$q$::jsonb);
end $fn$;
revoke all on function public.my_pgifts() from public, anon;
grant execute on function public.my_pgifts() to authenticated;

-- reclamar un regalo
create or replace function public.pgift_claim(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); g public.purchase_gifts; b int;
begin
  if me is null then raise exception $q$Inicia sesión$q$; end if;
  update public.purchase_gifts set claimed_at = now() where id = p_id and to_uid = me and claimed_at is null returning * into g;
  if g.id is null then raise exception $q$Este regalo ya no está disponible$q$; end if;
  perform public._wallet_ensure(me);
  if g.kind = $q$gemas$q$ then
    update public.wallets set cyan = cyan + g.amount * 4, updated_at = now() where uid = me;
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (me, $q$cyan$q$, g.amount * 4, $q$regalo$q$, $q$gift:$q$ || g.id);
  elsif g.kind = $q$monedas$q$ then
    update public.wallets set coins = coins + g.amount, updated_at = now() where uid = me;
    insert into public.coin_ledger (uid, delta, reason, ref) values (me, g.amount, $q$regalo$q$, $q$gift:$q$ || g.id);
  elsif g.kind = $q$pase$q$ then
    insert into public.pass_owned (uid, season, track) values (me, split_part(g.item, $q$:$q$, 2), split_part(g.item, $q$:$q$, 1)) on conflict do nothing;
  elsif g.kind = $q$vip$q$ then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set vip_until = greatest(coalesce(vip_until, now()), now()) + make_interval(days => g.amount) where id = me;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    b := public._vip_bonus(g.amount) * 4;
    if b > 0 then
      update public.wallets set cyan = cyan + b, updated_at = now() where uid = me;
      insert into public.gem_ledger (uid, kind, delta, reason, ref) values (me, $q$cyan$q$, b, $q$bono por VIP regalado$q$, $q$gift:$q$ || g.id);
    end if;
  end if;
  return jsonb_build_object($q$ok$q$, true, $q$kind$q$, g.kind, $q$amount$q$, g.amount, $q$item$q$, g.item);
end $fn$;
revoke all on function public.pgift_claim(uuid) from public, anon;
grant execute on function public.pgift_claim(uuid) to authenticated;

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
