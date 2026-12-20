# MailWorker — ERP Genie

Worker Python que **consume RabbitMQ** (`mail.send`), pide los PDF a **DocumentApi** y envía por **SMTP**.

No genera documentos. `worker.py` consume mensajes, `smtp_sender.py` envía correos y `rabbit_conn.py` maneja la conexión. Ejecutado en Compose dev sin puerto HTTP; no se declara en Compose prod.

El flujo `mail.send` sigue separado del Outbox/Inbox contable y no ofrece las mismas garantías: el worker confirma cuando termina y hace NACK sin requeue en errores de procesamiento según el código actual. No afirmar reintentos durables o envío exactamente una vez. Configurar `RABBITMQ_URL`, `DOCUMENT_API_BASE_URL` y SMTP según entorno.

```
Financiero / gateway
  → Rabbit mail.send
  → MailWorker
       → DocumentApi (PDF + logo empresa + gráficos si aplica)
       → SMTP + adjuntos
```

Cola `erp.mail`, binding `mail.#` al exchange `erp.events`.

## Payload `mail.send`

```json
{
  "event": "mail.send",
  "id_empresa": "uuid",
  "to": ["cliente@correo.com"],
  "subject": "Factura FC-2026-000001",
  "html": "<p>Adjunto su factura.</p>",
  "adjuntos": [{ "tipo": "factura_cliente", "id_documento": "uuid-factura" }]
}
```

`tipo` de adjunto: los mismos de DocumentApi (`factura_cliente`, `factura_proveedor`, `pago`, `reporte_estadistico`).

## SMTP (env)

| Variable | Dev |
|----------|-----|
| `SMTP_HOST` | vacío = no envía (solo log) |
| `SMTP_PORT` | 587 |
| `SMTP_TLS` | true |
| `SMTP_SSL` | false |
| `SMTP_USER` / `SMTP_PASSWORD` | |
| `SMTP_FROM` / `SMTP_FROM_NAME` | |

Ver [docs/ARQUITECTURA_RABBIT_WORKERS.md](../docs/ARQUITECTURA_RABBIT_WORKERS.md) y [DocumentApi/README.md](../DocumentApi/README.md).

[Arquitectura general](../README.md).
