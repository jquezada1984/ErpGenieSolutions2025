-- Módulos financieros que el menú ya enlazaba y aún no tenían tablas.
-- Donaciones, pedidos facturables, préstamos, nómina, pagos varios e impuestos especiales.
-- Escritura vía funciones fn_fin_*; la lectura la hace FinancieroNestJs.

CREATE TABLE IF NOT EXISTS public.donacion (
  id_donacion uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_empresa uuid NOT NULL,
  id_tercero uuid NOT NULL,
  fecha date NOT NULL,
  monto numeric(15,2) NOT NULL,
  concepto text,
  estado varchar(20) NOT NULL DEFAULT 'BORRADOR',
  created_by uuid,
  created_at timestamp NOT NULL DEFAULT now(),
  updated_at timestamp NOT NULL DEFAULT now(),
  CONSTRAINT donacion_estado_chk CHECK (estado IN ('BORRADOR', 'VALIDADA', 'ANULADA')),
  CONSTRAINT donacion_monto_chk CHECK (monto > 0)
);

CREATE INDEX IF NOT EXISTS ix_donacion_empresa ON public.donacion (id_empresa, fecha DESC);

CREATE TABLE IF NOT EXISTS public.pedido_facturable (
  id_pedido uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_empresa uuid NOT NULL,
  numero varchar(50) NOT NULL,
  id_tercero uuid NOT NULL,
  fecha date NOT NULL,
  descripcion varchar(500) NOT NULL,
  total numeric(15,2) NOT NULL,
  estado varchar(20) NOT NULL DEFAULT 'BORRADOR',
  id_factura uuid,
  created_by uuid,
  created_at timestamp NOT NULL DEFAULT now(),
  updated_at timestamp NOT NULL DEFAULT now(),
  CONSTRAINT pedido_facturable_estado_chk CHECK (estado IN ('BORRADOR', 'FACTURADO', 'ANULADO')),
  CONSTRAINT pedido_facturable_total_chk CHECK (total > 0),
  CONSTRAINT pedido_facturable_numero_uk UNIQUE (id_empresa, numero)
);

CREATE INDEX IF NOT EXISTS ix_pedido_facturable_empresa ON public.pedido_facturable (id_empresa, fecha DESC);

CREATE TABLE IF NOT EXISTS public.prestamo (
  id_prestamo uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_empresa uuid NOT NULL,
  numero varchar(50) NOT NULL,
  tipo varchar(20) NOT NULL,
  id_tercero uuid NOT NULL,
  capital numeric(15,2) NOT NULL,
  tasa_anual numeric(8,4) NOT NULL DEFAULT 0,
  plazo_meses integer NOT NULL,
  cuota_mensual numeric(15,2) NOT NULL,
  saldo numeric(15,2) NOT NULL,
  fecha_inicio date NOT NULL,
  estado varchar(20) NOT NULL DEFAULT 'ACTIVO',
  created_by uuid,
  created_at timestamp NOT NULL DEFAULT now(),
  updated_at timestamp NOT NULL DEFAULT now(),
  CONSTRAINT prestamo_tipo_chk CHECK (tipo IN ('OTORGADO', 'RECIBIDO')),
  CONSTRAINT prestamo_estado_chk CHECK (estado IN ('ACTIVO', 'CANCELADO')),
  CONSTRAINT prestamo_capital_chk CHECK (capital > 0),
  CONSTRAINT prestamo_plazo_chk CHECK (plazo_meses > 0),
  CONSTRAINT prestamo_numero_uk UNIQUE (id_empresa, numero)
);

CREATE INDEX IF NOT EXISTS ix_prestamo_empresa ON public.prestamo (id_empresa, fecha_inicio DESC);

CREATE TABLE IF NOT EXISTS public.nomina_salario (
  id_nomina uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_empresa uuid NOT NULL,
  id_usuario uuid NOT NULL,
  periodo varchar(7) NOT NULL,
  monto_bruto numeric(15,2) NOT NULL,
  monto_neto numeric(15,2) NOT NULL,
  fecha_pago date,
  estado varchar(20) NOT NULL DEFAULT 'BORRADOR',
  created_by uuid,
  created_at timestamp NOT NULL DEFAULT now(),
  updated_at timestamp NOT NULL DEFAULT now(),
  CONSTRAINT nomina_estado_chk CHECK (estado IN ('BORRADOR', 'VALIDADA', 'ANULADA')),
  CONSTRAINT nomina_montos_chk CHECK (monto_bruto > 0 AND monto_neto > 0),
  CONSTRAINT nomina_periodo_uk UNIQUE (id_empresa, id_usuario, periodo)
);

CREATE INDEX IF NOT EXISTS ix_nomina_empresa ON public.nomina_salario (id_empresa, periodo DESC);

CREATE TABLE IF NOT EXISTS public.pago_vario (
  id_pago_vario uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_empresa uuid NOT NULL,
  numero varchar(50) NOT NULL,
  tipo varchar(20) NOT NULL,
  id_tercero uuid,
  fecha date NOT NULL,
  monto numeric(15,2) NOT NULL,
  concepto text,
  estado varchar(20) NOT NULL DEFAULT 'BORRADOR',
  created_by uuid,
  created_at timestamp NOT NULL DEFAULT now(),
  updated_at timestamp NOT NULL DEFAULT now(),
  CONSTRAINT pago_vario_tipo_chk CHECK (tipo IN ('INGRESO', 'EGRESO')),
  CONSTRAINT pago_vario_estado_chk CHECK (estado IN ('BORRADOR', 'VALIDADA', 'ANULADA')),
  CONSTRAINT pago_vario_monto_chk CHECK (monto > 0),
  CONSTRAINT pago_vario_numero_uk UNIQUE (id_empresa, numero)
);

CREATE INDEX IF NOT EXISTS ix_pago_vario_empresa ON public.pago_vario (id_empresa, fecha DESC);

CREATE TABLE IF NOT EXISTS public.impuesto_especial (
  id_impuesto_especial uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  id_empresa uuid NOT NULL,
  codigo varchar(20) NOT NULL,
  periodo varchar(7) NOT NULL,
  base numeric(15,2) NOT NULL,
  tasa numeric(8,4) NOT NULL,
  monto numeric(15,2) NOT NULL,
  estado varchar(20) NOT NULL DEFAULT 'BORRADOR',
  created_by uuid,
  created_at timestamp NOT NULL DEFAULT now(),
  updated_at timestamp NOT NULL DEFAULT now(),
  CONSTRAINT impuesto_especial_codigo_chk CHECK (codigo IN ('SOCIAL', 'IGST', 'CGST', 'SGST')),
  CONSTRAINT impuesto_especial_estado_chk CHECK (estado IN ('BORRADOR', 'VALIDADA', 'ANULADA')),
  CONSTRAINT impuesto_especial_base_chk CHECK (base >= 0 AND tasa >= 0),
  CONSTRAINT impuesto_especial_periodo_uk UNIQUE (id_empresa, codigo, periodo)
);

CREATE INDEX IF NOT EXISTS ix_impuesto_especial_empresa ON public.impuesto_especial (id_empresa, codigo, periodo DESC);

CREATE OR REPLACE FUNCTION public.fn_fin_siguiente_numero(
  p_id_empresa uuid,
  p_prefijo text,
  p_tabla text,
  p_columna text
) RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  v_anio text := to_char(CURRENT_DATE, 'YYYY');
  v_n integer;
  v_sql text;
BEGIN
  v_sql := format(
    'SELECT COUNT(*) FROM %I WHERE id_empresa = $1 AND numero LIKE $2',
    p_tabla
  );
  EXECUTE v_sql INTO v_n USING p_id_empresa, p_prefijo || '-' || v_anio || '-%';
  RETURN p_prefijo || '-' || v_anio || '-' || lpad((COALESCE(v_n, 0) + 1)::text, 6, '0');
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_donacion_crear(
  p_id_empresa uuid,
  p_id_tercero uuid,
  p_fecha date,
  p_monto numeric,
  p_concepto text,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
BEGIN
  INSERT INTO public.donacion (id_empresa, id_tercero, fecha, monto, concepto, created_by)
  VALUES (p_id_empresa, p_id_tercero, p_fecha, p_monto, NULLIF(p_concepto, ''), p_created_by)
  RETURNING id_donacion INTO v_id;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_donacion_validar(p_id_empresa uuid, p_id uuid)
RETURNS uuid
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.donacion
     SET estado = 'VALIDADA', updated_at = now()
   WHERE id_donacion = p_id AND id_empresa = p_id_empresa AND estado = 'BORRADOR';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Donación no encontrada o no está en borrador';
  END IF;
  RETURN p_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_pedido_crear(
  p_id_empresa uuid,
  p_id_tercero uuid,
  p_fecha date,
  p_descripcion text,
  p_total numeric,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
  v_numero text;
BEGIN
  v_numero := public.fn_fin_siguiente_numero(p_id_empresa, 'PD', 'pedido_facturable', 'numero');
  INSERT INTO public.pedido_facturable (
    id_empresa, numero, id_tercero, fecha, descripcion, total, created_by
  ) VALUES (
    p_id_empresa, v_numero, p_id_tercero, p_fecha, p_descripcion, p_total, p_created_by
  ) RETURNING id_pedido INTO v_id;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_pedido_facturar(
  p_id_empresa uuid,
  p_id_pedido uuid,
  p_id_factura uuid
) RETURNS uuid
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.pedido_facturable
     SET estado = 'FACTURADO', id_factura = p_id_factura, updated_at = now()
   WHERE id_pedido = p_id_pedido
     AND id_empresa = p_id_empresa
     AND estado = 'BORRADOR';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido no encontrado o ya facturado';
  END IF;
  RETURN p_id_pedido;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_prestamo_crear(
  p_id_empresa uuid,
  p_tipo text,
  p_id_tercero uuid,
  p_capital numeric,
  p_tasa_anual numeric,
  p_plazo_meses integer,
  p_fecha_inicio date,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
  v_numero text;
  v_tasa_mes numeric;
  v_cuota numeric;
BEGIN
  IF p_tipo NOT IN ('OTORGADO', 'RECIBIDO') THEN
    RAISE EXCEPTION 'Tipo de préstamo inválido';
  END IF;
  v_tasa_mes := COALESCE(p_tasa_anual, 0) / 100.0 / 12.0;
  IF v_tasa_mes = 0 THEN
    v_cuota := round(p_capital / p_plazo_meses, 2);
  ELSE
    v_cuota := round(
      p_capital * v_tasa_mes / (1 - power(1 + v_tasa_mes, -p_plazo_meses)),
      2
    );
  END IF;
  v_numero := public.fn_fin_siguiente_numero(p_id_empresa, 'PR', 'prestamo', 'numero');
  INSERT INTO public.prestamo (
    id_empresa, numero, tipo, id_tercero, capital, tasa_anual, plazo_meses,
    cuota_mensual, saldo, fecha_inicio, created_by
  ) VALUES (
    p_id_empresa, v_numero, p_tipo, p_id_tercero, p_capital, COALESCE(p_tasa_anual, 0),
    p_plazo_meses, v_cuota, p_capital, p_fecha_inicio, p_created_by
  ) RETURNING id_prestamo INTO v_id;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_prestamo_cancelar(p_id_empresa uuid, p_id uuid)
RETURNS uuid
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.prestamo
     SET estado = 'CANCELADO', saldo = 0, updated_at = now()
   WHERE id_prestamo = p_id AND id_empresa = p_id_empresa AND estado = 'ACTIVO';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Préstamo no encontrado o ya cancelado';
  END IF;
  RETURN p_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_nomina_crear(
  p_id_empresa uuid,
  p_id_usuario uuid,
  p_periodo text,
  p_monto_bruto numeric,
  p_monto_neto numeric,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
BEGIN
  IF p_periodo !~ '^[0-9]{4}-[0-9]{2}$' THEN
    RAISE EXCEPTION 'El periodo debe ser YYYY-MM';
  END IF;
  INSERT INTO public.nomina_salario (
    id_empresa, id_usuario, periodo, monto_bruto, monto_neto, created_by
  ) VALUES (
    p_id_empresa, p_id_usuario, p_periodo, p_monto_bruto, p_monto_neto, p_created_by
  ) RETURNING id_nomina INTO v_id;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_nomina_validar(p_id_empresa uuid, p_id uuid)
RETURNS uuid
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.nomina_salario
     SET estado = 'VALIDADA', fecha_pago = CURRENT_DATE, updated_at = now()
   WHERE id_nomina = p_id AND id_empresa = p_id_empresa AND estado = 'BORRADOR';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Nómina no encontrada o no está en borrador';
  END IF;
  RETURN p_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_pago_vario_crear(
  p_id_empresa uuid,
  p_tipo text,
  p_id_tercero uuid,
  p_fecha date,
  p_monto numeric,
  p_concepto text,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
AS $$
DECLARE
  v_id uuid;
  v_numero text;
BEGIN
  IF p_tipo NOT IN ('INGRESO', 'EGRESO') THEN
    RAISE EXCEPTION 'Tipo de pago inválido';
  END IF;
  v_numero := public.fn_fin_siguiente_numero(p_id_empresa, 'PV', 'pago_vario', 'numero');
  INSERT INTO public.pago_vario (
    id_empresa, numero, tipo, id_tercero, fecha, monto, concepto, created_by
  ) VALUES (
    p_id_empresa, v_numero, p_tipo, p_id_tercero, p_fecha, p_monto,
    NULLIF(p_concepto, ''), p_created_by
  ) RETURNING id_pago_vario INTO v_id;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_fin_pago_vario_validar(p_id_empresa uuid, p_id uuid)
RETURNS uuid
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.pago_vario
     SET estado = 'VALIDADA', updated_at = now()
   WHERE id_pago_vario = p_id AND id_empresa = p_id_empresa AND estado = 'BORRADOR';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pago vario no encontrado o no está en borrador';
  END IF;
  RETURN p_id;
END;
$$;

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
    id_empresa, codigo, periodo, base, tasa, monto, created_by
  ) VALUES (
    p_id_empresa, p_codigo, p_periodo, p_base, p_tasa, v_monto, p_created_by
  ) RETURNING id_impuesto_especial INTO v_id;
  RETURN v_id;
END;
$$;
