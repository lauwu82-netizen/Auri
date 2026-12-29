-- 183: Coleccion zodiacal en la tienda (12 signos x 3 marcos) y precio proporcional de los paquetes.
-- Cada pieza cuesta 120 AuriCoins y cada paquete de signo 300 (igual que los packs Coquette).
-- Si ya tienes algunas piezas de un paquete, el paquete cobra solo las que te faltan (precio del paquete x faltantes / total).

insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$pack:zod-aries$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-aries-d$q$, $q$cq:zod-aries-s$q$, $q$cq:zod-aries-b$q$], 101),
  ($q$cq:zod-aries-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-aries-d$q$], 102),
  ($q$cq:zod-aries-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-aries-s$q$], 103),
  ($q$cq:zod-aries-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-aries-b$q$], 104),
  ($q$pack:zod-tauro$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-tauro-d$q$, $q$cq:zod-tauro-s$q$, $q$cq:zod-tauro-b$q$], 105),
  ($q$cq:zod-tauro-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-tauro-d$q$], 106),
  ($q$cq:zod-tauro-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-tauro-s$q$], 107),
  ($q$cq:zod-tauro-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-tauro-b$q$], 108),
  ($q$pack:zod-geminis$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-geminis-d$q$, $q$cq:zod-geminis-s$q$, $q$cq:zod-geminis-b$q$], 109),
  ($q$cq:zod-geminis-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-geminis-d$q$], 110),
  ($q$cq:zod-geminis-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-geminis-s$q$], 111),
  ($q$cq:zod-geminis-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-geminis-b$q$], 112),
  ($q$pack:zod-cancer$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-cancer-d$q$, $q$cq:zod-cancer-s$q$, $q$cq:zod-cancer-b$q$], 113),
  ($q$cq:zod-cancer-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-cancer-d$q$], 114),
  ($q$cq:zod-cancer-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-cancer-s$q$], 115),
  ($q$cq:zod-cancer-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-cancer-b$q$], 116),
  ($q$pack:zod-leo$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-leo-d$q$, $q$cq:zod-leo-s$q$, $q$cq:zod-leo-b$q$], 117),
  ($q$cq:zod-leo-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-leo-d$q$], 118),
  ($q$cq:zod-leo-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-leo-s$q$], 119),
  ($q$cq:zod-leo-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-leo-b$q$], 120),
  ($q$pack:zod-virgo$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-virgo-d$q$, $q$cq:zod-virgo-s$q$, $q$cq:zod-virgo-b$q$], 121),
  ($q$cq:zod-virgo-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-virgo-d$q$], 122),
  ($q$cq:zod-virgo-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-virgo-s$q$], 123),
  ($q$cq:zod-virgo-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-virgo-b$q$], 124),
  ($q$pack:zod-libra$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-libra-d$q$, $q$cq:zod-libra-s$q$, $q$cq:zod-libra-b$q$], 125),
  ($q$cq:zod-libra-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-libra-d$q$], 126),
  ($q$cq:zod-libra-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-libra-s$q$], 127),
  ($q$cq:zod-libra-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-libra-b$q$], 128),
  ($q$pack:zod-escorpio$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-escorpio-d$q$, $q$cq:zod-escorpio-s$q$, $q$cq:zod-escorpio-b$q$], 129),
  ($q$cq:zod-escorpio-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-escorpio-d$q$], 130),
  ($q$cq:zod-escorpio-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-escorpio-s$q$], 131),
  ($q$cq:zod-escorpio-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-escorpio-b$q$], 132),
  ($q$pack:zod-sagitario$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-sagitario-d$q$, $q$cq:zod-sagitario-s$q$, $q$cq:zod-sagitario-b$q$], 133),
  ($q$cq:zod-sagitario-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-sagitario-d$q$], 134),
  ($q$cq:zod-sagitario-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-sagitario-s$q$], 135),
  ($q$cq:zod-sagitario-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-sagitario-b$q$], 136),
  ($q$pack:zod-capricornio$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-capricornio-d$q$, $q$cq:zod-capricornio-s$q$, $q$cq:zod-capricornio-b$q$], 137),
  ($q$cq:zod-capricornio-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-capricornio-d$q$], 138),
  ($q$cq:zod-capricornio-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-capricornio-s$q$], 139),
  ($q$cq:zod-capricornio-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-capricornio-b$q$], 140),
  ($q$pack:zod-acuario$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-acuario-d$q$, $q$cq:zod-acuario-s$q$, $q$cq:zod-acuario-b$q$], 141),
  ($q$cq:zod-acuario-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-acuario-d$q$], 142),
  ($q$cq:zod-acuario-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-acuario-s$q$], 143),
  ($q$cq:zod-acuario-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-acuario-b$q$], 144),
  ($q$pack:zod-piscis$q$, $q$zodiaco$q$, 300, null, array[$q$cq:zod-piscis-d$q$, $q$cq:zod-piscis-s$q$, $q$cq:zod-piscis-b$q$], 145),
  ($q$cq:zod-piscis-d$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-piscis-d$q$], 146),
  ($q$cq:zod-piscis-s$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-piscis-s$q$], 147),
  ($q$cq:zod-piscis-b$q$, $q$zodiaco$q$, 120, null, array[$q$cq:zod-piscis-b$q$], 148)
on conflict (sku) do nothing;

create or replace function public.shop_buy(p_sku text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); it public.shop_items; cost int; have text[]; n int; falta int; total int;
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  select * into it from public.shop_items where sku = p_sku and active;
  if not found then raise exception $q$Ese cosmetico no esta disponible$q$; end if;
  select items into have from public.profiles where id = me for update;
  if it.grants <@ coalesce(have, array[]::text[]) then raise exception $q$Ya lo tienes$q$; end if;
  cost := case when it.offer_price is not null and p_sku = any (public.shop_my_offers()) then it.offer_price else it.price end;
  total := coalesce(array_length(it.grants, 1), 0);
  select count(*) into falta from unnest(it.grants) g where not (g = any (coalesce(have, array[]::text[])));
  if total > 1 and falta > 0 and falta < total then cost := round(cost::numeric * falta / total)::int; end if;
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

select count(*) as piezas_zodiaco from public.shop_items where cat = $q$zodiaco$q$;
