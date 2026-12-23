-- Avisos de capitulos programados, desde el servidor (no dependen de que la autora tenga la app abierta):
--  1) 24 h antes del estreno:  «Mañana sale el capitulo X de Y. Si eres VIP, ya puedes leerlo.»  (sin la frase VIP si la autora lo bloqueo para VIP)
--  2) Al llegar la hora:       aviso normal de capitulo nuevo.
-- Le llega a quien tiene la obra en la biblioteca o con los avisos activados (campana), menos a quien bloqueo o silencio a la autora.
-- Corre cada 5 minutos con pg_cron.  IMPORTANTE: si el paso de pg_cron falla, activa la extension en Supabase:
--   Database > Extensions > pg_cron > Enable   y vuelve a correr este SQL.

alter table public.chapter_published
  add column if not exists notified_pre boolean not null default false,
  add column if not exists notified_rel boolean not null default false;

-- Lo que ya salio (o ya estaba programado) antes de este SQL no se avisa de nuevo.
update public.chapter_published set notified_rel = true where public_at is not null and public_at <= now();
update public.chapter_published set notified_pre = true where public_at is not null and public_at <= now() + $q$24 hours$q$::interval;

-- Si la autora cambia la fecha de estreno, se vuelve a avisar con la fecha nueva.
create or replace function public.chp_reset_notices() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if new.public_at is distinct from old.public_at then
    new.notified_pre := false; new.notified_rel := false;
  end if;
  return new;
end $fn$;
drop trigger if exists trg_chp_reset_notices on public.chapter_published;
create trigger trg_chp_reset_notices before update on public.chapter_published
  for each row execute function public.chp_reset_notices();

create or replace function public._release_targets(p_story uuid, p_owner uuid) returns setof uuid
language sql stable security definer set search_path = public as $fn$
  select u from (
    select user_id as u from public.subscriptions where story_id = p_story
    union select user_id from public.library where story_id = p_story
  ) t
  where u <> p_owner
    and not exists (select 1 from public.blocks b where b.blocker = t.u and b.blocked = p_owner)
$fn$;
revoke all on function public._release_targets(uuid, uuid) from public, anon, authenticated;

create or replace function public.release_notices() returns void
language plpgsql security definer set search_path = public as $fn$
declare r record;
begin
  -- 1) aviso previo (faltan 24 h o menos)
  for r in
    select p.chapter_id, p.story_id, p.title, p.vip_early, s.title as stitle, s.owner,
           $q$#/story/story-$q$ || (($q$x$q$ || right(replace(s.id::text, $q$-$q$, $q$$q$), 12))::bit(48)::bigint)::text as href
    from public.chapter_published p join public.stories s on s.id = p.story_id
    where p.public_at is not null and not p.notified_pre
      and p.public_at > now() and p.public_at <= now() + $q$24 hours$q$::interval
      and p.public_at > p.published_at + $q$1 minute$q$::interval
  loop
    update public.chapter_published set notified_pre = true where chapter_id = r.chapter_id;
    insert into public.notifications (user_id, type, from_user, story_id, chap, extra, xv, href)
    select t, $q$sys$q$, r.owner, r.story_id, $q$$q$,
           case when r.vip_early then $q$Mañana sale el capítulo «{c}» de «{s}». Si eres VIP, ya puedes leerlo.$q$
                else $q$Mañana sale el capítulo «{c}» de «{s}».$q$ end,
           jsonb_build_object($q$c$q$, r.title, $q$s$q$, r.stitle), r.href
    from public._release_targets(r.story_id, r.owner) t;
  end loop;

  -- 2) llego la hora del estreno
  for r in
    select p.chapter_id, p.story_id, p.position, p.title, s.owner
    from public.chapter_published p join public.stories s on s.id = p.story_id
    where p.public_at is not null and not p.notified_rel and p.public_at <= now()
      and p.public_at > p.published_at + $q$1 minute$q$::interval
  loop
    update public.chapter_published set notified_rel = true, notified_pre = true where chapter_id = r.chapter_id;
    insert into public.notifications (user_id, type, from_user, story_id, chap, extra)
    select t, $q$chapter$q$, r.owner, r.story_id, r.title, (r.position + 1)::text
    from public._release_targets(r.story_id, r.owner) t;
  end loop;
end $fn$;
revoke all on function public.release_notices() from public, anon, authenticated;

-- Programacion cada 5 minutos
create extension if not exists pg_cron;
do $do$
begin
  perform cron.unschedule($q$auri_release_notices$q$) where exists (select 1 from cron.job where jobname = $q$auri_release_notices$q$);
  perform cron.schedule($q$auri_release_notices$q$, $q$*/5 * * * *$q$, $q$select public.release_notices()$q$);
end $do$;
