-- 099: онлайн-заказы staff RPC, черновики Toss 24ч, контакты продавца в upsert

BEGIN;

-- ---------------------------------------------------------------------------
-- Снимок позиций заказа: fallback из products / order_drafts
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enrich_order_items_snapshot(
  p_order_id text,
  p_existing jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  v_snap jsonb;
  v_ids text[];
BEGIN
  IF p_existing IS NOT NULL
     AND jsonb_typeof(p_existing) = 'array'
     AND jsonb_array_length(p_existing) > 0 THEN
    RETURN p_existing;
  END IF;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', p.id,
        'sku', p.sku,
        'title', COALESCE(
          NULLIF(btrim(p.name ->> 'ru'), ''),
          NULLIF(btrim(p.name ->> 'ko'), ''),
          ''
        ),
        'image_url', p.image_url,
        'weight_grams', p.weight_grams,
        'size', COALESCE(
          NULLIF(btrim(p.size_text), ''),
          NULLIF(btrim(p.size_value::text), ''),
          ''
        ),
        'insert', p."insert",
        'metal', p.metal,
        'price_krw', p.sale_price
      )
      ORDER BY p.sku
    ),
    '[]'::jsonb
  )
  INTO v_snap
  FROM public.products AS p
  WHERE p.sold_order_id = btrim(COALESCE(p_order_id, ''));

  IF v_snap IS NOT NULL AND jsonb_array_length(v_snap) > 0 THEN
    RETURN v_snap;
  END IF;

  SELECT ARRAY(
    SELECT jsonb_array_elements_text(d.payload -> 'line_item_ids')
    FROM public.order_drafts AS d
    WHERE d.id::text = btrim(COALESCE(p_order_id, ''))
  )
  INTO v_ids;

  IF COALESCE(array_length(v_ids, 1), 0) = 0 THEN
    RETURN COALESCE(p_existing, '[]'::jsonb);
  END IF;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', p.id,
        'sku', p.sku,
        'title', COALESCE(
          NULLIF(btrim(p.name ->> 'ru'), ''),
          NULLIF(btrim(p.name ->> 'ko'), ''),
          ''
        ),
        'image_url', p.image_url,
        'weight_grams', p.weight_grams,
        'size', COALESCE(
          NULLIF(btrim(p.size_text), ''),
          NULLIF(btrim(p.size_value::text), ''),
          ''
        ),
        'insert', p."insert",
        'metal', p.metal,
        'price_krw', p.sale_price
      )
      ORDER BY p.sku
    ),
    '[]'::jsonb
  )
  INTO v_snap
  FROM public.products AS p
  WHERE p.id = ANY (v_ids);

  RETURN COALESCE(v_snap, '[]'::jsonb);
END;
$$;

COMMENT ON FUNCTION public.enrich_order_items_snapshot(text, jsonb) IS
  'items_snapshot для staff: существующий JSON или products по sold_order_id / draft line_item_ids.';

GRANT EXECUTE ON FUNCTION public.enrich_order_items_snapshot(text, jsonb)
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Staff: онлайн-заказы с обогащённым items_snapshot
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_online_orders_for_staff()
RETURNS SETOF public.orders
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  r public.orders;
BEGIN
  FOR r IN
    SELECT o.*
    FROM public.orders AS o
    ORDER BY o.is_packed ASC, o.created_at DESC
  LOOP
    r.items_snapshot := public.enrich_order_items_snapshot(r.id, r.items_snapshot);
    RETURN NEXT r;
  END LOOP;
END;
$$;

COMMENT ON FUNCTION public.get_online_orders_for_staff() IS
  'Онлайн-заказы для PIN-продавцев и админа (items_snapshot с fallback).';

GRANT EXECUTE ON FUNCTION public.get_online_orders_for_staff()
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Staff: черновики Toss за 24 часа
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_recent_toss_drafts_for_staff()
RETURNS TABLE (
  id uuid,
  created_at timestamptz,
  status text,
  calculated_amount integer,
  product_id text,
  payload jsonb
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    d.id,
    d.created_at,
    d.status::text,
    d.calculated_amount,
    d.product_id::text,
    COALESCE(d.payload, '{}'::jsonb) AS payload
  FROM public.order_drafts AS d
  WHERE d.created_at >= (now() - interval '24 hours')
    AND d.status IN ('pending', 'failed')
  ORDER BY d.created_at DESC;
$$;

COMMENT ON FUNCTION public.get_recent_toss_drafts_for_staff() IS
  'Черновики order_drafts Toss за 24ч (pending/failed) для staff.';

GRANT EXECUTE ON FUNCTION public.get_recent_toss_drafts_for_staff()
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- upsert_seller_by_admin: phone + messenger_contact (098)
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.upsert_seller_by_admin(
  text, text, boolean, numeric, numeric, numeric, numeric, numeric, numeric, text, boolean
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
    phone = COALESCE(EXCLUDED.phone, public.sellers.phone),
    messenger_contact = COALESCE(EXCLUDED.messenger_contact, public.sellers.messenger_contact);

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

COMMIT;