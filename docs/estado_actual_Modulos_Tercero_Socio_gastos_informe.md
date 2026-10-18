# Estado actual de los módulos Terceros, Socios y Gastos — Informe técnico

> **Propósito:** describir, a partir del código actual del repositorio, cómo están construidos los módulos **Terceros**, **Socios** y **Gastos** del ERP Genie: desde el frontend, pasando por el API Gateway, hasta los microservicios backend y la base de datos.
>
> **Fecha de corte:** 18 de octubre de 2026.
> **Fuente:** revisión directa del código (no solo de la documentación de planificación). Cuando un documento previo contradice al código, prevalece el código.
> **Audiencia:** equipo técnico y asistentes de IA que necesiten contexto completo para proponer cambios.

---

## Índice

1. [Resumen ejecutivo](#1-resumen-ejecutivo)
2. [Arquitectura general del monorepo](#2-arquitectura-general-del-monorepo)
3. [Stack y librerías por capa](#3-stack-y-librerías-por-capa)
4. [Convenciones transversales: multiempresa, cabeceras y seguridad](#4-convenciones-transversales-multiempresa-cabeceras-y-seguridad)
5. [Módulo Terceros](#5-módulo-terceros)
6. [Módulo Socios](#6-módulo-socios)
7. [Módulo Gastos](#7-módulo-gastos)
8. [Infraestructura Docker](#8-infraestructura-docker)
9. [Brechas, inconsistencias y deuda técnica](#9-brechas-inconsistencias-y-deuda-técnica)
10. [Recomendaciones priorizadas](#10-recomendaciones-priorizadas)
11. [Anexo: mapa rápido de archivos](#11-anexo-mapa-rápido-de-archivos)

---

## 1. Resumen ejecutivo

Los tres módulos siguen el mismo patrón **CQRS ligero** del monorepo: **la lectura pasa por NestJS con GraphQL** y **la escritura por Python (Flask) con REST**. El frontend nunca habla directamente con un microservicio: todo pasa por `gateway-api` (Fastify, puerto 3002).

| Módulo | Lectura (GraphQL) | Escritura (REST) | Estado general |
|---|---|---|---|
| **Terceros** (clientes, proveedores, potenciales, contactos) | `TerceroNestJs` | `TerceroPython` | Funcional y en uso. Arrastra deuda: rutas REST inconsistentes, ORM en lugar de stored procedures y Nest sin autenticación. |
| **Socios** | `TerceroNestJs` (módulo `socio`) | `TerceroPython` (blueprint `socio`) | Funcional de punta a punta. **No tiene microservicios propios**: vive dentro de los servicios de Terceros. |
| **Gastos** (gastos y categorías) | `GastoNestJs` (3017) | `GastoPython` (3018) | El más reciente y el mejor aislado: puertos no publicados, alineación de empresa en el gateway y tests de integración. Tiene un bug visible en el combo de impuestos. |

Puntos clave para quien vaya a modificar estos módulos:

- **Ninguno de los tres cumple todavía la regla "Python solo con stored procedures"** (`.cursor/rules/acceso-bd-solo-sp.mdc`). Todos escriben con SQLAlchemy ORM. Gastos usa además una función PostgreSQL para la numeración.
- **La seguridad descansa en el gateway.** Los servicios NestJS no tienen guards JWT y los servicios Python no usan `@jwt_required`: confían en las cabeceras `X-Company-Id`, `X-User-Id` y `X-Scope-Acceso` que reescribe el gateway.
- **Multiempresa** está implementado en los tres, pero con variantes: Terceros y Socios usan `useConfigEmpresaScope` + `ConfigEmpresaBar`; Gastos lo resuelve a mano con `useJwtPayload` + `SelectEmpresa`.

---

## 2. Arquitectura general del monorepo

### 2.1 Flujo de comunicación

```mermaid
flowchart LR
    subgraph Front["frontReact (React + Vite) :3000"]
        V[Vistas .tsx]
        AP[Apollo Client<br/>GraphQL]
        AX[Axios<br/>_apis_/*.js]
    end

    subgraph GW["gateway-api (Fastify) :3002"]
        GQL["/graphql<br/>proxy + getTargetService()"]
        REST["/api/*<br/>routes/*.js"]
        CTX[requestContext.ctxHeaders<br/>X-Company-Id / X-User-Id / X-Scope-Acceso]
    end

    subgraph Lectura["Lectura — NestJS + GraphQL + TypeORM"]
        TN[TerceroNestJs :3001<br/>host 3006]
        GN[GastoNestJs :3017<br/>no publicado]
        IN[InicioNestJs :3001<br/>catálogos, empresas, impuestos]
    end

    subgraph Escritura["Escritura — Flask + SQLAlchemy"]
        TP[TerceroPython :3004]
        GP[GastoPython :3018<br/>no publicado]
    end

    DB[(PostgreSQL<br/>Supabase)]

    V --> AP --> GQL
    V --> AX --> REST
    GQL --> TN & GN & IN
    REST --> CTX --> TP & GP
    REST -. lecturas REST puntuales .-> TN
    TN & GN & IN --> DB
    TP & GP --> DB
```

### 2.2 Reglas de enrutamiento

| Tipo de operación | Canal desde el front | Destino |
|---|---|---|
| Listados, detalle, selects | Apollo → `POST /graphql` del gateway | El gateway decide el Nest destino según el texto de la query (`getTargetService` en `gateway-api/src/routes/graphql.js`) |
| Algunos selects REST (roles de socio, terceros disponibles) | Axios → `GET /api/...` | El gateway traduce a una query GraphQL contra el Nest |
| Crear, actualizar, cambiar estado | Axios → `POST/PUT/PATCH/DELETE /api/...` | Servicio Python del dominio |

### 2.3 Cómo decide el gateway a qué Nest enviar una query GraphQL

`getTargetService()` inspecciona el **texto** de la query (búsqueda por subcadena) en este orden aproximado:

1. `paises`, `provincias`, `monedas` → **InicioNestJs**.
2. Queries de Gastos (`categoriasGasto`, `categoriaGasto`, `gastos(`, `gasto(`) → **GastoNestJs** (`GASTO_NEST_GQL_URL`).
3. Queries de Terceros y Socios (`terceros`, `tercero(`, `clientes`, `proveedoresBusqueda`, `contactosByTercero`, `contacto(`, `incoterms`, `tiposTercero`, `representantesPorEmpresa`, `rolesSocio`, `tercerosDisponiblesParaSocio`, `socios`, `socio(`) → **TerceroNestJs** (`TERCERO_NEST_GQL_URL`).
4. Cualquier otra (`empresas`, `condicionesPago`, `formasPago`, `tamanosEmpresa`, `tiposEntidadComercial`, `impuestos`…) → **InicioNestJs** por defecto.

> **Riesgo conocido:** al ser detección por subcadena, una query que contenga accidentalmente `socios` o `gasto(` en otro contexto puede enrutarse mal. Ver [§9](#9-brechas-inconsistencias-y-deuda-técnica).

---

## 3. Stack y librerías por capa

### 3.1 Frontend — `frontReact/package.json`

| Librería | Versión | Uso en estos módulos |
|---|---|---|
| `react` / `react-dom` | ^18.2.0 | Base de la UI |
| `vite` | ^4.4.5 | Build y dev server |
| `@apollo/client` | ^3.13.8 | Lecturas GraphQL (`useQuery`) |
| `graphql` | ^16.11.0 | Definición de queries con `gql` |
| `axios` | ^1.5.1 | Escrituras REST (`_apis_/*.js`) |
| `react-router-dom` | ^6.16.0 | Rutas (`src/routes/Router.tsx`) |
| `reactstrap` / `bootstrap` | ^9.2.0 / ^5.3.2 | Componentes visuales |
| `react-hook-form` + `@hookform/resolvers` | ^7.60.0 / ^3.9.0 | Formularios de Socios y Gastos |
| `formik` | ^2.4.5 | Formularios más antiguos de Terceros |
| `yup` | ^1.2.0 | Validación (todos los módulos; no se usa zod) |
| `react-table` | — | Tabla del listado de Socios |

Configuración de Apollo: `frontReact/src/config/apollo-client.ts`.

- URI: `${VITE_GATEWAY_URL || 'http://localhost:3002'}/graphql`.
- `mainClient`/`client`: añade `Authorization` y `X-Company-Id`. Para usuarios GLOBAL toma la empresa de `sessionStorage['erp.id_empresa']`.
- `menuClient`: cliente separado para menú y permisos.

### 3.2 Gateway — `gateway-api/package.json`

| Librería | Versión |
|---|---|
| `fastify` | ^4.24.0 |
| `@fastify/cors` | ^8.4.0 |
| `@fastify/helmet` | ^11.1.0 |
| `axios` | ^1.6.0 (clientes HTTP hacia los microservicios) |
| `dotenv` | ^16.3.0 |
| `jest` / `nodemon` | ^29.7.0 / ^3.0.0 (dev) |

### 3.3 Backend NestJS (TerceroNestJs y GastoNestJs)

| Librería | Versión |
|---|---|
| `@nestjs/*` | ^11 |
| `@nestjs/graphql` + `@nestjs/apollo` | ^12 |
| `@apollo/server` | ^4.11 |
| `typeorm` | ^0.3.27 (`synchronize: false`) |
| `graphql` | ^16.8.1 |
| `pg` | ^8.16.3 |

Estilo GraphQL: **code-first** (decoradores `@ObjectType`, `@Field`, `@Query`), con `schema.gql` generado.

### 3.4 Backend Python (TerceroPython y GastoPython)

| Librería | Versión |
|---|---|
| `Flask` | 2.3.3 |
| `Flask-SQLAlchemy` | 3.1.1 (arrastra SQLAlchemy 2.1.x) |
| `Flask-CORS` | 4.0.0 |
| `psycopg2-binary` | 2.9.9 |
| `marshmallow` | 3.21.1 |
| `flask-jwt-extended` | 4.6.0 (cargado, no aplicado en rutas) |
| `python-dotenv` | 1.0.1 |
| `requests` | 2.31.0 (solo TerceroPython) |
| `pytest` | 8.3.4 (solo GastoPython) |

Imagen base: `python:3.12-slim`. Arranque: `python app.py`.

> **Nota operativa (oct-2026):** SQLAlchemy 2.1 interpreta `postgresql://` como el driver `psycopg` (v3), que no está instalado. Los `config/config.py` de los servicios Python fuerzan `postgresql+psycopg2://` con la función `_with_psycopg2()`. Si se crea un servicio Python nuevo, debe repetir este ajuste o fijar `SQLAlchemy<2.1`.

---

## 4. Convenciones transversales: multiempresa, cabeceras y seguridad

### 4.1 Alcance de acceso (`scope_acceso`)

El JWT del usuario incluye `id_empresa` y `scope_acceso`:

| Valor | Comportamiento esperado en UI | Comportamiento en gateway |
|---|---|---|
| `EMPRESA` | Sin combo de empresas; todo se filtra por `id_empresa` del JWT | Fuerza `X-Company-Id = id_empresa del usuario` e ignora lo que mande el cliente |
| `GLOBAL` | Combo de empresas obligatorio antes de listar o editar | Acepta la empresa del header o del body (selección de UI) y, si falta, usa la del JWT |

Piezas de frontend reutilizables:

- `frontReact/src/utils/scopeAcceso.ts` → `isScopeGlobal(payload)`.
- `frontReact/src/hooks/useJwtPayload.ts` → payload decodificado.
- `frontReact/src/hooks/useConfigEmpresaScope.ts` + `frontReact/src/components/ConfigEmpresaBar.tsx` → patrón estándar de listado.
- `SelectEmpresa` → combo simple de empresas.

### 4.2 Cabeceras de contexto

`gateway-api/src/utils/requestContext.js` → `ctxHeaders()` construye:

| Cabecera | Origen |
|---|---|
| `X-Company-Id` | Empresa resuelta según el scope (ver tabla anterior) |
| `X-User-Id` | Usuario del JWT (hoy llega desde una cabecera del front; no se re-firma) |
| `X-Scope-Acceso` | Scope obtenido de InicioNestJs (`getUsuarioScope`) |

Para saber el scope real, el gateway consulta el usuario en InicioNestJs (`NESTJS_SERVICE_URL`).

### 4.3 Modelo de seguridad actual

- El gateway **no tiene middleware JWT global**: reenvía `Authorization` y reescribe las cabeceras de contexto.
- **NestJS:** sin `AuthGuard` en los resolvers de estos módulos. El aislamiento por empresa depende de los argumentos `id_empresa` o de la cabecera `X-Company-Id`.
- **Python:** `JWTManager` está inicializado, pero las rutas de negocio no usan `@jwt_required`. Confían en las cabeceras del gateway.
- **Gastos** es el único módulo que **no publica sus puertos al host** (3017/3018). Así, solo el gateway puede llamarlos dentro de la red Docker. Terceros publica 3004 y 3006, de modo que cualquiera en la máquina puede saltarse el gateway.

---

## 5. Módulo Terceros

### 5.1 Modelo de dominio

Un **tercero** es una única fila en la tabla `tercero`, con banderas booleanas que determinan su rol:

- `cliente = true` → aparece en **Clientes**.
- `proveedor = true` → aparece en **Proveedores**.
- `cliente_potencial = true` → aparece en **Clientes potenciales**.

Un mismo tercero puede tener varios roles a la vez. Los **contactos** viven en la tabla `contacto_direccion`, asociados a un tercero.

### 5.2 Frontend

**Estructura de carpetas** (`frontReact/src/views/terceros/`):

```
terceros/
├── Terceros.tsx / NuevoTercero.tsx / EditarTercero.tsx
├── Clientes.tsx / NuevoCliente.tsx / EditarCliente.tsx
├── ClientesPotenciales.tsx / NuevoClientePotencial.tsx / EditarClientePotencial.tsx
├── Proveedores.tsx / NuevoProveedor.tsx / EditarProveedor.tsx
├── ConfiguracionTercero.scss          (también lo reutiliza Socios)
├── schemas/NuevoTerceroSchema.ts      (yup)
├── secciones/
│   ├── SeccionTerceroGeneral.tsx
│   ├── SeccionTerceroUbicacionContacto.tsx
│   └── SeccionTerceroComercialOrganizacion.tsx   (SelectEmpresa, condición/forma de pago, representante…)
└── contactos/
    ├── Contactos.tsx / NuevoContacto.tsx / EditarContacto.tsx
    ├── schemas/NuevoContactoSchema.ts
    └── secciones/ SeccionContactoGeneral | SeccionContactoContacto | SeccionContactoDireccion
```

Además: `views/dashboards/DashboardTerceros.tsx`.

**Rutas** (`src/routes/Router.tsx`):

| Ruta | Pantalla |
|---|---|
| `/terceros`, `/terceros/nuevo`, `/terceros/editar/:id` | Terceros (todos) |
| `/clientes`, `/clientes/nuevo`, `/clientes/editar/:id` | Clientes |
| `/clientes_potenciales`, `.../nuevo`, `.../editar/:id` | Clientes potenciales |
| `/proveedores`, `.../nuevo`, `.../editar/:id` | Proveedores |
| `/terceros/:id/contactos`, `.../nuevo`, `.../editar/:contactoId` | Contactos de un tercero |
| `/terceros/dashboard` | Dashboard |

**Lecturas GraphQL** (queries escritas inline en cada vista):

| Operación | Campo raíz | Servicio destino | Vista |
|---|---|---|---|
| `GetTerceros` | `terceros(id_empresa)` | TerceroNestJs | Terceros, Proveedores, ClientesPotenciales |
| `GetClientes` | `clientes(id_empresa)` | TerceroNestJs | Clientes |
| `GetTercero` | `tercero(id_tercero)` | TerceroNestJs | Pantallas de edición |
| `GetContactosByTercero` | `contactosByTercero` | TerceroNestJs | Contactos |
| `GetContacto` | `contacto` | TerceroNestJs | EditarContacto |
| `GetRepresentantes` | `representantesPorEmpresa` | TerceroNestJs | Sección comercial |
| `GetCondicionesPago`, `GetFormasPago`, `GetEmpresas`, `GetTiposEntidad`, `GetTamanosEmpresa`, `GetPaises` | catálogos | InicioNestJs | Formularios |

> Proveedores y Clientes potenciales **no tienen query dedicada**: cargan `terceros` y filtran en el navegador por `proveedor === true` o `cliente_potencial === true`.

**Escrituras REST** (`frontReact/src/_apis_/tercero.js` y `contacto.js`):

| Función | Método y ruta | ¿Existe en el gateway? |
|---|---|---|
| `crearTercero` | `POST /api/terceros` | Sí (registrada también en `app.js`) |
| `actualizarTercero` | `PUT /api/tercero/:id` | Sí |
| `eliminarTercero` | `DELETE /api/terceros/:id` | **No** (el gateway expone `/api/tercero/:id`) |
| `listarTerceros`, `obtenerTercero` | `GET /api/terceros[/:id]` | **No** (el gateway expone `/api/tercero[/:id]`) |
| `listarTiposTercero` | `GET /api/tercero/selects/tipo-tercero` | Sí |
| `listarCondicionesPago`, `listarFormasPago`, `listarIncoterms`, `listarPaises` | `GET /api/terceros/selects/...` | **No** (el gateway usa `/api/tercero/selects/...`) |
| `crearContacto` | `POST /api/contactos` | Sí |
| `listarContactosByTercero` | `GET /api/contactos/tercero/:id_tercero` | Sí |
| `obtenerContacto`, `actualizarContacto` | `GET/PUT /api/contactos/:id` | Sí |
| `toggleContactoEstado` | `PATCH /api/contactos/:id/estado` | Sí |

Las funciones REST sin ruta en el gateway hoy **no rompen la UI** porque las pantallas leen por GraphQL, pero son código muerto o fallaría si alguien las usara.

**Multiempresa:** los listados usan `useConfigEmpresaScope` + `ConfigEmpresaBar`; el formulario comercial usa `isScopeGlobal` + `SelectEmpresa`. El interceptor Axios de `tercero.js` siempre manda el `X-Company-Id` del JWT; para GLOBAL, la empresa elegida viaja en el body (`id_empresa`) y el gateway la respeta.

### 5.3 Gateway

Archivos: `gateway-api/src/routes/tercero.js`, `routes/contacto.js`, `services/terceroNestJs.js`, `services/terceroPython.js`.

| Método y ruta | Destino |
|---|---|
| `GET /api/tercero` | TerceroNestJs → query `terceros` |
| `GET /api/clientes` | TerceroNestJs → query `clientes` |
| `GET /api/tercero/:id` | TerceroNestJs → query `tercero` |
| `GET /api/tercero/selects/tipo-tercero` | TerceroNestJs → query `tiposTercero` |
| `GET /api/tercero/selects/condicion-pago`, `forma-pago`, `paises`, `empresas` | InicioNestJs |
| `POST /api/tercero` y `POST /api/terceros` | TerceroPython `POST /api/tercero` |
| `PUT /api/tercero/:id` | TerceroPython `PUT /api/tercero/:id` |
| `DELETE /api/tercero/:id` | TerceroPython (soft-delete) |
| `POST/GET/PUT/PATCH /api/contactos...` | TerceroPython, mismas rutas |

Variables de entorno: `TERCERO_PY_BASE_URL` (`http://tercero-python-service:3004`), `TERCERO_NEST_GQL_URL` (`http://tercero-nestjs-service:3001`), `TERCERO_PY_TIMEOUT` (15000).

Particularidades:

- `terceroPython.js` tiene **su propia copia** de la lógica de `ctxHeaders` en lugar de importar `requestContext.js`.
- `terceroNestJs.js` reenvía `Authorization`, `X-Company-Id` y `X-User-Id`, **pero no** `X-Scope-Acceso`.
- Los GET REST de listado llaman a Nest **sin `id_empresa`**, así que devolverían una lista vacía si alguien los usara.

### 5.4 Backend de lectura — TerceroNestJs

```
TerceroNestJs/src/
├── main.ts, app.module.ts, schema.gql
├── catalogos/                 (entidades legacy duplicadas)
└── modules/
    ├── catalogos/             tiposTercero, incoterms
    ├── empresa/
    ├── media/                 ResolveField de logo
    ├── socio/                 (ver §6)
    └── tercero/
        ├── tercero.resolver.ts | tercero.service.ts | tercero.module.ts | dto/ | entities/
        └── contacto/          resolver | service | dto | entities
```

| Query | Argumentos | Comportamiento |
|---|---|---|
| `terceros` | `id_empresa?` | Sin empresa devuelve `[]` |
| `clientes` | `id_empresa?` | Filtra `cliente = true` |
| `clientesBusqueda` / `proveedoresBusqueda` | `id_empresa?`, `busqueda?`, `limite = 40` | Búsqueda para selects |
| `tercero` | `id_tercero` | **Sin filtro de empresa** |
| `representantesPorEmpresa` | `id_empresa` | Usa un UUID de tipo de tercero fijo en el código |
| `contactosByTercero` / `contacto` | `id_tercero` / `id_contacto` | Sin verificación de empresa |
| `tiposTercero`, `incoterms` | — | Catálogos |

Entidades → tablas: `tercero`, `contacto_direccion`, `empresa`, `tipo_tercero_catalogo`, `condicion_pago_catalogo`, `forma_pago_catalogo`, `incoterm_catalogo`, `pais`, `tipo_entidad_comercial`.

Otros detalles:

- El resolver **también expone mutations** (`createTercero`, `updateTercero`…), aunque la arquitectura oficial escribe por Python.
- Hay entidades duplicadas (`src/catalogos` frente a `modules/catalogos`, y dos `tercero.entity`).
- El CORS de `main.ts` no incluye `X-Company-Id` en `allowedHeaders`; no afecta al flujo vía gateway, pero sí a llamadas directas desde el navegador.
- Puerto interno 3001, publicado en el host como **3006** para no chocar con InicioNestJs.

### 5.5 Backend de escritura — TerceroPython

```
TerceroPython/
├── app.py                     Flask + blueprints con url_prefix /api, /health
├── config/config.py           DATABASE_URL → postgresql+psycopg2://
├── api/                       tercero_routes.py, contacto_routes.py, socio_routes.py
├── services/                  tercero_service.py, contacto_service.py, socio_service.py
├── repositories/              tercero_repository.py, contacto_repository.py, socio_repository.py
├── schemas/                   tercero_schema.py, contacto_schema.py   (Marshmallow)
├── models/                    tercero, contacto, socio, catálogos, media
├── utils/db.py
└── Dockerfile                 python:3.12-slim, EXPOSE 3004
```

Capas: **routes → services → repositories → models**, con validación Marshmallow en la entrada.

| Método | Ruta | Acción |
|---|---|---|
| `POST` | `/api/tercero` | Crear (exige `X-Company-Id`) |
| `PUT` / `PATCH` | `/api/tercero/<id>` | Actualizar, respetando el scope |
| `DELETE` | `/api/tercero/<id>` | Soft-delete (`estado = false`) |
| `POST/GET/PUT/PATCH` | `/api/contactos...` | CRUD y toggle de contactos |
| `GET` | `/health` | Healthcheck |

- `TerceroCreateSchema` / `TerceroUpdateSchema` validan nombre, códigos, UUIDs comerciales, email, capital ≥ 0 y **al menos un rol** (cliente, proveedor o potencial).
- Scope en update/delete: GLOBAL busca solo por `id_tercero`; EMPRESA filtra también por `id_empresa`.
- Contactos: **sin validación** de que el tercero pertenezca a la empresa del usuario.
- Acceso a BD: **SQLAlchemy ORM** (`Tercero.query.filter_by`, `db.session.add/commit`). No hay stored procedures.

### 5.6 Base de datos

- Tablas: `tercero`, `contacto_direccion` y catálogos (`tipo_tercero_catalogo`, `condicion_pago_catalogo`, `forma_pago_catalogo`, `incoterm_catalogo`, `tipo_entidad_comercial`, `tamano_empresa`, `pais`, `provincia`, `empresa`).
- No hay `CREATE TABLE tercero` versionado en `docs/sql/` ni en migraciones: el esquema vive en la BD (Supabase).
- Scripts relacionados: `docs/sql/2026-08-04_diccionarios_por_empresa*.sql`, `MenuNestJs/migrations/menu-terceros.sql`.
- Stored procedures: **ninguno** (`docs/sql/sp/` solo contiene SP de inventario, stock y contabilidad).

---

## 6. Módulo Socios

### 6.1 Dónde vive

**No existen** `SocioNestJs` ni `SocioPython`. El módulo está embebido en los servicios de Terceros:

| Capa | Ubicación |
|---|---|
| Vistas | `frontReact/src/views/socios/` |
| API REST front | `frontReact/src/_apis_/socio.js` |
| Gateway | `gateway-api/src/routes/socio.js`, `services/socioNestJs.js`, `services/terceroPython.js` |
| Lectura | `TerceroNestJs/src/modules/socio/` |
| Escritura | `TerceroPython/api/socio_routes.py` + `services/socio_service.py` + `repositories/socio_repository.py` + `models/socio*.py` |

### 6.2 Modelo de datos

```mermaid
erDiagram
    rol_socio ||--o{ socio : "clasifica"
    socio ||--o{ socio_tercero : "agrupa"
    tercero ||--o| socio_tercero : "pertenece a un único socio"

    rol_socio {
        uuid id_rol_socio PK
        varchar nombre "100"
        text descripcion
        bool estado
    }
    socio {
        uuid id_socio PK
        uuid id_rol_socio FK
        date fecha_inicio
        date fecha_fin "CHECK fin >= inicio"
        bool estado
    }
    socio_tercero {
        uuid id PK
        uuid id_socio FK "ON DELETE CASCADE"
        uuid id_tercero FK "UNIQUE"
    }
```

- Un socio agrupa **uno o varios terceros**. Un tercero solo puede pertenecer a **un** socio (`UNIQUE (id_tercero)`).
- `socio` **no tiene `id_empresa`**: la empresa se deduce de los terceros vinculados.
- `rol_socio` es un catálogo **global** (no por empresa), con valores iniciales: acreedor, accionista y colaborador.
- El DDL solo está documentado en `docs/BaseDatos.sql`; no hay migración versionada ni SP.
- La tabla legacy `miembros` / `tipos_miembro` **no** pertenece a este módulo.

### 6.3 Frontend

| Archivo | Rol |
|---|---|
| `views/socios/Socios.tsx` | Listado (Apollo `useQuery` + `react-table`) |
| `views/socios/SocioForm.tsx` | Alta y edición en la misma pantalla (`react-hook-form` + `yup` + `SearchableSelect`) |

Rutas: `/socios`, `/socios/nuevo`, `/socios/:id/editar`.

**Lecturas GraphQL:**

| Operación | Campo raíz | Uso |
|---|---|---|
| `GetSocios` | `socios` (requiere cabecera `X-Company-Id`) | Listado |
| `GetSocio` | `socio(id_socio)` | Cargar edición |
| `GetEmpresasConfigScope` | `empresas` (InicioNestJs) | Combo GLOBAL |

**REST (`_apis_/socio.js`):**

| Función | Método y ruta |
|---|---|
| `listarRolesSocio` | `GET /api/socio/selects/rol-socio` |
| `listarTercerosDisponibles` | `GET /api/socio/selects/terceros?id_empresa=&id_socio=` |
| `crearSocio` | `POST /api/socio` |
| `actualizarSocio` | `PUT /api/socio/:id` |
| `toggleEstadoSocio` | `PATCH /api/socio/:id/estado` |

Validación del formulario: rol obligatorio, al menos un tercero y rango de fechas coherente.

**Multiempresa:** `useConfigEmpresaScope` + `ConfigEmpresaBar` (oculta para EMPRESA) en listado y alta. En edición GLOBAL, `SelectEmpresa` aparece deshabilitado y la empresa se infiere de `socioTerceros[].tercero.id_empresa`.

### 6.4 Gateway

| Método y ruta | Destino |
|---|---|
| `GET /api/socio/selects/rol-socio` | `socioNestJs` → GraphQL `rolesSocio` |
| `GET /api/socio/selects/terceros` | `socioNestJs` → GraphQL `tercerosDisponiblesParaSocio` |
| `POST /api/socio` | TerceroPython `POST /api/socio` |
| `PUT /api/socio/:id` | TerceroPython `PUT /api/socio/:id` |
| `PATCH /api/socio/:id/estado` | TerceroPython `PATCH /api/socio/:id/estado` |

Las queries GraphQL con `rolesSocio`, `tercerosDisponiblesParaSocio`, `socios` o `socio(` se envían a TerceroNestJs. Variables de entorno: las mismas de Terceros más `TERCERO_NEST_TIMEOUT` (10000).

### 6.5 Backend

**Lectura (TerceroNestJs, `modules/socio/`):** solo `@Query`, sin mutations.

| Query | Comportamiento |
|---|---|
| `rolesSocio` | Roles activos |
| `socios` | Join `socio → socio_tercero → tercero`, filtrado por `tercero.id_empresa` = cabecera `X-Company-Id` (obligatoria) |
| `socio(id_socio)` | Detalle por ID, **sin validar la empresa** |
| `tercerosDisponiblesParaSocio(id_empresa, id_socio?)` | Terceros activos de la empresa sin socio asignado, o ya vinculados al socio en edición |

**Escritura (TerceroPython):**

| Método | Ruta | Acción |
|---|---|---|
| `POST` | `/api/socio` | Crea cabecera y vínculos en una transacción |
| `PUT` | `/api/socio/<id>` | Actualiza y reemplaza los vínculos |
| `PATCH` | `/api/socio/<id>/estado` | Activa o desactiva |
| `GET` | `/api/socio/selects/rol-socio` | Existe, pero el gateway no lo usa |

- ORM SQLAlchemy con commit/rollback atómico de cabecera + `socio_tercero`.
- **Sin esquemas Marshmallow** para socio: la validación es manual con `ValueError`.
- Hay un soft-delete en el repositorio, pero **sin ruta HTTP**.

---

## 7. Módulo Gastos

### 7.1 Modelo de dominio

- **Categoría de gasto** (`categoria_gasto`): catálogo **por empresa** (`codigo`, `nombre`, `descripcion`, `estado`).
- **Gasto** (`gasto`): cabecera con `numero_gasto` automático (`GAS-YYYY-######`), proveedor opcional (`id_tercero`), categoría, documento de soporte, fechas, concepto, totales y `estado_gasto` (por defecto `BORRADOR`).
- **Detalle** (`gasto_detalle`): líneas con ítem opcional, impuesto, cantidad, precio y montos. Se borran en cascada con el gasto.
- **Numeración:** tabla `gasto_secuencia` + función `public.obtener_siguiente_numero_gasto(id_empresa, fecha)`, definida en `GastoPython/migrations/01_gasto_secuencia.sql`. La secuencia es por empresa y por año.

Precisión: cantidades y precios `NUMERIC(15,4)`; montos `NUMERIC(15,2)`. El backend **recalcula siempre los totales** (Decimal con redondeo `HALF_UP`) e ignora los que envía el cliente.

### 7.2 Frontend

```
frontReact/src/views/gastos/
├── Gastos.tsx                 Listado con filtros (estado, fechas, categoría, búsqueda local)
├── GastoForm.tsx              Alta y edición (solo editable en BORRADOR)
├── CategoriasGasto.tsx        CRUD de categorías + toggle de estado
├── gastosQueries.ts           Todas las queries Apollo del módulo
├── schemas/gastoSchema.ts     GastoFormSchema, CategoriaGastoSchema (yup)
└── utils/money.ts             Vista previa de cálculos (HALF_UP) y badges de estado
```

Rutas (bajo `AuthGuard` + `FullLayout`): `/gastos`, `/gastos/nuevo`, `/gastos/:id/editar`, `/gastos/categorias`.

**Lecturas GraphQL (`gastosQueries.ts`):**

| Operación | Campo raíz | Variables | Servicio |
|---|---|---|---|
| `GetEmpresasGasto` | `empresas` | — | InicioNestJs |
| `GetCategoriasGasto` | `categoriasGasto` | `id_empresa!`, `solo_activos?` | GastoNestJs |
| `GetGastos` | `gastos` | `id_empresa!`, `estado_gasto?`, `fecha_desde?`, `fecha_hasta?`, `id_categoria_gasto?`, `id_tercero?` | GastoNestJs |
| `GetGasto` | `gasto` | `id_gasto!`, `id_empresa!` | GastoNestJs (incluye `categoria` y `detalles`) |
| `GetTercerosGasto` | `terceros` | `id_empresa?` | TerceroNestJs |
| `GetItemsGasto` | `itemsListado` | `id_empresa?` | ItemNestJs |

Los impuestos se cargan con `listarImpuestos(idEmpresa)` de `_apis_/gateway.js`, que hace la query `impuestos(id_empresa, solo_activos)` contra InicioNestJs.

**Escrituras REST (`_apis_/gasto.js`):**

| Función | Método y ruta |
|---|---|
| `crearCategoriaGasto` | `POST /api/categoria-gasto` |
| `actualizarCategoriaGasto` | `PUT /api/categoria-gasto/:id` |
| `cambiarEstadoCategoriaGasto` | `PATCH /api/categoria-gasto/:id/estado` |
| `crearGasto` | `POST /api/gasto` |
| `actualizarGasto` | `PUT /api/gasto/:id` |
| `extractApiError` | Utilidad para normalizar errores |

No existen operaciones de eliminar, aprobar ni anular gastos.

**Multiempresa:** implementación manual. `useJwtPayload()` obtiene el scope, y con `scope === 'GLOBAL'` se muestra `SelectEmpresa` y no se consulta nada hasta elegir empresa. Con EMPRESA se usa `payload.id_empresa`. Cada `useQuery` envía `context: { headers: { 'X-Company-Id': idEmpresa } }`. No usa `isScopeGlobal` ni `useConfigEmpresaScope`.

**Selección de datos relacionados en el formulario:**

- Proveedor: `SearchableSelect` sobre `terceros` activos. **No filtra por `proveedor === true`**, aunque la query pide ese campo.
- Ítem: al elegirlo rellena descripción y precio de compra.
- Impuesto: **roto**. `GastoForm.tsx` llama `listarImpuestos()` sin `idEmpresa`, y la función devuelve `[]` si no recibe empresa, así que el combo siempre queda vacío.

### 7.3 Gateway

Archivos: `gateway-api/src/routes/gasto.js`, `services/gastoPython.js`, `services/gastoNestJs.js`, lógica GraphQL en `routes/graphql.js`.

| Método y ruta en gateway | Destino en GastoPython |
|---|---|
| `POST /api/categoria-gasto` | `POST /api/categoria-gasto` |
| `PUT /api/categoria-gasto/:id` | `PUT /api/categoria-gasto/:id` |
| `PATCH /api/categoria-gasto/:id/estado` | `PATCH /api/categoria-gasto/:id/estado` |
| `POST /api/gasto` | `POST /api/gasto` |
| `PUT /api/gasto/:id` | `PUT /api/gasto/:id` |

Controles propios de Gastos en el proxy GraphQL:

- `isGastoGraphqlQuery()` detecta las queries del módulo.
- `assertGastoEmpresaAlignment()` **exige `variables.id_empresa`**, impide que un usuario EMPRESA consulte otra empresa y alinea cabecera y variable para usuarios GLOBAL. Es el control multiempresa más estricto de los tres módulos.

Variables de entorno: `GASTO_NEST_GQL_URL` (`http://gasto-nestjs-service:3017`), `GASTO_PY_BASE_URL` (`http://gasto-python-service:3018`), `GASTO_NEST_TIMEOUT` (10000), `GASTO_PY_TIMEOUT` (15000). El proxy GraphQL general usa `GRAPHQL_SERVICE_TIMEOUT` (10000).

`gastoPython.js` usa el `ctxHeaders` compartido de `requestContext.js`, y deja anotada una deuda: `X-User-Id` sigue viniendo de la cabecera del front.

### 7.4 Backend de lectura — GastoNestJs (puerto 3017)

```
GastoNestJs/
├── Dockerfile                 node:20-alpine, EXPOSE 3017
└── src/
    ├── main.ts, app.module.ts
    ├── health.controller.ts   GET /health
    └── modules/
        ├── categoria-gasto/   module | resolver | service | entity | *.spec.ts
        └── gasto/             module | resolver | service | entities (gasto, gasto-detalle) | *.spec.ts
```

| Query | Argumentos | Comportamiento |
|---|---|---|
| `categoriasGasto` | `id_empresa!`, `solo_activos? = true` | Filtra por empresa |
| `categoriaGasto` | `id_categoria_gasto!`, `id_empresa!` | `null` si pertenece a otra empresa |
| `gastos` | `id_empresa!` + filtros opcionales | Solo cabeceras |
| `gasto` | `id_gasto!`, `id_empresa!` | Cabecera + categoría + detalles; `null` si es de otra empresa |

`id_empresa` es **obligatorio en todas las queries**, a diferencia de Terceros y Socios. No hay guard JWT; el resolver tiene una nota pendiente para validar `id_empresa === X-Company-Id` también dentro de Nest.

### 7.5 Backend de escritura — GastoPython (puerto 3018)

```
GastoPython/
├── app.py
├── config/config.py           Exige PostgreSQL (rechaza SQLite); _with_psycopg2; DB_SSLMODE=require
├── api/                       gasto_routes.py, categoria_gasto_routes.py
├── services/                  gasto_service.py, categoria_gasto_service.py, calculo_gasto.py
├── repositories/              gasto_repository.py, categoria_gasto_repository.py
├── schemas/                   gasto_schema.py, categoria_gasto_schema.py   (Marshmallow)
├── models/                    gasto, gasto_detalle, categoria_gasto, refs (Tercero/Item/Impuesto), pg_uuid
├── utils/                     context.py, db.py, integrity.py
├── migrations/01_gasto_secuencia.sql
└── tests/                     unitarios + integration/
```

| Método | Ruta | Acción |
|---|---|---|
| `POST` | `/api/categoria-gasto` | Crear categoría |
| `PUT` | `/api/categoria-gasto/<id>` | Actualizar categoría |
| `PATCH` | `/api/categoria-gasto/<id>/estado` | Activar o desactivar |
| `POST` | `/api/gasto` | Crear cabecera + detalles en una transacción |
| `PUT` | `/api/gasto/<id>` | Actualizar (solo en `BORRADOR`) reemplazando detalles |
| `GET` | `/health` | Healthcheck |

Formato de respuesta uniforme: `{ success, data }` o `{ success, error | errors }`.

**Reglas de negocio implementadas:**

- La categoría debe ser de la misma empresa y estar activa.
- El tercero y el ítem deben pertenecer a la misma empresa.
- El impuesto se valida solo por `id`, **sin filtrar por empresa**, aunque la tabla `impuestos` ya es multiempresa.
- Solo se edita en `BORRADOR`; se preservan `created_by` y `numero_gasto`.
- `X-User-Id` (UUID) es obligatorio para escribir.
- `utils/integrity.py` traduce errores de integridad de PostgreSQL a mensajes de negocio.

**Acceso a BD:** ORM SQLAlchemy y la función `SELECT public.obtener_siguiente_numero_gasto(:id_empresa, :fecha)`. No hay `CALL sp_...`.

**Tests:**

| Suite | Cubre | Requisito |
|---|---|---|
| `tests/test_calculo_gasto.py` | Cálculo de líneas y cabecera | Ninguno |
| `tests/test_context_integrity.py` | Resolución de usuario y empresa, mapeo de errores, auditoría | Ninguno |
| `tests/integration/test_gasto_integration.py` | Creación, rollback de numeración, concurrencia, aislamiento multiempresa, update atómico, secuencias por empresa y año | `TEST_DATABASE_URL` (se omite si no existe y nunca usa `DATABASE_URL` productiva) |
| `GastoNestJs/**/*.spec.ts` | Services con TypeORM mockeado | Ninguno |

No hay tests del gateway específicos de Gastos (sí de `requestContext`) ni de las vistas del front.

---

## 8. Infraestructura Docker

| Servicio | Contenedor | Puertos (host:contenedor) | Healthcheck | Notas |
|---|---|---|---|---|
| `tercero-python-service` | `erp-tercero-service` | 3004:3004 | — | Escritura de Terceros y Socios |
| `tercero-nestjs-service` | `erp-tercero-nestjs-service` | 3006:3001 | TCP 3001 | Lectura de Terceros y Socios |
| `gasto-nestjs-service` | `erp-gasto-nestjs-service` | **no publicado** (3017) | HTTP `/health` | `DATABASE_URL` obligatoria |
| `gasto-python-service` | `erp-gasto-python-service` | **no publicado** (3018) | HTTP `/health` | `DATABASE_URL` y `JWT_SECRET_KEY` obligatorias |
| `gateway-api` | `erp-gateway-api` | 3002 | — | Espera a que Gastos y TerceroNest estén `healthy` |
| `frontend` | `erp-frontend` | 3000:80 | — | Build de Vite servido por Nginx |

Variables comunes: `DATABASE_URL`, `CORS_ORIGINS`, `JWT_SECRET_KEY`/`JWT_SECRET`, `DB_SSLMODE`.

---

## 9. Brechas, inconsistencias y deuda técnica

### 9.1 Bugs funcionales visibles

| # | Módulo | Problema | Ubicación |
|---|---|---|---|
| B1 | Gastos | El combo de impuestos siempre está vacío: `listarImpuestos()` se llama sin `idEmpresa`. Como consecuencia, la vista previa del IVA es 0. | `frontReact/src/views/gastos/GastoForm.tsx` |
| B2 | Gastos | El selector de proveedor muestra todos los terceros activos, no solo los proveedores. | `GastoForm.tsx` |
| B3 | Socios | Tras guardar no se navega al listado ni se refresca la caché de Apollo. | `views/socios/SocioForm.tsx` |
| B4 | Terceros | Varias funciones REST del front apuntan a rutas en plural (`/api/terceros/...`) que el gateway no expone. Hoy no rompen la UI porque las pantallas leen por GraphQL. | `_apis_/tercero.js` frente a `gateway-api/src/routes/tercero.js` |

### 9.2 Seguridad y aislamiento multiempresa

| # | Problema |
|---|---|
| S1 | NestJS sin guards JWT y Python sin `@jwt_required`: todo depende del gateway. |
| S2 | Terceros publica 3004 y 3006 al host, lo que permite saltarse el gateway. Gastos sí está aislado. |
| S3 | `tercero(id)`, `contacto(id)` y `socio(id)` no verifican la empresa: cualquiera que conozca un UUID puede leer datos de otra empresa. |
| S4 | Los contactos (Python) no validan que el tercero pertenezca a la empresa del usuario. |
| S5 | Actualizar o cambiar el estado de un socio no revalida que el socio sea de la empresa del usuario. |
| S6 | Gastos valida el impuesto solo por `id`, sin empresa. |
| S7 | TerceroNestJs expone mutations de escritura que no deberían existir según la arquitectura. |
| S8 | `X-User-Id` proviene de una cabecera del front, sin re-firmar en el gateway. |
| S9 | Algunos `config.py` de Python contienen una `DATABASE_URL` de respaldo con credenciales embebidas. Deberían eliminarse y rotarse las credenciales. |

### 9.3 Cumplimiento de reglas del repositorio

| # | Problema |
|---|---|
| R1 | Los tres módulos escriben con ORM, sin stored procedures (`acceso-bd-solo-sp.mdc`). Gastos usa además una función PG para numerar. |
| R2 | No hay DDL versionado de `tercero`, `socio*`, `categoria_gasto`, `gasto` ni `gasto_detalle` en `docs/sql` o migraciones. |
| R3 | Faltan scripts de menú y permisos para Socios y Gastos en `MenuNestJs/migrations/`. Los de Terceros (`menu-terceros.sql`) tienen rutas que no coinciden con `Router.tsx` (por ejemplo `/clientes_potenciales/lista`). |
| R4 | Gastos no usa los helpers estándar de multiempresa (`isScopeGlobal`, `useConfigEmpresaScope`). |

### 9.4 Calidad y mantenibilidad

| # | Problema |
|---|---|
| Q1 | El enrutamiento GraphQL del gateway se basa en buscar subcadenas en la query. |
| Q2 | La lógica de `ctxHeaders` está duplicada en `terceroPython.js`. |
| Q3 | `POST /api/terceros` está registrado dos veces (en `routes/tercero.js` y en `app.js`). |
| Q4 | Entidades TypeORM duplicadas en TerceroNestJs. |
| Q5 | Socios no tiene esquemas Marshmallow. |
| Q6 | Discrepancias entre entidad Nest y BD en `rol_socio` (`nombre` 150 frente a 100; falta `descripcion`). |
| Q7 | Gastos no tiene flujo de estados (`PENDIENTE`/`APROBADO`/`ANULADO`) ni anulación; Socios no expone eliminación. |
| Q8 | El `README.md` de GastoPython dice que Nest, Gateway y Front "aún no están implementados", lo cual ya no es cierto. |
| Q9 | Proveedores y Clientes potenciales filtran en el navegador en lugar de tener una query dedicada. |

---

## 10. Recomendaciones priorizadas

**Prioridad alta (bugs y seguridad, cambios acotados):**

1. Pasar la empresa en `listarImpuestos(idEmpresa)` de `GastoForm.tsx` y filtrar los proveedores por `proveedor === true`.
2. Validar `id_empresa` en las lecturas por ID (`tercero`, `contacto`, `socio`) y en las escrituras de contactos y socios.
3. Validar el impuesto por empresa en GastoPython.
4. Dejar de publicar 3004 y 3006 al host (igual que Gastos) y eliminar las mutations de TerceroNestJs.
5. Quitar las credenciales embebidas de los `config.py` y rotarlas.

**Prioridad media (consistencia):**

6. Unificar las rutas REST de Terceros en singular (o añadir alias en el gateway) y eliminar las funciones muertas del front.
7. Migrar Gastos a `useConfigEmpresaScope` + `ConfigEmpresaBar`.
8. Crear scripts de menú y permisos para Socios y Gastos, y corregir las rutas de `menu-terceros.sql`.
9. Hacer que `terceroPython.js` reutilice `requestContext.ctxHeaders`.

**Prioridad estructural (alineación con las reglas del monorepo):**

10. Migrar las escrituras Python a stored procedures (`sp_tercero_*`, `sp_contacto_*`, `sp_socio_*`, `sp_gasto_*`, `sp_categoria_gasto_*`) en `docs/sql/sp/`, empezando por Gastos, que ya tiene la lógica más aislada.
11. Versionar el DDL de las tablas de los tres módulos.
12. Sustituir el enrutamiento GraphQL por subcadenas por uno basado en el nombre del campo raíz (parseando la query) o por federación.
13. Añadir validación JWT en el gateway o guards en los servicios.

---

## 11. Anexo: mapa rápido de archivos

| Capa | Terceros | Socios | Gastos |
|---|---|---|---|
| Vistas | `frontReact/src/views/terceros/` | `frontReact/src/views/socios/` | `frontReact/src/views/gastos/` |
| API REST front | `_apis_/tercero.js`, `_apis_/contacto.js` | `_apis_/socio.js` | `_apis_/gasto.js`, `_apis_/gateway.js` (impuestos) |
| Queries GraphQL | Inline en cada vista | Inline en `Socios.tsx` / `SocioForm.tsx` | `views/gastos/gastosQueries.ts` |
| Rutas gateway | `routes/tercero.js`, `routes/contacto.js` | `routes/socio.js` | `routes/gasto.js` |
| Clientes gateway | `services/terceroNestJs.js`, `services/terceroPython.js` | `services/socioNestJs.js`, `services/terceroPython.js` | `services/gastoNestJs.js`, `services/gastoPython.js` |
| Proxy GraphQL | `routes/graphql.js` (`getTargetService`) | ídem | ídem + `assertGastoEmpresaAlignment` |
| Lectura | `TerceroNestJs/src/modules/tercero/` | `TerceroNestJs/src/modules/socio/` | `GastoNestJs/src/modules/` |
| Escritura | `TerceroPython/{api,services,repositories,schemas,models}/` | `TerceroPython/*/socio*` | `GastoPython/{api,services,repositories,schemas,models}/` |
| BD | `tercero`, `contacto_direccion`, catálogos | `socio`, `socio_tercero`, `rol_socio` | `categoria_gasto`, `gasto`, `gasto_detalle`, `gasto_secuencia` |
| Contexto multiempresa | `gateway-api/src/utils/requestContext.js`, `frontReact/src/utils/scopeAcceso.ts`, `hooks/useConfigEmpresaScope.ts` | | |

Documentos relacionados (pueden estar parcialmente desactualizados respecto a este informe):

- `docs/arquitectura/MODULO_TERCEROS_PLANTILLA.md`
- `docs/MODULO_TERCEROS_TECNICO.md`
- `docs/auditoria/AUDITORIA_MODULO_TERCEROS_PARA_GASTOS.md`
- `docs/arquitectura/AUDITORIA_SOCIOS_VS_TERCEROS_PARA_GASTOS.md`
- `docs/arquitectura/PLAN_IMPLEMENTACION_MODULO_GASTOS.md`
- `AUDITORIA_Y_CONEXION_ITEM.md` (patrón canónico del monorepo)
