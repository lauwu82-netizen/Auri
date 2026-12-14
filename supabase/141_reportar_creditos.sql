-- 141 · Reportar sprites robados o con crédito falso (lectores) y revisión del equipo
create table if not exists public.vn_credit_reports (
  id uuid primary key default gen_random_uuid(),
  character_id uuid not null references public.vn_characters(id) on delete cascade,
  reporter uuid not null references public.profiles(id) on delete cascade,
  note text not null default '' check (length(note) <= 300),
  created_at timestamptz not null default now(),
  dismissed_at timestamptz,
  unique (character_id, reporter)
);
alter table public.vn_credit_reports enable row level security;
revoke all on public.vn_credit_reports from anon, authenticated;

create or replace function public.vn_credit_report(p_id uuid, p_note text) returns void
language plpgsql security definer set search_path = public as $fn$
declare o uuid;
begin
  if auth.uid() is null then raise exception 'Inicia sesión para reportar'; end if;
  select s.owner into o from public.vn_characters c join public.stories s on s.id = c.story_id where c.id = p_id;
  if not found then raise exception 'Ese personaje ya no existe'; end if;
  if o = auth.uid() then raise exception 'No puedes reportar tus propios recursos'; end if;
  insert into public.vn_credit_reports (character_id, reporter, note) values (p_id, auth.uid(), left(btrim(coalesce(p_note, '')), 300))
  on conflict (character_id, reporter) do update set note = excluded.note, dismissed_at = null;
end $fn$;

create or replace function public.vn_credit_queue() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
begin
  if not public.is_staff() then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(x order by (x->>'n_reports')::int desc, x->>'created_at' desc) from (
    select jsonb_build_object('id', c.id, 'name', c.name, 'origin', c.origin, 'credit', c.credit, 'sprites', c.sprites, 'created_at', c.created_at,
      'story', s.title, 'owner', s.owner, 'owner_name', p.name,
      'n_reports', (select count(*) from public.vn_credit_reports r where r.character_id = c.id and r.dismissed_at is null),
      'notes', coalesce((select jsonb_agg(r.note) from (select note from public.vn_credit_reports r2 where r2.character_id = c.id and r2.dismissed_at is null and r2.note <> '' order by created_at desc limit 5) r), '[]'::jsonb)) as x
    from public.vn_characters c join public.stories s on s.id = c.story_id join public.profiles p on p.id = s.owner
    where c.sprites <> '{}'::jsonb
      and ((c.credit_ok_at is null and c.origin in ('commission','licensed','other'))
        or exists (select 1 from public.vn_credit_reports r where r.character_id = c.id and r.dismissed_at is null))
    limit 100) q), '[]'::jsonb);
end $fn$;

create or replace function public.vn_credit_review(p_id uuid, p_action text, p_reason text) returns void
language plpgsql security definer set search_path = public as $fn$
declare c public.vn_characters; o uuid; r text := left(btrim(coalesce(p_reason, '')), 300);
begin
  select * into c from public.vn_characters where id = p_id;
  if not found then raise exception 'Ese personaje ya no existe'; end if;
  select owner into o from public.stories where id = c.story_id;
  if not public.is_staff() then raise exception 'No tienes permiso para esta acción'; end if;
  if o = auth.uid() and not public.is_owner() then raise exception 'No puedes revisar tus propios recursos'; end if;
  if p_action in ('ok', 'dismiss') then
    update public.vn_characters set credit_ok_at = now(), credit_ok_by = auth.uid() where id = p_id;
    update public.vn_credit_reports set dismissed_at = now() where character_id = p_id and dismissed_at is null;
    perform public.log_action('credit-ok', o::text, left(c.name, 100));
  elsif p_action in ('remove', 'strike') then
    if length(r) < 3 then raise exception 'Escribe el motivo'; end if;
    update public.vn_characters set sprites = '{}'::jsonb, credit_ok_at = now(), credit_ok_by = auth.uid() where id = p_id;
    update public.vn_credit_reports set dismissed_at = now() where character_id = p_id and dismissed_at is null;
    insert into public.notifications (user_id, type, extra, xv) values (o, 'sys', 'Quitamos los sprites de tu personaje «{n}»: {r}', jsonb_build_object('n', left(c.name, 40), 'r', left(r, 200)));
    perform public.log_action('credit-remove', o::text, left(c.name || ': ' || r, 120));
    if p_action = 'strike' then perform public.give_strike(o, 'Crédito falso o sin relación con el recurso (personaje «' || left(c.name, 40) || '»): ' || r); end if;
  else raise exception 'Acción no válida'; end if;
end $fn$;

revoke all on function public.vn_credit_report(uuid, text) from public, anon;
grant execute on function public.vn_credit_report(uuid, text) to authenticated;
