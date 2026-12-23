-- SOLO PARA PROBAR: adelanta el paquete «Gala de Auri» a este mes (diciembre 2026) para que quien compre VIP mensual/anual hoy lo reciba.
-- El paquete se entrega a quien compra VIP en el MISMO mes en que "empieza" (starts). Estaba puesto en febrero 2027, por eso hoy no salia nada.
-- Cuando termines de probar y antes del lanzamiento, devuelvelo a febrero con la segunda sentencia (la que dice "VOLVER").
update public.vip_packs set starts = $q$2026-12-01$q$::date where id = $q$2027-02$q$;

-- VOLVER A FEBRERO (correr solo al terminar las pruebas):
-- update public.vip_packs set starts = $q$2027-02-01$q$::date where id = $q$2027-02$q$;
