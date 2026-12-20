# BancoCajaPython — bancos y cajas

API REST para bancos, cuentas, movimientos, transferencias, conciliación y remesas.

## Arquitectura y responsabilidad

- Python / Flask, REST `/api/*`, SQLAlchemy y validación del dominio. PostgreSQL compartido.
- Puerto en Compose: **3015**; perfil: **Solo Prod**.
- `frontReact → gateway-api:3002 → BancoCajaPython`. El canal habitual de lectura es [BancoCajaNestJs](../BancoCajaNestJs/README.md) (GraphQL).
- La UI no accede a la base ni a este servicio directamente. Las operaciones multiempresa deben usar empresa/usuario efectivos, no confiar en un identificador de cliente sin validación.
- Convención del proyecto: [SP/funciones nombradas](../docs/ACCESO_BD_SOLO_SP.md) para nuevos accesos desde Python; el código vigente puede incluir ORM o SQL parametrizado pendiente de adecuación.

## Organización

- `api/*_routes.py`: organización por subdominio; `services/`: lógica.
- `migrations/`: objetos de BD del módulo.

## Contabilidad

Los movimientos bancarios son origen de contabilización y conciliación. El motor contable
usa el UUID exacto para vincular movimientos y pagos. La migración 19 protege fechas de los
movimientos ante períodos cerrados. No se afirma que BancoCajaPython produzca todos los eventos
Outbox: los productores implantados de fase 3 son FinancieroPython e InventarioPython.
El Compose dev no incluye este servicio; añadir un destino autorizado antes de probar sus rutas.
Ver [Banco y Cajas](../docs/MODULO_BANCO_CAJAS.md).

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
