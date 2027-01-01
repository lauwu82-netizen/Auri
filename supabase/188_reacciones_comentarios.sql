-- 188: Reacciones de Auri en los comentarios (Me divierte y Me entristece).
-- «Me gusta» sigue siendo comment_likes; aquí solo van las otras reacciones, una fila por persona y reacción.
create table if not exists public.comment_reacts (
  comment_id uuid not null references public.comments(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  kind       text not null check (kind in ('laugh', 'sad')),
  primary key (comment_id, user_id, kind)
);
create index if not exists comment_reacts_user_idx on public.comment_reacts(user_id);
alter table public.comment_reacts enable row level security;
drop policy if exists cr_sel on public.comment_reacts; create policy cr_sel on public.comment_reacts for select using (true);
drop policy if exists cr_ins on public.comment_reacts; create policy cr_ins on public.comment_reacts for insert to authenticated with check (user_id = auth.uid());
drop policy if exists cr_del on public.comment_reacts; create policy cr_del on public.comment_reacts for delete to authenticated using (user_id = auth.uid());
grant select on public.comment_reacts to anon, authenticated;
grant insert, delete on public.comment_reacts to authenticated;

select count(*) as reacciones_listo from information_schema.tables where table_schema = 'public' and table_name = 'comment_reacts';
