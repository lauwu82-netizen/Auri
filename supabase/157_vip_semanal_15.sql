-- VIP semanal: el regalo de gemas cian al comprar sube de 10 a 15 (mensual 20 y anual 100 no cambian)
create or replace function public._vip_bonus(p_days int) returns int language sql immutable as $fn$
  select case p_days when 7 then 15 when 30 then 20 when 365 then 100 else 0 end
$fn$;
