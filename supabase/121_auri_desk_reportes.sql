-- AURI DESK · reportes de personas usuarias (errores e ideas) llegan a Auri Desk.
-- La Owner los acepta (pasan a sus tareas) o los rechaza (quedan en Archivados). Nada se borra solo.

alter table public.bug_reports drop constraint if exists bug_reports_status_check;
alter table public.bug_reports add constraint bug_reports_status_check
  check (status in ($q$open$q$, $q$seen$q$, $q$working$q$, $q$resolved$q$, $q$accepted$q$, $q$rejected$q$));

alter table public.dev_tasks add column if not exists report_id uuid references public.bug_reports(id) on delete set null;
alter table public.dev_tasks add column if not exists report_imgs text[] not null default '{}'::text[];
alter table public.dev_tasks add column if not exists report_screen text not null default $q$$q$;
alter table public.dev_tasks add column if not exists report_meta text not null default $q$$q$;
alter table public.dev_tasks add column if not exists report_by text not null default $q$$q$;
create index if not exists dev_tasks_report on public.dev_tasks (report_id);
