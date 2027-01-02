-- 193: La Owner puede desactivar, reactivar o eliminar para siempre un cosmetico de la tienda.
--  Desactivar: nadie puede comprarlo y desaparece de la tienda (los que ya lo tienen lo conservan). Se puede reactivar.
--  Eliminar para siempre: ademas se quita del inventario de todas las cuentas y se desequipa de sus perfiles. No se puede reactivar.
-- Si eliges una pieza suelta, tambien se afectan los paquetes que la incluyen; si eliges un paquete, se afectan el paquete y sus piezas.
-- Cada accion queda anotada en la tabla shop_removals (fecha, quien, que, a cuantas cuentas afecto) por si hace falta demostrarlo.

alter table public.shop_items add column if not exists purged_at timestamptz;

create table if not exists public.shop_removals (
  id bigserial primary key,
  at timestamptz not null default now(),
  by_uid uuid,
  action text not null,
  skus text[] not null,
  grants text[] not null,
  users_affected int not null default 0
);
alter table public.shop_removals enable row level security;

create or replace function public._shop_related(p_sku text) returns text[]
language plpgsql stable security definer set search_path = public as $fn$
declare g text[]; res text[];
begin
  select grants into g from public.shop_items where sku = p_sku;
  if g is null then raise exception $q$Ese cosmetico no existe en la tienda$q$; end if;
  select array_agg(s.sku) into res from public.shop_items s
   where case when coalesce(array_length(g, 1), 0) = 1 then s.grants && g else s.grants <@ g end;
  return coalesce(res, array[p_sku]);
end $fn$;
revoke all on function public._shop_related(text) from public, anon, authenticated;

create or replace function public.owner_shop_state() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
begin
  if not public.is_owner() then raise exception $q$Solo la Owner puede hacer esto$q$ using errcode = $q$42501$q$; end if;
  return jsonb_build_object(
    $q$inactive$q$, (select coalesce(jsonb_agg(sku), $q$[]$q$::jsonb) from public.shop_items where not active and purged_at is null),
    $q$purged$q$, (select coalesce(jsonb_agg(sku), $q$[]$q$::jsonb) from public.shop_items where purged_at is not null));
end $fn$;
revoke all on function public.owner_shop_state() from public, anon;
grant execute on function public.owner_shop_state() to authenticated;

create or replace function public.owner_shop_set_active(p_sku text, p_active boolean) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare skus text[]; n int; gr text[];
begin
  if not public.is_owner() then raise exception $q$Solo la Owner puede hacer esto$q$ using errcode = $q$42501$q$; end if;
  skus := public._shop_related(p_sku);
  update public.shop_items set active = p_active where sku = any (skus) and purged_at is null;
  get diagnostics n = row_count;
  select grants into gr from public.shop_items where sku = p_sku;
  insert into public.shop_removals (by_uid, action, skus, grants, users_affected) values (auth.uid(), case when p_active then $q$reactivar$q$ else $q$desactivar$q$ end, skus, gr, 0);
  return jsonb_build_object($q$ok$q$, true, $q$changed$q$, n);
end $fn$;
revoke all on function public.owner_shop_set_active(text, boolean) from public, anon;
grant execute on function public.owner_shop_set_active(text, boolean) to authenticated;

create or replace function public.owner_shop_purge(p_sku text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare skus text[]; gr text[]; n int;
begin
  if not public.is_owner() then raise exception $q$Solo la Owner puede hacer esto$q$ using errcode = $q$42501$q$; end if;
  skus := public._shop_related(p_sku);
  select grants into gr from public.shop_items where sku = p_sku;
  update public.shop_items set active = false, purged_at = coalesce(purged_at, now()) where sku = any (skus);
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set
    items = array(select x from unnest(coalesce(items, array[]::text[])) x where not (x = any (gr))),
    cos_top = case when cos_top = any (gr) then null else cos_top end,
    cos_adj = case when cos_adj is null then null else (select coalesce(jsonb_agg(e), $q$[]$q$::jsonb) from jsonb_array_elements(cos_adj) e where not ((e ->> $q$k$q$) = any (gr))) end,
    pet = case when pet is not null and (pet = any (gr) or $q$pet:$q$ || pet = any (gr)) then null else pet end
  where coalesce(items, array[]::text[]) && gr
     or cos_top = any (gr)
     or (cos_adj is not null and exists (select 1 from jsonb_array_elements(cos_adj) e where (e ->> $q$k$q$) = any (gr)))
     or (pet is not null and (pet = any (gr) or $q$pet:$q$ || pet = any (gr)));
  get diagnostics n = row_count;
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
  insert into public.shop_removals (by_uid, action, skus, grants, users_affected) values (auth.uid(), $q$eliminar$q$, skus, gr, n);
  return jsonb_build_object($q$ok$q$, true, $q$accounts$q$, n, $q$skus$q$, to_jsonb(skus));
end $fn$;
revoke all on function public.owner_shop_purge(text) from public, anon;
grant execute on function public.owner_shop_purge(text) to authenticated;

select count(*) as gestion_cosmeticos_lista from pg_proc where proname in ($q$owner_shop_state$q$, $q$owner_shop_set_active$q$, $q$owner_shop_purge$q$);
