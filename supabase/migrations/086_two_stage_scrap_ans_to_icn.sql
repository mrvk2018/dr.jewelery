-- 086: Двухэтапный учёт лома ANS → ICN (Вариант А: отправка из Ансана → приёмка в Инчхоне).
-- Идемпотентная миграция: обновляет RPC трансфера, пакетные операции, write_off_scrap только для ICN.

BEGIN;

-- ---------------------------------------------------------------------------
-- Вспомогательная функция: код продавца / ADMIN → отображаемое имя
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._scrap_transfer_resolve_actor(
  p_code text,
  OUT actor_code text,
  OUT actor_name text
)
RETURNS record
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_code text := upper(btrim(COALESCE(p_code, '')));
BEGIN
  actor_code := NULL;
  actor_name := NULL;

  IF v_code = '' THEN
    RETURN;
  END IF;

  IF v_code = 'ADMIN' THEN
    actor_code := 'ADMIN';
    actor_name := 'Администратор';
    RETURN;
  END IF;

  SELECT s.promo_code, s.name
  INTO actor_code, actor_name
  FROM public.sellers AS s
  WHERE s.promo_code = v_code
    AND s.is_active = true;

  RETURN;
END;
$$;

REVOKE ALL ON FUNCTION public._scrap_transfer_resolve_actor(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public._scrap_transfer_resolve_actor(text)
  TO anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Синхронизация ledger при смене store_location (после приёмки в ICN — без дубля)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._scrap_ledger_sync_intake(p_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row public.scrap_metal_intakes%ROWTYPE;
  v_branch text;
  v_type text;
  v_purity text;
  v_weight numeric;
BEGIN
  SELECT * INTO v_row
  FROM public.scrap_metal_intakes
  WHERE id = p_id;

  IF NOT FOUND THEN
    DELETE FROM public.scrap_ledger
    WHERE source_id = p_id::text
      AND source_table IN (
        'scrap_metal_intakes',
        'scrap_metal_intake_writeoffs',
        'scrap_trade_in_returns'
      );
    RETURN;
  END IF;

  v_branch := COALESCE(public._norm_store_icn_ans(v_row.store_location), 'ICN');
  v_type := CASE WHEN v_row.is_trade_in THEN 'trade_in' ELSE 'intake' END;

  DELETE FROM public.scrap_ledger
  WHERE source_id = p_id::text
    AND source_table = 'scrap_metal_intakes';

  IF v_row.status = 'written_off' THEN
    NULL;
  ELSE
    FOR v_purity, v_weight IN
      WITH items AS (
        SELECT value AS elem
        FROM jsonb_array_elements(COALESCE(v_row.gold_items, '[]'::jsonb))
        UNION ALL
        SELECT value
        FROM jsonb_array_elements(COALESCE(v_row.silver_items, '[]'::jsonb))
      )
      SELECT
        public._scrap_ledger_purity(public._scrap_num(elem ->> 'fineness')) AS purity,
        round(sum(public._scrap_item_net_g(elem)), 2) AS weight_g
      FROM items
      GROUP BY 1
    LOOP
      IF v_purity IS NULL OR v_weight IS NULL OR v_weight <= 0 THEN
        CONTINUE;
      END IF;

      INSERT INTO public.scrap_ledger (
        branch, purity, movement_type, weight_delta_g,
        source_id, source_table, comment, seller_code, created_by, created_at
      ) VALUES (
        v_branch,
        v_purity,
        v_type,
        v_weight,
        p_id::text,
        'scrap_metal_intakes',
        v_row.notes,
        v_row.accepted_by_code,
        v_row.accepted_by_name,
        v_row.created_at
      );
    END LOOP;
  END IF;

  DELETE FROM public.scrap_ledger
  WHERE source_id = p_id::text
    AND source_table = 'scrap_metal_intake_writeoffs';

  IF v_row.status = 'written_off' THEN
    INSERT INTO public.scrap_ledger (
      branch, purity, movement_type, weight_delta_g,
      source_id, source_table, recipient_or_reason,
      seller_code, created_by, created_at
    )
    SELECT
      l.branch,
      l.purity,
      'write_off',
      round(-l.weight_delta_g, 2),
      p_id::text,
      'scrap_metal_intake_writeoffs',
      COALESCE(NULLIF(btrim(v_row.written_off_note), ''), 'Списание акта приёмки'),
      COALESCE(v_row.accepted_by_code, v_row.transferred_by_code),
      COALESCE(v_row.accepted_by_name, v_row.transferred_by_name),
      COALESCE(v_row.written_off_at, now())
    FROM public.scrap_ledger AS l
    WHERE l.source_id = p_id::text
      AND l.source_table = 'scrap_metal_intakes'
      AND l.weight_delta_g > 0;
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- Трансфер одного акта: только ANS → ICN
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.initiate_scrap_transfer(
  p_intake_id uuid,
  p_to_store text,
  p_sender_code text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sender text;
  v_name text;
  v_row public.scrap_metal_intakes%ROWTYPE;
  v_from text;
BEGIN
  IF p_intake_id IS NULL OR btrim(COALESCE(p_sender_code, '')) = '' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Некорректные параметры');
  END IF;

  SELECT a.actor_code, a.actor_name
  INTO v_sender, v_name
  FROM public._scrap_transfer_resolve_actor(p_sender_code) AS a;

  IF v_sender IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Код отправителя не активен');
  END IF;

  IF upper(btrim(COALESCE(p_to_store, ''))) NOT IN ('', 'ICN')
     AND public._norm_store_icn_ans(p_to_store) IS DISTINCT FROM 'ICN' THEN
    RETURN jsonb_build_object(
      'ok', false,
      'error', 'Трансфер лома разрешён только в Инчхон (ICN)'
    );
  END IF;

  SELECT * INTO v_row
  FROM public.scrap_metal_intakes AS i
  WHERE i.id = p_intake_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Акт приёмки не найден');
  END IF;

  v_from := public._norm_store_icn_ans(v_row.store_location);

  IF v_from IS DISTINCT FROM 'ANS' THEN
    RETURN jsonb_build_object(
      'ok', false,
      'error', 'Передать в Инчхон можно только акты, принятые в Ансане (ANS)'
    );
  END IF;

  IF v_row.status = 'in_transfer'
     AND v_row.transfer_to_store = 'ICN' THEN
    RETURN jsonb_build_object(
      'ok', true,
      'id', p_intake_id,
      'transfer_to_store', 'ICN',
      'already_in_transfer', true
    );
  END IF;

  IF v_row.status <> 'in_stock' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Акт должен быть в статусе «В Ансане» (in_stock)');
  END IF;

  UPDATE public.scrap_metal_intakes
  SET
    status = 'in_transfer',
    transfer_to_store = 'ICN',
    transferred_by_code = v_sender,
    transferred_by_name = v_name,
    transferred_at = now(),
    updated_at = now()
  WHERE id = p_intake_id;

  RETURN jsonb_build_object('ok', true, 'id', p_intake_id, 'transfer_to_store', 'ICN');
END;
$$;

CREATE OR REPLACE FUNCTION public.initiate_scrap_transfer_batch(
  p_intake_ids uuid[],
  p_initiated_by text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sender text;
  v_name text;
  v_id uuid;
  v_row public.scrap_metal_intakes%ROWTYPE;
  v_ok_ids uuid[] := '{}';
  v_skip_ids uuid[] := '{}';
  v_fail text[] := '{}';
  v_from text;
BEGIN
  IF p_intake_ids IS NULL OR cardinality(p_intake_ids) = 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Выберите акты для передачи');
  END IF;

  SELECT a.actor_code, a.actor_name
  INTO v_sender, v_name
  FROM public._scrap_transfer_resolve_actor(p_initiated_by) AS a;

  IF v_sender IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Код отправителя не активен');
  END IF;

  FOREACH v_id IN ARRAY p_intake_ids
  LOOP
    SELECT * INTO v_row
    FROM public.scrap_metal_intakes AS i
    WHERE i.id = v_id
    FOR UPDATE;

    IF NOT FOUND THEN
      v_fail := array_append(v_fail, v_id::text || ':не найден');
      CONTINUE;
    END IF;

    v_from := public._norm_store_icn_ans(v_row.store_location);

    IF v_from IS DISTINCT FROM 'ANS' THEN
      v_fail := array_append(v_fail, v_id::text || ':не ANS');
      CONTINUE;
    END IF;

    IF v_row.status = 'in_transfer' AND v_row.transfer_to_store = 'ICN' THEN
      v_skip_ids := array_append(v_skip_ids, v_id);
      CONTINUE;
    END IF;

    IF v_row.status <> 'in_stock' THEN
      v_fail := array_append(v_fail, v_id::text || ':не in_stock');
      CONTINUE;
    END IF;

    UPDATE public.scrap_metal_intakes
    SET
      status = 'in_transfer',
      transfer_to_store = 'ICN',
      transferred_by_code = v_sender,
      transferred_by_name = v_name,
      transferred_at = now(),
      updated_at = now()
    WHERE id = v_id;

    v_ok_ids := array_append(v_ok_ids, v_id);
  END LOOP;

  RETURN jsonb_build_object(
    'ok', cardinality(v_fail) = 0,
    'transferred', cardinality(v_ok_ids),
    'skipped', cardinality(v_skip_ids),
    'transferred_ids', v_ok_ids,
    'skipped_ids', v_skip_ids,
    'errors', v_fail
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.complete_scrap_transfer(
  p_intake_id uuid,
  p_receiver_code text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_receiver text;
  v_name text;
  v_row public.scrap_metal_intakes%ROWTYPE;
BEGIN
  IF p_intake_id IS NULL OR btrim(COALESCE(p_receiver_code, '')) = '' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Некорректные параметры');
  END IF;

  SELECT a.actor_code, a.actor_name
  INTO v_receiver, v_name
  FROM public._scrap_transfer_resolve_actor(p_receiver_code) AS a;

  IF v_receiver IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Код приёмщика не активен');
  END IF;

  SELECT * INTO v_row
  FROM public.scrap_metal_intakes AS i
  WHERE i.id = p_intake_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Акт приёмки не найден');
  END IF;

  IF v_row.status <> 'in_transfer' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Акт не в пути');
  END IF;

  IF public._norm_store_icn_ans(v_row.transfer_to_store) IS DISTINCT FROM 'ICN' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Приёмка возможна только для трансфера в ICN');
  END IF;

  IF public._norm_store_icn_ans(v_row.store_location) IS DISTINCT FROM 'ANS' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Входящий акт должен исходить из ANS');
  END IF;

  UPDATE public.scrap_metal_intakes
  SET
    status = 'in_stock',
    store_location = 'ICN',
    transfer_to_store = NULL,
    received_by_code = v_receiver,
    received_by_name = v_name,
    received_at = now(),
    updated_at = now()
  WHERE id = p_intake_id;

  PERFORM public._scrap_ledger_sync_intake(p_intake_id);

  RETURN jsonb_build_object('ok', true, 'id', p_intake_id, 'store_location', 'ICN');
END;
$$;

CREATE OR REPLACE FUNCTION public.complete_scrap_transfer_batch(
  p_intake_ids uuid[],
  p_received_by text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_receiver text;
  v_name text;
  v_id uuid;
  v_row public.scrap_metal_intakes%ROWTYPE;
  v_ok_ids uuid[] := '{}';
  v_fail text[] := '{}';
BEGIN
  IF p_intake_ids IS NULL OR cardinality(p_intake_ids) = 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Выберите акты для приёмки');
  END IF;

  SELECT a.actor_code, a.actor_name
  INTO v_receiver, v_name
  FROM public._scrap_transfer_resolve_actor(p_received_by) AS a;

  IF v_receiver IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Код приёмщика не активен');
  END IF;

  FOREACH v_id IN ARRAY p_intake_ids
  LOOP
    SELECT * INTO v_row
    FROM public.scrap_metal_intakes AS i
    WHERE i.id = v_id
    FOR UPDATE;

    IF NOT FOUND THEN
      v_fail := array_append(v_fail, v_id::text || ':не найден');
      CONTINUE;
    END IF;

    IF v_row.status <> 'in_transfer'
       OR public._norm_store_icn_ans(v_row.transfer_to_store) IS DISTINCT FROM 'ICN'
       OR public._norm_store_icn_ans(v_row.store_location) IS DISTINCT FROM 'ANS' THEN
      v_fail := array_append(v_fail, v_id::text || ':не входящий из ANS');
      CONTINUE;
    END IF;

    UPDATE public.scrap_metal_intakes
    SET
      status = 'in_stock',
      store_location = 'ICN',
      transfer_to_store = NULL,
      received_by_code = v_receiver,
      received_by_name = v_name,
      received_at = now(),
      updated_at = now()
    WHERE id = v_id;

    PERFORM public._scrap_ledger_sync_intake(v_id);
    v_ok_ids := array_append(v_ok_ids, v_id);
  END LOOP;

  RETURN jsonb_build_object(
    'ok', cardinality(v_fail) = 0,
    'received', cardinality(v_ok_ids),
    'received_ids', v_ok_ids,
    'errors', v_fail
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.cancel_scrap_transfer(p_intake_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row public.scrap_metal_intakes%ROWTYPE;
BEGIN
  IF p_intake_id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Укажите id акта');
  END IF;

  SELECT * INTO v_row
  FROM public.scrap_metal_intakes AS i
  WHERE i.id = p_intake_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Акт приёмки не найден');
  END IF;

  IF v_row.status <> 'in_transfer' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Отмена возможна только для in_transfer');
  END IF;

  IF public._norm_store_icn_ans(v_row.store_location) IS DISTINCT FROM 'ANS'
     OR public._norm_store_icn_ans(v_row.transfer_to_store) IS DISTINCT FROM 'ICN' THEN
    RETURN jsonb_build_object(
      'ok', false,
      'error', 'Отмена доступна только для отправки ANS → ICN до приёмки в Инчхоне'
    );
  END IF;

  UPDATE public.scrap_metal_intakes
  SET
    status = 'in_stock',
    transfer_to_store = NULL,
    transferred_by_code = NULL,
    transferred_by_name = NULL,
    transferred_at = NULL,
    updated_at = now()
  WHERE id = p_intake_id;

  RETURN jsonb_build_object('ok', true, 'id', p_intake_id);
END;
$$;

-- ---------------------------------------------------------------------------
-- list_scrap_metal_intakes: входящие в ICN (in_transfer, transfer_to_store = ICN)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.list_scrap_metal_intakes(
  p_store_location text DEFAULT NULL,
  p_metal text DEFAULT NULL,
  p_status text DEFAULT NULL,
  p_date_from date DEFAULT NULL,
  p_date_to date DEFAULT NULL
)
RETURNS SETOF public.scrap_metal_intakes
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_store text := NULLIF(upper(btrim(COALESCE(p_store_location, ''))), '');
  v_metal text := lower(btrim(COALESCE(p_metal, '')));
  v_status text := lower(btrim(COALESCE(p_status, '')));
BEGIN
  IF v_store IN ('', 'ALL') THEN
    v_store := NULL;
  END IF;

  RETURN QUERY
  SELECT s.*
  FROM public.scrap_metal_intakes AS s
  WHERE
    (
      v_store IS NULL
      OR s.store_location = v_store
      OR (
        v_store = 'ICN'
        AND s.status = 'in_transfer'
        AND public._norm_store_icn_ans(s.transfer_to_store) = 'ICN'
      )
    )
    AND (
      v_metal IS NULL OR v_metal = '' OR v_metal = 'all'
      OR (v_metal = 'gold' AND s.gold_total_eq_585 > 0)
      OR (v_metal = 'silver' AND s.silver_total_eq_925 > 0)
    )
    AND (
      v_status IS NULL OR v_status = '' OR v_status = 'all'
      OR s.status = v_status
    )
    AND (
      p_date_from IS NULL
      OR (s.created_at AT TIME ZONE 'Asia/Seoul')::date >= p_date_from
    )
    AND (
      p_date_to IS NULL
      OR (s.created_at AT TIME ZONE 'Asia/Seoul')::date <= p_date_to
    )
  ORDER BY s.created_at DESC
  LIMIT 1000;
END;
$$;

-- ---------------------------------------------------------------------------
-- write_off_scrap: только ICN
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.write_off_scrap(
  p_branch text,
  p_purity text,
  p_weight_g numeric,
  p_movement_type text DEFAULT 'write_off',
  p_recipient_or_reason text DEFAULT NULL,
  p_comment text DEFAULT NULL,
  p_seller_code text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_branch text;
  v_purity text;
  v_weight numeric;
  v_type text := lower(btrim(COALESCE(p_movement_type, 'write_off')));
  v_reason text := NULLIF(btrim(COALESCE(p_recipient_or_reason, '')), '');
  v_balance numeric := 0;
  v_id uuid;
BEGIN
  v_branch := public._norm_store_icn_ans(p_branch);
  IF v_branch IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'invalid_branch');
  END IF;

  IF v_branch <> 'ICN' THEN
    RAISE EXCEPTION
      'Списание лома по весу доступно только для центрального склада Инчхон (ICN). Из Ансана передавайте целые акты.'
      USING ERRCODE = 'P0001';
  END IF;

  v_purity := public._scrap_ledger_purity(public._scrap_num(p_purity));
  IF v_purity IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'invalid_purity');
  END IF;

  v_weight := round(COALESCE(p_weight_g, 0), 2);
  IF v_weight <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'invalid_weight');
  END IF;

  IF v_type NOT IN ('write_off', 'adjustment') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'invalid_movement_type');
  END IF;

  IF v_type = 'write_off' AND v_reason IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'recipient_required');
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(v_branch || ':' || v_purity, 0));

  PERFORM 1
  FROM public.scrap_ledger
  WHERE branch = v_branch
    AND purity = v_purity
  FOR UPDATE;

  SELECT round(COALESCE(sum(weight_delta_g), 0), 2)
  INTO v_balance
  FROM public.scrap_ledger
  WHERE branch = v_branch
    AND purity = v_purity;

  IF v_balance < v_weight THEN
    RAISE EXCEPTION 'insufficient_scrap_weight'
      USING ERRCODE = 'P0001',
            DETAIL = format('balance_g=%s requested_g=%s', v_balance, v_weight);
  END IF;

  INSERT INTO public.scrap_ledger (
    branch,
    purity,
    movement_type,
    weight_delta_g,
    recipient_or_reason,
    comment,
    seller_code,
    created_by
  ) VALUES (
    v_branch,
    v_purity,
    v_type,
    -v_weight,
    v_reason,
    NULLIF(btrim(COALESCE(p_comment, '')), ''),
    NULLIF(upper(btrim(COALESCE(p_seller_code, ''))), ''),
    NULLIF(upper(btrim(COALESCE(p_seller_code, ''))), '')
  )
  RETURNING id INTO v_id;

  RETURN jsonb_build_object(
    'ok', true,
    'id', v_id,
    'branch', v_branch,
    'purity', v_purity,
    'movement_type', v_type,
    'weight_delta_g', -v_weight,
    'balance_g', round(v_balance - v_weight, 2)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.initiate_scrap_transfer(uuid, text, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.initiate_scrap_transfer_batch(uuid[], text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.complete_scrap_transfer(uuid, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.complete_scrap_transfer_batch(uuid[], text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.cancel_scrap_transfer(uuid) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.initiate_scrap_transfer(uuid, text, text)
  TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.initiate_scrap_transfer_batch(uuid[], text)
  TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.complete_scrap_transfer(uuid, text)
  TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.complete_scrap_transfer_batch(uuid[], text)
  TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.cancel_scrap_transfer(uuid)
  TO anon, authenticated, service_role;

COMMIT;