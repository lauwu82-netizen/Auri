-- VIP: semanal, mensual y anual (pago unico por periodo, sin renovacion automatica).
-- vip_until = fecha en que vence. Solo el servidor la cambia (pay_credit / pay_reverse).
-- Las fuentes del nombre pasan a ser del VIP: se pierden al vencer (se guarda cual tenias puesta, vuelve al renovar).
alter table public.profiles add column if not exists vip_until timestamptz;

alter table public.payments drop constraint if exists payments_kind_check;
alter table public.payments add constraint payments_kind_check check (kind in ($q$gemas$q$, $q$monedas$q$, $q$vip$q$));
alter table public.payments alter column usd type numeric(8,2);

-- nadie se cambia por su cuenta el VIP
create or replace function public.guard_pet() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if auth.uid() is null or current_setting($q$auri.bypass$q$, true) = $q$1$q$ or public.is_owner() then return new; end if;
  if new.pet_f is distinct from old.pet_f or new.ftitle is distinct from old.ftitle or new.titles is distinct from old.titles or new.items is distinct from old.items or new.pass_r is distinct from old.pass_r or new.pass_w is distinct from old.pass_w or new.vip_until is distinct from old.vip_until then
    raise exception $q$No tienes permiso para cambiar eso$q$;
  end if;
  if new.pet like $q$fundador-%$q$ and new.pet is distinct from old.pet and new.pet is distinct from new.pet_f then
    raise exception $q$Ese gatito es exclusivo del Top 50$q$;
  end if;
  return new;
end $fn$;

-- Acredita una compra ya confirmada por PayPal (gemas, monedas o dias de VIP). Ya no regala las fuentes con cualquier compra.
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
  elsif p.kind = $q$vip$q$ then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set vip_until = greatest(coalesce(vip_until, now()), now()) + make_interval(days => p.amount) where id = p.uid;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
  else
    update public.wallets set coins = coins + p.amount, updated_at = now() where uid = p.uid;
    insert into public.coin_ledger (uid, delta, reason, ref) values (p.uid, p.amount, $q$compra$q$, $q$pay:$q$ || p.order_id);
  end if;
  update public.payments set status = $q$paid$q$, paid_at = now() where order_id = p_order;
  return jsonb_build_object($q$ok$q$, true, $q$kind$q$, p.kind, $q$amount$q$, p.amount);
end $fn$;
revoke all on function public.pay_credit(text) from public, anon, authenticated;
grant execute on function public.pay_credit(text) to service_role;

-- Reembolsos: si es VIP, se le quitan los dias comprados (no baja de hoy).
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
  if p.kind = $q$vip$q$ then
    perform set_config($q$auri.bypass$q$, $q$1$q$, true);
    update public.profiles set vip_until = greatest(now(), vip_until - make_interval(days => qty)) where id = p.uid and vip_until is not null;
    perform set_config($q$auri.bypass$q$, $q$0$q$, true);
    update public.payments set status = $q$refunded$q$, shortfall = 0 where order_id = p.order_id;
    return jsonb_build_object($q$ok$q$, true, $q$status$q$, $q$refunded$q$, $q$removed$q$, qty, $q$shortfall$q$, 0);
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

-- Las fuentes del nombre ya no se regalan con cualquier compra: se quita ese objeto a quien lo recibio.
do $fn$
begin
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set items = array_remove(items, $q$namefonts$q$) where $q$namefonts$q$ = any(items);
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
end $fn$;
