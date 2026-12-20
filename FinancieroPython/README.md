# FinancieroPython — financiero

Escritura de facturas cliente/proveedor, pagos, notas y otros documentos financieros.

## Arquitectura y responsabilidad

- Python / Flask, REST `/api/*`, SQLAlchemy y validación del dominio. PostgreSQL compartido.
- Puerto en Compose: **5001**; perfil: **Dev + Prod**.
- `frontReact → gateway-api:3002 → FinancieroPython`. El canal habitual de lectura es [FinancieroNestJs](../FinancieroNestJs/README.md) (GraphQL).
- La UI no accede a la base ni a este servicio directamente. Las operaciones multiempresa deben usar empresa/usuario efectivos, no confiar en un identificador de cliente sin validación.
- Convención del proyecto: [SP/funciones nombradas](../docs/ACCESO_BD_SOLO_SP.md) para nuevos accesos desde Python; el código vigente puede incluir ORM o SQL parametrizado pendiente de adecuación.

## Organización

- `api/factura_cliente_routes.py`, `factura_proveedor_routes.py`, `pago_routes.py`, `pendientes_routes.py`.
- `services/factura_cliente_service.py`, `factura_calc.py`, `pago_service.py`.
- `services/rabbit_publisher.py`: encolar Outbox y publicar correo.

## Contabilización (fase 3)

Al validar una factura (cliente o proveedor), registrar un pago, validar documentos soportados
o registrar/cancelar un préstamo se encola el evento en la **misma transacción** con
`fn_contab_encolar_evento`. La fecha se obtiene de la fuente SQL y el dato incluye identificadores,
no importes enviados por el cliente. Se requiere que el préstamo original esté contabilizado
por el motor antes de cancelarlo. Las facturas y pagos anulados antes del asiento se verifican
en el consumidor. No se genera asiento directamente desde el productor.

El relay publica `financiero.#` a RabbitMQ y ContabilidadWorker consume; los identificadores
no cambian en un reintento. `mail.send` conserva publicación directa (flujo distinto).
Configurar `DATABASE_URL` compartida y `RABBITMQ_URL` para el correo. La migración 18 es
requisito de las nuevas escrituras. Ver [contrato y runbook](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).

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
