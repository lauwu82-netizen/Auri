-- Chat siempre abierto entre la Owner y las cuentas colaboradoras (sin solicitud de mensaje).
-- Se respetan los bloqueos y la regla de edad (ambas personas deben ser mayores de edad).
create or replace function public.can_dm(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as $fn$
  select a <> b and not public.dm_blocked(a, b) and (
    (not public.is_adult(a) and not public.is_adult(b)
      and exists (select 1 from public.follows where follower = a and followee = b)
      and exists (select 1 from public.follows where follower = b and followee = a))
    or
    (public.is_adult(a) and public.is_adult(b)
      and exists (select 1 from public.dm_requests where status = 'accepted' and ((sender = a and recipient = b) or (sender = b and recipient = a))))
    or
    -- Owner <-> colaboradora
    (public.is_adult(a) and public.is_adult(b) and (
      (exists (select 1 from public.profiles where id = a and role = 'OWNER') and exists (select 1 from public.profiles where id = b and collab))
      or
      (exists (select 1 from public.profiles where id = b and role = 'OWNER') and exists (select 1 from public.profiles where id = a and collab))))
  )
$fn$;
