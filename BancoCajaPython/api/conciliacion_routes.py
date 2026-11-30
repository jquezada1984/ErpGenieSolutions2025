from flask import Blueprint, request, jsonify
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from utils.db import db

conciliacion_bp = Blueprint('conciliacion_bp', __name__)


def _ctx():
    id_empresa = request.headers.get('X-Company-Id') or request.headers.get('x-company-id')
    user_id = request.headers.get('X-User-Id') or request.headers.get('x-user-id')
    return (id_empresa or '').strip(), (user_id or '').strip() or None


@conciliacion_bp.route('/conciliacion-bancaria', methods=['POST', 'OPTIONS'])
def conciliar():
    if request.method == 'OPTIONS':
        return '', 204
    id_empresa, user_id = _ctx()
    if not id_empresa:
        return jsonify({'error': 'Falta X-Company-Id'}), 400
    body = request.get_json(silent=True) or {}
    ids = [str(x) for x in (body.get('ids_movimientos') or []) if x]
    ids_csv = ','.join(ids)
    try:
        row = db.session.execute(
            text(
                """SELECT sp_banco_conciliar(
                     CAST(:e AS uuid), CAST(:c AS uuid), CAST(:p AS uuid),
                     :saldo,
                     CASE WHEN :ids = '' THEN ARRAY[]::uuid[]
                          ELSE string_to_array(:ids, ',')::uuid[] END,
                     CAST(NULLIF(:u, '') AS uuid)
                   ) AS result"""
            ),
            {
                'e': id_empresa,
                'c': body.get('id_cuenta_bancaria'),
                'p': body.get('id_periodo_contable'),
                'saldo': body.get('saldo_banco'),
                'ids': ids_csv,
                'u': user_id or '',
            },
        ).fetchone()
        db.session.commit()
        val = row[0] if row else {}
        return jsonify({'success': True, 'data': val}), 200
    except SQLAlchemyError as exc:
        db.session.rollback()
        orig = getattr(exc, 'orig', None)
        return jsonify({'success': False, 'error': str(orig or exc)}), 400
    except Exception as exc:
        db.session.rollback()
        return jsonify({'success': False, 'error': str(exc)}), 400


@conciliacion_bp.route(
    '/conciliacion-bancaria/<id_conc>/reabrir', methods=['POST', 'OPTIONS']
)
def reabrir(id_conc):
    if request.method == 'OPTIONS':
        return '', 204
    id_empresa, _ = _ctx()
    if not id_empresa:
        return jsonify({'error': 'Falta X-Company-Id'}), 400
    try:
        row = db.session.execute(
            text(
                """SELECT sp_banco_conciliar_reabrir(
                     CAST(:e AS uuid), CAST(:c AS uuid)
                   ) AS result"""
            ),
            {'e': id_empresa, 'c': id_conc},
        ).fetchone()
        db.session.commit()
        return jsonify({'success': True, 'data': row[0] if row else {}}), 200
    except SQLAlchemyError as exc:
        db.session.rollback()
        orig = getattr(exc, 'orig', None)
        return jsonify({'success': False, 'error': str(orig or exc)}), 400
    except Exception as exc:
        db.session.rollback()
        return jsonify({'success': False, 'error': str(exc)}), 400
