-- 140 · Créditos con enlace: los recursos hechos por una artista o de un banco necesitan un enlace, y el equipo los revisa
alter table public.vn_characters add column if not exists credit_ok_at timestamptz;
alter table public.vn_characters add column if not exists credit_ok_by uuid;

-- los personajes que ya existen no se vuelven a pedir: la regla aplica desde ahora
update public.vn_characters set credit_ok_at = now() where credit_ok_at is null;

-- solo el equipo puede marcar un crédito como revisado; si la autoría cambia el crédito o los sprites, vuelve a la lista
create or replace function public.vn_credit_guard() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if tg_op = 'INSERT' then
    new.credit_ok_at := null; new.credit_ok_by := null; return new;
  end if;
  if not public.is_staff() then
    new.credit_ok_by := old.credit_ok_by;
    if new.credit is distinct from old.credit or new.origin is distinct from old.origin or new.sprites is distinct from old.sprites then new.credit_ok_at := null;
    else new.credit_ok_at := old.credit_ok_at; end if;
  end if;
  return new;
end $fn$;
drop trigger if exists vn_credit_guard on public.vn_characters;
create trigger vn_credit_guard before insert or update on public.vn_characters for each row execute function public.vn_credit_guard();

-- lista para el equipo: personajes con origen de artista, banco u otro, con sprites y sin revisar
create or replace function public.vn_credit_queue() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
begin
  if not public.is_staff() then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(x order by x->>'created_at' desc) from (
    select jsonb_build_object('id', c.id, 'name', c.name, 'origin', c.origin, 'credit', c.credit, 'sprites', c.sprites, 'created_at', c.created_at,
      'story', s.title, 'owner', s.owner, 'owner_name', p.name) as x
    from public.vn_characters c join public.stories s on s.id = c.story_id join public.profiles p on p.id = s.owner
    where c.credit_ok_at is null and c.origin in ('commission','licensed','other') and c.sprites <> '{}'::jsonb
    order by c.created_at desc limit 100) q), '[]'::jsonb);
end $fn$;

-- decidir: ok = aprobar; remove = quitar los sprites y avisar; strike = quitar, avisar y dar un strike
create or replace function public.vn_credit_review(p_id uuid, p_action text, p_reason text) returns void
language plpgsql security definer set search_path = public as $fn$
declare c public.vn_characters; o uuid; r text := left(btrim(coalesce(p_reason, '')), 300);
begin
  select * into c from public.vn_characters where id = p_id;
  if not found then raise exception 'Ese personaje ya no existe'; end if;
  select owner into o from public.stories where id = c.story_id;
  if not public.is_staff() then raise exception 'No tienes permiso para esta acción'; end if;
  if o = auth.uid() and not public.is_owner() then raise exception 'No puedes revisar tus propios recursos'; end if;
  if p_action = 'ok' then
    update public.vn_characters set credit_ok_at = now(), credit_ok_by = auth.uid() where id = p_id;
    perform public.log_action('credit-ok', o::text, left(c.name, 100));
  elsif p_action in ('remove', 'strike') then
    if length(r) < 3 then raise exception 'Escribe el motivo'; end if;
    update public.vn_characters set sprites = '{}'::jsonb, credit_ok_at = now(), credit_ok_by = auth.uid() where id = p_id;
    insert into public.notifications (user_id, type, extra, xv) values (o, 'sys', 'Quitamos los sprites de tu personaje «{n}»: {r}', jsonb_build_object('n', left(c.name, 40), 'r', left(r, 200)));
    perform public.log_action('credit-remove', o::text, left(c.name || ': ' || r, 120));
    if p_action = 'strike' then perform public.give_strike(o, 'Crédito falso o sin relación con el recurso (personaje «' || left(c.name, 40) || '»): ' || r); end if;
  else raise exception 'Acción no válida'; end if;
end $fn$;
revoke all on function public.vn_credit_queue(), public.vn_credit_review(uuid, text, text) from public, anon;
grant execute on function public.vn_credit_queue(), public.vn_credit_review(uuid, text, text) to authenticated;
