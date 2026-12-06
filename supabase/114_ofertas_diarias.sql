-- Ofertas diarias de la tienda: cada dia (hora de Caracas) se escogen 6 cosmeticos al azar con 25% de descuento (minimo 100 monedas).
-- Se rotan solas la primera vez que alguien abre la tienda ese dia. Ejecutar en una consulta nueva del SQL Editor.
create table if not exists public.shop_meta (k text primary key, v text);
alter table public.shop_meta enable row level security;

create or replace function public.shop_offers_today() returns void
language plpgsql security definer set search_path = public as $fn$
declare today text := to_char(now() at time zone $q$America/Caracas$q$, $q$YYYY-MM-DD$q$);
begin
  perform pg_advisory_xact_lock(92014);
  if exists (select 1 from public.shop_meta where k = $q$offers_day$q$ and v = today) then return; end if;
  update public.shop_items set offer_price = null where offer_price is not null;
  update public.shop_items set offer_price = greatest(100, (round(price * 0.75 / 5) * 5)::int)
   where sku in (select sku from public.shop_items where active and price >= 120 order by random() limit 6)
     and greatest(100, (round(price * 0.75 / 5) * 5)::int) < price;
  insert into public.shop_meta (k, v) values ($q$offers_day$q$, today)
    on conflict (k) do update set v = excluded.v;
end $fn$;
revoke all on function public.shop_offers_today() from public;
grant execute on function public.shop_offers_today() to anon, authenticated;
