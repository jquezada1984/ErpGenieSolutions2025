"""Pruebas aisladas: no conexión a una base de datos."""
import time
from flask import Flask, g
import jwt
import pytest
from utils.empresa_auth import verificar_empresa

EMPRESA = '00000000-0000-4000-8000-000000000001'
OTRA = '00000000-0000-4000-8000-000000000002'
USUARIO = '00000000-0000-4000-8000-000000000003'
SECRET = 'test-only-high-entropy-key-not-used-in-production'


@pytest.fixture
def client(monkeypatch):
    app = Flask(__name__)
    app.config['JWT_SECRET_KEY'] = SECRET
    monkeypatch.setenv('CONTABILIDAD_WORKER_TOKEN', 'test-worker-only')
    app.before_request(verificar_empresa)
    app.add_url_rule('/api/asientos-contables', 'test', lambda: g.empresa_contable)
    app.add_url_rule('/api/transferencia-contable/procesar-factura', 'worker',
                     lambda: g.empresa_contable, methods=['POST'])
    return app.test_client()


def headers(empresa=EMPRESA, scope='EMPRESA', secret=SECRET, expires=None):
    token = jwt.encode({'sub': USUARIO, 'id_empresa': EMPRESA, 'scope_acceso': scope,
                        'exp': expires or time.time() + 300}, secret, algorithm='HS256')
    return {'Authorization': f'Bearer {token}', 'X-Company-Id': empresa}


def test_sin_token(client):
    assert client.get('/api/asientos-contables', headers={'X-Company-Id': EMPRESA}).status_code == 401


def test_jwt_falso(client):
    assert client.get('/api/asientos-contables', headers=headers(secret='forged-secret-32-bytes-long-for-test')).status_code == 401


def test_empresa_ajena(client):
    assert client.get('/api/asientos-contables', headers=headers(OTRA)).status_code == 403


def test_empresa_propia(client):
    assert client.get('/api/asientos-contables', headers=headers()).data.decode() == EMPRESA


def test_global(client):
    assert client.get('/api/asientos-contables', headers=headers(OTRA, 'GLOBAL')).data.decode() == OTRA


def test_usuario_header_suplantado(client):
    h = headers()
    h['X-User-Id'] = OTRA
    assert client.get('/api/asientos-contables', headers=h).status_code == 403


def test_worker_sin_token(client):
    assert client.post('/api/transferencia-contable/procesar-factura', headers=headers()).status_code == 401


def test_worker_autorizado(client):
    h = {'X-Company-Id': EMPRESA, 'X-Accounting-Worker-Token': 'test-worker-only'}
    assert client.post('/api/transferencia-contable/procesar-factura', headers=h).data.decode() == EMPRESA
    assert client.get('/api/asientos-contables', headers=h).status_code == 401
