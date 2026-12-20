# ItemNestJs — productos y servicios

Lecturas del catálogo de ítems, clasificaciones y catálogos de referencia.

## Arquitectura y responsabilidad

- NestJS / TypeScript, GraphQL (Apollo) y TypeORM sobre PostgreSQL.
- Puerto en Compose: **3011**; perfil: **Dev + Prod**.
- El navegador usa `gateway-api:3002` (`/graphql` o GET REST que consulta el servicio). No llama al contenedor directamente.
- Escritura habitual: [ItemPython](../ItemPython/README.md). Respetar empresa efectiva (JWT/contexto); las consultas complejas pueden invocar funciones SQL.

## Organización

- `src/modules/items/`: listado, detalle y servicio de datos.
- `src/modules/catalogos/`: consultas de catálogos.
- `src/schema.gql`: contrato GraphQL generado cuando corresponde.

## Integraciones

Ítems se referencian desde inventario, facturas y compras. Mantener filtro por empresa y clasificación; no escribir movimientos de stock desde este servicio.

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
