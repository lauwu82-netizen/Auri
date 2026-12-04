-- Formas de banner: columna para la forma elegida y 5 formas en la tienda (150 AuriCoins cada una)
alter table public.profiles add column if not exists banner_shape text not null default '';
alter table public.profiles drop constraint if exists profiles_banner_shape_chk;
alter table public.profiles add constraint profiles_banner_shape_chk check (banner_shape in ($q$$q$, $q$ondas$q$, $q$nube$q$, $q$feston$q$, $q$petalos$q$, $q$gotico$q$));

insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$bshape:ondas$q$, $q$bordes$q$, 150, null, array[$q$bshape:ondas$q$], 1),
  ($q$bshape:nube$q$, $q$bordes$q$, 150, null, array[$q$bshape:nube$q$], 2),
  ($q$bshape:feston$q$, $q$bordes$q$, 150, null, array[$q$bshape:feston$q$], 3),
  ($q$bshape:petalos$q$, $q$bordes$q$, 150, null, array[$q$bshape:petalos$q$], 4),
  ($q$bshape:gotico$q$, $q$bordes$q$, 150, null, array[$q$bshape:gotico$q$], 5)
on conflict (sku) do nothing;
