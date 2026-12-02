-- Recompensas diarias: gratis para todas las cuentas habilitadas (un dia 1/4 de gema morada y al siguiente 10 XP, se alternan) y premium para el VIP (2 gemas cian).
-- Racha: sigue si reclamas dentro de 2 dias (1 dia de gracia). Cada 10 dias de racha: 3 gemas moradas. Cada 15: un sprite al azar.
-- Ademas, comprar VIP regala gemas cian (semanal 10, mensual 20, anual 100); un reembolso las quita.
-- El dia cambia a las 00:00 UTC (igual que las misiones diarias).

create table if not exists public.daily_rewards (
  uid uuid primary key references public.profiles(id) on delete cascade,
  last_day date,
  streak int not null default 0,
  total int not null default 0,
  prem_day date
);
alter table public.daily_rewards enable row level security;
drop policy if exists dr_sel on public.daily_rewards;
create policy dr_sel on public.daily_rewards for select to authenticated using (uid = auth.uid());
revoke insert, update, delete on public.daily_rewards from anon, authenticated;

-- el XP de la recompensa diaria cuenta para el pase (lector y escritor)
alter table public.missions drop constraint if exists missions_kind_check;
alter table public.missions add constraint missions_kind_check check (kind in ($q$daily$q$, $q$season$q$, $q$bonus$q$));
insert into public.missions (id, kind, track, tier, evt, metric, goal, xp, title, tag, sort) values
  ($q$dr_r$q$, $q$bonus$q$, $q$reader$q$, $q$$q$, $q$$q$, $q$count$q$, 1, 10, $q$Recompensa diaria$q$, $q$$q$, 99),
  ($q$dr_w$q$, $q$bonus$q$, $q$writer$q$, $q$$q$, $q$$q$, $q$count$q$, 1, 10, $q$Recompensa diaria$q$, $q$$q$, 99)
on conflict (id) do nothing;

create or replace function public.daily_state() returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); today date := (now() at time zone $q$utc$q$)::date; d public.daily_rewards; vip boolean;
begin
  if me is null then return null; end if;
  select * into d from public.daily_rewards where uid = me;
  select (vip_until is not null and vip_until > now()) or public.is_owner() into vip from public.profiles where id = me;
  return jsonb_build_object(
    $q$free_ready$q$, d.uid is null or d.last_day is distinct from today,
    $q$prem_ready$q$, coalesce(vip, false) and (d.uid is null or d.prem_day is distinct from today),
    $q$vip$q$, coalesce(vip, false),
    $q$streak$q$, case when d.uid is null or d.last_day is null or today - d.last_day > 2 then 0 else d.streak end,
    $q$next_kind$q$, case when ((case when d.uid is null or d.last_day is null or today - d.last_day > 2 then 0 else d.streak end) + 1) % 2 = 1 then $q$gems$q$ else $q$xp$q$ end,
    $q$total$q$, coalesce(d.total, 0));
end $fn$;
revoke all on function public.daily_state() from public, anon;
grant execute on function public.daily_state() to authenticated;

create or replace function public.daily_claim(p_premium boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); today date := (now() at time zone $q$utc$q$)::date; d public.daily_rewards; vip boolean; open_ boolean;
        s public.pass_seasons; st int; pq int := 0; got_xp int := 0; its text[]; spr text;
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  select (role = $q$OWNER$q$ or $q$tester:store$q$ = any(coalesce(items, array[]::text[]))) into open_ from public.profiles where id = me;
  if not coalesce(open_, false) then raise exception $q$Las recompensas todavia no estan abiertas$q$; end if;
  perform public._wallet_ensure(me);
  insert into public.daily_rewards (uid) values (me) on conflict do nothing;
  select * into d from public.daily_rewards where uid = me for update;

  if p_premium then
    select (vip_until is not null and vip_until > now()) or public.is_owner() into vip from public.profiles where id = me;
    if not coalesce(vip, false) then raise exception $q$Necesitas VIP$q$; end if;
    if d.prem_day = today then raise exception $q$Ya reclamaste la recompensa premium hoy$q$; end if;
    update public.wallets set cyan = cyan + 8, updated_at = now() where uid = me;
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (me, $q$cyan$q$, 8, $q$recompensa diaria premium$q$, $q$dailyp:$q$ || today::text);
    update public.daily_rewards set prem_day = today where uid = me;
    return jsonb_build_object($q$ok$q$, true, $q$premium$q$, true, $q$cyan_q$q$, 8);
  end if;

  if d.last_day = today then raise exception $q$Ya reclamaste la recompensa de hoy$q$; end if;
  st := case when d.last_day is not null and today - d.last_day <= 2 then d.streak + 1 else 1 end;
  if st % 2 = 1 then pq := 1; end if;                       -- dias impares: 1/4 de gema morada; dias pares: 10 XP
  if st % 10 = 0 then pq := pq + 12; end if;
  if st % 15 = 0 then
    select items into its from public.profiles where id = me for update;
    spr := public._sprite_roll(coalesce(its, array[]::text[]));
    if spr is null then pq := pq + 12;
    else
      perform set_config($q$auri.bypass$q$, $q$1$q$, true);
      update public.profiles set items = array_append(coalesce(items, array[]::text[]), $q$sprite:$q$ || spr) where id = me;
      perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    end if;
  end if;
  if pq > 0 then
    update public.wallets set purple = purple + pq, updated_at = now() where uid = me;
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (me, $q$purple$q$, pq, $q$recompensa diaria$q$, $q$daily:$q$ || today::text || $q$:$q$ || st::text);
  end if;
  select * into s from public.pass_seasons where today between starts and ends order by starts desc limit 1;
  if st % 2 = 0 and found then
    insert into public.mission_claims (uid, mission_id, period, season, xp) values (me, $q$dr_r$q$, today::text, s.id, 10), (me, $q$dr_w$q$, today::text, s.id, 10) on conflict do nothing;
    got_xp := 10;
  end if;
  update public.daily_rewards set last_day = today, streak = st, total = total + 1 where uid = me;
  return jsonb_build_object($q$ok$q$, true, $q$purple_q$q$, pq, $q$xp$q$, got_xp, $q$streak$q$, st, $q$sprite$q$, spr);
end $fn$;
revoke all on function public.daily_claim(boolean) from public, anon;
grant execute on function public.daily_claim(boolean) to authenticated;

-- Gemas cian de regalo al comprar VIP (en gemas enteras): semanal 10, mensual 20, anual 100
create or replace function public._vip_bonus(p_days int) returns int language sql immutable as $fn$
  select case p_days when 7 then 10 when 30 then 20 when 365 then 100 else 0 end
$fn$;

create or replace function public.pay_credit(p_order text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare p public.payments; b int;
begin
  select * into p from public.payments where order_id = p_order for update;
  if not found then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$no existe$q$); end if;
  if p.status = $q$paid$q$ then return jsonb_build_object($q$ok$q$, true, $q$already$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount); end if;
  if p.status <> $q$created$q$ then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$estado$q$); end if;
  perform public._wallet_ensure(p.uid);
  if p.kind = $q$gemas$q$ then
    update public.wallets set cyan = cyan + p.amount * 4, updated_at = now() where uid = p.uid;
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, p.amount * 4, $q$compra$q$, $q$pay:$q$ || p.order_id);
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
  if p.uid is null then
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
