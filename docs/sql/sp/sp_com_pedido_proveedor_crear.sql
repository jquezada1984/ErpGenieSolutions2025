-- Crea pedido a proveedor (cabecera + líneas JSON).
-- p_lineas: [{id_item, descripcion, cantidad, precio_unitario, orden?}, ...]
CREATE OR REPLACE FUNCTION sp_com_pedido_proveedor_crear(
  p_id_empresa uuid,
  p_id_tercero uuid,
  p_fecha_pedido date DEFAULT CURRENT_DATE,
  p_fecha_entrega_prevista date DEFAULT NULL,
  p_nota_publica text DEFAULT NULL,
  p_nota_interna text DEFAULT NULL,
  p_lineas jsonb DEFAULT '[]'::jsonb,
  p_user_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid := gen_random_uuid();
  v_num varchar(50);
  v_seq int;
  v_subtotal numeric(15,2) := 0;
  v_linea jsonb;
  v_orden int := 0;
  v_desc varchar(500);
  v_cant numeric(12,3);
  v_pu numeric(15,4);
  v_id_item uuid;
BEGIN
  IF p_id_empresa IS NULL OR p_id_tercero IS NULL THEN
    RAISE EXCEPTION 'id_empresa e id_tercero son requeridos';
  END IF;

  SELECT COALESCE(MAX(
    CASE WHEN numero ~ '^[0-9]+$' THEN numero::int ELSE 0 END
  ), 0) + 1
  INTO v_seq
  FROM public.pedido_proveedor
  WHERE id_empresa = p_id_empresa;

  v_num := 'PP-' || to_char(COALESCE(p_fecha_pedido, CURRENT_DATE), 'YYMM') || '-' || lpad(v_seq::text, 4, '0');

  IF p_lineas IS NOT NULL AND jsonb_typeof(p_lineas) = 'array' THEN
    FOR v_linea IN SELECT * FROM jsonb_array_elements(p_lineas)
    LOOP
      v_cant := COALESCE((v_linea->>'cantidad')::numeric, 0);
      v_pu := COALESCE((v_linea->>'precio_unitario')::numeric, 0);
      IF v_cant > 0 THEN
        v_subtotal := v_subtotal + ROUND(v_cant * v_pu, 2);
      END IF;
    END LOOP;
  END IF;

  INSERT INTO public.pedido_proveedor (
    id_pedido_proveedor, id_empresa, numero, id_tercero,
    fecha_pedido, fecha_entrega_prevista, estado_pedido,
    subtotal, total_impuestos, total,
    nota_publica, nota_interna,
    created_by, updated_by, created_at, updated_at, estado
  ) VALUES (
    v_id, p_id_empresa, v_num, p_id_tercero,
    COALESCE(p_fecha_pedido, CURRENT_DATE), p_fecha_entrega_prevista, 'BORRADOR',
    v_subtotal, 0, v_subtotal,
    p_nota_publica, p_nota_interna,
    p_user_id, p_user_id, now(), now(), true
  );

  IF p_lineas IS NOT NULL AND jsonb_typeof(p_lineas) = 'array' THEN
    FOR v_linea IN SELECT * FROM jsonb_array_elements(p_lineas)
    LOOP
      v_orden := v_orden + 1;
      v_desc := COALESCE(NULLIF(TRIM(v_linea->>'descripcion'), ''), 'Línea');
      v_cant := COALESCE((v_linea->>'cantidad')::numeric, 1);
      v_pu := COALESCE((v_linea->>'precio_unitario')::numeric, 0);
      v_id_item := NULLIF(TRIM(v_linea->>'id_item'), '')::uuid;

      INSERT INTO public.pedido_proveedor_linea (
        id_pedido_proveedor_linea, id_pedido_proveedor, id_item, descripcion,
        cantidad, precio_unitario, cantidad_recibida, orden,
        created_by, updated_by, created_at, updated_at, estado
      ) VALUES (
        gen_random_uuid(), v_id, v_id_item, left(v_desc, 500),
        v_cant, v_pu, 0, COALESCE((v_linea->>'orden')::int, v_orden),
        p_user_id, p_user_id, now(), now(), true
      );
    END LOOP;
  END IF;

  RETURN jsonb_build_object(
    'id_pedido_proveedor', v_id,
    'numero', v_num,
    'estado_pedido', 'BORRADOR',
    'subtotal', v_subtotal,
    'total', v_subtotal
  );
END;
$$;
