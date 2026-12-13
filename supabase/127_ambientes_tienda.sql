-- Ambientes de lectura en la tienda: estrellas, luciérnagas y pétalos a 150 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$amb:stars$q$, $q$lectura$q$, 150, null, array[$q$amb:stars$q$], 6),
  ($q$amb:fireflies$q$, $q$lectura$q$, 150, null, array[$q$amb:fireflies$q$], 7),
  ($q$amb:petals$q$, $q$lectura$q$, 150, null, array[$q$amb:petals$q$], 8)
on conflict (sku) do nothing;
