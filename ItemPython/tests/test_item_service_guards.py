"""Smoke de módulos de servicio Item (import ligero)."""


def test_item_schema_importable():
    from schemas.item_schema import ItemCreateSchema

    schema = ItemCreateSchema()
    assert schema is not None


def test_item_service_module_importable():
    import services.item_service as svc

    assert hasattr(svc, 'servicio_crear_item')
    assert hasattr(svc, 'servicio_actualizar_item')
