-- Recorrido de bienvenida de Auri.
-- Guarda en que paso va cada cuenta. Al terminar (o saltar) entrega el regalo de fundador si la ventana esta abierta.
-- Solo quien termina el recorrido completo recibe ademas 6 gemas moradas (una sola vez).
-- Pegar COMPLETO en el editor SQL de Supabase (con el traductor de Safari apagado) y ejecutar.

create table if not exists public.tour_progress (
  uid uuid primary key references public.profiles(id) on delete cascade,
  step int not null default 0,
  done boolean not null default false,
  skipped boolean not null default false,
  bonus boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table public.tour_progress enable row level security;
-- sin politicas: solo se toca por las funciones de abajo

create or replace function public.tour_status() returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); r public.tour_progress;
begin
  if me is null then return jsonb_build_object($q$done$q$, true, $q$step$q$, 0); end if;
  select * into r from public.tour_progress where uid = me;
  if not found then return jsonb_build_object($q$done$q$, false, $q$step$q$, 0, $q$skipped$q$, false); end if;
  return jsonb_build_object($q$done$q$, r.done, $q$step$q$, r.step, $q$skipped$q$, r.skipped);
end $fn$;
revoke all on function public.tour_status() from public, anon;
grant execute on function public.tour_status() to authenticated;

create or replace function public.tour_step(p_step int) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid();
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  insert into public.tour_progress (uid, step) values (me, greatest(0, least(coalesce(p_step, 0), 20)))
  on conflict (uid) do update set step = greatest(0, least(coalesce(p_step, 0), 20)), updated_at = now() where not public.tour_progress.done;
  return jsonb_build_object($q$ok$q$, true);
end $fn$;
revoke all on function public.tour_step(int) from public, anon;
grant execute on function public.tour_step(int) to authenticated;

create or replace function public.tour_finish(p_skipped boolean) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); r public.tour_progress; w public.founder_window; has boolean; gift boolean := false; gems int := 0;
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

  update public.tour_progress
     set done = true, skipped = coalesce(p_skipped, false), bonus = (gems > 0) or bonus, step = 0, updated_at = now()
   where uid = me;
  return jsonb_build_object($q$ok$q$, true, $q$gift$q$, gift, $q$purple$q$, gems);
end $fn$;
revoke all on function public.tour_finish(boolean) from public, anon;
grant execute on function public.tour_finish(boolean) to authenticated;

-- El aviso de bienvenida ya no dice que el regalo esta puesto: ahora llega al terminar el recorrido
create or replace function public._beta_welcome(target uuid, ow uuid, own text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  insert into public.notifications (user_id, type, from_user, extra)
  values (target, $q$sys$q$, ow, $q$¡Felicidades, eres parte de la beta de Auri! Haz el recorrido de bienvenida (o salta el recorrido) y recibirás tu regalo de fundador: la insignia de Fundador, el chat Retro 2000 y tres marcos de perfil (Orquídea, Luna plateada y Cinta Origin), tuyos para siempre.$q$);
  insert into public.notifications (user_id, type, from_user, extra, xv, href)
  values (target, $q$sys$q$, ow,
          $q$Si encuentras un fallo, toca el botón de reportar un error en Inicio o en tu perfil, o escríbele un mensaje a @{u}. ¡Gracias por ayudarnos a mejorar!$q$,
          jsonb_build_object($q$u$q$, coalesce(own, $q$auri$q$)),
          case when ow is null then null else $q$#/user/$q$ || replace(replace($q$u-$q$ || ow::text || $q$@cloud.auri$q$, $q$@$q$, $q$%40$q$), $q$:$q$, $q$%3A$q$) end);
end $fn$;
revoke all on function public._beta_welcome(uuid, uuid, text) from public, anon, authenticated;
