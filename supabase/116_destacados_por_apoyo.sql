-- Destacados por apoyo reciente: cuenta lo que paso en los ULTIMOS 7 DIAS (lectores distintos por dia, likes y comentarios).
-- Si un libro deja de recibir apoyo, baja solo. El minimo para entrar sube con la cantidad de lectores activos (2 % de los de la semana, minimo 2).
-- Ejecutar en una consulta nueva del SQL Editor.

-- Los likes viejos no tenian fecha: se marcan como antiguos para que no cuenten como apoyo reciente.
alter table public.likes add column if not exists created_at timestamptz;
update public.likes set created_at = now() - interval '365 days' where created_at is null;
alter table public.likes alter column created_at set default now();
alter table public.likes alter column created_at set not null;

create or replace function public.featured_week() returns table (story_id uuid, score int, need int)
language sql stable security definer set search_path = public as $fn$
  with v as (select sv.story_id, count(*)::int as n from public.story_views sv where sv.day >= current_date - 6 group by sv.story_id),
       l as (select li.story_id, count(*)::int as n from public.likes li where li.created_at >= now() - interval $q$7 days$q$ group by li.story_id),
       c as (select co.story_id, count(*)::int as n from public.comments co where co.created_at >= now() - interval $q$7 days$q$ group by co.story_id),
       a as (select greatest(2, ceil(count(distinct sv.viewer) * 0.02))::int as need from public.story_views sv where sv.day >= current_date - 6)
  select s.id, (coalesce(v.n, 0) + coalesce(l.n, 0) * 2 + coalesce(c.n, 0) * 2)::int, (select a.need from a)
    from public.stories s
    left join v on v.story_id = s.id left join l on l.story_id = s.id left join c on c.story_id = s.id
   where coalesce(v.n, 0) + coalesce(l.n, 0) + coalesce(c.n, 0) > 0;
$fn$;
revoke all on function public.featured_week() from public;
grant execute on function public.featured_week() to anon, authenticated;
