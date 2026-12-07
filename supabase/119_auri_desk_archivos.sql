-- AURI DESK · parte 3: imagenes y archivos adjuntos (almacenamiento PRIVADO, solo la Owner).
-- Crea el bucket privado "desk" (10 MB por archivo) y la tabla que une cada archivo con su tarea.

insert into storage.buckets (id, name, public, file_size_limit)
values ($q$desk$q$, $q$desk$q$, false, 10485760)
on conflict (id) do update set public = false, file_size_limit = 10485760;

drop policy if exists desk_files on storage.objects;
create policy desk_files on storage.objects for all to authenticated
  using (bucket_id = $q$desk$q$ and public.is_owner())
  with check (bucket_id = $q$desk$q$ and public.is_owner());

create table if not exists public.dev_task_attachments (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.dev_tasks(id) on delete cascade,
  path text not null,
  name text not null default $q$$q$,
  mime text not null default $q$$q$,
  size integer not null default 0,
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now()
);
create index if not exists dev_task_att_task on public.dev_task_attachments (task_id, created_at desc);

alter table public.dev_task_attachments enable row level security;
drop policy if exists dev_att_owner on public.dev_task_attachments;
create policy dev_att_owner on public.dev_task_attachments for all to authenticated using (public.is_owner()) with check (public.is_owner());
revoke all on public.dev_task_attachments from anon;
grant select, insert, update, delete on public.dev_task_attachments to authenticated;
