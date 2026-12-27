-- Cambia solo el flag estado de un ítem (producto o servicio) de la empresa.
CREATE OR REPLACE FUNCTION public.sp_item_cambiar_estado(
  p_id_empresa uuid,
  p_id_item uuid,
  p_estado boolean,
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
BEGIN
  IF p_id_empresa IS NULL OR p_id_item IS NULL OR p_estado IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'Faltan datos para cambiar el estado');
  END IF;

  UPDATE public.item i
  SET
    estado = p_estado,
    updated_by = COALESCE(p_user_id, i.updated_by),
    updated_at = now()
  WHERE i.id_item = p_id_item
    AND i.id_empresa = p_id_empresa
  RETURNING i.id_item INTO v_id;

  IF v_id IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'Ítem no encontrado');
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'id_item', v_id::text,
    'estado', p_estado
  );
END;
$$;
