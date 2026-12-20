# BancoCajaNestJs — bancos y cajas

Consultas de bancos, cuentas bancarias, movimientos, transferencias, remesas y conciliación.

## Arquitectura y responsabilidad

- NestJS / TypeScript, GraphQL (Apollo) y TypeORM sobre PostgreSQL.
- Puerto en Compose: **3016**; perfil: **Dev + Prod**.
- El navegador usa `gateway-api:3002` (`/graphql` o GET REST que consulta el servicio). No llama al contenedor directamente.
- Escritura habitual: [BancoCajaPython](../BancoCajaPython/README.md). Respetar empresa efectiva (JWT/contexto); las consultas complejas pueden invocar funciones SQL.

## Organización

- `src/modules/banco/`, `cuenta-bancaria/`, `movimiento-bancario/`.
- `transferencia-bancaria/`, `remesa/`, `conciliacion/`: resolvers y servicios por subdominio.

## Integraciones

Financiero relaciona pagos con movimientos; Contabilidad consulta y contabiliza orígenes bancarios por UUID específico. La ejecución de las escrituras requiere BancoCajaPython, ausente en el Compose dev. Ver [Banco y Cajas](../docs/MODULO_BANCO_CAJAS.md).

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
