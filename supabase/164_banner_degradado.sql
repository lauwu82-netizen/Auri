-- Degradado suave opcional del banner con forma (sigue la forma del borde).
alter table public.profiles add column if not exists banner_fade boolean not null default false;
