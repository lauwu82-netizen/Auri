-- Auri · el regalo de fundador ahora incluye los tres marcos del set Fundador
-- (Orquídea, Luna plateada y Cinta Origin), ademas de la insignia y el chat Retro 2000.
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run.

create or replace function public.founder_claim() returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); w public.founder_window; has boolean;
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  select * into w from public.founder_window where id = 1;
  if not found or current_date < w.starts then raise exception $q$El regalo de fundador todavia no esta disponible$q$; end if;
  if current_date > w.ends then raise exception $q$El regalo de fundador ya termino$q$; end if;
  select $q$badge:fundador$q$ = any(items) into has from public.profiles where id = me;
  if coalesce(has, false) then raise exception $q$Ya reclamaste este regalo$q$; end if;
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set items = (select array_agg(distinct x) from unnest(items || array[$q$badge:fundador$q$, $q$skin:retro$q$, $q$cq:orquidea$q$, $q$cq:luna$q$, $q$cq:origen$q$]) x) where id = me;
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
  return jsonb_build_object($q$ok$q$, true);
end $fn$;
revoke all on function public.founder_claim() from public, anon;
grant execute on function public.founder_claim() to authenticated;

-- Quien ya reclamo el regalo recibe los marcos que le faltan
do $do$
begin
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles
     set items = (select array_agg(distinct x) from unnest(items || array[$q$cq:orquidea$q$, $q$cq:luna$q$, $q$cq:origen$q$]) x)
   where $q$badge:fundador$q$ = any(items);
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
end $do$;

-- Texto del aviso de bienvenida (se manda el dia de la apertura con send_beta_welcome)
create or replace function public._beta_welcome(target uuid, ow uuid, own text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  insert into public.notifications (user_id, type, from_user, extra)
  values (target, $q$sys$q$, ow, $q$¡Felicidades, eres parte de la beta de Auri! Ya tienes tu insignia de Fundador, el chat Retro 2000 y tres marcos de perfil (Orquídea, Luna plateada y Cinta Origin), tuyos para siempre.$q$);
  insert into public.notifications (user_id, type, from_user, extra, xv, href)
  values (target, $q$sys$q$, ow,
          $q$Si encuentras un fallo, toca el botón de reportar un error en Inicio o en tu perfil, o escríbele un mensaje a @{u}. ¡Gracias por ayudarnos a mejorar!$q$,
          jsonb_build_object($q$u$q$, coalesce(own, $q$auri$q$)),
          case when ow is null then null else $q$#/user/$q$ || replace(replace($q$u-$q$ || ow::text || $q$@cloud.auri$q$, $q$@$q$, $q$%40$q$), $q$:$q$, $q$%3A$q$) end);
end $fn$;
revoke all on function public._beta_welcome(uuid, uuid, text) from public, anon, authenticated;
