# ItemPython — productos y servicios

Comandos de creación y actualización de ítems, etiquetas y categorías.

## Arquitectura y responsabilidad

- Python / Flask, REST `/api/*`, SQLAlchemy y validación del dominio. PostgreSQL compartido.
- Puerto en Compose: **3012**; perfil: **Dev + Prod**. Al ejecutar `app.py` sin PORT, el fallback es 3005; fijar PORT=3012 para coincidir con Compose.
- `frontReact → gateway-api:3002 → ItemPython`. El canal habitual de lectura es [ItemNestJs](../ItemNestJs/README.md) (GraphQL).
- La UI no accede a la base ni a este servicio directamente. Las operaciones multiempresa deben usar empresa/usuario efectivos, no confiar en un identificador de cliente sin validación.
- Convención del proyecto: [SP/funciones nombradas](../docs/ACCESO_BD_SOLO_SP.md) para nuevos accesos desde Python; el código vigente puede incluir ORM o SQL parametrizado pendiente de adecuación.

## Organización

- `api/item_routes.py`: rutas REST del dominio.
- `services/item_service.py`, `services/etiqueta_categoria_service.py`.
- `migrations/`: cambios de esquema del módulo.

## Integraciones

El catálogo del producto aporta referencias y configuración contable a Inventario/Financiero. Los movimientos de stock se gestionan en InventarioPython, no en este servicio.

## Desarrollo

Desde esta carpeta, con entorno virtual y PostgreSQL de **desarrollo**:

```bash
python -m venv .venv
# Activar el entorno virtual según el sistema operativo.
pip install -r requirements.txt
# Configurar DATABASE_URL, PORT y demás variables de entorno.
python app.py
```

Usar `GET /health` para la comprobación de servicio. Consultar las pruebas en la carpeta del servicio y [TESTING.md](../docs/TESTING.md); no utilizar credenciales ni bases productivas.

[Arquitectura general y mapa de servicios](../README.md) · [Índice técnico](../docs/README.md).
