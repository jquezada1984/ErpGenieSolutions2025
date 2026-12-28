# Contexto de KORVENA para la fábrica

## Reglas del repo (fuente de verdad; si chocan con este archivo, mandan ellas)

- `.cursor/rules/erp-arquitectura-modulos.mdc` — microservicios: lectura Nest/GraphQL, escritura Python/REST, gateway en medio.
- `.cursor/rules/multiempresa-scope.mdc` — `scope_acceso` EMPRESA / GLOBAL en UI, gateway y servicios.
- `.cursor/rules/acceso-bd-solo-sp.mdc` — Python/C# solo invocan SP/fn; nada de SQL embebido nuevo.
- `.cursor/rules/react-typescript.mdc` — Vite + React, `lazy` + `Loadable`, sin `any`.
- Referencias: `AUDITORIA_Y_CONEXION_ITEM.md`, `docs/MENU_Y_PERMISOS.md`, `Plan/PLAN_SCOPE_ACCESO_USUARIOS.md`.

## Flujo

```
frontReact (3000) → gateway-api (3002) → { <Dominio>NestJs (GraphQL lectura) | <Dominio>Python (REST escritura → SP) } → PostgreSQL
```

## Dónde va cada cosa (patrón Comercial, el más completo)

| Capa | Archivos de referencia |
|---|---|
| Tablas | `docs/sql/2026-11-29_comercial_pedido_proveedor.sql` |
| SP | `docs/sql/sp/sp_com_pedido_proveedor_crear.sql` (+ `_validar`, `_anular`) |
| Python wrapper SP | `ComercialPython/utils/sp.py` (`_exec_select_json`) |
| Python contexto | `ComercialPython/utils/context.py` (`read_request_ctx`, `resolve_id_empresa`, `require_user_id`) |
| Python rutas / servicio | `ComercialPython/api/pedido_routes.py`, `ComercialPython/services/pedido_service.py`, registro en `ComercialPython/app.py` |
| Python tests | `ComercialPython/tests/test_pedido_service.py` |
| Nest | `ComercialNestJs/src/modules/pedido-proveedor/{entities,*.resolver.ts,*.service.ts,*.module.ts}`, registro en `src/app.module.ts` |
| Gateway Python | `gateway-api/src/services/comercialPython.js` (`ctxHeaders`) |
| Gateway rutas | `gateway-api/src/routes/comercial.js`, registro en `gateway-api/src/app.js` |
| Gateway GraphQL | `gateway-api/src/routes/graphql.js`: `isComercialGraphqlQuery` → `getTargetService`; validación de empresa en `assertGastoEmpresaAlignment` |
| Front API | `frontReact/src/_apis_/comercial.js` (`companyHeaders`, `extractApiError`) |
| Front vistas | `frontReact/src/views/comercial/pedidos-proveedor/*.tsx` |
| Front rutas | `frontReact/src/routes/Router.tsx` (`Loadable(lazy(() => import(...)))`) |
| Front empresa | `frontReact/src/hooks/useConfigEmpresaScope.ts`, `frontReact/src/utils/scopeAcceso.ts` (`isScopeGlobal`), `frontReact/src/hooks/useJwtPayload.ts`, `ConfigEmpresaBar` |
| Menú | `docs/sql/2026-11-29_menu_comercial_pedidos_proveedor.sql` |

Otros patrones: Terceros (`frontReact/src/views/terceros/Terceros.tsx`), Banco-Cajas
(`BancoCajaPython/`, `BancoCajaNestJs/`, `frontReact/src/views/banco-cajas/secciones/SeccionCuentaEmpresa.tsx`),
Inventario (`InventarioPython/utils/sp.py`).

## Servicios existentes (preferir extender uno antes que crear otro)

`InicioPython/NestJs` (usuarios, empresas, catálogos), `MenuNestJs`, `TerceroPython/NestJs`, `ItemPython/NestJs`,
`InventarioPython/NestJs`, `BancoCajaPython/NestJs`, `GastoPython/NestJs`, `FinancieroPython/NestJs`,
`ContabilidadPython/NestJs`, `ComercialPython/NestJs` (compras/ventas: pedidos, recepciones).

Un microservicio nuevo exige `docker-compose*.yml` + env del gateway → **pedir OK a la persona** antes.

Contenedores dev (para compilar en Docker): `erp-frontend-dev`, `erp-comercial-nestjs-service-dev`,
`erp-item-nestjs-service-dev`, … (`container_name` en `docker-compose.dev.yml`, montados en `/app`).

## Dolibarr (inspiración, GPLv3 — no copiar código)

Raíz: `C:\proyectos\dolibarcodigo\dolibarr-develop\htdocs` (develop 25.0.0-beta).

| Qué buscar | Dónde |
|---|---|
| Tablas | `install/mysql/tables/llx_<tabla>.sql` y `.key.sql` (índices/únicos) |
| Clase y estados | `<modulo>/class/<clase>.class.php` (constantes `STATUS_*`, métodos `create`, `validate`, `cancel`…) |
| Pantallas | `<modulo>/card.php` (ficha), `<modulo>/list.php` (listado) |
| Textos | `langs/es_ES/<modulo>.lang` |
| Permisos | `core/modules/mod<Modulo>.class.php` (`$this->rights`) |

Módulos típicos: `propal` (presupuestos), `commande` (pedidos de cliente), `fourn/commande` (pedidos a proveedor, ya portado),
`expedition` (envíos), `contrat` (contratos), `fichinter` (intervenciones), `compta/facture` (facturas).

### Mapeo Dolibarr → KORVENA

| Dolibarr | KORVENA |
|---|---|
| `entity integer` | `id_empresa uuid NOT NULL` (FK `empresa`) |
| `UNIQUE (ref, entity)` | `UNIQUE (id_empresa, numero)` |
| `rowid integer AUTO_INCREMENT` | `id_<tabla> uuid DEFAULT gen_random_uuid()` |
| `fk_soc` | `id_tercero uuid` |
| `fk_product` | `id_item uuid` |
| `fk_user_author`, `fk_user_modif`, `datec`, `tms` | `created_by`, `updated_by`, `created_at`, `updated_at` |
| `fk_statut` / `status` | `estado_<doc> varchar` con valores en español + `estado boolean` (activo) |
| `note_public` / `note_private` | `nota_publica` / `nota_interna` |
| `total_ht` / `total_tva` / `total_ttc` | `subtotal` / `total_impuesto` / `total` (`numeric(18,4)`) |
| `rights` del módulo | `menu_item` + `perfil_menu_permiso` |
