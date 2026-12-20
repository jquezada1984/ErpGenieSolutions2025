-- Fase 3: outbox transaccional en la base compartida ERP; inbox en el mismo commit del asiento.
BEGIN;
CREATE TABLE IF NOT EXISTS public.contab_evento_outbox (
  id_evento uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_empresa uuid NOT NULL,
  tipo_evento text NOT NULL,
  id_origen uuid NOT NULL,
  fecha_desde date NOT NULL,
  fecha_hasta date NOT NULL CHECK(fecha_hasta >= fecha_desde),
  datos jsonb NOT NULL CHECK(jsonb_typeof(datos)='object'),
  creado_en timestamptz NOT NULL DEFAULT now(),
  intentos integer NOT NULL DEFAULT 0 CHECK(intentos>=0),
  proximo_intento timestamptz NOT NULL DEFAULT now(),
  publicado_en timestamptz,
  ultimo_error text,
  UNIQUE(id_empresa,tipo_evento,id_origen)
);
CREATE INDEX IF NOT EXISTS ix_contab_outbox_pendiente ON public.contab_evento_outbox(proximo_intento,creado_en,id_evento) WHERE publicado_en IS NULL;
CREATE INDEX IF NOT EXISTS ix_contab_outbox_empresa_fecha ON public.contab_evento_outbox(id_empresa,fecha_desde,fecha_hasta);
CREATE TABLE IF NOT EXISTS public.contab_evento_inbox (
  id_empresa uuid NOT NULL,
  id_evento uuid NOT NULL,
  tipo_evento text NOT NULL,
  id_origen uuid NOT NULL,
  datos jsonb NOT NULL,
  resultado jsonb NOT NULL,
  procesado_en timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(id_empresa,id_evento)
);
-- No se otorgan permisos a anon/public; verificar roles de aplicación antes de desplegar.
REVOKE ALL ON public.contab_evento_outbox,public.contab_evento_inbox FROM PUBLIC;

-- Invocar ANTES del commit del productor, después de persistir/flush del documento.
-- Fecha y estado provienen de la base, no del mensaje cliente.
CREATE OR REPLACE FUNCTION public.fn_contab_encolar_evento(p_empresa uuid,p_tipo text,p_origen uuid,p_datos jsonb DEFAULT '{}'::jsonb)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v_ini date; v_fin date; v_id uuid; v_datos jsonb; v_fecha date; v_tipo text; v_tabla text; v_pk text; v_estado text; v_fecha_expr text;
BEGIN
  PERFORM public.fn_contab_bloquear_empresa(p_empresa);
  IF p_origen IS NULL OR p_tipo IS NULL THEN RAISE EXCEPTION 'Origen de evento requerido'; END IF;
  v_datos:=jsonb_build_object('event',p_tipo,'version',1,'id_empresa',p_empresa);
  IF p_tipo='financiero.factura.validada' THEN
    v_tipo:=p_datos->>'tipo';
    IF v_tipo IS NULL OR v_tipo NOT IN ('cliente','proveedor') THEN RAISE EXCEPTION 'Dirección factura inválida'; END IF;
    SELECT fecha_factura INTO v_ini FROM public.factura WHERE id_empresa=p_empresa AND id_factura=p_origen AND estado='VALIDADA';
    v_datos:=v_datos||jsonb_build_object('id_factura',p_origen,'tipo',v_tipo);
  ELSIF p_tipo='financiero.pago.registrado' THEN
    SELECT fecha_pago INTO v_ini FROM public.pago WHERE id_empresa=p_empresa AND id_pago=p_origen AND estado='VALIDADA';
    v_datos:=v_datos||jsonb_build_object('id_pago',p_origen);
  ELSIF p_tipo='inventario.ajuste.registrado' THEN
    v_tipo:=p_datos->>'modulo_origen';
    IF v_tipo IS NULL OR v_tipo NOT IN ('AJUSTE_STOCK','CAMBIO_MASIVO_STOCK') THEN RAISE EXCEPTION 'Módulo inventario inválido'; END IF;
    SELECT min(fecha_movimiento),max(fecha_movimiento) INTO v_ini,v_fin FROM public.movimiento_inventario
      WHERE id_empresa=p_empresa AND id_origen=p_origen AND modulo_origen=v_tipo AND estado
        AND tipo_movimiento IN ('AJUSTE_POSITIVO','AJUSTE_NEGATIVO');
    IF v_ini IS NULL THEN RETURN NULL; END IF;
    v_datos:=v_datos||jsonb_build_object('id_origen',p_origen,'modulo_origen',v_tipo);
  ELSE
    CASE p_tipo
      WHEN 'financiero.nota.creada' THEN v_tabla:='nota_credito'; v_pk:='id_nota_credito'; v_fecha_expr:='fecha_nota'; v_tipo:='NOTA'; v_estado:='VALIDADA';
      WHEN 'financiero.donacion.validada' THEN v_tabla:='donacion'; v_pk:='id_donacion'; v_fecha_expr:='fecha'; v_tipo:='DONACION'; v_estado:='VALIDADA';
      WHEN 'financiero.prestamo.registrado' THEN v_tabla:='prestamo'; v_pk:='id_prestamo'; v_fecha_expr:='fecha_inicio'; v_tipo:='PRESTAMO'; v_estado:='ACTIVO';
      WHEN 'financiero.prestamo.cancelado' THEN v_tabla:='prestamo'; v_pk:='id_prestamo'; v_fecha_expr:='updated_at::date'; v_tipo:='PRESTAMO_CANCELAR'; v_estado:='CANCELADO';
      WHEN 'financiero.nomina.validada' THEN v_tabla:='nomina_salario'; v_pk:='id_nomina'; v_fecha_expr:='fecha_pago'; v_tipo:='NOMINA'; v_estado:='VALIDADA';
      WHEN 'financiero.pago_vario.validado' THEN v_tabla:='pago_vario'; v_pk:='id_pago_vario'; v_fecha_expr:='fecha'; v_tipo:='PAGO_VARIO'; v_estado:='VALIDADA';
      WHEN 'financiero.impuesto.validado' THEN v_tabla:='impuesto_especial'; v_pk:='id_impuesto_especial'; v_fecha_expr:='make_date(split_part(periodo,''-'',1)::integer,split_part(periodo,''-'',2)::integer,1)'; v_tipo:='IMPUESTO'; v_estado:='VALIDADA';
      ELSE RAISE EXCEPTION 'Tipo de evento contable no soportado';
    END CASE;
    EXECUTE format('SELECT %s FROM public.%I WHERE id_empresa=$1 AND %I=$2 AND estado=$3',v_fecha_expr,v_tabla,v_pk)
      INTO v_ini USING p_empresa,p_origen,v_estado;
    IF v_tipo='PRESTAMO_CANCELAR' AND NOT EXISTS(SELECT 1 FROM public.prestamo p JOIN public.contab_motor_origen o
         ON o.id_empresa=p.id_empresa AND o.id_origen=p.id_prestamo AND o.id_asiento_contable=p.id_asiento_contable AND o.tipo_origen='PRESTAMO'
         WHERE p.id_empresa=p_empresa AND p.id_prestamo=p_origen) THEN
      RAISE EXCEPTION 'Contabilice y verifique el préstamo original antes de cancelar';
    END IF;
    v_datos:=v_datos||jsonb_build_object('id_documento',p_origen,'tipo_documento',v_tipo);
  END IF;
  IF v_ini IS NULL THEN RAISE EXCEPTION 'Origen o fecha de evento no disponible'; END IF;
  v_fin:=coalesce(v_fin,v_ini);
  SELECT id_evento INTO v_id FROM public.contab_evento_outbox WHERE id_empresa=p_empresa AND tipo_evento=p_tipo AND id_origen=p_origen AND datos=v_datos AND fecha_desde=v_ini AND fecha_hasta=v_fin;
  IF FOUND THEN RETURN v_id; END IF;
  IF EXISTS(SELECT 1 FROM public.periodo_contable WHERE id_empresa=p_empresa AND estado='CERRADO' AND fecha_inicio<=v_fin AND fecha_fin>=v_ini) THEN
    RAISE EXCEPTION 'No puede originar contabilización en periodo cerrado';
  END IF;
  INSERT INTO public.contab_evento_outbox(id_empresa,tipo_evento,id_origen,fecha_desde,fecha_hasta,datos)
    VALUES(p_empresa,p_tipo,p_origen,v_ini,v_fin,v_datos) RETURNING id_evento INTO v_id;
  RETURN v_id;
END;
$$;
REVOKE EXECUTE ON FUNCTION public.fn_contab_encolar_evento(uuid,text,uuid,jsonb) FROM PUBLIC;
COMMIT;
