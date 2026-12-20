# ComercialPython — compras y recepciones

Comandos REST para el ciclo de pedidos a proveedor y recepciones soportadas.

## Arquitectura y responsabilidad

- Python / Flask, REST `/api/*`, SQLAlchemy y validación del dominio. PostgreSQL compartido.
- Puerto en Compose: **3020**; perfil: **Dev + Prod**.
- `frontReact → gateway-api:3002 → ComercialPython`. El canal habitual de lectura es [ComercialNestJs](../ComercialNestJs/README.md) (GraphQL).
- La UI no accede a la base ni a este servicio directamente. Las operaciones multiempresa deben usar empresa/usuario efectivos, no confiar en un identificador de cliente sin validación.
- Convención del proyecto: [SP/funciones nombradas](../docs/ACCESO_BD_SOLO_SP.md) para nuevos accesos desde Python; el código vigente puede incluir ORM o SQL parametrizado pendiente de adecuación.

## Organización

- `api/pedido_routes.py`: endpoints de creación y acciones sobre pedidos.
- `services/pedido_service.py`: reglas/operaciones.

## Integraciones

Identifica empresa y proveedor; los servicios de Item y Terceros son referencias del negocio. La lectura corresponde a ComercialNestJs. La contabilización automática de las fases 3–5 no incorpora un productor Outbox de ComercialPython.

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
