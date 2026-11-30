-- Asientos automáticos de documentos financieros, conciliación bancaria y remesas.
-- Aplicar en la base compartida (Supabase / local).

-- ---------------------------------------------------------------------------
-- 1) Columnas id_asiento_contable en documentos financieros
-- ---------------------------------------------------------------------------
ALTER TABLE public.donacion
  ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;

ALTER TABLE public.prestamo
  ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;

ALTER TABLE public.nomina_salario
  ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;

ALTER TABLE public.pago_vario
  ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;

ALTER TABLE public.impuesto_especial
  ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;

-- Impuesto especial nace validado (como notas) para disparar asiento al crear
CREATE OR REPLACE FUNCTION public.fn_fin_impuesto_crear(
  p_id_empresa uuid,
  p_codigo text,
  p_periodo text,
  p_base numeric,
  p_tasa numeric,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
  v_monto numeric;
BEGIN
  IF p_codigo NOT IN ('SOCIAL', 'IGST', 'CGST', 'SGST') THEN
    RAISE EXCEPTION 'Código de impuesto inválido';
  END IF;
  IF p_periodo !~ '^[0-9]{4}-[0-9]{2}$' THEN
    RAISE EXCEPTION 'El periodo debe ser YYYY-MM';
  END IF;
  v_monto := round(COALESCE(p_base, 0) * COALESCE(p_tasa, 0) / 100.0, 2);
  INSERT INTO public.impuesto_especial (
    id_empresa, codigo, periodo, base, tasa, monto, estado, created_by
  ) VALUES (
    p_id_empresa, p_codigo, p_periodo, p_base, p_tasa, v_monto, 'VALIDADA', p_created_by
  ) RETURNING id_impuesto_especial INTO v_id;
  RETURN v_id;
END;
$$;

-- ---------------------------------------------------------------------------
-- 2) Cuentas por defecto nuevas (catálogo; el id_cuenta se asigna en UI)
-- ---------------------------------------------------------------------------
-- Las filas por empresa se crean al usar "inicializar cuentas defecto".
-- Aquí solo documentamos tipos; el seed por empresa lo hace ContabilidadPython.

-- ---------------------------------------------------------------------------
-- 3) sp_contab_asiento_documento
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.sp_contab_asiento_documento(
  p_id_empresa uuid,
  p_tipo_documento text,
  p_id_documento uuid
) RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_id_diario uuid;
  v_id_asiento uuid;
  v_numero text;
  v_anio int;
  v_cnt int;
  v_fecha date;
  v_monto numeric(15,2);
  v_concepto text;
  v_ref text;
  v_cta_debe uuid;
  v_cta_haber uuid;
  v_cta_aux uuid;
  v_tipo_nota text;
  v_es_cliente boolean;
  v_subtotal numeric(15,2);
  v_iva numeric(15,2);
  v_total numeric(15,2);
  v_prestamo_tipo text;
  v_pago_tipo text;
  v_asiento_prev uuid;
  v_tabla text;
BEGIN
  IF p_tipo_documento IS NULL OR p_id_documento IS NULL THEN
    RAISE EXCEPTION 'tipo_documento e id_documento son obligatorios';
  END IF;

  SELECT id_diario_contable INTO v_id_diario
  FROM public.diario_contable
  WHERE id_empresa = p_id_empresa AND codigo = 'OD' AND estado = true
  LIMIT 1;
  IF v_id_diario IS NULL THEN
    RAISE EXCEPTION 'Diario OD no encontrado para la empresa';
  END IF;

  -- Helper: cuenta defecto
  -- (inline selects below)

  IF p_tipo_documento = 'NOTA' THEN
    SELECT n.id_asiento_contable, n.fecha_nota, n.tipo_nota, n.numero_nota,
           n.subtotal, n.total_impuestos, n.total_nota, n.motivo,
           COALESCE(t.cliente, false)
      INTO v_asiento_prev, v_fecha, v_tipo_nota, v_ref,
           v_subtotal, v_iva, v_total, v_concepto, v_es_cliente
    FROM public.nota_credito n
    INNER JOIN public.tercero t ON t.id_tercero = n.id_tercero
    WHERE n.id_nota_credito = p_id_documento AND n.id_empresa = p_id_empresa;
    IF v_fecha IS NULL THEN
      RAISE EXCEPTION 'Nota no encontrada';
    END IF;
    IF v_asiento_prev IS NOT NULL THEN
      RETURN jsonb_build_object('id_asiento_contable', v_asiento_prev, 'omitido', true);
    END IF;
    v_monto := COALESCE(v_total, 0);
    IF v_monto <= 0 THEN
      RAISE EXCEPTION 'Monto de nota inválido';
    END IF;
    v_iva := COALESCE(v_iva, 0);
    v_subtotal := COALESCE(v_subtotal, v_monto - v_iva);

    IF v_es_cliente THEN
      SELECT id_cuenta_contable INTO v_cta_aux
      FROM public.cuenta_contable_defecto
      WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TERCERO_CLIENTE'
        AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      IF v_tipo_nota = 'CREDITO' THEN
        -- NC cliente: debe ventas (+IVA), haber cliente
        SELECT id_cuenta_contable INTO v_cta_debe
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'PRODUCTO_VENTA_NACIONAL'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
        SELECT id_cuenta_contable INTO v_cta_haber
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'IVA_VENTA'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
        -- cta_aux = cliente (haber principal); usamos v_cta_aux como haber neto
      ELSE
        -- ND cliente: debe cliente, haber ventas (+IVA)
        SELECT id_cuenta_contable INTO v_cta_debe
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TERCERO_CLIENTE'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
        SELECT id_cuenta_contable INTO v_cta_haber
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'PRODUCTO_VENTA_NACIONAL'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
        SELECT id_cuenta_contable INTO v_cta_aux
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'IVA_VENTA'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      END IF;
    ELSE
      SELECT id_cuenta_contable INTO v_cta_aux
      FROM public.cuenta_contable_defecto
      WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TERCERO_PROVEEDOR'
        AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      IF v_tipo_nota = 'CREDITO' THEN
        -- NC proveedor: debe proveedor, haber compras (+IVA)
        SELECT id_cuenta_contable INTO v_cta_debe
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TERCERO_PROVEEDOR'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
        SELECT id_cuenta_contable INTO v_cta_haber
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'PRODUCTO_COMPRA_NACIONAL'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
        SELECT id_cuenta_contable INTO v_cta_aux
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'IVA_COMPRA'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      ELSE
        -- ND proveedor: debe compras (+IVA), haber proveedor
        SELECT id_cuenta_contable INTO v_cta_debe
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'PRODUCTO_COMPRA_NACIONAL'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
        SELECT id_cuenta_contable INTO v_cta_haber
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'IVA_COMPRA'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
        SELECT id_cuenta_contable INTO v_cta_aux
        FROM public.cuenta_contable_defecto
        WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TERCERO_PROVEEDOR'
          AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      END IF;
    END IF;

    IF v_cta_debe IS NULL OR v_cta_haber IS NULL THEN
      RAISE EXCEPTION 'Faltan cuentas contables por defecto para la nota';
    END IF;

    v_anio := EXTRACT(YEAR FROM v_fecha)::int;
    SELECT COUNT(*)::int INTO v_cnt
    FROM public.asiento_contable
    WHERE id_empresa = p_id_empresa AND EXTRACT(YEAR FROM fecha_asiento) = v_anio;
    v_numero := 'OD-' || v_anio::text || '-' || lpad((v_cnt + 1)::text, 6, '0');
    v_id_asiento := gen_random_uuid();
    v_concepto := COALESCE(v_concepto, 'Nota ' || v_tipo_nota || ' ' || COALESCE(v_ref, ''));

    INSERT INTO public.asiento_contable (
      id_asiento_contable, id_empresa, id_diario_contable, numero_asiento,
      fecha_asiento, concepto, referencia, total_debe, total_haber, estado
    ) VALUES (
      v_id_asiento, p_id_empresa, v_id_diario, v_numero,
      v_fecha, v_concepto, COALESCE(v_ref, ''), v_monto, v_monto, 'APROBADO'
    );

    IF v_es_cliente AND v_tipo_nota = 'CREDITO' THEN
      -- Debe ventas (subtotal), debe IVA (si hay), haber cliente (total)
      INSERT INTO public.movimiento_contable (
        id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
      ) VALUES
        (gen_random_uuid(), v_id_asiento, v_cta_debe, v_concepto, v_subtotal, 0, 1);
      IF v_iva > 0 AND v_cta_haber IS NOT NULL THEN
        INSERT INTO public.movimiento_contable (
          id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
        ) VALUES
          (gen_random_uuid(), v_id_asiento, v_cta_haber, v_concepto, v_iva, 0, 2);
      ELSIF v_iva > 0 THEN
        -- sin cuenta IVA: sumar al debe ventas
        UPDATE public.movimiento_contable SET debe = v_monto
        WHERE id_asiento_contable = v_id_asiento AND orden = 1;
      END IF;
      INSERT INTO public.movimiento_contable (
        id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
      ) VALUES
        (gen_random_uuid(), v_id_asiento, v_cta_aux, v_concepto, 0, v_monto, 3);
    ELSIF v_es_cliente AND v_tipo_nota = 'DEBITO' THEN
      INSERT INTO public.movimiento_contable (
        id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
      ) VALUES
        (gen_random_uuid(), v_id_asiento, v_cta_debe, v_concepto, v_monto, 0, 1),
        (gen_random_uuid(), v_id_asiento, v_cta_haber, v_concepto, 0, v_subtotal, 2);
      IF v_iva > 0 AND v_cta_aux IS NOT NULL THEN
        INSERT INTO public.movimiento_contable (
          id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
        ) VALUES
          (gen_random_uuid(), v_id_asiento, v_cta_aux, v_concepto, 0, v_iva, 3);
      ELSIF v_iva > 0 THEN
        UPDATE public.movimiento_contable SET haber = v_monto
        WHERE id_asiento_contable = v_id_asiento AND orden = 2;
      END IF;
    ELSIF (NOT v_es_cliente) AND v_tipo_nota = 'CREDITO' THEN
      INSERT INTO public.movimiento_contable (
        id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
      ) VALUES
        (gen_random_uuid(), v_id_asiento, v_cta_debe, v_concepto, v_monto, 0, 1),
        (gen_random_uuid(), v_id_asiento, v_cta_haber, v_concepto, 0, v_subtotal, 2);
      IF v_iva > 0 AND v_cta_aux IS NOT NULL THEN
        INSERT INTO public.movimiento_contable (
          id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
        ) VALUES
          (gen_random_uuid(), v_id_asiento, v_cta_aux, v_concepto, 0, v_iva, 3);
      ELSIF v_iva > 0 THEN
        UPDATE public.movimiento_contable SET haber = v_monto
        WHERE id_asiento_contable = v_id_asiento AND orden = 2;
      END IF;
    ELSE
      -- ND proveedor
      INSERT INTO public.movimiento_contable (
        id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
      ) VALUES
        (gen_random_uuid(), v_id_asiento, v_cta_debe, v_concepto, v_subtotal, 0, 1);
      IF v_iva > 0 AND v_cta_haber IS NOT NULL THEN
        INSERT INTO public.movimiento_contable (
          id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
        ) VALUES
          (gen_random_uuid(), v_id_asiento, v_cta_haber, v_concepto, v_iva, 0, 2);
      ELSIF v_iva > 0 THEN
        UPDATE public.movimiento_contable SET debe = v_monto
        WHERE id_asiento_contable = v_id_asiento AND orden = 1;
      END IF;
      INSERT INTO public.movimiento_contable (
        id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
      ) VALUES
        (gen_random_uuid(), v_id_asiento, v_cta_aux, v_concepto, 0, v_monto, 3);
    END IF;

    UPDATE public.nota_credito
       SET id_asiento_contable = v_id_asiento, updated_at = now()
     WHERE id_nota_credito = p_id_documento;

  ELSIF p_tipo_documento = 'DONACION' THEN
    SELECT id_asiento_contable, fecha, monto, COALESCE(concepto, 'Donación'), estado
      INTO v_asiento_prev, v_fecha, v_monto, v_concepto, v_ref
    FROM public.donacion
    WHERE id_donacion = p_id_documento AND id_empresa = p_id_empresa;
    IF v_fecha IS NULL THEN RAISE EXCEPTION 'Donación no encontrada'; END IF;
    IF v_asiento_prev IS NOT NULL THEN
      RETURN jsonb_build_object('id_asiento_contable', v_asiento_prev, 'omitido', true);
    END IF;
    IF v_ref IS DISTINCT FROM 'VALIDADA' THEN
      RAISE EXCEPTION 'Solo se contabilizan donaciones VALIDADA';
    END IF;
    SELECT id_cuenta_contable INTO v_cta_debe
    FROM public.cuenta_contable_defecto
    WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TERCERO_CLIENTE'
      AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
    SELECT id_cuenta_contable INTO v_cta_haber
    FROM public.cuenta_contable_defecto
    WHERE id_empresa = p_id_empresa AND tipo_operacion = 'DONACION'
      AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
    IF v_cta_debe IS NULL OR v_cta_haber IS NULL THEN
      RAISE EXCEPTION 'Configure cuentas TERCERO_CLIENTE y DONACION';
    END IF;
    v_tabla := 'donacion';
    v_ref := NULL;

  ELSIF p_tipo_documento IN ('PRESTAMO', 'PRESTAMO_CANCELAR') THEN
    SELECT id_asiento_contable, fecha_inicio, capital, tipo, numero, estado
      INTO v_asiento_prev, v_fecha, v_monto, v_prestamo_tipo, v_ref, v_concepto
    FROM public.prestamo
    WHERE id_prestamo = p_id_documento AND id_empresa = p_id_empresa;
    IF v_fecha IS NULL THEN RAISE EXCEPTION 'Préstamo no encontrado'; END IF;

    IF p_tipo_documento = 'PRESTAMO' THEN
      IF v_asiento_prev IS NOT NULL THEN
        RETURN jsonb_build_object('id_asiento_contable', v_asiento_prev, 'omitido', true);
      END IF;
      SELECT id_cuenta_contable INTO v_cta_debe
      FROM public.cuenta_contable_defecto
      WHERE id_empresa = p_id_empresa AND tipo_operacion = 'PRESTAMO_CAPITAL'
        AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      SELECT id_cuenta_contable INTO v_cta_haber
      FROM public.cuenta_contable_defecto
      WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TRANSITORIA_BANCARIA'
        AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      IF v_prestamo_tipo = 'RECIBIDO' THEN
        -- debe banco, haber capital
        v_cta_aux := v_cta_debe;
        v_cta_debe := v_cta_haber;
        v_cta_haber := v_cta_aux;
      END IF;
      v_concepto := 'Préstamo ' || COALESCE(v_ref, '');
    ELSE
      -- cancelación: asiento inverso al original (si hay asiento previo)
      IF v_asiento_prev IS NULL THEN
        RAISE EXCEPTION 'Préstamo sin asiento previo; no se puede invertir';
      END IF;
      -- crear inverso: swap de cuentas según tipo
      SELECT id_cuenta_contable INTO v_cta_debe
      FROM public.cuenta_contable_defecto
      WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TRANSITORIA_BANCARIA'
        AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      SELECT id_cuenta_contable INTO v_cta_haber
      FROM public.cuenta_contable_defecto
      WHERE id_empresa = p_id_empresa AND tipo_operacion = 'PRESTAMO_CAPITAL'
        AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
      IF v_prestamo_tipo = 'RECIBIDO' THEN
        v_cta_aux := v_cta_debe;
        v_cta_debe := v_cta_haber;
        v_cta_haber := v_cta_aux;
      END IF;
      v_concepto := 'Cancelación préstamo ' || COALESCE(v_ref, '');
      v_fecha := CURRENT_DATE;
      -- no reutilizar id_asiento; se crea uno nuevo
      v_asiento_prev := NULL;
    END IF;
    IF v_cta_debe IS NULL OR v_cta_haber IS NULL THEN
      RAISE EXCEPTION 'Configure cuentas PRESTAMO_CAPITAL y TRANSITORIA_BANCARIA';
    END IF;
    v_tabla := 'prestamo';

  ELSIF p_tipo_documento = 'NOMINA' THEN
    SELECT id_asiento_contable, COALESCE(fecha_pago, CURRENT_DATE), monto_neto,
           'Nómina ' || periodo, estado
      INTO v_asiento_prev, v_fecha, v_monto, v_concepto, v_ref
    FROM public.nomina_salario
    WHERE id_nomina = p_id_documento AND id_empresa = p_id_empresa;
    IF v_fecha IS NULL THEN RAISE EXCEPTION 'Nómina no encontrada'; END IF;
    IF v_asiento_prev IS NOT NULL THEN
      RETURN jsonb_build_object('id_asiento_contable', v_asiento_prev, 'omitido', true);
    END IF;
    IF v_ref IS DISTINCT FROM 'VALIDADA' THEN
      RAISE EXCEPTION 'Solo se contabilizan nóminas VALIDADA';
    END IF;
    SELECT id_cuenta_contable INTO v_cta_debe
    FROM public.cuenta_contable_defecto
    WHERE id_empresa = p_id_empresa AND tipo_operacion = 'NOMINA_GASTO'
      AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
    SELECT id_cuenta_contable INTO v_cta_haber
    FROM public.cuenta_contable_defecto
    WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TERCERO_USUARIO'
      AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
    IF v_cta_debe IS NULL OR v_cta_haber IS NULL THEN
      RAISE EXCEPTION 'Configure cuentas NOMINA_GASTO y TERCERO_USUARIO';
    END IF;
    v_tabla := 'nomina_salario';

  ELSIF p_tipo_documento = 'PAGO_VARIO' THEN
    SELECT id_asiento_contable, fecha, monto, tipo, COALESCE(concepto, 'Pago vario ' || numero), estado
      INTO v_asiento_prev, v_fecha, v_monto, v_pago_tipo, v_concepto, v_ref
    FROM public.pago_vario
    WHERE id_pago_vario = p_id_documento AND id_empresa = p_id_empresa;
    IF v_fecha IS NULL THEN RAISE EXCEPTION 'Pago vario no encontrado'; END IF;
    IF v_asiento_prev IS NOT NULL THEN
      RETURN jsonb_build_object('id_asiento_contable', v_asiento_prev, 'omitido', true);
    END IF;
    IF v_ref IS DISTINCT FROM 'VALIDADA' THEN
      RAISE EXCEPTION 'Solo se contabilizan pagos varios VALIDADA';
    END IF;
    SELECT id_cuenta_contable INTO v_cta_debe
    FROM public.cuenta_contable_defecto
    WHERE id_empresa = p_id_empresa AND tipo_operacion = 'TRANSITORIA_BANCARIA'
      AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
    SELECT id_cuenta_contable INTO v_cta_haber
    FROM public.cuenta_contable_defecto
    WHERE id_empresa = p_id_empresa AND tipo_operacion = 'FONDOS_SIN_ASIGNAR'
      AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
    IF v_pago_tipo = 'EGRESO' THEN
      v_cta_aux := v_cta_debe;
      v_cta_debe := v_cta_haber;
      v_cta_haber := v_cta_aux;
    END IF;
    IF v_cta_debe IS NULL OR v_cta_haber IS NULL THEN
      RAISE EXCEPTION 'Configure cuentas TRANSITORIA_BANCARIA y FONDOS_SIN_ASIGNAR';
    END IF;
    v_tabla := 'pago_vario';

  ELSIF p_tipo_documento = 'IMPUESTO' THEN
    SELECT id_asiento_contable,
           make_date(split_part(periodo, '-', 1)::int, split_part(periodo, '-', 2)::int, 1),
           monto, 'Impuesto ' || codigo || ' ' || periodo, estado
      INTO v_asiento_prev, v_fecha, v_monto, v_concepto, v_ref
    FROM public.impuesto_especial
    WHERE id_impuesto_especial = p_id_documento AND id_empresa = p_id_empresa;
    IF v_fecha IS NULL THEN RAISE EXCEPTION 'Impuesto especial no encontrado'; END IF;
    IF v_asiento_prev IS NOT NULL THEN
      RETURN jsonb_build_object('id_asiento_contable', v_asiento_prev, 'omitido', true);
    END IF;
    IF v_ref IS DISTINCT FROM 'VALIDADA' THEN
      RAISE EXCEPTION 'Solo se contabilizan impuestos VALIDADA';
    END IF;
    SELECT id_cuenta_contable INTO v_cta_debe
    FROM public.cuenta_contable_defecto
    WHERE id_empresa = p_id_empresa AND tipo_operacion = 'IMPUESTO_ESPECIAL'
      AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
    SELECT id_cuenta_contable INTO v_cta_haber
    FROM public.cuenta_contable_defecto
    WHERE id_empresa = p_id_empresa AND tipo_operacion = 'IVA_PAGO'
      AND estado = true AND id_cuenta_contable IS NOT NULL LIMIT 1;
    IF v_cta_debe IS NULL OR v_cta_haber IS NULL THEN
      RAISE EXCEPTION 'Configure cuentas IMPUESTO_ESPECIAL e IVA_PAGO';
    END IF;
    v_tabla := 'impuesto_especial';

  ELSE
    RAISE EXCEPTION 'tipo_documento no soportado: %', p_tipo_documento;
  END IF;

  -- Crear asiento simple (2 líneas) para tipos que no son NOTA
  IF p_tipo_documento <> 'NOTA' THEN
    IF COALESCE(v_monto, 0) <= 0 THEN
      RAISE EXCEPTION 'Monto inválido';
    END IF;
    v_anio := EXTRACT(YEAR FROM v_fecha)::int;
    SELECT COUNT(*)::int INTO v_cnt
    FROM public.asiento_contable
    WHERE id_empresa = p_id_empresa AND EXTRACT(YEAR FROM fecha_asiento) = v_anio;
    v_numero := 'OD-' || v_anio::text || '-' || lpad((v_cnt + 1)::text, 6, '0');
    v_id_asiento := gen_random_uuid();

    INSERT INTO public.asiento_contable (
      id_asiento_contable, id_empresa, id_diario_contable, numero_asiento,
      fecha_asiento, concepto, referencia, total_debe, total_haber, estado
    ) VALUES (
      v_id_asiento, p_id_empresa, v_id_diario, v_numero,
      v_fecha, v_concepto, COALESCE(v_ref, ''), v_monto, v_monto, 'APROBADO'
    );
    INSERT INTO public.movimiento_contable (
      id_movimiento_contable, id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden
    ) VALUES
      (gen_random_uuid(), v_id_asiento, v_cta_debe, v_concepto, v_monto, 0, 1),
      (gen_random_uuid(), v_id_asiento, v_cta_haber, v_concepto, 0, v_monto, 2);

    IF v_tabla = 'donacion' THEN
      UPDATE public.donacion SET id_asiento_contable = v_id_asiento, updated_at = now()
       WHERE id_donacion = p_id_documento;
    ELSIF v_tabla = 'prestamo' THEN
      UPDATE public.prestamo SET id_asiento_contable = v_id_asiento, updated_at = now()
       WHERE id_prestamo = p_id_documento;
    ELSIF v_tabla = 'nomina_salario' THEN
      UPDATE public.nomina_salario SET id_asiento_contable = v_id_asiento, updated_at = now()
       WHERE id_nomina = p_id_documento;
    ELSIF v_tabla = 'pago_vario' THEN
      UPDATE public.pago_vario SET id_asiento_contable = v_id_asiento, updated_at = now()
       WHERE id_pago_vario = p_id_documento;
    ELSIF v_tabla = 'impuesto_especial' THEN
      UPDATE public.impuesto_especial SET id_asiento_contable = v_id_asiento, updated_at = now()
       WHERE id_impuesto_especial = p_id_documento;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'id_asiento_contable', v_id_asiento,
    'numero_asiento', v_numero,
    'tipo_documento', p_tipo_documento,
    'id_documento', p_id_documento
  );
END;
$$;

-- ---------------------------------------------------------------------------
-- 4) Conciliación bancaria (SP)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.sp_banco_conciliar(
  p_id_empresa uuid,
  p_id_cuenta_bancaria uuid,
  p_id_periodo_contable uuid,
  p_saldo_banco numeric,
  p_ids_movimientos uuid[],
  p_id_usuario uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
  v_saldo_libro numeric(15,2) := 0;
  v_diff numeric(15,2);
  v_estado text;
  v_fecha_ini date;
  v_fecha_fin date;
BEGIN
  IF p_id_cuenta_bancaria IS NULL OR p_id_periodo_contable IS NULL THEN
    RAISE EXCEPTION 'Cuenta y periodo son obligatorios';
  END IF;

  SELECT fecha_inicio, fecha_fin INTO v_fecha_ini, v_fecha_fin
  FROM public.periodo_contable
  WHERE id_periodo_contable = p_id_periodo_contable AND id_empresa = p_id_empresa;
  IF v_fecha_ini IS NULL THEN
    RAISE EXCEPTION 'Periodo contable no encontrado';
  END IF;

  SELECT COALESCE(SUM(
    CASE
      WHEN upper(COALESCE(tipo_movimiento, '')) IN ('INGRESO', 'DEPOSITO', 'ABONO', 'CREDITO') THEN monto
      WHEN upper(COALESCE(tipo_movimiento, '')) IN ('EGRESO', 'RETIRO', 'CARGO', 'DEBITO') THEN -monto
      WHEN monto >= 0 THEN monto
      ELSE monto
    END
  ), 0) INTO v_saldo_libro
  FROM public.movimiento_bancario
  WHERE id_empresa = p_id_empresa
    AND id_cuenta_bancaria = p_id_cuenta_bancaria
    AND id_movimiento_bancario = ANY(p_ids_movimientos);

  v_diff := COALESCE(p_saldo_banco, 0) - v_saldo_libro;
  v_estado := CASE WHEN abs(v_diff) < 0.005 THEN 'CONCILIADA' ELSE 'PENDIENTE' END;

  INSERT INTO public.conciliacion_bancaria (
    id_empresa, id_cuenta_bancaria, id_periodo_contable,
    saldo_libro, saldo_banco, diferencia, estado,
    fecha_conciliacion, id_usuario_conciliacion, updated_at
  ) VALUES (
    p_id_empresa, p_id_cuenta_bancaria, p_id_periodo_contable,
    v_saldo_libro, COALESCE(p_saldo_banco, 0), v_diff, v_estado,
    CURRENT_DATE, p_id_usuario, now()
  )
  ON CONFLICT (id_cuenta_bancaria, id_periodo_contable) DO UPDATE
    SET saldo_libro = EXCLUDED.saldo_libro,
        saldo_banco = EXCLUDED.saldo_banco,
        diferencia = EXCLUDED.diferencia,
        estado = EXCLUDED.estado,
        fecha_conciliacion = EXCLUDED.fecha_conciliacion,
        id_usuario_conciliacion = EXCLUDED.id_usuario_conciliacion,
        updated_at = now()
  RETURNING id_conciliacion_bancaria INTO v_id;

  -- Soltar marcas previas de esta conciliación
  UPDATE public.movimiento_bancario
     SET conciliado = false, id_conciliacion_bancaria = NULL
   WHERE id_conciliacion_bancaria = v_id;

  UPDATE public.movimiento_bancario
     SET conciliado = true, id_conciliacion_bancaria = v_id
   WHERE id_empresa = p_id_empresa
     AND id_cuenta_bancaria = p_id_cuenta_bancaria
     AND id_movimiento_bancario = ANY(p_ids_movimientos);

  RETURN jsonb_build_object(
    'id_conciliacion_bancaria', v_id,
    'saldo_libro', v_saldo_libro,
    'saldo_banco', COALESCE(p_saldo_banco, 0),
    'diferencia', v_diff,
    'estado', v_estado
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_banco_conciliar_reabrir(
  p_id_empresa uuid,
  p_id_conciliacion uuid
) RETURNS jsonb
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.movimiento_bancario
     SET conciliado = false, id_conciliacion_bancaria = NULL
   WHERE id_conciliacion_bancaria = p_id_conciliacion
     AND id_empresa = p_id_empresa;

  UPDATE public.conciliacion_bancaria
     SET estado = 'PENDIENTE', updated_at = now()
   WHERE id_conciliacion_bancaria = p_id_conciliacion
     AND id_empresa = p_id_empresa;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Conciliación no encontrada';
  END IF;

  RETURN jsonb_build_object('id_conciliacion_bancaria', p_id_conciliacion, 'estado', 'PENDIENTE');
END;
$$;

-- ---------------------------------------------------------------------------
-- 5) Remesas de cobros
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.remesa (
  id_remesa uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_empresa uuid NOT NULL,
  id_cuenta_bancaria uuid NOT NULL,
  numero varchar(50) NOT NULL,
  fecha date NOT NULL DEFAULT CURRENT_DATE,
  total numeric(15,2) NOT NULL DEFAULT 0,
  estado varchar(20) NOT NULL DEFAULT 'BORRADOR',
  created_by uuid,
  created_at timestamp NOT NULL DEFAULT now(),
  updated_at timestamp NOT NULL DEFAULT now(),
  CONSTRAINT remesa_estado_chk CHECK (estado IN ('BORRADOR', 'DEPOSITADA', 'ANULADA')),
  CONSTRAINT remesa_numero_uk UNIQUE (id_empresa, numero)
);

CREATE INDEX IF NOT EXISTS ix_remesa_empresa ON public.remesa (id_empresa, fecha DESC);

CREATE TABLE IF NOT EXISTS public.remesa_pago (
  id_remesa_pago uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_remesa uuid NOT NULL REFERENCES public.remesa(id_remesa) ON DELETE CASCADE,
  id_pago uuid NOT NULL,
  created_at timestamp NOT NULL DEFAULT now(),
  CONSTRAINT remesa_pago_uk UNIQUE (id_remesa, id_pago)
);

CREATE INDEX IF NOT EXISTS ix_remesa_pago_pago ON public.remesa_pago (id_pago);

CREATE OR REPLACE FUNCTION public.sp_banco_remesa_crear(
  p_id_empresa uuid,
  p_id_cuenta_bancaria uuid,
  p_fecha date,
  p_created_by uuid
) RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
  v_numero text;
  v_anio text;
  v_n int;
BEGIN
  IF p_id_cuenta_bancaria IS NULL THEN
    RAISE EXCEPTION 'Cuenta bancaria obligatoria';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.cuenta_bancaria
    WHERE id_cuenta_bancaria = p_id_cuenta_bancaria AND id_empresa = p_id_empresa
  ) THEN
    RAISE EXCEPTION 'Cuenta bancaria no pertenece a la empresa';
  END IF;

  v_anio := to_char(COALESCE(p_fecha, CURRENT_DATE), 'YYYY');
  SELECT COUNT(*) INTO v_n
  FROM public.remesa
  WHERE id_empresa = p_id_empresa AND numero LIKE 'RM-' || v_anio || '-%';
  v_numero := 'RM-' || v_anio || '-' || lpad((COALESCE(v_n, 0) + 1)::text, 6, '0');

  INSERT INTO public.remesa (
    id_empresa, id_cuenta_bancaria, numero, fecha, total, estado, created_by
  ) VALUES (
    p_id_empresa, p_id_cuenta_bancaria, v_numero, COALESCE(p_fecha, CURRENT_DATE),
    0, 'BORRADOR', p_created_by
  ) RETURNING id_remesa INTO v_id;

  RETURN jsonb_build_object('id_remesa', v_id, 'numero', v_numero, 'estado', 'BORRADOR');
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_banco_remesa_agregar_pago(
  p_id_empresa uuid,
  p_id_remesa uuid,
  p_id_pago uuid
) RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_estado text;
  v_monto numeric(15,2);
  v_tipo text;
BEGIN
  SELECT estado INTO v_estado
  FROM public.remesa
  WHERE id_remesa = p_id_remesa AND id_empresa = p_id_empresa;
  IF v_estado IS NULL THEN RAISE EXCEPTION 'Remesa no encontrada'; END IF;
  IF v_estado <> 'BORRADOR' THEN RAISE EXCEPTION 'Solo se agregan pagos a remesas en borrador'; END IF;

  SELECT monto, tipo_pago INTO v_monto, v_tipo
  FROM public.pago
  WHERE id_pago = p_id_pago AND id_empresa = p_id_empresa;
  IF v_monto IS NULL THEN RAISE EXCEPTION 'Pago no encontrado'; END IF;
  IF upper(COALESCE(v_tipo, '')) <> 'COBRO' THEN
    RAISE EXCEPTION 'Solo se pueden agregar cobros de cliente a la remesa';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.remesa_pago rp
    INNER JOIN public.remesa r ON r.id_remesa = rp.id_remesa
    WHERE rp.id_pago = p_id_pago
      AND r.estado = 'DEPOSITADA'
  ) THEN
    RAISE EXCEPTION 'El pago ya está en una remesa depositada';
  END IF;

  INSERT INTO public.remesa_pago (id_remesa, id_pago)
  VALUES (p_id_remesa, p_id_pago)
  ON CONFLICT (id_remesa, id_pago) DO NOTHING;

  UPDATE public.remesa r
     SET total = (
       SELECT COALESCE(SUM(p.monto), 0)
       FROM public.remesa_pago rp
       INNER JOIN public.pago p ON p.id_pago = rp.id_pago
       WHERE rp.id_remesa = r.id_remesa
     ),
         updated_at = now()
   WHERE r.id_remesa = p_id_remesa;

  RETURN jsonb_build_object('id_remesa', p_id_remesa, 'id_pago', p_id_pago);
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_banco_remesa_depositar(
  p_id_empresa uuid,
  p_id_remesa uuid
) RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_rec RECORD;
  v_id_mov uuid;
  v_saldo numeric(15,2);
BEGIN
  SELECT * INTO v_rec
  FROM public.remesa
  WHERE id_remesa = p_id_remesa AND id_empresa = p_id_empresa;
  IF NOT FOUND THEN RAISE EXCEPTION 'Remesa no encontrada'; END IF;
  IF v_rec.estado <> 'BORRADOR' THEN RAISE EXCEPTION 'Solo se depositan remesas en borrador'; END IF;
  IF COALESCE(v_rec.total, 0) <= 0 THEN RAISE EXCEPTION 'La remesa no tiene pagos'; END IF;

  SELECT saldo_actual INTO v_saldo
  FROM public.cuenta_bancaria
  WHERE id_cuenta_bancaria = v_rec.id_cuenta_bancaria AND id_empresa = p_id_empresa;
  IF v_saldo IS NULL THEN RAISE EXCEPTION 'Cuenta bancaria no encontrada'; END IF;

  v_id_mov := gen_random_uuid();
  INSERT INTO public.movimiento_bancario (
    id_movimiento_bancario, id_empresa, id_cuenta_bancaria, fecha_movimiento,
    numero_documento, concepto, tipo_movimiento, monto, saldo_anterior, saldo_nuevo, conciliado
  ) VALUES (
    v_id_mov, p_id_empresa, v_rec.id_cuenta_bancaria, v_rec.fecha,
    v_rec.numero, 'Depósito remesa ' || v_rec.numero, 'INGRESO',
    v_rec.total, v_saldo, v_saldo + v_rec.total, false
  );

  UPDATE public.cuenta_bancaria
     SET saldo_actual = v_saldo + v_rec.total, updated_at = now()
   WHERE id_cuenta_bancaria = v_rec.id_cuenta_bancaria;

  UPDATE public.remesa
     SET estado = 'DEPOSITADA', updated_at = now()
   WHERE id_remesa = p_id_remesa;

  RETURN jsonb_build_object(
    'id_remesa', p_id_remesa,
    'estado', 'DEPOSITADA',
    'id_movimiento_bancario', v_id_mov,
    'total', v_rec.total
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_banco_remesa_anular(
  p_id_empresa uuid,
  p_id_remesa uuid
) RETURNS jsonb
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.remesa
     SET estado = 'ANULADA', updated_at = now()
   WHERE id_remesa = p_id_remesa
     AND id_empresa = p_id_empresa
     AND estado = 'BORRADOR';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Remesa no encontrada o no está en borrador';
  END IF;
  RETURN jsonb_build_object('id_remesa', p_id_remesa, 'estado', 'ANULADA');
END;
$$;

-- ---------------------------------------------------------------------------
-- 6) Menú Banco/Cajas: conciliación y remesas
-- ---------------------------------------------------------------------------
INSERT INTO public.menu_item (id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado)
SELECT gen_random_uuid(), ms.id_seccion, NULL, 'Conciliación bancaria', 'bi bi-check2-square',
       '/banco-cajas/conciliacion', true, 20, true
FROM public.menu_seccion ms
WHERE ms.nombre = 'Bancos/Cajas'
  AND NOT EXISTS (
    SELECT 1 FROM public.menu_item mi
    WHERE mi.id_seccion = ms.id_seccion AND mi.ruta = '/banco-cajas/conciliacion'
  )
LIMIT 1;

INSERT INTO public.menu_item (id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado)
SELECT gen_random_uuid(), ms.id_seccion, NULL, 'Remesas', 'bi bi-collection',
       '/banco-cajas/remesas', true, 21, true
FROM public.menu_seccion ms
WHERE ms.nombre = 'Bancos/Cajas'
  AND NOT EXISTS (
    SELECT 1 FROM public.menu_item mi
    WHERE mi.id_seccion = ms.id_seccion AND mi.ruta = '/banco-cajas/remesas'
  )
LIMIT 1;

INSERT INTO public.perfil_menu_permiso (id_perfil, id_item, permitido)
SELECT p.id_perfil, i.id_item, true
FROM public.perfil p
JOIN public.menu_item i ON i.ruta IN ('/banco-cajas/conciliacion', '/banco-cajas/remesas')
WHERE LOWER(p.nombre) LIKE '%admin%'
ON CONFLICT (id_perfil, id_item) DO UPDATE
  SET permitido = EXCLUDED.permitido;
