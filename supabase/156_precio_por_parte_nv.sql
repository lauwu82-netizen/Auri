-- Novela visual: precio por parte (1,5 gemas = 6 cuartos por cada parte de ~3500 caracteres).
-- Se cobra el total de partes al empezar y se devuelve la parte que falle. Ya no hay «gemas extra» por capítulo largo.
insert into public.vn_prices (item, gems, q, note) values
  ('chapter_part', 2, 6, 'Una parte (~3500 caracteres) del análisis de un capítulo en novela visual: 1,5 gemas')
on conflict (item) do update set q = excluded.q, note = excluded.note;
