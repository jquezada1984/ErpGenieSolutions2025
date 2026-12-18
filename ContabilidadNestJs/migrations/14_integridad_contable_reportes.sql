-- Fase 1. Los asientos reversados permanecen en el libro: se compensan con su contrapartida.
BEGIN;

CREATE OR REPLACE FUNCTION public.balance_comprobacion(p_empresa_id uuid, p_fecha_desde date, p_fecha_hasta date) RETURNS TABLE(cuenta_id uuid, codigo character varying, nombre character varying, tipo character varying, naturaleza character varying, total_debe numeric, total_haber numeric, saldo numeric)
    LANGUAGE sql STABLE
    AS $$
  SELECT
    c.id_cuenta_contable AS cuenta_id,
    c.codigo,
    c.nombre,
    c.tipo_cuenta AS tipo,
    CASE
      WHEN c.tipo_cuenta IN ('ACTIVO', 'GASTO', 'COSTO') THEN 'DEUDORA'
      ELSE 'ACREEDORA'
    END AS naturaleza,
    COALESCE(SUM(m.debe), 0)::NUMERIC(15,2)   AS total_debe,
    COALESCE(SUM(m.haber), 0)::NUMERIC(15,2)  AS total_haber,
    CASE
      WHEN c.tipo_cuenta IN ('ACTIVO', 'GASTO', 'COSTO') THEN (COALESCE(SUM(m.debe), 0) - COALESCE(SUM(m.haber), 0))::NUMERIC(15,2)
      ELSE (COALESCE(SUM(m.haber), 0) - COALESCE(SUM(m.debe), 0))::NUMERIC(15,2)
    END AS saldo
  FROM public.cuenta_contable c
  INNER JOIN public.movimiento_contable m ON m.id_cuenta_contable = c.id_cuenta_contable
  INNER JOIN public.asiento_contable a    ON a.id_asiento_contable = m.id_asiento_contable
  INNER JOIN public.plan_contable p ON p.id_plan_contable = c.id_plan_contable
  WHERE a.id_empresa = p_empresa_id AND p.id_empresa IN (p_empresa_id, 'a0000000-0000-4000-8000-000000000001'::uuid)
    AND a.estado IN ('APROBADO', 'REVERSED')
    AND a.fecha_asiento >= p_fecha_desde
    AND a.fecha_asiento <= p_fecha_hasta
  GROUP BY c.id_cuenta_contable, c.codigo, c.nombre, c.tipo_cuenta
  ORDER BY c.codigo;
$$;

CREATE OR REPLACE FUNCTION public.balance_general_saldos(p_empresa_id uuid, p_fecha_corte date) RETURNS TABLE(tipo_cuenta character varying, saldo numeric)
    LANGUAGE sql STABLE
    AS $$
  WITH movimientos_aprobados AS (
    SELECT
      c.tipo_cuenta,
      m.debe,
      m.haber
    FROM public.movimiento_contable m
    INNER JOIN public.asiento_contable a ON a.id_asiento_contable = m.id_asiento_contable
    INNER JOIN public.cuenta_contable c ON c.id_cuenta_contable = m.id_cuenta_contable
    INNER JOIN public.plan_contable p ON p.id_plan_contable = c.id_plan_contable
  WHERE a.id_empresa = p_empresa_id AND p.id_empresa IN (p_empresa_id, 'a0000000-0000-4000-8000-000000000001'::uuid)
      AND a.estado IN ('APROBADO', 'REVERSED')
      AND a.fecha_asiento <= p_fecha_corte
  ),
  por_tipo AS (
    SELECT
      tipo_cuenta,
      CASE
        WHEN tipo_cuenta = 'ACTIVO'     THEN SUM(debe - haber)
        WHEN tipo_cuenta IN ('PASIVO','PATRIMONIO') THEN SUM(haber - debe)
        ELSE 0
      END AS saldo
    FROM movimientos_aprobados
    WHERE tipo_cuenta IN ('ACTIVO','PASIVO','PATRIMONIO')
    GROUP BY tipo_cuenta
  )
  SELECT tipo_cuenta::VARCHAR(50), saldo::NUMERIC(15,2) FROM por_tipo
  ORDER BY tipo_cuenta;
$$;

CREATE OR REPLACE FUNCTION public.libro_mayor(
  p_empresa_id   UUID,
  p_cuenta_id    UUID,
  p_fecha_desde  DATE,
  p_fecha_hasta  DATE
)
RETURNS TABLE (
  asiento_id    UUID,
  numero        VARCHAR(50),
  fecha         DATE,
  concepto      TEXT,
  debe          NUMERIC(15,2),
  haber         NUMERIC(15,2),
  saldo_acum    NUMERIC(15,2)
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
  v_tipo_cuenta VARCHAR(50);
  v_saldo       NUMERIC(15,2) := 0;
  r             RECORD;
BEGIN
  SELECT c.tipo_cuenta INTO v_tipo_cuenta
  FROM public.cuenta_contable c
  INNER JOIN public.plan_contable p ON p.id_plan_contable = c.id_plan_contable
  WHERE c.id_cuenta_contable = p_cuenta_id AND p.id_empresa IN (p_empresa_id, 'a0000000-0000-4000-8000-000000000001'::uuid);

  IF v_tipo_cuenta IS NULL THEN
    RETURN;
  END IF;

  FOR r IN
    SELECT
      a.id_asiento_contable AS asiento_id,
      a.numero_asiento AS numero,
      a.fecha_asiento AS fecha,
      a.concepto,
      m.debe,
      m.haber
    FROM public.movimiento_contable m
    INNER JOIN public.asiento_contable a ON a.id_asiento_contable = m.id_asiento_contable
    WHERE m.id_cuenta_contable = p_cuenta_id
      AND a.id_empresa = p_empresa_id
      AND a.estado IN ('APROBADO', 'REVERSED')
      AND a.fecha_asiento >= p_fecha_desde
      AND a.fecha_asiento <= p_fecha_hasta
    ORDER BY a.fecha_asiento ASC, a.numero_asiento ASC
  LOOP
    IF v_tipo_cuenta IN ('ACTIVO', 'GASTO', 'COSTO') THEN
      v_saldo := v_saldo + (r.debe - r.haber);
    ELSE
      v_saldo := v_saldo + (r.haber - r.debe);
    END IF;

    asiento_id := r.asiento_id;
    numero     := r.numero;
    fecha      := r.fecha;
    concepto   := r.concepto;
    debe       := r.debe;
    haber      := r.haber;
    saldo_acum := v_saldo;
    RETURN NEXT;
  END LOOP;
END;
$$;

COMMENT ON FUNCTION public.libro_mayor(UUID, UUID, DATE, DATE) IS 'Libro mayor por cuenta: movimientos con saldo acumulado (asientos contabilizados, incluidos los originales reversados)';


CREATE OR REPLACE FUNCTION estado_resultados(
  p_empresa_id  UUID,
  p_fecha_desde DATE,
  p_fecha_hasta DATE
)
RETURNS TABLE (
  tipo_cuenta   VARCHAR(50),
  total         NUMERIC(15,2),
  resultado     NUMERIC(15,2)
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
  v_ingresos NUMERIC(15,2) := 0;
  v_gastos   NUMERIC(15,2) := 0;
BEGIN
  -- Ingresos: cuentas tipo INGRESO -> (haber - debe)
  SELECT COALESCE(SUM(m.haber - m.debe), 0) INTO v_ingresos
  FROM public.movimiento_contable m
  INNER JOIN public.asiento_contable a ON a.id_asiento_contable = m.id_asiento_contable
  INNER JOIN public.cuenta_contable c ON c.id_cuenta_contable = m.id_cuenta_contable
  INNER JOIN public.plan_contable p ON p.id_plan_contable = c.id_plan_contable
  WHERE a.id_empresa = p_empresa_id AND p.id_empresa IN (p_empresa_id, 'a0000000-0000-4000-8000-000000000001'::uuid)
    AND a.estado IN ('APROBADO', 'REVERSED')
    AND a.fecha_asiento >= p_fecha_desde
    AND a.fecha_asiento <= p_fecha_hasta
    AND c.tipo_cuenta = 'INGRESO';

  -- Gastos: cuentas tipo GASTO -> (debe - haber)
  SELECT COALESCE(SUM(m.debe - m.haber), 0) INTO v_gastos
  FROM public.movimiento_contable m
  INNER JOIN public.asiento_contable a ON a.id_asiento_contable = m.id_asiento_contable
  INNER JOIN public.cuenta_contable c ON c.id_cuenta_contable = m.id_cuenta_contable
  INNER JOIN public.plan_contable p ON p.id_plan_contable = c.id_plan_contable
  WHERE a.id_empresa = p_empresa_id AND p.id_empresa IN (p_empresa_id, 'a0000000-0000-4000-8000-000000000001'::uuid)
    AND a.estado IN ('APROBADO', 'REVERSED')
    AND a.fecha_asiento >= p_fecha_desde
    AND a.fecha_asiento <= p_fecha_hasta
    AND c.tipo_cuenta = 'GASTO';

  tipo_cuenta := 'INGRESO';
  total       := v_ingresos;
  resultado   := NULL;
  RETURN NEXT;

  tipo_cuenta := 'GASTO';
  total       := v_gastos;
  resultado   := NULL;
  RETURN NEXT;

  tipo_cuenta := 'RESULTADO';
  total       := v_ingresos - v_gastos;
  resultado   := v_ingresos - v_gastos;
  RETURN NEXT;
END;
$$;

COMMENT ON FUNCTION estado_resultados IS 'Estado de resultados: ingresos, gastos y resultado del periodo (asientos contabilizados, incluidos los originales reversados)';


COMMIT;
