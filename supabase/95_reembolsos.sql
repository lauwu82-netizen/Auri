-- Solicitudes de reembolso: las envia cualquier cuenta; solo la Owner las ve todas y decide.
-- Quien pide ve unicamente las suyas. Limite: 3 solicitudes al dia por cuenta. Al decidir, se avisa a quien la envio.
create table if not exists public.refund_requests (
  id uuid primary key default gen_random_uuid(),
  by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  what text not null check (char_length(what) between 1 and 300),
  reason text not null check (char_length(reason) between 1 and 800),
  status text not null default $q$open$q$ check (status in ($q$open$q$, $q$approved$q$, $q$rejected$q$)),
  note text not null default $q$$q$ check (char_length(note) <= 600),
  created_at timestamptz not null default now(),
  handled_at timestamptz
);
create index if not exists refund_requests_by_idx on public.refund_requests(by, created_at desc);
alter table public.refund_requests enable row level security;

drop policy if exists rf_ins on public.refund_requests;
create policy rf_ins on public.refund_requests for insert to authenticated
  with check (by = auth.uid() and status = $q$open$q$ and (select count(*) from public.refund_requests r where r.by = auth.uid() and r.created_at > now() - interval $q$1 day$q$) < 3);
drop policy if exists rf_sel on public.refund_requests;
create policy rf_sel on public.refund_requests for select to authenticated using (by = auth.uid() or public.is_owner());
drop policy if exists rf_upd on public.refund_requests;
create policy rf_upd on public.refund_requests for update to authenticated using (public.is_owner()) with check (public.is_owner());

create or replace function public.refund_decided() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if new.status <> old.status and new.status in ($q$approved$q$, $q$rejected$q$) then
    new.handled_at := now();
    insert into public.notifications (user_id, type, extra)
    values (new."by", $q$sys$q$, case when new.status = $q$approved$q$
      then $q$Tu solicitud de reembolso fue aprobada. Te escribiremos para completarlo.$q$
      else $q$Tu solicitud de reembolso no fue aprobada. Si crees que es un error, puedes escribirnos desde Reportar un error.$q$ end);
  end if;
  return new;
end $fn$;
drop trigger if exists trg_refund_decided on public.refund_requests;
create trigger trg_refund_decided before update on public.refund_requests for each row execute function public.refund_decided();
