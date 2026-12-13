-- Barras de progreso en la tienda: 8 diseños a 50 AuriCoins
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$prog:puntitos$q$, $q$lectura$q$, 50, null, array[$q$prog:puntitos$q$], 30),
  ($q$prog:luna$q$, $q$lectura$q$, 50, null, array[$q$prog:luna$q$], 31),
  ($q$prog:estrella$q$, $q$lectura$q$, 50, null, array[$q$prog:estrella$q$], 32),
  ($q$prog:rayas$q$, $q$lectura$q$, 50, null, array[$q$prog:rayas$q$], 33),
  ($q$prog:onda$q$, $q$lectura$q$, 50, null, array[$q$prog:onda$q$], 34),
  ($q$prog:huellitas$q$, $q$lectura$q$, 50, null, array[$q$prog:huellitas$q$], 35),
  ($q$prog:arcoiris$q$, $q$lectura$q$, 50, null, array[$q$prog:arcoiris$q$], 36),
  ($q$prog:cometa$q$, $q$lectura$q$, 50, null, array[$q$prog:cometa$q$], 37)
on conflict (sku) do nothing;
