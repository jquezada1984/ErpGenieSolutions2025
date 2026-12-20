# GastoNestJs — lectura GraphQL del módulo Gastos

**Solo lectura.** Escritura = `GastoPython`.

Puerto: **3017 interno**. Declarado en `docker-compose.yml` (sin publicación de puerto); no está en `docker-compose.dev.yml`. Acceso vía gateway.

**Arquitectura:** frontReact → gateway-api → GastoNestJs (GraphQL, TypeORM, PostgreSQL); los comandos van a [GastoPython](../GastoPython/README.md). `src/modules/categoria-gasto/` y `src/modules/gasto/` contienen resolvers y servicios.

## Queries

| Query | Args | Notas |
|-------|------|-------|
| `categoriasGasto` | `id_empresa!`, `solo_activos` (default true) | Filtra empresa |
| `categoriaGasto` | `id_categoria_gasto!`, `id_empresa!` | NOT FOUND unificado |
| `gastos` | `id_empresa!` + filtros opcionales | Sin detalles (evita N+1) |
| `gasto` | `id_gasto!`, `id_empresa!` | Cabecera + detalles |

Filtros opcionales de `gastos`: `estado_gasto`, `fecha_desde`, `fecha_hasta`, `id_categoria_gasto`, `id_tercero`.

## Multiempresa

Toda consulta exige `id_empresa`. Detalle: `id AND id_empresa` (no leak cross-company).

El gateway implementa validación de alineación de empresa para las operaciones GraphQL de gastos; verificar los permisos de extremo a extremo en homologación.

## Arranque

```bash
cd GastoNestJs
npm install --legacy-peer-deps
# .env con DATABASE_URL
npm run start:dev
```

## Tests

```bash
npm test
```

[Arquitectura general](../README.md).
