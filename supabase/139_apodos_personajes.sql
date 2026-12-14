-- 139 · Apodos o abreviaciones opcionales en los personajes de novela visual
alter table public.vn_characters add column if not exists aliases text check (aliases is null or length(aliases) <= 120);
