-- Prueba de VIP con @dani: le quita el VIP y deja la cuenta lista para COMPRARLO otra vez desde la tienda.
-- Quita: el VIP, sus pagos de VIP, los paquetes de VIP reclamados y las piezas de esos paquetes.
-- Conserva: el acceso a la tienda (tester:store), sus demas cosmeticos, gemas, monedas y personajes.
-- Para otra cuenta, cambia 'dani' en la primera linea.
do $fn$
declare u uuid;
begin
  select id into u from public.profiles where lower(username) = lower($q$dani$q$);
  if u is null then raise exception $q$No encuentro la cuenta @dani$q$; end if;

  delete from public.vip_pack_claims where uid = u;
  delete from public.payments where uid = u and kind = $q$vip$q$;

  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set
    vip_until = null, name_font = null, name_color = null, chat_skin = null,
    banner_shape = case when ($q$bshape:$q$ || coalesce(banner_shape, $q$$q$)) in (select unnest(items) from public.vip_packs) then $q$$q$ else banner_shape end,
    items = (
      select coalesce(array_agg(x), array[]::text[]) from unnest(coalesce(items, array[]::text[])) x
      where x not in (select unnest(items) from public.vip_packs)
    )
  where id = u;
  -- asegura el acceso a la tienda para poder comprar
  update public.profiles set items = array_append(items, $q$tester:store$q$)
  where id = u and not ($q$tester:store$q$ = any(items));
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
end $fn$;
