"""Rutas de módulos pendientes sin base de datos."""
from flask import Flask

from api.pendientes_routes import pendientes_bp


def _client():
    app = Flask(__name__)
    app.register_blueprint(pendientes_bp, url_prefix='/api')
    return app.test_client()


def test_donacion_sin_empresa_responde_400():
    res = _client().post('/api/donaciones', json={'monto': 10})
    assert res.status_code == 400
    assert b'X-Company-Id' in res.data


def test_nota_sin_empresa_responde_400():
    res = _client().post('/api/notas-documento', json={'tipo': 'CREDITO'})
    assert res.status_code == 400


def test_nota_invoca_fn_fin_nota_crear(monkeypatch):
    captured = {"calls": []}

    class Result:
        def mappings(self):
            return self

        def first(self):
            return {'id': 'nota-1'}

    class Session:
        def execute(self, sql, params):
            captured['calls'].append((str(sql),params))
            return Result()

        def commit(self):
            captured['calls'].append(('commit', {}))
            captured['commit'] = True

        def rollback(self):
            captured['rollback'] = True

    import api.pendientes_routes as routes

    monkeypatch.setattr(routes.db, 'session', Session())
    monkeypatch.setattr(routes, 'encolar_evento_contable', lambda *args: captured['calls'].append(('outbox', args)))
    res = _client().post(
        '/api/notas-documento',
        json={
            'tipo': 'DEBITO',
            'id_factura': 'fac-1',
            'fecha': '2026-10-19',
            'motivo': 'Ajuste',
            'total': 25,
        },
        headers={'X-Company-Id': 'emp-1', 'X-User-Id': 'usr-1'},
    )
    assert res.status_code == 201
    assert captured['commit'] is True
    assert 'fn_contab_bloquear_empresa' in captured['calls'][0][0]
    sql, params = captured['calls'][1]
    assert 'fn_fin_nota_crear' in sql
    assert params['tipo'] == 'DEBITO' and params['e'] == 'emp-1' and params['u'] == 'usr-1'
    assert captured['calls'][2][0] == 'outbox'
    assert captured['calls'][3][0] == 'commit'


def test_outbox_error_revierte_documento(mocker):
    import api.pendientes_routes as routes
    session=mocker.Mock()
    session.execute.return_value.mappings.return_value.first.return_value={'id':'nota-1'}
    mocker.patch.object(routes.db,'session',session)
    mocker.patch.object(routes,'encolar_evento_contable',side_effect=RuntimeError('outbox no disponible'))
    res=_client().post('/api/notas-documento',json={'tipo':'CREDITO'},headers={'X-Company-Id':'emp-1'})
    assert res.status_code==400
    session.commit.assert_not_called()
    session.rollback.assert_called_once()
