-- Anula pedido (no recibido completamente)
CREATE OR REPLACE FUNCTION sp_com_pedido_proveedor_anular(
  p_id_empresa uuid,
  p_id_pedido_proveedor uuid,
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_ped public.pedido_proveedor%ROWTYPE;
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
  IF v_ped.estado_pedido IN ('RECIBIDO', 'ANULADO') THEN
    RAISE EXCEPTION 'No se puede anular un pedido en estado %', v_ped.estado_pedido;
  END IF;

  UPDATE public.pedido_proveedor
  SET estado_pedido = 'ANULADO',
      updated_by = p_user_id,
      updated_at = now()
  WHERE id_pedido_proveedor = p_id_pedido_proveedor;

  RETURN jsonb_build_object(
    'id_pedido_proveedor', p_id_pedido_proveedor,
    'estado_pedido', 'ANULADO'
  );
END;
$$;
