-- Reportes de facturas, notas de crédito y notas de débito.
-- Las notas viven en nota_credito.tipo_nota = CREDITO | DEBITO.
-- Abonos y rectificativas de factura también aparecen en el reporte de crédito.

CREATE OR REPLACE FUNCTION public.fn_fin_nota_crear(
  p_id_empresa uuid,
  p_tipo text,
  p_id_factura uuid,
  p_fecha date,
  p_motivo text,
  p_total numeric,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
  v_tercero uuid;
  v_numero text;
  v_prefijo text;
  v_n integer;
  v_anio text;
BEGIN
  IF p_tipo NOT IN ('CREDITO', 'DEBITO') THEN
    RAISE EXCEPTION 'Tipo de nota inválido';
  END IF;
  IF p_total IS NULL OR p_total <= 0 THEN
    RAISE EXCEPTION 'El total debe ser mayor a cero';
  END IF;
  IF p_motivo IS NULL OR btrim(p_motivo) = '' THEN
    RAISE EXCEPTION 'El motivo es obligatorio';
  END IF;

  SELECT id_tercero INTO v_tercero
  FROM public.factura
  WHERE id_factura = p_id_factura AND id_empresa = p_id_empresa;
  IF v_tercero IS NULL THEN
    RAISE EXCEPTION 'Factura no encontrada en la empresa';
  END IF;

  v_prefijo := CASE WHEN p_tipo = 'DEBITO' THEN 'ND' ELSE 'NC' END;
  v_anio := to_char(COALESCE(p_fecha, CURRENT_DATE), 'YYYY');
  SELECT COUNT(*) INTO v_n
  FROM public.nota_credito
  WHERE id_empresa = p_id_empresa
    AND numero_nota LIKE v_prefijo || '-' || v_anio || '-%';
  v_numero := v_prefijo || '-' || v_anio || '-' || lpad((COALESCE(v_n, 0) + 1)::text, 6, '0');

  INSERT INTO public.nota_credito (
    id_empresa, numero_nota, tipo_nota, id_tercero, id_factura, fecha_nota,
    motivo, subtotal, total_impuestos, total_descuentos, total_nota, estado
  ) VALUES (
    p_id_empresa, v_numero, p_tipo, v_tercero, p_id_factura, p_fecha,
    btrim(p_motivo), p_total, 0, 0, p_total, 'VALIDADA'
  ) RETURNING id_nota_credito INTO v_id;

  INSERT INTO public.nota_credito_linea (
    id_nota_credito, descripcion, cantidad, precio_unitario, subtotal, orden
  ) VALUES (
    v_id, btrim(p_motivo), 1, p_total, p_total, 1
  );

  RETURN v_id;
END;
$$;

INSERT INTO public.menu_item (id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado)
SELECT gen_random_uuid(), ms.id_seccion, NULL, 'Reportes', 'bi bi-bar-chart', NULL, false, 11, true
FROM public.menu_seccion ms
WHERE ms.nombre = 'Financiero'
  AND NOT EXISTS (
    SELECT 1 FROM public.menu_item mi
    WHERE mi.id_seccion = ms.id_seccion AND mi.parent_id IS NULL AND mi.etiqueta = 'Reportes'
  )
LIMIT 1;

INSERT INTO public.menu_item (id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado)
SELECT gen_random_uuid(), parent.id_seccion, parent.id_item, hijo.etiqueta, 'bi bi-file-earmark-text', hijo.ruta, true, hijo.orden, true
FROM public.menu_item parent
JOIN public.menu_seccion ms ON ms.id_seccion = parent.id_seccion AND ms.nombre = 'Financiero'
CROSS JOIN (
  VALUES
    ('Facturas', '/financiero/reportes/facturas', 1),
    ('Notas de crédito', '/financiero/reportes/notas-credito', 2),
    ('Notas de débito', '/financiero/reportes/notas-debito', 3)
) AS hijo(etiqueta, ruta, orden)
WHERE parent.parent_id IS NULL
  AND parent.etiqueta = 'Reportes'
  AND NOT EXISTS (
    SELECT 1 FROM public.menu_item mi WHERE mi.ruta = hijo.ruta
  );

INSERT INTO public.perfil_menu_permiso (id_perfil, id_item, permitido)
SELECT p.id_perfil, i.id_item, true
FROM public.perfil p
JOIN public.menu_item i ON (
  i.ruta LIKE '/financiero/reportes/%'
  OR (
    i.etiqueta = 'Reportes'
    AND i.ruta IS NULL
    AND i.id_seccion IN (SELECT id_seccion FROM public.menu_seccion WHERE nombre = 'Financiero')
  )
)
WHERE LOWER(p.nombre) LIKE '%admin%'
ON CONFLICT (id_perfil, id_item) DO UPDATE
  SET permitido = EXCLUDED.permitido;
