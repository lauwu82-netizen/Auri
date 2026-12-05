-- Skin de burbujas publica: cada persona publica solo sus burbujas y su color (nada mas) para que quien chatea con ella las vea.
alter table public.profiles add column if not exists chat_skin text;
alter table public.profiles drop constraint if exists profiles_chat_skin_len;
alter table public.profiles add constraint profiles_chat_skin_len check (chat_skin is null or length(chat_skin) <= 120);
select count(*) as columna_lista from information_schema.columns where table_schema = $q$public$q$ and table_name = $q$profiles$q$ and column_name = $q$chat_skin$q$;
