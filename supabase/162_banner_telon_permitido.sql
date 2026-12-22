-- Permite la forma de banner «telon» (Telón de gala) en profiles.banner_shape.
alter table public.profiles drop constraint if exists profiles_banner_shape_chk;
alter table public.profiles add constraint profiles_banner_shape_chk check (banner_shape in ($q$$q$, $q$ondas$q$, $q$nube$q$, $q$feston$q$, $q$petalos$q$, $q$gotico$q$, $q$telon$q$));
