-- Sorpresas por cuenta (primera: cumpleaños de rojasxtra el 15 de diciembre de 2026)
create table if not exists public.surprises (
  id uuid primary key default gen_random_uuid(),
  uid uuid not null references public.profiles(id) on delete cascade,
  kind text not null,
  on_date date not null,
  seen_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.surprises enable row level security;   -- sin políticas: solo se usa por las funciones de abajo

create or replace function public.surprise_peek() returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); k text;
begin
  if me is null then return jsonb_build_object($q$kind$q$, null); end if;
  select kind into k from public.surprises
   where uid = me and seen_at is null and on_date <= (now() at time zone $q$America/Caracas$q$)::date
   order by on_date limit 1;
  return jsonb_build_object($q$kind$q$, k);
end $fn$;

create or replace function public.surprise_done(p_kind text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  if auth.uid() is null then return; end if;
  update public.surprises set seen_at = now()
   where uid = auth.uid() and kind = p_kind and seen_at is null and on_date <= (now() at time zone $q$America/Caracas$q$)::date;
end $fn$;

revoke all on function public.surprise_peek() from public, anon;
revoke all on function public.surprise_done(text) from public, anon;
grant execute on function public.surprise_peek() to authenticated;
grant execute on function public.surprise_done(text) to authenticated;

-- La sorpresa de cumpleaños para rojasxtra (se muestra al abrir la app desde el 15 de diciembre, una sola vez)
insert into public.surprises (uid, kind, on_date)
select id, $q$cumple$q$, date $q$2026-12-15$q$ from public.profiles
 where lower(username) = $q$rojasxtra$q$
   and not exists (select 1 from public.surprises s where s.uid = profiles.id and s.kind = $q$cumple$q$);

-- Revisa que quedó guardada (debe salir 1 fila):
select p.username, s.kind, s.on_date, s.seen_at from public.surprises s join public.profiles p on p.id = s.uid;
