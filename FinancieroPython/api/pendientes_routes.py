from flask import Blueprint, request, jsonify
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from utils.db import db
from services.rabbit_publisher import encolar_evento_contable


pendientes_bp = Blueprint('fin_pendientes_bp', __name__)


def _empresa():
    return (request.headers.get('X-Company-Id') or request.headers.get('x-company-id') or '').strip()


def _usuario():
    raw = (request.headers.get('X-User-Id') or request.headers.get('x-user-id') or '').strip()
    return raw or None


def _json():
    return request.get_json(silent=True) or {}


def _ejecutar(sql: str, params: dict, on_ok=None):
    if on_ok:
        db.session.execute(text('SELECT public.fn_contab_bloquear_empresa(CAST(:e AS uuid))'), {'e': params['e']})
    row = db.session.execute(text(sql), params).mappings().first()
    if on_ok and row:
        on_ok(dict(row))  # outbox en la MISMA transacción; si falla, no hay commit
    db.session.commit()
    if not row:
        return None
    return dict(row)


def _responder(sql: str, params: dict, code=201, on_ok=None):
    if request.method == 'OPTIONS':
        return '', 204
    if not _empresa():
        return jsonify({'success': False, 'error': 'Falta X-Company-Id'}), 400
    try:
        data = _ejecutar(sql, params, on_ok)
        return jsonify({'success': True, 'data': data}), code
    except SQLAlchemyError as exc:
        db.session.rollback()
        orig = getattr(exc, 'orig', None)
        return jsonify({'success': False, 'error': str(orig or exc)}), 400
    except Exception as exc:
        db.session.rollback()
        return jsonify({'success': False, 'error': str(exc)}), 400


def _id_de(data):
    if not data:
        return None
    return str(data.get('id') or next(iter(data.values()), None) or '')


@pendientes_bp.route('/donaciones', methods=['POST', 'OPTIONS'])
def crear_donacion():
    body = _json()
    return _responder(
        'SELECT fn_fin_donacion_crear(:e, :t, :f, :m, :c, :u) AS id',
        {
            'e': _empresa(),
            't': body.get('id_tercero'),
            'f': body.get('fecha'),
            'm': body.get('monto'),
            'c': body.get('concepto'),
            'u': _usuario(),
        },
    )


@pendientes_bp.route('/donaciones/<id_row>/validar', methods=['POST', 'OPTIONS'])
def validar_donacion(id_row):
    emp = _empresa()

    def _pub(data):
        encolar_evento_contable('financiero.donacion.validada', emp, _id_de(data) or id_row)

    return _responder(
        'SELECT fn_fin_donacion_validar(:e, :id) AS id',
        {'e': emp, 'id': id_row},
        200,
        on_ok=_pub,
    )


@pendientes_bp.route('/pedidos-facturables', methods=['POST', 'OPTIONS'])
def crear_pedido():
    body = _json()
    return _responder(
        'SELECT fn_fin_pedido_crear(:e, :t, :f, :d, :m, :u) AS id',
        {
            'e': _empresa(),
            't': body.get('id_tercero'),
            'f': body.get('fecha'),
            'd': body.get('descripcion'),
            'm': body.get('total'),
            'u': _usuario(),
        },
    )


@pendientes_bp.route('/pedidos-facturables/<id_row>/facturar', methods=['POST', 'OPTIONS'])
def facturar_pedido(id_row):
    body = _json()
    return _responder(
        'SELECT fn_fin_pedido_facturar(:e, :id, :fac) AS id',
        {'e': _empresa(), 'id': id_row, 'fac': body.get('id_factura')},
        200,
    )


@pendientes_bp.route('/prestamos', methods=['POST', 'OPTIONS'])
def crear_prestamo():
    body = _json()
    emp = _empresa()

    def _pub(data):
        encolar_evento_contable('financiero.prestamo.registrado', emp, _id_de(data))

    return _responder(
        'SELECT fn_fin_prestamo_crear(:e, :tipo, :t, :c, :tasa, :plazo, :f, :u) AS id',
        {
            'e': emp,
            'tipo': body.get('tipo'),
            't': body.get('id_tercero'),
            'c': body.get('capital'),
            'tasa': body.get('tasa_anual') or 0,
            'plazo': body.get('plazo_meses'),
            'f': body.get('fecha_inicio'),
            'u': _usuario(),
        },
        on_ok=_pub,
    )


@pendientes_bp.route('/prestamos/<id_row>/cancelar', methods=['POST', 'OPTIONS'])
def cancelar_prestamo(id_row):
    emp = _empresa()

    def _pub(data):
        encolar_evento_contable('financiero.prestamo.cancelado', emp, _id_de(data) or id_row)

    return _responder(
        'SELECT fn_fin_prestamo_cancelar(:e, :id) AS id',
        {'e': emp, 'id': id_row},
        200,
        on_ok=_pub,
    )


@pendientes_bp.route('/nominas-salario', methods=['POST', 'OPTIONS'])
def crear_nomina():
    body = _json()
    return _responder(
        'SELECT fn_fin_nomina_crear(:e, :usr, :p, :bruto, :neto, :u) AS id',
        {
            'e': _empresa(),
            'usr': body.get('id_usuario'),
            'p': body.get('periodo'),
            'bruto': body.get('monto_bruto'),
            'neto': body.get('monto_neto'),
            'u': _usuario(),
        },
    )


@pendientes_bp.route('/nominas-salario/<id_row>/validar', methods=['POST', 'OPTIONS'])
def validar_nomina(id_row):
    emp = _empresa()

    def _pub(data):
        encolar_evento_contable('financiero.nomina.validada', emp, _id_de(data) or id_row)

    return _responder(
        'SELECT fn_fin_nomina_validar(:e, :id) AS id',
        {'e': emp, 'id': id_row},
        200,
        on_ok=_pub,
    )


@pendientes_bp.route('/pagos-varios', methods=['POST', 'OPTIONS'])
def crear_pago_vario():
    body = _json()
    return _responder(
        'SELECT fn_fin_pago_vario_crear(:e, :tipo, :t, :f, :m, :c, :u) AS id',
        {
            'e': _empresa(),
            'tipo': body.get('tipo'),
            't': body.get('id_tercero') or None,
            'f': body.get('fecha'),
            'm': body.get('monto'),
            'c': body.get('concepto'),
            'u': _usuario(),
        },
    )


@pendientes_bp.route('/pagos-varios/<id_row>/validar', methods=['POST', 'OPTIONS'])
def validar_pago_vario(id_row):
    emp = _empresa()

    def _pub(data):
        encolar_evento_contable('financiero.pago_vario.validado', emp, _id_de(data) or id_row)

    return _responder(
        'SELECT fn_fin_pago_vario_validar(:e, :id) AS id',
        {'e': emp, 'id': id_row},
        200,
        on_ok=_pub,
    )


@pendientes_bp.route('/notas-documento', methods=['POST', 'OPTIONS'])
def crear_nota():
    body = _json()
    emp = _empresa()

    def _pub(data):
        encolar_evento_contable('financiero.nota.creada', emp, _id_de(data))

    return _responder(
        'SELECT fn_fin_nota_crear(:e, :tipo, :fac, :f, :motivo, :total, :u) AS id',
        {
            'e': emp,
            'tipo': body.get('tipo'),
            'fac': body.get('id_factura'),
            'f': body.get('fecha'),
            'motivo': body.get('motivo'),
            'total': body.get('total'),
            'u': _usuario(),
        },
        on_ok=_pub,
    )


@pendientes_bp.route('/impuestos-especiales', methods=['POST', 'OPTIONS'])
def crear_impuesto():
    body = _json()
    emp = _empresa()

    def _pub(data):
        encolar_evento_contable('financiero.impuesto.validado', emp, _id_de(data))

    return _responder(
        'SELECT fn_fin_impuesto_crear(:e, :cod, :p, :base, :tasa, :u) AS id',
        {
            'e': emp,
            'cod': body.get('codigo'),
            'p': body.get('periodo'),
            'base': body.get('base'),
            'tasa': body.get('tasa'),
            'u': _usuario(),
        },
        on_ok=_pub,
    )
