-- Ofertas diarias por persona: cada dia se preparan 20 candidatas al azar y cada cuenta ve SOLO 6 que todavia no tenga
-- (si ya compraste el conejo, no te sale otra vez: te sale otro cosmetico que no tengas). Ejecutar en una consulta nueva del SQL Editor.

create or replace function public.shop_offers_today() returns void
language plpgsql security definer set search_path = public as $fn$
declare today text := to_char(now() at time zone $q$America/Caracas$q$, $q$YYYY-MM-DD$q$);
begin
  perform pg_advisory_xact_lock(92014);
  if exists (select 1 from public.shop_meta where k = $q$offers_day$q$ and v = today) then return; end if;
  update public.shop_items set offer_price = null where offer_price is not null;
  update public.shop_items set offer_price = greatest(100, (round(price * 0.75 / 5) * 5)::int)
   where sku in (select sku from public.shop_items where active and price >= 120 order by random() limit 20)
     and greatest(100, (round(price * 0.75 / 5) * 5)::int) < price;
  insert into public.shop_meta (k, v) values ($q$offers_day$q$, today)
    on conflict (k) do update set v = excluded.v;
end $fn$;
revoke all on function public.shop_offers_today() from public;
grant execute on function public.shop_offers_today() to anon, authenticated;

-- Las 6 ofertas de ESTA cuenta: de las candidatas del dia, las que aun no tiene, en un orden fijo para ese dia.
create or replace function public.shop_my_offers() returns text[]
language plpgsql stable security definer set search_path = public as $fn$
declare me uuid := auth.uid(); have text[]; day text; r text[];
begin
  select coalesce(v, $q$$q$) into day from public.shop_meta where k = $q$offers_day$q$;
  select coalesce(items, array[]::text[]) into have from public.profiles where id = me;
  select coalesce(array_agg(sku), array[]::text[]) into r from (
    select sku from public.shop_items
     where active and offer_price is not null and not (grants <@ coalesce(have, array[]::text[]))
     order by md5(sku || coalesce(day, $q$$q$)) limit 6) s;
  return r;
end $fn$;
revoke all on function public.shop_my_offers() from public, anon;
grant execute on function public.shop_my_offers() to authenticated;

-- Al comprar, el descuento solo vale si el cosmetico es una de TUS 6 ofertas.
create or replace function public.shop_buy(p_sku text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); it public.shop_items; cost int; have text[]; n int;
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  select * into it from public.shop_items where sku = p_sku and active;
  if not found then raise exception $q$Ese cosmetico no esta disponible$q$; end if;
  select items into have from public.profiles where id = me for update;
  if it.grants <@ coalesce(have, array[]::text[]) then raise exception $q$Ya lo tienes$q$; end if;
  cost := case when it.offer_price is not null and p_sku = any (public.shop_my_offers()) then it.offer_price else it.price end;
  update public.wallets set coins = coins - cost, updated_at = now() where uid = me and coins >= cost;
  get diagnostics n = row_count;
  if n = 0 then raise exception $q$No tienes suficientes AuriCoins$q$; end if;
  insert into public.coin_ledger (uid, delta, reason, ref) values (me, -cost, $q$tienda$q$, it.sku);
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set items = (select coalesce(array_agg(distinct x), array[]::text[]) from unnest(coalesce(items, array[]::text[]) || it.grants) as x) where id = me;
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
  return jsonb_build_object($q$ok$q$, true, $q$cost$q$, cost);
end $fn$;
revoke all on function public.shop_buy(text) from public, anon;
grant execute on function public.shop_buy(text) to authenticated;

-- Para que hoy mismo se vuelvan a escoger con 20 candidatas:
delete from public.shop_meta where k = $q$offers_day$q$;
