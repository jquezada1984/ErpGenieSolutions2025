"""pedido_service propaga id_empresa / user_id al SP (mock)."""
from __future__ import annotations

from unittest.mock import patch

from services import pedido_service


def test_crear_pedido_pasa_id_empresa():
    with patch(
        'services.pedido_service.sp_repo.sp_com_pedido_proveedor_crear',
        return_value={'id_pedido_proveedor': 'p1'},
    ) as sp:
        out = pedido_service.crear_pedido(
            {
                'id_tercero': 'ter-1',
                'fecha_pedido': '2026-11-29',
                'lineas': [
                    {
                        'id_item': 'item-1',
                        'descripcion': 'Producto',
                        'cantidad': 2,
                        'precio_unitario': 10,
                    }
                ],
            },
            id_empresa='emp-ctx',
            user_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        )
    assert out['id_pedido_proveedor'] == 'p1'
    kwargs = sp.call_args[0][0]
    assert kwargs['p_id_empresa'] == 'emp-ctx'
    assert kwargs['p_id_tercero'] == 'ter-1'
    assert kwargs['p_user_id'] == 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
    assert len(kwargs['p_lineas']) == 1


def test_crear_pedido_requiere_id_tercero():
    try:
        pedido_service.crear_pedido(
            {'lineas': []},
            id_empresa='emp-1',
            user_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        )
        assert False, 'debía lanzar ValueError'
    except ValueError as e:
        assert 'id_tercero' in str(e)


def test_validar_pedido_mapea_params():
    with patch(
        'services.pedido_service.sp_repo.sp_com_pedido_proveedor_validar',
        return_value={'estado_pedido': 'PEDIDO'},
    ) as sp:
        pedido_service.validar_pedido(
            'ped-9',
            id_empresa='emp-1',
            user_id='bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        )
    p = sp.call_args[0][0]
    assert p['p_id_empresa'] == 'emp-1'
    assert p['p_id_pedido_proveedor'] == 'ped-9'
    assert p['p_user_id'] == 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'


def test_anular_pedido_mapea_params():
    with patch(
        'services.pedido_service.sp_repo.sp_com_pedido_proveedor_anular',
        return_value={'estado_pedido': 'ANULADO'},
    ) as sp:
        pedido_service.anular_pedido(
            'ped-8',
            id_empresa='emp-a',
            user_id='cccccccc-cccc-cccc-cccc-cccccccccccc',
        )
    p = sp.call_args[0][0]
    assert p['p_id_empresa'] == 'emp-a'
    assert p['p_id_pedido_proveedor'] == 'ped-8'


def test_recepcion_desde_pedido_pasa_lineas():
    with patch(
        'services.pedido_service.sp_repo.sp_com_recepcion_desde_pedido',
        return_value={'id_recepcion': 'r1'},
    ) as sp:
        out = pedido_service.recepcion_desde_pedido(
            'ped-1',
            {
                'fecha_recepcion': '2026-11-30',
                'lineas': [
                    {
                        'id_pedido_proveedor_linea': 'lin-1',
                        'id_almacen': 'alm-1',
                        'cantidad': 1,
                    }
                ],
            },
            id_empresa='emp-r',
            user_id='dddddddd-dddd-dddd-dddd-dddddddddddd',
        )
    assert out['id_recepcion'] == 'r1'
    p = sp.call_args[0][0]
    assert p['p_id_empresa'] == 'emp-r'
    assert p['p_id_pedido_proveedor'] == 'ped-1'
    assert len(p['p_lineas']) == 1


def test_recepcion_requiere_lineas():
    try:
        pedido_service.recepcion_desde_pedido(
            'ped-1',
            {'lineas': []},
            id_empresa='emp-1',
            user_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        )
        assert False, 'debía lanzar ValueError'
    except ValueError as e:
        assert 'lineas' in str(e)
