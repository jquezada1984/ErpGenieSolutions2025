# ContabilidadPython — motor y escritura contable

API REST de configuración, diarios, plan de cuentas, transferencias, asientos manuales, exportaciones y cierres. También consume eventos mediante el worker.

## Arquitectura y responsabilidad

- Python / Flask, REST `/api/*`, SQLAlchemy y validación del dominio. PostgreSQL compartido.
- Puerto en Compose: **5002**; perfil: **Dev + Prod**.
- `frontReact → gateway-api:3002 → ContabilidadPython`. El canal habitual de lectura es [ContabilidadNestJs](../ContabilidadNestJs/README.md) (GraphQL).
- La UI no accede a la base ni a este servicio directamente. Las operaciones multiempresa deben usar empresa/usuario efectivos, no confiar en un identificador de cliente sin validación.
- Convención del proyecto: [SP/funciones nombradas](../docs/ACCESO_BD_SOLO_SP.md) para nuevos accesos desde Python; el código vigente puede incluir ORM o SQL parametrizado pendiente de adecuación.

## Organización

- `api/asiento_contable_routes.py`, `transferencia_contable_routes.py`, `periodo_contable_routes.py`: rutas principales.
- `services/asiento_contable_service.py`, `transferencia_contable_service.py`, `documento_asiento_service.py`: adaptadores del motor SQL.
- `services/evento_contable_service.py`: normalización, Outbox/Inbox y procesamiento idempotente.
- `utils/empresa_auth.py`: autenticación y empresa efectiva.
- `services/periodo_contable_service.py`, `exportar_contabilidad_service.py`: cierre y exportación.

## Flujos y contratos

| Contrato | Uso |
|---|---|
| GET `/api/periodos-contables/:id/preflight` | Diagnóstico previo al cierre (vía gateway) |
| POST interno `/api/transferencia-contable/procesar-evento` | Worker: evento v1 verificado contra Outbox o legado v0 |
| Rutas de configuración, diarios, plan, asientos y exportaciones | Operaciones de usuario (vía gateway) |

El worker usa `X-Accounting-Worker-Token` y `X-Company-Id`: comparar secreto por entorno
`CONTABILIDAD_WORKER_TOKEN`. Las rutas de usuario verifican JWT HS256 y alcance,
incluyendo ID de usuario y empresa. No exponer el endpoint interno en el gateway.

En consumo: bloqueo transaccional por empresa → verificar Outbox/version/origen →
verificar Inbox → motor de contabilización → persistir Inbox en la misma TX → COMMIT.
Un error revierte ambos; si el evento ya fue procesado retorna éxito sin otro asiento.
El motor valida cuadratura y cuentas/empresa/período; los reversos mantienen trazabilidad.

Cierre mensual: preflight y nueva comprobación SQL con auditoría de usuario; bloquea
pendientes e inconsistencias. Cierre anual: función SQL `sp_contab_cerrar_ejercicio`,
restringida, fuera de API/UI. Las migraciones 18–19 viven en ContabilidadNestJs.
El código de Inbox usa SQL parametrizado para su transacción: deuda frente a la convención
de SP, no un patrón a extrapolar. Ver [manual fases 3–5](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).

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
