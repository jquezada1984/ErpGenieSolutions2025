# InicioNestJs — inicio e identidad

Servicio de autenticación y lectura de configuración general. Es responsable del login, JWT y acceso a información base del ERP.

## Arquitectura y responsabilidad

- NestJS / TypeScript, GraphQL (Apollo) y TypeORM sobre PostgreSQL.
- Puerto en Compose: **3001**; perfil: **Dev + Prod**.
- El navegador usa `gateway-api:3002` (`/graphql` o GET REST que consulta el servicio). No llama al contenedor directamente.
- Escritura habitual: [InicioPython](../InicioPython/README.md). Respetar empresa efectiva (JWT/contexto); las consultas complejas pueden invocar funciones SQL.

## Organización

- `src/auth/`: autenticación (incluye mutaciones GraphQL de login y controlador REST).
- `src/resolvers/`, `src/services/`, `src/entities/`: empresas, usuarios, perfiles, sucursales, impuestos, monedas, países, almacenes y catálogos.
- `src/config/`: conexión TypeORM.

## Integraciones

El gateway consulta información de usuario/alcance y utiliza el contrato de identidad; MenuNestJs obtiene permisos de perfil. La escritura ordinaria de catálogos/configuración corresponde a InicioPython; autenticación es la excepción. Ver [login](../docs/CONEXION_LOGIN.md) y [multiempresa](../.cursor/rules/multiempresa-scope.mdc).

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
