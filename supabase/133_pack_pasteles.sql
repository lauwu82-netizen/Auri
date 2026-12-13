-- Pack de colores pasteles (Lavanda, Menta, Cielo niebla, Durazno): se vende junto a 100 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$pack:pasteles$q$, $q$lectura$q$, 100, null, array[$q$rbg:lavanda$q$, $q$rbg:menta$q$, $q$rbg:cielo$q$, $q$rbg:durazno$q$], 40)
on conflict (sku) do nothing;
