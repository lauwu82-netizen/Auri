-- Borra los guiones y fondos guardados de la novela visual para que se vuelvan a crear con el motor nuevo.
-- Los guiones viejos (pocas emociones) y los fondos góticos quedaron en caché y se seguían mostrando.
-- Es seguro correrlo varias veces: lo único que hace es obligar a generar de nuevo la próxima vez que alguien lea.
delete from public.vn_scripts;
delete from public.vn_assets;
