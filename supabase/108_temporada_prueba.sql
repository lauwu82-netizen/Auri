-- La temporada de prueba (la del pase de San Valentín para tus pruebas) terminó con el cambio de mes.
-- La extiendo hasta el 31 de enero de 2027; el 1 de febrero entra sola la de San Valentín.
update public.pass_seasons
   set ends = $q$2027-01-31$q$::date
 where id = $q$prueba$q$;

select id, name, starts, ends from public.pass_seasons order by starts;
