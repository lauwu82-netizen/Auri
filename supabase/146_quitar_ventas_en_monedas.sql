-- Regla nueva: las colaboradoras ganan SOLO por dinero real (codigo de creadora y colecciones de colaboracion).
-- Los cosmeticos comprados con AuriCoins no pagan nada a nadie, asi que se quita el registro de ventas en monedas (SQL 144).
-- Se mantiene lo demas: credito de la creadora en los articulos (143) y codigos de creadora (145).

drop trigger if exists coin_ledger_collab_sale on public.coin_ledger;
drop function if exists public.collab_sale_log();
drop function if exists public.collab_stats();
drop table if exists public.collab_sales;
drop function if exists public.collab_sales_lock();
