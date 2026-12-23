-- Capítulos programados + adelanto VIP (24 h antes). Lo esconde el servidor: quien no puede verlo no recibe ni el texto.
alter table public.chapters
  add column if not exists release_at timestamptz,
  add column if not exists vip_early boolean not null default true;
alter table public.chapter_published
  add column if not exists public_at timestamptz,
  add column if not exists vip_early boolean not null default true;

-- ¿Quien mira tiene VIP vigente (o es Owner)?
create or replace function public.viewer_vip() returns boolean
language sql stable security definer set search_path = public as $fn$
  select coalesce((select p.role = $q$OWNER$q$ or (p.vip_until is not null and p.vip_until > now())
                   from public.profiles p where p.id = auth.uid()), false)
$fn$;

-- Un libro es público cuando ya tiene al menos un capítulo estrenado
create or replace function public.story_public(sid uuid) returns boolean
language sql stable security definer set search_path = public as $fn$
  select exists (select 1 from public.stories s
                 where s.id = sid
                   and not s.private
                   and exists (select 1 from public.chapter_published p
                               where p.story_id = s.id and (p.public_at is null or p.public_at <= now()))
                   and not exists (select 1 from public.takedowns t where t.story_id = s.id)
                   and (not s.mature or public.viewer_adult()))
$fn$;

-- Quién lee qué: estrenado para todos; o adelanto de 24 h para VIP si la autoría no lo restringió
drop policy if exists cp_sel on public.chapter_published;
create policy cp_sel on public.chapter_published for select using (
  public.story_owner(story_id) = auth.uid()
  or (not public.story_private(story_id) and (
        (public.story_public(story_id) and (
            public_at is null
            or public_at <= now()
            or (vip_early and public_at - $q$24 hours$q$::interval <= now() and public.viewer_vip())))
        or public.in_scope(public.story_comm(story_id)))));

-- Al aprobar se copia también la fecha de estreno y si los VIP pueden adelantarse
create or replace function public.publish_chapter() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if new.status = $q$approved$q$ then
    insert into public.chapter_published (chapter_id, story_id, position, title, text, cover, music, kind, public_at, vip_early)
    values (new.id, new.story_id, new.position, new.title, new.text, new.cover, new.music, new.kind, new.release_at, new.vip_early)
    on conflict (chapter_id) do update set position = excluded.position, title = excluded.title, text = excluded.text,
      cover = excluded.cover, music = excluded.music, kind = excluded.kind, public_at = excluded.public_at,
      vip_early = excluded.vip_early, published_at = now();
  end if;
  return new;
end $fn$;
