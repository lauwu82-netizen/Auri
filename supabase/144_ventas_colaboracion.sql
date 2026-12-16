-- Colaboradoras, parte 2: registro de ventas (solo se agrega, no se edita) y estadisticas.
-- Cada vez que alguien compra en la tienda un articulo con creadora, queda una fila con la creadora
-- de ESE momento (si despues se reasigna el articulo, las ventas viejas no se mueven).
-- No guarda quien compro: solo articulo, monto y fecha.

create table if not exists public.collab_sales (
  id bigint generated always as identity primary key,
  ledger_id bigint unique,
  creator uuid not null references public.profiles(id) on delete cascade,
  sku text not null,
  coins int not null check (coins > 0),
  created_at timestamptz not null default now()
);
create index if not exists collab_sales_creator_idx on public.collab_sales (creator, created_at desc);
alter table public.collab_sales enable row level security;
revoke all on public.collab_sales from anon, authenticated;

-- Candado: nadie edita ni borra filas (ni con acceso directo)
create or replace function public.collab_sales_lock() returns trigger
language plpgsql as $fn$
begin
  raise exception 'El registro de ventas solo se puede agregar, no cambiar';
end $fn$;
drop trigger if exists collab_sales_nochange on public.collab_sales;
create trigger collab_sales_nochange before update or delete on public.collab_sales
  for each row execute function public.collab_sales_lock();

-- Cada compra de tienda con creadora deja su fila
create or replace function public.collab_sale_log() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare cr uuid;
begin
  if new.reason = $q$tienda$q$ and new.delta < 0 and new.ref is not null then
    select creator into cr from public.shop_items where sku = new.ref;
    if cr is not null then
      insert into public.collab_sales (ledger_id, creator, sku, coins, created_at) values (new.id, cr, new.ref, -new.delta, new.created_at)
      on conflict (ledger_id) do nothing;
    end if;
  end if;
  return new;
end $fn$;
drop trigger if exists coin_ledger_collab_sale on public.coin_ledger;
create trigger coin_ledger_collab_sale after insert on public.coin_ledger
  for each row execute function public.collab_sale_log();

-- Estadisticas: la colaboradora ve solo las suyas; la Owner ve las de todas
create or replace function public.collab_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare v jsonb;
begin
  if auth.uid() is null then raise exception $q$No has iniciado sesion$q$; end if;
  if not (public.is_owner() or exists (select 1 from public.profiles where id = auth.uid() and collab)) then raise exception $q$No tienes permiso$q$; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'uid', p.id,
      'units', (select count(*) from public.collab_sales s where s.creator = p.id),
      'coins', (select coalesce(sum(s.coins), 0) from public.collab_sales s where s.creator = p.id),
      'items', coalesce((select jsonb_agg(jsonb_build_object($q$sku$q$, x.sku, $q$units$q$, x.u, $q$coins$q$, x.c) order by x.c desc)
                         from (select s.sku, count(*) u, sum(s.coins) c from public.collab_sales s where s.creator = p.id group by s.sku) x), $q$[]$q$::jsonb),
      'months', coalesce((select jsonb_agg(jsonb_build_object($q$m$q$, x.m, $q$units$q$, x.u, $q$coins$q$, x.c) order by x.m desc)
                          from (select to_char(s.created_at at time zone $q$America/Caracas$q$, $q$YYYY-MM$q$) m, count(*) u, sum(s.coins) c
                                from public.collab_sales s where s.creator = p.id group by 1 order by 1 desc limit 12) x), $q$[]$q$::jsonb)
    )), $q$[]$q$::jsonb) into v
  from public.profiles p
  where p.collab and (public.is_owner() or p.id = auth.uid());
  return v;
end $fn$;
revoke all on function public.collab_stats() from public, anon;
grant execute on function public.collab_stats() to authenticated;
