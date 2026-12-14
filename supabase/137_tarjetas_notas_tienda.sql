-- Tarjetas de notas en la tienda (Escritura): todas a 50 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$nskin:postit$q$,   $q$lectura$q$, 50, null, array[$q$nskin:postit$q$],   70),
  ($q$nskin:cuaderno$q$, $q$lectura$q$, 50, null, array[$q$nskin:cuaderno$q$], 71),
  ($q$nskin:kraft$q$,    $q$lectura$q$, 50, null, array[$q$nskin:kraft$q$],    72),
  ($q$nskin:pizarra$q$,  $q$lectura$q$, 50, null, array[$q$nskin:pizarra$q$],  73),
  ($q$nskin:polaroid$q$, $q$lectura$q$, 50, null, array[$q$nskin:polaroid$q$], 74),
  ($q$nskin:espiral$q$,  $q$lectura$q$, 50, null, array[$q$nskin:espiral$q$],  75),
  ($q$nskin:pastel$q$,   $q$lectura$q$, 50, null, array[$q$nskin:pastel$q$],   76)
on conflict (sku) do nothing;
