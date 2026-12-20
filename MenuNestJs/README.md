# MenuNestJs — menú y permisos

Servicio NestJS/Apollo GraphQL sobre PostgreSQL, puerto **3003** en desarrollo y producción.
Obtiene menús y permisos de acceso por perfil, utilizados al construir navegación y controles del frontend.

`frontReact → gateway-api → MenuNestJs → PostgreSQL`.

- `src/resolvers/autorizacion.resolver.ts`: consultas de permisos, sección, perfil, rutas, estadísticas y menú ordenado.
- `src/services/autorizacion.service.ts`: reglas de consulta y permisos.
- `src/entities/`, `src/types/`: contratos.
- `migrations/`: configuración de menús y permisos versionada.
- InicioNestJs gestiona identidad; InicioPython maneja escrituras de menú y perfil según el router.

Ver [consultas GraphQL y permisos](../docs/GRAPHQL_PERMISOS_MENU.md) y [menú](../docs/MENU_Y_PERMISOS.md).

## Seguridad

No asumir autorización de backend porque un menú se oculte. Los servidores validan identidad, empresa y permiso
aplicable. No consultar empresas ajenas al alcance EMPRESA. Ver [regla multiempresa](../.cursor/rules/multiempresa-scope.mdc).

## Desarrollo

Configurar `DATABASE_URL`, `PORT` y CORS con datos locales; aplicar sólo migraciones correspondientes
en un entorno autorizado.

```bash
npm install --legacy-peer-deps
npm run start:dev
npm run build
npm test
```

[Arquitectura del ERP](../README.md).
