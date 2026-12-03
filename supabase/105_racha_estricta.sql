-- Racha estricta: si te saltas un dia, la racha se reinicia (antes habia 1 dia de gracia).
-- Solo vuelve a definir las dos funciones de recompensas diarias.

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
    $q$streak$q$, case when d.uid is null or d.last_day is null or today - d.last_day > 1 then 0 else d.streak end,
    $q$next_kind$q$, case when ((case when d.uid is null or d.last_day is null or today - d.last_day > 1 then 0 else d.streak end) + 1) % 2 = 1 then $q$gems$q$ else $q$xp$q$ end,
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
  st := case when d.last_day is not null and today - d.last_day <= 1 then d.streak + 1 else 1 end;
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
