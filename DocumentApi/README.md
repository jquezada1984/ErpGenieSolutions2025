# DocumentApi — generación de PDF (ERP Genie)

Web service HTTP Python/FastAPI, ReportLab, matplotlib y PostgreSQL. **No** genera correo; solo documentos.

**Arquitectura:** frontReact → gateway-api → DocumentApi; MailWorker → DocumentApi para adjuntos. `app.py` expone rutas, `pdf_factura.py`, `pdf_pago.py`, `pdf_reporte.py` construyen PDFs; `branding.py`, `charts.py` y `db.py` aportan logos, gráficos y acceso a datos. Puerto 5010, declarado en Compose dev; en Compose prod no está declarado y debe provisionarse explícitamente si se requiere. No forma parte del motor contable.

Los resultados se generan como bytes de PDF según el código actual; no se acredita procesamiento de reportes enormes sin pruebas de carga.

## Decisión de stack

| Opción | Rápido | PDF enormes | Gráficos | Logos empresa | Encaje Genie |
|--------|--------|-------------|----------|---------------|--------------|
| React / Playwright | No (Chrome) | No (RAM) | Fácil | Sí | No |
| C# QuestPDF | Excelente | Excelente | ScottPlot | Sí | Extra runtime |
| **Python ReportLab** | Muy bueno | Excelente (canvas + cursor SQL) | matplotlib → PNG | `empresa.logo` | **Elegido** |

**Decisión:** React no genera los PDFs de negocio; el front descarga. La tabla anterior describe la motivación de diseño, no un benchmark medido.

Gráficos: se dibujan con matplotlib (backend Agg) y se **incrustan como imagen**. Logos: `empresa.logo` / `logotipo_cuadrado` (bytea), cacheados por `id_empresa`.

## API

| Método | Path | Uso |
|--------|------|-----|
| GET | `/health` | Salud |
| POST | `/api/documentos/generar` | `{ tipo, id_documento }` + `X-Company-Id` → PDF |
| GET | `/api/documentos/factura-cliente/:id` | Atajo factura cliente |
| GET | `/api/documentos/factura-proveedor/:id` | Atajo factura proveedor |
| GET | `/api/documentos/pago/:id` | Cobro o pago |
| GET | `/api/documentos/reporte-estadistico` | Informe con gráfico (totales por mes) |

`tipo`: `factura_cliente` | `factura_proveedor` | `pago` | `reporte_estadistico`.

Puerto: **5010**. El front **nunca** llama aquí; pasa por el gateway.

[Arquitectura general](../README.md).
