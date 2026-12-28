-- 180 · Papelera de 30 días y freno de borrados masivos
-- Qué hace:
--  1) Antes de borrarse una historia, un capítulo o un capítulo publicado, guarda una copia completa en public.trash_rows
--     (se conserva 30 días). Sirve aunque el borrado venga de un fallo de la app, de un error mío o de un SQL.
--  2) Rechaza borrar más de 2 historias en una sola operación (el borrado normal es de una en una).
--     Si de verdad hace falta (limpieza tuya a propósito), antes de ese delete se corre:  set local auri.allow_mass_delete = 'on';
--  3) Funciones para ver lo borrado y restaurar una historia con sus capítulos:
--       select * from public.trash_list();                 -- historias en la papelera (solo la Owner)
--       select public.trash_restore_story('ID-DE-LA-HISTORIA');   -- las devuelve con los mismos ids
-- No toca ninguna historia ni capítulo existente.

create table if not exists public.trash_rows (
  id         bigserial primary key,
  tbl        text not null,
  row_id     text,
  story_id   uuid,
  data       jsonb not null,
  deleted_at timestamptz not null default now()
);
create index if not exists trash_rows_story_idx on public.trash_rows(story_id);
create index if not exists trash_rows_when_idx on public.trash_rows(deleted_at);
alter table public.trash_rows enable row level security;
-- sin políticas: nadie la lee desde la app; solo las funciones de abajo (security definer) y el panel de Supabase

create or replace function public.trash_save() returns trigger
language plpgsql security definer set search_path = public as
$fn$
declare j jsonb := to_jsonb(OLD);
begin
  insert into public.trash_rows(tbl, row_id, story_id, data)
  values (
    TG_TABLE_NAME,
    coalesce(j->>$q$chapter_id$q$, j->>$q$id$q$),
    (case when TG_TABLE_NAME = $q$stories$q$ then j->>$q$id$q$ else j->>$q$story_id$q$ end)::uuid,
    j
  );
  delete from public.trash_rows where deleted_at < now() - interval $q$30 days$q$;
  return OLD;
end
$fn$;

drop trigger if exists trash_stories on public.stories;
create trigger trash_stories before delete on public.stories for each row execute function public.trash_save();
drop trigger if exists trash_chapters on public.chapters;
create trigger trash_chapters before delete on public.chapters for each row execute function public.trash_save();
drop trigger if exists trash_chapter_published on public.chapter_published;
create trigger trash_chapter_published before delete on public.chapter_published for each row execute function public.trash_save();

-- freno: más de 2 historias de golpe (cuyas autoras siguen existiendo) no se borran
create or replace function public.stories_mass_guard() returns trigger
language plpgsql security definer set search_path = public as
$fn$
declare n int;
begin
  if coalesce(current_setting('auri.allow_mass_delete', true), '') = 'on' then return null; end if;
  select count(*) into n from old_rows o where exists (select 1 from public.profiles p where p.id = o.owner);
  if n > 2 then
    raise exception $q$Borrado masivo de historias detenido (% historias). Si es a propósito: set local auri.allow_mass_delete = 'on';$q$, n using errcode = 'P0001';
  end if;
  return null;
end
$fn$;

drop trigger if exists stories_mass_guard on public.stories;
create trigger stories_mass_guard after delete on public.stories
  referencing old table as old_rows for each statement execute function public.stories_mass_guard();

-- ver lo que hay en la papelera (solo la Owner)
create or replace function public.trash_list()
returns table(story_id uuid, title text, owner uuid, capitulos bigint, borrada timestamptz)
language plpgsql security definer set search_path = public as
$fn$
begin
  if not (public.is_owner() or auth.uid() is null) then raise exception $q$Solo la Owner$q$; end if;
  return query
    select s.story_id, s.data->>$q$title$q$, (s.data->>$q$owner$q$)::uuid,
           (select count(*) from public.trash_rows c where c.tbl = $q$chapters$q$ and c.story_id = s.story_id),
           s.deleted_at
    from public.trash_rows s where s.tbl = $q$stories$q$ order by s.deleted_at desc;
end
$fn$;

-- restaurar una historia con sus capítulos y los capítulos publicados, con los mismos ids
create or replace function public.trash_restore_story(p_story uuid)
returns jsonb
language plpgsql security definer set search_path = public as
$fn$
declare s jsonb; nc int := 0; np int := 0;
begin
  if not (public.is_owner() or auth.uid() is null) then raise exception $q$Solo la Owner$q$; end if;
  select data into s from public.trash_rows where tbl = $q$stories$q$ and story_id = p_story order by deleted_at desc limit 1;
  if s is null then return jsonb_build_object($q$ok$q$, false, $q$motivo$q$, $q$no está en la papelera$q$); end if;
  if exists (select 1 from public.stories where id = p_story) then return jsonb_build_object($q$ok$q$, false, $q$motivo$q$, $q$esa historia ya existe$q$); end if;
  insert into public.stories select * from jsonb_populate_record(null::public.stories, s);
  insert into public.chapters
    select (jsonb_populate_record(null::public.chapters, c.data)).*
    from (select distinct on (row_id) data from public.trash_rows where tbl = $q$chapters$q$ and story_id = p_story order by row_id, deleted_at desc) c
    on conflict do nothing;
  get diagnostics nc = row_count;
  insert into public.chapter_published
    select (jsonb_populate_record(null::public.chapter_published, c.data)).*
    from (select distinct on (row_id) data from public.trash_rows where tbl = $q$chapter_published$q$ and story_id = p_story order by row_id, deleted_at desc) c
    where exists (select 1 from public.chapters ch where ch.id = (c.data->>$q$chapter_id$q$)::uuid)
    on conflict do nothing;
  get diagnostics np = row_count;
  return jsonb_build_object($q$ok$q$, true, $q$capitulos$q$, nc, $q$publicados$q$, np);
end
$fn$;

revoke all on function public.trash_list() from public, anon, authenticated;
revoke all on function public.trash_restore_story(uuid) from public, anon, authenticated;
grant execute on function public.trash_list() to authenticated;
grant execute on function public.trash_restore_story(uuid) to authenticated;
