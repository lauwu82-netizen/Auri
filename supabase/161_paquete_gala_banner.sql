-- Agrega el banner «Telón de gala» al paquete de febrero 2027.
update public.vip_packs
set items = array[$q$cq:galaorejas$q$, $q$cq:galapluma$q$, $q$cq:galanube$q$, $q$pet:auri$q$, $q$shape:camafeo$q$, $q$bshape:telon$q$]
where id = $q$2027-02$q$;
