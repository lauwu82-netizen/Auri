-- Auri · chat de moderadores (canales Avisos, Reglas, Trabajo, Chat y Dudas)
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run.
-- Solo lo ve el equipo (Owner, administracion y moderacion). Las imagenes van a un almacen PRIVADO.

-- 1) Canales
create table if not exists public.mod_channels (
  id text primary key,
  name text not null,
  pos int not null,
  owner_only boolean not null default false
);
insert into public.mod_channels (id, name, pos, owner_only) values
  ($q$avisos$q$, $q$Avisos$q$, 1, true),
  ($q$reglas$q$, $q$Reglas$q$, 2, true),
  ($q$trabajo$q$, $q$Trabajo$q$, 3, true),
  ($q$chat$q$, $q$Chat$q$, 4, false),
  ($q$dudas$q$, $q$Dudas$q$, 5, false)
on conflict (id) do nothing;

-- 2) Mensajes
create table if not exists public.mod_messages (
  id uuid primary key default gen_random_uuid(),
  channel text not null references public.mod_channels(id),
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text not null default $q$$q$ check (char_length(body) <= 2000),
  kind text not null default $q$text$q$ check (kind in ($q$text$q$, $q$image$q$, $q$book$q$, $q$report$q$)),
  ref text not null default $q$$q$ check (char_length(ref) <= 200),
  card jsonb,
  img text check (img is null or char_length(img) <= 200),
  pinned boolean not null default false,
  created_at timestamptz not null default now(),
  edited_at timestamptz
);
create index if not exists mod_messages_ch_idx on public.mod_messages (channel, created_at desc);
create index if not exists mod_messages_pin_idx on public.mod_messages (channel) where pinned;

-- 3) Permiso para que una persona de administracion escriba en Avisos, Reglas y Trabajo (lo da solo la Owner)
create table if not exists public.mod_chat_perms (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  announce boolean not null default false
);

-- 4) Hasta donde leyo cada persona cada canal
create table if not exists public.mod_chat_reads (
  user_id uuid not null references public.profiles(id) on delete cascade,
  channel text not null references public.mod_channels(id),
  last_read timestamptz not null default now(),
  primary key (user_id, channel)
);

alter table public.mod_channels enable row level security;
alter table public.mod_messages enable row level security;
alter table public.mod_chat_perms enable row level security;
alter table public.mod_chat_reads enable row level security;

-- 5) Ayudas
create or replace function public._is_staff() returns boolean
language sql stable security definer set search_path = public as $fn$
  select exists (select 1 from public.profiles where id = auth.uid() and role in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$))
$fn$;
revoke all on function public._is_staff() from public, anon;
grant execute on function public._is_staff() to authenticated;

create or replace function public._mod_can_write(ch text) returns boolean
language plpgsql stable security definer set search_path = public as $fn$
declare r text; oo boolean; an boolean;
begin
  select role into r from public.profiles where id = auth.uid();
  if r is null or r not in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$) then return false; end if;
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

-- 6) Quien puede leer
drop policy if exists modch_read on public.mod_channels;
create policy modch_read on public.mod_channels for select to authenticated using (public._is_staff());
drop policy if exists modmsg_read on public.mod_messages;
create policy modmsg_read on public.mod_messages for select to authenticated using (public._is_staff());
drop policy if exists modperm_read on public.mod_chat_perms;
create policy modperm_read on public.mod_chat_perms for select to authenticated using (user_id = auth.uid() or public._is_owner());
drop policy if exists modread_own on public.mod_chat_reads;
create policy modread_own on public.mod_chat_reads for select to authenticated using (user_id = auth.uid());
-- (no hay politicas de escritura: todo se escribe con las funciones de abajo)

-- 7) Publicar
create or replace function public.mod_post(p_channel text, p_body text, p_kind text, p_ref text, p_card jsonb, p_img text) returns uuid
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); nid uuid; hr text;
begin
  if me is null or not public._mod_can_write(p_channel) then raise exception $q$No puedes escribir en este canal$q$; end if;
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
  insert into public.mod_messages (channel, user_id, body, kind, ref, card, img)
  values (p_channel, me, left(p_body, 2000), p_kind, left(p_ref, 200), p_card, case when p_kind = $q$image$q$ then p_img else null end)
  returning id into nid;
  insert into public.mod_chat_reads (user_id, channel, last_read) values (me, p_channel, now())
  on conflict (user_id, channel) do update set last_read = now();
  return nid;
end $fn$;
revoke all on function public.mod_post(text, text, text, text, jsonb, text) from public, anon;
grant execute on function public.mod_post(text, text, text, text, jsonb, text) to authenticated;

-- 8) Fijar y desfijar (Owner, o administracion con permiso)
create or replace function public.mod_pin(p_id uuid, p_pin boolean) returns void
language plpgsql security definer set search_path = public as $fn$
declare r text; ch text; an boolean;
begin
  select role into r from public.profiles where id = auth.uid();
  select channel into ch from public.mod_messages where id = p_id;
  if ch is null then raise exception $q$El mensaje ya no existe$q$; end if;
  if r = $q$ADMIN$q$ then select announce into an from public.mod_chat_perms where user_id = auth.uid(); end if;
  if r is distinct from $q$OWNER$q$ and not (r = $q$ADMIN$q$ and coalesce(an, false)) then raise exception $q$No puedes fijar mensajes$q$; end if;
  update public.mod_messages set pinned = coalesce(p_pin, false) where id = p_id;
end $fn$;
revoke all on function public.mod_pin(uuid, boolean) from public, anon;
grant execute on function public.mod_pin(uuid, boolean) to authenticated;

-- 9) Editar y borrar (cada quien lo suyo; la Owner todo)
create or replace function public.mod_edit(p_id uuid, p_body text) returns void
language plpgsql security definer set search_path = public as $fn$
declare m public.mod_messages;
begin
  select * into m from public.mod_messages where id = p_id;
  if not found then raise exception $q$El mensaje ya no existe$q$; end if;
  if m.kind <> $q$text$q$ then raise exception $q$Solo se pueden editar mensajes de texto$q$; end if;
  if not (public._is_owner() or (m.user_id = auth.uid() and public._mod_can_write(m.channel))) then raise exception $q$No puedes editar este mensaje$q$; end if;
  p_body := btrim(coalesce(p_body, $q$$q$));
  if p_body = $q$$q$ or char_length(p_body) > 2000 then raise exception $q$Mensaje no válido$q$; end if;
  update public.mod_messages set body = p_body, edited_at = now() where id = p_id;
end $fn$;
revoke all on function public.mod_edit(uuid, text) from public, anon;
grant execute on function public.mod_edit(uuid, text) to authenticated;

create or replace function public.mod_delete(p_id uuid) returns void
language plpgsql security definer set search_path = public as $fn$
declare m public.mod_messages;
begin
  select * into m from public.mod_messages where id = p_id;
  if not found then return; end if;
  if not (public._is_owner() or (m.user_id = auth.uid() and public._mod_can_write(m.channel))) then raise exception $q$No puedes borrar este mensaje$q$; end if;
  delete from public.mod_messages where id = p_id;
end $fn$;
revoke all on function public.mod_delete(uuid) from public, anon;
grant execute on function public.mod_delete(uuid) to authenticated;

-- 10) Permiso de avisos para administracion (solo la Owner)
create or replace function public.mod_set_announce(p_user uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if not public._is_owner() then raise exception $q$Solo la Owner puede dar este permiso$q$; end if;
  if (select role from public.profiles where id = p_user) is distinct from $q$ADMIN$q$ then raise exception $q$Solo se da a personas de administración$q$; end if;
  insert into public.mod_chat_perms (user_id, announce) values (p_user, coalesce(p_on, false))
  on conflict (user_id) do update set announce = coalesce(p_on, false);
end $fn$;
revoke all on function public.mod_set_announce(uuid, boolean) from public, anon;
grant execute on function public.mod_set_announce(uuid, boolean) to authenticated;

-- 11) Lecturas: marcar un canal como leido y contar lo que falta (sin fila = lo de los ultimos 3 dias)
create or replace function public.mod_mark_read(p_channel text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if not public._is_staff() then return; end if;
  insert into public.mod_chat_reads (user_id, channel, last_read) values (auth.uid(), p_channel, now())
  on conflict (user_id, channel) do update set last_read = now();
end $fn$;
revoke all on function public.mod_mark_read(text) from public, anon;
grant execute on function public.mod_mark_read(text) to authenticated;

create or replace function public.mod_unread() returns table (channel text, n int)
language sql stable security definer set search_path = public as $fn$
  select c.id, count(m.id)::int
  from public.mod_channels c
  left join public.mod_chat_reads r on r.user_id = auth.uid() and r.channel = c.id
  left join public.mod_messages m on m.channel = c.id and m.user_id <> auth.uid()
       and m.created_at > coalesce(r.last_read, now() - interval $q$3 days$q$)
  where public._is_staff()
  group by c.id
$fn$;
revoke all on function public.mod_unread() from public, anon;
grant execute on function public.mod_unread() to authenticated;

-- 12) Almacen privado de imagenes del chat (solo el equipo las ve; cada quien sube en su carpeta)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ($q$mod-chat$q$, $q$mod-chat$q$, false, 3145728, array[$q$image/jpeg$q$, $q$image/png$q$, $q$image/webp$q$])
on conflict (id) do update set public = false, file_size_limit = 3145728, allowed_mime_types = array[$q$image/jpeg$q$, $q$image/png$q$, $q$image/webp$q$];

drop policy if exists modchat_img_read on storage.objects;
create policy modchat_img_read on storage.objects for select to authenticated
  using (bucket_id = $q$mod-chat$q$ and public._is_staff());
drop policy if exists modchat_img_ins on storage.objects;
create policy modchat_img_ins on storage.objects for insert to authenticated
  with check (bucket_id = $q$mod-chat$q$ and public._is_staff() and split_part(name, $q$/$q$, 1) = auth.uid()::text);
drop policy if exists modchat_img_del on storage.objects;
create policy modchat_img_del on storage.objects for delete to authenticated
  using (bucket_id = $q$mod-chat$q$ and (public._is_owner() or split_part(name, $q$/$q$, 1) = auth.uid()::text));
