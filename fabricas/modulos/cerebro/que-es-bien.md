# Qué es "bien" en un módulo portado

Dos tipos de criterio:

- **[C-xx] comprobable** — lo verifica `pasos/09-checks.py` (y `03-verificar-sql.py` para la BD). Si falla, no hay discusión.
- **[R-xx] rúbrica** — lo juzga `10-revisar` leyendo el diff. Debe citar el criterio al rechazar.

El id de cada criterio es el que aparece en `checks.json` y en `revision.md`.

## SQL (paso 02)

- **[C-S1]** Toda tabla nueva tiene `id_empresa uuid NOT NULL`, salvo las tablas hijas declaradas en
  `manifiesto.tablas_hijas` (p. ej. líneas), que llevan FK (`REFERENCES`) a su cabecera; la empresa se hereda de ella.
- **[C-S2]** Todo `UNIQUE` de una tabla con `id_empresa` incluye `id_empresa` (`UNIQUE (id_empresa, numero)`).
  Nunca un correlativo/ref único global.
- **[C-S3]** Toda tabla nueva tiene auditoría `created_by`, `updated_by`, `created_at`, `updated_at`.
- **[C-S4]** Toda función/SP `sp_*` tiene parámetro `p_id_empresa uuid` y empieza por `<prefijo_sp>` del manifiesto.
- **[C-S5]** Los scripts no contienen `DROP TABLE`, `TRUNCATE`, ni `DELETE FROM` sin `WHERE`.
- **[C-S6]** (03) Si una tabla ya existe en la BD, el `CREATE TABLE IF NOT EXISTS` no la cambiará:
  las columnas nuevas deben ir en `ALTER TABLE … ADD COLUMN IF NOT EXISTS`.
- **[R-S1]** El SP valida `p_id_empresa` no nulo y que la cabecera pertenezca a esa empresa antes de tocarla
  (`WHERE id_… = p_id AND id_empresa = p_id_empresa`).
- **[R-S2]** Numeración/correlativos por empresa (patrón `sp_com_pedido_proveedor_crear`).
- **[R-S3]** Anulación/soft-delete (`estado`/`estado_<doc>`) en vez de `DELETE` físico en documentos.
- **[R-S4]** Estados inspirados en las constantes `STATUS_*` de la clase Dolibarr, con nombres propios en español.
- **[R-S5]** Índices por `(id_empresa, <filtro habitual>)`.

## Python — escritura (paso 04)

- **[C-P1]** Sin SQL embebido nuevo: los strings solo pueden ser `SELECT sp_…(…)` / `SELECT * FROM fn_…(…)`.
  Prohibidos `INSERT INTO`, `UPDATE … SET`, `DELETE FROM`, `SELECT … FROM tabla` y escrituras ORM
  (`session.add`, `session.delete`, `.query.`).
- **[C-P2]** Las rutas leen el contexto con `read_request_ctx` y `resolve_id_empresa` (o `_require_ctx`).
- **[C-P3]** Los servicios pasan `p_id_empresa` a cada SP.
- **[C-P4]** Los archivos Python compilan (`py_compile`) y los tests del servicio pasan (`pytest`).
- **[R-P1]** `id_empresa` sale del contexto (`X-Company-Id` vía gateway), nunca solo del body para EMPRESA.
- **[R-P2]** `require_user_id` en escrituras; `p_user_id` llega al SP para auditoría.
- **[R-P3]** Errores del SP mapeados a 400/404/409 con mensaje legible (patrón `_handle_db_error`).
- **[R-P4]** Tests con mock del SP que comprueban que `p_id_empresa` y `p_user_id` se propagan.

## NestJS — lectura (paso 05)

- **[C-N1]** El resolver no declara `@Mutation`: Nest es solo lectura.
- **[C-N2]** Cada `@Query` recibe `@Args('id_empresa')`.
- **[C-N3]** Compila (`tsc --noEmit`) sin errores en los archivos tocados.
- **[R-N1]** El service filtra **todas** las lecturas por `id_empresa` (incluido `findOne(id, id_empresa)`).
- **[R-N2]** Entities TypeORM con las columnas reales del SQL de 02 (no inventar).
- **[R-N3]** Entities y módulo registrados en `app.module.ts`.

## Gateway (paso 06)

- **[C-G1]** Los services que llaman a Python construyen cabeceras con `ctxHeaders` / `resolveCtxHeaders`.
- **[C-G2]** Cada query de `manifiesto.queries_graphql` está enrutada al Nest del dominio en `graphql.js`.
- **[C-G3]** Esas queries están cubiertas por la validación de empresa de `graphql.js`
  (función `assert…EmpresaAlignment`): un usuario EMPRESA no puede pedir otra `id_empresa`.
- **[C-G4]** Los `.js` tocados pasan `node --check`.
- **[R-G1]** GET → Nest, POST/PUT/PATCH/DELETE → Python. El gateway no habla con la BD.
- **[R-G2]** Rutas nuevas registradas en `app.js` con prefijo `/api`.

## Front (paso 07)

- **[C-F1]** Las vistas nuevas (no declaradas en `front_subcomponentes`) usan `useConfigEmpresaScope` o `isScopeGlobal`.
- **[C-F2]** Cada ruta de `manifiesto.rutas_front` está en `Router.tsx` y su vista se carga con `lazy(() => import(…))`.
- **[C-F3]** Sin `any`, `as any`, `@ts-ignore` ni `@ts-expect-error` en líneas nuevas.
- **[C-F4]** Las llamadas van al gateway: ni `localhost:30xx` distinto de 3002 ni puertos de servicios.
- **[C-F5]** Compila (`tsc --noEmit`) sin errores en los archivos tocados.
- **[R-F1]** EMPRESA: sin combo, empresa del JWT. GLOBAL: `ConfigEmpresaBar` y aviso "Seleccione una empresa…" sin listar.
- **[R-F2]** Catálogos independientes en paralelo (`Promise.all`), sin cascadas de red ni spinners eternos.
- **[R-F3]** Textos en español; nombres propios de KORVENA (no literales de Dolibarr).

## Menú y permisos (paso 08)

- **[C-M1]** El SQL de menú inserta en `perfil_menu_permiso` con `ON CONFLICT (id_perfil, id_item)`.
- **[C-M2]** Todo `menu_item` nuevo del script recibe permisos (salvo ids en `menu_items_existentes`).
- **[R-M1]** Idempotente: UUID fijos + `WHERE NOT EXISTS` / `ON CONFLICT`.
- **[R-M2]** Permisos para los perfiles administradores **de cada empresa** (los perfiles son por `id_empresa`);
  nunca borrar ni reemplazar permisos existentes.
- **[R-M3]** Las rutas de `menu_item.ruta` coinciden con `rutas_front`.

## Transversal

- **[R-X1]** Nada de código copiado de Dolibarr (GPLv3): nombres, SQL y textos propios.
- **[R-X2]** Solo archivos del módulo; nada de refactors de otros módulos.
- **[R-X3]** Sin comentarios que narren el cambio; comentarios solo para restricciones no evidentes.
