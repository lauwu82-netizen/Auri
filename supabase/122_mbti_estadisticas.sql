-- MBTI: porcentajes del test rápido ("E,S,T,J" como enteros 0-100, vacío si no hizo el test)
alter table public.profiles add column if not exists mbti_pct text not null default '';
