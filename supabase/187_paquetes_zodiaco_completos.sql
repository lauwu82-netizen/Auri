-- 187: Los paquetes del zodiaco ahora incluyen 5 cosas (3 adornos de foto, 1 separador y 1 mascota) y cuestan 500 AuriCoins.
-- Quien ya tenia alguna pieza paga solo lo que falta (precio proporcional de shop_buy).
update public.shop_items s
   set price = 500, offer_price = null, grants = v.g
  from (values
  ($q$pack:zod-aries$q$, array[$q$cq:zod-aries-d$q$, $q$cq:zod-aries-s$q$, $q$cq:zod-aries-b$q$, $q$sep:zod-aries$q$, $q$pet:zod-aries$q$]),
  ($q$pack:zod-tauro$q$, array[$q$cq:zod-tauro-d$q$, $q$cq:zod-tauro-s$q$, $q$cq:zod-tauro-b$q$, $q$sep:zod-tauro$q$, $q$pet:zod-tauro$q$]),
  ($q$pack:zod-geminis$q$, array[$q$cq:zod-geminis-d$q$, $q$cq:zod-geminis-s$q$, $q$cq:zod-geminis-b$q$, $q$sep:zod-geminis$q$, $q$pet:zod-geminis$q$]),
  ($q$pack:zod-cancer$q$, array[$q$cq:zod-cancer-d$q$, $q$cq:zod-cancer-s$q$, $q$cq:zod-cancer-b$q$, $q$sep:zod-cancer$q$, $q$pet:zod-cancer$q$]),
  ($q$pack:zod-leo$q$, array[$q$cq:zod-leo-d$q$, $q$cq:zod-leo-s$q$, $q$cq:zod-leo-b$q$, $q$sep:zod-leo$q$, $q$pet:zod-leo$q$]),
  ($q$pack:zod-virgo$q$, array[$q$cq:zod-virgo-d$q$, $q$cq:zod-virgo-s$q$, $q$cq:zod-virgo-b$q$, $q$sep:zod-virgo$q$, $q$pet:zod-virgo$q$]),
  ($q$pack:zod-libra$q$, array[$q$cq:zod-libra-d$q$, $q$cq:zod-libra-s$q$, $q$cq:zod-libra-b$q$, $q$sep:zod-libra$q$, $q$pet:zod-libra$q$]),
  ($q$pack:zod-escorpio$q$, array[$q$cq:zod-escorpio-d$q$, $q$cq:zod-escorpio-s$q$, $q$cq:zod-escorpio-b$q$, $q$sep:zod-escorpio$q$, $q$pet:zod-escorpio$q$]),
  ($q$pack:zod-sagitario$q$, array[$q$cq:zod-sagitario-d$q$, $q$cq:zod-sagitario-s$q$, $q$cq:zod-sagitario-b$q$, $q$sep:zod-sagitario$q$, $q$pet:zod-sagitario$q$]),
  ($q$pack:zod-capricornio$q$, array[$q$cq:zod-capricornio-d$q$, $q$cq:zod-capricornio-s$q$, $q$cq:zod-capricornio-b$q$, $q$sep:zod-capricornio$q$, $q$pet:zod-capricornio$q$]),
  ($q$pack:zod-acuario$q$, array[$q$cq:zod-acuario-d$q$, $q$cq:zod-acuario-s$q$, $q$cq:zod-acuario-b$q$, $q$sep:zod-acuario$q$, $q$pet:zod-acuario$q$]),
  ($q$pack:zod-piscis$q$, array[$q$cq:zod-piscis-d$q$, $q$cq:zod-piscis-s$q$, $q$cq:zod-piscis-b$q$, $q$sep:zod-piscis$q$, $q$pet:zod-piscis$q$])
  ) as v(sku, g)
 where s.sku = v.sku;

select count(*) as paquetes_listos from public.shop_items where sku like $q$pack:zod-%$q$ and price = 500 and array_length(grants, 1) = 5;
