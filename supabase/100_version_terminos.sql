-- Guarda la version de los terminos que cada persona acepto al registrarse (vacio = cuenta anterior al control de versiones).
alter table public.profiles add column if not exists terms_version text;

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare m jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb); un text := lower(btrim(coalesce(m->>$q$username$q$,$q$$q$)));
begin
  if un !~ $q$^[a-z0-9_.]{3,20}$$q$ then un := null; end if;
  insert into public.profiles (id, name, username, community, terms_accepted, terms_version)
  values (new.id, left(coalesce(nullif(m->>$q$name$q$,$q$$q$), split_part(new.email,$q$@$q$,1)), 40), un,
          case when m->>$q$community$q$ = $q$en$q$ then $q$en$q$ else $q$es$q$ end, current_date,
          nullif(left(btrim(coalesce(m->>$q$terms_version$q$,$q$$q$)), 20), $q$$q$));
  insert into public.profile_private (id, email, birth, gender, interests, onboarded)
  values (new.id, new.email,
          nullif(m->>$q$birth$q$,$q$$q$)::date, m->>$q$gender$q$,
          coalesce((select array_agg(x) from jsonb_array_elements_text(coalesce(m->$q$interests$q$,$q$[]$q$::jsonb)) x), $q${}$q$),
          true);
  return new;
end $fn$;
