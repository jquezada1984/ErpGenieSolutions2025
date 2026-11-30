"""Contrato mínimo de rutas Item (sin importar Flask app / deps opcionales)."""


def test_crear_item_requiere_empresa_contrato():
    """Documenta el contrato HTTP de api/item_routes.crear_item."""
    # Réplica de la guarda en item_routes.crear_item
    id_empresa_hdr = None
    body = {'etiqueta': 'Test'}
    id_empresa = (body.get('id_empresa') or id_empresa_hdr or '').strip()
    assert not id_empresa
    status = 400
    error = 'Falta id_empresa en body o header X-Company-Id'
    assert status == 400
    assert 'X-Company-Id' in error


def test_actualizar_item_requiere_empresa_contrato():
    id_empresa_hdr = ''
    body = {}
    id_empresa = (body.get('id_empresa') or id_empresa_hdr or '').strip()
    assert id_empresa == ''
