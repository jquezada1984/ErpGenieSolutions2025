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
-- Requiere la migración 16 del motor de contabilización.
CREATE OR REPLACE FUNCTION public.sp_contab_asiento_documento(
  p_id_empresa uuid,p_tipo_documento text,p_id_documento uuid
) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r record; v_fecha date; v_monto numeric; v_concepto text; v_ref text;
  v_previo uuid; v_id uuid; v_debe text; v_haber text; v_lineas jsonb;
  v_cliente boolean; v_lado boolean; v_cta uuid; v_base numeric; v_iva numeric;
  v_tabla text; v_pk text; v_estado text;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_id_empresa);
  IF p_id_documento IS NULL OR p_tipo_documento IS NULL THEN RAISE EXCEPTION 'Documento requerido'; END IF;
  CASE p_tipo_documento
    WHEN 'NOTA' THEN v_tabla:='nota_credito'; v_pk:='id_nota_credito';
    WHEN 'DONACION' THEN v_tabla:='donacion'; v_pk:='id_donacion';
    WHEN 'PRESTAMO' THEN v_tabla:='prestamo'; v_pk:='id_prestamo';
    WHEN 'PRESTAMO_CANCELAR' THEN v_tabla:='prestamo'; v_pk:='id_prestamo';
    WHEN 'NOMINA' THEN v_tabla:='nomina_salario'; v_pk:='id_nomina';
    WHEN 'PAGO_VARIO' THEN v_tabla:='pago_vario'; v_pk:='id_pago_vario';
    WHEN 'IMPUESTO' THEN v_tabla:='impuesto_especial'; v_pk:='id_impuesto_especial';
    ELSE RAISE EXCEPTION 'Tipo de documento no soportado';
  END CASE;
  -- Identificadores de tabla/PK provenientes exclusivamente de la lista anterior.
  EXECUTE format('SELECT * FROM public.%I WHERE id_empresa=$1 AND %I=$2 FOR UPDATE',v_tabla,v_pk)
    INTO r USING p_id_empresa,p_id_documento;
  IF r.id_empresa IS NULL THEN RAISE EXCEPTION 'Documento no encontrado'; END IF;
  v_previo:=r.id_asiento_contable;
  IF v_previo IS NOT NULL THEN
    IF NOT EXISTS(SELECT 1 FROM public.asiento_contable WHERE id_empresa=p_id_empresa AND id_asiento_contable=v_previo) THEN
      RAISE EXCEPTION 'Vínculo histórico de documento inconsistente'; END IF;
    IF p_tipo_documento='PRESTAMO_CANCELAR' THEN
      IF r.estado<>'CANCELADO' THEN RAISE EXCEPTION 'Préstamo no cancelado'; END IF;
      -- Los registros históricos podían sobrescribir el asiento original. No se adivina.
      IF NOT EXISTS(SELECT 1 FROM public.contab_motor_origen WHERE id_empresa=p_id_empresa AND tipo_origen='PRESTAMO'
           AND id_origen=p_id_documento AND id_asiento_contable=v_previo) THEN
        RAISE EXCEPTION 'Préstamo histórico requiere verificar asiento original antes de reversarlo'; END IF;
      v_id:=public.sp_contab_reversar_asiento(p_id_empresa,v_previo,NULL,r.updated_at::date);
      RETURN jsonb_build_object('id_asiento_contable',v_id,'id_asiento_original',v_previo);
    END IF;
    RETURN jsonb_build_object('id_asiento_contable',v_previo,'omitido',true);
  END IF;
  IF p_tipo_documento='PRESTAMO_CANCELAR' THEN RAISE EXCEPTION 'Préstamo sin asiento original'; END IF;
  v_estado:=CASE WHEN p_tipo_documento='PRESTAMO' THEN 'ACTIVO' ELSE 'VALIDADA' END;
  IF r.estado IS DISTINCT FROM v_estado THEN RAISE EXCEPTION 'Estado de documento no contabilizable'; END IF;

  CASE p_tipo_documento
  WHEN 'NOTA' THEN
    v_fecha:=r.fecha_nota; v_monto:=r.total_nota; v_ref:=r.numero_nota; v_concepto:=r.motivo;
    v_base:=r.subtotal; v_iva:=coalesce(r.total_impuestos,0);
    IF r.tipo_nota NOT IN ('CREDITO','DEBITO') OR v_base<0 OR v_iva<0 OR v_base+v_iva<>v_monto THEN
      RAISE EXCEPTION 'Tipo o desglose de nota inválido'; END IF;
    SELECT CASE WHEN upper(f.numero_factura) LIKE 'FC-%' AND t.cliente THEN true
                WHEN upper(f.numero_factura) LIKE 'FP-%' AND t.proveedor THEN false
                WHEN upper(f.numero_factura) LIKE 'FC-%' OR upper(f.numero_factura) LIKE 'FP-%' THEN NULL
                WHEN t.cliente AND NOT t.proveedor THEN true WHEN t.proveedor AND NOT t.cliente THEN false
                ELSE NULL END INTO v_cliente
      FROM public.factura f JOIN public.tercero t ON t.id_tercero=r.id_tercero AND t.id_empresa=p_id_empresa
      WHERE f.id_empresa=p_id_empresa AND f.id_factura=r.id_factura AND f.id_tercero=r.id_tercero;
    IF v_cliente IS NULL THEN RAISE EXCEPTION 'Factura o dirección de nota no determinada'; END IF;
    v_lado:=(v_cliente AND r.tipo_nota='CREDITO') OR (NOT v_cliente AND r.tipo_nota='DEBITO');
    v_concepto:=coalesce(nullif(btrim(v_concepto),''),'Nota '||v_ref);
    v_cta:=public.fn_contab_cuenta_regla(p_id_empresa,CASE WHEN v_cliente THEN 'TERCERO_CLIENTE' ELSE 'TERCERO_PROVEEDOR' END);
    v_lineas:=jsonb_build_array(public.fn_contab_linea(v_cta,CASE WHEN v_lado THEN 0 ELSE v_monto END,CASE WHEN v_lado THEN v_monto ELSE 0 END,v_concepto));
    IF v_base>0 THEN
      v_cta:=public.fn_contab_cuenta_regla(p_id_empresa,CASE WHEN v_cliente THEN 'PRODUCTO_VENTA_NACIONAL' ELSE 'PRODUCTO_COMPRA_NACIONAL' END);
      v_lineas:=v_lineas||jsonb_build_array(public.fn_contab_linea(v_cta,CASE WHEN v_lado THEN v_base ELSE 0 END,CASE WHEN v_lado THEN 0 ELSE v_base END,v_concepto));
    END IF;
    IF v_iva>0 THEN
      v_cta:=public.fn_contab_cuenta_regla(p_id_empresa,CASE WHEN v_cliente THEN 'IVA_VENTA' ELSE 'IVA_COMPRA' END);
      v_lineas:=v_lineas||jsonb_build_array(public.fn_contab_linea(v_cta,CASE WHEN v_lado THEN v_iva ELSE 0 END,CASE WHEN v_lado THEN 0 ELSE v_iva END,'IVA nota '||v_ref));
    END IF;
  WHEN 'DONACION' THEN
    v_fecha:=r.fecha; v_monto:=r.monto; v_concepto:=coalesce(r.concepto,'Donación'); v_debe:='TERCERO_CLIENTE'; v_haber:='DONACION';
  WHEN 'PRESTAMO' THEN
    v_fecha:=r.fecha_inicio; v_monto:=r.capital; v_ref:=r.numero; v_concepto:='Préstamo '||r.numero;
    IF r.tipo='RECIBIDO' THEN v_debe:='TRANSITORIA_BANCARIA'; v_haber:='PRESTAMO_CAPITAL';
    ELSIF r.tipo='OTORGADO' THEN v_debe:='PRESTAMO_CAPITAL'; v_haber:='TRANSITORIA_BANCARIA';
    ELSE RAISE EXCEPTION 'Tipo de préstamo inválido'; END IF;
  WHEN 'NOMINA' THEN
    v_fecha:=r.fecha_pago; v_monto:=r.monto_neto; v_concepto:='Nómina '||r.periodo; v_debe:='NOMINA_GASTO'; v_haber:='TERCERO_USUARIO';
  WHEN 'PAGO_VARIO' THEN
    v_fecha:=r.fecha; v_monto:=r.monto; v_ref:=r.numero; v_concepto:=coalesce(r.concepto,'Pago vario '||r.numero);
    IF r.tipo='INGRESO' THEN v_debe:='TRANSITORIA_BANCARIA'; v_haber:='FONDOS_SIN_ASIGNAR';
    ELSIF r.tipo='EGRESO' THEN v_debe:='FONDOS_SIN_ASIGNAR'; v_haber:='TRANSITORIA_BANCARIA';
    ELSE RAISE EXCEPTION 'Tipo de pago vario inválido'; END IF;
  WHEN 'IMPUESTO' THEN
    v_fecha:=make_date(split_part(r.periodo,'-',1)::integer,split_part(r.periodo,'-',2)::integer,1);
    v_monto:=r.monto; v_concepto:='Impuesto '||r.codigo||' '||r.periodo; v_debe:='IMPUESTO_ESPECIAL'; v_haber:='IVA_PAGO';
  END CASE;
  IF v_lineas IS NULL THEN
    v_concepto:=coalesce(nullif(btrim(v_concepto),''),p_tipo_documento);
    v_lineas:=jsonb_build_array(public.fn_contab_linea(public.fn_contab_cuenta_regla(p_id_empresa,v_debe),v_monto,0,v_concepto),
      public.fn_contab_linea(public.fn_contab_cuenta_regla(p_id_empresa,v_haber),0,v_monto,v_concepto));
  END IF;
  v_id:=public.sp_contab_crear_asiento(p_id_empresa,public.fn_contab_diario(p_id_empresa,'OD'),v_fecha,v_concepto,v_ref,
    v_lineas,'APROBADO',NULL,p_tipo_documento,p_id_documento);
  EXECUTE format('UPDATE public.%I SET id_asiento_contable=$1,updated_at=now() WHERE id_empresa=$2 AND %I=$3',v_tabla,v_pk)
    USING v_id,p_id_empresa,p_id_documento;
  RETURN jsonb_build_object('id_asiento_contable',v_id,'omitido',false);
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
