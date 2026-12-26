-- Auri · chats individuales: reacciones con emojis y responder a un mensaje
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run.

-- 1) Responder: un mensaje puede apuntar a otro de la misma conversacion
alter table public.messages add column if not exists reply_to uuid references public.messages(id) on delete set null;

create or replace function public.guard_message_reply() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if new.reply_to is not null and not exists (
    select 1 from public.messages m where m.id = new.reply_to
      and ((m.sender = new.sender and m.recipient = new.recipient) or (m.sender = new.recipient and m.recipient = new.sender))
  ) then new.reply_to := null; end if;
  return new;
end $fn$;
drop trigger if exists trg_guard_message_reply on public.messages;
create trigger trg_guard_message_reply before insert on public.messages for each row execute function public.guard_message_reply();

-- 2) Reacciones (cada persona puede poner varios emojis distintos, cada uno una vez)
create table if not exists public.dm_reactions (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 16),
  created_at timestamptz not null default now(),
  primary key (message_id, user_id, emoji)
);
create index if not exists dm_reactions_msg_idx on public.dm_reactions (message_id);
alter table public.dm_reactions enable row level security;
drop policy if exists dmreact_read on public.dm_reactions;
create policy dmreact_read on public.dm_reactions for select to authenticated using (
  exists (select 1 from public.messages m where m.id = message_id and (m.sender = auth.uid() or m.recipient = auth.uid()))
);
-- (sin politicas de escritura: se escribe con dm_react)

create or replace function public.dm_react(p_id uuid, p_emoji text) returns boolean
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); s uuid; r uuid; n int; had boolean;
begin
  if me is null then raise exception $q$Inicia sesión$q$; end if;
  p_emoji := btrim(coalesce(p_emoji, $q$$q$));
  if p_emoji = $q$$q$ or char_length(p_emoji) > 16 then raise exception $q$Reacción no válida$q$; end if;
  select sender, recipient into s, r from public.messages where id = p_id;
  if s is null or (me <> s and me <> r) then raise exception $q$No puedes reaccionar a este mensaje$q$; end if;
  if public.dm_blocked(s, r) then raise exception $q$No puedes reaccionar a este mensaje$q$; end if;
  select exists (select 1 from public.dm_reactions where message_id = p_id and user_id = me and emoji = p_emoji) into had;
  if had then
    delete from public.dm_reactions where message_id = p_id and user_id = me and emoji = p_emoji;
    return false;
  end if;
  select count(*) into n from public.dm_reactions where message_id = p_id and user_id = me;
  if n >= 5 then raise exception $q$Puedes poner hasta 5 reacciones por mensaje$q$; end if;
  insert into public.dm_reactions (message_id, user_id, emoji) values (p_id, me, p_emoji);
  return true;
end $fn$;
revoke all on function public.dm_react(uuid, text) from public, anon;
grant execute on function public.dm_react(uuid, text) to authenticated;
