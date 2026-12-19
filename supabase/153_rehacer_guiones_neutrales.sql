-- Borra los guiones guardados de novela visual donde más del 60 % de los tramos quedaron en neutral.
-- La próxima vez que alguien lea ese capítulo, la IA lo prepara de nuevo con el lector arreglado.
delete from public.vn_scripts
where jsonb_typeof(script) = 'array'
  and (select count(*) filter (where e->>'emo' = 'neutral')::numeric / greatest(count(*), 1) from jsonb_array_elements(script) e) > 0.6;
