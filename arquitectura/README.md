# Arquitectura KORVENA — índice por dominio

La referencia transversal vigente está en el [README principal](../README.md): microservicios, puertos por perfil, seguridad, flujos síncronos/asíncronos y dependencias. Este índice facilita retomar un dominio concreto.

```
frontReact (:3000) → gateway-api (:3002)
  ├─ GraphQL → NestJS por dominio → PostgreSQL
  ├─ REST → Python Flask por dominio → PostgreSQL
  └─ REST → Media / DocumentApi
Financiero / Inventario → Outbox PostgreSQL → relay → RabbitMQ
  → ContabilidadWorker → ContabilidadPython → motor SQL + Inbox
```

La lectura/escritura es una convención, con excepciones (login, contacto, consultas REST).
Los documentos detallados heredados pueden describir una fase anterior; para Contabilidad,
el flujo y migraciones posteriores a fases 1–5 se describen en los README y el manual nuevo.

## Índice de dominio y servicio

| Dominio | README vigentes | Detalle de dominio |
|---|---|---|
| Gateway | [gateway-api](../gateway-api/README.md) | [Gateway](Gateway.md) |
| UI | [frontReact](../frontReact/README.md) | [frontReact](frontReact.md) |
| Inicio | [Nest](../InicioNestJs/README.md) · [Python](../InicioPython/README.md) | [Inicio](Inicio.md) |
| Menú | [MenuNestJs](../MenuNestJs/README.md) | [Menu](Menu.md) |
| Terceros | [Nest](../TerceroNestJs/README.md) · [Python](../TerceroPython/README.md) | [Tercero](Tercero.md) |
| Item | [Nest](../ItemNestJs/README.md) · [Python](../ItemPython/README.md) | [Item](Item.md) |
| Inventario | [Nest](../InventarioNestJs/README.md) · [Python](../InventarioPython/README.md) | [Inventario](Inventario.md) |
| Banco/Caja | [Nest](../BancoCajaNestJs/README.md) · [Python](../BancoCajaPython/README.md) | [BancoCaja](BancoCaja.md) |
| Financiero | [Nest](../FinancieroNestJs/README.md) · [Python](../FinancieroPython/README.md) | [Financiero](Financiero.md) |
| Contabilidad | [Nest](../ContabilidadNestJs/README.md) · [Python](../ContabilidadPython/README.md) · [Worker y relay](../ContabilidadWorker/README.md) | [Fases 3–5](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md), [detalle previo](Contabilidad.md) |
| Gastos | [Nest](../GastoNestJs/README.md) · [Python](../GastoPython/README.md) | — |
| Comercial | [Nest](../ComercialNestJs/README.md) · [Python](../ComercialPython/README.md) | — |
| Media | [MediaServiceNestJs](../MediaServiceNestJs/README.md) | [Media](Media.md) |
| Documentos/correo | [DocumentApi](../DocumentApi/README.md) · [MailWorker](../MailWorker/README.md) | [Documentos y mail](../docs/DOCUMENTOS_Y_MAIL.md) |

**Fuentes de verdad:** código, Compose, `package.json` / `requirements.txt`, migraciones por servicio y SQL.
Reglas del proyecto: [arquitectura](../.cursor/rules/erp-arquitectura-modulos.mdc), [alcance](../.cursor/rules/multiempresa-scope.mdc) y [SP](../.cursor/rules/acceso-bd-solo-sp.mdc).
