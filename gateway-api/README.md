# gateway-api — entrada del ERP KORVENA

API Gateway Fastify sobre Node.js. Puerto **3002** en ambos Compose. Los clientes React consumen `/graphql` y `/api/*`; los destinos se resuelven mediante clientes HTTP por servicio. No contiene el motor contable ni consultas directas a PostgreSQL.

## Arquitectura

```mermaid
flowchart TD
    UI[frontReact] --> G["Fastify :3002"]
    G --> Q["routes/graphql.js / selección de destino"]
    G --> REST["routes/* / REST"]
    Q --> N[NestJS de dominio]
    REST --> N
    REST --> P[Python de dominio]
    REST --> S[Media / DocumentApi]
```

`src/app.js` registra los routers; `src/routes/graphql.js` identifica operaciones y envía la petición al Nest correspondiente; no es una federación GraphQL. `src/routes/contabilidad.js` y los demás routers enlazan a `src/services/*` (clientes Axios). Algunos GET REST consultan GraphQL.

| Dominio | Lectura | Escritura / destino |
|---|---|---|
| Inicio | InicioNestJs (incluye login) | InicioPython |
| Menú | MenuNestJs | InicioPython |
| Tercero/Socio/Contacto | TerceroNestJs | TerceroPython (hay excepciones GraphQL) |
| Ítem | ItemNestJs | ItemPython |
| Inventario | InventarioNestJs | InventarioPython |
| Financiero | FinancieroNestJs | FinancieroPython |
| Contabilidad | ContabilidadNestJs | ContabilidadPython |
| Banco/Caja | BancoCajaNestJs | BancoCajaPython |
| Gastos | GastoNestJs | GastoPython |
| Comercial | ComercialNestJs | ComercialPython |
| Media/Documentos | REST | MediaServiceNestJs / DocumentApi |

Consultar [mapa de puertos y perfiles](../README.md#2-inventario-de-servicios). No todos los destinos están en ambos Compose; por ejemplo, dev no declara Gasto/BancoCajaPython/Media y prod no declara DocumentApi.

## Contexto de seguridad

- `src/utils/requestContext.js` resuelve información de usuario y cabeceras efectivas: `X-Company-Id`, `X-User-Id`, `X-Scope-Acceso`. EMPRESA debe quedar limitado a su empresa; GLOBAL usa selección dentro de sus permisos. Propagar JWT a los servicios según el contrato.
- Verificar autorización también en los servicios: un header por sí solo no es una autorización global.
- CORS, límites y destinos internos se configuran por entorno. Evitar exposición directa de los servicios de negocio.

## Contabilidad posterior a fases 1–5

`GET /api/periodos-contables/:id/preflight` se reenvía a ContabilidadPython; el cierre utiliza el servicio de escritura. Los informes se consultan por GraphQL. El gateway **no** publica eventos contables ni expone la ruta interna `procesar-evento`; las validaciones de documento las procesan Financiero/Inventario y su Outbox. Ver [fases 3–5](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).

## Variables de entorno

| Variables | Uso |
|---|---|
| `GATEWAY_PORT`, `CORS_ORIGIN` | Escucha y orígenes |
| `PYTHON_SERVICE_URL`, `NESTJS_SERVICE_URL`, `MENU_SERVICE_URL` | Inicio y menú |
| `<DOMINIO>_NEST_GQL_URL`, `<DOMINIO>_PY_BASE_URL` | Destino específico; usar los nombres reales en Compose |
| `MEDIA_SERVICE_BASE_URL`, `DOCUMENT_API_BASE_URL` | Archivos y PDF |

Destinos internos de Docker: nombre de servicio y puerto del contenedor, no puerto publicado del host. Los valores de autorización y secrets se gestionan en entorno; no se escriben en el README.

## Desarrollo

```bash
npm install
npm run dev
npm test
```

`npm start` arranca el servicio sin hot reload. Preparar el entorno y servicios destino antes de probar las rutas. Ver [arquitectura global](../README.md), [login](../docs/CONEXION_LOGIN.md) y [pruebas](../docs/TESTING.md).
