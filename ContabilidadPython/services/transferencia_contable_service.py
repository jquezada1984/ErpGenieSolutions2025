"""
Servicios Fase 2-3: vincular facturas y registrar en diarios contables.
"""
from __future__ import annotations

import csv
import io
from typing import Any, Dict, List, Optional

from marshmallow import ValidationError
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError
from utils.db import db


def _config(id_empresa: str) -> Dict[str, Any]:
    row = db.session.execute(
        text('SELECT * FROM configuracion_contabilidad WHERE id_empresa = :e'),
        {'e': id_empresa},
    ).mappings().first()
    return dict(row) if row else {}


def _cuenta_defecto(id_empresa: str, tipo: str) -> Optional[str]:
    r = db.session.execute(
        text(
            """SELECT public.fn_contab_cuenta_regla(CAST(:e AS uuid), :t, false)"""
        ),
        {'e': id_empresa, 't': tipo},
    ).scalar()
    return str(r) if r else None


def _filtro_tercero(es_cliente: bool) -> str:
    return 't.cliente = true' if es_cliente else 't.proveedor = true'


def _lineas_sql(es_cliente: bool, vinculadas: Optional[bool] = None) -> str:
    extra = ''
    if vinculadas is True:
        extra = ' AND fl.vinculado = true'
    elif vinculadas is False:
        extra = ' AND (fl.vinculado = false OR fl.vinculado IS NULL) AND COALESCE(fl.transferido, false) = false'
    return f"""
        SELECT fl.id_factura_linea, fl.id_factura, fl.id_item, fl.descripcion, fl.cantidad,
               fl.precio_unitario, fl.subtotal, fl.id_cuenta_contable, fl.tasa_iva,
               fl.id_cuenta_sugerida, fl.vinculado, fl.transferido,
               f.numero_factura, f.fecha_factura, f.id_tercero,
               t.nombre AS tercero_nombre, t.codigo_cliente, t.codigo_proveedor, t.pais,
               i.codigo AS ref_producto, i.id_cuenta_venta, i.id_cuenta_compra,
               c.codigo AS cuenta_codigo, c.nombre AS cuenta_nombre
        FROM factura_linea fl
        INNER JOIN factura f ON f.id_factura = fl.id_factura
        INNER JOIN tercero t ON t.id_tercero = f.id_tercero AND t.id_empresa = f.id_empresa
        LEFT JOIN item i ON i.id_item = fl.id_item AND i.id_empresa = f.id_empresa
        LEFT JOIN cuenta_contable c ON c.id_cuenta_contable = fl.id_cuenta_contable
        WHERE f.id_empresa = :emp AND {_filtro_tercero(es_cliente)}
          AND f.estado NOT IN ('BORRADOR', 'ANULADA')
          AND EXTRACT(YEAR FROM f.fecha_factura) = :anio
          {extra}
    """


def resumen_vinculacion(id_empresa: str, anio: int, es_cliente: bool) -> Dict[str, Any]:
    sql = f"""
        SELECT COALESCE(c.codigo, 'SIN CUENTA') AS cuenta,
               EXTRACT(MONTH FROM f.fecha_factura)::int AS mes,
               COUNT(*)::int AS num_lineas,
               COALESCE(SUM(fl.subtotal), 0) AS total
        FROM factura_linea fl
        INNER JOIN factura f ON f.id_factura = fl.id_factura
        INNER JOIN tercero t ON t.id_tercero = f.id_tercero AND t.id_empresa = f.id_empresa
        LEFT JOIN cuenta_contable c ON c.id_cuenta_contable = fl.id_cuenta_contable
        WHERE f.id_empresa = :emp AND {_filtro_tercero(es_cliente)}
          AND EXTRACT(YEAR FROM f.fecha_factura) = :anio
          AND (fl.vinculado = false OR fl.vinculado IS NULL)
        GROUP BY cuenta, mes
        ORDER BY cuenta, mes
    """
    no_vinc = [dict(r) for r in db.session.execute(text(sql), {'emp': id_empresa, 'anio': anio}).mappings()]
    sql2 = sql.replace(
        'AND (fl.vinculado = false OR fl.vinculado IS NULL) AND COALESCE(fl.transferido, false) = false',
        'AND fl.vinculado = true',
    )
    vinc = [dict(r) for r in db.session.execute(text(sql2), {'emp': id_empresa, 'anio': anio}).mappings()]
    return {'no_vinculadas': no_vinc, 'vinculadas': vinc}


def lineas_transferencia(
    id_empresa: str, anio: int, es_cliente: bool, vinculadas: bool
) -> List[Dict[str, Any]]:
    sql = _lineas_sql(es_cliente, vinculadas)
    rows = db.session.execute(text(sql), {'emp': id_empresa, 'anio': anio}).mappings().all()
    return [dict(r) for r in rows]


def _sugerir_cuenta(id_empresa: str, es_cliente: bool, row: Dict[str, Any]) -> Optional[str]:
    if es_cliente and row.get('id_cuenta_venta'):
        return str(row['id_cuenta_venta'])
    if not es_cliente and row.get('id_cuenta_compra'):
        return str(row['id_cuenta_compra'])
    tipo = 'PRODUCTO_VENTA_NACIONAL' if es_cliente else 'PRODUCTO_COMPRA_NACIONAL'
    return _cuenta_defecto(id_empresa, tipo)


def vincular_automatico(id_empresa: str, anio: int, es_cliente: bool) -> Dict[str, Any]:
    cfg = _config(id_empresa)
    if es_cliente and cfg.get('deshabilitar_transferencia_ventas'):
        raise ValidationError({'config': ['Transferencia de ventas deshabilitada']})
    if not es_cliente and cfg.get('deshabilitar_transferencia_compras'):
        raise ValidationError({'config': ['Transferencia de compras deshabilitada']})

    sql = _lineas_sql(es_cliente, False)
    db.session.execute(text('SELECT public.fn_contab_bloquear_empresa(CAST(:e AS uuid))'), {'e': id_empresa})
    rows = db.session.execute(text(sql), {'emp': id_empresa, 'anio': anio}).mappings().all()
    actualizados = 0
    for row in rows:
        cuenta = _sugerir_cuenta(id_empresa, es_cliente, dict(row))
        if not cuenta:
            continue
        db.session.execute(
            text("""SELECT public.sp_contab_vincular_lineas(
                 CAST(:e AS uuid), CAST(:ids AS uuid[]), CAST(:cta AS uuid))"""),
            {'e': id_empresa, 'ids': [str(row['id_factura_linea'])], 'cta': cuenta},
        )
        actualizados += 1
    db.session.commit()
    return {'vinculados': actualizados}


def vincular_lineas(id_empresa: str, ids_lineas: List[str], id_cuenta: str) -> Dict[str, Any]:
    if not ids_lineas or not id_cuenta:
        raise ValidationError({'campos': ['ids_lineas e id_cuenta_contable obligatorios']})
    try:
        actualizados = db.session.execute(
            text("""SELECT public.sp_contab_vincular_lineas(
                 CAST(:e AS uuid), CAST(:ids AS uuid[]), CAST(:cta AS uuid))"""),
            {'e': id_empresa, 'ids': ids_lineas, 'cta': id_cuenta},
        ).scalar_one()
        db.session.commit()
        return {'actualizados': int(actualizados)}
    except DBAPIError as exc:
        db.session.rollback()
        if getattr(exc.orig, 'pgcode', None) == 'P0001':
            raise ValidationError({'contabilidad': [exc.orig.diag.message_primary]}) from exc
        raise
    except Exception:
        db.session.rollback()
        raise


def cambiar_cuenta_lineas(id_empresa: str, ids_lineas: List[str], id_cuenta: str) -> Dict[str, Any]:
    return vincular_lineas(id_empresa, ids_lineas, id_cuenta)


def preview_registro(
    id_empresa: str, origen: str, desde: str, hasta: str
) -> List[Dict[str, Any]]:
    if origen == 'banco':
        return _preview_banco(id_empresa, desde, hasta)
    es_cliente = origen == 'ventas'
    sql = """
        SELECT f.fecha_factura AS fecha, f.numero_factura AS doc_ref,
               c.codigo AS cuenta_codigo, NULL::text AS subcuenta,
               COALESCE(fl.descripcion, '') AS etiqueta,
               CASE WHEN :es_cliente THEN 0 ELSE fl.subtotal END AS debe,
               CASE WHEN :es_cliente THEN fl.subtotal ELSE 0 END AS haber,
               NULL::text AS forma_pago
        FROM factura_linea fl
        INNER JOIN factura f ON f.id_factura = fl.id_factura
        INNER JOIN tercero t ON t.id_tercero = f.id_tercero AND t.id_empresa = f.id_empresa
        INNER JOIN cuenta_contable c ON c.id_cuenta_contable = fl.id_cuenta_contable
        WHERE f.id_empresa = :emp AND fl.vinculado = true AND fl.transferido = false
          AND f.fecha_factura >= :desde AND f.fecha_factura <= :hasta
          AND """ + (_filtro_tercero(es_cliente)) + """
        ORDER BY f.fecha_factura, f.numero_factura
    """
    rows = db.session.execute(
        text(sql), {'emp': id_empresa, 'desde': desde, 'hasta': hasta, 'es_cliente': es_cliente}
    ).mappings().all()
    return [dict(r) for r in rows]


def _preview_banco(
    id_empresa: str, desde: str, hasta: str, numero_documento: Optional[str] = None
) -> List[Dict[str, Any]]:
    cfg = _config(id_empresa)
    extra = ' AND mb.conciliado = true' if cfg.get('solo_lineas_conciliadas_extracto') else ''
    if numero_documento:
        extra = " AND mb.numero_documento = :doc"
    sql = f"""
        SELECT mb.fecha_movimiento AS fecha, mb.numero_documento AS doc_ref,
               c.codigo AS cuenta_codigo, NULL::text AS subcuenta,
               mb.concepto AS etiqueta, mb.tipo_movimiento AS forma_pago,
               CASE WHEN UPPER(mb.tipo_movimiento) IN ('INGRESO', 'ABONO', 'DEPOSITO', 'CREDITO', 'TRANSFERENCIA_ENTRADA') THEN ABS(mb.monto) ELSE 0 END AS debe,
               CASE WHEN UPPER(mb.tipo_movimiento) IN ('EGRESO', 'CARGO', 'RETIRO', 'DEBITO', 'TRANSFERENCIA_SALIDA') THEN ABS(mb.monto) ELSE 0 END AS haber
        FROM movimiento_bancario mb
        INNER JOIN cuenta_bancaria cb ON cb.id_cuenta_bancaria = mb.id_cuenta_bancaria AND cb.id_empresa = mb.id_empresa
        LEFT JOIN cuenta_contable c ON c.id_cuenta_contable = cb.id_cuenta_contable
        WHERE mb.id_empresa = :emp AND mb.id_asiento_contable IS NULL
          AND mb.fecha_movimiento >= :desde AND mb.fecha_movimiento <= :hasta
          AND lower(mb.tipo_movimiento) <> 'reversa' AND mb.id_movimiento_reversado IS NULL
          AND NOT EXISTS (SELECT 1 FROM movimiento_bancario r WHERE r.id_empresa=mb.id_empresa AND r.id_movimiento_reversado=mb.id_movimiento_bancario)
          {extra}
        ORDER BY mb.fecha_movimiento
    """
    params: Dict[str, Any] = {'emp': id_empresa, 'desde': desde, 'hasta': hasta}
    if numero_documento:
        params['doc'] = numero_documento
    rows = db.session.execute(text(sql), params).mappings().all()
    return [dict(r) for r in rows]


def ejecutar_registro(id_empresa: str, origen: str, desde: str, hasta: str) -> Dict[str, Any]:
    if origen == 'ventas':
        return _registro_facturas(id_empresa, True, desde, hasta, 'VT')
    if origen == 'compras':
        return _registro_facturas(id_empresa, False, desde, hasta, 'AC')
    if origen == 'banco':
        return _registro_banco(id_empresa, desde, hasta)
    raise ValidationError({'origen': ['Origen inválido']})


def procesar_factura_cliente(id_empresa: str, id_factura: str) -> Dict[str, Any]:
    return _procesar_factura(id_empresa, id_factura, es_cliente=True)


def procesar_factura_proveedor(id_empresa: str, id_factura: str) -> Dict[str, Any]:
    return _procesar_factura(id_empresa, id_factura, es_cliente=False)


def _procesar_factura(id_empresa: str, id_factura: str, es_cliente: bool) -> Dict[str, Any]:
    try:
        db.session.execute(text('SELECT public.fn_contab_bloquear_empresa(CAST(:e AS uuid))'), {'e': id_empresa})
        return _procesar_factura_en_transaccion(id_empresa, id_factura, es_cliente)
    except DBAPIError as exc:
        db.session.rollback()
        if getattr(exc.orig, 'pgcode', None) == 'P0001':
            raise ValidationError({'contabilidad': [exc.orig.diag.message_primary]}) from exc
        raise
    except Exception:
        db.session.rollback()
        raise


def _procesar_factura_en_transaccion(id_empresa: str, id_factura: str, es_cliente: bool, *, confirmar: bool = True) -> Dict[str, Any]:
    rol = 't.cliente = true' if es_cliente else 't.proveedor = true'
    etiqueta = 'cliente' if es_cliente else 'proveedor'
    fac = db.session.execute(
        text(
            f"""SELECT f.id_factura, f.fecha_factura, f.estado, f.numero_factura
               FROM factura f
               INNER JOIN tercero t ON t.id_tercero = f.id_tercero AND t.id_empresa = f.id_empresa
               WHERE f.id_factura = :f AND f.id_empresa = :e AND {rol} FOR UPDATE OF f"""
        ),
        {'f': id_factura, 'e': id_empresa},
    ).mappings().first()
    if not fac:
        raise ValidationError({'id_factura': [f'Factura {etiqueta} no encontrada']})
    if fac['estado'] in ('BORRADOR', 'ANULADA'):
        raise ValidationError({'estado': [f'Estado {fac["estado"]} no contabilizable']})

    fecha = fac['fecha_factura']
    if hasattr(fecha, 'isoformat'):
        fecha_str = fecha.isoformat()
    else:
        fecha_str = str(fecha)[:10]


    col_item = 'i.id_cuenta_venta' if es_cliente else 'i.id_cuenta_compra'
    tipo_def = 'PRODUCTO_VENTA_NACIONAL' if es_cliente else 'PRODUCTO_COMPRA_NACIONAL'
    lineas = db.session.execute(
        text(
            f"""SELECT fl.id_factura_linea, fl.id_item, fl.vinculado, fl.transferido,
                      fl.id_cuenta_contable, {col_item} AS id_cuenta_item
               FROM factura_linea fl
               LEFT JOIN item i ON i.id_item = fl.id_item AND i.id_empresa = :e
               WHERE fl.id_factura = :f AND (fl.transferido = false OR fl.transferido IS NULL)"""
        ),
        {'f': id_factura, 'e': id_empresa},
    ).mappings().all()

    vinculados = 0
    for row in lineas:
        if row.get('vinculado') and row.get('id_cuenta_contable'):
            continue
        cuenta = str(row['id_cuenta_item']) if row.get('id_cuenta_item') else None
        if not cuenta:
            cuenta = _cuenta_defecto(id_empresa, tipo_def)
        if not cuenta:
            continue
        db.session.execute(
            text("""SELECT public.sp_contab_vincular_lineas(
                 CAST(:e AS uuid), CAST(:ids AS uuid[]), CAST(:cta AS uuid))"""),
            {'e': id_empresa, 'ids': [str(row['id_factura_linea'])], 'cta': cuenta},
        )
        vinculados += 1
    db.session.flush()

    diario = 'VT' if es_cliente else 'AC'
    resultado = _registro_facturas(id_empresa, es_cliente, fecha_str, fecha_str, diario, id_factura=id_factura, confirmar=confirmar)
    return {
        'id_factura': id_factura,
        'numero_factura': fac.get('numero_factura'),
        'lineas_vinculadas': vinculados,
        **resultado,
    }


def procesar_ajuste_inventario(
    id_empresa: str,
    id_origen: str,
    modulo_origen: Optional[str] = None, *, confirmar: bool = True,
) -> Dict[str, Any]:
    """Asiento diario INV para AJUSTE_* sin id_asiento (vía SP)."""
    if not id_origen:
        raise ValidationError({'id_origen': ['Requerido (id_inventario o id_cambio_masivo)']})
    try:
        row = db.session.execute(
            text(
                """SELECT sp_contabilidad_procesar_ajuste_inventario(
                     CAST(:e AS uuid), CAST(:o AS uuid), :m
                   ) AS result"""
            ),
            {'e': id_empresa, 'o': id_origen, 'm': modulo_origen},
        ).fetchone()
        if confirmar:
            db.session.commit()
    except Exception as exc:
        db.session.rollback()
        raise ValidationError({'ajuste_inventario': [str(exc)]}) from exc
    val = row[0] if row else None
    if isinstance(val, str):
        import json

        try:
            val = json.loads(val)
        except Exception:
            pass
    if isinstance(val, dict):
        return val
    return {'asientos_creados': 0, 'raw': val}


def procesar_pago(id_empresa: str, id_pago: str, *, confirmar: bool = True) -> Dict[str, Any]:
    """El movimiento, asiento y vínculo del pago se registran en una sola transacción."""
    try:
        pago = db.session.execute(text("""SELECT numero_pago,fecha_pago FROM pago
            WHERE id_empresa=CAST(:e AS uuid) AND id_pago=CAST(:p AS uuid)"""),
            {'e': id_empresa, 'p': id_pago}).mappings().first()
        if not pago:
            raise ValidationError({'id_pago': ['Pago no encontrado']})
        resultado = _registro_banco(id_empresa, pago['fecha_pago'], pago['fecha_pago'], id_pago=id_pago, confirmar=confirmar)
        return {'id_pago': id_pago, 'numero_pago': pago['numero_pago'], **resultado}
    except Exception:
        db.session.rollback()
        raise


def _registro_facturas(
    id_empresa: str,
    es_cliente: bool,
    desde: str,
    hasta: str,
    codigo_diario: str,
    id_factura: Optional[str] = None, *, confirmar: bool = True,
) -> Dict[str, Any]:
    try:
        resultado = db.session.execute(
            text("""SELECT public.sp_contab_registrar_facturas(
                 CAST(:e AS uuid), :cliente, CAST(:desde AS date), CAST(:hasta AS date),
                 :diario, CAST(:factura AS uuid))"""),
            {'e': id_empresa, 'cliente': es_cliente, 'desde': desde,
             'hasta': hasta, 'diario': codigo_diario, 'factura': id_factura},
        ).scalar_one()
        if confirmar:
            db.session.commit()
        return {'asientos_creados': int(resultado)}
    except DBAPIError as exc:
        db.session.rollback()
        if getattr(exc.orig, 'pgcode', None) == 'P0001':
            raise ValidationError({'contabilidad': [exc.orig.diag.message_primary]}) from exc
        raise
    except Exception:
        db.session.rollback()
        raise


def _registro_banco(
    id_empresa: str, desde: str, hasta: str, id_pago: Optional[str] = None, *, confirmar: bool = True,
) -> Dict[str, Any]:
    try:
        resultado = db.session.execute(text("""SELECT public.sp_contab_registrar_banco(
            CAST(:e AS uuid),CAST(:d AS date),CAST(:h AS date),CAST(:p AS uuid))"""),
            {'e': id_empresa, 'd': desde, 'h': hasta, 'p': id_pago}).scalar_one()
        if confirmar:
            db.session.commit()
        return resultado
    except DBAPIError as exc:
        db.session.rollback()
        if getattr(exc.orig, 'pgcode', None) == 'P0001':
            raise ValidationError({'contabilidad': [exc.orig.diag.message_primary]}) from exc
        raise
    except Exception:
        db.session.rollback()
        raise


def exportar_documentos_origen(
    id_empresa: str, desde: str, hasta: str, tipos: List[str]
) -> Dict[str, Any]:
    cfg = _config(id_empresa)
    sep = cfg.get('separador_columnas') or ','
    lines: List[str] = []
    header = sep.join(['tipo', 'numero', 'fecha', 'tercero', 'subtotal', 'estado'])
    lines.append(header)

    if 'facturas' in tipos or 'facturas_cliente' in tipos:
        rows = db.session.execute(
            text(
                """SELECT 'factura_cliente' AS tipo, f.numero_factura, f.fecha_factura,
                          t.nombre, f.subtotal, f.estado
                   FROM factura f INNER JOIN tercero t ON t.id_tercero = f.id_tercero AND t.id_empresa = f.id_empresa
                   WHERE f.id_empresa = :e AND t.cliente = true
                     AND f.fecha_factura >= :d AND f.fecha_factura <= :h"""
            ),
            {'e': id_empresa, 'd': desde, 'h': hasta},
        ).mappings().all()
        for r in rows:
            lines.append(sep.join([str(r[k] or '') for k in ('tipo', 'numero_factura', 'fecha_factura', 'nombre', 'subtotal', 'estado')]))

    if 'facturas_proveedor' in tipos:
        rows = db.session.execute(
            text(
                """SELECT 'factura_proveedor' AS tipo, f.numero_factura, f.fecha_factura,
                          t.nombre, f.subtotal, f.estado
                   FROM factura f INNER JOIN tercero t ON t.id_tercero = f.id_tercero AND t.id_empresa = f.id_empresa
                   WHERE f.id_empresa = :e AND t.proveedor = true
                     AND f.fecha_factura >= :d AND f.fecha_factura <= :h"""
            ),
            {'e': id_empresa, 'd': desde, 'h': hasta},
        ).mappings().all()
        for r in rows:
            lines.append(sep.join([str(r[k] or '') for k in ('tipo', 'numero_factura', 'fecha_factura', 'nombre', 'subtotal', 'estado')]))

    csv_content = '\n'.join(lines)
    return {'csv': csv_content, 'total_lineas': len(lines) - 1, 'formato': 'csv'}
