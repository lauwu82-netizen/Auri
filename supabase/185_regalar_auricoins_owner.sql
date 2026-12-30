-- Regalar AuriCoins desde Recompensas: solo la Owner. La otra persona recibe el aviso de regalo y lo reclama (mismo sistema de regalos de siempre).
-- Cantidad por regalo: de 1 a 5000. Es seguro correrlo mas de una vez.
create or replace function public.owner_gift_coins(p_username text, p_amount int) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); dest uuid; nm text; gid uuid;
begin
  if me is null or not public.is_owner() then raise exception $q$Solo la Owner puede regalar AuriCoins$q$; end if;
  if p_amount is null or p_amount < 1 or p_amount > 5000 then raise exception $q$La cantidad debe estar entre 1 y 5000$q$; end if;
  select id, name into dest, nm from public.profiles
    where lower(username) = lower(btrim(replace(coalesce(p_username, $q$$q$), $q$@$q$, $q$$q$)));
  if dest is null then raise exception $q$Ese usuario no existe$q$; end if;
  insert into public.purchase_gifts (from_uid, to_uid, kind, amount) values (me, dest, $q$monedas$q$, p_amount) returning id into gid;
  return jsonb_build_object($q$ok$q$, true, $q$name$q$, nm, $q$id$q$, gid);
end $fn$;
revoke all on function public.owner_gift_coins(text, int) from public, anon;
grant execute on function public.owner_gift_coins(text, int) to authenticated;

select count(*) as funcion_regalo_owner from pg_proc where proname = $q$owner_gift_coins$q$;
