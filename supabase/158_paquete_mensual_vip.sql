-- Paquete exclusivo de cada mes para quien compra VIP mensual o anual (el semanal no lo recibe).
--  · Mensual: recibe el paquete del mes en que lo compró.
--  · Anual: recibe el paquete de ese mes y el de los 11 meses siguientes (cada uno se reclama cuando llega su mes).
--  · La Owner puede ver y reclamar todos los paquetes (para probar).
-- Reclamar agrega las piezas a profiles.items; el cliente ya sabe mostrarlas. No toca pay_credit ni los pagos.
create table if not exists public.vip_packs (
  id text primary key,
  starts date not null,
  name text not null,
  items text[] not null
);
alter table public.vip_packs enable row level security;
drop policy if exists vp_sel on public.vip_packs;
create policy vp_sel on public.vip_packs for select to authenticated using (true);
revoke insert, update, delete on public.vip_packs from anon, authenticated;

create table if not exists public.vip_pack_claims (
  uid uuid not null references public.profiles(id) on delete cascade,
  pack_id text not null references public.vip_packs(id) on delete cascade,
  claimed_at timestamptz not null default now(),
  primary key (uid, pack_id)
);
alter table public.vip_pack_claims enable row level security;
drop policy if exists vpc_sel on public.vip_pack_claims;
create policy vpc_sel on public.vip_pack_claims for select to authenticated using (uid = auth.uid() or public.is_owner());
revoke insert, update, delete on public.vip_pack_claims from anon, authenticated;

insert into public.vip_packs (id, starts, name, items) values
  ($q$2027-02$q$, $q$2027-02-01$q$::date, $q$Gala de Auri$q$, array[$q$cq:galaorejas$q$, $q$cq:galapluma$q$, $q$cq:galanube$q$])
on conflict (id) do update set starts = excluded.starts, name = excluded.name, items = excluded.items;

create or replace function public._pack_entitled(p_uid uuid, p_pack text) returns boolean
language sql stable security definer set search_path = public as $fn$
  select exists (select 1 from public.profiles where id = p_uid and role = $q$OWNER$q$)
  or exists (
    select 1 from public.vip_packs k join public.payments p on p.uid = p_uid
    where k.id = p_pack and p.kind = $q$vip$q$ and p.status = $q$paid$q$ and p.paid_at is not null
      and (
        (p.amount = 30 and date_trunc($q$month$q$, p.paid_at at time zone $q$America/Caracas$q$)::date = k.starts)
        or (p.amount = 365 and k.starts >= date_trunc($q$month$q$, p.paid_at at time zone $q$America/Caracas$q$)::date
            and k.starts < (date_trunc($q$month$q$, p.paid_at at time zone $q$America/Caracas$q$) + $q$12 months$q$::interval)::date)
      )
  )
$fn$;
revoke all on function public._pack_entitled(uuid, text) from public, anon, authenticated;

create or replace function public.pack_list() returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); res jsonb;
begin
  if me is null then return $q$[]$q$::jsonb; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      $q$id$q$, k.id, $q$name$q$, k.name, $q$items$q$, to_jsonb(k.items),
      $q$open$q$, k.starts <= (now() at time zone $q$America/Caracas$q$)::date,
      $q$claimed$q$, c.uid is not null) order by k.starts), $q$[]$q$::jsonb)
  into res
  from public.vip_packs k
  left join public.vip_pack_claims c on c.uid = me and c.pack_id = k.id
  where public._pack_entitled(me, k.id);
  return res;
end $fn$;
revoke all on function public.pack_list() from public, anon;
grant execute on function public.pack_list() to authenticated;

create or replace function public.pack_claim(p_pack text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); k public.vip_packs; n int; its text[];
begin
  if me is null then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$Inicia sesión$q$); end if;
  select * into k from public.vip_packs where id = p_pack;
  if not found then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$Ese paquete no existe$q$); end if;
  if not public._pack_entitled(me, k.id) then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$Este paquete llega con el VIP mensual o anual$q$); end if;
  if k.starts > (now() at time zone $q$America/Caracas$q$)::date then return jsonb_build_object($q$ok$q$, false, $q$error$q$, $q$Este paquete aún no está disponible$q$); end if;
  insert into public.vip_pack_claims (uid, pack_id) values (me, k.id) on conflict do nothing;
  get diagnostics n = row_count;
  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set items = array(select distinct x from unnest(coalesce(items, array[]::text[]) || k.items) as x) where id = me returning items into its;
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);
  return jsonb_build_object($q$ok$q$, true, $q$already$q$, n = 0, $q$items$q$, to_jsonb(its));
end $fn$;
revoke all on function public.pack_claim(text) from public, anon;
grant execute on function public.pack_claim(text) to authenticated;
