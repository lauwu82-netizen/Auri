-- Agrega la mascota 8-bit de Auri al paquete «Gala de Auri» (febrero 2027).
update public.vip_packs
set items = array[$q$cq:galaorejas$q$, $q$cq:galapluma$q$, $q$cq:galanube$q$, $q$pet:auri$q$]
where id = $q$2027-02$q$;
