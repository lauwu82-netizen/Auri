-- Racha: al dia 25 (y cada 25) te llega un cosmetico de lectura al azar que aun no tengas.
-- VIP: cada 3 dias de racha recibe 35 AuriCoins.
-- Vuelve a definir daily_claim (la version de 105 + estas dos recompensas).
create or replace function public.daily_claim(p_premium boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); today date := (now() at time zone $q$utc$q$)::date; d public.daily_rewards; vip boolean; open_ boolean;
        s public.pass_seasons; st int; pq int := 0; got_xp int := 0; its text[]; spr text; skin text; coins_ int := 0;
        pool text[] := array[
          $q$rbg:estrellada$q$, $q$rbg:atardecer$q$, $q$rbg:acuarela$q$, $q$rbg:jardin$q$, $q$rbg:otono$q$, $q$rbg:oceano$q$,
          $q$rbg:lavanda$q$, $q$rbg:menta$q$, $q$rbg:cielo$q$, $q$rbg:durazno$q$,
          $q$rib:hilodorado$q$, $q$rib:doblecinta$q$, $q$rib:lazo$q$, $q$rib:pastel$q$, $q$rib:pinza$q$,
          $q$prog:puntitos$q$, $q$prog:luna$q$, $q$prog:estrella$q$, $q$prog:rayas$q$, $q$prog:onda$q$, $q$prog:huellitas$q$, $q$prog:arcoiris$q$, $q$prog:cometa$q$,
          $q$hl:nube$q$, $q$hl:punta$q$, $q$hl:arcoiris$q$, $q$hl:estrellas$q$, $q$hl:fluido$q$,
          $q$sep:flor$q$, $q$sep:rombos$q$, $q$sep:ramita$q$, $q$sep:sol$q$, $q$sep:sakura$q$, $q$sep:libro$q$, $q$sep:corona$q$, $q$sep:taza$q$,
          $q$amb:stars$q$, $q$amb:fireflies$q$, $q$amb:petals$q$];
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
  if st % 25 = 0 then                                       -- cosmetico de lectura al azar (si ya los tiene todos: 3 gemas moradas)
    select items into its from public.profiles where id = me for update;
    select k into skin from unnest(pool) k where not (k = any(coalesce(its, array[]::text[]))) order by random() limit 1;
    if skin is null then pq := pq + 12;
    else
      perform set_config($q$auri.bypass$q$, $q$1$q$, true);
      update public.profiles set items = array_append(coalesce(items, array[]::text[]), skin) where id = me;
      perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    end if;
  end if;
  if st % 3 = 0 then                                        -- VIP: 35 AuriCoins cada 3 dias de racha
    select (vip_until is not null and vip_until > now()) or public.is_owner() into vip from public.profiles where id = me;
    if coalesce(vip, false) then
      coins_ := 35;
      update public.wallets set coins = coins + coins_, updated_at = now() where uid = me;
      insert into public.coin_ledger (uid, delta, reason, ref) values (me, coins_, $q$racha VIP$q$, $q$dailyvip:$q$ || today::text);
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
  return jsonb_build_object($q$ok$q$, true, $q$purple_q$q$, pq, $q$xp$q$, got_xp, $q$streak$q$, st, $q$sprite$q$, spr, $q$skin$q$, skin, $q$coins$q$, coins_);
end $fn$;
revoke all on function public.daily_claim(boolean) from public, anon;
grant execute on function public.daily_claim(boolean) to authenticated;
