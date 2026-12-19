# ContabilidadWorker y Outbox Relay

El productor guarda su documento y su evento Outbox en la misma transacción PostgreSQL.
El relay publica el evento persistente en `erp.events` y marca el envío únicamente al recibir
publisher confirm. El worker consume `erp.accounting` y llama al endpoint interno
`/api/transferencia-contable/procesar-evento`: asiento, vínculo de origen e Inbox se confirman
juntos. Solo después envía ACK. La repetición del mismo UUID no genera otros asientos.

- `RABBITMQ_URL`: broker autorizado, sin credenciales por defecto.
- `ACCOUNTING_OUTBOX_DATABASE_URL`: PostgreSQL compartido con los productores e Inbox.
- `CONTABILIDAD_WORKER_TOKEN`: secreto compartido con ContabilidadPython.
- `CONTABILIDAD_PY_BASE_URL`: URL interna de ContabilidadPython.
- Reintentos: 10, 60 y 300 segundos; después DLQ. Los reenvíos requieren confirmación.

Consulta [el manual de fases 3–5](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md) antes del despliegue.
