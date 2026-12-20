# TerceroNestJs — terceros, socios y contactos

Lectura de terceros (clientes/proveedores), socios, contactos y catálogos. También existen mutaciones GraphQL de contacto: es una excepción al patrón de escritura Python.

## Arquitectura y responsabilidad

- NestJS / TypeScript, GraphQL (Apollo) y TypeORM sobre PostgreSQL.
- Puerto en Compose: **3006 host → 3001 interno**; perfil: **Dev + Prod**.
- El navegador usa `gateway-api:3002` (`/graphql` o GET REST que consulta el servicio). No llama al contenedor directamente.
- Escritura habitual: [TerceroPython](../TerceroPython/README.md). Respetar empresa efectiva (JWT/contexto); las consultas complejas pueden invocar funciones SQL.

## Organización

- `src/modules/tercero/`, `src/modules/socio/`, `src/modules/catalogos/`: lógica, resolvers y entidades.
- `src/modules/tercero/contacto/`: consultas y mutaciones de contacto.
- `src/modules/media/`: integración multimedia.

## Dependencias

TerceroPython gestiona las escrituras REST. Los identificadores de tercero alimentan facturación, pagos y otros dominios; las imágenes pueden requerir MediaServiceNestJs (solo declarado en el Compose prod). Ver [detalle técnico](../docs/MODULO_TERCEROS_TECNICO.md).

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
