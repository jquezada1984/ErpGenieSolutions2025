-- Fase 1: contabilización integral de facturas y vinculación multiempresa.
-- Ejecutar después de 12_transferencia_contable.sql. No altera asientos históricos.
BEGIN;

CREATE OR REPLACE FUNCTION public.fn_contab_diario_propio(p_empresa uuid, p_diario uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM public.diario_contable WHERE id_empresa = p_empresa AND id_diario_contable = p_diario AND estado);
$$;

CREATE OR REPLACE FUNCTION public.fn_contab_plan_propio(p_empresa uuid, p_plan uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM public.plan_contable WHERE id_empresa = p_empresa AND id_plan_contable = p_plan);
$$;

CREATE OR REPLACE FUNCTION public.fn_contab_cuenta_operativa(p_empresa uuid, p_cuenta uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.cuenta_contable c
    JOIN public.plan_contable p ON p.id_plan_contable = c.id_plan_contable
    WHERE c.id_cuenta_contable = p_cuenta AND p.id_empresa = p_empresa
      AND c.estado AND p.estado AND COALESCE(c.permite_movimientos, true)
  );
$$;

CREATE OR REPLACE FUNCTION public.fn_contab_numero_asiento(p_empresa uuid, p_prefijo text, p_fecha date)
RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  v_n bigint;
  v_numero text;
  v_base text := p_prefijo || '-' || extract(year FROM p_fecha)::int || '-';
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(p_empresa::text || ':' || extract(year FROM p_fecha)::int, 0));
  SELECT count(*)+1 INTO v_n FROM public.asiento_contable
    WHERE id_empresa = p_empresa AND extract(year FROM fecha_asiento) = extract(year FROM p_fecha);
  LOOP
    v_numero := v_base || lpad(v_n::text, greatest(6, length(v_n::text)), '0');
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.asiento_contable WHERE id_empresa = p_empresa AND numero_asiento = v_numero);
    v_n := v_n + 1;
  END LOOP;
  RETURN v_numero;
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_contab_vincular_lineas(p_empresa uuid, p_ids uuid[], p_cuenta uuid)
RETURNS integer LANGUAGE plpgsql AS $$
DECLARE
  v_count integer;
BEGIN
  IF NOT public.fn_contab_cuenta_operativa(p_empresa, p_cuenta) THEN
    RAISE EXCEPTION 'Cuenta no operativa de la empresa';
  END IF;
  -- Serializa vinculación con registro de la misma factura.
  PERFORM f.id_factura FROM public.factura f
  WHERE f.id_empresa = p_empresa AND EXISTS (
    SELECT 1 FROM public.factura_linea l WHERE l.id_factura = f.id_factura AND l.id_factura_linea = ANY(p_ids)
  ) ORDER BY f.id_factura FOR UPDATE;
  UPDATE public.factura_linea l SET
    id_cuenta_contable = p_cuenta, id_cuenta_sugerida = p_cuenta, vinculado = true
  FROM public.factura f
  WHERE l.id_factura = f.id_factura AND f.id_empresa = p_empresa
    AND f.estado NOT IN ('BORRADOR', 'ANULADA')
    AND NOT COALESCE(l.transferido, false)
    AND l.id_factura_linea = ANY(p_ids);
  GET DIAGNOSTICS v_count = ROW_COUNT;
  IF v_count <> (SELECT count(DISTINCT id) FROM unnest(p_ids) AS u(id)) THEN
    RAISE EXCEPTION 'Una o más líneas no disponibles para la empresa';
  END IF;
  RETURN v_count;
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_contab_registrar_facturas(
  p_empresa uuid, p_cliente boolean, p_desde date, p_hasta date,
  p_diario text, p_factura uuid DEFAULT NULL
) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE
  f record;
  l record;
  v_diario uuid;
  v_tercero uuid;
  v_iva uuid;
  v_asiento uuid;
  v_tipo_iva text := CASE WHEN p_cliente THEN 'IVA_VENTA' ELSE 'IVA_COMPRA' END;
  v_numero text;
  v_concepto text;
  v_orden integer;
  v_count integer := 0;
  v_base numeric;
  v_impuesto numeric;
  v_total numeric;
  v_lineas integer;
  v_transferidas integer;
BEGIN
  IF p_empresa IS NULL OR p_desde IS NULL OR p_hasta IS NULL OR p_desde > p_hasta
     OR p_cliente IS NULL OR p_diario IS DISTINCT FROM (CASE WHEN p_cliente THEN 'VT' ELSE 'AC' END) THEN
    RAISE EXCEPTION 'Parámetros de contabilización inválidos';
  END IF;
  SELECT id_diario_contable INTO v_diario FROM public.diario_contable
    WHERE id_empresa = p_empresa AND codigo = p_diario AND estado;
  IF v_diario IS NULL THEN RAISE EXCEPTION 'Diario de la empresa no configurado'; END IF;

  FOR f IN
    SELECT fac.* FROM public.factura fac
    JOIN public.tercero t ON t.id_tercero = fac.id_tercero AND t.id_empresa = fac.id_empresa
    WHERE fac.id_empresa = p_empresa
      AND (CASE WHEN p_cliente THEN t.cliente ELSE t.proveedor END)
      AND fac.estado NOT IN ('BORRADOR', 'ANULADA')
      AND fac.fecha_factura BETWEEN p_desde AND p_hasta
      AND (p_factura IS NULL OR fac.id_factura = p_factura)
      AND (p_factura IS NOT NULL OR EXISTS (
        SELECT 1 FROM public.factura_linea fl WHERE fl.id_factura = fac.id_factura
          AND fl.vinculado AND NOT COALESCE(fl.transferido, false)
      ))
    ORDER BY fac.id_factura FOR UPDATE OF fac
  LOOP
    SELECT count(*), count(*) FILTER (WHERE COALESCE(fl.transferido, false)),
           COALESCE(sum(fl.subtotal), 0),
           COALESCE(sum(round(fl.subtotal * COALESCE(fl.tasa_iva, 0) / 100, 2)), 0)
    INTO v_lineas, v_transferidas, v_base, v_impuesto
    FROM public.factura_linea fl WHERE fl.id_factura = f.id_factura;
    IF v_lineas > 0 AND v_transferidas = v_lineas THEN CONTINUE; END IF;
    IF v_transferidas > 0 OR f.id_asiento_contable IS NOT NULL THEN
      RAISE EXCEPTION 'Factura parcialmente contabilizada: requiere conciliación manual';
    END IF;
    IF f.tipo_factura NOT IN ('estandar', 'anticipo') THEN
      RAISE EXCEPTION 'Tipo de factura requiere tratamiento contable específico';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.periodo_contable pc WHERE pc.id_empresa = p_empresa
      AND pc.estado = 'ABIERTO' AND f.fecha_factura BETWEEN pc.fecha_inicio AND pc.fecha_fin) THEN
      RAISE EXCEPTION 'No hay periodo contable abierto';
    END IF;
    v_total := v_base + v_impuesto;
    IF v_lineas = 0 OR v_total <= 0 OR f.subtotal IS DISTINCT FROM v_base
       OR COALESCE(f.total_impuestos, 0) IS DISTINCT FROM v_impuesto
       OR f.total_factura IS DISTINCT FROM v_total THEN
      RAISE EXCEPTION 'Totales o desglose de impuestos inconsistentes; revise la factura antes de contabilizar';
    END IF;
    SELECT cd.id_cuenta_contable INTO v_tercero FROM public.cuenta_contable_defecto cd
      WHERE cd.id_empresa = p_empresa AND cd.estado AND cd.tipo_operacion =
        CASE WHEN p_cliente THEN 'TERCERO_CLIENTE' ELSE 'TERCERO_PROVEEDOR' END;
    IF NOT public.fn_contab_cuenta_operativa(p_empresa, v_tercero) THEN
      RAISE EXCEPTION 'Cuenta de tercero no operativa de la empresa';
    END IF;
    v_asiento := gen_random_uuid();
    v_numero := public.fn_contab_numero_asiento(p_empresa, p_diario, f.fecha_factura);
    v_concepto := 'Factura ' || COALESCE(f.numero_factura, f.id_factura::text);
    INSERT INTO public.asiento_contable(id_asiento_contable, id_empresa, id_diario_contable,
      numero_asiento, fecha_asiento, concepto, referencia, total_debe, total_haber, estado)
    VALUES (v_asiento, p_empresa, v_diario, v_numero, f.fecha_factura, v_concepto,
      f.numero_factura, v_total, v_total, 'APROBADO');
    INSERT INTO public.movimiento_contable(id_asiento_contable, id_cuenta_contable, concepto, debe, haber, orden)
    VALUES (v_asiento, v_tercero, v_concepto, CASE WHEN p_cliente THEN v_total ELSE 0 END,
      CASE WHEN p_cliente THEN 0 ELSE v_total END, 1);
    v_orden := 1;

    FOR l IN SELECT fl.*, round(fl.subtotal * COALESCE(fl.tasa_iva, 0) / 100, 2) AS importe_iva
       FROM public.factura_linea fl WHERE fl.id_factura = f.id_factura ORDER BY fl.orden, fl.id_factura_linea FOR UPDATE
    LOOP
      IF NOT COALESCE(l.vinculado,false) OR l.subtotal < 0 OR COALESCE(l.tasa_iva,0) < 0
         OR NOT public.fn_contab_cuenta_operativa(p_empresa, l.id_cuenta_contable) THEN
        RAISE EXCEPTION 'Línea sin cuenta contable válida, o importe inválido';
      END IF;
      IF l.subtotal > 0 THEN
        v_orden := v_orden + 1;
        INSERT INTO public.movimiento_contable(id_asiento_contable,id_cuenta_contable,concepto,debe,haber,orden)
        VALUES (v_asiento,l.id_cuenta_contable,l.descripcion,CASE WHEN p_cliente THEN 0 ELSE l.subtotal END,
          CASE WHEN p_cliente THEN l.subtotal ELSE 0 END,v_orden);
      END IF;
      IF l.importe_iva > 0 THEN
        SELECT ci.id_cuenta_contable INTO v_iva FROM public.cuenta_iva ci
          WHERE ci.id_empresa = p_empresa AND ci.estado AND ci.tipo_iva = v_tipo_iva
            AND ci.porcentaje = l.tasa_iva;
        IF v_iva IS NULL THEN
          SELECT cd.id_cuenta_contable INTO v_iva FROM public.cuenta_contable_defecto cd
            WHERE cd.id_empresa = p_empresa AND cd.estado AND cd.tipo_operacion = v_tipo_iva;
        END IF;
        IF NOT public.fn_contab_cuenta_operativa(p_empresa, v_iva) THEN
          RAISE EXCEPTION 'Cuenta de IVA no operativa de la empresa';
        END IF;
        v_orden := v_orden + 1;
        INSERT INTO public.movimiento_contable(id_asiento_contable,id_cuenta_contable,concepto,debe,haber,orden)
        VALUES (v_asiento,v_iva,'IVA ' || l.tasa_iva || '%',CASE WHEN p_cliente THEN 0 ELSE l.importe_iva END,
          CASE WHEN p_cliente THEN l.importe_iva ELSE 0 END,v_orden);
      END IF;
    END LOOP;

    UPDATE public.factura_linea SET transferido = true, id_asiento_contable = v_asiento
      WHERE id_factura = f.id_factura;
    UPDATE public.factura SET id_asiento_contable = v_asiento
      WHERE id_factura = f.id_factura AND id_empresa = p_empresa;
    v_count := v_count + 1;
  END LOOP;
  RETURN v_count;
END;
$$;

COMMIT;
