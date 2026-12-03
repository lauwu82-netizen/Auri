-- Arreglo: completa lo del VIP (102) SIN redefinir pay_credit ni pay_reverse (las versiones buenas ya estan en el 104).
-- Es seguro correrlo aunque una parte ya exista.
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

-- Las fuentes del nombre ya no se regalan con cualquier compra: se quita ese objeto a quien lo recibio.
do $fn$
begin
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set items = array_remove(items, $q$namefonts$q$) where $q$namefonts$q$ = any(items);
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
end $fn$;
