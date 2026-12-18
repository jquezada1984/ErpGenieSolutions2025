-- Fase 2: adaptadores de documentos, tras migración 16 y esquemas financieros.
BEGIN;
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
  v_movs jsonb;
  v_iva_count integer;
  v_concepto text;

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
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);

  FOR f IN
    SELECT fac.*, t.cliente, t.proveedor FROM public.factura fac
    JOIN public.tercero t ON t.id_tercero = fac.id_tercero AND t.id_empresa = fac.id_empresa
    WHERE fac.id_empresa = p_empresa
      AND (CASE WHEN p_cliente THEN t.cliente ELSE t.proveedor END)
      AND fac.estado NOT IN ('BORRADOR', 'ANULADA')
      AND fac.fecha_factura BETWEEN p_desde AND p_hasta
      AND (p_factura IS NULL OR fac.id_factura = p_factura)
      AND (p_factura IS NOT NULL OR NOT coalesce(upper(fac.numero_factura) LIKE CASE WHEN p_cliente THEN 'FP-%' ELSE 'FC-%' END,false))
      AND (p_factura IS NOT NULL OR EXISTS (
        SELECT 1 FROM public.factura_linea fl WHERE fl.id_factura = fac.id_factura
          AND fl.vinculado AND NOT COALESCE(fl.transferido, false)
      ))
    ORDER BY fac.id_factura FOR UPDATE OF fac
  LOOP
    IF (upper(f.numero_factura) LIKE 'FC-%' AND NOT p_cliente)
      OR (upper(f.numero_factura) LIKE 'FP-%' AND p_cliente)
      OR (p_factura IS NULL AND f.cliente AND f.proveedor AND coalesce(upper(f.numero_factura),'') NOT LIKE 'FC-%' AND coalesce(upper(f.numero_factura),'') NOT LIKE 'FP-%') THEN
      RAISE EXCEPTION 'Dirección de factura ambigua o incorrecta';
    END IF;
    PERFORM 1 FROM public.factura_linea WHERE id_factura=f.id_factura ORDER BY id_factura_linea FOR UPDATE;
    SELECT count(*), count(*) FILTER (WHERE COALESCE(fl.transferido, false)),
           COALESCE(sum(fl.subtotal), 0),
           COALESCE(sum(round(fl.subtotal * COALESCE(fl.tasa_iva, 0) / 100, 2)), 0)
    INTO v_lineas, v_transferidas, v_base, v_impuesto
    FROM public.factura_linea fl WHERE fl.id_factura = f.id_factura;
    IF v_lineas > 0 AND v_transferidas = v_lineas THEN
      IF EXISTS (SELECT 1 FROM public.factura_linea fl LEFT JOIN public.asiento_contable a
        ON a.id_asiento_contable=fl.id_asiento_contable AND a.id_empresa=p_empresa
        WHERE fl.id_factura=f.id_factura AND a.id_asiento_contable IS NULL) THEN
        RAISE EXCEPTION 'Vínculo histórico de factura inconsistente';
      END IF;
      CONTINUE;
    END IF;
    IF v_transferidas > 0 OR f.id_asiento_contable IS NOT NULL THEN
      RAISE EXCEPTION 'Factura parcialmente contabilizada: requiere conciliación manual';
    END IF;
    IF f.tipo_factura NOT IN ('estandar', 'anticipo') THEN
      RAISE EXCEPTION 'Tipo de factura requiere tratamiento contable específico';
    END IF;
    v_total := v_base + v_impuesto;
    IF v_lineas = 0 OR v_total <= 0 OR f.subtotal IS DISTINCT FROM v_base
       OR COALESCE(f.total_impuestos, 0) IS DISTINCT FROM v_impuesto
       OR f.total_factura IS DISTINCT FROM v_total THEN
      RAISE EXCEPTION 'Totales o desglose de impuestos inconsistentes; revise la factura antes de contabilizar';
    END IF;
    v_diario := public.fn_contab_diario(p_empresa,p_diario);
    v_tercero := public.fn_contab_cuenta_regla(p_empresa,CASE WHEN p_cliente THEN 'TERCERO_CLIENTE' ELSE 'TERCERO_PROVEEDOR' END);
    v_concepto := 'Factura ' || COALESCE(f.numero_factura, f.id_factura::text);
    v_movs := jsonb_build_array(public.fn_contab_linea(v_tercero,CASE WHEN p_cliente THEN v_total ELSE 0 END,
      CASE WHEN p_cliente THEN 0 ELSE v_total END,v_concepto));

    FOR l IN SELECT fl.*, round(fl.subtotal * COALESCE(fl.tasa_iva, 0) / 100, 2) AS importe_iva
       FROM public.factura_linea fl WHERE fl.id_factura = f.id_factura ORDER BY fl.orden, fl.id_factura_linea FOR UPDATE
    LOOP
      IF NOT COALESCE(l.vinculado,false) OR l.subtotal < 0 OR COALESCE(l.tasa_iva,0) < 0
         OR NOT public.fn_contab_cuenta_operativa(p_empresa, l.id_cuenta_contable) THEN
        RAISE EXCEPTION 'Línea sin cuenta contable válida, o importe inválido';
      END IF;
      IF l.subtotal > 0 THEN
        v_movs := v_movs || jsonb_build_array(public.fn_contab_linea(l.id_cuenta_contable,
          CASE WHEN p_cliente THEN 0 ELSE l.subtotal END,CASE WHEN p_cliente THEN l.subtotal ELSE 0 END,
          coalesce(nullif(btrim(l.descripcion),''),v_concepto)));
      END IF;
      IF l.importe_iva > 0 THEN
        SELECT count(*),min(ci.id_cuenta_contable::text)::uuid INTO v_iva_count,v_iva FROM public.cuenta_iva ci
          WHERE ci.id_empresa=p_empresa AND ci.estado AND ci.tipo_iva=v_tipo_iva AND ci.porcentaje=l.tasa_iva;
        IF v_iva_count>1 THEN RAISE EXCEPTION 'Cuenta de IVA ambigua'; END IF;
        IF v_iva_count=0 THEN v_iva:=public.fn_contab_cuenta_regla(p_empresa,v_tipo_iva,false); END IF;
        IF NOT public.fn_contab_cuenta_operativa(p_empresa,v_iva) THEN RAISE EXCEPTION 'Cuenta de IVA no operativa de la empresa'; END IF;
        v_movs := v_movs || jsonb_build_array(public.fn_contab_linea(v_iva,
          CASE WHEN p_cliente THEN 0 ELSE l.importe_iva END,CASE WHEN p_cliente THEN l.importe_iva ELSE 0 END,'IVA '||l.tasa_iva||'%'));
      END IF;
    END LOOP;

    v_asiento:=public.sp_contab_crear_asiento(p_empresa,v_diario,f.fecha_factura,v_concepto,f.numero_factura,v_movs,
      'APROBADO',NULL,'FACTURA',f.id_factura);
    UPDATE public.factura_linea SET transferido = true, id_asiento_contable = v_asiento
      WHERE id_factura = f.id_factura;
    UPDATE public.factura SET id_asiento_contable = v_asiento
      WHERE id_factura = f.id_factura AND id_empresa = p_empresa;
    v_count := v_count + 1;
  END LOOP;
  RETURN v_count;
END;
$$;


-- Identificador estable del pago (no se deduce por número si ya existe).
ALTER TABLE public.movimiento_bancario ADD COLUMN IF NOT EXISTS id_pago_origen uuid;
CREATE UNIQUE INDEX IF NOT EXISTS ux_movimiento_bancario_pago_origen
  ON public.movimiento_bancario(id_empresa,id_pago_origen) WHERE id_pago_origen IS NOT NULL;
-- Evita que otros servicios eliminen/muten un origen ya contabilizado, y
-- exige reversar el asiento original antes de anular el movimiento bancario.
CREATE OR REPLACE FUNCTION public.fn_contab_proteger_banco()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_asiento uuid; v_cuenta uuid;
BEGIN
  IF TG_OP='DELETE' THEN
    IF OLD.id_asiento_contable IS NOT NULL THEN RAISE EXCEPTION 'Movimiento bancario contabilizado no se elimina'; END IF;
    RETURN OLD;
  END IF;
  IF TG_OP='UPDATE' THEN
    IF OLD.id_asiento_contable IS NOT NULL AND
      ROW(OLD.id_empresa,OLD.id_cuenta_bancaria,OLD.fecha_movimiento,OLD.numero_documento,OLD.concepto,OLD.tipo_movimiento,OLD.monto,OLD.saldo_anterior,OLD.saldo_nuevo,OLD.id_asiento_contable,OLD.id_movimiento_reversado)
      IS DISTINCT FROM
      ROW(NEW.id_empresa,NEW.id_cuenta_bancaria,NEW.fecha_movimiento,NEW.numero_documento,NEW.concepto,NEW.tipo_movimiento,NEW.monto,NEW.saldo_anterior,NEW.saldo_nuevo,NEW.id_asiento_contable,NEW.id_movimiento_reversado) THEN
      RAISE EXCEPTION 'Movimiento bancario contabilizado: requiere reverso, no edición';
    END IF;
  END IF;
  IF NEW.id_movimiento_reversado IS NOT NULL THEN
    SELECT id_asiento_contable,id_cuenta_bancaria INTO v_asiento,v_cuenta FROM public.movimiento_bancario
      WHERE id_empresa=NEW.id_empresa AND id_movimiento_bancario=NEW.id_movimiento_reversado FOR UPDATE;
    IF NOT FOUND OR v_cuenta IS DISTINCT FROM NEW.id_cuenta_bancaria THEN RAISE EXCEPTION 'Origen de reversa bancaria inválido'; END IF;
    IF v_asiento IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.asiento_contable
      WHERE id_empresa=NEW.id_empresa AND id_asiento_contable=v_asiento AND estado='REVERSED' AND reversed_entry_id IS NOT NULL) THEN
      RAISE EXCEPTION 'Reverse primero el asiento del movimiento bancario';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS tr_contab_proteger_banco ON public.movimiento_bancario;
CREATE TRIGGER tr_contab_proteger_banco BEFORE INSERT OR UPDATE OR DELETE ON public.movimiento_bancario
  FOR EACH ROW EXECUTE FUNCTION public.fn_contab_proteger_banco();

CREATE OR REPLACE FUNCTION public.sp_contab_registrar_banco(p_empresa uuid,p_desde date,p_hasta date,p_pago uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE m record; p record; v_id uuid; v_mov uuid; v_n integer; v_count integer:=0; v_procesado boolean:=false;
 v_banco uuid; v_trans uuid; v_ingreso boolean; v_monto numeric; v_concepto text; v_lineas jsonb;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  IF p_desde IS NULL OR p_hasta IS NULL OR p_desde>p_hasta THEN RAISE EXCEPTION 'Rango inválido'; END IF;
  IF p_pago IS NOT NULL THEN
    SELECT * INTO p FROM public.pago WHERE id_empresa=p_empresa AND id_pago=p_pago FOR UPDATE;
    IF NOT FOUND OR p.estado IS DISTINCT FROM 'VALIDADA' OR p.tipo_pago NOT IN ('COBRO','PAGO_PROVEEDOR') THEN
      RAISE EXCEPTION 'Pago validado no encontrado'; END IF;
    SELECT count(*),min(id_movimiento_bancario::text)::uuid INTO v_n,v_mov FROM public.movimiento_bancario
      WHERE id_empresa=p_empresa AND id_movimiento_reversado IS NULL AND
        (id_pago_origen=p_pago OR (id_pago_origen IS NULL AND numero_documento=p.numero_pago
        AND id_cuenta_bancaria=p.id_cuenta_bancaria AND fecha_movimiento=p.fecha_pago AND monto=p.monto
        AND tipo_movimiento=CASE WHEN p.tipo_pago='COBRO' THEN 'INGRESO' ELSE 'EGRESO' END));
    IF v_n<>1 THEN RAISE EXCEPTION 'Movimiento del pago inexistente o ambiguo'; END IF;
  END IF;
  FOR m IN SELECT mb.* FROM public.movimiento_bancario mb
    WHERE mb.id_empresa=p_empresa AND mb.fecha_movimiento BETWEEN p_desde AND p_hasta
      AND mb.id_movimiento_reversado IS NULL AND lower(mb.tipo_movimiento)<>'reversa'
      AND NOT EXISTS(SELECT 1 FROM public.movimiento_bancario r WHERE r.id_empresa=p_empresa AND r.id_movimiento_reversado=mb.id_movimiento_bancario)
      AND ((p_pago IS NOT NULL AND mb.id_movimiento_bancario=v_mov)
      OR (p_pago IS NULL AND mb.id_asiento_contable IS NULL AND
          (mb.conciliado OR NOT coalesce((SELECT solo_lineas_conciliadas_extracto FROM public.configuracion_contabilidad
              WHERE id_empresa=p_empresa),false))))
    ORDER BY mb.id_movimiento_bancario FOR UPDATE OF mb
  LOOP
    v_procesado:=true;
    IF p_pago IS NULL THEN
      SELECT count(*),min(id_pago::text)::uuid INTO v_n,v_id FROM public.pago pp
        WHERE pp.id_empresa=p_empresa AND (pp.id_pago=m.id_pago_origen OR
          (m.id_pago_origen IS NULL AND pp.numero_pago=m.numero_documento AND pp.id_cuenta_bancaria=m.id_cuenta_bancaria
          AND pp.fecha_pago=m.fecha_movimiento AND pp.monto=m.monto
          AND m.tipo_movimiento=CASE pp.tipo_pago WHEN 'COBRO' THEN 'INGRESO' WHEN 'PAGO_PROVEEDOR' THEN 'EGRESO' END));
      IF v_n>1 OR (m.id_pago_origen IS NOT NULL AND v_n=0) THEN RAISE EXCEPTION 'Origen de pago ambiguo o inexistente'; END IF;
      SELECT * INTO p FROM public.pago WHERE id_empresa=p_empresa AND id_pago=v_id FOR UPDATE;
    END IF;
    IF p.id_pago IS NOT NULL THEN
      IF p.estado IS DISTINCT FROM 'VALIDADA' OR p.id_cuenta_bancaria IS DISTINCT FROM m.id_cuenta_bancaria
         OR p.fecha_pago<>m.fecha_movimiento OR p.monto<>m.monto OR p.numero_pago IS DISTINCT FROM m.numero_documento
         OR m.tipo_movimiento IS DISTINCT FROM (CASE p.tipo_pago WHEN 'COBRO' THEN 'INGRESO' WHEN 'PAGO_PROVEEDOR' THEN 'EGRESO' END)
         OR (p.id_asiento_contable IS NOT NULL AND p.id_asiento_contable IS DISTINCT FROM m.id_asiento_contable) THEN
        RAISE EXCEPTION 'Pago y movimiento bancario inconsistentes'; END IF;
    END IF;
    v_id:=m.id_asiento_contable;
    IF v_id IS NOT NULL THEN
      IF NOT EXISTS(SELECT 1 FROM public.asiento_contable WHERE id_empresa=p_empresa AND id_asiento_contable=v_id) THEN
        RAISE EXCEPTION 'Vínculo bancario histórico inconsistente'; END IF;
    ELSE
      SELECT id_cuenta_contable INTO v_banco FROM public.cuenta_bancaria
        WHERE id_empresa=p_empresa AND id_cuenta_bancaria=m.id_cuenta_bancaria FOR SHARE;
      IF NOT FOUND OR v_banco IS NULL THEN RAISE EXCEPTION 'Cuenta bancaria sin cuenta contable de la empresa'; END IF;
      v_trans:=public.fn_contab_cuenta_regla(p_empresa,'TRANSITORIA_BANCARIA');
      IF upper(m.tipo_movimiento) IN ('INGRESO','ABONO','DEPOSITO','CREDITO','TRANSFERENCIA_ENTRADA') THEN v_ingreso:=true;
      ELSIF upper(m.tipo_movimiento) IN ('EGRESO','CARGO','RETIRO','DEBITO','TRANSFERENCIA_SALIDA') THEN v_ingreso:=false;
      ELSE RAISE EXCEPTION 'Tipo de movimiento bancario no soportado'; END IF;
      v_monto:=abs(m.monto);
      IF v_monto=0 OR v_trans=v_banco OR m.saldo_nuevo-m.saldo_anterior IS DISTINCT FROM (CASE WHEN v_ingreso THEN v_monto ELSE -v_monto END) THEN
        RAISE EXCEPTION 'Monto, dirección, saldo o contrapartida bancaria inválidos'; END IF;
      v_concepto:=coalesce(nullif(btrim(m.concepto),''),'Movimiento bancario');
      v_lineas:=jsonb_build_array(public.fn_contab_linea(v_banco,CASE WHEN v_ingreso THEN v_monto ELSE 0 END,CASE WHEN v_ingreso THEN 0 ELSE v_monto END,v_concepto),
        public.fn_contab_linea(v_trans,CASE WHEN v_ingreso THEN 0 ELSE v_monto END,CASE WHEN v_ingreso THEN v_monto ELSE 0 END,v_concepto));
      v_id:=public.sp_contab_crear_asiento(p_empresa,public.fn_contab_diario(p_empresa,'BQ'),m.fecha_movimiento,v_concepto,m.numero_documento,
        v_lineas,'APROBADO',NULL,'BANCO',m.id_movimiento_bancario);
      v_count:=v_count+1;
    END IF;
    UPDATE public.movimiento_bancario SET id_asiento_contable=v_id,id_pago_origen=coalesce(id_pago_origen,p.id_pago)
      WHERE id_empresa=p_empresa AND id_movimiento_bancario=m.id_movimiento_bancario;
    IF p.id_pago IS NOT NULL THEN
      UPDATE public.pago SET id_asiento_contable=v_id WHERE id_empresa=p_empresa AND id_pago=p.id_pago;
    END IF;
  END LOOP;
  IF p_pago IS NOT NULL AND NOT v_procesado THEN
    RAISE EXCEPTION 'Movimiento del pago no contabilizable';
  END IF;
  RETURN jsonb_build_object('asientos_creados',v_count,'id_pago',p_pago);
END;
$$;

ALTER TABLE public.donacion ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;
ALTER TABLE public.prestamo ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;
ALTER TABLE public.nomina_salario ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;
ALTER TABLE public.pago_vario ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;
ALTER TABLE public.impuesto_especial ADD COLUMN IF NOT EXISTS id_asiento_contable uuid;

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

-- Requiere migración 16: el motor asigna secuencial, valida y registra.
CREATE OR REPLACE FUNCTION public.sp_contabilidad_procesar_ajuste_inventario(
  p_id_empresa uuid,p_id_origen uuid,p_modulo_origen varchar DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE m record; v_id uuid; v_inv uuid; v_contra uuid; v_monto numeric;
  v_concepto text; v_positivo boolean; v_lineas jsonb; v_n integer:=0; v_omitidos integer:=0; v_ids jsonb:='[]'::jsonb;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_id_empresa);
  IF p_id_origen IS NULL THEN RAISE EXCEPTION 'Origen de inventario requerido'; END IF;
  FOR m IN SELECT * FROM public.movimiento_inventario
    WHERE id_empresa=p_id_empresa AND id_origen=p_id_origen AND estado
      AND tipo_movimiento IN ('AJUSTE_POSITIVO','AJUSTE_NEGATIVO') AND id_asiento_contable IS NULL
      AND (p_modulo_origen IS NULL OR modulo_origen=p_modulo_origen)
    ORDER BY id_movimiento_inventario FOR UPDATE
  LOOP
    v_monto:=m.costo_total;
    IF v_monto=0 THEN v_omitidos:=v_omitidos+1; CONTINUE; END IF;
    IF v_monto<0 OR v_monto IS NULL THEN RAISE EXCEPTION 'Costo de ajuste inválido'; END IF;
    v_positivo:=m.tipo_movimiento='AJUSTE_POSITIVO';
    v_inv:=public.fn_contab_cuenta_regla(p_id_empresa,'PRODUCTO_INVENTARIO');
    v_contra:=public.fn_contab_cuenta_regla(p_id_empresa,CASE WHEN v_positivo THEN 'PRODUCTO_AJUSTE_SOBRANTE' ELSE 'PRODUCTO_AJUSTE_MERMA' END);
    v_concepto:=coalesce(nullif(btrim(m.concepto),''),m.referencia,'Ajuste inventario')||' ['||m.tipo_movimiento||']';
    v_lineas:=jsonb_build_array(public.fn_contab_linea(v_inv,CASE WHEN v_positivo THEN v_monto ELSE 0 END,CASE WHEN v_positivo THEN 0 ELSE v_monto END,v_concepto),
      public.fn_contab_linea(v_contra,CASE WHEN v_positivo THEN 0 ELSE v_monto END,CASE WHEN v_positivo THEN v_monto ELSE 0 END,v_concepto));
    v_id:=public.sp_contab_crear_asiento(p_id_empresa,public.fn_contab_diario(p_id_empresa,'INV'),m.fecha_movimiento,v_concepto,m.referencia,
      v_lineas,'APROBADO',NULL,'INVENTARIO',m.id_movimiento_inventario);
    UPDATE public.movimiento_inventario SET id_asiento_contable=v_id,updated_at=now()
      WHERE id_empresa=p_id_empresa AND id_movimiento_inventario=m.id_movimiento_inventario;
    v_n:=v_n+1; v_ids:=v_ids||jsonb_build_array(v_id);
  END LOOP;
  RETURN jsonb_build_object('asientos_creados',v_n,'ids_asiento',v_ids,'id_origen',p_id_origen,'omitidos_sin_costo',v_omitidos);
END;
$$;

COMMIT;
