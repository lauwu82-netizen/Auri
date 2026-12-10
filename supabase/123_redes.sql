-- =====================================================================
-- AURI · Redes (parte 1) · base de datos
-- Ejecutar DESPUÉS de 122_mbti_estadisticas.sql, en una consulta nueva del SQL Editor.
--
-- Las "redes" de un libro son opcionales: la autoría las activa y publica, capítulo a capítulo, lo que sus personajes
-- subirían a una red social (hecho a mano, sin IA).
--  · redes_books: un interruptor por libro (si está activo, quien lee ve el botón "Redes" al final de cada capítulo).
--  · redes_chars: los personajes con perfil (nombre, @usuario, bio, foto). Máximo 12 por libro.
--  · redes_posts: las publicaciones (personaje, texto, foto opcional, fecha dentro de la historia y capítulo en el que
--    aparecen). Máximo 300 por libro.
-- Quien lee puede ver solo lo de libros que ya son públicos (misma regla que los capítulos). Escribir: solo la autoría del libro.
-- Las fotos son enlaces de nuestro Storage (https), nunca imágenes incrustadas.
-- =====================================================================

create table if not exists public.redes_books (
  story_id uuid primary key references public.stories(id) on delete cascade,
  enabled boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.redes_chars (
  id uuid primary key default gen_random_uuid(),
  story_id uuid not null references public.stories(id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 40),
  handle text not null check (handle ~ '^[a-z0-9_.]{2,24}$'),
  bio text not null default '' check (length(bio) <= 200),
  avatar text not null default '' check (avatar = '' or (length(avatar) <= 600 and avatar ~ '^https://')),
  surname text not null default '' check (length(surname) <= 40),
  pos int not null default 0,
  created_at timestamptz not null default now(),
  unique (story_id, handle)
);
create index if not exists rch_story_idx on public.redes_chars(story_id, pos);

create table if not exists public.redes_posts (
  id uuid primary key default gen_random_uuid(),
  story_id uuid not null references public.stories(id) on delete cascade,
  char_id uuid not null references public.redes_chars(id) on delete cascade,
  chapter int not null check (chapter between 1 and 9999),               -- número del capítulo en el que aparece
  body text not null default '' check (length(body) <= 600),
  image text not null default '' check (image = '' or (length(image) <= 600 and image ~ '^https://')),
  when_txt text not null default '' check (length(when_txt) <= 30),      -- fecha dentro de la historia, escrita libre ("14 mar · 22:40")
  likes int not null default 0 check (likes between 0 and 9999999),
  pos int not null default 0,
  created_at timestamptz not null default now(),
  check (body <> '' or image <> '')
);
create index if not exists rps_story_idx on public.redes_posts(story_id, chapter, pos);

-- límites y coherencia: el personaje debe ser del mismo libro
create or replace function public.redes_guard() returns trigger language plpgsql as $fn$
begin
  if tg_table_name = 'redes_chars' and tg_op = 'INSERT' and (select count(*) from public.redes_chars where story_id = new.story_id) >= 12 then
    raise exception 'Máximo 12 personajes por libro';
  end if;
  if tg_table_name = 'redes_posts' then
    if not exists (select 1 from public.redes_chars c where c.id = new.char_id and c.story_id = new.story_id) then
      raise exception 'Personaje no válido';
    end if;
    if tg_op = 'INSERT' and (select count(*) from public.redes_posts where story_id = new.story_id) >= 300 then
      raise exception 'Máximo 300 publicaciones por libro';
    end if;
  end if;
  return new;
end $fn$;
drop trigger if exists redes_chars_guard on public.redes_chars;
create trigger redes_chars_guard before insert on public.redes_chars for each row execute function public.redes_guard();
drop trigger if exists redes_posts_guard on public.redes_posts;
create trigger redes_posts_guard before insert or update on public.redes_posts for each row execute function public.redes_guard();

-- seguridad
alter table public.redes_books enable row level security;
alter table public.redes_chars enable row level security;
alter table public.redes_posts enable row level security;

do $do$
declare t text;
begin
  foreach t in array array['redes_books','redes_chars','redes_posts'] loop
    execute format('drop policy if exists %I on public.%I', t || '_sel', t);
    execute format('create policy %I on public.%I for select using (public.story_public(story_id) or public.story_owner(story_id) = auth.uid())', t || '_sel', t);
    execute format('drop policy if exists %I on public.%I', t || '_ins', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.story_owner(story_id) = auth.uid() and not public.active_ban(auth.uid()))', t || '_ins', t);
    execute format('drop policy if exists %I on public.%I', t || '_upd', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.story_owner(story_id) = auth.uid()) with check (public.story_owner(story_id) = auth.uid())', t || '_upd', t);
    execute format('drop policy if exists %I on public.%I', t || '_del', t);
    execute format('create policy %I on public.%I for delete to authenticated using (public.story_owner(story_id) = auth.uid())', t || '_del', t);
  end loop;
end $do$;
