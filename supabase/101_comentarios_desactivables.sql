-- Las autoras pueden desactivar los comentarios del libro y/o los comentarios por parrafo.
alter table public.stories add column if not exists comments_off boolean not null default false;
alter table public.stories add column if not exists para_off boolean not null default false;

create or replace function public.comments_allowed(sid uuid, para boolean) returns boolean
language sql stable security definer set search_path = public as $fn$
  select coalesce((select case when para then not (s.comments_off or s.para_off) else not s.comments_off end from public.stories s where s.id = sid), false)
$fn$;
revoke all on function public.comments_allowed(uuid, boolean) from public;
grant execute on function public.comments_allowed(uuid, boolean) to authenticated;

drop policy if exists cm_ins on public.comments;
create policy cm_ins on public.comments for insert to authenticated
  with check (user_id = auth.uid() and public.story_public(story_id) and not public.active_ban(auth.uid()) and public.comments_allowed(story_id, false));
drop policy if exists pc_ins on public.paragraph_comments;
create policy pc_ins on public.paragraph_comments for insert to authenticated
  with check (user_id = auth.uid() and public.story_public(story_id) and not public.active_ban(auth.uid()) and public.comments_allowed(story_id, true));
