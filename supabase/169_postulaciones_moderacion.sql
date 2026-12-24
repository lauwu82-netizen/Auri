-- Auri · postulaciones para el equipo de moderacion
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run.
-- Cualquier persona mayor de edad con cuenta normal puede postularse (una sola postulacion).
-- Solo la Owner las ve; el ascenso sigue siendo por invitacion (como hasta ahora).

create table if not exists public.mod_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  motive text not null check (char_length(motive) between 20 and 1500),
  experience text not null default $q$$q$ check (char_length(experience) <= 1000),
  availability text not null default $q$$q$ check (char_length(availability) <= 200),
  status text not null default $q$new$q$ check (status in ($q$new$q$, $q$invited$q$, $q$discarded$q$)),
  created_at timestamptz not null default now()
);
alter table public.mod_applications enable row level security;

create or replace function public._is_owner() returns boolean
language sql stable security definer set search_path = public as $fn$
  select exists (select 1 from public.profiles where id = auth.uid() and role = $q$OWNER$q$)
$fn$;
revoke all on function public._is_owner() from public, anon;
grant execute on function public._is_owner() to authenticated;

drop policy if exists modapp_read on public.mod_applications;
create policy modapp_read on public.mod_applications for select to authenticated
  using (user_id = auth.uid() or public._is_owner());
drop policy if exists modapp_owner_update on public.mod_applications;
create policy modapp_owner_update on public.mod_applications for update to authenticated
  using (public._is_owner()) with check (public._is_owner());
drop policy if exists modapp_delete on public.mod_applications;
create policy modapp_delete on public.mod_applications for delete to authenticated
  using ((user_id = auth.uid() and status = $q$new$q$) or public._is_owner());
-- no hay politica de insert: se postulan solo con la funcion de abajo (que revisa edad y rol)

create or replace function public.apply_moderation(p_motive text, p_exp text, p_av text) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); r text; b date; nm text; ow uuid; cur public.mod_applications;
begin
  if me is null then raise exception $q$Inicia sesión$q$; end if;
  select role, name into r, nm from public.profiles where id = me;
  if r is distinct from $q$USER$q$ then raise exception $q$Tu cuenta ya es parte del equipo$q$; end if;
  select birth into b from public.profile_private where id = me;
  if b is null or b > (current_date - interval $q$18 years$q$)::date then raise exception $q$Solo personas mayores de 18 años pueden postularse$q$; end if;
  p_motive := btrim(coalesce(p_motive, $q$$q$)); p_exp := btrim(coalesce(p_exp, $q$$q$)); p_av := btrim(coalesce(p_av, $q$$q$));
  if char_length(p_motive) < 20 then raise exception $q$Cuéntanos con un poco más de detalle por qué quieres ser parte del equipo$q$; end if;
  select * into cur from public.mod_applications where user_id = me;
  if found and cur.status <> $q$new$q$ then raise exception $q$Tu postulación ya fue respondida$q$; end if;
  insert into public.mod_applications (user_id, motive, experience, availability)
  values (me, left(p_motive, 1500), left(p_exp, 1000), left(p_av, 200))
  on conflict (user_id) do update set motive = excluded.motive, experience = excluded.experience, availability = excluded.availability;
  if cur.id is null then
    select id into ow from public.profiles where role = $q$OWNER$q$ limit 1;
    if ow is not null then
      insert into public.notifications (user_id, type, from_user, extra, xv, href)
      values (ow, $q$sys$q$, me, $q${n} se postuló para formar parte de la moderación.$q$, jsonb_build_object($q$n$q$, coalesce(nm, $q$Alguien$q$)), $q$#/settings/equipo$q$);
    end if;
  end if;
  return jsonb_build_object($q$ok$q$, true);
end $fn$;
revoke all on function public.apply_moderation(text, text, text) from public, anon;
grant execute on function public.apply_moderation(text, text, text) to authenticated;
