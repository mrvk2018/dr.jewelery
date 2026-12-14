-- 098: release reserved checkout, lazy Toss reservation sweep, rich orders, staff RPCs, support contact.

BEGIN;

-- ---------------------------------------------------------------------------
-- release_product_checkout: reserved → active (не sold)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.release_product_checkout(p_id text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_id IS NULL OR btrim(p_id) = '' THEN
    RETURN false;
  END IF;

  PERFORM set_config('drj.reservation_status_change', 'on', true);

  UPDATE public.products
  SET
    status = 'active',
    stock_quantity = CASE WHEN stock_quantity <= 0 THEN 1 ELSE stock_quantity END,
    sold_order_id = NULL,
    sold_at = NULL,
    sold_channel = NULL,
    updated_at = now()
  WHERE id = p_id
    AND status = 'reserved';

  RETURN FOUND;
END;
$$;

GRANT EXECUTE ON FUNCTION public.release_product_checkout(text) TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Просроченные Toss-брони (pending draft без payment_key > 15 мин)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.release_expired_toss_reservations()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_draft record;
  v_line_ids text[];
  v_pid text;
  v_all_ids text[];
  v_count integer := 0;
BEGIN
  PERFORM set_config('drj.reservation_status_change', 'on', true);

  FOR v_draft IN
    SELECT d.id, d.product_id, d.payload
    FROM public.order_drafts AS d
    WHERE d.status = 'pending'
      AND d.payment_key IS NULL
      AND d.created_at < now() - interval '15 minutes'
    FOR UPDATE
  LOOP
    UPDATE public.order_drafts
    SET status = 'failed', updated_at = now()
    WHERE id = v_draft.id;

    v_line_ids := ARRAY(
      SELECT jsonb_array_elements_text(
        COALESCE(v_draft.payload, '{}'::jsonb) -> 'line_item_ids'
      )
    );

    IF COALESCE(array_length(v_line_ids, 1), 0) = 0 THEN
      v_all_ids := ARRAY[v_draft.product_id];
    ELSE
      v_all_ids := v_line_ids;
      IF v_draft.product_id IS NOT NULL
         AND btrim(v_draft.product_id) <> ''
         AND NOT (btrim(v_draft.product_id) = ANY (v_line_ids)) THEN
        v_all_ids := array_append(v_all_ids, v_draft.product_id);
      END IF;
    END IF;

    FOREACH v_pid IN ARRAY v_all_ids LOOP
      IF v_pid IS NULL OR btrim(v_pid) = '' THEN
        CONTINUE;
      END IF;

      UPDATE public.products AS p
      SET
        status = 'active',
        stock_quantity = 1,
        sold_order_id = NULL,
        sold_at = NULL,
        sold_channel = NULL,
        updated_at = now()
      WHERE p.id = btrim(v_pid)
        AND p.status = 'reserved';

      IF FOUND THEN
        v_count := v_count + 1;
      END IF;
    END LOOP;
  END LOOP;

  RETURN v_count;
END;
$$;

COMMENT ON FUNCTION public.release_expired_toss_reservations() IS
  'Fail pending order_drafts (>15 min, no payment_key) и вернуть reserved товары в active.';

GRANT EXECUTE ON FUNCTION public.release_expired_toss_reservations() TO service_role;

-- ---------------------------------------------------------------------------
-- reserve_product_for_checkout: sweep перед проверкой статуса
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.reserve_product_for_checkout(p_id text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_status text;
BEGIN
  PERFORM public.release_expired_toss_reservations();

  IF p_id IS NULL OR btrim(p_id) = '' THEN
    RETURN false;
  END IF;

  SELECT p.status
  INTO v_status
  FROM public.products AS p
  WHERE p.id = p_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF v_status IS DISTINCT FROM 'active' THEN
    RETURN false;
  END IF;

  UPDATE public.products
  SET
    status = 'reserved',
    stock_quantity = 0,
    updated_at = now()
  WHERE id = p_id;

  RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION public.reserve_product_for_checkout(text) TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- showroom_category_facet_match: подвески без крестов
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.showroom_category_facet_match(
  p public.products,
  facet text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
PARALLEL SAFE
AS $$
DECLARE
  c text;
  blob text;
  n_ru text;
  n_ko text;
  f text;
BEGIN
  c := lower(btrim(coalesce(p.category, '')));
  blob := public.facet_homoglyph_normalize(public.product_facet_category_blob(p));
  n_ru := btrim(coalesce(p.name->>'ru', ''));
  n_ko := btrim(coalesce(p.name->>'ko', ''));
  f := lower(btrim(coalesce(facet, '')));
  IF f = '' THEN
    RETURN false;
  END IF;

  CASE f
    WHEN 'кольцо' THEN
      IF c ~ '(серьг|браслет|цеп|колье|брош|пирсинг|гайтан|подвес)'
         AND c !~ 'кольц' THEN
        RETURN false;
      END IF;
      RETURN c LIKE '%кольц%'
        OR n_ru ILIKE 'Кольц%'
        OR n_ko ILIKE 'Кольц%'
        OR n_ru ILIKE 'Обручаль%'
        OR n_ko ILIKE 'Обручаль%'
        OR blob LIKE '%обручаль%';

    WHEN 'серьги' THEN
      RETURN blob ~ '(серьг|пусс?ет|гвозд|кафф|конго|продёв|продев)';

    WHEN 'цепь' THEN
      RETURN c LIKE '%цеп%' OR blob LIKE '%цеп%';

    WHEN 'подвески', 'подвеска' THEN
      IF c ~ '(серьг|кольц|браслет|цеп|колье|брош|пирсинг|гайтан|крест)'
         OR n_ru ILIKE 'Крест%'
         OR n_ko ILIKE 'Крест%'
         OR n_ko ILIKE '십자가%'
         OR blob LIKE '%крест%'
         OR blob LIKE '%cross%' THEN
        RETURN false;
      END IF;
      RETURN c LIKE '%подвес%'
        OR c LIKE '%икон%'
        OR n_ru ILIKE 'Подвес%'
        OR n_ko ILIKE 'Подвес%'
        OR n_ru ILIKE 'Кулон%'
        OR n_ko ILIKE 'Кулон%'
        OR n_ru ILIKE 'Икон%'
        OR n_ko ILIKE 'Икон%';

    WHEN 'крест' THEN
      RETURN c LIKE '%крест%' OR blob LIKE '%крест%';

    WHEN 'колье' THEN
      RETURN c LIKE '%колье%' OR blob LIKE '%колье%';

    WHEN 'браслет' THEN
      RETURN c LIKE '%браслет%' OR blob LIKE '%браслет%';

    WHEN 'браслет (женский)' THEN
      RETURN c LIKE '%браслет (женский)%' OR blob LIKE '%браслет (женский)%'
        OR (c LIKE '%браслет%' AND c LIKE '%жен%')
        OR (blob LIKE '%браслет%' AND blob LIKE '%жен%');

    WHEN 'браслет (мужской)' THEN
      RETURN c LIKE '%браслет (мужский)%' OR blob LIKE '%браслет (мужской)%'
        OR (c LIKE '%браслет%' AND c LIKE '%муж%')
        OR (blob LIKE '%браслет%' AND blob LIKE '%муж%');

    WHEN 'пирсинг' THEN
      RETURN c LIKE '%пирсинг%' OR blob LIKE '%пирсинг%';

    WHEN 'гайтан' THEN
      RETURN c LIKE '%гайтан%' OR blob LIKE '%гайтан%';

    WHEN 'брошь' THEN
      RETURN c LIKE '%брош%' OR blob LIKE '%брош%';

    ELSE
      RETURN c LIKE '%' || f || '%' OR blob LIKE '%' || f || '%';
  END CASE;
END;
$$;

COMMENT ON FUNCTION public.showroom_category_facet_match(public.products, text) IS
  'Чип категории; подвески без крестов (098).';

-- ---------------------------------------------------------------------------
-- sellers: контакты для поддержки
-- ---------------------------------------------------------------------------
ALTER TABLE public.sellers
  ADD COLUMN IF NOT EXISTS phone text;

ALTER TABLE public.sellers
  ADD COLUMN IF NOT EXISTS messenger_contact text;

COMMENT ON COLUMN public.sellers.phone IS 'Телефон продавца для клиентской поддержки.';
COMMENT ON COLUMN public.sellers.messenger_contact IS 'Мессенджер (WhatsApp/Telegram/Kakao) одной строкой.';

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

  RETURN jsonb_build_object(
    'is_admin_fallback', true,
    'seller_name', 'Администратор',
    'promo_code', 'ADMIN',
    'phone', '010-2303-8257 / 010-2337-7069',
    'messenger_contact', NULL
  );
END;
$$;

COMMENT ON FUNCTION public.get_customer_support_contact(uuid) IS
  'Контакт привязанного продавца или fallback на админа.';

GRANT EXECUTE ON FUNCTION public.get_customer_support_contact(uuid) TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- orders: расширенные поля онлайн-заказа
-- ---------------------------------------------------------------------------
ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS delivery_method text DEFAULT 'courier';

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS customer_phone text;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS payment_method text;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS products_total_krw integer;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS discount_krw integer DEFAULT 0;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS bonus_used_krw integer DEFAULT 0;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS items_snapshot jsonb NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS is_packed boolean NOT NULL DEFAULT false;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS packed_at timestamptz;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS packed_by text;

COMMENT ON COLUMN public.orders.items_snapshot IS 'Снимок позиций заказа на момент оплаты.';
COMMENT ON COLUMN public.orders.is_packed IS 'Товар упакован (операционный флаг продавца).';

-- ---------------------------------------------------------------------------
-- confirm_toss_order_sale: rich orders (096 + бонусы + items_snapshot)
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

  RETURN jsonb_build_object(
    'ok', true,
    'order_id', v_draft.id::text,
    'product_ids', to_jsonb(v_line_ids)
  );
END;
$$;

COMMENT ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric) IS
  'Edge confirm-toss-payment: rich orders + бонусы (098).';

REVOKE ALL ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric)
  TO service_role;

-- ---------------------------------------------------------------------------
-- Staff: онлайн-заказы и упаковка
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_online_orders_for_staff()
RETURNS SETOF public.orders
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT o.*
  FROM public.orders AS o
  ORDER BY o.is_packed ASC, o.created_at DESC;
$$;

COMMENT ON FUNCTION public.get_online_orders_for_staff() IS
  'Список онлайн-заказов для PIN-продавцов (без super-admin JWT).';

GRANT EXECUTE ON FUNCTION public.get_online_orders_for_staff() TO anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.set_online_order_packed(
  p_order_id text,
  p_is_packed boolean,
  p_packed_by text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_order_id IS NULL OR btrim(p_order_id) = '' THEN
    RETURN false;
  END IF;

  UPDATE public.orders
  SET
    is_packed = COALESCE(p_is_packed, false),
    packed_at = CASE
      WHEN COALESCE(p_is_packed, false) THEN now()
      ELSE NULL
    END,
    packed_by = CASE
      WHEN COALESCE(p_is_packed, false) THEN NULLIF(btrim(COALESCE(p_packed_by, '')), '')
      ELSE NULL
    END
  WHERE id = btrim(p_order_id);

  RETURN FOUND;
END;
$$;

COMMENT ON FUNCTION public.set_online_order_packed(text, boolean, text) IS
  'Отметка «товар упакован» в orders.';

GRANT EXECUTE ON FUNCTION public.set_online_order_packed(text, boolean, text)
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- pg_cron (опционально): sweep каждые 5 минут
-- ---------------------------------------------------------------------------
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'cron') THEN
    PERFORM cron.unschedule(j.jobid)
    FROM cron.job AS j
    WHERE j.jobname = 'release_expired_toss_reservations';

    PERFORM cron.schedule(
      'release_expired_toss_reservations',
      '*/5 * * * *',
      $cron$SELECT public.release_expired_toss_reservations();$cron$
    );
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    NULL;
END;
$$;

COMMIT;