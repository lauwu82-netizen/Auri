-- AURI DESK · parte 1 y 2: tareas, ideas y bugs de la Owner (privado).
-- Solo la Owner puede verlas, crearlas, cambiarlas o borrarlas (lo protege la base de datos, no solo la pantalla).
-- Al correrlo, Auri Desk empieza VACIO: no se crea ninguna tarea de ejemplo.

create table if not exists public.dev_tasks (
  id uuid primary key default gen_random_uuid(),
  title text not null default $q$$q$,
  body text not null default $q$$q$,
  kind text not null default $q$idea$q$ check (kind in ($q$bug$q$, $q$idea$q$, $q$mejora$q$, $q$funcion$q$, $q$diseno$q$, $q$mant$q$, $q$otro$q$)),
  cat text not null default $q$$q$,
  prio text not null default $q$media$q$ check (prio in ($q$critica$q$, $q$alta$q$, $q$media$q$, $q$baja$q$)),
  status text not null default $q$pendiente$q$ check (status in ($q$pendiente$q$, $q$proceso$q$, $q$completada$q$, $q$archivada$q$)),
  tags text[] not null default '{}'::text[],
  links jsonb not null default '[]'::jsonb,
  assignee uuid references public.profiles(id) on delete set null,   -- para cuando haya equipo
  due date,                                                            -- fecha limite (opcional)
  created_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  done_at timestamptz
);
create index if not exists dev_tasks_status on public.dev_tasks (status, created_at desc);

-- Historial de cada tarea: notas escritas por ti y cambios automaticos (creada, cambio de estado)
create table if not exists public.dev_task_history (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.dev_tasks(id) on delete cascade,
  kind text not null default $q$note$q$ check (kind in ($q$note$q$, $q$created$q$, $q$status$q$)),
  text text not null default $q$$q$,
  author uuid default auth.uid(),
  at timestamptz not null default now()
);
create index if not exists dev_task_history_task on public.dev_task_history (task_id, at desc);

-- Fechas automaticas
create or replace function public.dev_tasks_dates() returns trigger
language plpgsql set search_path = public as $fn$
begin
  new.updated_at := now();
  if new.status = $q$completada$q$ then
    if tg_op = $q$INSERT$q$ or old.status is distinct from $q$completada$q$ then new.done_at := now(); end if;
  else
    new.done_at := null;
  end if;
  return new;
end
$fn$;
drop trigger if exists dev_tasks_dates_t on public.dev_tasks;
create trigger dev_tasks_dates_t before insert or update on public.dev_tasks for each row execute function public.dev_tasks_dates();

-- Historial automatico
create or replace function public.dev_tasks_log() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if tg_op = $q$INSERT$q$ then
    insert into public.dev_task_history (task_id, kind, text, author) values (new.id, $q$created$q$, new.status, auth.uid());
  elsif new.status is distinct from old.status then
    insert into public.dev_task_history (task_id, kind, text, author) values (new.id, $q$status$q$, old.status || $q$ > $q$ || new.status, auth.uid());
  end if;
  return null;
end
$fn$;
drop trigger if exists dev_tasks_log_t on public.dev_tasks;
create trigger dev_tasks_log_t after insert or update on public.dev_tasks for each row execute function public.dev_tasks_log();

-- Seguridad: solo la Owner
alter table public.dev_tasks enable row level security;
alter table public.dev_task_history enable row level security;
drop policy if exists dev_tasks_owner on public.dev_tasks;
create policy dev_tasks_owner on public.dev_tasks for all to authenticated using (public.is_owner()) with check (public.is_owner());
drop policy if exists dev_hist_sel on public.dev_task_history;
create policy dev_hist_sel on public.dev_task_history for select to authenticated using (public.is_owner());
drop policy if exists dev_hist_ins on public.dev_task_history;
create policy dev_hist_ins on public.dev_task_history for insert to authenticated with check (public.is_owner() and kind = $q$note$q$);
revoke all on public.dev_tasks from anon;
revoke all on public.dev_task_history from anon;
grant select, insert, update, delete on public.dev_tasks to authenticated;
grant select, insert on public.dev_task_history to authenticated;
-- el historial no se edita ni se borra a mano (solo se borra junto con su tarea)
