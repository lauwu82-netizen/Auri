-- Enlaces de redes en el perfil (hasta 5). Solo mayores de edad y colaboradores pueden ponerlos y verlos.
create table if not exists public.profile_links (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  links jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.profile_links enable row level security;
revoke all on public.profile_links from anon, authenticated;

create or replace function public.profile_links_set(p_links jsonb) returns void
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); it jsonb; n int := 0; v jsonb := '[]'::jsonb; l text; u text;
begin
  if me is null then raise exception 'Inicia sesión'; end if;
  if not (public.is_adult(me) or exists (select 1 from public.profiles where id = me and collab)) then
    raise exception 'Los enlaces están disponibles solo para personas mayores de edad';
  end if;
  if p_links is null or jsonb_typeof(p_links) <> 'array' then raise exception 'Formato no válido'; end if;
  for it in select * from jsonb_array_elements(p_links) loop
    l := btrim(coalesce(it->>'n', '')); u := btrim(coalesce(it->>'u', ''));
    if l = '' and u = '' then continue; end if;
    n := n + 1; if n > 5 then raise exception 'Máximo 5 enlaces'; end if;
    if char_length(l) < 1 or char_length(l) > 24 then raise exception 'El nombre del enlace debe tener de 1 a 24 caracteres'; end if;
    if l ~* '(@|https?:|www\.)' or l ~ '[0-9]{7,}' then raise exception 'El nombre del enlace no puede ser un correo, un número ni otra dirección'; end if;
    if u !~* '^https://[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+(:[0-9]+)?(/[^[:space:]]*)?$' or char_length(u) > 200 then
      raise exception 'Cada enlace debe empezar con https:// y ser una dirección válida';
    end if;
    v := v || jsonb_build_array(jsonb_build_object('n', l, 'u', u));
  end loop;
  insert into public.profile_links (user_id, links, updated_at) values (me, v, now())
  on conflict (user_id) do update set links = excluded.links, updated_at = now();
end $fn$;

create or replace function public.profile_links_get(p_uid uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare me uuid := auth.uid(); r jsonb;
begin
  if me is null then return '[]'::jsonb; end if;
  if me <> p_uid and not (public.is_adult(me) or exists (select 1 from public.profiles where id = me and collab)) then return '[]'::jsonb; end if;
  if not (public.is_adult(p_uid) or exists (select 1 from public.profiles where id = p_uid and collab)) then return '[]'::jsonb; end if;
  select links into r from public.profile_links where user_id = p_uid;
  return coalesce(r, '[]'::jsonb);
end $fn$;

create or replace function public.profile_links_clear(p_uid uuid) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if not public.is_staff() then raise exception 'Solo el equipo puede quitar enlaces'; end if;
  delete from public.profile_links where user_id = p_uid;
end $fn$;

revoke all on function public.profile_links_set(jsonb), public.profile_links_get(uuid), public.profile_links_clear(uuid) from public, anon;
grant execute on function public.profile_links_set(jsonb), public.profile_links_get(uuid), public.profile_links_clear(uuid) to authenticated;
