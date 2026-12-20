-- Fase 4: informes de acumulación, control de integridad y cierre auditable.
BEGIN;
CREATE INDEX IF NOT EXISTS ix_contab_asiento_empresa_fecha_estado ON public.asiento_contable(id_empresa,fecha_asiento,estado);
CREATE INDEX IF NOT EXISTS ix_contab_mov_asiento_cuenta ON public.movimiento_contable(id_asiento_contable,id_cuenta_contable);
CREATE TABLE IF NOT EXISTS public.contab_cierre_periodo_auditoria (
  id_empresa uuid NOT NULL,
  id_periodo uuid NOT NULL,
  usuario uuid NOT NULL,
  cerrado_en timestamptz NOT NULL DEFAULT now(),
  control jsonb NOT NULL,
  PRIMARY KEY(id_empresa,id_periodo)
);
CREATE TABLE IF NOT EXISTS public.contab_cierre_ejercicio (
  id_empresa uuid NOT NULL,
  anio integer NOT NULL,
  id_periodo uuid NOT NULL,
  id_asiento uuid,
  id_cuenta_resultado uuid NOT NULL,
  id_diario uuid NOT NULL,
  resultado numeric NOT NULL,
  usuario uuid NOT NULL,
  creado_en timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(id_empresa,anio),
  FOREIGN KEY(id_empresa,id_asiento) REFERENCES public.asiento_contable(id_empresa,id_asiento_contable)
);
REVOKE ALL ON public.contab_cierre_periodo_auditoria,public.contab_cierre_ejercicio FROM PUBLIC;

CREATE OR REPLACE FUNCTION public.fn_contab_validar_rango(p_desde date,p_hasta date)
RETURNS void LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  IF p_desde IS NULL OR p_hasta IS NULL OR NOT isfinite(p_desde) OR NOT isfinite(p_hasta) OR p_desde>p_hasta THEN
    RAISE EXCEPTION 'Rango contable inválido'; END IF;
END;
$$;

-- Mantiene el contrato anterior y ofrece saldo inicial/final exactos en una consulta separada.
CREATE OR REPLACE FUNCTION public.balance_comprobacion_detallado(p_empresa uuid,p_desde date,p_hasta date)
RETURNS TABLE(cuenta_id uuid,codigo varchar,nombre varchar,tipo varchar,naturaleza varchar,
  total_debe numeric,total_haber numeric,saldo numeric,saldo_inicial numeric,saldo_final numeric)
LANGUAGE plpgsql STABLE AS $$
BEGIN
  PERFORM public.fn_contab_validar_rango(p_desde,p_hasta);
  RETURN QUERY
  WITH base AS (
    SELECT c.id_cuenta_contable,c.codigo,c.nombre,c.tipo_cuenta,
      CASE WHEN c.tipo_cuenta IN ('ACTIVO','GASTO','COSTO') THEN 1 ELSE -1 END signo,
      coalesce(sum(m.debe-m.haber) FILTER(WHERE a.fecha_asiento<p_desde),0) apertura,
      coalesce(sum(m.debe) FILTER(WHERE a.fecha_asiento>=p_desde),0) debe,
      coalesce(sum(m.haber) FILTER(WHERE a.fecha_asiento>=p_desde),0) haber
    FROM public.asiento_contable a JOIN public.movimiento_contable m USING(id_asiento_contable)
      JOIN public.cuenta_contable c USING(id_cuenta_contable) JOIN public.plan_contable p USING(id_plan_contable)
    WHERE a.id_empresa=p_empresa AND a.estado IN ('APROBADO','REVERSED') AND a.fecha_asiento<=p_hasta
      AND p.id_empresa IN (p_empresa,'a0000000-0000-4000-8000-000000000001'::uuid)
    GROUP BY c.id_cuenta_contable,c.codigo,c.nombre,c.tipo_cuenta
  )
  SELECT b.id_cuenta_contable,b.codigo,b.nombre,b.tipo_cuenta,
    (CASE WHEN b.signo=1 THEN 'DEUDORA' ELSE 'ACREEDORA' END)::varchar,
    b.debe,b.haber,b.signo*(b.debe-b.haber),b.signo*b.apertura,
    b.signo*(b.apertura+b.debe-b.haber)
  FROM base b WHERE b.apertura<>0 OR b.debe<>0 OR b.haber<>0 ORDER BY b.codigo,b.id_cuenta_contable;
END;
$$;

CREATE OR REPLACE FUNCTION public.estado_resultados(p_empresa_id uuid,p_fecha_desde date,p_fecha_hasta date)
RETURNS TABLE(tipo_cuenta varchar,total numeric,resultado numeric) LANGUAGE plpgsql STABLE AS $$
DECLARE v_i numeric; v_g numeric; v_c numeric;
BEGIN
  PERFORM public.fn_contab_validar_rango(p_fecha_desde,p_fecha_hasta);
  SELECT coalesce(sum(m.haber-m.debe) FILTER(WHERE c.tipo_cuenta='INGRESO'),0),
    coalesce(sum(m.debe-m.haber) FILTER(WHERE c.tipo_cuenta='GASTO'),0),
    coalesce(sum(m.debe-m.haber) FILTER(WHERE c.tipo_cuenta='COSTO'),0)
  INTO v_i,v_g,v_c
  FROM public.asiento_contable a JOIN public.movimiento_contable m USING(id_asiento_contable)
    JOIN public.cuenta_contable c USING(id_cuenta_contable) JOIN public.plan_contable p USING(id_plan_contable)
  WHERE a.id_empresa=p_empresa_id AND a.estado IN ('APROBADO','REVERSED') AND a.fecha_asiento BETWEEN p_fecha_desde AND p_fecha_hasta
    AND p.id_empresa IN (p_empresa_id,'a0000000-0000-4000-8000-000000000001'::uuid)
    -- El asiento técnico anual no altera el rendimiento del ejercicio que presenta el informe.
    AND NOT EXISTS(SELECT 1 FROM public.contab_cierre_ejercicio x WHERE x.id_empresa=a.id_empresa AND x.id_asiento=a.id_asiento_contable);
  RETURN QUERY VALUES ('INGRESO'::varchar,v_i,NULL::numeric),('COSTO'::varchar,v_c,NULL::numeric),
    ('GASTO'::varchar,v_g,NULL::numeric),('RESULTADO'::varchar,v_i-v_c-v_g,v_i-v_c-v_g);
END;
$$;

CREATE OR REPLACE FUNCTION public.balance_general_saldos(p_empresa_id uuid,p_fecha_corte date)
RETURNS TABLE(tipo_cuenta varchar,saldo numeric) LANGUAGE plpgsql STABLE AS $$
DECLARE v_a numeric; v_p numeric; v_pt numeric; v_r numeric; v_otro numeric;
BEGIN
  PERFORM public.fn_contab_validar_rango(p_fecha_corte,p_fecha_corte);
  SELECT coalesce(sum(m.debe-m.haber) FILTER(WHERE c.tipo_cuenta='ACTIVO'),0),
    coalesce(sum(m.haber-m.debe) FILTER(WHERE c.tipo_cuenta='PASIVO'),0),
    coalesce(sum(m.haber-m.debe) FILTER(WHERE c.tipo_cuenta='PATRIMONIO'),0),
    coalesce(sum(m.haber-m.debe) FILTER(WHERE c.tipo_cuenta IN ('INGRESO','GASTO','COSTO')),0),
    coalesce(sum(m.debe-m.haber) FILTER(WHERE c.tipo_cuenta NOT IN ('ACTIVO','PASIVO','PATRIMONIO','INGRESO','GASTO','COSTO') OR c.tipo_cuenta IS NULL),0)
  INTO v_a,v_p,v_pt,v_r,v_otro
  FROM public.asiento_contable a JOIN public.movimiento_contable m USING(id_asiento_contable)
    JOIN public.cuenta_contable c USING(id_cuenta_contable) JOIN public.plan_contable p USING(id_plan_contable)
  WHERE a.id_empresa=p_empresa_id AND a.estado IN ('APROBADO','REVERSED') AND a.fecha_asiento<=p_fecha_corte
    AND p.id_empresa IN (p_empresa_id,'a0000000-0000-4000-8000-000000000001'::uuid);
  RETURN QUERY VALUES ('ACTIVO'::varchar,v_a),('PASIVO'::varchar,v_p),('PATRIMONIO'::varchar,v_pt),
    ('RESULTADOS_NO_CERRADOS'::varchar,v_r),('OTRAS_CUENTAS_NETO'::varchar,v_otro),
    ('DIFERENCIA_ACTIVO_PASIVO_PATRIMONIO'::varchar,v_a-v_p-v_pt-v_r);
END;
$$;

CREATE OR REPLACE FUNCTION public.libro_mayor(p_empresa_id uuid,p_cuenta_id uuid,p_fecha_desde date,p_fecha_hasta date)
RETURNS TABLE(asiento_id uuid,numero varchar,fecha date,concepto text,debe numeric,haber numeric,saldo_acum numeric)
LANGUAGE plpgsql STABLE AS $$
BEGIN
  PERFORM public.fn_contab_validar_rango(p_fecha_desde,p_fecha_hasta);
  RETURN QUERY WITH base AS (
    SELECT a.id_asiento_contable AS aid,a.numero_asiento,a.fecha_asiento,m.concepto,m.debe,m.haber,m.orden,m.id_movimiento_contable,
      sum(CASE WHEN c.tipo_cuenta IN ('ACTIVO','GASTO','COSTO') THEN m.debe-m.haber ELSE m.haber-m.debe END)
        OVER(ORDER BY a.fecha_asiento,a.numero_asiento,m.orden,m.id_movimiento_contable ROWS UNBOUNDED PRECEDING) AS saldo
    FROM public.asiento_contable a JOIN public.movimiento_contable m USING(id_asiento_contable)
      JOIN public.cuenta_contable c USING(id_cuenta_contable) JOIN public.plan_contable p USING(id_plan_contable)
    WHERE a.id_empresa=p_empresa_id AND m.id_cuenta_contable=p_cuenta_id AND a.estado IN ('APROBADO','REVERSED')
      AND a.fecha_asiento<=p_fecha_hasta AND p.id_empresa IN (p_empresa_id,'a0000000-0000-4000-8000-000000000001'::uuid)
  )
  SELECT b.aid,b.numero_asiento,b.fecha_asiento,b.concepto,b.debe,b.haber,b.saldo
  FROM base b WHERE b.fecha_asiento>=p_fecha_desde ORDER BY b.fecha_asiento,b.numero_asiento,b.orden,b.id_movimiento_contable;
END;
$$;

-- Control del rango: no confiar únicamente en encabezados ni en que la cola esté vacía.
CREATE OR REPLACE FUNCTION public.fn_contab_control_rango(p_empresa uuid,p_ini date,p_fin date)
RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v_borradores bigint; v_invalidos bigint; v_eventos bigint; v_fuentes bigint; v_dif numeric;
  v_debe numeric; v_haber numeric; v_otras bigint;
BEGIN
  PERFORM public.fn_contab_validar_rango(p_ini,p_fin);
  SELECT count(*) INTO v_borradores FROM public.asiento_contable WHERE id_empresa=p_empresa
    AND fecha_asiento BETWEEN p_ini AND p_fin AND estado='BORRADOR';
  SELECT count(*) INTO v_invalidos FROM public.asiento_contable a
  LEFT JOIN LATERAL (
    SELECT count(*) n,coalesce(sum(m.debe),0) d,coalesce(sum(m.haber),0) h,
      count(*) FILTER(WHERE m.debe IS NULL OR m.haber IS NULL OR m.debe<0 OR m.haber<0 OR (m.debe=0)=(m.haber=0)
        OR m.debe::text IN ('NaN','Infinity','-Infinity') OR m.haber::text IN ('NaN','Infinity','-Infinity')
        OR p.id_empresa IS NULL OR p.id_empresa NOT IN (p_empresa,'a0000000-0000-4000-8000-000000000001'::uuid)) errores
    FROM public.movimiento_contable m LEFT JOIN public.cuenta_contable c USING(id_cuenta_contable)
      LEFT JOIN public.plan_contable p USING(id_plan_contable) WHERE m.id_asiento_contable=a.id_asiento_contable
  ) l ON true
  WHERE a.id_empresa=p_empresa AND a.fecha_asiento BETWEEN p_ini AND p_fin AND a.estado IN ('APROBADO','REVERSED')
    AND (l.n<2 OR l.d<>l.h OR l.d<=0 OR l.d IS DISTINCT FROM a.total_debe OR l.h IS DISTINCT FROM a.total_haber OR l.errores>0
      OR (a.estado='REVERSED' AND NOT EXISTS(SELECT 1 FROM public.asiento_contable r WHERE r.id_empresa=p_empresa AND r.id_asiento_contable=a.reversed_entry_id)));
  SELECT count(*) INTO v_eventos FROM public.contab_evento_outbox o
    WHERE o.id_empresa=p_empresa AND o.fecha_desde<=p_fin AND o.fecha_hasta>=p_ini
      AND NOT EXISTS(SELECT 1 FROM public.contab_evento_inbox i WHERE i.id_empresa=o.id_empresa AND i.id_evento=o.id_evento);
  -- Incluye fuentes históricas sin outbox y vínculos inexistentes/ajenos.
  SELECT count(*) INTO v_fuentes FROM (
    SELECT f.id_factura FROM public.factura f WHERE f.id_empresa=p_empresa AND f.fecha_factura BETWEEN p_ini AND p_fin
      AND f.estado NOT IN ('BORRADOR','ANULADA') AND f.tipo_factura <> 'plantilla'
      AND (NOT EXISTS(SELECT 1 FROM public.factura_linea l WHERE l.id_factura=f.id_factura) OR EXISTS(
        SELECT 1 FROM public.factura_linea l LEFT JOIN public.asiento_contable a
          ON a.id_asiento_contable=l.id_asiento_contable AND a.id_empresa=p_empresa AND a.estado IN ('APROBADO','REVERSED')
        WHERE l.id_factura=f.id_factura AND (NOT coalesce(l.transferido,false) OR a.id_asiento_contable IS NULL)))
    UNION ALL SELECT p.id_pago FROM public.pago p WHERE p.id_empresa=p_empresa AND p.fecha_pago BETWEEN p_ini AND p_fin AND p.estado='VALIDADA'
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=p.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
    UNION ALL SELECT n.id_nota_credito FROM public.nota_credito n WHERE n.id_empresa=p_empresa AND n.fecha_nota BETWEEN p_ini AND p_fin AND n.estado='VALIDADA'
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=n.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
    UNION ALL SELECT b.id_movimiento_bancario FROM public.movimiento_bancario b WHERE b.id_empresa=p_empresa AND b.fecha_movimiento BETWEEN p_ini AND p_fin
      AND b.id_movimiento_reversado IS NULL AND lower(b.tipo_movimiento)<>'reversa'
      AND NOT EXISTS(SELECT 1 FROM public.movimiento_bancario r WHERE r.id_empresa=p_empresa AND r.id_movimiento_reversado=b.id_movimiento_bancario)
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=b.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
    UNION ALL SELECT m.id_movimiento_inventario FROM public.movimiento_inventario m WHERE m.id_empresa=p_empresa AND m.fecha_movimiento BETWEEN p_ini AND p_fin
      AND m.estado AND m.tipo_movimiento IN ('AJUSTE_POSITIVO','AJUSTE_NEGATIVO') AND m.costo_total<>0
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=m.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
    UNION ALL SELECT d.id_donacion FROM public.donacion d WHERE d.id_empresa=p_empresa AND d.fecha BETWEEN p_ini AND p_fin AND d.estado='VALIDADA'
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=d.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
    UNION ALL SELECT p.id_prestamo FROM public.prestamo p WHERE p.id_empresa=p_empresa AND p.fecha_inicio BETWEEN p_ini AND p_fin
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=p.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
    UNION ALL SELECT p.id_prestamo FROM public.prestamo p WHERE p.id_empresa=p_empresa AND p.updated_at::date BETWEEN p_ini AND p_fin AND p.estado='CANCELADO'
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=p.id_asiento_contable AND a.estado='REVERSED' AND a.reversed_entry_id IS NOT NULL)
    UNION ALL SELECT n.id_nomina FROM public.nomina_salario n WHERE n.id_empresa=p_empresa AND n.fecha_pago BETWEEN p_ini AND p_fin AND n.estado='VALIDADA'
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=n.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
    UNION ALL SELECT v.id_pago_vario FROM public.pago_vario v WHERE v.id_empresa=p_empresa AND v.fecha BETWEEN p_ini AND p_fin AND v.estado='VALIDADA'
      AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=v.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
    UNION ALL SELECT i.id_impuesto_especial FROM public.impuesto_especial i WHERE i.id_empresa=p_empresa AND i.periodo BETWEEN to_char(p_ini,'YYYY-MM') AND to_char(p_fin,'YYYY-MM')
      AND i.estado='VALIDADA' AND NOT EXISTS(SELECT 1 FROM public.asiento_contable a WHERE a.id_empresa=p_empresa AND a.id_asiento_contable=i.id_asiento_contable AND a.estado IN ('APROBADO','REVERSED'))
  ) pendientes;
  SELECT coalesce(sum(x.total_debe),0),coalesce(sum(x.total_haber),0) INTO v_debe,v_haber FROM public.balance_comprobacion_detallado(p_empresa,p_ini,p_fin) x;
  SELECT saldo INTO v_dif FROM public.balance_general_saldos(p_empresa,p_fin) WHERE tipo_cuenta='DIFERENCIA_ACTIVO_PASIVO_PATRIMONIO';
  SELECT count(*) INTO v_otras FROM public.balance_comprobacion_detallado(p_empresa,p_ini,p_fin)
     WHERE (tipo IS NULL OR tipo NOT IN ('ACTIVO','PASIVO','PATRIMONIO','INGRESO','GASTO','COSTO')) AND saldo_final<>0;
  RETURN jsonb_build_object('apto',v_borradores=0 AND v_invalidos=0 AND v_eventos=0 AND v_fuentes=0 AND v_debe=v_haber AND v_dif=0 AND v_otras=0,
    'borradores',v_borradores,'asientos_invalidos',v_invalidos,'eventos_pendientes',v_eventos,'fuentes_pendientes',v_fuentes,
    'total_debe',v_debe::text,'total_haber',v_haber::text,'diferencia_balance',v_dif::text,'otras_cuentas',v_otras);
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_contab_preflight_cierre(p_empresa uuid,p_periodo uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE p record;
BEGIN
  SELECT * INTO p FROM public.periodo_contable WHERE id_empresa=p_empresa AND id_periodo_contable=p_periodo;
  IF NOT FOUND THEN RAISE EXCEPTION 'Periodo no encontrado'; END IF;
  RETURN public.fn_contab_control_rango(p_empresa,p.fecha_inicio,p.fecha_fin)||jsonb_build_object('estado',p.estado,'id_periodo',p_periodo);
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_contab_cerrar_periodo(p_empresa uuid,p_periodo uuid,p_usuario uuid)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE p record; v_control jsonb;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  IF p_usuario IS NULL THEN RAISE EXCEPTION 'Usuario de cierre requerido'; END IF;
  SELECT * INTO p FROM public.periodo_contable WHERE id_empresa=p_empresa AND id_periodo_contable=p_periodo FOR UPDATE;
  IF NOT FOUND OR p.estado<>'ABIERTO' THEN RAISE EXCEPTION 'Periodo abierto no encontrado'; END IF;
  v_control:=public.fn_contab_control_rango(p_empresa,p.fecha_inicio,p.fecha_fin);
  IF NOT (v_control->>'apto')::boolean THEN RAISE EXCEPTION 'Cierre bloqueado: %',v_control; END IF;
  INSERT INTO public.contab_cierre_periodo_auditoria(id_empresa,id_periodo,usuario,control) VALUES(p_empresa,p_periodo,p_usuario,v_control);
  UPDATE public.periodo_contable SET estado='CERRADO',fecha_cierre=now(),id_usuario_cierre=p_usuario,updated_at=now()
    WHERE id_empresa=p_empresa AND id_periodo_contable=p_periodo;
  RETURN p_periodo;
END;
$$;

-- Cierre fiscal explícito de año calendario, nunca implícito en un cierre mensual.
-- La empresa elige un diario y una cuenta de patrimonio válidos (no se presupone catálogo fiscal).
CREATE OR REPLACE FUNCTION public.sp_contab_cerrar_ejercicio(p_empresa uuid,p_anio integer,p_diario uuid,p_cuenta_resultado uuid,p_usuario uuid)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ini date; v_fin date; v_cursor date; v_periodo uuid; r record; v_lineas jsonb:='[]'; v_resultado numeric:=0; v_asiento uuid; v_control jsonb; v_concepto text;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  IF p_anio NOT BETWEEN 1900 AND 9999 OR p_usuario IS NULL THEN RAISE EXCEPTION 'Ejercicio o usuario inválido'; END IF;
  IF EXISTS(SELECT 1 FROM public.contab_cierre_ejercicio WHERE id_empresa=p_empresa AND anio=p_anio) THEN
    RAISE EXCEPTION 'Ejercicio ya cerrado'; END IF;
  v_ini:=make_date(p_anio,1,1); v_fin:=make_date(p_anio,12,31); v_cursor:=v_ini;
  FOR r IN SELECT * FROM public.periodo_contable WHERE id_empresa=p_empresa AND fecha_inicio<=v_fin AND fecha_fin>=v_ini
    ORDER BY fecha_inicio,id_periodo_contable FOR UPDATE
  LOOP
    IF r.fecha_inicio<>v_cursor OR r.fecha_fin>v_fin OR r.fecha_fin<r.fecha_inicio THEN RAISE EXCEPTION 'Ejercicio con periodos solapados o incompletos'; END IF;
    IF r.fecha_fin=v_fin THEN
      IF r.estado<>'ABIERTO' THEN RAISE EXCEPTION 'Último periodo debe estar abierto para asiento de cierre'; END IF;
      v_periodo:=r.id_periodo_contable;
    ELSIF r.estado<>'CERRADO' THEN RAISE EXCEPTION 'Cierre primero los periodos anteriores'; END IF;
    v_cursor:=r.fecha_fin+1;
  END LOOP;
  IF v_periodo IS NULL OR v_cursor<>v_fin+1 THEN RAISE EXCEPTION 'Ejercicio sin periodos completos'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.cuenta_contable c JOIN public.plan_contable p USING(id_plan_contable)
      WHERE c.id_cuenta_contable=p_cuenta_resultado AND p.id_empresa=p_empresa AND c.tipo_cuenta='PATRIMONIO'
        AND public.fn_contab_cuenta_operativa(p_empresa,p_cuenta_resultado)) THEN
    RAISE EXCEPTION 'Cuenta de resultado debe ser patrimonio operativo de la empresa'; END IF;
  IF NOT public.fn_contab_diario_propio(p_empresa,p_diario) THEN RAISE EXCEPTION 'Diario de cierre inválido'; END IF;
  v_control:=public.fn_contab_control_rango(p_empresa,v_ini,v_fin);
  IF NOT (v_control->>'apto')::boolean THEN RAISE EXCEPTION 'Ejercicio no apto: %',v_control; END IF;
  v_concepto:='Cierre de resultados del ejercicio '||p_anio;
  FOR r IN SELECT m.id_cuenta_contable,sum(m.debe-m.haber) neto FROM public.movimiento_contable m
    JOIN public.asiento_contable a USING(id_asiento_contable) JOIN public.cuenta_contable c USING(id_cuenta_contable)
    WHERE a.id_empresa=p_empresa AND a.estado IN ('APROBADO','REVERSED') AND a.fecha_asiento BETWEEN v_ini AND v_fin
      AND c.tipo_cuenta IN ('INGRESO','GASTO','COSTO') GROUP BY m.id_cuenta_contable HAVING sum(m.debe-m.haber)<>0
    ORDER BY m.id_cuenta_contable
  LOOP
    v_resultado:=v_resultado-r.neto;
    v_lineas:=v_lineas||jsonb_build_array(public.fn_contab_linea(r.id_cuenta_contable,greatest(-r.neto,0),greatest(r.neto,0),v_concepto));
  END LOOP;
  IF v_resultado<>0 THEN
    v_lineas:=v_lineas||jsonb_build_array(public.fn_contab_linea(p_cuenta_resultado,greatest(-v_resultado,0),greatest(v_resultado,0),v_concepto));
  END IF;
  IF jsonb_array_length(v_lineas)>0 THEN
    v_asiento:=public.sp_contab_crear_asiento(p_empresa,p_diario,v_fin,v_concepto,'CIERRE-'||p_anio,v_lineas,'APROBADO',p_usuario,'CIERRE_EJERCICIO',v_periodo);
  END IF;
  INSERT INTO public.contab_cierre_ejercicio(id_empresa,anio,id_periodo,id_asiento,id_cuenta_resultado,id_diario,resultado,usuario)
    VALUES(p_empresa,p_anio,v_periodo,v_asiento,p_cuenta_resultado,p_diario,v_resultado,p_usuario);
  PERFORM public.sp_contab_cerrar_periodo(p_empresa,v_periodo,p_usuario);
  RETURN jsonb_build_object('id_periodo',v_periodo,'id_asiento_contable',v_asiento,'resultado',v_resultado::text,'anio',p_anio);
END;
$$;
-- Los escritores de movimientos directos también participan del bloqueo de cierre.
CREATE OR REPLACE FUNCTION public.fn_contab_proteger_fecha_origen()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP='UPDATE' THEN
    IF NEW.fecha_movimiento IS NOT DISTINCT FROM OLD.fecha_movimiento AND NEW.id_empresa IS NOT DISTINCT FROM OLD.id_empresa
      AND NEW.tipo_movimiento IS NOT DISTINCT FROM OLD.tipo_movimiento THEN RETURN NEW; END IF;
    IF NEW.id_empresa IS DISTINCT FROM OLD.id_empresa THEN RAISE EXCEPTION 'No se cambia empresa del movimiento'; END IF;
  END IF;
  IF TG_TABLE_NAME='movimiento_inventario' AND NEW.tipo_movimiento NOT IN ('AJUSTE_POSITIVO','AJUSTE_NEGATIVO') THEN
    IF TG_OP='INSERT' THEN RETURN NEW; END IF;
    IF OLD.tipo_movimiento NOT IN ('AJUSTE_POSITIVO','AJUSTE_NEGATIVO') THEN RETURN NEW; END IF;
  END IF;
  PERFORM public.fn_contab_bloquear_empresa(NEW.id_empresa);
  IF TG_OP='UPDATE' THEN
    IF EXISTS(SELECT 1 FROM public.periodo_contable WHERE id_empresa=OLD.id_empresa AND estado='CERRADO'
      AND OLD.fecha_movimiento BETWEEN fecha_inicio AND fecha_fin) THEN
      RAISE EXCEPTION 'No puede modificar la fecha o tipo de un movimiento de periodo cerrado';
    END IF;
  END IF;
  IF EXISTS(SELECT 1 FROM public.periodo_contable WHERE id_empresa=NEW.id_empresa AND estado='CERRADO'
      AND NEW.fecha_movimiento BETWEEN fecha_inicio AND fecha_fin) THEN
    RAISE EXCEPTION 'Fecha de movimiento pertenece a periodo cerrado'; END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS tr_contab_fecha_banco ON public.movimiento_bancario;
CREATE TRIGGER tr_contab_fecha_banco BEFORE INSERT OR UPDATE OF fecha_movimiento,id_empresa,tipo_movimiento
  ON public.movimiento_bancario FOR EACH ROW EXECUTE FUNCTION public.fn_contab_proteger_fecha_origen();
DROP TRIGGER IF EXISTS tr_contab_fecha_inventario ON public.movimiento_inventario;
CREATE TRIGGER tr_contab_fecha_inventario BEFORE INSERT OR UPDATE OF fecha_movimiento,id_empresa,tipo_movimiento
  ON public.movimiento_inventario FOR EACH ROW EXECUTE FUNCTION public.fn_contab_proteger_fecha_origen();

-- El cierre fiscal es una operación administrativa SQL: no se expone al gateway.
REVOKE EXECUTE ON FUNCTION public.sp_contab_cerrar_periodo(uuid,uuid,uuid) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.sp_contab_cerrar_ejercicio(uuid,integer,uuid,uuid,uuid) FROM PUBLIC;
COMMIT;
