-- 192: Cuatro paquetes nuevos en la tienda: Cottagecore 1 y 2, Furry Lobo y Furry Zorro.
-- Cada pieza cuesta 120 AuriCoins y cada paquete 300 (si ya tienes piezas, el paquete cobra solo las que faltan, igual que el zodiaco).

insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$pack:cot1$q$, $q$cottagecore$q$, 300, null, array[$q$cq:cot-ramas$q$, $q$cq:cot-boina$q$, $q$cq:cot-bosque$q$], 201),
  ($q$cq:cot-ramas$q$, $q$cottagecore$q$, 120, null, array[$q$cq:cot-ramas$q$], 202),
  ($q$cq:cot-boina$q$, $q$cottagecore$q$, 120, null, array[$q$cq:cot-boina$q$], 203),
  ($q$cq:cot-bosque$q$, $q$cottagecore$q$, 120, null, array[$q$cq:cot-bosque$q$], 204),
  ($q$pack:cot2$q$, $q$cottagecore$q$, 300, null, array[$q$cq:cot-mariposas$q$, $q$cq:cot-bellota$q$, $q$cq:cot-alas$q$], 205),
  ($q$cq:cot-mariposas$q$, $q$cottagecore$q$, 120, null, array[$q$cq:cot-mariposas$q$], 206),
  ($q$cq:cot-bellota$q$, $q$cottagecore$q$, 120, null, array[$q$cq:cot-bellota$q$], 207),
  ($q$cq:cot-alas$q$, $q$cottagecore$q$, 120, null, array[$q$cq:cot-alas$q$], 208),
  ($q$pack:lobo$q$, $q$furry$q$, 300, null, array[$q$cq:lobo-orejas$q$, $q$cq:lobo-cola$q$, $q$cq:lobo-patas$q$], 209),
  ($q$cq:lobo-orejas$q$, $q$furry$q$, 120, null, array[$q$cq:lobo-orejas$q$], 210),
  ($q$cq:lobo-cola$q$, $q$furry$q$, 120, null, array[$q$cq:lobo-cola$q$], 211),
  ($q$cq:lobo-patas$q$, $q$furry$q$, 120, null, array[$q$cq:lobo-patas$q$], 212),
  ($q$pack:zorro$q$, $q$furry$q$, 300, null, array[$q$cq:zorro-orejas$q$, $q$cq:zorro-cola$q$, $q$cq:zorro-patas$q$], 213),
  ($q$cq:zorro-orejas$q$, $q$furry$q$, 120, null, array[$q$cq:zorro-orejas$q$], 214),
  ($q$cq:zorro-cola$q$, $q$furry$q$, 120, null, array[$q$cq:zorro-cola$q$], 215),
  ($q$cq:zorro-patas$q$, $q$furry$q$, 120, null, array[$q$cq:zorro-patas$q$], 216)
on conflict (sku) do update set cat = excluded.cat, price = excluded.price, offer_price = excluded.offer_price, grants = excluded.grants, sort = excluded.sort;

select count(*) as paquetes_nuevos from public.shop_items where cat in ($q$cottagecore$q$, $q$furry$q$);
