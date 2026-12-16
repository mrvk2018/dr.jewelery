-- 100: лимит списания бонусов, акция «первые 50», promo_banners, confirm_toss_order_sale.
-- Идемпотентно для Supabase Dashboard → SQL Editor.

BEGIN;

-- ---------------------------------------------------------------------------
-- 1. app_settings: бонусы checkout + акция первых 50 подписчиков
-- ---------------------------------------------------------------------------
ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS bonus_checkout_max_percent numeric(5, 2) NOT NULL DEFAULT 8;

ALTER TABLE public.app_settings
  DROP CONSTRAINT IF EXISTS app_settings_bonus_checkout_max_percent_range;

ALTER TABLE public.app_settings
  ADD CONSTRAINT app_settings_bonus_checkout_max_percent_range
  CHECK (bonus_checkout_max_percent >= 0 AND bonus_checkout_max_percent <= 100);

ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS promo_first_subscribers_enabled boolean NOT NULL DEFAULT true;

ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS promo_first_subscribers_limit integer NOT NULL DEFAULT 50;

ALTER TABLE public.app_settings
  DROP CONSTRAINT IF EXISTS app_settings_promo_first_subscribers_limit_nonneg;

ALTER TABLE public.app_settings
  ADD CONSTRAINT app_settings_promo_first_subscribers_limit_nonneg
  CHECK (promo_first_subscribers_limit >= 0);

ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS promo_first_subscribers_amount integer NOT NULL DEFAULT 50000;

ALTER TABLE public.app_settings
  DROP CONSTRAINT IF EXISTS app_settings_promo_first_subscribers_amount_nonneg;

ALTER TABLE public.app_settings
  ADD CONSTRAINT app_settings_promo_first_subscribers_amount_nonneg
  CHECK (promo_first_subscribers_amount >= 0);

INSERT INTO public.app_settings (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

UPDATE public.app_settings
SET
  bonus_checkout_max_percent = 8,
  promo_first_subscribers_enabled = true,
  promo_first_subscribers_limit = 50,
  promo_first_subscribers_amount = 50000,
  updated_at = now()
WHERE id = 1;

CREATE OR REPLACE FUNCTION public.update_bonus_and_promo_settings(
  p_bonus_checkout_max_percent numeric,
  p_promo_enabled boolean,
  p_promo_limit integer,
  p_promo_amount integer
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_bonus_checkout_max_percent IS NULL
     OR p_bonus_checkout_max_percent < 0
     OR p_bonus_checkout_max_percent > 100 THEN
    RAISE EXCEPTION 'invalid bonus_checkout_max_percent';
  END IF;

  IF p_promo_limit IS NULL OR p_promo_limit < 0 THEN
    RAISE EXCEPTION 'invalid promo_first_subscribers_limit';
  END IF;

  IF p_promo_amount IS NULL OR p_promo_amount < 0 THEN
    RAISE EXCEPTION 'invalid promo_first_subscribers_amount';
  END IF;

  INSERT INTO public.app_settings (
    id,
    bonus_checkout_max_percent,
    promo_first_subscribers_enabled,
    promo_first_subscribers_limit,
    promo_first_subscribers_amount,
    updated_at
  )
  VALUES (
    1,
    p_bonus_checkout_max_percent,
    COALESCE(p_promo_enabled, false),
    p_promo_limit,
    p_promo_amount,
    now()
  )
  ON CONFLICT (id) DO UPDATE SET
    bonus_checkout_max_percent = EXCLUDED.bonus_checkout_max_percent,
    promo_first_subscribers_enabled = EXCLUDED.promo_first_subscribers_enabled,
    promo_first_subscribers_limit = EXCLUDED.promo_first_subscribers_limit,
    promo_first_subscribers_amount = EXCLUDED.promo_first_subscribers_amount,
    updated_at = now();

  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_bonus_and_promo_stats()
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT jsonb_build_object(
    'bonus_checkout_max_percent', s.bonus_checkout_max_percent,
    'promo_first_subscribers_enabled', s.promo_first_subscribers_enabled,
    'promo_first_subscribers_limit', s.promo_first_subscribers_limit,
    'promo_first_subscribers_amount', s.promo_first_subscribers_amount,
    'promo_first_subscribers_claimed', (
      SELECT COUNT(*)::integer
      FROM public.bonus_transactions AS t
      WHERE t.tx_type = 'promo_first_50'
    ),
    'promo_first_subscribers_remaining', GREATEST(
      s.promo_first_subscribers_limit - (
        SELECT COUNT(*)::integer
        FROM public.bonus_transactions AS t
        WHERE t.tx_type = 'promo_first_50'
      ),
      0
    )
  )
  FROM public.app_settings AS s
  WHERE s.id = 1;
$$;

REVOKE ALL ON FUNCTION public.update_bonus_and_promo_settings(numeric, boolean, integer, integer)
  FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_bonus_and_promo_settings(numeric, boolean, integer, integer)
  TO anon, authenticated, service_role;

REVOKE ALL ON FUNCTION public.get_bonus_and_promo_stats() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_bonus_and_promo_stats()
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2. bonus_transactions.tx_type + claim_first_50_subscriber_bonus + auth trigger
-- ---------------------------------------------------------------------------
ALTER TABLE public.bonus_transactions
  DROP CONSTRAINT IF EXISTS bonus_transactions_tx_type_check;

ALTER TABLE public.bonus_transactions
  ADD CONSTRAINT bonus_transactions_tx_type_check
  CHECK (
    tx_type IN (
      'welcome',
      'referral_signup',
      'referral_reward',
      'cashback',
      'checkout_spend',
      'manual',
      'promo_first_50'
    )
  );

CREATE OR REPLACE FUNCTION public.claim_first_50_subscriber_bonus(
  p_user_id uuid,
  p_source text DEFAULT 'signup'
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_enabled boolean := false;
  v_limit integer := 0;
  v_amount integer := 0;
  v_claimed integer := 0;
  v_idem text;
  v_source text;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN false;
  END IF;

  v_source := COALESCE(NULLIF(btrim(p_source), ''), 'signup');
  v_idem := 'promo_first_50:' || p_user_id::text;

  IF EXISTS (
    SELECT 1
    FROM public.bonus_transactions AS t
    WHERE t.idempotency_key = v_idem
  ) THEN
    RETURN false;
  END IF;

  SELECT
    promo_first_subscribers_enabled,
    promo_first_subscribers_limit,
    promo_first_subscribers_amount
  INTO v_enabled, v_limit, v_amount
  FROM public.app_settings
  WHERE id = 1
  FOR UPDATE;

  IF NOT COALESCE(v_enabled, false)
     OR COALESCE(v_amount, 0) <= 0
     OR COALESCE(v_limit, 0) <= 0 THEN
    RETURN false;
  END IF;

  SELECT COUNT(*)::integer
  INTO v_claimed
  FROM public.bonus_transactions AS t
  WHERE t.tx_type = 'promo_first_50';

  IF v_claimed >= v_limit THEN
    RETURN false;
  END IF;

  INSERT INTO public.profiles (id, bonus_balance, referral_code)
  VALUES (
    p_user_id,
    0,
    'DJ-' || upper(left(replace(p_user_id::text, '-', ''), 8))
  )
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.bonus_transactions (
    user_id,
    order_id,
    tx_type,
    amount_krw,
    idempotency_key,
    description
  )
  VALUES (
    p_user_id,
    NULL,
    'promo_first_50',
    v_amount,
    v_idem,
    'Акция: бонус первым 50 участникам (' || v_source || ')'
  )
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  UPDATE public.profiles
  SET bonus_balance = bonus_balance + v_amount
  WHERE id = p_user_id;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.claim_first_50_subscriber_bonus(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.claim_first_50_subscriber_bonus(uuid, text)
  TO service_role;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_enabled boolean := false;
  v_amount  integer := 0;
  v_bonus   integer := 0;
  v_code    text;
BEGIN
  SELECT welcome_bonus_enabled, welcome_bonus_amount
  INTO v_enabled, v_amount
  FROM public.app_settings
  WHERE id = 1;

  IF COALESCE(v_enabled, false) AND COALESCE(v_amount, 0) > 0 THEN
    v_bonus := v_amount;
  END IF;

  v_code := 'DJ-' || upper(left(replace(NEW.id::text, '-', ''), 8));

  INSERT INTO public.profiles (id, bonus_balance, referral_code)
  VALUES (NEW.id, v_bonus, v_code)
  ON CONFLICT (id) DO UPDATE
  SET referral_code = COALESCE(public.profiles.referral_code, EXCLUDED.referral_code);

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.trg_auth_user_promo_eligible()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF COALESCE(NEW.is_anonymous, false) = false
     AND COALESCE(NEW.raw_app_meta_data->>'provider', '') <> 'anonymous' THEN
    PERFORM public.claim_first_50_subscriber_bonus(NEW.id, 'registration');
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_promo_eligible ON auth.users;
CREATE TRIGGER on_auth_user_promo_eligible
  AFTER INSERT OR UPDATE OF is_anonymous, email, phone, raw_app_meta_data ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.trg_auth_user_promo_eligible();

-- ---------------------------------------------------------------------------
-- confirm_toss_order_sale (098) + лимит бонусов + claim_first_50 после оплаты
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.confirm_toss_order_sale(
  p_order_draft_id uuid,
  p_payment_key text,
  p_toss_order_id text,
  p_amount numeric
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_draft public.order_drafts%ROWTYPE;
  v_expected integer;
  v_paid integer;
  v_payload jsonb;
  v_line_ids text[];
  v_pid text;
  v_product_name text;
  v_customer_name text;
  v_bonus_used integer := 0;
  v_products_paid integer := 0;
  v_rate numeric := 0;
  v_cashback integer := 0;
  v_referrer uuid;
  v_reward_paid boolean := false;
  v_profile_found boolean := false;
  v_items_snapshot jsonb := '[]'::jsonb;
  v_delivery_method text;
  v_customer_phone text;
  v_payment_method text;
  v_products_total integer;
  v_discount_krw integer;
  v_bonus_used_krw integer;
  v_has_shipping boolean;
  v_max_percent numeric := 8;
  v_bonus_allowed integer := 0;
BEGIN
  IF p_order_draft_id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'missing_draft_id');
  END IF;

  v_paid := trunc(p_amount)::integer;
  IF v_paid IS NULL OR v_paid <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'invalid_amount');
  END IF;

  SELECT *
  INTO v_draft
  FROM public.order_drafts AS d
  WHERE d.id = p_order_draft_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'error', 'draft_not_found');
  END IF;

  v_expected := v_draft.calculated_amount;
  IF v_paid <> v_expected THEN
    UPDATE public.order_drafts
    SET status = 'failed', updated_at = now()
    WHERE id = p_order_draft_id;

    RETURN jsonb_build_object('ok', false, 'error', 'amount_mismatch');
  END IF;

  IF v_draft.status IN ('confirmed', 'fulfilled') THEN
    NULL;
  ELSIF v_draft.status = 'failed' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'draft_failed');
  ELSE
    UPDATE public.order_drafts
    SET
      status = 'confirmed',
      payment_key = NULLIF(btrim(COALESCE(p_payment_key, '')), ''),
      updated_at = now()
    WHERE id = p_order_draft_id;
  END IF;

  v_payload := COALESCE(v_draft.payload, '{}'::jsonb);

  v_product_name := NULLIF(btrim(v_payload ->> 'product_name'), '');
  v_customer_name := NULLIF(btrim(v_payload ->> 'customer_name'), '');

  v_line_ids := ARRAY(
    SELECT jsonb_array_elements_text(v_payload -> 'line_item_ids')
  );

  IF COALESCE(array_length(v_line_ids, 1), 0) = 0 THEN
    v_line_ids := ARRAY[v_draft.product_id];
  END IF;

  IF jsonb_typeof(v_payload -> 'items_snapshot') = 'array'
     AND jsonb_array_length(COALESCE(v_payload -> 'items_snapshot', '[]'::jsonb)) > 0 THEN
    v_items_snapshot := v_payload -> 'items_snapshot';
  ELSE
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
        ORDER BY p.id
      ),
      '[]'::jsonb
    )
    INTO v_items_snapshot
    FROM public.products AS p
    WHERE p.id = ANY (v_line_ids);
  END IF;

  v_has_shipping := COALESCE(
    NULLIF(btrim(v_payload ->> 'shipping_road_address'), ''),
    NULLIF(btrim(v_payload ->> 'shipping_detail_address'), ''),
    NULLIF(btrim(v_payload ->> 'shipping_postal_code'), '')
  ) IS NOT NULL;

  v_delivery_method := NULLIF(btrim(v_payload ->> 'delivery_method'), '');
  IF v_delivery_method IS NULL THEN
    IF v_has_shipping THEN
      v_delivery_method := 'courier';
    ELSE
      v_delivery_method := 'pickup';
    END IF;
  END IF;

  v_customer_phone := COALESCE(
    NULLIF(btrim(v_payload ->> 'customer_phone'), ''),
    NULLIF(btrim(v_payload ->> 'recipient_phone'), '')
  );

  v_payment_method := NULLIF(btrim(v_payload ->> 'payment_method'), '');

  v_products_total := GREATEST(
    COALESCE(NULLIF(v_payload ->> 'products_total_krw', '')::integer, v_paid),
    0
  );

  v_discount_krw := GREATEST(
    COALESCE(NULLIF(v_payload ->> 'discount_krw', '')::integer, 0),
    0
  );

  v_bonus_used_krw := GREATEST(
    COALESCE(NULLIF(v_payload ->> 'bonus_used_krw', '')::integer, 0),
    0
  );

  SELECT COALESCE(s.bonus_checkout_max_percent, 8)
  INTO v_max_percent
  FROM public.app_settings AS s
  WHERE s.id = 1;

  v_bonus_allowed :=
    ROUND(v_products_total * (v_max_percent / 100.0))::integer + 1;

  IF v_bonus_used_krw > v_bonus_allowed THEN
    UPDATE public.order_drafts
    SET status = 'failed', updated_at = now()
    WHERE id = p_order_draft_id;

    RETURN jsonb_build_object('ok', false, 'error', 'bonus_exceeds_max_percent');
  END IF;

  INSERT INTO public.orders (
    id,
    user_id,
    product_name,
    amount,
    status,
    customer_name,
    shipping_postal_code,
    shipping_road_address,
    shipping_detail_address,
    recipient_name,
    recipient_phone,
    seller_code,
    seller_name,
    delivery_method,
    customer_phone,
    payment_method,
    products_total_krw,
    discount_krw,
    bonus_used_krw,
    items_snapshot
  )
  VALUES (
    v_draft.id::text,
    v_draft.user_id,
    COALESCE(v_product_name, 'Заказ'),
    v_draft.calculated_amount,
    'paid',
    COALESCE(v_customer_name, 'Покупатель'),
    COALESCE(v_payload ->> 'shipping_postal_code', ''),
    COALESCE(v_payload ->> 'shipping_road_address', ''),
    COALESCE(v_payload ->> 'shipping_detail_address', ''),
    COALESCE(v_payload ->> 'recipient_name', ''),
    COALESCE(v_payload ->> 'recipient_phone', ''),
    NULLIF(btrim(v_payload ->> 'seller_code'), ''),
    NULLIF(btrim(v_payload ->> 'seller_name'), ''),
    v_delivery_method,
    v_customer_phone,
    v_payment_method,
    v_products_total,
    v_discount_krw,
    v_bonus_used_krw,
    COALESCE(v_items_snapshot, '[]'::jsonb)
  )
  ON CONFLICT (id) DO UPDATE SET
    status = EXCLUDED.status,
    amount = EXCLUDED.amount,
    product_name = COALESCE(EXCLUDED.product_name, public.orders.product_name),
    delivery_method = COALESCE(EXCLUDED.delivery_method, public.orders.delivery_method),
    customer_phone = COALESCE(EXCLUDED.customer_phone, public.orders.customer_phone),
    payment_method = COALESCE(EXCLUDED.payment_method, public.orders.payment_method),
    products_total_krw = COALESCE(EXCLUDED.products_total_krw, public.orders.products_total_krw),
    discount_krw = COALESCE(EXCLUDED.discount_krw, public.orders.discount_krw),
    bonus_used_krw = COALESCE(EXCLUDED.bonus_used_krw, public.orders.bonus_used_krw),
    items_snapshot = CASE
      WHEN EXCLUDED.items_snapshot IS NULL
        OR EXCLUDED.items_snapshot = '[]'::jsonb THEN public.orders.items_snapshot
      ELSE EXCLUDED.items_snapshot
    END;

  FOREACH v_pid IN ARRAY v_line_ids LOOP
    IF v_pid IS NULL OR btrim(v_pid) = '' THEN
      CONTINUE;
    END IF;

    UPDATE public.products AS p
    SET
      status = 'sold',
      stock_quantity = 0,
      sold_at = COALESCE(p.sold_at, timezone('utc', now())),
      sold_channel = 'pwa',
      sold_order_id = v_draft.id::text,
      updated_at = now()
    WHERE p.id = btrim(v_pid)
      AND p.status IN ('active', 'reserved', 'sold');
  END LOOP;

  UPDATE public.order_drafts
  SET status = 'fulfilled', updated_at = now()
  WHERE id = p_order_draft_id;

  SELECT
    p.referred_by_user_id,
    COALESCE(p.referral_reward_paid, false)
  INTO v_referrer, v_reward_paid
  FROM public.profiles AS p
  WHERE p.id = v_draft.user_id
  FOR UPDATE;

  v_profile_found := FOUND;

  IF v_profile_found THEN
    v_bonus_used := v_bonus_used_krw;

    IF v_bonus_used > 0 AND NOT EXISTS (
      SELECT 1
      FROM public.bonus_transactions AS t
      WHERE t.idempotency_key = 'spend:' || v_draft.id::text
    ) THEN
      UPDATE public.profiles
      SET bonus_balance = GREATEST(bonus_balance - v_bonus_used, 0)
      WHERE id = v_draft.user_id;

      INSERT INTO public.bonus_transactions (
        user_id,
        order_id,
        tx_type,
        amount_krw,
        idempotency_key,
        description
      )
      VALUES (
        v_draft.user_id,
        v_draft.id,
        'checkout_spend',
        -v_bonus_used,
        'spend:' || v_draft.id::text,
        'Списание бонусов при оплате'
      )
      ON CONFLICT (idempotency_key) DO NOTHING;
    END IF;

    v_products_paid := v_products_total;
    IF v_products_paid >= 5000000 THEN
      v_rate := 0.07;
    ELSIF v_products_paid >= 1000000 THEN
      v_rate := 0.05;
    ELSIF v_products_paid >= 500000 THEN
      v_rate := 0.03;
    ELSIF v_products_paid >= 100000 THEN
      v_rate := 0.015;
    ELSE
      v_rate := 0;
    END IF;
    v_cashback := round(v_products_paid * v_rate)::integer;

    IF v_cashback > 0 AND NOT EXISTS (
      SELECT 1
      FROM public.bonus_transactions AS t
      WHERE t.idempotency_key = 'cashback:' || v_draft.id::text
    ) THEN
      UPDATE public.profiles
      SET bonus_balance = bonus_balance + v_cashback
      WHERE id = v_draft.user_id;

      INSERT INTO public.bonus_transactions (
        user_id,
        order_id,
        tx_type,
        amount_krw,
        idempotency_key,
        description
      )
      VALUES (
        v_draft.user_id,
        v_draft.id,
        'cashback',
        v_cashback,
        'cashback:' || v_draft.id::text,
        'Кешбэк за заказ'
      )
      ON CONFLICT (idempotency_key) DO NOTHING;
    END IF;

    IF v_referrer IS NOT NULL AND v_reward_paid = false THEN
      UPDATE public.profiles
      SET referral_reward_paid = true
      WHERE id = v_draft.user_id;

      IF NOT EXISTS (
        SELECT 1
        FROM public.bonus_transactions AS t
        WHERE t.idempotency_key = 'ref_reward:' || v_draft.user_id::text
      ) THEN
        UPDATE public.profiles
        SET bonus_balance = bonus_balance + 10000
        WHERE id = v_referrer;
      END IF;

      INSERT INTO public.bonus_transactions (
        user_id,
        order_id,
        tx_type,
        amount_krw,
        idempotency_key,
        description
      )
      VALUES (
        v_referrer,
        v_draft.id,
        'referral_reward',
        10000,
        'ref_reward:' || v_draft.user_id::text,
        'Награда за первую покупку приглашённого'
      )
      ON CONFLICT (idempotency_key) DO NOTHING;
    END IF;
  END IF;

  IF v_draft.user_id IS NOT NULL THEN
    PERFORM public.claim_first_50_subscriber_bonus(v_draft.user_id, 'order');
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'order_id', v_draft.id::text,
    'product_ids', to_jsonb(v_line_ids)
  );
END;
$$;

COMMENT ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric) IS
  'Edge confirm-toss-payment: rich orders + бонусы (098), лимит % бонусов и promo_first_50 (100).';

REVOKE ALL ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric)
  TO service_role;

-- ---------------------------------------------------------------------------
-- 3. promo_banners
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.promo_banners (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sort_order    integer NOT NULL DEFAULT 0,
  is_active     boolean NOT NULL DEFAULT true,
  banner_kind   text NOT NULL DEFAULT 'custom',
  badge_ru      text NOT NULL DEFAULT '',
  badge_ko      text NOT NULL DEFAULT '',
  badge_en      text NOT NULL DEFAULT '',
  badge_kk      text NOT NULL DEFAULT '',
  badge_uz      text NOT NULL DEFAULT '',
  title_ru      text NOT NULL,
  title_ko      text NOT NULL DEFAULT '',
  title_en      text NOT NULL DEFAULT '',
  title_kk      text NOT NULL DEFAULT '',
  title_uz      text NOT NULL DEFAULT '',
  subtitle_ru   text NOT NULL DEFAULT '',
  subtitle_ko   text NOT NULL DEFAULT '',
  subtitle_en   text NOT NULL DEFAULT '',
  subtitle_kk   text NOT NULL DEFAULT '',
  subtitle_uz   text NOT NULL DEFAULT '',
  fine_print_ru text NOT NULL DEFAULT '',
  fine_print_ko text NOT NULL DEFAULT '',
  fine_print_en text NOT NULL DEFAULT '',
  fine_print_kk text NOT NULL DEFAULT '',
  fine_print_uz text NOT NULL DEFAULT '',
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT promo_banners_banner_kind_check
    CHECK (banner_kind IN ('countdown', 'first_50_promo', 'custom'))
);

ALTER TABLE public.promo_banners ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS promo_banners_public_select_active ON public.promo_banners;
CREATE POLICY promo_banners_public_select_active
  ON public.promo_banners
  FOR SELECT
  TO anon, authenticated
  USING (is_active = true);

CREATE OR REPLACE FUNCTION public.list_all_promo_banners_for_admin()
RETURNS SETOF public.promo_banners
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT *
  FROM public.promo_banners
  ORDER BY sort_order ASC, created_at ASC;
$$;

CREATE OR REPLACE FUNCTION public.upsert_promo_banner(
  p_id uuid,
  p_sort_order integer,
  p_is_active boolean,
  p_banner_kind text,
  p_badge_ru text,
  p_badge_ko text,
  p_badge_en text,
  p_badge_kk text,
  p_badge_uz text,
  p_title_ru text,
  p_title_ko text,
  p_title_en text,
  p_title_kk text,
  p_title_uz text,
  p_subtitle_ru text,
  p_subtitle_ko text,
  p_subtitle_en text,
  p_subtitle_kk text,
  p_subtitle_uz text,
  p_fine_print_ru text,
  p_fine_print_ko text,
  p_fine_print_en text,
  p_fine_print_kk text,
  p_fine_print_uz text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id uuid;
  v_kind text;
BEGIN
  v_kind := COALESCE(NULLIF(btrim(p_banner_kind), ''), 'custom');
  IF v_kind NOT IN ('countdown', 'first_50_promo', 'custom') THEN
    RAISE EXCEPTION 'invalid banner_kind';
  END IF;

  IF NULLIF(btrim(p_title_ru), '') IS NULL THEN
    RAISE EXCEPTION 'title_ru is required';
  END IF;

  IF p_id IS NULL THEN
    INSERT INTO public.promo_banners (
      sort_order,
      is_active,
      banner_kind,
      badge_ru,
      badge_ko,
      badge_en,
      badge_kk,
      badge_uz,
      title_ru,
      title_ko,
      title_en,
      title_kk,
      title_uz,
      subtitle_ru,
      subtitle_ko,
      subtitle_en,
      subtitle_kk,
      subtitle_uz,
      fine_print_ru,
      fine_print_ko,
      fine_print_en,
      fine_print_kk,
      fine_print_uz,
      updated_at
    )
    VALUES (
      COALESCE(p_sort_order, 0),
      COALESCE(p_is_active, true),
      v_kind,
      COALESCE(p_badge_ru, ''),
      COALESCE(p_badge_ko, ''),
      COALESCE(p_badge_en, ''),
      COALESCE(p_badge_kk, ''),
      COALESCE(p_badge_uz, ''),
      btrim(p_title_ru),
      COALESCE(p_title_ko, ''),
      COALESCE(p_title_en, ''),
      COALESCE(p_title_kk, ''),
      COALESCE(p_title_uz, ''),
      COALESCE(p_subtitle_ru, ''),
      COALESCE(p_subtitle_ko, ''),
      COALESCE(p_subtitle_en, ''),
      COALESCE(p_subtitle_kk, ''),
      COALESCE(p_subtitle_uz, ''),
      COALESCE(p_fine_print_ru, ''),
      COALESCE(p_fine_print_ko, ''),
      COALESCE(p_fine_print_en, ''),
      COALESCE(p_fine_print_kk, ''),
      COALESCE(p_fine_print_uz, ''),
      now()
    )
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.promo_banners AS b
    SET
      sort_order = COALESCE(p_sort_order, b.sort_order),
      is_active = COALESCE(p_is_active, b.is_active),
      banner_kind = v_kind,
      badge_ru = COALESCE(p_badge_ru, b.badge_ru),
      badge_ko = COALESCE(p_badge_ko, b.badge_ko),
      badge_en = COALESCE(p_badge_en, b.badge_en),
      badge_kk = COALESCE(p_badge_kk, b.badge_kk),
      badge_uz = COALESCE(p_badge_uz, b.badge_uz),
      title_ru = COALESCE(NULLIF(btrim(p_title_ru), ''), b.title_ru),
      title_ko = COALESCE(p_title_ko, b.title_ko),
      title_en = COALESCE(p_title_en, b.title_en),
      title_kk = COALESCE(p_title_kk, b.title_kk),
      title_uz = COALESCE(p_title_uz, b.title_uz),
      subtitle_ru = COALESCE(p_subtitle_ru, b.subtitle_ru),
      subtitle_ko = COALESCE(p_subtitle_ko, b.subtitle_ko),
      subtitle_en = COALESCE(p_subtitle_en, b.subtitle_en),
      subtitle_kk = COALESCE(p_subtitle_kk, b.subtitle_kk),
      subtitle_uz = COALESCE(p_subtitle_uz, b.subtitle_uz),
      fine_print_ru = COALESCE(p_fine_print_ru, b.fine_print_ru),
      fine_print_ko = COALESCE(p_fine_print_ko, b.fine_print_ko),
      fine_print_en = COALESCE(p_fine_print_en, b.fine_print_en),
      fine_print_kk = COALESCE(p_fine_print_kk, b.fine_print_kk),
      fine_print_uz = COALESCE(p_fine_print_uz, b.fine_print_uz),
      updated_at = now()
    WHERE b.id = p_id
    RETURNING b.id INTO v_id;

    IF v_id IS NULL THEN
      RAISE EXCEPTION 'promo_banner not found';
    END IF;
  END IF;

  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_promo_banner(p_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_id IS NULL THEN
    RETURN false;
  END IF;

  DELETE FROM public.promo_banners WHERE id = p_id;
  RETURN FOUND;
END;
$$;

REVOKE ALL ON FUNCTION public.list_all_promo_banners_for_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.list_all_promo_banners_for_admin()
  TO anon, authenticated, service_role;

REVOKE ALL ON FUNCTION public.upsert_promo_banner(
  uuid, integer, boolean, text,
  text, text, text, text, text,
  text, text, text, text, text,
  text, text, text, text, text,
  text, text, text, text, text
) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.upsert_promo_banner(
  uuid, integer, boolean, text,
  text, text, text, text, text,
  text, text, text, text, text,
  text, text, text, text, text,
  text, text, text, text, text
) TO anon, authenticated, service_role;

REVOKE ALL ON FUNCTION public.delete_promo_banner(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.delete_promo_banner(uuid)
  TO anon, authenticated, service_role;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.promo_banners LIMIT 1) THEN
    INSERT INTO public.promo_banners (
      sort_order,
      is_active,
      banner_kind,
      badge_ru,
      badge_ko,
      badge_en,
      badge_kk,
      badge_uz,
      title_ru,
      title_ko,
      title_en,
      title_kk,
      title_uz,
      subtitle_ru,
      subtitle_ko,
      subtitle_en,
      subtitle_kk,
      subtitle_uz,
      fine_print_ru,
      fine_print_ko,
      fine_print_en,
      fine_print_kk,
      fine_print_uz
    )
    VALUES (
      1,
      true,
      'countdown',
      'LIMITED OFFER',
      '한정 수량',
      'LIMITED OFFER',
      'ШЕКТЕУЛІ ҰСЫНЫС',
      'CHEKLANGAN TAKLIF',
      E'ГРАНДИОЗНАЯ\nРАСПРОДАЖА',
      E'역대급\n메가 세일',
      E'GRAND\nSALE',
      E'ҮЛКЕН\nЖЕҢІЛДІКТЕР',
      E'ULKAN\nCHEGIRMALAR',
      'Эксклюзивные украшения по особым ценам',
      '특별한 가격의 단독 주얼리 컬렉션',
      'Exclusive jewelry at special prices',
      'Ерекше бағамен эксклюзивті әшекейлер',
      'Maxsus narxlardagi eksklyuziv taqinchoqlar',
      '',
      '',
      '',
      '',
      ''
    ),
    (
      2,
      true,
      'first_50_promo',
      'АКЦИЯ • 50 МЕСТ',
      '한정 이벤트 • 50명',
      'LIMITED • 50 SPOTS',
      'АКЦИЯ • 50 ОРЫН',
      E'AKSIYA • 50 O''RIN',
      E'50 000 ₩ БОНУСОВ\nПЕРВЫМ 50 ПОДПИСЧИКАМ',
      E'50,000₩ 보너스\n첫 50명에게',
      E'50,000 ₩ BONUS\nFOR THE FIRST 50 MEMBERS',
      E'50 000 ₩ БОНУС\nАЛҒАШҚЫ 50 ЖАЗЫЛУШЫҒА',
      E'50 000 ₩ BONUS\nBIRINCHI 50 OBUNACHIGA',
      'Дарим 50 000 бонусов на покупки в Dr. Jewelry',
      'Dr. Jewelry에서 쇼핑에 쓸 50,000 보너스를 드립니다',
      'Get 50,000 bonus points for shopping at Dr. Jewelry',
      'Dr. Jewelry-де сатып алуға 50 000 бонус сыйлаймыз',
      'Dr. Jewelry-da xaridlar uchun 50 000 bonus beramiz',
      'Акция ограничена (только для первых 50 участников). Условие: зарегистрироваться в приложении или совершить покупку.',
      '이벤트는 선착순 50명으로 제한됩니다. 조건: 앱에 가입하거나 구매를 완료하세요.',
      'Promotion is limited to the first 50 participants. Requirement: register in the app or complete a purchase.',
      'Акция шектеулі (тек алғашқы 50 қатысушыға). Шарт: қосымшаға тіркелу немесе сатып алу жасау.',
      'Aksiya cheklangan (faqat birinchi 50 ishtirokchi uchun). Shart: ilovada ro''yxatdan o''tish yoki xarid qilish.'
    );
  END IF;
END $$;

COMMIT;