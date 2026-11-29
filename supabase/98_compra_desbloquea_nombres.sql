-- Cualquier compra con dinero real desbloquea para siempre los estilos del nombre (item 'namefonts').
-- Se agrega dentro de pay_credit y se rellenan las compras que ya estaban pagadas.
create or replace function public.pay_credit(p_order text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare p public.payments;
begin
  select * into p from public.payments where order_id = p_order for update;
  if not found then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$no existe$q$); end if;
  if p.status = $q$paid$q$ then return jsonb_build_object($q$ok$q$, true, $q$already$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount); end if;
  if p.status <> $q$created$q$ then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$estado$q$); end if;
  perform public._wallet_ensure(p.uid);
  if p.kind = $q$gemas$q$ then
    update public.wallets set cyan = cyan + p.amount * 4, updated_at = now() where uid = p.uid;
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, p.amount * 4, $q$compra$q$, $q$pay:$q$ || p.order_id);
  else
    update public.wallets set coins = coins + p.amount, updated_at = now() where uid = p.uid;
    insert into public.coin_ledger (uid, delta, reason, ref) values (p.uid, p.amount, $q$compra$q$, $q$pay:$q$ || p.order_id);
  end if;
  update public.payments set status = $q$paid$q$, paid_at = now() where order_id = p_order;
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set items = (select coalesce(array_agg(distinct x), array[]::text[]) from unnest(coalesce(items, array[]::text[]) || array[$q$namefonts$q$]) as x) where id = p.uid;
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
  return jsonb_build_object($q$ok$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount);
end $fn$;
revoke all on function public.pay_credit(text) from public, anon, authenticated;
grant execute on function public.pay_credit(text) to service_role;

-- Relleno: quien ya haya pagado antes también los recibe.
do $fn$
begin
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles pr set items = (select coalesce(array_agg(distinct x), array[]::text[]) from unnest(coalesce(pr.items, array[]::text[]) || array[$q$namefonts$q$]) as x)
  where pr.id in (select uid from public.payments where status in ($q$paid$q$, $q$refunded$q$, $q$disputed$q$));
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
end $fn$;
