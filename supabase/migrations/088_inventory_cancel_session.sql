-- 088: Отмена активной QR-ревизии (status → cancelled, не попадает в историю completed).

BEGIN;

CREATE OR REPLACE FUNCTION public.inventory_cancel_session(p_session_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row public.inventory_sessions%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'auth_required' USING ERRCODE = '42501';
  END IF;

  IF p_session_id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'session_id_required');
  END IF;

  SELECT * INTO v_row
  FROM public.inventory_sessions
  WHERE id = p_session_id AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'ok', false,
      'error', 'session_not_active'
    );
  END IF;

  UPDATE public.inventory_sessions
  SET
    status = 'cancelled',
    completed_at = now(),
    summary = COALESCE(summary, '{}'::jsonb) || '{"cancelled": true}'::jsonb
  WHERE id = p_session_id;

  RETURN jsonb_build_object('ok', true, 'session_id', p_session_id);
END;
$$;

COMMENT ON FUNCTION public.inventory_cancel_session(uuid) IS
  'Отмена активной ревизии без записи в выборку completed; сканы остаются для аудита.';

GRANT EXECUTE ON FUNCTION public.inventory_cancel_session(uuid) TO authenticated;

COMMIT;