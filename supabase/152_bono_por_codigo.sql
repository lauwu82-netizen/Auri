-- El limite del bono (3 compras) se cuenta por cuenta Y por codigo: con cada codigo de creador una persona recibe el bono hasta 3 veces.
create or replace function public.payments_code_effects() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare n int; mx int; b int; have int; take int; cb public.code_bonus; nm text; pct int; sl public.collab_code_ledger;
begin
  if new.code_creator is null then return new; end if;
  if old.status = $q$created$q$ and new.status = $q$paid$q$ then
    pct := coalesce((select value from public.vn_config where key = $q$code_pct$q$), 5)::int;
    insert into public.collab_code_ledger (creator, order_id, entry, pay_kind, usd, fee, pct, share)
      values (new.code_creator, new.order_id, $q$sale$q$, new.kind, new.usd, coalesce(new.fee, 0), pct, round(greatest(new.usd - coalesce(new.fee, 0), 0) * pct / 100.0, 2)) on conflict do nothing;
    mx := coalesce((select value from public.vn_config where key = $q$code_bonus_max$q$), 3)::int;
    b := coalesce((select value from public.vn_config where key = $q$code_bonus_gems$q$), 20)::int * 4;
    select count(*) into n from public.code_bonus where uid = new.uid and creator = new.code_creator and reversed_at is null;
    if b > 0 and n < mx and not exists (select 1 from public.code_bonus where order_id = new.order_id) then
      perform public._wallet_ensure(new.uid);
      update public.wallets set cyan = cyan + b, updated_at = now() where uid = new.uid;
      insert into public.gem_ledger (uid, kind, delta, reason, ref) values (new.uid, $q$cyan$q$, b, $q$bono por codigo de creadora$q$, $q$pay:$q$ || new.order_id);
      insert into public.code_bonus (order_id, uid, creator, quarters) values (new.order_id, new.uid, new.code_creator, b);
      select coalesce(cp.credit_name, p.name) into nm from public.profiles p left join public.collab_profiles cp on cp.user_id = p.id where p.id = new.code_creator;
      insert into public.notifications (user_id, type, from_user, extra, href) values (new.uid, $q$sys$q$, null, $q$Recibiste gemas cian de bono por apoyar a $q$ || coalesce(nm, $q$una creadora$q$) || $q$.$q$, $q$#/rewards$q$);
    end if;
  elsif new.status = $q$refunded$q$ and old.status in ($q$paid$q$, $q$disputed$q$) then
    select * into sl from public.collab_code_ledger where order_id = new.order_id and entry = $q$sale$q$;
    insert into public.collab_code_ledger (creator, order_id, entry, pay_kind, usd, fee, pct, share)
      values (new.code_creator, new.order_id, $q$refund$q$, new.kind, new.usd, coalesce(sl.fee, 0), coalesce(sl.pct, 0), coalesce(sl.share, 0)) on conflict do nothing;
    select * into cb from public.code_bonus where order_id = new.order_id and reversed_at is null for update;
    if found then
      perform public._wallet_ensure(cb.uid);
      select cyan into have from public.wallets where uid = cb.uid for update;
      take := least(coalesce(have, 0), cb.quarters);
      if take > 0 then
        update public.wallets set cyan = cyan - take, updated_at = now() where uid = cb.uid;
        insert into public.gem_ledger (uid, kind, delta, reason, ref) values (cb.uid, $q$cyan$q$, -take, $q$reembolso del bono de codigo$q$, $q$payrev:$q$ || new.order_id);
      end if;
      update public.code_bonus set reversed_at = now() where order_id = new.order_id;
    end if;
  end if;
  return new;
end $fn$;
