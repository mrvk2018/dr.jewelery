-- Домашний филиал продавца для предвыбора магазина смены на POS-терминале.

BEGIN;

ALTER TABLE public.sellers
  ADD COLUMN IF NOT EXISTS home_store_location text;

ALTER TABLE public.sellers DROP CONSTRAINT IF EXISTS sellers_home_store_location_check;
ALTER TABLE public.sellers
  ADD CONSTRAINT sellers_home_store_location_check
  CHECK (
    home_store_location IS NULL
    OR upper(btrim(home_store_location)) IN ('ICN', 'ANS')
  );

COMMENT ON COLUMN public.sellers.home_store_location IS
  'Домашняя точка продавца (ICN/ANS) для предвыбора магазина смены в POS-терминале.';

COMMIT;