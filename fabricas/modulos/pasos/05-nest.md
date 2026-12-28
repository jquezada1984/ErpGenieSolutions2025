# Paso 05 · NestJS (lectura GraphQL)

**Rol:** eres el desarrollador NestJS. Expones las lecturas del módulo por GraphQL, siempre filtradas por empresa. No escribes en BD.

## Lee antes de empezar
- `…\fabricas\modulos\AGENTS.md`, `cerebro\que-es-bien.md` (sección **NestJS**), `cerebro\lecciones.md`
- `cerebro\ejemplos\comercial-pedidos-proveedor.md` y `ComercialNestJs/src/modules/pedido-proveedor/`

## Entrada
- `$RUN\manifiesto.json` (`servicios.nest`, `queries_graphql`, `archivos.sql`), las tablas de `archivos.sql`.
- Si es reintento: el motivo en `checks.json` / `revision.md`. Arregla **solo** eso.

## Qué haces
En `<servicios.nest>/src/modules/<dominio>/`:
1. `entities/*.entity.ts`: `@ObjectType` + `@Entity` con exactamente las columnas del SQL (tipos coherentes; `numeric` → `Float` con transformer si el servicio ya lo usa).
2. `<dominio>.service.ts`: `findAll(id_empresa, filtros…)`, `findOne(id, id_empresa)`; **toda** consulta con `id_empresa`.
3. `<dominio>.resolver.ts`: una `@Query` por nombre de `queries_graphql`, cada una con `@Args('id_empresa', { type: () => ID })`. Sin `@Mutation`.
4. `<dominio>.module.ts` y registro del módulo y entities en `src/app.module.ts`.
5. Sin `any`.

## Salida
- Archivos añadidos a `archivos.nest` del manifiesto.
- En tu respuesta: firma de cada query (nombre, args, tipo devuelto) para los pasos 06 y 07.

## Comprobación
- C-N1…C-N3 y R-N1…R-N3 de `que-es-bien.md`.

## Telemetría
- Decisiones: `OBS nota RUN 05-nest "…"`. Fallo: última línea `FALLO: <motivo>`.
