-- 194: Compensacion cuando la Owner elimina un cosmetico para siempre.
-- A cada cuenta que lo compro con AuriCoins le llega un aviso con dos opciones:
--   1) reembolso de lo que pago, o 2) recibir el mismo cosmetico rediseñado cuando exista.
-- Sea cual sea la opcion, recibe 50 AuriCoins extra por las molestias.
-- Reemplaza la funcion owner_shop_purge del SQL 193 (ahora recibe tambien el nombre para el aviso).

create table if not exists public.shop_compensations (
  id uuid primary key default gen_random_uuid(),
  uid uuid not null references public.profiles(id) on delete cascade,
  orig_sku text not null,
  name text not null default $q$$q$,
  refund int not null default 0,
  bonus int not null default 50,
  status text not null default $q$pending$q$ check (status in ($q$pending$q$, $q$refund$q$, $q$redesign$q$, $q$delivered$q$)),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
alter table public.shop_compensations enable row level security;
drop policy if exists comp_own on public.shop_compensations;
create policy comp_own on public.shop_compensations for select to authenticated using (uid = auth.uid());
revoke insert, update, delete on public.shop_compensations from anon, authenticated;

drop function if exists public.owner_shop_purge(text);
create or replace function public.owner_shop_purge(p_sku text, p_name text default $q$$q$) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare skus text[]; gr text[]; n int; nc int := 0; r record; cid uuid; me uuid := auth.uid();
begin
  if not public.is_owner() then raise exception $q$Solo la Owner puede hacer esto$q$ using errcode = $q$42501$q$; end if;
  skus := public._shop_related(p_sku);
  select grants into gr from public.shop_items where sku = p_sku;
  -- quien lo compro con AuriCoins y cuanto pago (se calcula antes de quitarlo)
  create temp table _comp on commit drop as
    select l.uid, -sum(l.delta) as refund from public.coin_ledger l
     where l.reason = $q$tienda$q$ and l.delta < 0 and l.ref = any (skus) and l.uid <> me group by l.uid having -sum(l.delta) > 0;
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
  for r in select * from _comp loop
    insert into public.shop_compensations (uid, orig_sku, name, refund) values (r.uid, p_sku, coalesce(nullif(p_name, $q$$q$), p_sku), r.refund) returning id into cid;
    insert into public.notifications (user_id, type, extra, xv, href)
      values (r.uid, $q$sys$q$, $q$Retiramos «{name}» de la tienda. Elige tu compensación: reembolso o la versión rediseñada, más 50 AuriCoins extra.$q$, jsonb_build_object($q$name$q$, coalesce(nullif(p_name, $q$$q$), p_sku)), $q$#/compensacion/$q$ || cid::text);
    nc := nc + 1;
  end loop;
  insert into public.shop_removals (by_uid, action, skus, grants, users_affected) values (me, $q$eliminar$q$, skus, gr, n);
  return jsonb_build_object($q$ok$q$, true, $q$accounts$q$, n, $q$compensations$q$, nc, $q$skus$q$, to_jsonb(skus));
end $fn$;
revoke all on function public.owner_shop_purge(text, text) from public, anon;
grant execute on function public.owner_shop_purge(text, text) to authenticated;

create or replace function public.comp_get(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare c public.shop_compensations;
begin
  select * into c from public.shop_compensations where id = p_id and uid = auth.uid();
  if not found then raise exception $q$No encontramos esta compensacion$q$; end if;
  return jsonb_build_object($q$name$q$, c.name, $q$refund$q$, c.refund, $q$bonus$q$, c.bonus, $q$status$q$, c.status);
end $fn$;
revoke all on function public.comp_get(uuid) from public, anon;
grant execute on function public.comp_get(uuid) to authenticated;

create or replace function public.comp_choose(p_id uuid, p_choice text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); c public.shop_compensations; gain int; n int;
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  if p_choice not in ($q$refund$q$, $q$redesign$q$) then raise exception $q$Opcion no valida$q$; end if;
  select * into c from public.shop_compensations where id = p_id and uid = me for update;
  if not found then raise exception $q$No encontramos esta compensacion$q$; end if;
  if c.status <> $q$pending$q$ then raise exception $q$Ya elegiste tu compensacion$q$; end if;
  gain := c.bonus + case when p_choice = $q$refund$q$ then c.refund else 0 end;
  update public.wallets set coins = coins + gain, updated_at = now() where uid = me;
  get diagnostics n = row_count;
  if n = 0 then insert into public.wallets (uid, coins) values (me, gain); end if;
  insert into public.coin_ledger (uid, delta, reason, ref) values (me, gain, $q$compensacion$q$, c.orig_sku);
  update public.shop_compensations set status = p_choice, resolved_at = now() where id = c.id;
  return jsonb_build_object($q$ok$q$, true, $q$coins$q$, gain, $q$choice$q$, p_choice);
end $fn$;
revoke all on function public.comp_choose(uuid, text) from public, anon;
grant execute on function public.comp_choose(uuid, text) to authenticated;

-- Cuando el cosmetico rediseñado ya este en la tienda, la Owner lo entrega a todas las cuentas que eligieron «rediseñado».
-- Uso:  select public.owner_comp_deliver('sku-original', 'sku-nuevo');
create or replace function public.owner_comp_deliver(p_orig text, p_new text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare gr text[]; r record; nm text; n int := 0;
begin
  if not public.is_owner() then raise exception $q$Solo la Owner puede hacer esto$q$ using errcode = $q$42501$q$; end if;
  select grants into gr from public.shop_items where sku = p_new;
  if gr is null then raise exception $q$El cosmetico nuevo no existe en la tienda$q$; end if;
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  for r in select * from public.shop_compensations where orig_sku = p_orig and status = $q$redesign$q$ loop
    update public.profiles set items = (select coalesce(array_agg(distinct x), array[]::text[]) from unnest(coalesce(items, array[]::text[]) || gr) as x) where id = r.uid;
    update public.shop_compensations set status = $q$delivered$q$ where id = r.id;
    insert into public.notifications (user_id, type, extra, xv) values (r.uid, $q$sys$q$, $q$Ya tienes la versión rediseñada de «{name}». Búscala en tu inventario.$q$, jsonb_build_object($q$name$q$, r.name));
    n := n + 1;
  end loop;
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
  return jsonb_build_object($q$ok$q$, true, $q$delivered$q$, n);
end $fn$;
revoke all on function public.owner_comp_deliver(text, text) from public, anon;
grant execute on function public.owner_comp_deliver(text, text) to authenticated;

select count(*) as compensacion_lista from pg_proc where proname in ($q$owner_shop_purge$q$, $q$comp_get$q$, $q$comp_choose$q$, $q$owner_comp_deliver$q$);
