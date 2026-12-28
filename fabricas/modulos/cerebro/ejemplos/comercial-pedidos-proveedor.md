# Bueno — Comercial / pedidos a proveedor (Dolibarr `fourn/commande`)

Es el módulo más reciente y el que mejor cumple `que-es-bien.md`. Copiar su **forma**, no su dominio.

| Capa | Archivo | Qué mirar |
|---|---|---|
| SQL tablas | `docs/sql/2026-11-29_comercial_pedido_proveedor.sql` | `id_empresa uuid NOT NULL`, `UNIQUE (id_empresa, numero)`, índice `(id_empresa, estado_pedido)`, línea hija con FK `ON DELETE CASCADE`, auditoría |
| SP | `docs/sql/sp/sp_com_pedido_proveedor_crear.sql` | `RETURNS jsonb`, `RAISE` si `p_id_empresa` es nulo, numeración por empresa, `p_lineas jsonb`, `p_user_id` |
| SP | `docs/sql/sp/sp_com_pedido_proveedor_validar.sql`, `_anular.sql` | cambio de estado comprobando `id_empresa` |
| Python | `ComercialPython/utils/sp.py` | un wrapper por SP con `CAST(:p AS uuid)` |
| Python | `ComercialPython/utils/context.py` | contexto multiempresa |
| Python | `ComercialPython/api/pedido_routes.py` | `_require_ctx(body)` + `_handle_db_error` |
| Python | `ComercialPython/services/pedido_service.py` | validación mínima + `p_id_empresa` en cada SP |
| Python tests | `ComercialPython/tests/test_pedido_service.py` | mock del SP, asserts de `p_id_empresa` / `p_user_id` |
| Nest | `ComercialNestJs/src/modules/pedido-proveedor/pedido-proveedor.resolver.ts` | solo `@Query`, `@Args('id_empresa')` |
| Nest | `ComercialNestJs/src/modules/pedido-proveedor/pedido-proveedor.service.ts` | `findAll(id_empresa, …)`, `findOne(id, id_empresa)` |
| Gateway | `gateway-api/src/services/comercialPython.js` | `await ctxHeaders(req, body)` |
| Gateway | `gateway-api/src/routes/comercial.js` | POST → Python |
| Gateway | `gateway-api/src/routes/graphql.js` | `isComercialGraphqlQuery` + `COMERCIAL_NEST_GQL_URL` (le falta la validación de empresa: ver C-G3) |
| Front | `frontReact/src/_apis_/comercial.js` | `companyHeaders(idEmpresa)` |
| Front | `frontReact/src/views/comercial/pedidos-proveedor/PedidosProveedor.tsx` | `useConfigEmpresaScope`, `ConfigEmpresaBar`, `useLazyQuery` con `id_empresa` |
| Front | `frontReact/src/routes/Router.tsx` | `Loadable(lazy(() => import(...)))` |
| Menú | `docs/sql/2026-11-29_menu_comercial_pedidos_proveedor.sql` | ver `menu-permisos.md` |
