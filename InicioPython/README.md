# InicioPython — configuración e inicio

API de comandos para configuración, empresas, sucursales, perfiles, menús, entidades, usuarios y catálogos de inicio.

## Arquitectura y responsabilidad

- Python / Flask, REST `/api/*`, SQLAlchemy y validación del dominio. PostgreSQL compartido.
- Puerto en Compose: **5000 interno; 5003 host dev, 5000 host prod**; perfil: **Dev + Prod**.
- `frontReact → gateway-api:3002 → InicioPython`. El canal habitual de lectura es [InicioNestJs](../InicioNestJs/README.md) (GraphQL).
- La UI no accede a la base ni a este servicio directamente. Las operaciones multiempresa deben usar empresa/usuario efectivos, no confiar en un identificador de cliente sin validación.
- Convención del proyecto: [SP/funciones nombradas](../docs/ACCESO_BD_SOLO_SP.md) para nuevos accesos desde Python; el código vigente puede incluir ORM o SQL parametrizado pendiente de adecuación.

## Organización

- `app.py`: registro de blueprints y configuración Flask.
- `api/`: rutas de configuración, empresas, entidades, catálogo, menú, perfil, sucursal y usuario.
- `services/` y `repositories/`: reglas y persistencia; `migrations/`: SQL de este dominio.

## Alcance

Las escrituras de identidad y alcance deben corresponder al usuario autenticado; gestionar GLOBAL/EMPRESA según las reglas. Ver [menú/permisos](../docs/MENU_Y_PERMISOS.md).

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
