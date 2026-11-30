from flask import Blueprint, request, jsonify
from sqlalchemy.exc import IntegrityError, SQLAlchemyError

from utils.context import read_request_ctx, resolve_id_empresa, require_user_id
from services import pedido_service as servicio

pedido_bp = Blueprint('pedido_bp', __name__)


def _require_ctx(body=None):
    header_company, user_id, scope = read_request_ctx(request.headers)
    try:
        id_empresa = resolve_id_empresa(header_company, body, scope)
        uid = require_user_id(user_id)
    except ValueError as e:
        return None, None, None, (jsonify({'success': False, 'error': str(e)}), 400)
    return id_empresa, uid, scope, None


def _handle_db_error(e: Exception):
    if isinstance(e, IntegrityError):
        return jsonify({
            'success': False,
            'error': 'Violación de integridad',
            'detail': str(getattr(e, 'orig', e)),
        }), 409
    if isinstance(e, SQLAlchemyError):
        return jsonify({
            'success': False,
            'error': 'Error de base de datos',
            'detail': str(getattr(e, 'orig', e)),
        }), 400
    return jsonify({'success': False, 'error': str(e)}), 400


@pedido_bp.route('/pedidos-proveedor', methods=['POST', 'OPTIONS'])
@pedido_bp.route('/pedidos-proveedor/', methods=['POST', 'OPTIONS'])
def crear_pedido():
    if request.method == 'OPTIONS':
        return '', 204
    body = request.get_json(silent=True) or {}
    id_empresa, user_id, _scope, err = _require_ctx(body)
    if err:
        return err
    try:
        data = servicio.crear_pedido(body, id_empresa=id_empresa, user_id=user_id)
        return jsonify({'success': True, 'data': data}), 201
    except ValueError as e:
        return jsonify({'success': False, 'error': str(e)}), 400
    except Exception as e:
        return _handle_db_error(e)


@pedido_bp.route(
    '/pedidos-proveedor/<string:id_pedido>/validar',
    methods=['POST', 'OPTIONS'],
)
def validar_pedido(id_pedido: str):
    if request.method == 'OPTIONS':
        return '', 204
    body = request.get_json(silent=True) or {}
    id_empresa, user_id, _scope, err = _require_ctx(body)
    if err:
        return err
    try:
        data = servicio.validar_pedido(
            id_pedido, id_empresa=id_empresa, user_id=user_id
        )
        return jsonify({'success': True, 'data': data}), 200
    except ValueError as e:
        return jsonify({'success': False, 'error': str(e)}), 400
    except Exception as e:
        return _handle_db_error(e)


@pedido_bp.route(
    '/pedidos-proveedor/<string:id_pedido>/anular',
    methods=['POST', 'OPTIONS'],
)
def anular_pedido(id_pedido: str):
    if request.method == 'OPTIONS':
        return '', 204
    body = request.get_json(silent=True) or {}
    id_empresa, user_id, _scope, err = _require_ctx(body)
    if err:
        return err
    try:
        data = servicio.anular_pedido(
            id_pedido, id_empresa=id_empresa, user_id=user_id
        )
        return jsonify({'success': True, 'data': data}), 200
    except ValueError as e:
        return jsonify({'success': False, 'error': str(e)}), 400
    except Exception as e:
        return _handle_db_error(e)


@pedido_bp.route(
    '/pedidos-proveedor/<string:id_pedido>/recepcion',
    methods=['POST', 'OPTIONS'],
)
def recepcion_desde_pedido(id_pedido: str):
    if request.method == 'OPTIONS':
        return '', 204
    body = request.get_json(silent=True) or {}
    id_empresa, user_id, _scope, err = _require_ctx(body)
    if err:
        return err
    try:
        data = servicio.recepcion_desde_pedido(
            id_pedido, body, id_empresa=id_empresa, user_id=user_id
        )
        return jsonify({'success': True, 'data': data}), 201
    except ValueError as e:
        return jsonify({'success': False, 'error': str(e)}), 400
    except Exception as e:
        return _handle_db_error(e)
