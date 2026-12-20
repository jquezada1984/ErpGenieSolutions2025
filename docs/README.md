# Documentación — ErpGenieSolutions2025

Índice técnico del monorepo KORVENA. Para la arquitectura actual de la rama `Contabilidad_john` (posterior a fases 1–5), consultar primero el [README principal](../README.md) y los [README de los dominios](../arquitectura/README.md). Los documentos y planes anteriores siguen siendo referencia funcional/histórica; no sustituyen al código, las migraciones ni a los Compose vigentes.

## Empezar aquí

| Documento | Contenido |
|-----------|-----------|
| [ARQUITECTURA_ERP_GENIE_SOLUTIONS_2025.md](./ARQUITECTURA_ERP_GENIE_SOLUTIONS_2025.md) | Arquitectura base anterior; para puertos y estado actual ver README principal |
| [DOCKER_DEVELOPMENT.md](./DOCKER_DEVELOPMENT.md) | Desarrollo con Docker Compose (hot reload) |
| [README del repo](../README.md) | Arquitectura actual, servicios, puertos, flujos, operación y pruebas |

## Módulos y dominio

| Documento | Contenido |
|-----------|-----------|
| [arquitectura/MODULO_TERCEROS_PLANTILLA.md](./arquitectura/MODULO_TERCEROS_PLANTILLA.md) | Plantilla del patrón Python REST + NestJS GraphQL |
| [MODULO_TERCEROS_TECNICO.md](./MODULO_TERCEROS_TECNICO.md) | Detalle técnico del módulo Terceros |
| [TERCEROS_POR_BASE_DE_DATOS.md](./TERCEROS_POR_BASE_DE_DATOS.md) | Menú Terceros cargado desde BD |
| [MODULO_CONTABILIDAD.md](./MODULO_CONTABILIDAD.md) | Diseño funcional previo del módulo Contabilidad |
| [FASE_1_INTEGRIDAD_CONTABLE_SEGURIDAD.md](./auditoria/FASE_1_INTEGRIDAD_CONTABLE_SEGURIDAD.md) | Integridad y seguridad; migraciones 14–15 |
| [FASE_2_MOTOR_CONTABILIZACION.md](./auditoria/FASE_2_MOTOR_CONTABILIZACION.md) | Motor SQL y adaptadores; migraciones 16–17 |
| [FASES_3_4_5_CONTABILIDAD.md](./auditoria/FASES_3_4_5_CONTABILIDAD.md) | Outbox/Inbox, resiliencia, reportes, cierres, pruebas y runbook; migraciones 18–19 |
| [MODULO_FINANCIERO.md](./MODULO_FINANCIERO.md) | Facturas cliente/proveedor, cobros, pagos y enlace a contabilidad |
| [DOCUMENTOS_Y_MAIL.md](./DOCUMENTOS_Y_MAIL.md) | DocumentApi (PDF) + MailWorker (SMTP / Rabbit) |
| [MODULO_BANCO_CAJAS.md](./MODULO_BANCO_CAJAS.md) | Estado actual Banco / Cajas |
| [ARQUITECTURA_RABBIT_WORKERS.md](./ARQUITECTURA_RABBIT_WORKERS.md) | RabbitMQ y workers; el manual de fases 3–5 actualiza la contabilización |
| [MENU_Y_PERMISOS.md](./MENU_Y_PERMISOS.md) | Menú superior/lateral y permisos por perfil |
| [GRAPHQL_PERMISOS_MENU.md](./GRAPHQL_PERMISOS_MENU.md) | Queries GraphQL de menú y permisos |
| [CONEXION_LOGIN.md](./CONEXION_LOGIN.md) | Flujo de login / JWT |
| [TESTING.md](./TESTING.md) | Pruebas vía Docker (`scripts/test-docker.ps1`) o host; P0, Nest, E2E Playwright |

## Planes y referencias históricas

| Documento | Estado |
|-----------|--------|
| [planes/PLAN_CONTABILIDAD_COMPLETO.md](./planes/PLAN_CONTABILIDAD_COMPLETO.md) | Plan funcional original Contabilidad (fases de pantallas, distinto de la auditoría técnica 1–5) |
| [planes/PLAN_INICIO_CONFIGURACION_MULTIEMPRESA.md](./planes/PLAN_INICIO_CONFIGURACION_MULTIEMPRESA.md) | Inicio / Configuración vs Dolibarr (hub, IVA, dashboard) |
| [planes/PLAN_CONFIG_GLOBAL_DICCIONARIOS.md](./planes/PLAN_CONFIG_GLOBAL_DICCIONARIOS.md) | Supercedido: diccionarios por empresa (gran parte ya hecha) |
| [planes/PLAN_KARDEX_STOCK_MULTIEMPRESA.md](./planes/PLAN_KARDEX_STOCK_MULTIEMPRESA.md) | Kardex / almacenes / transferencias / INV Rabbit |

## Datos y SQL

| Recurso | Uso |
|---------|-----|
| [BaseDatos.sql](./BaseDatos.sql) | Dump/esquema de referencia PostgreSQL |
| [sql/](./sql/) | Scripts SQL puntuales (menús, diccionarios, factura, config contable) |
| [sql/sp/](./sql/sp/) | Stored procedures y funciones nombradas (convención del proyecto) |
| [ACCESO_BD_SOLO_SP.md](./ACCESO_BD_SOLO_SP.md) | Convención de arquitectura SP desde Python y C#; quedan accesos ORM/SQL en código vigente |
| [seeds/](./seeds/) | Semillas (p. ej. plan de cuentas Excel) |

Las migraciones de microservicio viven junto al código, por ejemplo:

- `ContabilidadNestJs/migrations/`
- `MenuNestJs/migrations/`
- `BancoCajaPython/migrations/`

## Convención

- El front **solo** habla con el gateway (`VITE_GATEWAY_URL`, puerto **3002**).
- Lectura habitual: NestJS GraphQL.
- Escritura habitual: Python REST vía `/api/...` en el gateway.
- **Python y C#/.NET**: nuevos accesos por stored procedures/funciones nombradas; existen accesos ORM/SQL parametrizados actuales, incluyendo Outbox/Inbox, pendientes de adecuación explícita ([ACCESO_BD_SOLO_SP.md](./ACCESO_BD_SOLO_SP.md)).
- Documentación operativa del día a día: actualizar este índice y los docs de módulo; no acumular “auditorías” sueltas.

## Verificación y límites

- La arquitectura documentada no implica despliegue. El Outbox y cierre dependen de PostgreSQL compartido; RabbitMQ dev está incluido, prod es externo.
- Verificar el workflow de fases 3–5, el broker real, roles/secretos y homologación completa antes de producción.
- No afirmar soporte MongoDB actual: no se declara en los Compose.
