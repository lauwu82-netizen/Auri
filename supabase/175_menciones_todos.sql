-- Auri · chat de moderadores: @todos (solo la Owner y administradores)
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run (despues de la 174).

drop function if exists public.mod_post(text, text, text, text, jsonb, text, uuid, uuid[]);
create or replace function public.mod_post(p_channel text, p_body text, p_kind text, p_ref text, p_card jsonb, p_img text, p_reply uuid default null, p_mentions uuid[] default null, p_all boolean default false) returns uuid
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
  if p_all and public._is_owner_or_admin() then
    select coalesce(array_agg(id), array[]::uuid[]) into p_mentions from public.profiles where id <> me and role in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$);
  end if;
  if p_mentions is not null and array_length(p_mentions, 1) > 0 then
    owner_me := public._is_owner();
    select case when owner_me then $q$Owner$q$ else coalesce(name, username, $q$Alguien$q$) end into nm from public.profiles where id = me;
    for tg in select id from public.profiles where id = any(case when p_all and public._is_owner_or_admin() then p_mentions else p_mentions[1:10] end) and id <> me and role in ($q$OWNER$q$, $q$ADMIN$q$, $q$MODERATOR$q$) loop
      insert into public.mod_mentions (message_id, user_id, by_user, channel, by_owner) values (nid, tg.id, me, p_channel, owner_me) on conflict do nothing;
      insert into public.notifications (user_id, type, from_user, extra, xv, href)
      values (tg.id, $q$sys$q$, me, $q${n} te ha mencionado en el chat de moderadores$q$, jsonb_build_object($q$n$q$, nm), $q$#/modchat/$q$ || p_channel);
    end loop;
  end if;
  return nid;
end $fn$;
revoke all on function public.mod_post(text, text, text, text, jsonb, text, uuid, uuid[], boolean) from public, anon;
grant execute on function public.mod_post(text, text, text, text, jsonb, text, uuid, uuid[], boolean) to authenticated;
