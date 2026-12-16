-- 142 · Proteger la marca +18 (arreglo urgente)
-- Problema: al actualizar guard_story en el SQL 32 (visitas) se perdió la protección del 22, y quien tiene permiso de equipo
-- podía quitar +18 y la obra se veía para todas las edades.
-- Ahora: 1) la autoría NO puede quitar +18 de una obra con capítulos publicados (la marca se conserva);
--        2) si el equipo o la Owner la quitan, los capítulos publicados se ocultan y vuelven a revisión con IA;
--           cuando la IA los apruebe, se vuelven a publicar con la nueva marca.
create or replace function public.guard_story() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if coalesce(current_setting('auri.vw', true), '') = '1' then new.updated_at := old.updated_at;   -- sumar una visita no cuenta como editar el libro
  else new.updated_at := now(); new.views := old.views; end if;
  if auth.uid() is not null and auth.uid() <> old.owner and not public.is_owner() then
    if new.owner is distinct from old.owner or new.title is distinct from old.title
       or new.synopsis is distinct from old.synopsis or new.cover is distinct from old.cover
       or new.community is distinct from old.community then
      raise exception 'Solo la autoría puede editar la historia';
    end if;
  end if;
  if new.owner is distinct from old.owner then raise exception 'No se puede cambiar la autoría'; end if;
  if old.mature and not new.mature and auth.uid() is not null
     and exists (select 1 from public.chapters c where c.story_id = old.id and c.status = 'approved') then
    if not public.is_staff() then
      new.mature := true;                                     -- la autoría no puede quitarlo sola: se conserva
    else
      delete from public.chapter_published where story_id = old.id;                                  -- se oculta ya, para todas las edades
      update public.chapters set status = 'pending', reason = '' where story_id = old.id and status = 'approved';   -- vuelve a revisión con IA
    end if;
  end if;
  return new;
end $fn$;
