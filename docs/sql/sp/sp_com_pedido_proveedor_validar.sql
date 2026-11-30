-- Valida pedido: BORRADOR -> PEDIDO (listo para recepción)
CREATE OR REPLACE FUNCTION sp_com_pedido_proveedor_validar(
  p_id_empresa uuid,
  p_id_pedido_proveedor uuid,
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_ped public.pedido_proveedor%ROWTYPE;
  v_lineas int;
BEGIN
  SELECT * INTO v_ped
  FROM public.pedido_proveedor
  WHERE id_pedido_proveedor = p_id_pedido_proveedor
    AND id_empresa = p_id_empresa
    AND estado = true
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido no encontrado';
  END IF;
  IF v_ped.estado_pedido <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se puede validar un pedido en BORRADOR (actual: %)', v_ped.estado_pedido;
  END IF;

  SELECT COUNT(*) INTO v_lineas
  FROM public.pedido_proveedor_linea
  WHERE id_pedido_proveedor = p_id_pedido_proveedor AND estado = true;

  IF v_lineas < 1 THEN
    RAISE EXCEPTION 'El pedido debe tener al menos una línea';
  END IF;

  UPDATE public.pedido_proveedor
  SET estado_pedido = 'PEDIDO',
      updated_by = p_user_id,
      updated_at = now()
  WHERE id_pedido_proveedor = p_id_pedido_proveedor;

  RETURN jsonb_build_object(
    'id_pedido_proveedor', p_id_pedido_proveedor,
    'estado_pedido', 'PEDIDO'
  );
END;
$$;
