-- Флаг warehouse_attributes.admin_edited_images: галерея изменена в админке; sync.js не перезаписывает фото.

CREATE OR REPLACE FUNCTION public.admin_set_product_gallery_slots(
  p_product_id text,
  p_gallery_slots jsonb,
  p_admin_email text DEFAULT 'dr.jewelry.korea@gmail.com'
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id text := btrim(COALESCE(p_product_id, ''));
  v_sku text;
  v_slots jsonb;
  v_updated int := 0;
BEGIN
  IF v_id = '' THEN
    RETURN false;
  END IF;
  IF p_admin_email IS DISTINCT FROM 'dr.jewelry.korea@gmail.com' THEN
    RETURN false;
  END IF;

  SELECT lower(btrim(COALESCE(p.sku, '')))
  INTO v_sku
  FROM public.products AS p
  WHERE p.id::text = v_id;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  v_slots := public._product_gallery_slots_normalize(p_gallery_slots);

  IF v_sku <> '' THEN
    UPDATE public.products AS p
    SET
      gallery_slots = v_slots,
      warehouse_attributes =
        COALESCE(p.warehouse_attributes, '{}'::jsonb)
        || jsonb_build_object('admin_edited_images', true),
      updated_at = now()
    WHERE lower(btrim(COALESCE(p.sku, ''))) = v_sku;

    GET DIAGNOSTICS v_updated = ROW_COUNT;
    RETURN v_updated > 0;
  END IF;

  UPDATE public.products AS p
  SET
    gallery_slots = v_slots,
    warehouse_attributes =
      COALESCE(p.warehouse_attributes, '{}'::jsonb)
      || jsonb_build_object('admin_edited_images', true),
    updated_at = now()
  WHERE p.id::text = v_id;

  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_product_additional_images(
  p_product_id text,
  p_additional_images jsonb,
  p_admin_email text DEFAULT 'dr.jewelry.korea@gmail.com'
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id text := btrim(COALESCE(p_product_id, ''));
  v_images jsonb;
  v_urls text[];
  v_slots jsonb;
BEGIN
  IF v_id = '' THEN
    RETURN false;
  END IF;
  IF p_admin_email IS DISTINCT FROM 'dr.jewelry.korea@gmail.com' THEN
    RETURN false;
  END IF;

  v_images := COALESCE(p_additional_images, '[]'::jsonb);
  IF jsonb_typeof(v_images) IS DISTINCT FROM 'array' THEN
    v_images := '[]'::jsonb;
  END IF;

  v_urls := public._product_gallery_urls_from_payload(
    jsonb_build_object('additional_images', v_images)
  );
  v_slots := public._product_gallery_slots_init_from_urls(v_urls);

  UPDATE public.products AS p
  SET
    gallery_slots = v_slots,
    warehouse_attributes =
      COALESCE(p.warehouse_attributes, '{}'::jsonb)
      || jsonb_build_object('admin_edited_images', true),
    updated_at = now()
  WHERE p.id::text = v_id;

  RETURN FOUND;
END;
$$;