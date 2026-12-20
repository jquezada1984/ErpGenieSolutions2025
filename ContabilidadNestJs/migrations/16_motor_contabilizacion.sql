-- Fase 2. Motor único de escritura contable (después de 14 y 15).
-- No recalcula ni re-numera asientos históricos. El llamador controla COMMIT/ROLLBACK.
BEGIN;

CREATE TABLE IF NOT EXISTS public.contab_motor_secuencia (
  id_empresa uuid NOT NULL,
  anio integer NOT NULL,
  ultimo bigint NOT NULL CHECK (ultimo >= 0),
  PRIMARY KEY (id_empresa, anio)
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_contab_motor_asiento_empresa_id
  ON public.asiento_contable(id_empresa, id_asiento_contable);
CREATE TABLE IF NOT EXISTS public.contab_motor_origen (
  id_empresa uuid NOT NULL,
  tipo_origen text NOT NULL,
  id_origen uuid NOT NULL,
  id_asiento_contable uuid NOT NULL,
  solicitud jsonb NOT NULL,
  creado_en timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (id_empresa, tipo_origen, id_origen),
  UNIQUE (id_empresa, id_asiento_contable),
  FOREIGN KEY (id_empresa, id_asiento_contable)
    REFERENCES public.asiento_contable(id_empresa, id_asiento_contable)
);

-- Un orden de bloqueo compartido por adaptadores, aprobación, reversión y cierre.
-- Una empresa no bloquea otra. El lock se libera automáticamente al cerrar la transacción.
CREATE OR REPLACE FUNCTION public.fn_contab_bloquear_empresa(p_empresa uuid)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_empresa IS NULL THEN RAISE EXCEPTION 'Empresa requerida'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('contab-motor:' || p_empresa::text, 0));
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_contab_numero_asiento(p_empresa uuid, p_prefijo text, p_fecha date)
RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  v_anio integer;
  v_seed bigint;
  v_n bigint;
  v_numero text;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  IF p_fecha IS NULL OR NOT isfinite(p_fecha) OR p_prefijo IS NULL OR btrim(p_prefijo) = '' THEN
    RAISE EXCEPTION 'Fecha y prefijo requeridos';
  END IF;
  v_anio := extract(year FROM p_fecha)::integer;
  -- Solo inicializa una vez por empresa/año. Respeta el máximo legado,
  -- incluso si se eliminaron borradores o hubo saltos en la numeración.
  IF NOT EXISTS (SELECT 1 FROM public.contab_motor_secuencia WHERE id_empresa = p_empresa AND anio = v_anio) THEN
    SELECT greatest(count(*), coalesce(max(
      CASE WHEN numero_asiento ~ ('-' || v_anio || '-[0-9]{1,18}$')
      THEN substring(numero_asiento FROM ('-' || v_anio || '-([0-9]{1,18})$'))::bigint END
    ),0)) INTO v_seed
    FROM public.asiento_contable WHERE id_empresa = p_empresa AND extract(year FROM fecha_asiento) = v_anio;
    INSERT INTO public.contab_motor_secuencia(id_empresa, anio, ultimo)
      VALUES (p_empresa, v_anio, v_seed) ON CONFLICT DO NOTHING;
  END IF;
  LOOP
    UPDATE public.contab_motor_secuencia SET ultimo = ultimo + 1
      WHERE id_empresa = p_empresa AND anio = v_anio RETURNING ultimo INTO v_n;
    v_numero := p_prefijo || '-' || v_anio || '-' || lpad(v_n::text, greatest(6,length(v_n::text)), '0');
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.asiento_contable WHERE id_empresa = p_empresa AND numero_asiento = v_numero);
  END LOOP;
  RETURN v_numero;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_contab_periodo_abierto(p_empresa uuid, p_fecha date)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE r record; v_id uuid; v_n integer := 0;
BEGIN
  IF p_fecha IS NULL OR NOT isfinite(p_fecha) THEN RAISE EXCEPTION 'Fecha contable inválida'; END IF;
  FOR r IN SELECT id_periodo_contable, estado FROM public.periodo_contable
    WHERE id_empresa = p_empresa AND p_fecha BETWEEN fecha_inicio AND fecha_fin
    ORDER BY id_periodo_contable FOR SHARE
  LOOP
    v_n := v_n + 1;
    IF r.estado = 'ABIERTO' THEN v_id := r.id_periodo_contable; END IF;
  END LOOP;
  IF v_n <> 1 OR v_id IS NULL THEN RAISE EXCEPTION 'Se requiere exactamente un periodo contable abierto'; END IF;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_contab_diario(p_empresa uuid, p_codigo text)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v_id uuid; v_count integer;
BEGIN
  SELECT count(*), min(id_diario_contable::text)::uuid INTO v_count,v_id
    FROM public.diario_contable WHERE id_empresa=p_empresa AND codigo=p_codigo AND estado;
  IF v_count<>1 THEN RAISE EXCEPTION 'Diario % no configurado de forma única',p_codigo; END IF;
  RETURN v_id;
END;
$$;

-- Catálogo de reglas existente: no se inventan cuentas ni se toma una configuración ambigua.
CREATE OR REPLACE FUNCTION public.fn_contab_cuenta_regla(p_empresa uuid, p_tipo text, p_requerida boolean DEFAULT true)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v_id uuid; v_count integer;
BEGIN
  SELECT count(*), min(id_cuenta_contable::text)::uuid INTO v_count,v_id
    FROM public.cuenta_contable_defecto WHERE id_empresa=p_empresa AND tipo_operacion=p_tipo
      AND estado AND id_cuenta_contable IS NOT NULL;
  IF v_count>1 OR (v_count=0 AND p_requerida) THEN
    RAISE EXCEPTION 'Regla contable % no configurada de forma única',p_tipo;
  END IF;
  IF v_id IS NOT NULL AND NOT public.fn_contab_cuenta_operativa(p_empresa,v_id) THEN
    RAISE EXCEPTION 'Regla contable % usa cuenta no operativa de la empresa',p_tipo;
  END IF;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_contab_linea(p_cuenta uuid,p_debe numeric,p_haber numeric,p_concepto text)
RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('id_cuenta_contable',p_cuenta,'debe',p_debe,'haber',p_haber,'concepto',p_concepto);
$$;

-- Una sola validación para todas las fuentes; también se usa antes de aprobar borradores.
CREATE OR REPLACE FUNCTION public.fn_contab_validar_lineas(p_empresa uuid,p_lineas jsonb,p_historicas boolean DEFAULT false)
RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE r record; v_d numeric:=0; v_h numeric:=0; v_cuentas integer;
BEGIN
  IF p_lineas IS NULL OR jsonb_typeof(p_lineas)<>'array' THEN RAISE EXCEPTION 'Movimientos requeridos'; END IF;
  IF jsonb_array_length(p_lineas)<2 THEN RAISE EXCEPTION 'Se requieren al menos dos movimientos'; END IF;
  FOR r IN SELECT * FROM jsonb_to_recordset(p_lineas) AS l(id_cuenta_contable uuid,debe numeric,haber numeric,concepto text)
  LOOP
    IF r.id_cuenta_contable IS NULL OR r.debe IS NULL OR r.haber IS NULL
      OR r.concepto IS NULL OR btrim(r.concepto)=''
      OR r.debe::text IN ('NaN','Infinity','-Infinity') OR r.haber::text IN ('NaN','Infinity','-Infinity')
      OR r.debe<0 OR r.haber<0 OR (r.debe=0)=(r.haber=0)
      OR round(r.debe,2)<>r.debe OR round(r.haber,2)<>r.haber THEN
      RAISE EXCEPTION 'Movimiento inválido: indique un importe positivo de un solo lado y dos decimales como máximo';
    END IF;
    v_d:=v_d+r.debe; v_h:=v_h+r.haber;
  END LOOP;
  -- Bloquea las cuentas y planes utilizados frente a cambios de configuración.
  FOR r IN SELECT DISTINCT l.id_cuenta_contable FROM jsonb_to_recordset(p_lineas) AS l(id_cuenta_contable uuid)
           ORDER BY l.id_cuenta_contable
  LOOP
    PERFORM 1 FROM public.cuenta_contable c JOIN public.plan_contable p USING(id_plan_contable)
      WHERE c.id_cuenta_contable=r.id_cuenta_contable AND p.id_empresa=p_empresa
      AND (p_historicas OR (c.estado AND p.estado AND coalesce(c.permite_movimientos,true))) FOR SHARE OF c,p;
    IF NOT FOUND THEN RAISE EXCEPTION 'Cuenta no operativa de la empresa'; END IF;
  END LOOP;
  SELECT count(DISTINCT l.id_cuenta_contable) INTO v_cuentas FROM jsonb_to_recordset(p_lineas) l(id_cuenta_contable uuid);
  IF v_d<>v_h OR v_d<=0 OR v_d>=10000000000000 OR v_cuentas<2 THEN
    RAISE EXCEPTION 'Asiento descuadrado, sin importe o sin contrapartida distinta';
  END IF;
  RETURN v_d;
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_contab_crear_asiento(
  p_empresa uuid,p_diario uuid,p_fecha date,p_concepto text,p_referencia text,p_lineas jsonb,
  p_estado text DEFAULT 'APROBADO',p_usuario uuid DEFAULT NULL,p_tipo_origen text DEFAULT NULL,p_id_origen uuid DEFAULT NULL
) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_id uuid; v_codigo text; v_numero text; v_total numeric; v_solicitud jsonb; v_previa jsonb;
  v_historicas boolean:=false; v_original public.asiento_contable%ROWTYPE; v_inversas jsonb;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  IF p_estado IS NULL OR p_estado NOT IN ('BORRADOR','APROBADO') OR p_concepto IS NULL OR btrim(p_concepto)=''
     OR (p_tipo_origen IS NULL)<>(p_id_origen IS NULL)
     OR (p_tipo_origen IS NOT NULL AND btrim(p_tipo_origen)='') THEN RAISE EXCEPTION 'Parámetros de asiento inválidos'; END IF;
  v_solicitud:=jsonb_build_object('diario',p_diario,'fecha',p_fecha,'concepto',p_concepto,'referencia',p_referencia,
                                 'lineas',p_lineas,'estado',p_estado);
  IF p_id_origen IS NOT NULL THEN
    SELECT id_asiento_contable,solicitud INTO v_id,v_previa FROM public.contab_motor_origen
      WHERE id_empresa=p_empresa AND tipo_origen=p_tipo_origen AND id_origen=p_id_origen;
    IF FOUND THEN
      IF v_previa IS DISTINCT FROM v_solicitud THEN RAISE EXCEPTION 'Origen ya contabilizado con datos diferentes'; END IF;
      RETURN v_id;
    END IF;
  END IF;
  PERFORM public.fn_contab_periodo_abierto(p_empresa,p_fecha);
  SELECT codigo INTO v_codigo FROM public.diario_contable
    WHERE id_empresa=p_empresa AND id_diario_contable=p_diario AND estado FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Diario no operativo de la empresa'; END IF;

  IF p_tipo_origen='REVERSO' THEN
    -- Solo permite cuentas históricas cuando las líneas son EXACTAMENTE el inverso original.
    SELECT * INTO v_original FROM public.asiento_contable WHERE id_empresa=p_empresa AND id_asiento_contable=p_id_origen
      AND estado='APROBADO' AND reversed_entry_id IS NULL FOR UPDATE;
    IF NOT FOUND OR p_estado<>'APROBADO' OR v_original.id_diario_contable<>p_diario THEN RAISE EXCEPTION 'Asiento original no reversable'; END IF;
    SELECT jsonb_agg(public.fn_contab_linea(id_cuenta_contable,haber,debe,concepto) ORDER BY orden,id_movimiento_contable)
      INTO v_inversas FROM public.movimiento_contable WHERE id_asiento_contable=p_id_origen;
    IF p_lineas IS DISTINCT FROM v_inversas THEN RAISE EXCEPTION 'Reverso no coincide con el asiento original'; END IF;
    v_historicas:=true;
  END IF;
  v_total:=public.fn_contab_validar_lineas(p_empresa,p_lineas,v_historicas);
  IF v_historicas AND (v_original.total_debe<>v_total OR v_original.total_haber<>v_total) THEN
    RAISE EXCEPTION 'Totales históricos inconsistentes';
  END IF;
  v_numero:=public.fn_contab_numero_asiento(p_empresa,v_codigo,p_fecha);
  INSERT INTO public.asiento_contable(id_empresa,id_diario_contable,numero_asiento,fecha_asiento,concepto,referencia,
    total_debe,total_haber,estado,id_usuario_creacion,id_usuario_aprobacion,fecha_aprobacion)
  VALUES(p_empresa,p_diario,v_numero,p_fecha,p_concepto,p_referencia,v_total,v_total,p_estado,p_usuario,
    CASE WHEN p_estado='APROBADO' THEN p_usuario END,CASE WHEN p_estado='APROBADO' THEN now() END)
  RETURNING id_asiento_contable INTO v_id;
  INSERT INTO public.movimiento_contable(id_asiento_contable,id_cuenta_contable,concepto,debe,haber,orden)
    SELECT v_id,(l.val->>'id_cuenta_contable')::uuid,l.val->>'concepto',(l.val->>'debe')::numeric,(l.val->>'haber')::numeric,l.orden
    FROM jsonb_array_elements(p_lineas) WITH ORDINALITY l(val,orden);
  IF p_id_origen IS NOT NULL THEN
    INSERT INTO public.contab_motor_origen(id_empresa,tipo_origen,id_origen,id_asiento_contable,solicitud)
      VALUES(p_empresa,p_tipo_origen,p_id_origen,v_id,v_solicitud);
  END IF;
  IF v_historicas THEN
    UPDATE public.asiento_contable SET estado='REVERSED',reversed_entry_id=v_id,updated_at=now()
      WHERE id_empresa=p_empresa AND id_asiento_contable=p_id_origen;
  END IF;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_contab_aprobar_asiento(p_empresa uuid,p_asiento uuid,p_usuario uuid)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a record; v_lineas jsonb; v_total numeric;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  SELECT * INTO a FROM public.asiento_contable WHERE id_empresa=p_empresa AND id_asiento_contable=p_asiento FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Asiento no encontrado'; END IF;
  IF a.estado<>'BORRADOR' THEN RAISE EXCEPTION 'Solo se aprueban borradores'; END IF;
  PERFORM public.fn_contab_periodo_abierto(p_empresa,a.fecha_asiento);
  PERFORM 1 FROM public.diario_contable WHERE id_empresa=p_empresa AND id_diario_contable=a.id_diario_contable AND estado FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Diario no operativo de la empresa'; END IF;
  PERFORM 1 FROM public.movimiento_contable WHERE id_asiento_contable=p_asiento FOR SHARE;
  SELECT jsonb_agg(public.fn_contab_linea(id_cuenta_contable,debe,haber,concepto) ORDER BY orden,id_movimiento_contable)
  INTO v_lineas FROM public.movimiento_contable WHERE id_asiento_contable=p_asiento;
  v_total:=public.fn_contab_validar_lineas(p_empresa,v_lineas);
  IF a.total_debe<>v_total OR a.total_haber<>v_total THEN RAISE EXCEPTION 'Totales del borrador inconsistentes'; END IF;
  UPDATE public.asiento_contable SET estado='APROBADO',id_usuario_aprobacion=p_usuario,fecha_aprobacion=now(),updated_at=now()
    WHERE id_empresa=p_empresa AND id_asiento_contable=p_asiento;
  RETURN p_asiento;
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_contab_reversar_asiento(p_empresa uuid,p_asiento uuid,p_usuario uuid,p_fecha date DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a record; v_lineas jsonb;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  SELECT * INTO a FROM public.asiento_contable WHERE id_empresa=p_empresa AND id_asiento_contable=p_asiento FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Asiento no encontrado'; END IF;
  IF a.estado='REVERSED' AND a.reversed_entry_id IS NOT NULL THEN
    IF EXISTS (SELECT 1 FROM public.asiento_contable WHERE id_empresa=p_empresa AND id_asiento_contable=a.reversed_entry_id) THEN
      RETURN a.reversed_entry_id;
    END IF;
    RAISE EXCEPTION 'Reverso histórico inconsistente';
  END IF;
  IF a.estado<>'APROBADO' THEN RAISE EXCEPTION 'Solo se reversan asientos aprobados'; END IF;
  PERFORM 1 FROM public.movimiento_contable WHERE id_asiento_contable=p_asiento FOR SHARE;
  SELECT jsonb_agg(public.fn_contab_linea(id_cuenta_contable,haber,debe,concepto) ORDER BY orden,id_movimiento_contable)
    INTO v_lineas FROM public.movimiento_contable WHERE id_asiento_contable=p_asiento;
  RETURN public.sp_contab_crear_asiento(p_empresa,a.id_diario_contable,coalesce(p_fecha,a.fecha_asiento),
    'REVERSO '||a.numero_asiento||': '||a.concepto,coalesce(a.referencia,a.numero_asiento),v_lineas,
    'APROBADO',p_usuario,'REVERSO',p_asiento);
END;
$$;

CREATE OR REPLACE FUNCTION public.sp_contab_cerrar_periodo(p_empresa uuid,p_periodo uuid,p_usuario uuid)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE p record;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  SELECT * INTO p FROM public.periodo_contable WHERE id_empresa=p_empresa AND id_periodo_contable=p_periodo FOR UPDATE;
  IF NOT FOUND OR p.estado<>'ABIERTO' THEN RAISE EXCEPTION 'Periodo abierto no encontrado'; END IF;
  IF EXISTS(SELECT 1 FROM public.asiento_contable WHERE id_empresa=p_empresa AND estado='BORRADOR'
      AND fecha_asiento BETWEEN p.fecha_inicio AND p.fecha_fin) THEN RAISE EXCEPTION 'Existen asientos en BORRADOR en el periodo'; END IF;
  UPDATE public.periodo_contable SET estado='CERRADO',fecha_cierre=now(),id_usuario_cierre=p_usuario,updated_at=now()
    WHERE id_empresa=p_empresa AND id_periodo_contable=p_periodo;
  RETURN p_periodo;
END;
$$;
COMMIT;
