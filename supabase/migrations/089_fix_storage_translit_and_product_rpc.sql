-- 089: транслит кириллицы в _storage_safe_sku (как Dart sync.js) + RPC обновления карточки админкой.
-- Зависит: 062 (_storage_safe_sku), 059 (паттерн admin RPC).

BEGIN;

-- ---------------------------------------------------------------------------
-- 1) Транслитерация кириллицы → латиница (имена файлов Storage)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._transliterate_cyrillic_to_latin(p_input text)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  i int;
  ch text;
  result text := '';
  len int;
BEGIN
  IF p_input IS NULL OR p_input = '' THEN
    RETURN '';
  END IF;
  len := length(p_input);
  FOR i IN 1..len LOOP
    ch := substr(p_input, i, 1);
    result := result || CASE ch
      WHEN 'а' THEN 'a' WHEN 'А' THEN 'A'
      WHEN 'б' THEN 'b' WHEN 'Б' THEN 'B'
      WHEN 'в' THEN 'v' WHEN 'В' THEN 'V'
      WHEN 'г' THEN 'g' WHEN 'Г' THEN 'G'
      WHEN 'д' THEN 'd' WHEN 'Д' THEN 'D'
      WHEN 'е' THEN 'e' WHEN 'Е' THEN 'E'
      WHEN 'ё' THEN 'yo' WHEN 'Ё' THEN 'Yo'
      WHEN 'ж' THEN 'zh' WHEN 'Ж' THEN 'Zh'
      WHEN 'з' THEN 'z' WHEN 'З' THEN 'Z'
      WHEN 'и' THEN 'i' WHEN 'И' THEN 'I'
      WHEN 'й' THEN 'y' WHEN 'Й' THEN 'Y'
      WHEN 'к' THEN 'k' WHEN 'К' THEN 'K'
      WHEN 'л' THEN 'l' WHEN 'Л' THEN 'L'
      WHEN 'м' THEN 'm' WHEN 'М' THEN 'M'
      WHEN 'н' THEN 'n' WHEN 'Н' THEN 'N'
      WHEN 'о' THEN 'o' WHEN 'О' THEN 'O'
      WHEN 'п' THEN 'p' WHEN 'П' THEN 'P'
      WHEN 'р' THEN 'r' WHEN 'Р' THEN 'R'
      WHEN 'с' THEN 's' WHEN 'С' THEN 'S'
      WHEN 'т' THEN 't' WHEN 'Т' THEN 'T'
      WHEN 'у' THEN 'u' WHEN 'У' THEN 'U'
      WHEN 'ф' THEN 'f' WHEN 'Ф' THEN 'F'
      WHEN 'х' THEN 'kh' WHEN 'Х' THEN 'Kh'
      WHEN 'ц' THEN 'ts' WHEN 'Ц' THEN 'Ts'
      WHEN 'ч' THEN 'ch' WHEN 'Ч' THEN 'Ch'
      WHEN 'ш' THEN 'sh' WHEN 'Ш' THEN 'Sh'
      WHEN 'щ' THEN 'shch' WHEN 'Щ' THEN 'Shch'
      WHEN 'ъ' THEN '' WHEN 'Ъ' THEN ''
      WHEN 'ы' THEN 'y' WHEN 'Ы' THEN 'Y'
      WHEN 'ь' THEN '' WHEN 'Ь' THEN ''
      WHEN 'э' THEN 'e' WHEN 'Э' THEN 'E'
      WHEN 'ю' THEN 'yu' WHEN 'Ю' THEN 'Yu'
      WHEN 'я' THEN 'ya' WHEN 'Я' THEN 'Ya'
      ELSE ch
    END;
  END LOOP;
  RETURN result;
END;
$$;

COMMENT ON FUNCTION public._transliterate_cyrillic_to_latin(text) IS
  'Кириллица → латиница для имён объектов Storage (согласовано с Flutter sync.js).';

CREATE OR REPLACE FUNCTION public._storage_safe_sku(p_sku text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT regexp_replace(
    public._transliterate_cyrillic_to_latin(btrim(COALESCE(p_sku, ''))),
    '[^a-zA-Z0-9_.-]+',
    '_',
    'g'
  );
$$;

COMMENT ON FUNCTION public._storage_safe_sku(text) IS
  'Имя файла в product-images/products/: транслит кириллицы, затем не-ASCII → _.';

-- ---------------------------------------------------------------------------
-- 2) admin_update_manual_product — SECURITY DEFINER, обновление витринной карточки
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
  'Админка: обновление полей products по id (или sku в payload); email-gate как gallery RPC.';

REVOKE ALL ON FUNCTION public.admin_update_manual_product(text, jsonb, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_update_manual_product(text, jsonb, text)
  TO anon, authenticated;

COMMIT;