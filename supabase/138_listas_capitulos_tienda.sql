-- Listas de capítulos para escritores en la tienda (Escritura): todas a 50 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$cskin:indice$q$,    $q$lectura$q$, 50, null, array[$q$cskin:indice$q$],    80),
  ($q$cskin:fichas$q$,    $q$lectura$q$, 50, null, array[$q$cskin:fichas$q$],    81),
  ($q$cskin:hilo$q$,      $q$lectura$q$, 50, null, array[$q$cskin:hilo$q$],      82),
  ($q$cskin:pergamino$q$, $q$lectura$q$, 50, null, array[$q$cskin:pergamino$q$], 83),
  ($q$cskin:corcho$q$,    $q$lectura$q$, 50, null, array[$q$cskin:corcho$q$],    84),
  ($q$cskin:cuaderno$q$,  $q$lectura$q$, 50, null, array[$q$cskin:cuaderno$q$],  85),
  ($q$cskin:minimal$q$,   $q$lectura$q$, 50, null, array[$q$cskin:minimal$q$],   86),
  ($q$cskin:pastel$q$,    $q$lectura$q$, 50, null, array[$q$cskin:pastel$q$],    87),
  ($q$cskin:nocturno$q$,  $q$lectura$q$, 50, null, array[$q$cskin:nocturno$q$],  88)
on conflict (sku) do nothing;
