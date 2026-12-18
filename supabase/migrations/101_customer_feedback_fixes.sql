-- 101: search_sold_products — image_url для UI «Возврат товара».

BEGIN;

DROP FUNCTION IF EXISTS public.search_sold_products(text, numeric, integer, date, date);

CREATE OR REPLACE FUNCTION public.search_sold_products(
  p_sku text DEFAULT NULL,
  p_weight numeric DEFAULT NULL,
  p_days_limit integer DEFAULT NULL,
  p_date_from date DEFAULT NULL,
  p_date_to date DEFAULT NULL
)
RETURNS TABLE (
  id text,
  sku text,
  name text,
  weight_grams numeric,
  size_value text,
  metal_type text,
  price_krw int,
  sold_at timestamptz,
  updated_at timestamptz,
  image_url text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  WITH sale_rows AS (
    SELECT
      COALESCE(p.id, sh.product_id)::text AS product_id,
      COALESCE(p.sku, sh.sku)::text AS product_sku,
      COALESCE(
        NULLIF(btrim(p.notes), ''),
        NULLIF(btrim(p.name ->> 'ru'), ''),
        NULLIF(btrim(p.name ->> 'ko'), ''),
        NULLIF(btrim(p.name::text), ''),
        COALESCE(p.sku, sh.sku)
      )::text AS display_name,
      p.weight_grams,
      p.size_value::text AS size_value,
      COALESCE(NULLIF(btrim(p.metal_type), ''), NULLIF(btrim(p.metal), ''))::text
        AS metal_type,
      COALESCE(sh.price_krw, p.sale_price, 0)::int AS sale_price_krw,
      sh.sold_at_utc AS sold_at_ts,
      public.product_primary_image_url(p) AS image_url
    FROM public.sales_history AS sh
    LEFT JOIN public.products AS p
      ON p.id = sh.product_id
      OR (sh.product_id IS NULL AND p.sku = sh.sku)
    WHERE sh.price_krw > 0
      AND NOT EXISTS (
        SELECT 1
        FROM public.sales_history AS r
        WHERE (r.migration_meta ->> 'reverses_legacy_id') = sh.legacy_id
          AND COALESCE(r.migration_meta ->> 'type', '') = 'return'
      )

    UNION ALL

    SELECT
      p.id::text AS product_id,
      p.sku::text AS product_sku,
      COALESCE(
        NULLIF(btrim(p.notes), ''),
        NULLIF(btrim(p.name ->> 'ru'), ''),
        NULLIF(btrim(p.name ->> 'ko'), ''),
        NULLIF(btrim(p.name::text), ''),
        p.sku
      )::text AS display_name,
      p.weight_grams,
      p.size_value::text AS size_value,
      COALESCE(NULLIF(btrim(p.metal_type), ''), NULLIF(btrim(p.metal), ''))::text
        AS metal_type,
      COALESCE(p.sale_price, 0)::int AS sale_price_krw,
      NULL::timestamptz AS sold_at_ts,
      public.product_primary_image_url(p) AS image_url
    FROM public.products AS p
    WHERE (p.status = 'sold' OR COALESCE(p.stock_quantity, 0) = 0)
      AND NOT EXISTS (
        SELECT 1
        FROM public.sales_history AS sh
        WHERE sh.price_krw > 0
          AND (sh.product_id = p.id OR sh.sku = p.sku)
          AND NOT EXISTS (
            SELECT 1
            FROM public.sales_history AS r
            WHERE (r.migration_meta ->> 'reverses_legacy_id') = sh.legacy_id
              AND COALESCE(r.migration_meta ->> 'type', '') = 'return'
          )
      )
  ),
  deduped AS (
    SELECT DISTINCT ON (lower(btrim(s.product_sku)))
      s.product_id,
      s.product_sku,
      s.display_name,
      s.weight_grams,
      s.size_value,
      s.metal_type,
      s.sale_price_krw,
      s.sold_at_ts,
      s.image_url
    FROM sale_rows AS s
    WHERE btrim(COALESCE(s.product_sku, '')) <> ''
    ORDER BY lower(btrim(s.product_sku)), s.sold_at_ts DESC NULLS LAST
  )
  SELECT
    d.product_id,
    d.product_sku,
    d.display_name,
    d.weight_grams,
    d.size_value,
    d.metal_type,
    d.sale_price_krw,
    d.sold_at_ts,
    d.sold_at_ts AS updated_at,
    NULLIF(btrim(d.image_url), '') AS image_url
  FROM deduped AS d
  WHERE (
    NULLIF(btrim(p_sku), '') IS NULL
    OR d.product_sku ILIKE ('%' || btrim(p_sku) || '%')
  )
  AND (
    p_weight IS NULL
    OR (
      d.weight_grams IS NOT NULL
      AND ROUND(d.weight_grams, 2) = ROUND(p_weight, 2)
    )
  )
  AND (
    p_date_from IS NULL
    OR (
      d.sold_at_ts IS NOT NULL
      AND (timezone('Asia/Seoul', d.sold_at_ts))::date >= p_date_from
    )
  )
  AND (
    p_date_to IS NULL
    OR (
      d.sold_at_ts IS NOT NULL
      AND (timezone('Asia/Seoul', d.sold_at_ts))::date <= p_date_to
    )
  )
  AND (
    p_date_from IS NOT NULL
    OR p_date_to IS NOT NULL
    OR p_days_limit IS NULL
    OR (
      d.sold_at_ts IS NOT NULL
      AND d.sold_at_ts >= NOW() - (p_days_limit || ' days')::interval
    )
  )
  ORDER BY d.sold_at_ts DESC NULLS LAST
  LIMIT 200;
END;
$$;

COMMENT ON FUNCTION public.search_sold_products(text, numeric, integer, date, date) IS
  'Возврат: sales_history + sold без history; image_url через product_primary_image_url(products).';

REVOKE ALL ON FUNCTION public.search_sold_products(text, numeric, integer, date, date) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.search_sold_products(text, numeric, integer, date, date)
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- apply_user_referral_code: блок анонимной накрутки 10 000 ₩
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.apply_user_referral_code(p_code text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid      uuid := auth.uid();
  v_raw      text;
  v_norm     text;
  v_existing uuid;
  v_referrer uuid;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'not_authenticated');
  END IF;

  IF EXISTS (
    SELECT 1
    FROM auth.users AS u
    WHERE u.id = v_uid
      AND (
        COALESCE(u.is_anonymous, false) = true
        OR COALESCE(u.raw_app_meta_data ->> 'provider', '') = 'anonymous'
      )
  ) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'account_link_required');
  END IF;

  v_raw := upper(btrim(COALESCE(p_code, '')));
  IF left(v_raw, 3) = 'DJ-' AND char_length(v_raw) = 11 THEN
    v_norm := v_raw;
  ELSIF left(v_raw, 3) <> 'DJ-' AND char_length(v_raw) = 8 THEN
    v_norm := 'DJ-' || v_raw;
  ELSE
    RETURN jsonb_build_object('ok', false, 'error', 'invalid_code');
  END IF;

  INSERT INTO public.profiles (id, referral_code)
  VALUES (v_uid, 'DJ-' || upper(left(replace(v_uid::text, '-', ''), 8)))
  ON CONFLICT (id) DO NOTHING;

  SELECT referred_by_user_id
  INTO v_existing
  FROM public.profiles
  WHERE id = v_uid
  FOR UPDATE;

  IF v_existing IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'already_referred');
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.orders AS o
    WHERE o.user_id = v_uid
      AND o.status IN ('paid', 'shipped', 'delivered', 'completed')
  ) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'already_has_orders');
  END IF;

  SELECT p.id
  INTO v_referrer
  FROM public.profiles AS p
  WHERE p.referral_code = v_norm;

  IF v_referrer IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'invalid_code');
  END IF;

  IF v_referrer = v_uid THEN
    RETURN jsonb_build_object('ok', false, 'error', 'self_referral');
  END IF;

  UPDATE public.profiles
  SET
    referred_by_user_id = v_referrer,
    bonus_balance = bonus_balance + 10000
  WHERE id = v_uid
    AND referred_by_user_id IS NULL;

  INSERT INTO public.bonus_transactions (
    user_id,
    tx_type,
    amount_krw,
    idempotency_key,
    description
  )
  VALUES (
    v_uid,
    'referral_signup',
    10000,
    'ref_signup:' || v_uid::text,
    'Бонус за регистрацию по коду друга'
  )
  ON CONFLICT (idempotency_key) DO NOTHING;

  RETURN jsonb_build_object('ok', true, 'bonus_added', 10000);
END;
$$;

COMMENT ON FUNCTION public.apply_user_referral_code(text) IS
  'Приведи друга: +10 000 ₩ invitee; anonymous auth → account_link_required.';

REVOKE ALL ON FUNCTION public.apply_user_referral_code(text) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.apply_user_referral_code(text) TO authenticated;

-- ---------------------------------------------------------------------------
-- Google Play: счётчик установок (app_settings) + RPC + ежедневный cron (09:00 KST)
-- ---------------------------------------------------------------------------
ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS google_play_installs_count integer;

ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS google_play_installs_synced_at timestamptz;

CREATE OR REPLACE FUNCTION public.get_google_play_installs_stats()
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT jsonb_build_object(
    'count', s.google_play_installs_count,
    'synced_at', s.google_play_installs_synced_at
  )
  FROM public.app_settings AS s
  WHERE s.id = 1;
$$;

COMMENT ON FUNCTION public.get_google_play_installs_stats() IS
  'Установки Google Play: count + synced_at из app_settings (id=1).';

REVOKE ALL ON FUNCTION public.get_google_play_installs_stats() FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.get_google_play_installs_stats()
  TO authenticated, service_role;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'cron') THEN
    CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;

    PERFORM cron.unschedule(j.jobid)
    FROM cron.job AS j
    WHERE j.jobname = 'sync_google_play_installs_daily';

    PERFORM cron.schedule(
      'sync_google_play_installs_daily',
      '0 0 * * *',
      $cron$
      SELECT net.http_post(
        url := 'https://iuezgsvihzhfnrdpdbzn.supabase.co/functions/v1/sync-google-play-installs',
        headers := CASE
          WHEN NULLIF(btrim(current_setting('app.settings.service_role_key', true)), '') IS NOT NULL
          THEN jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization',
            'Bearer ' || current_setting('app.settings.service_role_key', true)
          )
          ELSE jsonb_build_object('Content-Type', 'application/json')
        END,
        body := '{}'::jsonb
      );
      $cron$
    );
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    NULL;
END;
$$;

-- ---------------------------------------------------------------------------
-- Поддержка: очистка phone в админке + ADMIN fallback из sellers
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.upsert_seller_by_admin(
  text, text, boolean, numeric, numeric, numeric, numeric, numeric, numeric, text, boolean, text, text
);

CREATE OR REPLACE FUNCTION public.upsert_seller_by_admin(
  p_promo_code text,
  p_name text,
  p_is_active boolean DEFAULT true,
  p_gold_commission_percent numeric DEFAULT 0,
  p_silver_commission_percent numeric DEFAULT 0,
  p_app_gold_commission_percent numeric DEFAULT 0,
  p_app_silver_commission_percent numeric DEFAULT 0,
  p_app_gold_buyer_discount_percent numeric DEFAULT 0,
  p_app_silver_buyer_discount_percent numeric DEFAULT 0,
  p_login_password text DEFAULT NULL,
  p_reset_pin boolean DEFAULT false,
  p_phone text DEFAULT NULL,
  p_messenger_contact text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_code text;
  v_name text;
  v_gold numeric(5, 2);
  v_silver numeric(5, 2);
  v_app_gold numeric(5, 2);
  v_app_silver numeric(5, 2);
  v_app_gold_disc numeric(5, 2);
  v_app_silver_disc numeric(5, 2);
  v_pwd text;
  v_is_active boolean;
  v_is_system_admin boolean;
  v_phone text;
  v_messenger text;
BEGIN
  v_code := upper(btrim(COALESCE(p_promo_code, '')));
  v_name := btrim(COALESCE(p_name, ''));
  v_is_system_admin := (v_code = 'ADMIN');

  IF v_code = '' OR v_name = '' THEN
    RAISE EXCEPTION 'invalid_input'
      USING ERRCODE = '22023',
            MESSAGE = 'promo_code и name обязательны';
  END IF;

  IF NOT v_is_system_admin
     AND (length(v_code) <> 6 OR v_code !~ '^[A-Z0-9]{6}$') THEN
    RAISE EXCEPTION 'invalid_promo_code'
      USING ERRCODE = '22023',
            MESSAGE = 'promo_code: ровно 6 символов A-Z или 0-9 (кроме системного ADMIN)';
  END IF;

  v_gold := round(COALESCE(p_gold_commission_percent, 0)::numeric, 2);
  v_silver := round(COALESCE(p_silver_commission_percent, 0)::numeric, 2);
  v_app_gold := round(COALESCE(p_app_gold_commission_percent, 0)::numeric, 2);
  v_app_silver := round(COALESCE(p_app_silver_commission_percent, 0)::numeric, 2);
  v_app_gold_disc := round(COALESCE(p_app_gold_buyer_discount_percent, 0)::numeric, 2);
  v_app_silver_disc := round(COALESCE(p_app_silver_buyer_discount_percent, 0)::numeric, 2);

  IF v_gold < 0 OR v_gold > 100
     OR v_silver < 0 OR v_silver > 100
     OR v_app_gold < 0 OR v_app_gold > 100
     OR v_app_silver < 0 OR v_app_silver > 100
     OR v_app_gold_disc < 0 OR v_app_gold_disc > 100
     OR v_app_silver_disc < 0 OR v_app_silver_disc > 100 THEN
    RAISE EXCEPTION 'invalid_commission'
      USING ERRCODE = '22023',
            MESSAGE = 'commission percent must be 0..100';
  END IF;

  v_pwd := NULLIF(btrim(COALESCE(p_login_password, '')), '');
  v_is_active := COALESCE(p_is_active, true);
  IF v_is_system_admin THEN
    v_is_active := true;
  END IF;

  v_phone := NULLIF(btrim(COALESCE(p_phone, '')), '');
  v_messenger := NULLIF(btrim(COALESCE(p_messenger_contact, '')), '');

  INSERT INTO public.sellers (
    promo_code,
    name,
    is_active,
    gold_commission_percent,
    silver_commission_percent,
    app_gold_commission_percent,
    app_silver_commission_percent,
    app_gold_buyer_discount_percent,
    app_silver_buyer_discount_percent,
    login_password,
    pin_code,
    phone,
    messenger_contact
  )
  VALUES (
    v_code,
    v_name,
    v_is_active,
    v_gold,
    v_silver,
    v_app_gold,
    v_app_silver,
    v_app_gold_disc,
    v_app_silver_disc,
    v_pwd,
    CASE WHEN COALESCE(p_reset_pin, false) THEN NULL ELSE NULL END,
    v_phone,
    v_messenger
  )
  ON CONFLICT (promo_code) DO UPDATE SET
    name = EXCLUDED.name,
    is_active = CASE
      WHEN v_is_system_admin THEN true
      ELSE EXCLUDED.is_active
    END,
    gold_commission_percent = EXCLUDED.gold_commission_percent,
    silver_commission_percent = EXCLUDED.silver_commission_percent,
    app_gold_commission_percent = EXCLUDED.app_gold_commission_percent,
    app_silver_commission_percent = EXCLUDED.app_silver_commission_percent,
    app_gold_buyer_discount_percent = EXCLUDED.app_gold_buyer_discount_percent,
    app_silver_buyer_discount_percent = EXCLUDED.app_silver_buyer_discount_percent,
    login_password = CASE
      WHEN v_pwd IS NOT NULL THEN v_pwd
      ELSE public.sellers.login_password
    END,
    pin_code = CASE
      WHEN COALESCE(p_reset_pin, false) THEN NULL
      ELSE public.sellers.pin_code
    END,
    phone = EXCLUDED.phone,
    messenger_contact = EXCLUDED.messenger_contact;

  IF v_is_system_admin THEN
    UPDATE public.sales_history AS sh
    SET
      commission_percent = public.seller_commission_rate_for_metal(
        v_gold,
        v_silver,
        COALESCE(NULLIF(btrim(sh.metal_category), ''), 'other')
      ),
      commission_krw = public.seller_commission_krw(
        sh.price_krw,
        sh.list_price_krw,
        public.seller_commission_rate_for_metal(
          v_gold,
          v_silver,
          COALESCE(NULLIF(btrim(sh.metal_category), ''), 'other')
        )
      )
    WHERE upper(btrim(COALESCE(sh.seller_code, ''))) = 'ADMIN'
      AND sh.price_krw <> 0;
  END IF;

  RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION public.upsert_seller_by_admin(
  text, text, boolean, numeric, numeric, numeric, numeric, numeric, numeric, text, boolean, text, text
) TO anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.get_customer_support_contact(p_user_id uuid DEFAULT auth.uid())
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := COALESCE(p_user_id, auth.uid());
  v_ref text;
  v_name text;
  v_code text;
  v_phone text;
  v_messenger text;
BEGIN
  IF v_uid IS NOT NULL THEN
    SELECT p.referred_by_seller
    INTO v_ref
    FROM public.profiles AS p
    WHERE p.id = v_uid;

    IF v_ref IS NOT NULL
       AND btrim(v_ref) <> ''
       AND upper(btrim(v_ref)) <> 'ADMIN' THEN
      SELECT
        s.name,
        s.promo_code,
        NULLIF(btrim(s.phone), ''),
        NULLIF(btrim(s.messenger_contact), '')
      INTO v_name, v_code, v_phone, v_messenger
      FROM public.sellers AS s
      WHERE s.promo_code = upper(btrim(v_ref))
        AND COALESCE(s.is_active, false)
        AND COALESCE(NULLIF(btrim(s.phone), ''), NULLIF(btrim(s.messenger_contact), '')) IS NOT NULL;

      IF FOUND THEN
        RETURN jsonb_build_object(
          'is_admin_fallback', false,
          'seller_name', v_name,
          'promo_code', v_code,
          'phone', v_phone,
          'messenger_contact', v_messenger
        );
      END IF;
    END IF;
  END IF;

  SELECT
    s.name,
    s.promo_code,
    NULLIF(btrim(s.phone), ''),
    NULLIF(btrim(s.messenger_contact), '')
  INTO v_name, v_code, v_phone, v_messenger
  FROM public.sellers AS s
  WHERE upper(btrim(s.promo_code)) = 'ADMIN'
    AND COALESCE(s.is_active, false)
    AND COALESCE(NULLIF(btrim(s.phone), ''), NULLIF(btrim(s.messenger_contact), '')) IS NOT NULL;

  IF FOUND THEN
    RETURN jsonb_build_object(
      'is_admin_fallback', true,
      'seller_name', COALESCE(v_name, 'Администратор'),
      'promo_code', COALESCE(v_code, 'ADMIN'),
      'phone', v_phone,
      'messenger_contact', v_messenger
    );
  END IF;

  RETURN jsonb_build_object(
    'is_admin_fallback', true,
    'seller_name', 'Администратор',
    'promo_code', 'ADMIN',
    'phone', '010-2303-8257',
    'messenger_contact', NULL
  );
END;
$$;

COMMENT ON FUNCTION public.get_customer_support_contact(uuid) IS
  'Продавец по referral, иначе phone/messenger ADMIN из sellers, иначе один фоллбек.';

REVOKE ALL ON FUNCTION public.get_customer_support_contact(uuid) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.get_customer_support_contact(uuid)
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Онлайн-продажи: отчёт (PWA / Toss, без лома и POS)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_online_sales_report_summary(
  p_date_from date,
  p_date_to date
)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH online_rows AS (
    SELECT
      sh.price_krw,
      COALESCE(
        sh.metal_category,
        public.classify_metal_from_sales_payload(sh.raw_legacy_payload),
        public.classify_jewelry_metal_category(p.metal, p.metal_type),
        'other'
      ) AS metal_category,
      COALESCE(
        p.weight_grams,
        NULLIF((sh.raw_legacy_payload ->> 'weight_grams')::numeric, 0),
        0
      ) AS weight_grams,
      upper(COALESCE(
        NULLIF(btrim(o.seller_code), ''),
        NULLIF(btrim(sh.seller_code), ''),
        'ADMIN'
      )) AS seller_code,
      COALESCE(
        NULLIF(btrim(o.seller_name), ''),
        NULLIF(btrim(sh.seller_name), ''),
        'Администратор'
      ) AS seller_name
    FROM public.sales_history AS sh
    INNER JOIN public.products AS p ON p.id = sh.product_id
    LEFT JOIN public.orders AS o ON o.id = NULLIF(btrim(p.sold_order_id), '')
    WHERE sh.sold_date_kst BETWEEN p_date_from AND p_date_to
      AND sh.price_krw > 0
      AND COALESCE(p.sold_channel, '') = 'pwa'
      AND NULLIF(btrim(p.sold_order_id), '') IS NOT NULL
      AND NULLIF(btrim(sh.migration_meta ->> 'pos_order_id'), '') IS NULL
      AND COALESCE(sh.migration_meta ->> 'logged_by', '') IS DISTINCT FROM 'archive_admin_pos_sale'
      AND COALESCE(sh.source_system, '') IS DISTINCT FROM 'DrJaw'
      AND NOT EXISTS (
        SELECT 1
        FROM public.sales_history AS r
        WHERE (r.migration_meta ->> 'reverses_legacy_id') = sh.legacy_id
          AND COALESCE(r.migration_meta ->> 'type', '') = 'return'
      )
  ),
  totals AS (
    SELECT
      COALESCE(sum(price_krw), 0)::bigint AS total_krw,
      COALESCE(count(*), 0)::bigint AS total_count,
      COALESCE(sum(weight_grams) FILTER (WHERE metal_category = 'gold'), 0) AS gold_weight_grams,
      COALESCE(sum(price_krw) FILTER (WHERE metal_category = 'gold'), 0)::bigint AS gold_amount_krw,
      COALESCE(count(*) FILTER (WHERE metal_category = 'gold'), 0)::bigint AS gold_count,
      COALESCE(sum(weight_grams) FILTER (WHERE metal_category = 'silver'), 0) AS silver_weight_grams,
      COALESCE(sum(price_krw) FILTER (WHERE metal_category = 'silver'), 0)::bigint AS silver_amount_krw,
      COALESCE(count(*) FILTER (WHERE metal_category = 'silver'), 0)::bigint AS silver_count
    FROM online_rows
  ),
  by_seller AS (
    SELECT
      seller_code,
      seller_name,
      COALESCE(count(*), 0)::bigint AS items_count,
      COALESCE(sum(price_krw), 0)::bigint AS total_krw,
      COALESCE(sum(weight_grams) FILTER (WHERE metal_category = 'gold'), 0) AS gold_weight_grams,
      COALESCE(sum(price_krw) FILTER (WHERE metal_category = 'gold'), 0)::bigint AS gold_amount_krw,
      COALESCE(count(*) FILTER (WHERE metal_category = 'gold'), 0)::bigint AS gold_count,
      COALESCE(sum(weight_grams) FILTER (WHERE metal_category = 'silver'), 0) AS silver_weight_grams,
      COALESCE(sum(price_krw) FILTER (WHERE metal_category = 'silver'), 0)::bigint AS silver_amount_krw,
      COALESCE(count(*) FILTER (WHERE metal_category = 'silver'), 0)::bigint AS silver_count
    FROM online_rows
    GROUP BY seller_code, seller_name
  )
  SELECT jsonb_build_object(
    'total_krw', t.total_krw,
    'total_count', t.total_count,
    'gold_weight_grams', t.gold_weight_grams,
    'gold_amount_krw', t.gold_amount_krw,
    'gold_count', t.gold_count,
    'silver_weight_grams', t.silver_weight_grams,
    'silver_amount_krw', t.silver_amount_krw,
    'silver_count', t.silver_count,
    'by_sellers', COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'seller_code', b.seller_code,
            'seller_name', b.seller_name,
            'items_count', b.items_count,
            'total_krw', b.total_krw,
            'gold_weight_grams', b.gold_weight_grams,
            'gold_amount_krw', b.gold_amount_krw,
            'gold_count', b.gold_count,
            'silver_weight_grams', b.silver_weight_grams,
            'silver_amount_krw', b.silver_amount_krw,
            'silver_count', b.silver_count
          )
          ORDER BY b.total_krw DESC, b.seller_code
        )
        FROM by_seller AS b
      ),
      '[]'::jsonb
    )
  )
  FROM totals AS t;
$$;

CREATE OR REPLACE FUNCTION public.list_online_sales_report(
  p_date_from date,
  p_date_to date,
  p_seller_query text DEFAULT NULL,
  p_limit integer DEFAULT 200,
  p_offset integer DEFAULT 0
)
RETURNS TABLE (
  sale_id uuid,
  product_id text,
  order_id text,
  sku text,
  product_name text,
  metal_category text,
  weight_grams numeric,
  price_krw bigint,
  sold_at timestamptz,
  seller_code text,
  seller_name text,
  image_url text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    sh.id AS sale_id,
    sh.product_id,
    NULLIF(btrim(p.sold_order_id), '') AS order_id,
    COALESCE(NULLIF(btrim(sh.sku), ''), NULLIF(btrim(p.sku), '')) AS sku,
    COALESCE(
      NULLIF(btrim(p.name ->> 'ru'), ''),
      NULLIF(btrim(p.name ->> 'ko'), ''),
      NULLIF(btrim(sh.sku), ''),
      NULLIF(btrim(p.sku), '')
    ) AS product_name,
    COALESCE(
      sh.metal_category,
      public.classify_metal_from_sales_payload(sh.raw_legacy_payload),
      public.classify_jewelry_metal_category(p.metal, p.metal_type),
      'other'
    ) AS metal_category,
    COALESCE(
      p.weight_grams,
      NULLIF((sh.raw_legacy_payload ->> 'weight_grams')::numeric, 0),
      0
    ) AS weight_grams,
    sh.price_krw,
    sh.sold_at_utc AS sold_at,
    upper(COALESCE(
      NULLIF(btrim(o.seller_code), ''),
      NULLIF(btrim(sh.seller_code), ''),
      'ADMIN'
    ))::text AS seller_code,
    COALESCE(
      NULLIF(btrim(o.seller_name), ''),
      NULLIF(btrim(sh.seller_name), ''),
      'Администратор'
    ) AS seller_name,
    NULLIF(btrim(public.product_primary_image_url(p)), '') AS image_url
  FROM public.sales_history AS sh
  INNER JOIN public.products AS p ON p.id = sh.product_id
  LEFT JOIN public.orders AS o ON o.id = NULLIF(btrim(p.sold_order_id), '')
  WHERE sh.sold_date_kst BETWEEN p_date_from AND p_date_to
    AND sh.price_krw > 0
    AND COALESCE(p.sold_channel, '') = 'pwa'
    AND NULLIF(btrim(p.sold_order_id), '') IS NOT NULL
    AND NULLIF(btrim(sh.migration_meta ->> 'pos_order_id'), '') IS NULL
    AND COALESCE(sh.migration_meta ->> 'logged_by', '') IS DISTINCT FROM 'archive_admin_pos_sale'
    AND COALESCE(sh.source_system, '') IS DISTINCT FROM 'DrJaw'
    AND NOT EXISTS (
      SELECT 1
      FROM public.sales_history AS r
      WHERE (r.migration_meta ->> 'reverses_legacy_id') = sh.legacy_id
        AND COALESCE(r.migration_meta ->> 'type', '') = 'return'
    )
    AND (
      NULLIF(btrim(COALESCE(p_seller_query, '')), '') IS NULL
      OR upper(COALESCE(
          NULLIF(btrim(o.seller_code), ''),
          NULLIF(btrim(sh.seller_code), ''),
          'ADMIN'
        )) = upper(btrim(p_seller_query))
      OR upper(COALESCE(
          NULLIF(btrim(o.seller_name), ''),
          NULLIF(btrim(sh.seller_name), ''),
          'Администратор'
        )) LIKE '%' || upper(btrim(p_seller_query)) || '%'
    )
  ORDER BY sh.sold_at_utc DESC NULLS LAST, sh.legacy_id DESC
  LIMIT GREATEST(LEAST(COALESCE(p_limit, 200), 500), 1)
  OFFSET GREATEST(COALESCE(p_offset, 0), 0);
$$;

REVOKE ALL ON FUNCTION public.get_online_sales_report_summary(date, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_online_sales_report_summary(date, date)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.list_online_sales_report(date, date, text, integer, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.list_online_sales_report(date, date, text, integer, integer)
  TO authenticated, service_role;

COMMIT;