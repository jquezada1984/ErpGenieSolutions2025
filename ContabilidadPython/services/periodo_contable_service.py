from typing import Dict, Any
from marshmallow import ValidationError
from sqlalchemy import text
from utils.db import db
from sqlalchemy.exc import DBAPIError
from models.periodo_contable import PeriodoContable
from schemas.periodo_contable_schema import PeriodoContableCrearSchema, PeriodoContableOutSchema


def _periodo_solapa(id_empresa: str, fecha_inicio, fecha_fin, exclude_id: str | None = None) -> bool:
    q = PeriodoContable.query.filter_by(id_empresa=id_empresa).filter(
        PeriodoContable.fecha_inicio <= fecha_fin,
        PeriodoContable.fecha_fin >= fecha_inicio,
    )
    if exclude_id:
        q = q.filter(PeriodoContable.id_periodo_contable != exclude_id)
    return q.first() is not None


def crear_periodo_contable(id_empresa: str, payload: Dict[str, Any]) -> Dict[str, Any]:
    data = PeriodoContableCrearSchema().load(payload or {})
    if data['fecha_fin'] <= data['fecha_inicio']:
        raise ValidationError({'fecha_fin': ['Debe ser posterior a fecha_inicio']})

    anio = data.get('anio') or data['fecha_inicio'].year
    mes = data.get('mes') or data['fecha_inicio'].month

    db.session.execute(text('SELECT public.fn_contab_bloquear_empresa(CAST(:e AS uuid))'), {'e': id_empresa})
    exists = PeriodoContable.query.filter_by(id_empresa=id_empresa, anio=anio, mes=mes).first()
    if exists:
        db.session.rollback()
        raise ValidationError({'mes': ['Ya existe un periodo para ese año y mes']})

    if _periodo_solapa(id_empresa, data['fecha_inicio'], data['fecha_fin']):
        db.session.rollback()
        raise ValidationError({'fecha_inicio': ['El rango de fechas se solapa con otro periodo']})

    row = PeriodoContable(
        id_empresa=id_empresa,
        anio=anio,
        mes=mes,
        etiqueta=data['etiqueta'],
        fecha_inicio=data['fecha_inicio'],
        fecha_fin=data['fecha_fin'],
        estado='ABIERTO',
    )
    db.session.add(row)
    db.session.commit()
    return PeriodoContableOutSchema().dump(row)


def cerrar_periodo_contable(id_empresa: str, id_periodo: str, id_usuario: str | None) -> Dict[str, Any]:
    try:
        db.session.execute(text("""SELECT public.sp_contab_cerrar_periodo(
            CAST(:e AS uuid),CAST(:p AS uuid),CAST(:u AS uuid))"""),
            {'e': id_empresa, 'p': id_periodo, 'u': id_usuario})
        db.session.commit()
    except DBAPIError as exc:
        db.session.rollback()
        if getattr(exc.orig, 'pgcode', None) == 'P0001':
            raise ValidationError({'estado': [exc.orig.diag.message_primary]}) from exc
        raise
    except Exception:
        db.session.rollback()
        raise
    row = PeriodoContable.query.filter_by(id_periodo_contable=id_periodo,id_empresa=id_empresa).first()
    return PeriodoContableOutSchema().dump(row)


def preflight_cierre(id_empresa: str, id_periodo: str) -> Dict[str, Any]:
    try:
        return db.session.execute(text("""SELECT public.sp_contab_preflight_cierre(
            CAST(:e AS uuid),CAST(:p AS uuid))"""), {'e': id_empresa, 'p': id_periodo}).scalar_one()
    except DBAPIError as exc:
        db.session.rollback()
        if getattr(exc.orig, 'pgcode', None) == 'P0001':
            raise ValidationError({'periodo': [exc.orig.diag.message_primary]}) from exc
        raise
