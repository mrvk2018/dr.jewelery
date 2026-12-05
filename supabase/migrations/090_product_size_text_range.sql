-- 090: Текстовый диапазон размера (браслеты / цепи): products.size_text + RPC админки.

BEGIN;

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS size_text text;

COMMENT ON COLUMN public.products.size_text IS
  'Подпись размера для витрины и бирки (напр. 18-20, 18/20); size_value — первое число для фильтров.';

COMMENT ON FUNCTION public.sync_product_size_fields() IS
  'Синхронизирует только size_value и available_sizes; size_text не изменяет.';

-- ---------------------------------------------------------------------------
-- admin_update_manual_product — size_text + available_sizes из payload
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_update_manual_product(
  p_product_id text,
  p_payload jsonb,
  p_admin_email text DEFAULT 'dr.jewelry.korea@gmail.com'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id text := btrim(COALESCE(p_product_id, ''));
  v_sku text;
  v_row public.products%ROWTYPE;
  v_store text;
  v_loc text;
BEGIN
  IF p_admin_email IS DISTINCT FROM 'dr.jewelry.korea@gmail.com' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Нет прав администратора');
  END IF;

  IF p_payload IS NULL OR jsonb_typeof(p_payload) <> 'object' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Некорректный payload');
  END IF;

  IF v_id = '' THEN
    v_sku := NULLIF(btrim(COALESCE(p_payload->>'sku', '')), '');
    IF v_sku IS NULL THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Укажите id или SKU');
    END IF;
    SELECT p.* INTO v_row
    FROM public.products AS p
    WHERE upper(btrim(p.sku)) = upper(v_sku)
    ORDER BY p.updated_at DESC NULLS LAST
    LIMIT 1;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Карточка не найдена');
    END IF;
    v_id := v_row.id::text;
  ELSE
    SELECT * INTO v_row
    FROM public.products AS p
    WHERE p.id::text = v_id;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Карточка не найдена');
    END IF;
  END IF;

  IF p_payload ? 'store_location' THEN
    v_store := NULLIF(btrim(COALESCE(p_payload->>'store_location', '')), '');
    IF v_store IS NULL OR upper(v_store) IN ('', 'UNSELECTED', 'NONE', 'NULL') THEN
      v_loc := NULL;
    ELSIF upper(v_store) IN ('ANS', 'ANSAN', 'АНСАН') THEN
      v_loc := 'ANS';
    ELSIF upper(v_store) IN ('ICN', 'INCHEON', 'ИНЧХОН') THEN
      v_loc := 'ICN';
    ELSE
      RETURN jsonb_build_object('ok', false, 'error', 'Недопустимый магазин');
    END IF;
  ELSE
    v_loc := v_row.store_location;
  END IF;

  UPDATE public.products AS p
  SET
    name = COALESCE(p_payload->'name', p.name),
    category = COALESCE(NULLIF(btrim(p_payload->>'category'), ''), p.category),
    metal = COALESCE(NULLIF(btrim(p_payload->>'metal'), ''), p.metal),
    metal_type = COALESCE(NULLIF(btrim(p_payload->>'metal_type'), ''), p.metal_type),
    insert = COALESCE(p_payload->>'insert', p.insert),
    gem_inserts = COALESCE(p_payload->>'gem_inserts', p.gem_inserts),
    weight_grams = COALESCE((p_payload->>'weight_grams')::numeric, p.weight_grams),
    size_value = CASE
      WHEN p_payload ? 'size_value' THEN (p_payload->>'size_value')::numeric
      ELSE p.size_value
    END,
    available_sizes = CASE
      WHEN p_payload ? 'available_sizes' THEN p_payload->'available_sizes'
      ELSE p.available_sizes
    END,
    size_text = CASE
      WHEN p_payload ? 'size_text' THEN NULLIF(btrim(p_payload->>'size_text'), '')
      ELSE p.size_text
    END,
    notes = COALESCE(p_payload->>'notes', p.notes),
    manufacturer = COALESCE(p_payload->>'manufacturer', p.manufacturer),
    price = COALESCE((p_payload->>'price')::bigint, p.price),
    sale_price = COALESCE((p_payload->>'sale_price')::bigint, p.sale_price),
    old_price = COALESCE((p_payload->>'old_price')::bigint, p.old_price),
    stock_quantity = CASE
      WHEN p_payload ? 'stock_quantity' THEN (p_payload->>'stock_quantity')::int
      ELSE p.stock_quantity
    END,
    store_location = v_loc,
    updated_at = now()
  WHERE p.id::text = v_id
  RETURNING * INTO v_row;

  RETURN jsonb_build_object(
    'ok', true,
    'product', to_jsonb(v_row)
  );
END;
$$;

COMMENT ON FUNCTION public.admin_update_manual_product(text, jsonb, text) IS
  'Админка: обновление карточки products (size_text, диапазон в available_sizes).';

-- ---------------------------------------------------------------------------
-- update_draft_product — size_text + available_sizes
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.update_draft_product(
  p_payload jsonb,
  p_admin_email text DEFAULT 'dr.jewelry.korea@gmail.com'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id text;
  v_sku text;
  v_name text;
  v_row public.products%ROWTYPE;
  v_images jsonb;
  v_first text;
  v_store text;
  v_loc text;
BEGIN
  IF p_admin_email IS DISTINCT FROM 'dr.jewelry.korea@gmail.com' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Нет прав администратора');
  END IF;

  IF p_payload IS NULL OR jsonb_typeof(p_payload) <> 'object' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Некорректный payload');
  END IF;

  v_id := NULLIF(btrim(COALESCE(p_payload->>'id', '')), '');
  IF v_id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Укажите id черновика');
  END IF;

  v_sku := NULLIF(btrim(COALESCE(p_payload->>'sku', '')), '');
  IF v_sku IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Укажите SKU');
  END IF;

  SELECT * INTO v_row
  FROM public.products AS p
  WHERE p.id = v_id
    AND p.stock_quantity = 0
    AND p.status IN ('hidden', 'active');

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'ok', false,
      'error', 'Черновик не найден или уже активирован'
    );
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.products AS p
    WHERE p.sku = v_sku
      AND p.id IS DISTINCT FROM v_id
  ) THEN
    RETURN jsonb_build_object(
      'ok', false,
      'error', 'SKU уже занят другой карточкой'
    );
  END IF;

  v_name := NULLIF(btrim(COALESCE(p_payload->>'name', '')), '');
  IF v_name IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Укажите наименование');
  END IF;

  v_images := COALESCE(p_payload->'additional_images', '[]'::jsonb);
  IF jsonb_typeof(v_images) IS DISTINCT FROM 'array' THEN
    v_images := '[]'::jsonb;
  END IF;

  v_first := NULLIF(btrim(COALESCE(p_payload->>'image_url', '')), '');
  IF v_first IS NULL AND jsonb_array_length(v_images) > 0 THEN
    v_first := NULLIF(btrim(v_images ->> 0), '');
  END IF;

  v_store := NULLIF(btrim(COALESCE(p_payload->>'store_location', '')), '');
  IF v_store IS NULL OR upper(v_store) IN ('', 'UNSELECTED', 'NONE', 'NULL') THEN
    v_loc := NULL;
  ELSIF upper(v_store) IN ('ANS', 'ANSAN', 'АНСАН') THEN
    v_loc := 'ANS';
  ELSIF upper(v_store) IN ('ICN', 'INCHEON', 'ИНЧХОН') THEN
    v_loc := 'ICN';
  ELSE
    RETURN jsonb_build_object('ok', false, 'error', 'Недопустимый магазин');
  END IF;

  UPDATE public.products AS p
  SET
    sku = v_sku,
    name = jsonb_build_object('ru', v_name, 'ko', v_name),
    metal = NULLIF(btrim(COALESCE(p_payload->>'metal_type', p_payload->>'metal', '')), ''),
    metal_type = NULLIF(btrim(COALESCE(p_payload->>'metal_type', p_payload->>'metal', '')), ''),
    category = COALESCE(
      NULLIF(btrim(COALESCE(p_payload->>'category', '')), ''),
      'manual'
    ),
    "insert" = COALESCE(NULLIF(btrim(COALESCE(p_payload->>'insert', '')), ''), ''),
    gem_inserts = COALESCE(NULLIF(btrim(COALESCE(p_payload->>'gem_inserts', '')), ''), ''),
    weight_grams = GREATEST(COALESCE((p_payload->>'weight_grams')::numeric, 0), 0),
    size_value = CASE
      WHEN p_payload ? 'size_value' THEN (p_payload->>'size_value')::numeric
      ELSE p.size_value
    END,
    available_sizes = CASE
      WHEN p_payload ? 'available_sizes' THEN p_payload->'available_sizes'
      ELSE p.available_sizes
    END,
    size_text = CASE
      WHEN p_payload ? 'size_text' THEN NULLIF(btrim(p_payload->>'size_text'), '')
      ELSE p.size_text
    END,
    notes = COALESCE(NULLIF(btrim(COALESCE(p_payload->>'notes', '')), ''), ''),
    manufacturer = COALESCE(NULLIF(btrim(COALESCE(p_payload->>'manufacturer', '')), ''), ''),
    price = GREATEST(COALESCE((p_payload->>'sale_price')::integer, (p_payload->>'price')::integer, 0), 0),
    sale_price = GREATEST(COALESCE((p_payload->>'sale_price')::integer, (p_payload->>'price')::integer, 0), 0),
    old_price = GREATEST(COALESCE((p_payload->>'sale_price')::integer, (p_payload->>'price')::integer, 0), 0),
    store_location = v_loc,
    additional_images = v_images,
    image_url = v_first,
    status = 'hidden',
    stock_quantity = 0,
    updated_at = now()
  WHERE p.id = v_id;

  RETURN jsonb_build_object('ok', true, 'id', v_id, 'sku', v_sku);
END;
$$;

COMMIT;