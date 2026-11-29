-- Al eliminar una cuenta, los registros de pago se conservan SIN identificar a la persona (uid queda vacio).
-- Asi sirven para disputas, reembolsos e impuestos, pero ya no dicen de quien son.
alter table public.payments alter column uid drop not null;
alter table public.payments drop constraint if exists payments_uid_fkey;
alter table public.payments add constraint payments_uid_fkey foreign key (uid) references public.profiles(id) on delete set null;

-- pay_reverse: si el pago ya no tiene cuenta (se elimino), solo se marca el estado
create or replace function public.pay_reverse(p_capture text, p_action text, p_amount numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare p public.payments; ratio numeric; qty int; have int; take int;
begin
  select * into p from public.payments where capture_id = p_capture for update;
  if not found then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$pago no encontrado$q$); end if;
  if p_action = $q$dispute$q$ then
    if p.status = $q$paid$q$ then update public.payments set status = $q$disputed$q$ where order_id = p.order_id; end if;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$disputed$q$);
  end if;
  if p_action = $q$restore$q$ then
    if p.status = $q$disputed$q$ then update public.payments set status = $q$paid$q$ where order_id = p.order_id; end if;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$paid$q$);
  end if;
  if p_action <> $q$refund$q$ then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$accion$q$); end if;
  if p.status = $q$refunded$q$ then return jsonb_build_object($q$ok$q$, true, $q$already$q$, true); end if;
  if p.status not in ($q$paid$q$, $q$disputed$q$) then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$estado$q$); end if;
  ratio := case when p_amount is null then 1 else least(1, greatest(0, p_amount / p.usd)) end;
  qty := ceil(p.amount * ratio)::int * case when p.kind = $q$gemas$q$ then 4 else 1 end;
  if p.uid is null then
    update public.payments set status = $q$refunded$q$, shortfall = 0 where order_id = p.order_id;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, 0, $q$shortfall$q$, 0);
  end if;
  perform public._wallet_ensure(p.uid);
  if p.kind = $q$gemas$q$ then
    select cyan into have from public.wallets where uid = p.uid for update;
    take := least(coalesce(have, 0), qty);
    if take > 0 then
      update public.wallets set cyan = cyan - take, updated_at = now() where uid = p.uid;
      insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, -take, $q$reembolso de compra$q$, $q$payrev:$q$ || p.order_id);
    end if;
  else
    select coins into have from public.wallets where uid = p.uid for update;
    take := least(coalesce(have, 0), qty);
    if take > 0 then
      update public.wallets set coins = coins - take, updated_at = now() where uid = p.uid;
      insert into public.coin_ledger (uid, delta, reason, ref) values (p.uid, -take, $q$reembolso de compra$q$, $q$payrev:$q$ || p.order_id);
    end if;
  end if;
  update public.payments set status = $q$refunded$q$, shortfall = qty - take where order_id = p.order_id;
  return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, take, $q$shortfall$q$, qty - take);
end $fn$;
revoke all on function public.pay_reverse(text, text, numeric) from public, anon, authenticated;
grant execute on function public.pay_reverse(text, text, numeric) to service_role;
