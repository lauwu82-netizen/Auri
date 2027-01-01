-- 189: La fecha de nacimiento ya no se puede cambiar desde la app ni desde la API.
-- Antes, cualquier persona con sesion podia editar su propia fila de profile_private y ponerse +18.
-- Solo se permite ponerla si estaba vacia (cuentas antiguas). Cambiarla despues: solo la Owner o el SQL Editor.
create or replace function public.pp_lock_birth() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if old.birth is not null and new.birth is distinct from old.birth
     and auth.uid() is not null and not public.is_owner() then
    raise exception $q$La fecha de nacimiento no se puede cambiar$q$ using errcode = $q$42501$q$;
  end if;
  return new;
end $fn$;
drop trigger if exists pp_lock_birth on public.profile_private;
create trigger pp_lock_birth before update on public.profile_private
  for each row execute function public.pp_lock_birth();

select count(*) as bloqueo_listo from pg_trigger where tgname = $q$pp_lock_birth$q$ and not tgisinternal;
