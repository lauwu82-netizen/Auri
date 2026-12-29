-- 182: eventos del banner con fechas, botones propios y links a otras redes.
alter table public.news
  add column if not exists ev_start date,
  add column if not exists ev_end   date,
  add column if not exists ext      jsonb not null default '[]'::jsonb,
  add column if not exists btns     jsonb not null default '[]'::jsonb;

do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'news_ev_chk') then
    alter table public.news add constraint news_ev_chk check (
      jsonb_typeof(ext) = 'array' and jsonb_array_length(ext) <= 3
      and jsonb_typeof(btns) = 'array' and jsonb_array_length(btns) <= 2
      and (ev_start is null or ev_end is null or ev_end >= ev_start));
  end if;
end
$do$;

select column_name from information_schema.columns
 where table_schema = 'public' and table_name = 'news' and column_name in ('ev_start','ev_end','ext','btns') order by 1;
