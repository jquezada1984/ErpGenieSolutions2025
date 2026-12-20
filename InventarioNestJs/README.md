# InventarioNestJs — inventario

Servicio de consulta de almacenes, existencias, movimientos, inventario y kardex.

## Arquitectura y responsabilidad

- NestJS / TypeScript, GraphQL (Apollo) y TypeORM sobre PostgreSQL.
- Puerto en Compose: **3013**; perfil: **Dev + Prod**. Fuera de Compose, el fallback de main.ts es 3011; fijar PORT=3013.
- El navegador usa `gateway-api:3002` (`/graphql` o GET REST que consulta el servicio). No llama al contenedor directamente.
- Escritura habitual: [InventarioPython](../InventarioPython/README.md). Respetar empresa efectiva (JWT/contexto); las consultas complejas pueden invocar funciones SQL.

## Organización

- `src/modules/inventario/`: módulo, resolver y servicio de lectura.
- `src/main.ts`: arranque GraphQL.

## Integraciones

Item aporta los ítems y almacenes se relacionan con empresas. Las consultas muestran el resultado persistido por InventarioPython. La contabilización de ajustes es asíncrona; no publica eventos este servicio.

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
