"""Pruebas del adaptador, sin conexión real a PostgreSQL."""
import json
from types import SimpleNamespace
from unittest.mock import Mock

import pytest
from marshmallow import ValidationError
from sqlalchemy.exc import DBAPIError

from services import asiento_contable_service as svc

A = '00000000-0000-4000-8000-000000000001'
B = '00000000-0000-4000-8000-000000000002'
C = '00000000-0000-4000-8000-000000000003'


@pytest.mark.parametrize('value', ['NaN', 'Infinity', '-1', '0.001', 'x', '10000000000000'])
def test_invalid_money(value):
    with pytest.raises(ValidationError):
        svc._money(value)


def test_manual_delegates_without_float(monkeypatch):
    run = Mock(return_value=C)
    monkeypatch.setattr(svc, '_ejecutar', run)
    monkeypatch.setattr(svc, '_asiento_out', lambda e, a: {'id': a})
    result = svc.crear_asiento_manual(A, {'id_diario_contable': B, 'fecha_asiento': '2026-12-18',
        'concepto': 'Manual', 'id_solicitud': C, 'movimientos': [
            {'id_cuenta_contable': A, 'debe': '0.10'},
            {'id_cuenta_contable': B, 'haber': '0.10'}]}, C)
    sql, params = run.call_args.args
    assert 'sp_contab_crear_asiento' in sql
    assert params['t'] == 'MANUAL' and params['o'] == C and params['u'] == C
    assert json.loads(params['l'])[0]['debe'] == '0.10'
    assert result == {'id': C}


def test_atomic_error_rollback(monkeypatch):
    session = Mock()
    err = Exception('invalid')
    err.pgcode = 'P0001'
    err.diag = SimpleNamespace(message_primary='Periodo cerrado')
    session.execute.side_effect = DBAPIError('sql', {}, err)
    monkeypatch.setattr(svc, 'db', SimpleNamespace(session=session))
    with pytest.raises(ValidationError, match='Periodo cerrado'):
        svc._ejecutar('SELECT motor', {})
    session.rollback.assert_called_once()
    session.commit.assert_not_called()
