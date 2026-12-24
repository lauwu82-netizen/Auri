-- Auri · beta cerrada: solo mayores de 18, tope de cuentas y avisos de bienvenida
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → Run.
--
-- Despues, para cambiar el tope o cerrar/abrir los registros (cuando quieras):
--   update public.beta_config set max_users = 500 where id = 1;     -- cambia el maximo
--   update public.beta_config set closed = true where id = 1;       -- cierra los registros ya
--   update public.beta_config set adults_only = false where id = 1; -- vuelve a aceptar menores (no recomendado)

-- 1) Configuracion de la beta (una sola fila)
create table if not exists public.beta_config (
  id int primary key default 1 check (id = 1),
  max_users int not null default 300 check (max_users >= 1),
  adults_only boolean not null default true,
  closed boolean not null default false
);
insert into public.beta_config (id) values (1) on conflict (id) do nothing;
alter table public.beta_config enable row level security;     -- sin politicas: solo se toca desde el SQL Editor y las funciones

-- 2) ¿Se puede crear una cuenta ahora? (la app lo pregunta antes del registro; no revela cifras)
create or replace function public.signup_open() returns boolean
language plpgsql stable security definer set search_path = public as $fn$
declare c public.beta_config;
begin
  select * into c from public.beta_config where id = 1;
  if not found then return true; end if;
  return not c.closed and (select count(*) from public.profiles) < c.max_users;
end $fn$;
revoke all on function public.signup_open() from public;
grant execute on function public.signup_open() to anon, authenticated;

-- 3) Cuentas nuevas: el servidor aplica el tope y la mayoria de edad, y manda el aviso de bienvenida beta
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare m jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb); un text := lower(btrim(coalesce(m->>$q$username$q$,$q$$q$)));
        c public.beta_config; w public.founder_window; ow uuid; own text;
begin
  select * into c from public.beta_config where id = 1;
  if found then
    if c.closed or (select count(*) from public.profiles) >= c.max_users then
      raise exception $q$Cupos llenos$q$;
    end if;
    if c.adults_only and (nullif(m->>$q$birth$q$,$q$$q$) is null or (m->>$q$birth$q$)::date > (current_date - interval $q$18 years$q$)::date) then
      raise exception $q$Solo mayores de 18$q$;
    end if;
  end if;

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

  -- bienvenida beta: solo mientras esta abierta la ventana del regalo de fundador
  select * into w from public.founder_window where id = 1;
  if found and current_date between w.starts and w.ends then
    select id, username into ow, own from public.profiles where role = $q$OWNER$q$ limit 1;
    perform public._beta_welcome(new.id, ow, own);
  end if;
  return new;
end $fn$;

-- 4) Los dos avisos de bienvenida (el primero felicita y habla del regalo; el segundo explica como reportar fallos)
create or replace function public._beta_welcome(target uuid, ow uuid, own text) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  insert into public.notifications (user_id, type, from_user, extra)
  values (target, $q$sys$q$, ow, $q$¡Felicidades, eres parte de la beta de Auri! Ya tienes tu insignia de Fundador y el chat Retro 2000, tuyos para siempre.$q$);
  insert into public.notifications (user_id, type, from_user, extra, xv, href)
  values (target, $q$sys$q$, ow,
          $q$Si encuentras un fallo, toca el botón de reportar un error en Inicio o en tu perfil, o escríbele un mensaje a @{u}. ¡Gracias por ayudarnos a mejorar!$q$,
          jsonb_build_object($q$u$q$, coalesce(own, $q$auri$q$)),
          case when ow is null then null else $q$#/user/$q$ || replace(replace($q$u-$q$ || ow::text || $q$@cloud.auri$q$, $q$@$q$, $q$%40$q$), $q$:$q$, $q$%3A$q$) end);
end $fn$;
revoke all on function public._beta_welcome(uuid, uuid, text) from public, anon, authenticated;

-- 5) Para las cuentas que ya existen: el dia que abras la beta, corre esto UNA vez en el SQL Editor:
--      select public.send_beta_welcome();
--    (solo funciona mientras esta abierta la ventana del regalo de fundador; no se lo manda a la Owner)
create or replace function public.send_beta_welcome() returns int
language plpgsql security definer set search_path = public as $fn$
declare w public.founder_window; ow uuid; own text; n int := 0; r record;
begin
  select * into w from public.founder_window where id = 1;
  if not found or current_date not between w.starts and w.ends then raise exception $q$La ventana del regalo de fundador no esta abierta$q$; end if;
  select id, username into ow, own from public.profiles where role = $q$OWNER$q$ limit 1;
  for r in select id from public.profiles where id is distinct from ow loop
    perform public._beta_welcome(r.id, ow, own); n := n + 1;
  end loop;
  return n;
end $fn$;
revoke all on function public.send_beta_welcome() from public, anon, authenticated;
