-- Tres skins de chat nuevas para la tienda (se pagan con AuriCoins): Cuervo gotico, Michis y Arcoiris pastel
-- Ejecutar en una consulta nueva del SQL Editor (con el traductor de Safari apagado).
insert into public.shop_items (sku, cat, price, offer_price, grants, sort) values
  ($q$skin:cuervo$q$, $q$skins$q$, 300, null, array[$q$skin:cuervo$q$], 7),
  ($q$skin:michis$q$, $q$skins$q$, 300, null, array[$q$skin:michis$q$], 8),
  ($q$skin:arcoiris$q$, $q$skins$q$, 300, null, array[$q$skin:arcoiris$q$], 9)
on conflict (sku) do update set cat = excluded.cat, price = excluded.price, grants = excluded.grants, active = true, sort = excluded.sort;

create or replace function public.skin_name(p text) returns text language sql immutable as
$fn$ select case p when 'kawaii' then 'Kawaii' when 'retro' then 'Retro 2000' when 'victoriano' then 'Victoriano' when 'antiguo' then 'Antiguo'
                 when 'futurista' then 'Cyberpunk' when 'sanvalentin' then 'San Valentín' when 'misterio' then 'Misterio nocturno'
                 when 'cuervo' then 'Cuervo gótico' when 'michis' then 'Michis' when 'arcoiris' then 'Arcoíris pastel' end $fn$;
