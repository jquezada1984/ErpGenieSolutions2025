"""Invocación de stored procedures / funciones sp_com_* (sin SQL ad-hoc de negocio)."""
from __future__ import annotations

import json
from typing import Any, Dict, Optional

from sqlalchemy import text

from utils.db import db


def _exec_select_json(sql: str, params: Dict[str, Any]) -> Any:
    bind: Dict[str, Any] = {}
    for k, v in params.items():
        if isinstance(v, (dict, list)):
            bind[k] = json.dumps(v, default=str)
        else:
            bind[k] = v
    try:
        row = db.session.execute(text(sql), bind).fetchone()
        db.session.commit()
        if not row:
            return None
        val = row[0]
        if val is None:
            return None
        if isinstance(val, (dict, list)):
            return val
        if isinstance(val, str):
            try:
                return json.loads(val)
            except json.JSONDecodeError:
                return val
        try:
            return dict(val)
        except Exception:
            return val
    except Exception:
        db.session.rollback()
        raise


def sp_com_pedido_proveedor_crear(p: Dict[str, Any]) -> Any:
    return _exec_select_json(
        """
        SELECT sp_com_pedido_proveedor_crear(
          CAST(:p_id_empresa AS uuid),
          CAST(:p_id_tercero AS uuid),
          CAST(:p_fecha_pedido AS date),
          CAST(:p_fecha_entrega_prevista AS date),
          :p_nota_publica,
          :p_nota_interna,
          CAST(:p_lineas AS jsonb),
          CAST(:p_user_id AS uuid)
        ) AS result
        """,
        p,
    )


def sp_com_pedido_proveedor_validar(p: Dict[str, Any]) -> Any:
    return _exec_select_json(
        """
        SELECT sp_com_pedido_proveedor_validar(
          CAST(:p_id_empresa AS uuid),
          CAST(:p_id_pedido_proveedor AS uuid),
          CAST(:p_user_id AS uuid)
        ) AS result
        """,
        p,
    )


def sp_com_pedido_proveedor_anular(p: Dict[str, Any]) -> Any:
    return _exec_select_json(
        """
        SELECT sp_com_pedido_proveedor_anular(
          CAST(:p_id_empresa AS uuid),
          CAST(:p_id_pedido_proveedor AS uuid),
          CAST(:p_user_id AS uuid)
        ) AS result
        """,
        p,
    )


def sp_com_recepcion_desde_pedido(p: Dict[str, Any]) -> Any:
    return _exec_select_json(
        """
        SELECT sp_com_recepcion_desde_pedido(
          CAST(:p_id_empresa AS uuid),
          CAST(:p_id_pedido_proveedor AS uuid),
          CAST(:p_lineas AS jsonb),
          CAST(:p_fecha_recepcion AS date),
          CAST(:p_user_id AS uuid)
        ) AS result
        """,
        p,
    )


def empty_to_none(val: Optional[str]) -> Optional[str]:
    if val is None:
        return None
    s = str(val).strip()
    return s or None
