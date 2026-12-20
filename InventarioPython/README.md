# InventarioPython — inventario y stock

Comandos de almacenes, saldos, movimientos, transferencias, inventarios físicos, ajustes masivos y lotes.

## Arquitectura y responsabilidad

- Python / Flask, REST `/api/*`, SQLAlchemy y validación del dominio. PostgreSQL compartido.
- Puerto en Compose: **3014**; perfil: **Dev + Prod**. Fuera de Compose, app.py/Dockerfile usan fallback 3012; fijar PORT=3014.
- `frontReact → gateway-api:3002 → InventarioPython`. El canal habitual de lectura es [InventarioNestJs](../InventarioNestJs/README.md) (GraphQL).
- La UI no accede a la base ni a este servicio directamente. Las operaciones multiempresa deben usar empresa/usuario efectivos, no confiar en un identificador de cliente sin validación.
- Convención del proyecto: [SP/funciones nombradas](../docs/ACCESO_BD_SOLO_SP.md) para nuevos accesos desde Python; el código vigente puede incluir ORM o SQL parametrizado pendiente de adecuación.

## Organización

- `api/inventario_routes.py`, `api/stock_routes.py`: API REST.
- `services/inventario_service.py`, `services/stock_service.py`: reglas de negocio.
- `utils/sp.py`: integración transaccional con funciones de BD.

## Ajustes y Contabilidad (fase 3)

Al cerrar inventario físico, completar cambio masivo o registrar un ajuste soportado,
el productor utiliza la función `fn_contab_encolar_evento` antes del mismo commit,
con evento `inventario.ajuste.registrado` y origen `AJUSTE_STOCK` o `CAMBIO_MASIVO_STOCK`.
Si no hay ajustes aplicables no se genera evento. La publicación RabbitMQ corresponde al
[relay Outbox](../ContabilidadWorker/README.md#relay-outbox); el antiguo publicador directo no es
el camino vigente de los ajustes modificados. Contabilidad calcula el asiento por costo según su motor;
no se considera que toda transferencia de stock genere un asiento.

Requiere la migración 18 y esquema vigente de inventario. La escritura y el Outbox deben usar
la misma base PostgreSQL. Ver [runbook](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).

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
