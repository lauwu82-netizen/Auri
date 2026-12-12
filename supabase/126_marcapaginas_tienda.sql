-- Marcapáginas en la tienda: 5 diseños a 50 AuriCoins cada uno
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$rib:hilodorado$q$, $q$lectura$q$, 50, null, array[$q$rib:hilodorado$q$], 1),
  ($q$rib:doblecinta$q$, $q$lectura$q$, 50, null, array[$q$rib:doblecinta$q$], 2),
  ($q$rib:lazo$q$, $q$lectura$q$, 50, null, array[$q$rib:lazo$q$], 3),
  ($q$rib:pastel$q$, $q$lectura$q$, 50, null, array[$q$rib:pastel$q$], 4),
  ($q$rib:pinza$q$, $q$lectura$q$, 50, null, array[$q$rib:pinza$q$], 5)
on conflict (sku) do nothing;
