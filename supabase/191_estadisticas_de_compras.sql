-- 191: Estadisticas de compras para la Owner (quien compra mas y quien menos, que cosmeticos se llevan mas).
-- Solo la Owner puede llamar esta funcion. Usa lo que ya se guarda: compras en la tienda (AuriCoins) y pagos confirmados.
create or replace function public.owner_purchase_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare res jsonb;
begin
  if not public.is_owner() then raise exception $q$Solo la Owner puede ver esto$q$ using errcode = $q$42501$q$; end if;
  res := jsonb_build_object(
    $q$users$q$, (select coalesce(jsonb_agg(x order by x.usd desc, x.coins desc, x.n desc), $q$[]$q$::jsonb) from (
        select p.id as uid, p.name, p.username, coalesce(c.n, 0) as n, coalesce(c.coins, 0) as coins, coalesce(d.usd, 0) as usd
        from public.profiles p
        left join (select uid, count(*) as n, -sum(delta) as coins from public.coin_ledger where reason in ($q$tienda$q$, $q$sprite_sorpresa$q$) and delta < 0 group by uid) c on c.uid = p.id
        left join (select uid, sum(usd) as usd from public.payments where status = $q$paid$q$ and uid is not null group by uid) d on d.uid = p.id
        where c.uid is not null or d.uid is not null) x),
    $q$accounts$q$, (select count(*) from public.profiles),
    $q$items$q$, (select coalesce(jsonb_agg(x order by x.n desc), $q$[]$q$::jsonb) from (
        select ref as sku, count(*) as n from public.coin_ledger where reason = $q$tienda$q$ and delta < 0 and ref is not null group by ref order by count(*) desc limit 12) x),
    $q$recent$q$, (select coalesce(jsonb_agg(x order by x.at desc), $q$[]$q$::jsonb) from (
        select l.uid, p.name, p.username, l.ref as sku, -l.delta as cost, l.created_at as at
        from public.coin_ledger l join public.profiles p on p.id = l.uid
        where l.reason = $q$tienda$q$ and l.delta < 0 order by l.created_at desc limit 40) x));
  return res;
end $fn$;
revoke all on function public.owner_purchase_stats() from public, anon;
grant execute on function public.owner_purchase_stats() to authenticated;

select count(*) as estadisticas_listo from pg_proc where proname = $q$owner_purchase_stats$q$;
