"""Asientos manuales: adaptador al motor transaccional de PostgreSQL."""
from __future__ import annotations

import json
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from typing import Any, Dict, Optional
from uuid import UUID

from marshmallow import ValidationError
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError
from utils.db import db


def _money(v: Any) -> str:
    try:
        value = Decimal(str(v if v is not None else 0))
        if not value.is_finite() or value < 0 or value >= Decimal('10000000000000') or value != value.quantize(Decimal('0.01')):
            raise ValueError
        return format(value.quantize(Decimal('0.01')), 'f')
    except (ValueError, InvalidOperation) as exc:
        raise ValidationError({'movimientos': ['Importe inválido (máximo dos decimales)']}) from exc


def _uuid(v: Any) -> str:
    try:
        return str(UUID(str(v)))
    except (ValueError, TypeError) as exc:
        raise ValidationError({'id': ['Identificador UUID inválido']}) from exc


def _ejecutar(sql: str, params: dict) -> str:
    try:
        id_asiento = str(db.session.execute(text(sql), params).scalar_one())
        db.session.commit()
        return id_asiento
    except DBAPIError as exc:
        db.session.rollback()
        if getattr(exc.orig, 'pgcode', None) == 'P0001':
            raise ValidationError({'contabilidad': [exc.orig.diag.message_primary]}) from exc
        raise
    except Exception:
        db.session.rollback()
        raise


def _asiento_out(id_empresa: str, id_asiento: str) -> Dict[str, Any]:
    cab = db.session.execute(
        text(
            """SELECT a.*, d.codigo AS codigo_diario, d.nombre AS nombre_diario
               FROM asiento_contable a
               LEFT JOIN diario_contable d ON d.id_diario_contable = a.id_diario_contable
               WHERE a.id_asiento_contable = :id AND a.id_empresa = :e"""
        ),
        {'id': id_asiento, 'e': id_empresa},
    ).mappings().first()
    if not cab:
        raise ValidationError({'id': ['Asiento no encontrado']})
    movs = db.session.execute(
        text(
            """SELECT m.*, c.codigo AS codigo_cuenta, c.nombre AS nombre_cuenta
               FROM movimiento_contable m
               INNER JOIN cuenta_contable c ON c.id_cuenta_contable = m.id_cuenta_contable
               INNER JOIN asiento_contable a ON a.id_asiento_contable = m.id_asiento_contable
               WHERE m.id_asiento_contable = :id AND a.id_empresa = :e
               ORDER BY m.orden"""
        ),
        {'id': id_asiento, 'e': id_empresa},
    ).mappings().all()
    out = dict(cab)
    for k in ('id_asiento_contable', 'id_empresa', 'id_diario_contable', 'reversed_entry_id',
              'id_usuario_creacion', 'id_usuario_aprobacion'):
        if out.get(k) is not None:
            out[k] = str(out[k])
    if out.get('fecha_asiento'):
        out['fecha_asiento'] = str(out['fecha_asiento'])
    out['total_debe'] = float(out.get('total_debe') or 0)
    out['total_haber'] = float(out.get('total_haber') or 0)
    out['movimientos'] = [
        {
            'id_movimiento_contable': str(m['id_movimiento_contable']),
            'id_cuenta_contable': str(m['id_cuenta_contable']),
            'codigo_cuenta': m.get('codigo_cuenta'),
            'nombre_cuenta': m.get('nombre_cuenta'),
            'concepto': m.get('concepto'),
            'debe': float(m.get('debe') or 0),
            'haber': float(m.get('haber') or 0),
            'orden': int(m.get('orden') or 0),
        }
        for m in movs
    ]
    return out


def crear_asiento_manual(
    id_empresa: str, payload: Dict[str, Any], id_usuario: Optional[str] = None,
) -> Dict[str, Any]:
    id_diario = _uuid(payload.get('id_diario_contable'))
    concepto = str(payload.get('concepto') or '').strip()
    referencia = str(payload.get('referencia') or '').strip() or None
    estado = str(payload.get('estado') or 'APROBADO').strip().upper()
    raw = payload.get('fecha_asiento')
    try:
        fecha = raw.date() if isinstance(raw, datetime) else raw if isinstance(raw, date) else date.fromisoformat(str(raw)[:10])
    except ValueError as exc:
        raise ValidationError({'fecha_asiento': ['Fecha inválida']}) from exc
    lineas = payload.get('movimientos') or payload.get('lineas') or []
    if not concepto or not isinstance(lineas, list) or len(lineas) < 2 or estado not in ('BORRADOR', 'APROBADO'):
        raise ValidationError({'asiento': ['Concepto, estado válido y dos movimientos requeridos']})
    if not all(isinstance(l, dict) for l in lineas):
        raise ValidationError({'movimientos': ['Líneas inválidas']})
    try:
        lineas = sorted(enumerate(lineas, 1), key=lambda pair: (int(pair[1].get('orden') or pair[0]), pair[0]))
    except (ValueError, TypeError) as exc:
        raise ValidationError({'movimientos': ['Orden inválido']}) from exc
    normalizadas = [
        {'id_cuenta_contable': _uuid(l.get('id_cuenta_contable')), 'concepto': str(l.get('concepto') or concepto).strip(),
         'debe': _money(l.get('debe')), 'haber': _money(l.get('haber'))}
        for _, l in lineas
    ]
    origen = _uuid(payload['id_solicitud']) if payload.get('id_solicitud') else None
    id_asiento = _ejecutar("""SELECT public.sp_contab_crear_asiento(
        CAST(:e AS uuid),CAST(:d AS uuid),CAST(:f AS date),:c,:r,CAST(:l AS jsonb),
        :s,CAST(:u AS uuid),:t,CAST(:o AS uuid))""",
        {'e': id_empresa, 'd': id_diario, 'f': fecha, 'c': concepto, 'r': referencia,
         'l': json.dumps(normalizadas), 's': estado, 'u': id_usuario, 't': 'MANUAL' if origen else None, 'o': origen})
    return _asiento_out(id_empresa, id_asiento)


def aprobar_asiento(id_empresa: str, id_asiento: str, id_usuario: Optional[str] = None) -> Dict[str, Any]:
    id_asiento = _ejecutar("SELECT public.sp_contab_aprobar_asiento(CAST(:e AS uuid),CAST(:a AS uuid),CAST(:u AS uuid))",
                          {'e': id_empresa, 'a': _uuid(id_asiento), 'u': id_usuario})
    return _asiento_out(id_empresa, id_asiento)


def reversar_asiento(id_empresa: str, id_asiento: str, id_usuario: Optional[str] = None) -> Dict[str, Any]:
    reverso = _ejecutar("SELECT public.sp_contab_reversar_asiento(CAST(:e AS uuid),CAST(:a AS uuid),CAST(:u AS uuid))",
                        {'e': id_empresa, 'a': _uuid(id_asiento), 'u': id_usuario})
    return {'asiento_original': _asiento_out(id_empresa, id_asiento), 'asiento_reverso': _asiento_out(id_empresa, reverso)}
