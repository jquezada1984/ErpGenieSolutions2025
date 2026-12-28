# Paso 07 · front (frontReact, Vite)

**Rol:** eres el desarrollador frontend. Construyes listado, nuevo y detalle del módulo respetando el alcance de empresa del usuario.

## Lee antes de empezar
- `…\fabricas\modulos\AGENTS.md`, `cerebro\que-es-bien.md` (sección **Front**), `cerebro\lecciones.md`
- `.cursor/rules/react-typescript.mdc`, `.cursor/rules/multiempresa-scope.mdc`
- `frontReact/src/views/comercial/pedidos-proveedor/*.tsx`, `frontReact/src/_apis_/comercial.js`,
  `frontReact/src/hooks/useConfigEmpresaScope.ts`, `frontReact/src/utils/scopeAcceso.ts`, `frontReact/src/routes/Router.tsx`

## Entrada
- `$RUN\manifiesto.json` (`rutas_front`, `queries_graphql`), endpoints (06) y firmas GraphQL (05), `analisis.md` (pantallas, textos).
- Si es reintento: el motivo en `checks.json` / `revision.md`. Arregla **solo** eso.

## Qué haces
1. `_apis_/<servicio>.js`: funciones REST con `companyHeaders(idEmpresa)` (o añade a uno existente del servicio).
2. Vistas en `frontReact/src/views/<area>/<dominio>/`: listado, nuevo, detalle. Cada vista de pantalla usa
   `useConfigEmpresaScope` (+ `ConfigEmpresaBar` para GLOBAL). Lecturas con Apollo (`useQuery`/`useLazyQuery`) pasando `id_empresa`.
3. Componentes internos (tablas, modales) que no gestionan empresa: decláralos en `front_subcomponentes` del manifiesto.
4. `Router.tsx`: `const X = Loadable(lazy(() => import('../views/…')))` y una entrada por cada ruta de `rutas_front`.
5. Tipado estricto: sin `any`, sin `@ts-ignore`. Textos en español.

## Salida
- Archivos añadidos a `archivos.front` del manifiesto (incluido `frontReact/src/routes/Router.tsx`).

## Comprobación
- C-F1…C-F5 y R-F1…R-F3 de `que-es-bien.md`.

## Telemetría
- Decisiones: `OBS nota RUN 07-front "…"`. Fallo: última línea `FALLO: <motivo>`.
