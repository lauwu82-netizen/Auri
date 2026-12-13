-- Skins de encabezado de capitulo en la tienda de lectura: 100 o 150 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$head:filete$q$,  $q$lectura$q$, 100, null, array[$q$head:filete$q$],  50),
  ($q$head:romano$q$,  $q$lectura$q$, 100, null, array[$q$head:romano$q$],  51),
  ($q$head:marco$q$,   $q$lectura$q$, 150, null, array[$q$head:marco$q$],   52),
  ($q$head:cinta$q$,   $q$lectura$q$, 150, null, array[$q$head:cinta$q$],   53),
  ($q$head:fondo$q$,   $q$lectura$q$, 100, null, array[$q$head:fondo$q$],   54),
  ($q$head:sello$q$,   $q$lectura$q$, 150, null, array[$q$head:sello$q$],   55),
  ($q$head:lateral$q$, $q$lectura$q$, 100, null, array[$q$head:lateral$q$], 56)
on conflict (sku) do nothing;
