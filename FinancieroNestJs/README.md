# FinancieroNestJs — financiero

Consulta facturas cliente/proveedor, pagos y documentos financieros pendientes.

## Arquitectura y responsabilidad

- NestJS / TypeScript, GraphQL (Apollo) y TypeORM sobre PostgreSQL.
- Puerto en Compose: **3007**; perfil: **Dev + Prod**.
- El navegador usa `gateway-api:3002` (`/graphql` o GET REST que consulta el servicio). No llama al contenedor directamente.
- Escritura habitual: [FinancieroPython](../FinancieroPython/README.md). Respetar empresa efectiva (JWT/contexto); las consultas complejas pueden invocar funciones SQL.

## Organización

- `src/resolvers/financiero.resolver.ts`: API GraphQL.
- `src/services/financiero-lectura.service.ts`, `pendientes-lectura.service.ts`: consultas.
- `src/entities/` y `src/dto/`: tipos de persistencia y GraphQL.

## Integraciones

FinancieroPython valida documentos y crea eventos Outbox; ContabilidadPython genera los asientos. Una factura/pago validado puede todavía tener contabilización pendiente. Ver [módulo financiero](../docs/MODULO_FINANCIERO.md) y [flujo asíncrono](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).

## Desarrollo

Desde esta carpeta, con PostgreSQL de **desarrollo** y variables apropiadas:

```bash
npm install --legacy-peer-deps
npm run start:dev
npm run build
npm test
```

Configurar `DATABASE_URL`, `PORT`, CORS y las variables de autenticación requeridas por el servicio (ver Docker y configuración). No reutilizar secretos productivos; el esquema se prepara mediante scripts/migraciones, no automáticamente mediante estas órdenes.

[Arquitectura general y mapa de servicios](../README.md) · [Índice técnico](../docs/README.md).
