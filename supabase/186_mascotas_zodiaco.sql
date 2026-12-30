-- Mascotas del zodiaco: 12 mascotas 8-bit (una por signo) a 250 AuriCoins, como las demas mascotas de la tienda
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$pet:zod-aries$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-aries$q$], 20),
  ($q$pet:zod-tauro$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-tauro$q$], 21),
  ($q$pet:zod-geminis$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-geminis$q$], 22),
  ($q$pet:zod-cancer$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-cancer$q$], 23),
  ($q$pet:zod-leo$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-leo$q$], 24),
  ($q$pet:zod-virgo$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-virgo$q$], 25),
  ($q$pet:zod-libra$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-libra$q$], 26),
  ($q$pet:zod-escorpio$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-escorpio$q$], 27),
  ($q$pet:zod-sagitario$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-sagitario$q$], 28),
  ($q$pet:zod-capricornio$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-capricornio$q$], 29),
  ($q$pet:zod-acuario$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-acuario$q$], 30),
  ($q$pet:zod-piscis$q$, $q$mascotas$q$, 250, null, array[$q$pet:zod-piscis$q$], 31)
on conflict (sku) do nothing;

select count(*) as mascotas_zodiaco from public.shop_items where sku like $q$pet:zod-%$q$;
