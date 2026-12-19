"""Asiento automático de documentos financieros vía sp_contab_asiento_documento."""
from __future__ import annotations

import json
from typing import Any, Dict

from marshmallow import ValidationError
from sqlalchemy import text

from utils.db import db

TIPOS_VALIDOS = {
    'NOTA',
    'DONACION',
    'PRESTAMO',
    'PRESTAMO_CANCELAR',
    'NOMINA',
    'PAGO_VARIO',
    'IMPUESTO',
}


def procesar_documento(
    id_empresa: str,
    tipo_documento: str,
    id_documento: str, *, confirmar: bool = True,
) -> Dict[str, Any]:
    tipo = (tipo_documento or '').strip().upper()
    if tipo not in TIPOS_VALIDOS:
        raise ValidationError({'tipo_documento': [f'Tipo no soportado: {tipo_documento}']})
    if not id_documento:
        raise ValidationError({'id_documento': ['Obligatorio']})

    try:
        row = db.session.execute(
            text(
                """SELECT sp_contab_asiento_documento(
                     CAST(:e AS uuid), :t, CAST(:d AS uuid)
                   ) AS result"""
            ),
            {'e': id_empresa, 't': tipo, 'd': id_documento},
        ).fetchone()
        if confirmar:
            db.session.commit()
    except Exception as exc:
        db.session.rollback()
        raise ValidationError({'asiento': [str(exc)]}) from exc

    val = row[0] if row else None
    if isinstance(val, str):
        try:
            val = json.loads(val)
        except Exception:
            pass
    if isinstance(val, dict):
        return val
    return {'raw': val}
