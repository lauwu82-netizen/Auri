-- AURI DESK · parte 4: Legales (borradores, textos en revision con la abogada, observaciones, historial de versiones).
-- Privado: solo la Owner (RLS con public.is_owner()). Los textos los sincroniza automaticamente la carpeta legal/ del repositorio
-- (Claude los edita alli; tu agregas notas y observaciones desde la pantalla). Nada se marca "aprobado" solo.

create table if not exists public.legal_docs (
  slug text primary key,
  title text not null default $q$$q$,
  cat text not null default $q$$q$,
  grp text not null default $q$para_abogada$q$,
  status text not null default $q$borrador$q$ check (status in ($q$sin_redactar$q$, $q$borrador$q$, $q$pendiente_revision$q$, $q$enviado$q$, $q$con_observaciones$q$, $q$cambios_realizados$q$, $q$aprobado$q$, $q$descartado$q$)),
  file_status text not null default $q$$q$,
  version text not null default $q$$q$,
  ord int not null default 0,
  jur text not null default $q$$q$,
  jur_pending text not null default $q$$q$,
  sent_at date,
  reviewer text not null default $q$$q$,
  approved_at date,
  approved_by text not null default $q$$q$,
  summary text not null default $q$$q$,
  body text not null default $q$$q$,
  app_body text not null default $q$$q$,
  obs text not null default $q$$q$,
  changes_req text not null default $q$$q$,
  changes_done text not null default $q$$q$,
  gaps text not null default $q$$q$,
  log text not null default $q$$q$,
  updated_at timestamptz not null default now(),
  synced_at timestamptz
);
create index if not exists legal_docs_grp on public.legal_docs (grp, ord);

-- Notas privadas, observaciones de la abogada registradas por ti y cambios de estado
create table if not exists public.legal_notes (
  id uuid primary key default gen_random_uuid(),
  slug text not null references public.legal_docs(slug) on delete cascade,
  kind text not null default $q$nota$q$ check (kind in ($q$nota$q$, $q$observacion$q$, $q$estado$q$)),
  text text not null default $q$$q$,
  author uuid default auth.uid(),
  at timestamptz not null default now()
);
create index if not exists legal_notes_slug on public.legal_notes (slug, at desc);

-- Versiones anteriores del texto (se guarda sola cada vez que el texto cambia)
create table if not exists public.legal_versions (
  id uuid primary key default gen_random_uuid(),
  slug text not null references public.legal_docs(slug) on delete cascade,
  version text not null default $q$$q$,
  body text not null default $q$$q$,
  at timestamptz not null default now()
);
create index if not exists legal_versions_slug on public.legal_versions (slug, at desc);

create or replace function public.legal_docs_track() returns trigger
language plpgsql set search_path = public as $fn$
begin
  new.updated_at := now();
  if new.body is distinct from old.body or new.version is distinct from old.version then
    insert into public.legal_versions (slug, version, body) values (old.slug, old.version, old.body);
  end if;
  if new.status is distinct from old.status then
    insert into public.legal_notes (slug, kind, text) values (new.slug, $q$estado$q$, old.status || $q$ > $q$ || new.status);
  end if;
  return new;
end $fn$;
drop trigger if exists legal_docs_track on public.legal_docs;
create trigger legal_docs_track before update on public.legal_docs for each row execute function public.legal_docs_track();

alter table public.legal_docs enable row level security;
alter table public.legal_notes enable row level security;
alter table public.legal_versions enable row level security;
drop policy if exists legal_docs_owner on public.legal_docs;
create policy legal_docs_owner on public.legal_docs for all to authenticated using (public.is_owner()) with check (public.is_owner());
drop policy if exists legal_notes_owner on public.legal_notes;
create policy legal_notes_owner on public.legal_notes for all to authenticated using (public.is_owner()) with check (public.is_owner());
drop policy if exists legal_versions_owner on public.legal_versions;
create policy legal_versions_owner on public.legal_versions for all to authenticated using (public.is_owner()) with check (public.is_owner());
revoke all on public.legal_docs, public.legal_notes, public.legal_versions from anon;
grant select, insert, update, delete on public.legal_docs, public.legal_notes, public.legal_versions to authenticated;
