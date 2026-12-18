-- 102: admin_insert_manual_product (SECURITY DEFINER) + онлайн-отчёт по sales_history.

BEGIN;

-- ---------------------------------------------------------------------------
-- admin_insert_manual_product
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_insert_manual_product(p_payload jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sku text;
  v_id text;
  v_store text;
  v_loc text;
  v_status text;
  v_stock int;
  v_qr text;
  v_metal text;
  v_insert text;
  v_category text;
  v_price bigint;
  v_name jsonb;
  v_desc jsonb;
  v_avail jsonb;
  v_gallery jsonb;
BEGIN
  IF p_payload IS NULL OR jsonb_typeof(p_payload) <> 'object' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Некорректный payload');
  END IF;

  v_sku := NULLIF(btrim(COALESCE(p_payload->>'sku', '')), '');
  IF v_sku IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Укажите SKU');
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.products AS p WHERE upper(btrim(p.sku)) = upper(v_sku)
  ) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'SKU уже существует');
  END IF;

  v_id := NULLIF(btrim(COALESCE(p_payload->>'id', '')), '');
  IF v_id IS NULL THEN
    v_id := gen_random_uuid()::text;
  END IF;

  v_status := COALESCE(NULLIF(btrim(p_payload->>'status'), ''), 'active');
  IF v_status NOT IN ('active', 'hidden', 'sold', 'reserved') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Недопустимый status');
  END IF;

  v_stock := COALESCE((p_payload->>'stock_quantity')::int, CASE WHEN v_status = 'hidden' THEN 0 ELSE 1 END);
  IF v_stock < 0 THEN
    v_stock := 0;
  END IF;

  v_metal := COALESCE(
    NULLIF(btrim(p_payload->>'metal'), ''),
    NULLIF(btrim(p_payload->>'metal_type'), ''),
    'manual'
  );
  v_insert := COALESCE(NULLIF(btrim(p_payload->>'insert'), ''), '');
  IF v_insert = '' THEN
    v_insert := COALESCE(NULLIF(btrim(p_payload->>'gem_inserts'), ''), '');
  END IF;

  v_category := COALESCE(NULLIF(btrim(p_payload->>'category'), ''), 'manual');
  v_price := COALESCE(
    (p_payload->>'sale_price')::bigint,
    (p_payload->>'price')::bigint,
    (p_payload->>'price_krw')::bigint,
    0
  );
  IF v_price < 0 THEN
    v_price := 0;
  END IF;

  IF p_payload ? 'name' AND jsonb_typeof(p_payload->'name') = 'object' THEN
    v_name := p_payload->'name';
  ELSE
    v_name := jsonb_build_object(
      'ru', COALESCE(NULLIF(btrim(p_payload->>'name'), ''), v_category),
      'ko', COALESCE(NULLIF(btrim(p_payload->>'name'), ''), v_category)
    );
  END IF;

  IF p_payload ? 'description' AND jsonb_typeof(p_payload->'description') = 'object' THEN
    v_desc := p_payload->'description';
  ELSE
    v_desc := '{}'::jsonb;
  END IF;

  IF p_payload ? 'store_location' THEN
    v_store := NULLIF(btrim(COALESCE(p_payload->>'store_location', '')), '');
    IF v_store IS NULL OR upper(v_store) IN ('UNSELECTED', 'NONE', 'NULL') THEN
      v_loc := NULL;
    ELSIF upper(v_store) IN ('ANS', 'ANSAN', 'АНСАН') THEN
      v_loc := 'ANS';
    ELSIF upper(v_store) IN ('ICN', 'INCHEON', 'ИНЧХОН') THEN
      v_loc := 'ICN';
    ELSE
      RETURN jsonb_build_object('ok', false, 'error', 'Недопустимый магазин');
    END IF;
  ELSIF v_status = 'active' AND v_stock > 0 THEN
    v_loc := 'ICN';
  ELSE
    v_loc := NULL;
  END IF;

  IF p_payload ? 'available_sizes' AND jsonb_typeof(p_payload->'available_sizes') = 'array' THEN
    v_avail := p_payload->'available_sizes';
  ELSE
    v_avail := '[]'::jsonb;
  END IF;

  IF p_payload ? 'gallery_slots' THEN
    v_gallery := public._product_gallery_slots_normalize(p_payload->'gallery_slots');
  ELSE
    v_gallery := NULL;
  END IF;

  v_qr := NULLIF(btrim(COALESCE(p_payload->>'qr_code_payload', '')), '');
  IF v_qr IS NOT NULL AND v_qr !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_qr := NULL;
  END IF;

  INSERT INTO public.products (
    id,
    sku,
    name,
    description,
    metal,
    metal_type,
    category,
    "insert",
    gem_inserts,
    manufacturer,
    weight_grams,
    size_value,
    size_text,
    available_sizes,
    notes,
    price,
    sale_price,
    old_price,
    discount_percent,
    status,
    stock_quantity,
    store_location,
    image_url,
    images,
    additional_images,
    gallery_slots,
    qr_code_payload,
    icon_index,
    warehouse_attributes
  ) VALUES (
    v_id,
    v_sku,
    v_name,
    v_desc,
    v_metal,
    COALESCE(NULLIF(btrim(p_payload->>'metal_type'), ''), v_metal),
    v_category,
    v_insert,
    COALESCE(NULLIF(btrim(p_payload->>'gem_inserts'), ''), v_insert),
    COALESCE(p_payload->>'manufacturer', ''),
    (p_payload->>'weight_grams')::numeric,
    CASE WHEN p_payload ? 'size_value' THEN (p_payload->>'size_value')::numeric END,
    NULLIF(btrim(COALESCE(p_payload->>'size_text', '')), ''),
    v_avail,
    COALESCE(p_payload->>'notes', ''),
    v_price::integer,
    v_price::integer,
    COALESCE((p_payload->>'old_price')::integer, v_price::integer),
    COALESCE((p_payload->>'discount_percent')::int, 0),
    v_status,
    v_stock,
    v_loc,
    NULLIF(btrim(COALESCE(p_payload->>'image_url', '')), ''),
    CASE
      WHEN p_payload ? 'images' AND jsonb_typeof(p_payload->'images') = 'array'
        THEN ARRAY(SELECT jsonb_array_elements_text(p_payload->'images'))
      ELSE '{}'::text[]
    END,
    CASE
      WHEN p_payload ? 'additional_images' AND jsonb_typeof(p_payload->'additional_images') = 'array'
        THEN ARRAY(SELECT jsonb_array_elements_text(p_payload->'additional_images'))
      ELSE '{}'::text[]
    END,
    v_gallery,
    CASE WHEN v_qr IS NOT NULL THEN v_qr::uuid ELSE NULL END,
    COALESCE((p_payload->>'icon_index')::int, 0),
    CASE
      WHEN p_payload ? 'warehouse_attributes' AND jsonb_typeof(p_payload->'warehouse_attributes') = 'object'
        THEN p_payload->'warehouse_attributes'
      ELSE '{}'::jsonb
    END
  );

  RETURN jsonb_build_object('ok', true, 'id', v_id);
EXCEPTION
  WHEN unique_violation THEN
    RETURN jsonb_build_object('ok', false, 'error', 'SKU уже существует');
  WHEN OTHERS THEN
    RETURN jsonb_build_object('ok', false, 'error', SQLERRM);
END;
$$;

COMMENT ON FUNCTION public.admin_insert_manual_product(jsonb) IS
  'Админка: INSERT в products из JSON payload (обход GRANT/RLS клиента).';

REVOKE ALL ON FUNCTION public.admin_insert_manual_product(jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_insert_manual_product(jsonb)
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Онлайн-отчёт: sales_history SSOT, возвраты видны в списке, KPI без возвратов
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
  WITH base AS (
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
      ) AS seller_name,
      (
        EXISTS (
          SELECT 1
          FROM public.sales_history AS r
          WHERE COALESCE(r.migration_meta ->> 'type', '') = 'return'
            AND (
              (r.migration_meta ->> 'reverses_legacy_id') = sh.legacy_id
              OR (
                btrim(COALESCE(sh.sku, p.sku, '')) <> ''
                AND upper(btrim(r.sku)) = upper(btrim(COALESCE(sh.sku, p.sku, '')))
                AND r.sold_date_kst >= sh.sold_date_kst
              )
            )
        )
      ) AS is_returned
    FROM public.sales_history AS sh
    LEFT JOIN LATERAL (
      SELECT p2.*
      FROM public.products AS p2
      WHERE p2.id = sh.product_id
        OR (
          (sh.product_id IS NULL OR btrim(sh.product_id) = '')
          AND btrim(COALESCE(sh.sku, '')) <> ''
          AND upper(btrim(p2.sku)) = upper(btrim(sh.sku))
        )
      ORDER BY
        CASE WHEN p2.id = sh.product_id THEN 0 ELSE 1 END,
        p2.updated_at DESC NULLS LAST
      LIMIT 1
    ) AS p ON true
    LEFT JOIN public.orders AS o
      ON o.id::text = COALESCE(
        NULLIF(btrim(p.sold_order_id), ''),
        NULLIF(btrim(sh.migration_meta ->> 'order_id'), '')
      )
    WHERE sh.sold_date_kst BETWEEN p_date_from AND p_date_to
      AND sh.price_krw > 0
      AND (
        COALESCE(sh.source_system, '') = 'pwa_store'
        OR sh.legacy_id LIKE 'pwa_id_%'
        OR COALESCE(p.sold_channel, '') = 'pwa'
      )
      AND NULLIF(btrim(sh.migration_meta ->> 'pos_order_id'), '') IS NULL
      AND COALESCE(sh.migration_meta ->> 'logged_by', '') IS DISTINCT FROM 'archive_admin_pos_sale'
      AND COALESCE(sh.source_system, '') IS DISTINCT FROM 'DrJaw'
  ),
  online_rows AS (
    SELECT * FROM base WHERE NOT is_returned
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

DROP FUNCTION IF EXISTS public.list_online_sales_report(date, date, text, integer, integer);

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
  image_url text,
  is_returned boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    sh.id AS sale_id,
    sh.product_id,
    COALESCE(
      NULLIF(btrim(p.sold_order_id), ''),
      NULLIF(btrim(sh.migration_meta ->> 'order_id'), ''),
      NULLIF(btrim(o.id::text), '')
    ) AS order_id,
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
  CASE
    WHEN p.id IS NOT NULL THEN NULLIF(btrim(public.product_primary_image_url(p)), '')
    ELSE NULL
  END AS image_url,
  (
    EXISTS (
      SELECT 1
      FROM public.sales_history AS r
      WHERE COALESCE(r.migration_meta ->> 'type', '') = 'return'
        AND (
          (r.migration_meta ->> 'reverses_legacy_id') = sh.legacy_id
          OR (
            btrim(COALESCE(sh.sku, p.sku, '')) <> ''
            AND upper(btrim(r.sku)) = upper(btrim(COALESCE(sh.sku, p.sku, '')))
            AND r.sold_date_kst >= sh.sold_date_kst
          )
        )
    )
  ) AS is_returned
  FROM public.sales_history AS sh
  LEFT JOIN LATERAL (
    SELECT p2.*
    FROM public.products AS p2
    WHERE p2.id = sh.product_id
      OR (
        (sh.product_id IS NULL OR btrim(sh.product_id) = '')
        AND btrim(COALESCE(sh.sku, '')) <> ''
        AND upper(btrim(p2.sku)) = upper(btrim(sh.sku))
      )
    ORDER BY
      CASE WHEN p2.id = sh.product_id THEN 0 ELSE 1 END,
      p2.updated_at DESC NULLS LAST
    LIMIT 1
  ) AS p ON true
  LEFT JOIN public.orders AS o
    ON o.id::text = COALESCE(
      NULLIF(btrim(p.sold_order_id), ''),
      NULLIF(btrim(sh.migration_meta ->> 'order_id'), '')
    )
  WHERE sh.sold_date_kst BETWEEN p_date_from AND p_date_to
    AND sh.price_krw > 0
    AND (
      COALESCE(sh.source_system, '') = 'pwa_store'
      OR sh.legacy_id LIKE 'pwa_id_%'
      OR COALESCE(p.sold_channel, '') = 'pwa'
    )
    AND NULLIF(btrim(sh.migration_meta ->> 'pos_order_id'), '') IS NULL
    AND COALESCE(sh.migration_meta ->> 'logged_by', '') IS DISTINCT FROM 'archive_admin_pos_sale'
    AND COALESCE(sh.source_system, '') IS DISTINCT FROM 'DrJaw'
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