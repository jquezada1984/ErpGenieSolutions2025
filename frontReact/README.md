# frontReact — interfaz de KORVENA

Aplicación React 18 + Vite 4 (JavaScript/TypeScript). Es la UI del ERP multiempresa; no accede directamente a PostgreSQL, al broker ni al motor contable. Puerto **3000** (Vite dev, Nginx 80 interno en prod).

## Organización y flujo

- `src/main.tsx`, `src/App.tsx`: entrada y aplicación.
- `src/routes/`, `src/layouts/`, `src/views/`: navegación y pantallas de los dominios.
- `src/components/`: componentes compartidos (formularios, grillas, controles de empresa).
- `src/config/apollo-client.ts`: GraphQL por `VITE_GATEWAY_URL/graphql`.
- `src/_apis_/`: clientes de REST al gateway; `src/hooks/`, `src/utils/` y `src/store/`: estado y utilidades.

`frontReact → gateway-api:3002 → NestJS (lectura) o Python (escritura)`.
`VITE_GATEWAY_URL` debe ser una URL resoluble desde el **navegador**; por ejemplo, en desarrollo local `http://localhost:3002`. Existe un override de depuración del menú `VITE_MENU_GRAPHQL_URL` (no recomendado como ruta normal). Nunca incluir secretos de servidor en variables VITE.

## Multiempresa y permisos

Usar JWT, el hook `useJwtPayload` y `isScopeGlobal` en `src/utils/scopeAcceso.ts`. EMPRESA permanece en la empresa asignada; GLOBAL selecciona una antes de listar o editar. La UI no sustituye validación de autorización en servidor. El menú depende de MenuNestJs y la configuración en BD.

## Contabilidad actual

- `src/views/contabilidad/`: plan/diarios, transferencia, operativa e informes.
- `informes/InformesContables.tsx`: balance de comprobación con saldo anterior y final, estado de resultados y balance general.
- `operativa/CerrarPeriodo.tsx`: consulta de preflight y confirmación del cierre mensual.
- `src/_apis_/contabilidad.js`: adaptadores REST de operaciones; las consultas utilizan GraphQL.

El asiento de cierre anual sigue siendo operación SQL administrativa, no pantalla. Un documento validado puede estar pendiente de contabilizar; el navegador no publica RabbitMQ directamente. Ver [manual de fases 3–5](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).

## Desarrollo / pruebas

```bash
npm install
npm run dev
npm run build
npm test
```

Configurar gateway y autenticación antes de probar pantallas. El build React fue validado para las fases 3–5; las pruebas de navegación y permisos sobre el stack real todavía requieren homologación.

[Arquitectura del ERP](../README.md) · [Pruebas](../docs/TESTING.md) · [React oficial](https://react.dev/).
