-- Colaboradoras, parte 1: credito de cada colaboradora, articulos de la tienda con creadora,
-- y el panel de colaboracion (cada colaboradora ve lo suyo; la Owner ve todo).
-- Ejecutalo completo en el SQL Editor.

-- 1) Credito publico de cada colaboradora (tabla aparte: solo se toca por las funciones de abajo)
create table if not exists public.collab_profiles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  credit_name text check (credit_name is null or char_length(credit_name) between 1 and 60),
  credit_link text check (credit_link is null or (credit_link ~ '^https://[^[:space:]]+$' and char_length(credit_link) <= 200)),
  updated_at timestamptz not null default now()
);
alter table public.collab_profiles enable row level security;

-- 2) Cada articulo de la tienda puede tener creadora
alter table public.shop_items add column if not exists creator uuid references public.profiles(id) on delete set null;

-- 3) Editar el credito (la propia colaboradora o la Owner)
create or replace function public.collab_credit_set(p_uid uuid, p_name text, p_link text) returns void
language plpgsql security definer set search_path = public as $fn$
declare v_name text := nullif(btrim(coalesce(p_name, '')), ''); v_link text := nullif(btrim(coalesce(p_link, '')), '');
begin
  if auth.uid() is null then raise exception 'No has iniciado sesion'; end if;
  if not (public.is_owner() or (auth.uid() = p_uid)) then raise exception 'No tienes permiso'; end if;
  if not exists (select 1 from public.profiles where id = p_uid and collab) then raise exception 'Esa cuenta no es colaboradora'; end if;
  if v_name is not null and char_length(v_name) > 60 then raise exception 'El nombre es muy largo (maximo 60)'; end if;
  if v_link is not null and (v_link !~ '^https://[^[:space:]]+$' or char_length(v_link) > 200) then raise exception 'El enlace debe empezar con https://'; end if;
  insert into public.collab_profiles (user_id, credit_name, credit_link, updated_at) values (p_uid, v_name, v_link, now())
  on conflict (user_id) do update set credit_name = excluded.credit_name, credit_link = excluded.credit_link, updated_at = now();
end $fn$;
revoke all on function public.collab_credit_set(uuid, text, text) from public, anon;
grant execute on function public.collab_credit_set(uuid, text, text) to authenticated;

-- 4) Asignar (o quitar) la creadora de varios articulos. Solo la Owner. p_uid null = quitar.
create or replace function public.shop_creator_set(p_skus text[], p_uid uuid) returns int
language plpgsql security definer set search_path = public as $fn$
declare n int;
begin
  if not public.is_owner() then raise exception 'Solo la Owner puede asignar creadoras'; end if;
  if p_uid is not null and not exists (select 1 from public.profiles where id = p_uid and collab) then raise exception 'Esa cuenta no es colaboradora'; end if;
  update public.shop_items set creator = p_uid where sku = any(p_skus);
  get diagnostics n = row_count; return n;
end $fn$;
revoke all on function public.shop_creator_set(text[], uuid) from public, anon;
grant execute on function public.shop_creator_set(text[], uuid) to authenticated;

-- 5) Creditos visibles en la tienda (sin exponer perfiles)
create or replace function public.shop_credits() returns table (sku text, name text, link text)
language sql stable security definer set search_path = public as $fn$
  select i.sku, c.credit_name, c.credit_link
  from public.shop_items i join public.collab_profiles c on c.user_id = i.creator
  where i.active and c.credit_name is not null;
$fn$;
revoke all on function public.shop_credits() from public, anon;
grant execute on function public.shop_credits() to authenticated;

-- 6) Panel de colaboracion: la colaboradora ve solo lo suyo; la Owner ve a todas
create or replace function public.collab_panel() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare v jsonb;
begin
  if auth.uid() is null then raise exception 'No has iniciado sesion'; end if;
  if not (public.is_owner() or exists (select 1 from public.profiles where id = auth.uid() and collab)) then raise exception 'No tienes permiso'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'uid', p.id, 'name', p.name, 'credit_name', c.credit_name, 'credit_link', c.credit_link,
      'items', coalesce((select jsonb_agg(jsonb_build_object('sku', i.sku, 'cat', i.cat, 'active', i.active) order by i.cat, i.sort) from public.shop_items i where i.creator = p.id), '[]'::jsonb)
    ) order by p.name), '[]'::jsonb) into v
  from public.profiles p left join public.collab_profiles c on c.user_id = p.id
  where p.collab and (public.is_owner() or p.id = auth.uid());
  return jsonb_build_object('owner', public.is_owner(), 'collabs', v);
end $fn$;
revoke all on function public.collab_panel() from public, anon;
grant execute on function public.collab_panel() to authenticated;
