# TerceroPython — terceros, socios y contactos

API de creación y actualización de terceros, socios y contactos, con alcance multiempresa.

## Arquitectura y responsabilidad

- Python / Flask, REST `/api/*`, SQLAlchemy y validación del dominio. PostgreSQL compartido.
- Puerto en Compose: **3004**; perfil: **Dev + Prod**.
- `frontReact → gateway-api:3002 → TerceroPython`. El canal habitual de lectura es [TerceroNestJs](../TerceroNestJs/README.md) (GraphQL).
- La UI no accede a la base ni a este servicio directamente. Las operaciones multiempresa deben usar empresa/usuario efectivos, no confiar en un identificador de cliente sin validación.
- Convención del proyecto: [SP/funciones nombradas](../docs/ACCESO_BD_SOLO_SP.md) para nuevos accesos desde Python; el código vigente puede incluir ORM o SQL parametrizado pendiente de adecuación.

## Organización

- `api/tercero_routes.py`, `api/socio_routes.py`, `api/contacto_routes.py`.
- `services/tercero_service.py`, `socio_service.py`, `contacto_service.py`.
- Modelos, esquemas y utilidades de base de datos.

## API interna

- POST `/api/tercero`, PUT/PATCH/DELETE `/api/tercero/:id_tercero`.
- POST `/api/socio`, PUT `/api/socio/:id_socio`, PATCH de estado.
- POST `/api/contactos`, GET por tercero o ID, PUT y PATCH de estado.

Los listados habituales se sirven mediante Nest; las rutas GET de contacto y catálogos son excepciones.

## Integraciones

Los datos de terceros son referencias de facturas y pagos en Financiero, y de cuentas auxiliares en Contabilidad. El canal de lectura está en TerceroNestJs, que conserva algunas mutaciones de contacto. Ver [documentación de Terceros](../docs/MODULO_TERCEROS_TECNICO.md).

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
