-- Resaltadores en la tienda: 4 a 50 AuriCoins y el de color fluido a 100
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$hl:nube$q$, $q$lectura$q$, 50, null, array[$q$hl:nube$q$], 20),
  ($q$hl:punta$q$, $q$lectura$q$, 50, null, array[$q$hl:punta$q$], 21),
  ($q$hl:arcoiris$q$, $q$lectura$q$, 50, null, array[$q$hl:arcoiris$q$], 22),
  ($q$hl:estrellas$q$, $q$lectura$q$, 50, null, array[$q$hl:estrellas$q$], 23),
  ($q$hl:fluido$q$, $q$lectura$q$, 100, null, array[$q$hl:fluido$q$], 24)
on conflict (sku) do nothing;
