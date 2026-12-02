-- 087: Безопасный lookup QR при products.qr_code_payload типа uuid.
-- Сравнение с текстом скана (id/sku/артикул) через ::text, без неявного cast text→uuid.

BEGIN;

CREATE OR REPLACE FUNCTION public._inventory_resolve_product(p_payload text)
RETURNS public.products
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_raw text := btrim(COALESCE(p_payload, ''));
  v_row public.products%ROWTYPE;
BEGIN
  IF v_raw = '' THEN
    RETURN NULL;
  END IF;

  SELECT * INTO v_row FROM public.products WHERE id = v_raw LIMIT 1;
  IF FOUND THEN
    RETURN v_row;
  END IF;

  SELECT * INTO v_row
  FROM public.products
  WHERE qr_code_payload IS NOT NULL
    AND lower(btrim(qr_code_payload::text)) = lower(v_raw)
  LIMIT 1;
  IF FOUND THEN
    RETURN v_row;
  END IF;

  SELECT * INTO v_row
  FROM public.products
  WHERE lower(btrim(sku)) = lower(btrim(v_raw))
  ORDER BY updated_at DESC NULLS LAST, id DESC
  LIMIT 1;
  IF FOUND THEN
    RETURN v_row;
  END IF;

  RETURN NULL;
END;
$$;

COMMENT ON FUNCTION public._inventory_resolve_product(text) IS
  'POS/ревизия: id → qr_code_payload::text → sku; qr_code_payload uuid безопасно через ::text.';

CREATE OR REPLACE FUNCTION public.initiate_product_transfer(
  target_qr text,
  s_code text,
  to_loc text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_qr text := NULLIF(btrim(coalesce(target_qr, '')), '');
  v_sender text := upper(btrim(coalesce(s_code, '')));
  v_to text := public._norm_store_icn_ans(to_loc);
  v_product public.products%ROWTYPE;
BEGIN
  IF v_qr IS NULL OR v_sender = '' OR v_to IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Некорректные параметры трансфера');
  END IF;

  v_product := public._inventory_resolve_product(v_qr);

  IF v_product.id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Товар не найден по QR');
  END IF;

  RETURN public.create_product_transfer_by_id(v_product.id, v_to, v_sender, NULL);
END;
$$;

CREATE OR REPLACE FUNCTION public.complete_product_transfer(
  target_qr text,
  r_code text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_qr text := NULLIF(btrim(coalesce(target_qr, '')), '');
  v_receiver text := upper(btrim(coalesce(r_code, '')));
  v_transfer_id uuid;
BEGIN
  IF v_qr IS NULL OR v_receiver = '' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Некорректные параметры приёмки');
  END IF;

  SELECT t.id INTO v_transfer_id
  FROM public.product_transfers AS t
  WHERE public._transfer_status_is_open(t.status)
    AND (
      t.qr_code_payload = v_qr
      OR t.sku = v_qr
      OR t.product_id = v_qr
      OR t.product_id IN (
        SELECT p.id
        FROM public.products AS p
        WHERE p.qr_code_payload IS NOT NULL
          AND lower(btrim(p.qr_code_payload::text)) = lower(v_qr)
      )
    )
  ORDER BY t.created_at DESC
  LIMIT 1;

  IF v_transfer_id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Входящий трансфер не найден');
  END IF;

  RETURN public.complete_product_transfer_by_id(v_transfer_id, v_receiver);
END;
$$;

COMMIT;