-- Auri · chat de moderadores: dos equipos (español e inglés)
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run (despues de la 175).
-- Cada moderador pertenece a un equipo y solo ve los canales de su equipo. La Owner ve los dos.
-- Quien no tenga equipo asignado queda en el equipo de español.

-- ===== 0) Columnas nuevas (deben existir antes de las funciones) =====
alter table public.mod_channels add column if not exists team text not null default $q$es$q$;
update public.mod_channels set team = $q$es$q$ where id not like $q$en-%$q$;
alter table public.mod_events add column if not exists team text not null default $q$es$q$;

-- ===== 1) Equipo de cada persona =====
create table if not exists public.mod_team_members (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  team text not null default $q$es$q$ check (team in ($q$es$q$, $q$en$q$))
);
alter table public.mod_team_members enable row level security;
drop policy if exists modteam_read on public.mod_team_members;
create policy modteam_read on public.mod_team_members for select to authenticated using (public._is_staff());

create or replace function public._mod_my_team() returns text
language sql stable security definer set search_path = public as $fn$
  select coalesce((select team from public.mod_team_members where user_id = auth.uid()), $q$es$q$)
$fn$;
revoke all on function public._mod_my_team() from public, anon;
grant execute on function public._mod_my_team() to authenticated;

create or replace function public._mod_team_of(u uuid) returns text
language sql stable security definer set search_path = public as $fn$
  select coalesce((select team from public.mod_team_members where user_id = u), $q$es$q$)
$fn$;
revoke all on function public._mod_team_of(uuid) from public, anon;

-- ¿puedo ver este canal? (equipo propio, o Owner)
create or replace function public._mod_team_ok(ch text) returns boolean
language sql stable security definer set search_path = public as $fn$
  select public._is_staff() and (public._is_owner() or coalesce((select team from public.mod_channels where id = ch), $q$es$q$) = public._mod_my_team())
$fn$;
revoke all on function public._mod_team_ok(text) from public, anon;
grant execute on function public._mod_team_ok(text) to authenticated;

create or replace function public.mod_set_team(p_user uuid, p_team text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if not public._is_owner() then raise exception $q$Solo la Owner puede cambiar el equipo$q$; end if;
  if p_team not in ($q$es$q$, $q$en$q$) then raise exception $q$Equipo no válido$q$; end if;
  if (select role from public.profiles where id = p_user) not in ($q$ADMIN$q$, $q$MODERATOR$q$) then raise exception $q$Solo se asigna a administración y moderación$q$; end if;
  insert into public.mod_team_members (user_id, team) values (p_user, p_team)
  on conflict (user_id) do update set team = excluded.team;
end $fn$;
revoke all on function public.mod_set_team(uuid, text) from public, anon;
grant execute on function public.mod_set_team(uuid, text) to authenticated;

-- ===== 2) Canales del equipo en inglés =====
insert into public.mod_channels (id, name, pos, owner_only, team) values
  ($q$en-avisos$q$, $q$Announcements$q$, 1, true, $q$en$q$),
  ($q$en-reglas$q$, $q$Rules$q$, 2, true, $q$en$q$),
  ($q$en-trabajo$q$, $q$Work$q$, 3, true, $q$en$q$),
  ($q$en-chat$q$, $q$Chat$q$, 4, false, $q$en$q$),
  ($q$en-dudas$q$, $q$Questions$q$, 5, false, $q$en$q$),
  ($q$en-eventos$q$, $q$Events$q$, 6, true, $q$en$q$)
on conflict (id) do nothing;

-- ===== 3) Quien puede leer y escribir =====
drop policy if exists modch_read on public.mod_channels;
create policy modch_read on public.mod_channels for select to authenticated using (public._mod_team_ok(id));
drop policy if exists modmsg_read on public.mod_messages;
create policy modmsg_read on public.mod_messages for select to authenticated using (public._mod_team_ok(channel));

create or replace function public._mod_can_write(ch text) returns boolean
language plpgsql stable security definer set search_path = public as $fn$
declare r text; oo boolean; an boolean;
begin
  select role into r from public.profiles where id = auth.uid();
  if r is null or r not in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$) then return false; end if;
  if not public._mod_team_ok(ch) then return false; end if;
  select owner_only into oo from public.mod_channels where id = ch;
  if oo is null then return false; end if;
  if not oo or r = $q$OWNER$q$ then return true; end if;
  if r = $q$ADMIN$q$ then
    select announce into an from public.mod_chat_perms where user_id = auth.uid();
    return coalesce(an, false);
  end if;
  return false;
end $fn$;
revoke all on function public._mod_can_write(text) from public, anon;
grant execute on function public._mod_can_write(text) to authenticated;

create or replace function public.mod_pin(p_id uuid, p_pin boolean) returns void
language plpgsql security definer set search_path = public as $fn$
declare r text; ch text; an boolean;
begin
  select role into r from public.profiles where id = auth.uid();
  select channel into ch from public.mod_messages where id = p_id;
  if ch is null then raise exception $q$El mensaje ya no existe$q$; end if;
  if not public._mod_team_ok(ch) then raise exception $q$No puedes fijar mensajes$q$; end if;
  if r = $q$ADMIN$q$ then select announce into an from public.mod_chat_perms where user_id = auth.uid(); end if;
  if r is distinct from $q$OWNER$q$ and not (r = $q$ADMIN$q$ and coalesce(an, false)) then raise exception $q$No puedes fijar mensajes$q$; end if;
  update public.mod_messages set pinned = coalesce(p_pin, false) where id = p_id;
end $fn$;
revoke all on function public.mod_pin(uuid, boolean) from public, anon;
grant execute on function public.mod_pin(uuid, boolean) to authenticated;

create or replace function public.mod_react(p_id uuid, p_emoji text) returns boolean
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); n int; had boolean; ch text;
begin
  if me is null or not public._is_staff() then raise exception $q$No puedes reaccionar aquí$q$; end if;
  p_emoji := btrim(coalesce(p_emoji, $q$$q$));
  if p_emoji = $q$$q$ or char_length(p_emoji) > 16 then raise exception $q$Reacción no válida$q$; end if;
  select channel into ch from public.mod_messages where id = p_id;
  if ch is null then raise exception $q$El mensaje ya no existe$q$; end if;
  if not public._mod_team_ok(ch) then raise exception $q$No puedes reaccionar aquí$q$; end if;
  select exists (select 1 from public.mod_reactions where message_id = p_id and user_id = me and emoji = p_emoji) into had;
  if had then
    delete from public.mod_reactions where message_id = p_id and user_id = me and emoji = p_emoji;
    return false;
  end if;
  select count(*) into n from public.mod_reactions where message_id = p_id and user_id = me;
  if n >= 5 then raise exception $q$Puedes poner hasta 5 reacciones por mensaje$q$; end if;
  insert into public.mod_reactions (message_id, user_id, emoji) values (p_id, me, p_emoji);
  return true;
end $fn$;
revoke all on function public.mod_react(uuid, text) from public, anon;
grant execute on function public.mod_react(uuid, text) to authenticated;

create or replace function public.mod_mark_read(p_channel text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if not public._mod_team_ok(p_channel) then return; end if;
  insert into public.mod_chat_reads (user_id, channel, last_read) values (auth.uid(), p_channel, now())
  on conflict (user_id, channel) do update set last_read = now();
end $fn$;
revoke all on function public.mod_mark_read(text) from public, anon;
grant execute on function public.mod_mark_read(text) to authenticated;

-- ===== 4) Publicar: menciones solo dentro del mismo equipo =====
create or replace function public.mod_post(p_channel text, p_body text, p_kind text, p_ref text, p_card jsonb, p_img text, p_reply uuid default null, p_mentions uuid[] default null, p_all boolean default false) returns uuid
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); nid uuid; hr text; rc text; owner_me boolean; nm text; tg record; cteam text; ids uuid[];
begin
  if me is null or p_channel like $q$%eventos$q$ or not public._mod_can_write(p_channel) then raise exception $q$No puedes escribir en este canal$q$; end if;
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
  select team into cteam from public.mod_channels where id = p_channel;
  if p_all and public._is_owner_or_admin() then
    select coalesce(array_agg(p.id), array[]::uuid[]) into ids from public.profiles p
    where p.id <> me and p.role in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$) and (p.role = $q$OWNER$q$ or public._mod_team_of(p.id) = cteam);
  else
    ids := p_mentions[1:10];
  end if;
  if ids is not null and array_length(ids, 1) > 0 then
    owner_me := public._is_owner();
    select case when owner_me then $q$Owner$q$ else coalesce(name, username, $q$Alguien$q$) end into nm from public.profiles where id = me;
    for tg in select p.id from public.profiles p where p.id = any(ids) and p.id <> me and p.role in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$) and (p.role = $q$OWNER$q$ or public._mod_team_of(p.id) = cteam) loop
      insert into public.mod_mentions (message_id, user_id, by_user, channel, by_owner) values (nid, tg.id, me, p_channel, owner_me) on conflict do nothing;
      insert into public.notifications (user_id, type, from_user, extra, xv, href)
      values (tg.id, $q$sys$q$, me, $q${n} te ha mencionado en el chat de moderadores$q$, jsonb_build_object($q$n$q$, nm), $q$#/modchat/$q$ || p_channel);
    end loop;
  end if;
  return nid;
end $fn$;
revoke all on function public.mod_post(text, text, text, text, jsonb, text, uuid, uuid[], boolean) from public, anon;
grant execute on function public.mod_post(text, text, text, text, jsonb, text, uuid, uuid[], boolean) to authenticated;

-- ===== 5) Eventos por equipo =====
create or replace function public._mod_event_ok(ev uuid) returns boolean
language sql stable security definer set search_path = public as $fn$
  select public._is_staff() and (public._is_owner() or coalesce((select team from public.mod_events where id = ev), $q$es$q$) = public._mod_my_team())
$fn$;
revoke all on function public._mod_event_ok(uuid) from public, anon;
grant execute on function public._mod_event_ok(uuid) to authenticated;
drop policy if exists modev_read on public.mod_events;
create policy modev_read on public.mod_events for select to authenticated using (public._mod_event_ok(id));
drop policy if exists modrsvp_read on public.mod_event_rsvps;
create policy modrsvp_read on public.mod_event_rsvps for select to authenticated using (public._mod_event_ok(event_id));

drop function if exists public.mod_event_create(text, text, text, timestamptz);
create or replace function public.mod_event_create(p_title text, p_body text, p_img text, p_starts timestamptz, p_team text default null) returns uuid
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); nid uuid; tm text;
begin
  if me is null or not public._is_owner_or_admin() then raise exception $q$Solo la Owner y los administradores pueden crear eventos$q$; end if;
  tm := case when public._is_owner() and p_team in ($q$es$q$, $q$en$q$) then p_team else public._mod_my_team() end;
  p_title := btrim(coalesce(p_title, $q$$q$)); p_body := btrim(coalesce(p_body, $q$$q$));
  if p_title = $q$$q$ then raise exception $q$Escribe un título$q$; end if;
  if p_starts is null then raise exception $q$Elige la fecha y la hora$q$; end if;
  if p_img is not null and p_img <> $q$$q$ and p_img not like me::text || $q$/%$q$ then raise exception $q$Imagen no válida$q$; end if;
  insert into public.mod_events (title, body, img, starts_at, created_by, team)
  values (left(p_title, 120), left(p_body, 1500), nullif(p_img, $q$$q$), p_starts, me, tm) returning id into nid;
  insert into public.notifications (user_id, type, from_user, extra, xv, href)
  select p.id, $q$sys$q$, me, $q$Nuevo evento del equipo: {t}$q$, jsonb_build_object($q$t$q$, left(p_title, 80)), $q$#/modchat/$q$ || case when tm = $q$en$q$ then $q$en-eventos$q$ else $q$eventos$q$ end
  from public.profiles p where p.role in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$) and p.id <> me and (p.role = $q$OWNER$q$ or public._mod_team_of(p.id) = tm);
  return nid;
end $fn$;
revoke all on function public.mod_event_create(text, text, text, timestamptz, text) from public, anon;
grant execute on function public.mod_event_create(text, text, text, timestamptz, text) to authenticated;

create or replace function public.mod_event_answer(p_event uuid, p_answer text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if auth.uid() is null or not public._mod_event_ok(p_event) then raise exception $q$No puedes responder aquí$q$; end if;
  if p_answer not in ($q$yes$q$, $q$maybe$q$, $q$no$q$) then raise exception $q$Respuesta no válida$q$; end if;
  if not exists (select 1 from public.mod_events where id = p_event) then raise exception $q$El evento ya no existe$q$; end if;
  insert into public.mod_event_rsvps (event_id, user_id, answer) values (p_event, auth.uid(), p_answer)
  on conflict (event_id, user_id) do update set answer = excluded.answer, updated_at = now();
end $fn$;
revoke all on function public.mod_event_answer(uuid, text) from public, anon;
grant execute on function public.mod_event_answer(uuid, text) to authenticated;

-- ===== 6) Sin leer, por equipo =====
create or replace function public.mod_unread() returns table (channel text, n int)
language sql stable security definer set search_path = public as $fn$
  select c.id,
    (case when c.id like $q$%eventos$q$
      then (select count(*) from public.mod_events e where e.team = c.team and e.created_by is distinct from auth.uid() and e.created_at > coalesce(r.last_read, now() - interval $q$3 days$q$))
      else (select count(*) from public.mod_messages m where m.channel = c.id and m.user_id <> auth.uid() and m.created_at > coalesce(r.last_read, now() - interval $q$3 days$q$))
    end)::int
  from public.mod_channels c
  left join public.mod_chat_reads r on r.user_id = auth.uid() and r.channel = c.id
  where public._mod_team_ok(c.id)
$fn$;
revoke all on function public.mod_unread() from public, anon;
grant execute on function public.mod_unread() to authenticated;
