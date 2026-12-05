-- Comprar el pase con PayPal (lector o escritor, por temporada). El servidor (pay_credit) da el pase; si hay reembolso, pay_reverse lo quita.
-- Lo ya reclamado se queda (los cosmeticos son para siempre). Es seguro correrlo mas de una vez.
alter table public.payments add column if not exists item text;
alter table public.payments drop constraint if exists payments_kind_check;
alter table public.payments add constraint payments_kind_check check (kind in ($q$gemas$q$, $q$monedas$q$, $q$vip$q$, $q$pase$q$));

create or replace function public.pay_credit(p_order text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare p public.payments; b int;
begin
  select * into p from public.payments where order_id = p_order for update;
  if not found then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$no existe$q$); end if;
  if p.status = $q$paid$q$ then return jsonb_build_object($q$ok$q$, true, $q$already$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount); end if;
  if p.status <> $q$created$q$ then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$estado$q$); end if;
  perform public._wallet_ensure(p.uid);
  if p.kind = $q$gemas$q$ then
    update public.wallets set cyan = cyan + p.amount * 4, updated_at = now() where uid = p.uid;
    insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, p.amount * 4, $q$compra$q$, $q$pay:$q$ || p.order_id);
  elsif p.kind = $q$pase$q$ then
    insert into public.pass_owned (uid, season, track) values (p.uid, split_part(p.item, $q$:$q$, 2), split_part(p.item, $q$:$q$, 1)) on conflict do nothing;
  elsif p.kind = $q$vip$q$ then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set vip_until = greatest(coalesce(vip_until, now()), now()) + make_interval(days => p.amount) where id = p.uid;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    b := public._vip_bonus(p.amount) * 4;
    if b > 0 then
      update public.wallets set cyan = cyan + b, updated_at = now() where uid = p.uid;
      insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, b, $q$bono por comprar VIP$q$, $q$pay:$q$ || p.order_id);
    end if;
  else
    update public.wallets set coins = coins + p.amount, updated_at = now() where uid = p.uid;
    insert into public.coin_ledger (uid, delta, reason, ref) values (p.uid, p.amount, $q$compra$q$, $q$pay:$q$ || p.order_id);
  end if;
  update public.payments set status = $q$paid$q$, paid_at = now() where order_id = p_order;
  return jsonb_build_object($q$ok$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount);
end $fn$;
revoke all on function public.pay_credit(text) from public, anon, authenticated;
grant execute on function public.pay_credit(text) to service_role;

create or replace function public.pay_reverse(p_capture text, p_action text, p_amount numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare p public.payments; ratio numeric; qty int; have int; take int; bq int;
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
  if p.kind = $q$pase$q$ then
    delete from public.pass_owned where uid = p.uid and season = split_part(p.item, $q$:$q$, 2) and track = split_part(p.item, $q$:$q$, 1);
    update public.payments set status = $q$refunded$q$, shortfall = 0 where order_id = p.order_id;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, 0, $q$shortfall$q$, 0);
  end if;
  if p.kind = $q$vip$q$ then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set vip_until = greatest(now(), vip_until - make_interval(days => qty)) where id = p.uid and vip_until is not null;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    bq := ceil(public._vip_bonus(p.amount) * 4 * ratio)::int; take := 0;
    if bq > 0 then
      perform public._wallet_ensure(p.uid);
      select cyan into have from public.wallets where uid = p.uid for update;
      take := least(coalesce(have, 0), bq);
      if take > 0 then
        update public.wallets set cyan = cyan - take, updated_at = now() where uid = p.uid;
        insert into public.gem_ledger (uid, kind, delta, reason, ref) values (p.uid, $q$cyan$q$, -take, $q$reembolso de VIP$q$, $q$payrev:$q$ || p.order_id);
      end if;
    end if;
    update public.payments set status = $q$refunded$q$, shortfall = bq - take where order_id = p.order_id;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, take, $q$shortfall$q$, bq - take);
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
