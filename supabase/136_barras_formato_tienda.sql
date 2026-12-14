-- Barras de formato del editor en la tienda (Escritura): 50 o 100 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$fskin:tela$q$,     $q$lectura$q$, 50,  null, array[$q$fskin:tela$q$],     60),
  ($q$fskin:linea$q$,    $q$lectura$q$, 50,  null, array[$q$fskin:linea$q$],    61),
  ($q$fskin:burbujas$q$, $q$lectura$q$, 50,  null, array[$q$fskin:burbujas$q$], 62),
  ($q$fskin:washi$q$,    $q$lectura$q$, 50,  null, array[$q$fskin:washi$q$],    63),
  ($q$fskin:madera$q$,   $q$lectura$q$, 100, null, array[$q$fskin:madera$q$],   64),
  ($q$fskin:teclas$q$,   $q$lectura$q$, 100, null, array[$q$fskin:teclas$q$],   65),
  ($q$fskin:noche$q$,    $q$lectura$q$, 100, null, array[$q$fskin:noche$q$],    66)
on conflict (sku) do nothing;
