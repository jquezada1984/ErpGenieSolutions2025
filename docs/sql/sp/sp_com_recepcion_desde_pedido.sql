-- Crea recepción desde pedido y mueve stock ENTRADA solo para ítems PRODUCT (inventariables).
-- p_lineas: [{id_pedido_proveedor_linea, id_almacen, cantidad, id_lote_serie?}, ...]
-- SERVICE / sin id_item / no inventariable: marca recibido sin movimiento de stock.
CREATE OR REPLACE FUNCTION sp_com_recepcion_desde_pedido(
  p_id_empresa uuid,
  p_id_pedido_proveedor uuid,
  p_lineas jsonb,
  p_fecha_recepcion date DEFAULT CURRENT_DATE,
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_ped public.pedido_proveedor%ROWTYPE;
  v_id_rec uuid := gen_random_uuid();
  v_ref varchar(100);
  v_linea jsonb;
  v_id_lin uuid;
  v_lin public.pedido_proveedor_linea%ROWTYPE;
  v_cant numeric(12,3);
  v_id_almacen uuid;
  v_pendiente numeric(12,3);
  v_codigo_tipo varchar(30);
  v_inventariable boolean;
  v_todos_recibidos boolean;
  v_algun_recibido boolean;
BEGIN
  IF p_id_empresa IS NULL OR p_id_pedido_proveedor IS NULL THEN
    RAISE EXCEPTION 'id_empresa e id_pedido_proveedor son requeridos';
  END IF;
  IF p_lineas IS NULL OR jsonb_typeof(p_lineas) <> 'array' OR jsonb_array_length(p_lineas) < 1 THEN
    RAISE EXCEPTION 'Debe indicar al menos una línea a recibir';
  END IF;

  SELECT * INTO v_ped
  FROM public.pedido_proveedor
  WHERE id_pedido_proveedor = p_id_pedido_proveedor
    AND id_empresa = p_id_empresa
    AND estado = true
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido no encontrado';
  END IF;
  IF v_ped.estado_pedido NOT IN ('PEDIDO', 'RECIBIDO_PARCIAL') THEN
    RAISE EXCEPTION 'Solo se recibe desde PEDIDO o RECIBIDO_PARCIAL (actual: %)', v_ped.estado_pedido;
  END IF;

  v_ref := 'REC-' || v_ped.numero;

  INSERT INTO public.recepcion (
    id_recepcion, id_empresa, recepcion_ref, id_tercero,
    fecha_prevista_entrega, fecha_recepcion, estado_recepcion, facturado,
    modulo_origen, id_origen,
    created_by, updated_by, created_at, updated_at, estado
  ) VALUES (
    v_id_rec, p_id_empresa, v_ref, v_ped.id_tercero,
    v_ped.fecha_entrega_prevista, COALESCE(p_fecha_recepcion, CURRENT_DATE),
    'VALIDADO', false,
    'PEDIDO_PROVEEDOR', p_id_pedido_proveedor,
    p_user_id, p_user_id, now(), now(), true
  );

  FOR v_linea IN SELECT * FROM jsonb_array_elements(p_lineas)
  LOOP
    v_id_lin := NULLIF(TRIM(v_linea->>'id_pedido_proveedor_linea'), '')::uuid;
    v_cant := COALESCE((v_linea->>'cantidad')::numeric, 0);
    v_id_almacen := NULLIF(TRIM(v_linea->>'id_almacen'), '')::uuid;

    IF v_id_lin IS NULL OR v_cant <= 0 THEN
      RAISE EXCEPTION 'Cada línea requiere id_pedido_proveedor_linea y cantidad > 0';
    END IF;

    SELECT * INTO v_lin
    FROM public.pedido_proveedor_linea
    WHERE id_pedido_proveedor_linea = v_id_lin
      AND id_pedido_proveedor = p_id_pedido_proveedor
      AND estado = true
    FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Línea % no pertenece al pedido', v_id_lin;
    END IF;

    v_pendiente := v_lin.cantidad - COALESCE(v_lin.cantidad_recibida, 0);
    IF v_cant > v_pendiente THEN
      RAISE EXCEPTION 'Cantidad a recibir (%) supera pendiente (%) en línea %', v_cant, v_pendiente, v_id_lin;
    END IF;

    v_codigo_tipo := NULL;
    v_inventariable := false;
    IF v_lin.id_item IS NOT NULL THEN
      SELECT UPPER(COALESCE(ti.codigo, '')), COALESCE(i.inventariable, false)
      INTO v_codigo_tipo, v_inventariable
      FROM public.item i
      LEFT JOIN public.tipo_item_catalogo ti ON ti.id_tipo_item = i.id_tipo_item
      WHERE i.id_item = v_lin.id_item;

      IF v_inventariable AND COALESCE(v_codigo_tipo, '') = 'PRODUCT' THEN
        IF v_id_almacen IS NULL THEN
          RAISE EXCEPTION 'id_almacen requerido para productos inventariables (línea %)', v_id_lin;
        END IF;

        PERFORM sp_movimiento_inventario_crear(
          p_id_empresa,
          v_lin.id_item,
          v_id_almacen,
          'ENTRADA',
          v_cant,
          v_lin.precio_unitario,
          COALESCE(p_fecha_recepcion, CURRENT_DATE),
          v_ref,
          'Recepción pedido ' || v_ped.numero,
          'PEDIDO_PROVEEDOR',
          v_id_rec,
          NULL,
          NULLIF(TRIM(v_linea->>'id_lote_serie'), '')::uuid,
          p_user_id,
          false
        );

        INSERT INTO public.recepcion_detalle (
          id_recepcion_detalle, id_recepcion, id_item, id_almacen, id_lote_serie, cantidad,
          created_by, updated_by, created_at, updated_at, estado
        ) VALUES (
          gen_random_uuid(), v_id_rec, v_lin.id_item, v_id_almacen,
          NULLIF(TRIM(v_linea->>'id_lote_serie'), '')::uuid, v_cant,
          p_user_id, p_user_id, now(), now(), true
        );
      ELSIF v_lin.id_item IS NOT NULL AND v_id_almacen IS NOT NULL THEN
        -- Servicio u otro: registra detalle sin stock si hay almacén; si no, solo marca línea
        INSERT INTO public.recepcion_detalle (
          id_recepcion_detalle, id_recepcion, id_item, id_almacen, cantidad,
          created_by, updated_by, created_at, updated_at, estado
        ) VALUES (
          gen_random_uuid(), v_id_rec, v_lin.id_item, v_id_almacen, v_cant,
          p_user_id, p_user_id, now(), now(), true
        );
      END IF;
    END IF;

    UPDATE public.pedido_proveedor_linea
    SET cantidad_recibida = COALESCE(cantidad_recibida, 0) + v_cant,
        updated_by = p_user_id,
        updated_at = now()
    WHERE id_pedido_proveedor_linea = v_id_lin;
  END LOOP;

  SELECT
    BOOL_AND(COALESCE(cantidad_recibida, 0) >= cantidad),
    BOOL_OR(COALESCE(cantidad_recibida, 0) > 0)
  INTO v_todos_recibidos, v_algun_recibido
  FROM public.pedido_proveedor_linea
  WHERE id_pedido_proveedor = p_id_pedido_proveedor AND estado = true;

  UPDATE public.pedido_proveedor
  SET estado_pedido = CASE
        WHEN v_todos_recibidos THEN 'RECIBIDO'
        WHEN v_algun_recibido THEN 'RECIBIDO_PARCIAL'
        ELSE estado_pedido
      END,
      updated_by = p_user_id,
      updated_at = now()
  WHERE id_pedido_proveedor = p_id_pedido_proveedor
  RETURNING estado_pedido INTO v_ped.estado_pedido;

  RETURN jsonb_build_object(
    'id_recepcion', v_id_rec,
    'recepcion_ref', v_ref,
    'id_pedido_proveedor', p_id_pedido_proveedor,
    'estado_pedido', v_ped.estado_pedido
  );
END;
$$;
