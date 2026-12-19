"""Autenticación y empresa efectivos para el microservicio contable."""
import hmac
import os
from uuid import UUID
from jwt import decode, InvalidTokenError
from flask import jsonify, request, current_app, g

_WORKER_PATHS = {
    '/api/transferencia-contable/procesar-factura',
    '/api/transferencia-contable/procesar-evento',
    '/api/transferencia-contable/procesar-pago',
    '/api/transferencia-contable/procesar-documento',
    '/api/transferencia-contable/procesar-ajuste-inventario',
}


def _uuid(value):
    try:
        return str(UUID(str(value)))
    except (ValueError, TypeError, AttributeError):
        return None


def verificar_empresa():
    if request.method == 'OPTIONS' or not request.path.startswith('/api/'):
        return None
    empresa = _uuid(request.headers.get('X-Company-Id'))
    if request.path in _WORKER_PATHS:
        esperado = os.getenv('CONTABILIDAD_WORKER_TOKEN', '')
        recibido = request.headers.get('X-Accounting-Worker-Token', '')
        if not esperado or not hmac.compare_digest(esperado, recibido):
            return jsonify({'error': 'Credencial interna requerida'}), 401
        if not empresa:
            return jsonify({'error': 'Empresa inválida'}), 400
        g.empresa_contable = empresa
        return None

    auth = request.headers.get('Authorization', '').split()
    if len(auth) != 2 or auth[0].lower() != 'bearer':
        return jsonify({'error': 'Autenticación requerida'}), 401
    try:
        claims = decode(auth[1], current_app.config['JWT_SECRET_KEY'],
                        algorithms=['HS256'], options={'require': ['exp', 'sub', 'id_empresa']})
    except InvalidTokenError:
        return jsonify({'error': 'Token inválido'}), 401
    asignada = _uuid(claims['id_empresa'])
    usuario = _uuid(claims['sub'])
    if not asignada or not usuario:
        return jsonify({'error': 'Token inválido'}), 401
    if not empresa or (claims.get('scope_acceso') != 'GLOBAL' and empresa != asignada):
        return jsonify({'error': 'Empresa no autorizada'}), 403
    if request.headers.get('X-User-Id') and _uuid(request.headers.get('X-User-Id')) != usuario:
        return jsonify({'error': 'Usuario no autorizado'}), 403
    if request.path.startswith('/api/modelos-planes-contables') and request.method != 'GET' and claims.get('scope_acceso') != 'GLOBAL':
        return jsonify({'error': 'Catálogo global: permiso requerido'}), 403
    g.empresa_contable = empresa
    g.usuario_contable = usuario
    return None
