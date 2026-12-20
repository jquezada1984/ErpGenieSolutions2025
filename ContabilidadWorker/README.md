# ContabilidadWorker — procesamiento asíncrono y relay Outbox

Dos procesos Python separados usan la misma imagen (Docker). Ambos se declaran en `docker-compose.dev.yml` y `docker-compose.yml`, sin puerto HTTP.

| Proceso | Archivo | Función |
|---|---|---|
| `contabilidad-outbox` | `outbox_relay.py` | Transfiere eventos confirmados de PostgreSQL al broker |
| `contabilidad-worker` | `worker.py` | Consume, llama a ContabilidadPython y confirma el resultado |

## Relay Outbox

Los productores FinancieroPython e InventarioPython guardan el documento y el evento en
`contab_evento_outbox` dentro de la misma transacción. El relay selecciona pendientes
con `FOR UPDATE SKIP LOCKED`, publica persistente `mandatory=True` con confirmación y
marca `publicado_en` después de la confirmación. Si se cae antes de marcar, repite el
mismo UUID; si el broker falla, conserva la fila y programa reintentos con backoff.

## Worker / Inbox

Consume eventos de `erp.accounting`. El endpoint **interno** `POST /api/transferencia-contable/procesar-evento`
de ContabilidadPython autentica al worker; asiento, vínculo de origen e Inbox se confirman en
una sola transacción. El ACK llega después del commit; una reentrega no debe duplicar asientos.
Si el HTTP falla, envía a reintento/DLQ con confirmación antes de ACK; de no confirmarse el reenvío se conserva el original.
La entrega es al menos una vez, no exactamente una vez.

| Recursos por defecto | Tipo / función |
|---|---|
| `erp.events` | Exchange topic durable |
| `erp.accounting` | Cola principal durable existente (clásica; no se migra automáticamente) |
| `financiero.#`, `inventario.#` | Bindings principales |
| `erp.accounting.redelivery` | Exchange directo de reentrega |
| `erp.accounting.retry.1/2/3` | Quorum con TTL 10/60/300 s, dead lettering confirmado |
| `erp.accounting.dlq` | Quorum para fallos permanentes o reintentos agotados |

`topology.py` declara recursos y activa publisher confirms. La política de dead-lettering y
la compatibilidad/HA del broker deben comprobarse antes del despliegue; conservar la cola antigua
para evitar pérdida por cambio de argumentos.

## Configuración

- `RABBITMQ_URL`: broker autorizado; sin credencial por defecto.
- `ACCOUNTING_OUTBOX_DATABASE_URL`: misma base PostgreSQL de productores/Inbox, rol del relay.
- `CONTABILIDAD_WORKER_TOKEN`: secreto del worker compartido con ContabilidadPython.
- `CONTABILIDAD_PY_BASE_URL`: URL interna de ContabilidadPython.
- `RABBITMQ_EXCHANGE`, `RABBITMQ_QUEUE`, `RABBITMQ_ROUTING_KEY`, `RABBITMQ_ROUTING_INVENTARIO`, `RABBITMQ_PREFETCH`: parámetros de topología y consumo. Coordinar la configuración en todos los procesos.

## Operación y pruebas

Con un rol autorizado, usando entorno aislado/configurado:

```bash
python outbox_relay.py --estado --empresa UUID_EMPRESA
python outbox_relay.py --reintentar UUID_EVENTO --empresa UUID_EMPRESA
```

El replay solo actúa si no existe Inbox. Investigar la DLQ; no purgar ni reprocesar histórico automáticamente.
Desde esta carpeta, instalar `requirements.txt` y pytest para ejecutar `python -m pytest tests -q`.
La prueba real de RabbitMQ exige `KORVENA_RABBIT_TEST_URL` de loopback y un vhost dedicado
`korvena_test`; se omite sin ese entorno. El workflow de integración está en
`.github/workflows/contabilidad-fases345.yml`.

[Manual de fases 3–5 y despliegue](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md) ·
[API contable](../ContabilidadPython/README.md) · [Arquitectura global](../README.md).
