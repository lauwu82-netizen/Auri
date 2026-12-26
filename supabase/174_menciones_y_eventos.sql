-- Auri · chat de moderadores: menciones (@) y eventos con asistencia
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run (despues de la 172 y la 173).

-- ===== 1) Canal nuevo: Eventos =====
insert into public.mod_channels (id, name, pos, owner_only) values ($q$eventos$q$, $q$Eventos$q$, 6, true) on conflict (id) do nothing;

-- ===== 2) Menciones =====
create table if not exists public.mod_mentions (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.mod_messages(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  by_user uuid references public.profiles(id) on delete set null,
  channel text not null references public.mod_channels(id),
  by_owner boolean not null default false,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (message_id, user_id)
);
create index if not exists mod_mentions_user_idx on public.mod_mentions (user_id, read_at);
alter table public.mod_mentions enable row level security;
drop policy if exists modmen_own on public.mod_mentions;
create policy modmen_own on public.mod_mentions for select to authenticated using (user_id = auth.uid() and public._is_staff());
-- (sin politicas de escritura: se escribe con mod_post y mod_mention_read)

-- Marcar menciones como vistas
create or replace function public.mod_mention_read(p_ids uuid[]) returns void
language sql security definer set search_path = public as $fn$
  update public.mod_mentions set read_at = now()
  where user_id = auth.uid() and read_at is null and message_id = any(coalesce(p_ids, array[]::uuid[]))
$fn$;
revoke all on function public.mod_mention_read(uuid[]) from public, anon;
grant execute on function public.mod_mention_read(uuid[]) to authenticated;

-- Publicar mensaje: ahora acepta a quienes se menciona (hasta 10, solo del equipo)
drop function if exists public.mod_post(text, text, text, text, jsonb, text, uuid);
create or replace function public.mod_post(p_channel text, p_body text, p_kind text, p_ref text, p_card jsonb, p_img text, p_reply uuid default null, p_mentions uuid[] default null) returns uuid
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); nid uuid; hr text; rc text; owner_me boolean; nm text; tg record;
begin
  if me is null or p_channel = $q$eventos$q$ or not public._mod_can_write(p_channel) then raise exception $q$No puedes escribir en este canal$q$; end if;
  p_body := btrim(coalesce(p_body, $q$$q$)); p_kind := coalesce(p_kind, $q$text$q$); p_ref := coalesce(p_ref, $q$$q$);
  if p_kind not in ($q$text$q$, $q$image$q$, $q$book$q$, $q$report$q$) then raise exception $q$Tipo de mensaje no válido$q$; end if;
  if p_kind = $q$text$q$ and p_body = $q$$q$ then raise exception $q$Escribe algo$q$; end if;
  if p_kind = $q$image$q$ and (p_img is null or p_img not like me::text || $q$/%$q$) then raise exception $q$Imagen no válida$q$; end if;
  if p_kind in ($q$book$q$, $q$report$q$) then
    if p_ref = $q$$q$ or p_card is null then raise exception $q$Falta la tarjeta$q$; end if;
    hr := p_card->>$q$href$q$;
    if hr is null or hr !~ $q$^#/(moderation|story)/?[A-Za-z0-9_./%@-]*$$q$ then raise exception $q$Enlace no válido$q$; end if;
    p_card := jsonb_build_object($q$title$q$, left(coalesce(p_card->>$q$title$q$, $q$$q$), 140), $q$sub$q$, left(coalesce(p_card->>$q$sub$q$, $q$$q$), 200), $q$href$q$, hr);
  else
    p_card := null;
  end if;
  if p_reply is not null then
    select channel into rc from public.mod_messages where id = p_reply;
    if rc is distinct from p_channel then p_reply := null; end if;
  end if;
  insert into public.mod_messages (channel, user_id, body, kind, ref, card, img, reply_to)
  values (p_channel, me, left(p_body, 2000), p_kind, left(p_ref, 200), p_card, case when p_kind = $q$image$q$ then p_img else null end, p_reply)
  returning id into nid;
  insert into public.mod_chat_reads (user_id, channel, last_read) values (me, p_channel, now())
  on conflict (user_id, channel) do update set last_read = now();
  -- menciones
  if p_mentions is not null and array_length(p_mentions, 1) > 0 then
    owner_me := public._is_owner();
    select case when owner_me then $q$Owner$q$ else coalesce(name, username, $q$Alguien$q$) end into nm from public.profiles where id = me;
    for tg in select id from public.profiles where id = any(p_mentions[1:10]) and id <> me and role in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$) loop
      insert into public.mod_mentions (message_id, user_id, by_user, channel, by_owner) values (nid, tg.id, me, p_channel, owner_me) on conflict do nothing;
      insert into public.notifications (user_id, type, from_user, extra, xv, href)
      values (tg.id, $q$sys$q$, me, $q${n} te ha mencionado en el chat de moderadores$q$, jsonb_build_object($q$n$q$, nm), $q$#/modchat/$q$ || p_channel);
    end loop;
  end if;
  return nid;
end $fn$;
revoke all on function public.mod_post(text, text, text, text, jsonb, text, uuid, uuid[]) from public, anon;
grant execute on function public.mod_post(text, text, text, text, jsonb, text, uuid, uuid[]) to authenticated;

-- ===== 3) Eventos =====
create table if not exists public.mod_events (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 1 and 120),
  body text not null default $q$$q$ check (char_length(body) <= 1500),
  img text,
  starts_at timestamptz not null,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create table if not exists public.mod_event_rsvps (
  event_id uuid not null references public.mod_events(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  answer text not null check (answer in ($q$yes$q$, $q$maybe$q$, $q$no$q$)),
  updated_at timestamptz not null default now(),
  primary key (event_id, user_id)
);
alter table public.mod_events enable row level security;
alter table public.mod_event_rsvps enable row level security;
drop policy if exists modev_read on public.mod_events;
create policy modev_read on public.mod_events for select to authenticated using (public._is_staff());
drop policy if exists modrsvp_read on public.mod_event_rsvps;
create policy modrsvp_read on public.mod_event_rsvps for select to authenticated using (public._is_staff());
-- (sin politicas de escritura: se escribe con las funciones de abajo)

create or replace function public._is_owner_or_admin() returns boolean
language sql stable security definer set search_path = public as $fn$
  select exists (select 1 from public.profiles where id = auth.uid() and role in ($q$OWNER$q$, $q$ADMIN$q$))
$fn$;
revoke all on function public._is_owner_or_admin() from public, anon;
grant execute on function public._is_owner_or_admin() to authenticated;

-- Crear un evento (solo la Owner y administradores). Avisa a todo el equipo.
create or replace function public.mod_event_create(p_title text, p_body text, p_img text, p_starts timestamptz) returns uuid
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); nid uuid;
begin
  if me is null or not public._is_owner_or_admin() then raise exception $q$Solo la Owner y los administradores pueden crear eventos$q$; end if;
  p_title := btrim(coalesce(p_title, $q$$q$)); p_body := btrim(coalesce(p_body, $q$$q$));
  if p_title = $q$$q$ then raise exception $q$Escribe un título$q$; end if;
  if p_starts is null then raise exception $q$Elige la fecha y la hora$q$; end if;
  if p_img is not null and p_img <> $q$$q$ and p_img not like me::text || $q$/%$q$ then raise exception $q$Imagen no válida$q$; end if;
  insert into public.mod_events (title, body, img, starts_at, created_by)
  values (left(p_title, 120), left(p_body, 1500), nullif(p_img, $q$$q$), p_starts, me) returning id into nid;
  insert into public.notifications (user_id, type, from_user, extra, xv, href)
  select p.id, $q$sys$q$, me, $q$Nuevo evento del equipo: {t}$q$, jsonb_build_object($q$t$q$, left(p_title, 80)), $q$#/modchat/eventos$q$
  from public.profiles p where p.role in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$) and p.id <> me;
  return nid;
end $fn$;
revoke all on function public.mod_event_create(text, text, text, timestamptz) from public, anon;
grant execute on function public.mod_event_create(text, text, text, timestamptz) to authenticated;

-- Responder: yes (asistire), maybe (tal vez), no (no asistire)
create or replace function public.mod_event_answer(p_event uuid, p_answer text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if auth.uid() is null or not public._is_staff() then raise exception $q$No puedes responder aquí$q$; end if;
  if p_answer not in ($q$yes$q$, $q$maybe$q$, $q$no$q$) then raise exception $q$Respuesta no válida$q$; end if;
  if not exists (select 1 from public.mod_events where id = p_event) then raise exception $q$El evento ya no existe$q$; end if;
  insert into public.mod_event_rsvps (event_id, user_id, answer) values (p_event, auth.uid(), p_answer)
  on conflict (event_id, user_id) do update set answer = excluded.answer, updated_at = now();
end $fn$;
revoke all on function public.mod_event_answer(uuid, text) from public, anon;
grant execute on function public.mod_event_answer(uuid, text) to authenticated;

-- Borrar un evento (la Owner, o quien lo creo)
create or replace function public.mod_event_delete(p_id uuid) returns text
language plpgsql security definer set search_path = public as $fn$
declare im text; cb uuid;
begin
  select img, created_by into im, cb from public.mod_events where id = p_id;
  if not found then return null; end if;
  if not (public._is_owner() or cb = auth.uid()) then raise exception $q$No puedes borrar este evento$q$; end if;
  delete from public.mod_events where id = p_id;
  return im;
end $fn$;
revoke all on function public.mod_event_delete(uuid) from public, anon;
grant execute on function public.mod_event_delete(uuid) to authenticated;

-- ===== 4) Sin leer: el canal Eventos cuenta eventos nuevos =====
create or replace function public.mod_unread() returns table (channel text, n int)
language sql stable security definer set search_path = public as $fn$
  select c.id,
    (case when c.id = $q$eventos$q$
      then (select count(*) from public.mod_events e where e.created_by is distinct from auth.uid() and e.created_at > coalesce(r.last_read, now() - interval $q$3 days$q$))
      else (select count(*) from public.mod_messages m where m.channel = c.id and m.user_id <> auth.uid() and m.created_at > coalesce(r.last_read, now() - interval $q$3 days$q$))
    end)::int
  from public.mod_channels c
  left join public.mod_chat_reads r on r.user_id = auth.uid() and r.channel = c.id
  where public._is_staff()
$fn$;
revoke all on function public.mod_unread() from public, anon;
grant execute on function public.mod_unread() to authenticated;
