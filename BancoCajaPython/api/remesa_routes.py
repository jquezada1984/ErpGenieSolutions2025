from flask import Blueprint, request, jsonify
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from utils.db import db

remesa_bp = Blueprint('remesa_bp', __name__)


def _ctx():
    id_empresa = request.headers.get('X-Company-Id') or request.headers.get('x-company-id')
    user_id = request.headers.get('X-User-Id') or request.headers.get('x-user-id')
    return (id_empresa or '').strip(), (user_id or '').strip() or None


def _call(sql: str, params: dict, code=200):
    if request.method == 'OPTIONS':
        return '', 204
    id_empresa, _ = _ctx()
    if not id_empresa:
        return jsonify({'error': 'Falta X-Company-Id'}), 400
    params = {**params, 'e': id_empresa}
    try:
        row = db.session.execute(text(sql), params).fetchone()
        db.session.commit()
        return jsonify({'success': True, 'data': row[0] if row else {}}), code
    except SQLAlchemyError as exc:
        db.session.rollback()
        orig = getattr(exc, 'orig', None)
        return jsonify({'success': False, 'error': str(orig or exc)}), 400
    except Exception as exc:
        db.session.rollback()
        return jsonify({'success': False, 'error': str(exc)}), 400


@remesa_bp.route('/remesa', methods=['POST', 'OPTIONS'])
def crear_remesa():
    body = request.get_json(silent=True) or {}
    _, user_id = _ctx()
    return _call(
        """SELECT sp_banco_remesa_crear(
             CAST(:e AS uuid), CAST(:c AS uuid), CAST(:f AS date),
             CAST(NULLIF(:u, '') AS uuid)
           ) AS result""",
        {
            'c': body.get('id_cuenta_bancaria'),
            'f': body.get('fecha'),
            'u': user_id or '',
        },
        201,
    )


@remesa_bp.route('/remesa/<id_remesa>/pagos', methods=['POST', 'OPTIONS'])
def agregar_pago(id_remesa):
    body = request.get_json(silent=True) or {}
    return _call(
        """SELECT sp_banco_remesa_agregar_pago(
             CAST(:e AS uuid), CAST(:r AS uuid), CAST(:p AS uuid)
           ) AS result""",
        {'r': id_remesa, 'p': body.get('id_pago')},
    )


@remesa_bp.route('/remesa/<id_remesa>/depositar', methods=['POST', 'OPTIONS'])
def depositar(id_remesa):
    return _call(
        """SELECT sp_banco_remesa_depositar(
             CAST(:e AS uuid), CAST(:r AS uuid)
           ) AS result""",
        {'r': id_remesa},
    )


@remesa_bp.route('/remesa/<id_remesa>/anular', methods=['POST', 'OPTIONS'])
def anular(id_remesa):
    return _call(
        """SELECT sp_banco_remesa_anular(
             CAST(:e AS uuid), CAST(:r AS uuid)
           ) AS result""",
        {'r': id_remesa},
    )
