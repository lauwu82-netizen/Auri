-- Auri · chat de moderadores: reacciones con emojis y responder a un mensaje
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run (despues de la 171).

-- 1) Responder: cada mensaje puede apuntar a otro del mismo canal
alter table public.mod_messages add column if not exists reply_to uuid references public.mod_messages(id) on delete set null;

-- 2) Reacciones (una persona puede poner varios emojis distintos, pero cada uno una sola vez)
create table if not exists public.mod_reactions (
  message_id uuid not null references public.mod_messages(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 16),
  created_at timestamptz not null default now(),
  primary key (message_id, user_id, emoji)
);
create index if not exists mod_reactions_msg_idx on public.mod_reactions (message_id);
alter table public.mod_reactions enable row level security;
drop policy if exists modreact_read on public.mod_reactions;
create policy modreact_read on public.mod_reactions for select to authenticated using (public._is_staff());
-- (sin politicas de escritura: se escribe con mod_react)

-- 3) Poner o quitar una reaccion (si ya la tenias, la quita)
create or replace function public.mod_react(p_id uuid, p_emoji text) returns boolean
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); n int; had boolean;
begin
  if me is null or not public._is_staff() then raise exception $q$No puedes reaccionar aquí$q$; end if;
  p_emoji := btrim(coalesce(p_emoji, $q$$q$));
  if p_emoji = $q$$q$ or char_length(p_emoji) > 16 then raise exception $q$Reacción no válida$q$; end if;
  if not exists (select 1 from public.mod_messages where id = p_id) then raise exception $q$El mensaje ya no existe$q$; end if;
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

-- 4) Publicar ahora acepta a que mensaje responde (se reemplaza la funcion anterior)
drop function if exists public.mod_post(text, text, text, text, jsonb, text);
create or replace function public.mod_post(p_channel text, p_body text, p_kind text, p_ref text, p_card jsonb, p_img text, p_reply uuid default null) returns uuid
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); nid uuid; hr text; rc text;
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
  if p_reply is not null then
    select channel into rc from public.mod_messages where id = p_reply;
    if rc is distinct from p_channel then p_reply := null; end if;
  end if;
  insert into public.mod_messages (channel, user_id, body, kind, ref, card, img, reply_to)
  values (p_channel, me, left(p_body, 2000), p_kind, left(p_ref, 200), p_card, case when p_kind = $q$image$q$ then p_img else null end, p_reply)
  returning id into nid;
  insert into public.mod_chat_reads (user_id, channel, last_read) values (me, p_channel, now())
  on conflict (user_id, channel) do update set last_read = now();
  return nid;
end $fn$;
revoke all on function public.mod_post(text, text, text, text, jsonb, text, uuid) from public, anon;
grant execute on function public.mod_post(text, text, text, text, jsonb, text, uuid) to authenticated;
