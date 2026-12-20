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
