-- Auri · postulacion de moderacion con mini entrevista (nombre, edad, pais, firma) y tope de moderadores
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run.
-- Para cambiar el tope de moderadores mas adelante:  update public.beta_config set mod_max = 15 where id = 1;
-- (cuenta moderacion + administracion; no cuenta a la Owner)

alter table public.beta_config add column if not exists mod_max int not null default 10 check (mod_max >= 0);

alter table public.mod_applications add column if not exists full_name text not null default $q$$q$;
alter table public.mod_applications add column if not exists age int;
alter table public.mod_applications add column if not exists country text not null default $q$$q$;
alter table public.mod_applications add column if not exists signature text not null default $q$$q$;
alter table public.mod_applications add column if not exists accepted_at timestamptz;

-- cupos del equipo: {max, used, left}
create or replace function public.mod_slots() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare mx int; us int;
begin
  select mod_max into mx from public.beta_config where id = 1;
  mx := coalesce(mx, 10);
  select count(*) into us from public.profiles where role in ($q$MODERATOR$q$, $q$ADMIN$q$);
  return jsonb_build_object($q$max$q$, mx, $q$used$q$, us, $q$left$q$, greatest(mx - us, 0));
end $fn$;
revoke all on function public.mod_slots() from public, anon;
grant execute on function public.mod_slots() to authenticated;

drop function if exists public.apply_moderation(text, text, text);

create or replace function public.apply_moderation(p_motive text, p_exp text, p_av text, p_name text, p_age int, p_country text, p_signature text, p_accept boolean) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); r text; b date; nm text; ow uuid; cur public.mod_applications; sl jsonb;
begin
  if me is null then raise exception $q$Inicia sesión$q$; end if;
  select role, name into r, nm from public.profiles where id = me;
  if r is distinct from $q$USER$q$ then raise exception $q$Tu cuenta ya es parte del equipo$q$; end if;
  select birth into b from public.profile_private where id = me;
  if b is null or b > (current_date - interval $q$18 years$q$)::date then raise exception $q$Solo personas mayores de 18 años pueden postularse$q$; end if;
  p_motive := btrim(coalesce(p_motive, $q$$q$)); p_exp := btrim(coalesce(p_exp, $q$$q$)); p_av := btrim(coalesce(p_av, $q$$q$));
  p_name := btrim(coalesce(p_name, $q$$q$)); p_country := btrim(coalesce(p_country, $q$$q$)); p_signature := btrim(coalesce(p_signature, $q$$q$));
  if char_length(p_name) < 3 or char_length(p_name) > 80 then raise exception $q$Escribe tu nombre completo$q$; end if;
  if p_age is null or p_age < 18 or p_age > 120 then raise exception $q$Escribe una edad válida (18 años o más)$q$; end if;
  if char_length(p_country) < 2 or char_length(p_country) > 60 then raise exception $q$Escribe tu país$q$; end if;
  if char_length(p_motive) < 20 then raise exception $q$Cuéntanos con un poco más de detalle por qué quieres ser parte del equipo$q$; end if;
  if not coalesce(p_accept, false) then raise exception $q$Debes aceptar las condiciones para postularte$q$; end if;
  if lower(p_signature) <> lower(p_name) then raise exception $q$La firma debe ser igual a tu nombre completo$q$; end if;
  select * into cur from public.mod_applications where user_id = me;
  if found and cur.status <> $q$new$q$ then raise exception $q$Tu postulación ya fue respondida$q$; end if;
  if cur.id is null then
    sl := public.mod_slots();
    if (sl->>$q$left$q$)::int <= 0 then raise exception $q$Por ahora el equipo de moderación está completo$q$; end if;
  end if;
  insert into public.mod_applications (user_id, motive, experience, availability, full_name, age, country, signature, accepted_at)
  values (me, left(p_motive, 1500), left(p_exp, 1000), left(p_av, 200), p_name, p_age, p_country, p_signature, now())
  on conflict (user_id) do update set motive = excluded.motive, experience = excluded.experience, availability = excluded.availability,
    full_name = excluded.full_name, age = excluded.age, country = excluded.country, signature = excluded.signature, accepted_at = excluded.accepted_at;
  if cur.id is null then
    select id into ow from public.profiles where role = $q$OWNER$q$ limit 1;
    if ow is not null then
      insert into public.notifications (user_id, type, from_user, extra, xv, href)
      values (ow, $q$sys$q$, me, $q${n} se postuló para formar parte de la moderación.$q$, jsonb_build_object($q$n$q$, coalesce(nm, $q$Alguien$q$)), $q$#/settings/equipo$q$);
    end if;
  end if;
  return jsonb_build_object($q$ok$q$, true);
end $fn$;
revoke all on function public.apply_moderation(text, text, text, text, int, text, text, boolean) from public, anon;
grant execute on function public.apply_moderation(text, text, text, text, int, text, text, boolean) to authenticated;
