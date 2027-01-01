-- 190: Fotos del chat en un almacen PRIVADO (antes iban al almacen publico «images»).
-- En el mensaje se guarda «dm:<id de quien la envia>/<codigo>.<ext>». Se ven con enlaces temporales:
-- solo las puede ver quien la envio, quien la recibe (si hay un mensaje con esa foto para esa persona) y el equipo de administracion.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ($q$dm$q$, $q$dm$q$, false, 5242880, array[$q$image/jpeg$q$, $q$image/png$q$, $q$image/webp$q$, $q$image/gif$q$])
on conflict (id) do update set public = false, file_size_limit = 5242880, allowed_mime_types = array[$q$image/jpeg$q$, $q$image/png$q$, $q$image/webp$q$, $q$image/gif$q$];

drop policy if exists dm_img_ins on storage.objects;
create policy dm_img_ins on storage.objects for insert to authenticated
  with check (bucket_id = $q$dm$q$ and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists dm_img_upd on storage.objects;
create policy dm_img_upd on storage.objects for update to authenticated
  using (bucket_id = $q$dm$q$ and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = $q$dm$q$ and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists dm_img_sel on storage.objects;
create policy dm_img_sel on storage.objects for select to authenticated
  using (bucket_id = $q$dm$q$ and (
    (storage.foldername(name))[1] = auth.uid()::text
    or exists (select 1 from public.messages m where m.img = $q$dm:$q$ || name and m.recipient = auth.uid())
    or public.is_admin_plus()));

drop policy if exists dm_img_del on storage.objects;
create policy dm_img_del on storage.objects for delete to authenticated
  using (bucket_id = $q$dm$q$ and ((storage.foldername(name))[1] = auth.uid()::text or public.is_owner()));

-- Nadie puede apuntar a la carpeta privada de otra persona: un mensaje «dm:...» solo puede citar la carpeta de quien lo envia.
create or replace function public.guard_message_dm_ref() returns trigger
language plpgsql security definer set search_path = public as $fn$
begin
  if new.img like $q$dm:%$q$ and auth.uid() is not null and new.img not like $q$dm:$q$ || new.sender::text || $q$/%$q$ then
    raise exception $q$Foto no valida$q$ using errcode = $q$42501$q$;
  end if;
  return new;
end $fn$;
drop trigger if exists guard_message_dm_ref on public.messages;
create trigger guard_message_dm_ref before insert on public.messages for each row execute function public.guard_message_dm_ref();

select count(*) as fotos_privadas_listo from storage.buckets where id = $q$dm$q$ and public = false;
