-- Color del nombre para quien tiene VIP (el servidor de la app lo muestra solo si el VIP sigue vigente).
alter table public.profiles add column if not exists name_color text;
alter table public.profiles drop constraint if exists profiles_name_color_check;
alter table public.profiles add constraint profiles_name_color_check check (name_color is null or name_color in ($q$morado$q$, $q$rosa$q$, $q$azul$q$, $q$verde$q$, $q$dorado$q$, $q$rojo$q$));
