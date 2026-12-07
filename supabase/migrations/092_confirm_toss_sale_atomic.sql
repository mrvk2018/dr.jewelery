-- 092: Атомарное подтверждение оплаты Toss → orders + products.sold → sales_history (trg_log_pwa_sale).
-- + RPC confirm_product_paid для клиента (идемпотентно).

BEGIN;

-- ---------------------------------------------------------------------------
-- order_drafts (если ещё не развёрнута в проде)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.order_drafts (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id           uuid NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  product_id        text NOT NULL,
  calculated_amount integer NOT NULL CHECK (calculated_amount > 0),
  status            text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'confirmed', 'fulfilled', 'failed')),
  payload           jsonb NOT NULL DEFAULT '{}'::jsonb,
  payment_key       text,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS order_drafts_user_id_idx ON public.order_drafts (user_id);
CREATE INDEX IF NOT EXISTS order_drafts_status_idx ON public.order_drafts (status);

ALTER TABLE public.order_drafts
  ADD COLUMN IF NOT EXISTS payment_key text;

ALTER TABLE public.order_drafts
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

-- ---------------------------------------------------------------------------
-- Поля продажи на products (аналитика; триггеру достаточно status + stock_quantity)
-- ---------------------------------------------------------------------------
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS sold_at timestamptz;

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS sold_channel text;

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS sold_order_id text;

COMMENT ON COLUMN public.products.sold_at IS 'UTC момент продажи через PWA/POS.';
COMMENT ON COLUMN public.products.sold_channel IS 'pwa | pos | admin …';
COMMENT ON COLUMN public.products.sold_order_id IS 'orders.id / order_drafts.id при оплате Toss.';

-- ---------------------------------------------------------------------------
-- confirm_product_paid — клиентский идемпотентный вызов после Edge (или fallback)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.confirm_product_paid(p_id text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_status text;
BEGIN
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

  IF v_status = 'sold' THEN
    RETURN true;
  END IF;

  IF v_status NOT IN ('active', 'reserved') THEN
    RETURN false;
  END IF;

  UPDATE public.products
  SET
    status = 'sold',
    stock_quantity = 0,
    sold_at = COALESCE(sold_at, timezone('utc', now())),
    sold_channel = COALESCE(NULLIF(btrim(sold_channel), ''), 'pwa'),
    updated_at = now()
  WHERE id = p_id;

  RETURN true;
END;
$$;

COMMENT ON FUNCTION public.confirm_product_paid(text) IS
  'PWA: reserved/active → sold + stock 0; триггер trg_log_pwa_sale → sales_history.';

GRANT EXECUTE ON FUNCTION public.confirm_product_paid(text) TO anon, authenticated;

-- ---------------------------------------------------------------------------
-- confirm_toss_order_sale — только service_role (Edge Function)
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

  RETURN jsonb_build_object(
    'ok', true,
    'order_id', v_draft.id::text,
    'product_ids', to_jsonb(v_line_ids)
  );
END;
$$;

COMMENT ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric) IS
  'Edge confirm-toss-payment: draft → orders + products sold → sales_history trigger.';

REVOKE ALL ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.confirm_toss_order_sale(uuid, text, text, numeric)
  TO service_role;

COMMIT;