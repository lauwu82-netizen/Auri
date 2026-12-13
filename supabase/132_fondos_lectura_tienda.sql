-- Fondos de lectura con dibujo en la tienda: 6 a 100 AuriCoins cada uno
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$rbg:estrellada$q$, $q$lectura$q$, 100, null, array[$q$rbg:estrellada$q$], 30),
  ($q$rbg:atardecer$q$, $q$lectura$q$, 100, null, array[$q$rbg:atardecer$q$], 31),
  ($q$rbg:acuarela$q$, $q$lectura$q$, 100, null, array[$q$rbg:acuarela$q$], 32),
  ($q$rbg:jardin$q$, $q$lectura$q$, 100, null, array[$q$rbg:jardin$q$], 33),
  ($q$rbg:otono$q$, $q$lectura$q$, 100, null, array[$q$rbg:otono$q$], 34),
  ($q$rbg:oceano$q$, $q$lectura$q$, 100, null, array[$q$rbg:oceano$q$], 35)
on conflict (sku) do nothing;
