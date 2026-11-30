"""Servicios de escritura Comercial — pedido proveedor / recepción (solo SP)."""
from __future__ import annotations

from typing import Any, Dict, Optional

from utils import sp as sp_repo


def _uid(user_id: Optional[str]) -> Optional[str]:
    return sp_repo.empty_to_none(user_id)


def crear_pedido(
    body: Dict[str, Any], id_empresa: str, user_id: str
) -> Any:
    id_tercero = sp_repo.empty_to_none(body.get('id_tercero'))
    if not id_tercero:
        raise ValueError('id_tercero es requerido')
    lineas = body.get('lineas') or []
    if not isinstance(lineas, list):
        raise ValueError('lineas debe ser un arreglo')

    return sp_repo.sp_com_pedido_proveedor_crear(
        {
            'p_id_empresa': id_empresa,
            'p_id_tercero': id_tercero,
            'p_fecha_pedido': body.get('fecha_pedido'),
            'p_fecha_entrega_prevista': body.get('fecha_entrega_prevista'),
            'p_nota_publica': body.get('nota_publica'),
            'p_nota_interna': body.get('nota_interna'),
            'p_lineas': lineas,
            'p_user_id': _uid(user_id),
        }
    )


def validar_pedido(
    id_pedido_proveedor: str, id_empresa: str, user_id: str
) -> Any:
    return sp_repo.sp_com_pedido_proveedor_validar(
        {
            'p_id_empresa': id_empresa,
            'p_id_pedido_proveedor': id_pedido_proveedor,
            'p_user_id': _uid(user_id),
        }
    )


def anular_pedido(
    id_pedido_proveedor: str, id_empresa: str, user_id: str
) -> Any:
    return sp_repo.sp_com_pedido_proveedor_anular(
        {
            'p_id_empresa': id_empresa,
            'p_id_pedido_proveedor': id_pedido_proveedor,
            'p_user_id': _uid(user_id),
        }
    )


def recepcion_desde_pedido(
    id_pedido_proveedor: str,
    body: Dict[str, Any],
    id_empresa: str,
    user_id: str,
) -> Any:
    lineas = body.get('lineas') or []
    if not isinstance(lineas, list) or len(lineas) < 1:
        raise ValueError('lineas es requerido (al menos una)')

    return sp_repo.sp_com_recepcion_desde_pedido(
        {
            'p_id_empresa': id_empresa,
            'p_id_pedido_proveedor': id_pedido_proveedor,
            'p_lineas': lineas,
            'p_fecha_recepcion': body.get('fecha_recepcion'),
            'p_user_id': _uid(user_id),
        }
    )
