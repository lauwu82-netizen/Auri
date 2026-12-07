-- Deja la cuenta @dani como nueva para probar compras: sin cosmeticos, sin pases, sin VIP, sin monedas ni gemas, sin regalos ni pagos.
-- Conserva su foto, nombre, biografia y el ACCESO A LA TIENDA (tester:store). Para otra cuenta, cambia 'dani' en la primera linea.
do $fn$
declare u uuid;
begin
  select id into u from public.profiles where lower(username) = lower($q$dani$q$);
  if u is null then raise exception $q$No encuentro la cuenta @dani$q$; end if;

  perform set_config($q$auri.bypass$q$, $q$1$q$, true);
  update public.profiles set
    items = array[$q$tester:store$q$], titles = array[]::text[], skins = array[]::text[], bows = array[]::text[],
    badges_shown = null, frame_sel = null, cos_top = null, cos_adj = null, cos_bot = null, pet = null, pet_f = null, ftitle = null,
    seal_adj = null, photo_shape = $q$$q$, halo = $q$$q$, banner_shape = $q$$q$, title_sel = null, name_font = null, name_color = null,
    chat_skin = null, vip_until = null, pass_r = null, pass_w = null
  where id = u;
  perform set_config($q$auri.bypass$q$, $q$0$q$, true);

  update public.wallets set cyan = 0, purple = 0, coins = 0, updated_at = now() where uid = u;
  delete from public.gem_ledger where uid = u;
  delete from public.coin_ledger where uid = u;
  delete from public.rewards where to_uid = u;
  delete from public.daily_rewards where uid = u;
  delete from public.pass_claims where uid = u;
  delete from public.pass_owned where uid = u;
  delete from public.mission_claims where uid = u;
  delete from public.pass_vouchers where uid = u;
  delete from public.purchase_gifts where to_uid = u or from_uid = u;
  delete from public.payments where uid = u;
end $fn$;
