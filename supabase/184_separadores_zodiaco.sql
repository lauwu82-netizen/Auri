-- Separadores del zodiaco: 12 diseños con color y volumen a 100 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$sep:zod-aries$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-aries$q$], 150),
  ($q$sep:zod-tauro$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-tauro$q$], 151),
  ($q$sep:zod-geminis$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-geminis$q$], 152),
  ($q$sep:zod-cancer$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-cancer$q$], 153),
  ($q$sep:zod-leo$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-leo$q$], 154),
  ($q$sep:zod-virgo$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-virgo$q$], 155),
  ($q$sep:zod-libra$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-libra$q$], 156),
  ($q$sep:zod-escorpio$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-escorpio$q$], 157),
  ($q$sep:zod-sagitario$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-sagitario$q$], 158),
  ($q$sep:zod-capricornio$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-capricornio$q$], 159),
  ($q$sep:zod-acuario$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-acuario$q$], 160),
  ($q$sep:zod-piscis$q$, $q$lectura$q$, 100, null, array[$q$sep:zod-piscis$q$], 161)
on conflict (sku) do nothing;

select count(*) as separadores_zodiaco from public.shop_items where sku like $q$sep:zod-%$q$;
