# Módulo Financiero

Estado **P0**: facturas cliente, cobros, facturas proveedor y pagos a proveedor, con enlace asíncrono a Contabilidad vía RabbitMQ.

## Servicios

| Servicio | Puerto | Rol |
|----------|--------|-----|
| FinancieroPython | 5001 | REST escritura (facturas, cobros, pagos) |
| FinancieroNestJs | 3007 | GraphQL lectura |
| ContabilidadWorker | — | Consume `financiero.#` |
| RabbitMQ | 5672 / UI 15672 | Exchange `erp.events` |

Gateway: `POST/PUT` → Python; GraphQL → Nest. El front solo habla con el gateway.

## Flujos

```
Validar factura cliente/proveedor
  → estado=VALIDADA + número FC-/FP-YYYY-######
  → Rabbit financiero.factura.validada (tipo cliente|proveedor)
  → ContabilidadWorker → procesar-factura (diario VT / AC)

Validar cobro / pago proveedor
  → movimiento bancario INGRESO / EGRESO (numero_documento = numero_pago)
  → Rabbit financiero.pago.registrado
  → ContabilidadWorker → procesar-pago (diario BQ)
```

La UI **no espera** al asiento. Si Rabbit no está configurado, la validación responde OK y el evento se omite.

## Estados

Factura y pago: `BORRADOR` | `VALIDADA` | `ANULADA`.

Anular factura está bloqueado si hay líneas `transferido` o cobros/pagos `VALIDADA`. Anular un pago `VALIDADA` revierte el movimiento de banco si aún no hay `id_asiento_contable`.

Números: cobros `COB-YYYY-######`, pagos proveedor `PAG-YYYY-######`.

## API REST (vía gateway `/api`)

| Método | Path | Acción |
|--------|------|--------|
| POST | `/facturas-clientes` | Borrador cliente (+ `lineas[]`) |
| PUT | `/facturas-clientes/:id/lineas` | Reemplazar líneas (BORRADOR) |
| POST | `/facturas-clientes/:id/validar` | Validar + evento |
| POST | `/facturas-clientes/:id/anular` | Anular |
| POST | `/facturas-proveedores` | Borrador proveedor |
| PUT | `/facturas-proveedores/:id/lineas` | Reemplazar líneas |
| POST | `/facturas-proveedores/:id/validar` | Validar + evento tipo proveedor |
| POST | `/facturas-proveedores/:id/anular` | Anular |
| POST | `/cobros` | Borrador cobro (aplica facturas) |
| POST | `/cobros/:id/validar` | Banco INGRESO + evento |
| POST | `/cobros/:id/anular` | Anular / reversa banco |
| POST | `/pagos-proveedor` | Borrador pago proveedor |
| POST | `/pagos-proveedor/:id/validar` | Banco EGRESO + evento |
| POST | `/pagos-proveedor/:id/anular` | Anular / reversa banco |

Body cobro/pago:

```json
{
  "id_tercero": "uuid",
  "id_cuenta_bancaria": "uuid",
  "id_moneda": "uuid",
  "fecha_pago": "2026-08-22",
  "concepto": "...",
  "aplicaciones": [{ "id_factura": "uuid", "monto_aplicado": 100 }]
}
```

## GraphQL

| Query | Uso |
|-------|-----|
| `facturasCliente` / `facturaCliente` | Listado y detalle cliente (`solo_pendientes`, `id_tercero`) |
| `facturasProveedor` / `facturaProveedor` | Igual para proveedor |
| `cobrosCliente` / `cobroCliente` | Cobros |
| `pagosProveedor` / `pagoProveedor` | Pagos a proveedor |
| `condicionesPagoFin` / `formasPagoFin` / `monedasFin` | Catálogos |

Búsqueda de terceros: `clientesBusqueda` / `proveedoresBusqueda` (TerceroNestJs). Cuentas: `cuentasBancarias` (BancoCajaNestJs).

## Frontend (rutas de menú)

| Ruta | Pantalla |
|------|----------|
| `/financiero/facturas-clientes/listado` | Listado facturas cliente |
| `/financiero/facturas-clientes/nueva` | Alta con líneas |
| `/financiero/facturas-clientes/:id` | Detalle, validar, anular, registrar cobro |
| `/financiero/facturas-clientes/pagos` | Listado cobros |
| `/financiero/facturas-clientes/pagos/nuevo` | Nuevo cobro |
| `/financiero/facturas-clientes/pagos/:id` | Detalle cobro |
| `/financiero/facturas-proveedor/listado` | Listado facturas proveedor |
| `/financiero/facturas-proveedor/nueva` | Alta con líneas |
| `/financiero/facturas-proveedor/:id` | Detalle, validar, anular, registrar pago |
| `/financiero/facturas-proveedor/pagos` | Listado pagos proveedor |
| `/financiero/facturas-proveedor/pagos/nuevo` | Nuevo pago |
| `/financiero/facturas-proveedor/pagos/:id` | Detalle pago |
| `/financiero/configuracion/diccionarios/*` | Diccionarios |

API front: `frontReact/src/_apis_/financiero.js`. Multiempresa: `useConfigEmpresaScope` + `ConfigEmpresaBar`.

PDF y correo: [DOCUMENTOS_Y_MAIL.md](./DOCUMENTOS_Y_MAIL.md) (DocumentApi ReportLab + MailWorker Rabbit).

## Módulos extendidos

Aplicar en la base:

- `docs/sql/2026-10-19_financiero_modulos_pendientes.sql` — donaciones, pedidos, préstamos, nómina, pagos varios, impuestos especiales
- `docs/sql/2026-10-19_reportes_facturas_notas.sql` — notas crédito/débito y menú de reportes
- `docs/sql/2026-11-08_asientos_conciliacion_remesas.sql` — asiento automático, conciliación bancaria y remesas

Incluye:

- Plantillas de factura (tipo `plantilla`) y generación de borrador
- Estadísticas de facturas cliente y proveedor
- Márgenes mensuales (ventas validadas − compras validadas)
- Pedidos facturables, donaciones, préstamos, pagos varios
- Impuestos especiales (SOCIAL, IGST, CGST, SGST)
- Nómina básica sobre usuarios con `es_empleado`
- Reportes de facturas, notas de crédito y notas de débito

### Asiento automático (Financiero → Contabilidad)

Al validar (o crear, si nace validado) se publica un evento Rabbit (`financiero.*`) y ContabilidadWorker llama a `POST /api/transferencia-contable/procesar-documento` → `sp_contab_asiento_documento` (diario OD). Documentos: nota, donación, préstamo (alta/cancelación), nómina, pago vario, impuesto especial. Si ya hay `id_asiento_contable`, no se duplica. Cuentas desde `cuenta_contable_defecto` (incluye `NOMINA_GASTO` e `IMPUESTO_ESPECIAL`).

### Conciliación y remesas (Banco/Cajas)

| Ruta | Uso |
|------|-----|
| `/banco-cajas/conciliacion` | Conciliación por cuenta + periodo (`sp_banco_conciliar` / reabrir) |
| `/banco-cajas/remesas` | Listado de remesas de cobros |
| `/banco-cajas/remesas/nueva` | Agrupar cobros y depositar en cuenta (`sp_banco_remesa_*`) |

El depósito de remesa crea el movimiento bancario; no genera otro asiento (el cobro ya se contabilizó al validarse).

Ver también: [MODULO_CONTABILIDAD.md](./MODULO_CONTABILIDAD.md), [ARQUITECTURA_RABBIT_WORKERS.md](./ARQUITECTURA_RABBIT_WORKERS.md).
