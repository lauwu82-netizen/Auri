-- REDES · parte 2: fotos borrosas que se desbloquean por capítulo (2 gemas, primero las moradas y luego las cian).
-- El desbloqueo es permanente y vale para todas las fotos de ese capítulo. VIP y Owner ven todo sin pagar.
-- (El anuncio queda apagado en la app hasta tener dominio propio y red de anuncios; cuando llegue, solo se agrega otro camino a esta misma tabla.)

create table if not exists public.redes_unlocks (
  uid uuid not null references auth.users(id) on delete cascade,
  story_id uuid not null references public.stories(id) on delete cascade,
  chapter int not null check (chapter between 1 and 9999),
  how text not null default $q$gems$q$,
  created_at timestamptz not null default now(),
  primary key (uid, story_id, chapter)
);
alter table public.redes_unlocks enable row level security;
drop policy if exists redes_unlocks_sel on public.redes_unlocks;
create policy redes_unlocks_sel on public.redes_unlocks for select to authenticated using (uid = auth.uid());
revoke insert, update, delete on public.redes_unlocks from anon, authenticated;

create or replace function public.redes_unlock(p_story uuid, p_chapter int) returns jsonb
language plpgsql security definer set search_path = public as $fn$
declare me uuid := auth.uid(); vip boolean; sp jsonb;
begin
  if me is null then raise exception $q$Inicia sesión$q$; end if;
  if p_chapter is null or p_chapter < 1 or p_chapter > 9999 then raise exception $q$Capítulo no válido$q$; end if;
  if not (public.story_public(p_story) or public.story_owner(p_story) = me) then raise exception $q$Ese libro no existe$q$; end if;
  if not exists (select 1 from public.redes_books where story_id = p_story and enabled) then raise exception $q$Este libro no tiene redes$q$; end if;
  if exists (select 1 from public.redes_unlocks where uid = me and story_id = p_story and chapter = p_chapter) then
    return jsonb_build_object($q$ok$q$, true, $q$already$q$, true);
  end if;
  select (vip_until is not null and vip_until > now()) or public.is_owner() into vip from public.profiles where id = me;
  if public.story_owner(p_story) = me or coalesce(vip, false) then
    return jsonb_build_object($q$ok$q$, true, $q$free$q$, true);
  end if;
  -- 2 gemas = 8 cuartos; gems_spend cobra primero las moradas y luego las cian
  sp := public.gems_spend(me, 8, $q$fotos de redes$q$, $q$rsun:$q$ || p_story || $q$:$q$ || p_chapter, false);
  if not (sp->>$q$ok$q$)::boolean then raise exception $q$No te alcanzan las gemas$q$; end if;
  insert into public.redes_unlocks (uid, story_id, chapter, how) values (me, p_story, p_chapter, $q$gems$q$) on conflict do nothing;
  return jsonb_build_object($q$ok$q$, true, $q$cyan$q$, sp->$q$cyan$q$, $q$purple$q$, sp->$q$purple$q$);
end $fn$;
revoke all on function public.redes_unlock(uuid, int) from public, anon;
grant execute on function public.redes_unlock(uuid, int) to authenticated;
