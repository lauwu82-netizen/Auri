-- Donar a un parrafo: quien dona gasta gemas CIAN y a la autora le llegan gemas MORADAS (con una comision que no le llega).
-- Limites (editables en vn_config): maximo 3 donaciones al dia por cuenta, maximo 50 gemas por donacion, 20% de comision.
insert into public.vn_config (key, value, note) values
  ($q$para_don_per_day$q$, 3, $q$Donaciones a parrafos que una cuenta puede hacer al dia$q$),
  ($q$para_don_max$q$, 50, $q$Maximo de gemas cian por donacion a un parrafo$q$),
  ($q$para_don_cut$q$, 20, $q$Porcentaje de la donacion que NO le llega a la autora$q$)
on conflict (key) do nothing;

create table if not exists public.paragraph_donations (
  id uuid primary key default gen_random_uuid(),
  from_uid uuid not null references public.profiles(id) on delete cascade,
  to_uid uuid not null references public.profiles(id) on delete cascade,
  story_id uuid references public.stories(id) on delete set null,
  chapter_pos int not null,
  para_idx int not null,
  sent_q int not null check (sent_q > 0),
  recv_q int not null check (recv_q >= 0),
  created_at timestamptz not null default now()
);
create index if not exists pdon_from on public.paragraph_donations (from_uid, created_at desc);
create index if not exists pdon_to on public.paragraph_donations (to_uid, created_at desc);
alter table public.paragraph_donations enable row level security;
drop policy if exists pdon_sel on public.paragraph_donations;
create policy pdon_sel on public.paragraph_donations for select to authenticated using (from_uid = auth.uid() or to_uid = auth.uid() or public.is_owner());
revoke insert, update, delete on public.paragraph_donations from anon, authenticated;

create or replace function public.para_donate(p_story uuid, p_chapter int, p_para int, p_gems int) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); dest uuid; mx numeric; lim numeric; cut_ numeric; today int; q int; rq int; sp jsonb; did uuid := gen_random_uuid(); ttl text;
begin
  if me is null then raise exception $q$Inicia sesión$q$; end if;
  select value into mx from public.vn_config where key = $q$para_don_max$q$;
  select value into lim from public.vn_config where key = $q$para_don_per_day$q$;
  select value into cut_ from public.vn_config where key = $q$para_don_cut$q$;
  if p_gems is null or p_gems < 1 or p_gems > coalesce(mx, 50) then raise exception $q$Puedes donar de 1 a % gemas$q$, coalesce(mx, 50)::int; end if;
  if p_chapter is null or p_chapter < 0 or p_para is null or p_para < 0 then raise exception $q$Párrafo no válido$q$; end if;
  select owner, title into dest, ttl from public.stories where id = p_story;
  if dest is null then raise exception $q$Esa historia no existe$q$; end if;
  if dest = me then raise exception $q$No puedes donar a tu propia historia$q$; end if;
  if exists (select 1 from public.blocks where kind = $q$block$q$ and ((blocker = dest and blocked = me) or (blocker = me and blocked = dest))) then raise exception $q$No se puede donar a esta cuenta$q$; end if;
  if public.is_adult(me) is distinct from public.is_adult(dest) then raise exception $q$Solo se puede donar entre cuentas del mismo rango de edad$q$; end if;
  select count(*) into today from public.paragraph_donations where from_uid = me and created_at >= date_trunc($q$day$q$, now());
  if today >= coalesce(lim, 3) then raise exception $q$Llegaste al máximo de donaciones de hoy$q$; end if;
  q := p_gems * 4;
  rq := floor(q * (100 - coalesce(cut_, 20)) / 100.0)::int;
  sp := public.gems_spend(me, q, $q$donación a un párrafo$q$, $q$pdon:$q$ || did, true);
  if not (sp->>$q$ok$q$)::boolean then raise exception $q$No te alcanzan las gemas cian$q$; end if;
  insert into public.paragraph_donations (id, from_uid, to_uid, story_id, chapter_pos, para_idx, sent_q, recv_q) values (did, me, dest, p_story, p_chapter, p_para, q, rq);
  perform public._wallet_ensure(dest);
  update public.wallets set purple = purple + rq, updated_at = now() where uid = dest;
  if rq > 0 then insert into public.gem_ledger (uid, kind, delta, reason, ref) values (dest, $q$purple$q$, rq, $q$donación de un párrafo$q$, $q$pdon:$q$ || did); end if;
  insert into public.notifications (user_id, type, from_user, story_id, extra, xv, href)
  values (dest, $q$sys$q$, me, p_story, $q$¡Te donaron gemas moradas en un párrafo de tu historia! ({n})$q$, jsonb_build_object($q$n$q$, trim_scale((rq / 4.0)::numeric)::text), $q$#/story/$q$ || p_story || $q$/$q$ || (p_chapter + 1));
  return jsonb_build_object($q$ok$q$, true, $q$sent$q$, q, $q$received$q$, rq, $q$left$q$, coalesce(lim, 3)::int - today - 1);
end $fn$;
revoke all on function public.para_donate(uuid, int, int, int) from public, anon;
grant execute on function public.para_donate(uuid, int, int, int) to authenticated;

-- cuantas donaciones le quedan hoy a esta cuenta
create or replace function public.para_don_left() returns int
language sql security definer stable set search_path = public as $fn$
  select greatest(0, coalesce((select value from public.vn_config where key = $q$para_don_per_day$q$), 3)::int
    - (select count(*)::int from public.paragraph_donations where from_uid = auth.uid() and created_at >= date_trunc($q$day$q$, now())))
$fn$;
revoke all on function public.para_don_left() from public, anon;
grant execute on function public.para_don_left() to authenticated;
