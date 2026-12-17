-- Los codigos de creadora duran lo que dura la colaboracion: tienen fecha de inicio y de fin (hora de Caracas).
-- Fuera de esas fechas el codigo no se puede apoyar, no se aplica a las compras, no da bono y no paga.
-- Sin fechas = sin limite. Solo la Owner pone las fechas.

alter table public.creator_codes add column if not exists starts date;
alter table public.creator_codes add column if not exists ends date;

create or replace function public.collab_code_dates(p_uid uuid, p_starts date, p_ends date) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if not public.is_owner() then raise exception $q$Solo la Owner puede poner las fechas$q$; end if;
  if p_starts is not null and p_ends is not null and p_ends < p_starts then raise exception $q$La fecha final no puede ser antes de la inicial$q$; end if;
  update public.creator_codes set starts = p_starts, ends = p_ends where creator = p_uid;
  if not found then raise exception $q$Esa colaboradora todavia no tiene codigo$q$; end if;
end $fn$;
revoke all on function public.collab_code_dates(uuid, date, date) from public, anon;
grant execute on function public.collab_code_dates(uuid, date, date) to authenticated;

-- Quien compra: solo ve y puede apoyar codigos que estan vigentes hoy
create or replace function public.code_support_get() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare r jsonb; me uuid := auth.uid(); d date := (now() at time zone $q$America/Caracas$q$)::date;
begin
  if me is null then return null; end if;
  select jsonb_build_object($q$code$q$, s.code, $q$name$q$, coalesce(cp.credit_name, p.name), $q$ends$q$, k.ends) into r
  from public.code_support s join public.creator_codes k on k.code = s.code and k.active
       and (k.starts is null or d >= k.starts) and (k.ends is null or d <= k.ends)
       join public.profiles p on p.id = k.creator left join public.collab_profiles cp on cp.user_id = k.creator
  where s.uid = me;
  return r;
end $fn$;

create or replace function public.code_support_set(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare c text := upper(btrim(coalesce(p_code, $q$$q$))); k public.creator_codes; me uuid := auth.uid(); d date := (now() at time zone $q$America/Caracas$q$)::date;
begin
  if me is null then raise exception $q$Inicia sesion$q$; end if;
  if c = $q$$q$ then delete from public.code_support where uid = me; return null; end if;
  select * into k from public.creator_codes where code = c and active;
  if not found then raise exception $q$Ese codigo no existe$q$; end if;
  if k.starts is not null and d < k.starts then raise exception $q$Ese codigo todavia no esta disponible$q$; end if;
  if k.ends is not null and d > k.ends then raise exception $q$Ese codigo ya termino$q$; end if;
  if k.creator = me then raise exception $q$No puedes usar tu propio codigo$q$; end if;
  insert into public.code_support (uid, code) values (me, c) on conflict (uid) do update set code = excluded.code, set_at = now();
  return public.code_support_get();
end $fn$;

-- Al crearse un pago, solo se aplica un codigo vigente
create or replace function public.payments_code_fill() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare k public.creator_codes; d date := (now() at time zone $q$America/Caracas$q$)::date;
begin
  select k2.* into k from public.code_support s join public.creator_codes k2 on k2.code = s.code and k2.active
   where s.uid = new.uid and k2.creator <> new.uid
     and (k2.starts is null or d >= k2.starts) and (k2.ends is null or d <= k2.ends);
  if found then new.code := k.code; new.code_creator := k.creator; end if;
  return new;
end $fn$;

-- Estadisticas del panel: ahora con las fechas del codigo
create or replace function public.collab_code_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare v jsonb;
begin
  if auth.uid() is null then raise exception $q$No has iniciado sesion$q$; end if;
  if not (public.is_owner() or exists (select 1 from public.profiles where id = auth.uid() and collab)) then raise exception $q$No tienes permiso$q$; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'uid', p.id,
      'code', (select k.code from public.creator_codes k where k.creator = p.id),
      'starts', (select k.starts from public.creator_codes k where k.creator = p.id),
      'ends', (select k.ends from public.creator_codes k where k.creator = p.id),
      'supporters', (select count(*) from public.code_support s join public.creator_codes k on k.code = s.code where k.creator = p.id),
      'orders', (select count(*) filter (where l.entry = $q$sale$q$) - count(*) filter (where l.entry = $q$refund$q$) from public.collab_code_ledger l where l.creator = p.id),
      'usd', (select coalesce(sum(case when l.entry = $q$sale$q$ then l.usd else -l.usd end), 0) from public.collab_code_ledger l where l.creator = p.id),
      'months', coalesce((select jsonb_agg(jsonb_build_object($q$m$q$, x.m, $q$orders$q$, x.o, $q$usd$q$, x.u) order by x.m desc)
                          from (select to_char(l.created_at at time zone $q$America/Caracas$q$, $q$YYYY-MM$q$) m,
                                       count(*) filter (where l.entry = $q$sale$q$) - count(*) filter (where l.entry = $q$refund$q$) o,
                                       sum(case when l.entry = $q$sale$q$ then l.usd else -l.usd end) u
                                from public.collab_code_ledger l where l.creator = p.id group by 1 order by 1 desc limit 12) x), $q$[]$q$::jsonb)
    )), $q$[]$q$::jsonb) into v
  from public.profiles p
  where p.collab and (public.is_owner() or p.id = auth.uid());
  return v;
end $fn$;
