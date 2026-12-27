-- Ajustes del recorrido de bienvenida:
-- 1) El regalo de fundador se puede reclamar solo hasta el 28 de febrero de 2027 (desde marzo ya no se entrega).
-- 2) Quien termina el recorrido (no quien lo salta) recibe ademas 50 de experiencia en el pase de lector y 50 en el de escritor,
--    solo si hay una temporada en curso (el pase empieza en febrero). Ademas de las 6 gemas moradas.
-- Pegar COMPLETO en el editor SQL de Supabase (con el traductor de Safari apagado) y ejecutar.

update public.founder_window set ends = $q$2027-02-28$q$::date where id = 1;

create or replace function public.tour_finish(p_skipped boolean) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); r public.tour_progress; w public.founder_window; has boolean; gift boolean := false; gems int := 0; gxp int := 0; sn public.pass_seasons;
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  insert into public.tour_progress (uid) values (me) on conflict (uid) do nothing;
  select * into r from public.tour_progress where uid = me for update;
  if r.done then return jsonb_build_object($q$ok$q$, true, $q$again$q$, true, $q$gift$q$, false, $q$purple$q$, 0); end if;

  -- regalo de fundador (solo mientras la ventana esta abierta y si aun no lo tiene)
  select * into w from public.founder_window where id = 1;
  select $q$badge:fundador$q$ = any(items) into has from public.profiles where id = me;
  if w.starts is not null and current_date >= w.starts and current_date <= w.ends and not coalesce(has, false) then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set items = (select array_agg(distinct x) from unnest(items || array[$q$badge:fundador$q$, $q$skin:retro$q$, $q$cq:orquidea$q$, $q$cq:luna$q$, $q$cq:origen$q$]) x) where id = me;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    gift := true;
  end if;

  -- extra: solo si termino el recorrido (no si lo salto)
  if not coalesce(p_skipped, false) and not r.bonus then
    gems := 6;
    insert into public.wallets (uid, purple) values (me, gems)
    on conflict (uid) do update set purple = public.wallets.purple + gems, updated_at = now();
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (me, $q$purple$q$, gems, $q$recorrido de bienvenida$q$, $q$tour:$q$ || me::text);
  end if;

  -- experiencia del pase: solo si termino y hay una temporada en curso (el pase empieza en febrero)
  if not coalesce(p_skipped, false) and not r.bonus then
    select * into sn from public.pass_seasons where current_date between starts and ends order by starts desc limit 1;
    if found then
      insert into public.mission_claims (uid, mission_id, period, season, xp)
      values (me, $q$dr_r$q$, $q$tour$q$, sn.id, 50), (me, $q$dr_w$q$, $q$tour$q$, sn.id, 50) on conflict do nothing;
      gxp := 50;
    end if;
  end if;

  update public.tour_progress
     set done = true, skipped = coalesce(p_skipped, false), bonus = (gems > 0) or bonus, step = 0, updated_at = now()
   where uid = me;
  return jsonb_build_object($q$ok$q$, true, $q$gift$q$, gift, $q$purple$q$, gems, $q$xp$q$, gxp);
end $fn$;
revoke all on function public.tour_finish(boolean) from public, anon;
grant execute on function public.tour_finish(boolean) to authenticated;

