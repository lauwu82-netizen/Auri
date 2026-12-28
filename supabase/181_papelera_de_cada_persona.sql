-- 181 · Papelera de cada persona: ver y restaurar sus propias historias borradas (últimos 30 días)
-- Depende de 180. No toca ninguna historia existente.

-- el trabajo de restaurar queda en una función interna (nadie la llama desde la app)
create or replace function public._trash_restore(p_story uuid)
returns jsonb
language plpgsql security definer set search_path = public as
$fn$
declare s jsonb; nc int := 0; np int := 0;
begin
  select data into s from public.trash_rows where tbl = $q$stories$q$ and story_id = p_story order by deleted_at desc limit 1;
  if s is null then return jsonb_build_object($q$ok$q$, false, $q$motivo$q$, $q$no está en la papelera$q$); end if;
  if exists (select 1 from public.stories where id = p_story) then return jsonb_build_object($q$ok$q$, false, $q$motivo$q$, $q$esa historia ya existe$q$); end if;
  if not exists (select 1 from public.profiles p where p.id = (s->>$q$owner$q$)::uuid) then return jsonb_build_object($q$ok$q$, false, $q$motivo$q$, $q$la cuenta ya no existe$q$); end if;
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

-- la versión de la Owner (180) ahora usa la función interna
create or replace function public.trash_restore_story(p_story uuid)
returns jsonb
language plpgsql security definer set search_path = public as
$fn$
begin
  if not (public.is_owner() or auth.uid() is null) then raise exception $q$Solo la Owner$q$; end if;
  return public._trash_restore(p_story);
end
$fn$;

-- lo que cada persona ve: solo SUS historias borradas que ya no existen
create or replace function public.trash_my_list()
returns table(story_id uuid, title text, capitulos bigint, borrada timestamptz)
language sql stable security definer set search_path = public as
$fn$
  select s.story_id, s.data->>$q$title$q$,
         (select count(distinct c.row_id) from public.trash_rows c where c.tbl = $q$chapters$q$ and c.story_id = s.story_id),
         s.deleted_at
  from (select distinct on (story_id) story_id, data, deleted_at from public.trash_rows where tbl = $q$stories$q$ order by story_id, deleted_at desc) s
  where auth.uid() is not null
    and (s.data->>$q$owner$q$)::uuid = auth.uid()
    and not exists (select 1 from public.stories x where x.id = s.story_id)
  order by s.deleted_at desc
$fn$;

create or replace function public.trash_my_restore(p_story uuid)
returns jsonb
language plpgsql security definer set search_path = public as
$fn$
begin
  if auth.uid() is null then raise exception $q$Inicia sesión$q$; end if;
  if not exists (select 1 from public.trash_rows where tbl = $q$stories$q$ and story_id = p_story and (data->>$q$owner$q$)::uuid = auth.uid()) then
    return jsonb_build_object($q$ok$q$, false, $q$motivo$q$, $q$no está en tu papelera$q$);
  end if;
  return public._trash_restore(p_story);
end
$fn$;

revoke all on function public._trash_restore(uuid) from public, anon, authenticated;
revoke all on function public.trash_my_list() from public, anon, authenticated;
revoke all on function public.trash_my_restore(uuid) from public, anon, authenticated;
revoke all on function public.trash_restore_story(uuid) from public, anon, authenticated;
grant execute on function public.trash_my_list() to authenticated;
grant execute on function public.trash_my_restore(uuid) to authenticated;
grant execute on function public.trash_restore_story(uuid) to authenticated;
