-- NOVELA VISUAL · candado para que dos personas no generen el mismo capítulo (ni el mismo fondo) a la vez.
-- La primera persona toma el candado; la segunda ve «estamos preparando este capítulo» y, cuando termina, recibe lo ya guardado.
-- Si algo se cuelga, el candado caduca solo a los 4 minutos. Solo lo usa la función del servidor (service_role).

create table if not exists public.vn_locks (
  chapter_id uuid not null,
  key text not null,
  uid uuid not null,
  started_at timestamptz not null default now(),
  primary key (chapter_id, key)
);
alter table public.vn_locks enable row level security;
revoke all on public.vn_locks from anon, authenticated;

create or replace function public.vn_lock_take(p_chapter uuid, p_key text, p_uid uuid, p_secs int default 240) returns boolean
language plpgsql security definer set search_path = public as $fn$
declare got int;
begin
  insert into public.vn_locks as l (chapter_id, key, uid, started_at) values (p_chapter, p_key, p_uid, now())
  on conflict (chapter_id, key) do update set uid = excluded.uid, started_at = now()
    where l.started_at < now() - make_interval(secs => p_secs) or l.uid = excluded.uid;
  get diagnostics got = row_count;
  return got > 0;
end $fn$;

create or replace function public.vn_lock_release(p_chapter uuid, p_key text, p_uid uuid) returns void
language plpgsql security definer set search_path = public as $fn$
begin
  delete from public.vn_locks where chapter_id = p_chapter and key = p_key and uid = p_uid;
end $fn$;

revoke all on function public.vn_lock_take(uuid, text, uuid, int) from public, anon, authenticated;
revoke all on function public.vn_lock_release(uuid, text, uuid) from public, anon, authenticated;
grant execute on function public.vn_lock_take(uuid, text, uuid, int) to service_role;
grant execute on function public.vn_lock_release(uuid, text, uuid) to service_role;
