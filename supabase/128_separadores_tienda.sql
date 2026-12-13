-- Separadores en la tienda: 8 diseños a 50 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$sep:flor$q$, $q$lectura$q$, 50, null, array[$q$sep:flor$q$], 10),
  ($q$sep:rombos$q$, $q$lectura$q$, 50, null, array[$q$sep:rombos$q$], 11),
  ($q$sep:ramita$q$, $q$lectura$q$, 50, null, array[$q$sep:ramita$q$], 12),
  ($q$sep:sol$q$, $q$lectura$q$, 50, null, array[$q$sep:sol$q$], 13),
  ($q$sep:sakura$q$, $q$lectura$q$, 50, null, array[$q$sep:sakura$q$], 14),
  ($q$sep:libro$q$, $q$lectura$q$, 50, null, array[$q$sep:libro$q$], 15),
  ($q$sep:corona$q$, $q$lectura$q$, 50, null, array[$q$sep:corona$q$], 16),
  ($q$sep:taza$q$, $q$lectura$q$, 50, null, array[$q$sep:taza$q$], 17)
on conflict (sku) do nothing;
