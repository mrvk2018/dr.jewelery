-- Новогодняя тема витрины: флаг в app_settings + RPC для админ-переключателя.
BEGIN;

ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS new_year_theme_enabled boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.set_new_year_theme_enabled(p_enabled boolean)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.app_settings (id, new_year_theme_enabled, updated_at)
  VALUES (1, COALESCE(p_enabled, false), now())
  ON CONFLICT (id) DO UPDATE SET
    new_year_theme_enabled = EXCLUDED.new_year_theme_enabled,
    updated_at = now();
  RETURN COALESCE(p_enabled, false);
END;
$$;

REVOKE ALL ON FUNCTION public.set_new_year_theme_enabled(boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.set_new_year_theme_enabled(boolean) TO anon, authenticated;

COMMIT;