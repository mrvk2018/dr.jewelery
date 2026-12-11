-- 096: реферальный код покупателя, журнал бонусов, кешбэк и награда пригласителю.
-- Идемпотентно для SQL Editor. Логика confirm_toss_order_sale из 092 сохранена.

BEGIN;

-- ---------------------------------------------------------------------------
-- profiles: код приглашения и связь с пригласившим
-- ---------------------------------------------------------------------------
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS referral_code text;

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS referred_by_user_id uuid;

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS referral_reward_paid boolean NOT NULL DEFAULT false;

UPDATE public.profiles
SET referral_code = 'DJ-' || upper(left(replace(id::text, '-', ''), 8))
WHERE referral_code IS NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'profiles_referral_code_key'
      AND conrelid = 'public.profiles'::regclass
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT profiles_referral_code_key UNIQUE (referral_code);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'profiles_referred_by_user_id_fkey'
      AND conrelid = 'public.profiles'::regclass
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT profiles_referred_by_user_id_fkey
      FOREIGN KEY (referred_by_user_id)
      REFERENCES auth.users (id)
      ON DELETE SET NULL;
  END IF;
END $$;

-- ---------------------------------------------------------------------------
-- handle_new_user: welcome-бонус из 007 + referral_code
-- ---------------------------------------------------------------------------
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

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Журнал бонусов
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.bonus_transactions (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          uuid NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  order_id         uuid NULL,
  tx_type          text NOT NULL CHECK (
    tx_type IN (
      'welcome',
      'referral_signup',
      'referral_reward',
      'cashback',
      'checkout_spend',
      'manual'
    )
  ),
  amount_krw       integer NOT NULL,
  idempotency_key  text UNIQUE NOT NULL,
  description      text,
  created_at       timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS bonus_transactions_user_id_idx
  ON public.bonus_transactions (user_id, created_at DESC);

ALTER TABLE public.bonus_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS bonus_transactions_select_own ON public.bonus_transactions;
CREATE POLICY bonus_transactions_select_own
  ON public.bonus_transactions
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

GRANT SELECT ON public.bonus_transactions TO authenticated;

-- ---------------------------------------------------------------------------
-- apply_user_referral_code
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

REVOKE ALL ON FUNCTION public.apply_user_referral_code(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.apply_user_referral_code(text) TO authenticated;

-- ---------------------------------------------------------------------------
-- confirm_toss_order_sale: тело 092 + идемпотентные бонусы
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

  -- Идемпотентность: повторный confirm после успеха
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
    seller_name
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
    NULLIF(btrim(v_payload ->> 'seller_name'), '')
  )
  ON CONFLICT (id) DO UPDATE SET
    status = EXCLUDED.status,
    amount = EXCLUDED.amount,
    product_name = COALESCE(EXCLUDED.product_name, public.orders.product_name);

  -- line_item_ids из payload (список product id)
  v_line_ids := ARRAY(
    SELECT jsonb_array_elements_text(v_payload -> 'line_item_ids')
  );

  IF COALESCE(array_length(v_line_ids, 1), 0) = 0 THEN
    v_line_ids := ARRAY[v_draft.product_id];
  END IF;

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
    v_bonus_used := GREATEST(
      COALESCE(NULLIF(v_payload ->> 'bonus_used_krw', '')::integer, 0),
      0
    );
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

    v_products_paid := GREATEST(
      COALESCE(
        NULLIF(v_payload ->> 'products_total_krw', '')::integer,
        v_paid
      ),
      0
    );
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
  'Edge confirm-toss-payment: draft → orders + products sold, затем бонусы по payload.';

REVOKE ALL ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric)
  TO service_role;

COMMIT;
