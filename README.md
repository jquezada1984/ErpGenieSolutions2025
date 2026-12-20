# KORVENA — ERP GenieSolutions

Monorepo `ErpGenieSolutions2025`: ERP multiempresa, con frontend React, API Gateway Fastify y servicios de dominio NestJS/Python sobre PostgreSQL.

**Referencia de arquitectura:** rama `Contabilidad_john`, posterior a las fases 1–5 (commit base `1b8506e`). La documentación describe el código y la configuración del repositorio, no un entorno productivo ya desplegado.

## 1. Arquitectura actual

```mermaid
flowchart LR
    U[Usuario] --> UI["frontReact / React + Vite"]
    UI --> GW["gateway-api / Fastify :3002"]
    GW -->|GraphQL, consultas| N["NestJS por dominio"]
    GW -->|REST, comandos| P["Python Flask por dominio"]
    GW -->|REST| M["MediaServiceNestJs"]
    GW -->|REST| D["DocumentApi / FastAPI"]
    N --> DB[("PostgreSQL compartido")]
    P --> DB
    M --> DB
    M --> FS[("Archivos / volumen")]
    D --> DB
    DB -->|Outbox| R["Contabilidad Outbox Relay"]
    R -->|Publicación confirmada| MQ["RabbitMQ / erp.events"]
    MQ -->|erp.accounting| W["ContabilidadWorker"]
    W -->|HTTP interno| CP["ContabilidadPython"]
    CP -->|Motor SQL + Inbox| DB
    P -->|mail.send| MQ
    MQ -->|erp.mail| MAIL["MailWorker"]
    MAIL --> D
    MAIL --> SMTP["SMTP"]
```

La separación lectura/escritura es una **convención por dominio** (parecida a CQRS), no una separación de bases de datos ni event sourcing. NestJS usa GraphQL/Apollo y TypeORM para las consultas; también existen excepciones como autenticación y contacto. Python Flask gestiona comandos y reglas de negocio. El gateway centraliza el enrutamiento REST y GraphQL; no es una federación GraphQL con composición de esquemas. La aplicación de negocio no debe conectarse directamente a los servicios internos o PostgreSQL desde el navegador.

PostgreSQL es la fuente de verdad: los servicios comparten datos relacionales, funciones y transacciones. El Outbox depende de esa misma base, no de una base separada. MongoDB no está en los Compose y no interviene en la contabilidad; podría evaluarse en el futuro para información documental de esquema flexible, con retención y acceso propios.

## 2. Inventario de servicios

Los puertos son los configurados por Compose (host → contenedor, si difieren). **Dev** = `docker-compose.dev.yml`; **Prod** = `docker-compose.yml`. La presencia en un archivo no acredita que esté funcionando en producción.

| Servicio / documentación | Función | Puerto | Compose |
|---|---|---|---|
| [frontReact](frontReact/README.md) | UI React, Apollo, REST | 3000 → 3000 dev / 80 prod | Dev + Prod |
| [gateway-api](gateway-api/README.md) | API Gateway Fastify | 3002 | Dev + Prod |
| [InicioNestJs](InicioNestJs/README.md) | Login, JWT, lectura de empresas, usuarios, catálogos | 3001 | Dev + Prod |
| [InicioPython](InicioPython/README.md) | Escritura de configuración, empresas, sucursales y usuarios | 5003 → 5000 dev / 5000 prod | Dev + Prod |
| [MenuNestJs](MenuNestJs/README.md) | Menú y permisos por perfil | 3003 | Dev + Prod |
| [TerceroNestJs](TerceroNestJs/README.md) | Consulta terceros, socios y contactos | 3006 → 3001 | Dev + Prod |
| [TerceroPython](TerceroPython/README.md) | Gestión de terceros, socios y contactos | 3004 | Dev + Prod |
| [ContabilidadNestJs](ContabilidadNestJs/README.md) | Consultas contables, reportes, libro mayor | 3005 | Dev + Prod |
| [ContabilidadPython](ContabilidadPython/README.md) | Motor, configuración, asientos, cierre, Inbox | 5002 | Dev + Prod |
| [FinancieroNestJs](FinancieroNestJs/README.md) | Lectura de facturas, pagos y documentos financieros | 3007 | Dev + Prod |
| [FinancieroPython](FinancieroPython/README.md) | Facturas, pagos, documentos y eventos Outbox | 5001 | Dev + Prod |
| [MediaServiceNestJs](MediaServiceNestJs/README.md) | Archivos, directorios, metadatos | 3010 | Solo Prod |
| [ItemNestJs](ItemNestJs/README.md) | Consultas de productos, servicios y catálogos | 3011 | Dev + Prod |
| [ItemPython](ItemPython/README.md) | Escritura de ítems y clasificaciones | 3012 | Dev + Prod |
| [InventarioNestJs](InventarioNestJs/README.md) | Almacenes, stock, kardex, lecturas inventario | 3013 | Dev + Prod |
| [InventarioPython](InventarioPython/README.md) | Stock, inventarios físicos, movimientos y ajustes Outbox | 3014 | Dev + Prod |
| [BancoCajaPython](BancoCajaPython/README.md) | Operaciones bancarias y caja | 3015 | Solo Prod |
| [BancoCajaNestJs](BancoCajaNestJs/README.md) | Consulta bancos, cuentas, movimientos, conciliación | 3016 | Dev + Prod |
| [GastoNestJs](GastoNestJs/README.md) | Lectura categorías y gastos | 3017 interno | Solo Prod |
| [GastoPython](GastoPython/README.md) | Escritura gastos y detalle | 3018 interno | Solo Prod |
| [ComercialNestJs](ComercialNestJs/README.md) | Lectura pedidos a proveedores y recepciones | 3019 | Dev + Prod |
| [ComercialPython](ComercialPython/README.md) | Comandos pedidos a proveedores y recepciones | 3020 | Dev + Prod |
| [DocumentApi](DocumentApi/README.md) | PDF de documentos y reportes | 5010 | Solo Dev |
| [MailWorker](MailWorker/README.md) | Consumo de correo y envío SMTP | Sin HTTP | Solo Dev |
| [ContabilidadWorker](ContabilidadWorker/README.md) | Consumo de eventos de contabilización | Sin HTTP | Dev + Prod |
| [Outbox Relay](ContabilidadWorker/README.md#relay-outbox) | Publicación de eventos persistidos | Sin HTTP | Dev + Prod |
| RabbitMQ | Broker de mensajes | 5672 / 15672 dev (loopback) | Local Dev; externo en Prod |
| PostgreSQL | Base de datos externa | Según configuración | Externo |

En desarrollo no están declarados Media, BancoCajaPython ni los servicios de Gastos; algunas rutas del gateway necesitan estos destinos adicionales. En producción no están declarados DocumentApi ni MailWorker, y el broker es externo. No asumir paridad entre perfiles. Revisar `ports`, `environment`, `env_file` y destinos del gateway en los Compose antes de levantar.

El directorio `React/` contiene plantillas/recursos de referencia; la aplicación desplegable es `frontReact/`.

## 3. Flujos de negocio

### Síncrono: lectura y escritura

1. La UI llama a `/graphql` para consultar o a `/api/*` para operar, adjuntando JWT y empresa efectiva.
2. Fastify selecciona el servicio del dominio; para determinados GET actúa como fachada sobre GraphQL.
3. Nest lee PostgreSQL. Python valida el comando, opera dentro de una transacción y devuelve el resultado de la operación de origen.
4. La UI refresca los datos. Las tareas contables asíncronas pueden continuar pendientes después de la respuesta; no confundir documento validado con asiento confirmado.

### Asíncrono: contabilización automática (fases 1–5)

```mermaid
sequenceDiagram
    participant F as Financiero / Inventario Python
    participant PG as PostgreSQL
    participant R as Outbox Relay
    participant Q as RabbitMQ
    participant W as ContabilidadWorker
    participant C as ContabilidadPython
    F->>PG: Documento + fn_contab_encolar_evento (misma TX)
    PG-->>F: COMMIT
    R->>PG: Leer pendiente FOR UPDATE SKIP LOCKED
    R->>Q: Publicar evento v1 persistente
    Q-->>R: Publisher confirm
    R->>PG: Marcar publicado
    Q->>W: Entrega manual
    W->>C: procesar-evento (token interno)
    C->>PG: Validar Outbox, motor + origen + Inbox
    PG-->>C: COMMIT
    C-->>W: success / duplicado
    W->>Q: ACK
```

- Eventos: facturas cliente/proveedor, pagos, notas, donaciones, préstamo (alta/cancelación), nómina, pagos varios, impuestos y ajustes de inventario.
- Identidad: UUID de evento más clave de origen y empresa. Entrega al menos una vez, no entrega exactamente una vez; la aplicación evita efectos duplicados.
- Relay: confirmación y publicación obligatoriamente enrutable; si no hay confirmación queda pendiente. Worker: reintentos 10/60/300 s, después DLQ; ACK tras commit de Inbox o reenvío confirmado.
- Mensajes antiguos sin versión: identificador determinista. No se realiza backfill automático de documentos históricos.
- Control de período, partida doble, numeración, origen, reversos y auditoría están en PostgreSQL. Cierre mensual bloquea el período; cierre anual administrativo SQL liquida cuentas nominales con cuenta patrimonial y diario explícitos.
- Correo conserva su flujo independiente `mail.send`; no comparte Inbox contable y no tiene la misma garantía de recuperación.

[Detalle de fases 3–5, migraciones, reintentos y runbook](docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).

## 4. Seguridad y decisiones de diseño

- JWT y `scope_acceso` EMPRESA/GLOBAL. Los servicios deben verificar empresa/usuario efectivos; no basta esconder controles del frontend. Ver [regla de empresa](.cursor/rules/multiempresa-scope.mdc).
- Contabilidad verifica JWT en la API/guard y usa `X-Accounting-Worker-Token` exclusivo para rutas internas del worker; dichas rutas no son API pública del gateway.
- Por convención, nuevos accesos a PostgreSQL desde Python/C# deben usar SP/funciones nombradas; el código existente contiene ORM y SQL parametrizado, incluidos relay/Inbox. Es una desviación documentada que requiere refactorización explícita, no se oculta como cumplimiento completo. NestJS usa TypeORM y funciones SQL para consultas complejas.
- Mantener roles de aplicación/migración separados, red interna, secretos por entorno y permisos mínimos. No publicar puertos internos abiertamente en producción sin controles de red. Rotar credenciales previamente expuestas; no copiarlas en documentación.
- Los catálogos de IVA, cuentas y diarios se configuran por reglas del dominio; no inferir tasas ni cumplimiento contable/fiscal automáticamente.

## 5. Desarrollo y despliegue

Requisitos: Docker + Compose v2, Git, PostgreSQL externo y configuración del broker. Para ejecución local por servicio, revisar su Dockerfile/requirements (por ejemplo, Node.js 20 en gateway y frontend, Python 3.12 en ContabilidadPython).

```bash
git clone https://github.com/jquezada1984/ErpGenieSolutions2025.git
cd ErpGenieSolutions2025
git switch Contabilidad_john
cp env.example .env
# Completar .env y env_file de cada servicio con valores de desarrollo autorizados.
# Revisar configuración antes de iniciar:
docker compose -f docker-compose.dev.yml config --services
docker compose -f docker-compose.dev.yml up -d --build
docker compose -f docker-compose.dev.yml ps
# Consultar salud del gateway (los servicios no incluidos pueden aparecer no disponibles).
curl http://localhost:3002/api/health
docker compose -f docker-compose.dev.yml logs -f contabilidad-worker contabilidad-outbox
docker compose -f docker-compose.dev.yml down
```

Variables críticas: `DATABASE_URL`, `ACCOUNTING_OUTBOX_DATABASE_URL` (misma base PostgreSQL), `JWT_SECRET_KEY`, `CONTABILIDAD_WORKER_TOKEN`, `RABBITMQ_URL`, credenciales RabbitMQ dev y `VITE_GATEWAY_URL` accesible desde el navegador. El Compose dev usa un volumen persistente para RabbitMQ y exige configuración explícita; no usar `down -v` si deben preservarse mensajes/datos. Windows: `docker-dev-up.bat`, `docker-dev-down.bat`, `docker-dev-restart.bat`.

Si hay problemas de puertos, comprobar `docker compose ... ps` y qué proceso ocupa el puerto; ante fallos de dependencia, revisar logs y reconstruir solo el servicio afectado. El profile dev usa montajes de código y comandos de hot reload. Más comandos en [Docker Development](docs/DOCKER_DEVELOPMENT.md), teniendo en cuenta las diferencias de perfiles descritas arriba.

**Producción:** NO ejecutar una actualización del stack solamente porque exista código nuevo. Antes de migrar, seguir [el procedimiento controlado](docs/auditoria/FASES_3_4_5_CONTABILIDAD.md) y asegurar backups, credenciales, homologación y autorización. Aplicar migraciones faltantes según el esquema y en orden (14–19 de Contabilidad después de sus dependencias); no reaplicar 14–17 encima de 19. PostgreSQL y RabbitMQ son servicios externos del perfil de producción.

## 6. Pruebas y estado

- Fases 1–2: regresión de integridad y motor (SQL).
- Fases 3–4: implementadas; pruebas PostgreSQL sintéticas verificaron rollback, idempotencia concurrente, saldos y cierre.
- Fase 5: unitarias, builds React/NestJS, integración PostgreSQL y workflow `.github/workflows/contabilidad-fases345.yml`; RabbitMQ real, homologación del esquema completo, permisos, navegación y carga siguen pendientes de confirmación. No se afirma que CI esté verde sin consultar una ejecución.
- No hubo despliegue ni migración productiva al publicar las fases. La actualización de estos README es únicamente documental.

## 7. Documentación

- [Índice técnico y funcional](docs/README.md).
- [Mapa de dominios y README por servicio](arquitectura/README.md).
- [Arquitectura general anterior](docs/ARQUITECTURA_ERP_GENIE_SOLUTIONS_2025.md) (consultar este README para el estado posterior a fases 1–5).
- [Fase 1: integridad](docs/auditoria/FASE_1_INTEGRIDAD_CONTABLE_SEGURIDAD.md), [Fase 2: motor](docs/auditoria/FASE_2_MOTOR_CONTABILIZACION.md), [Fases 3–5](docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).
- [Pruebas del ERP](docs/TESTING.md), [reglas del proyecto](.cursor/rules/erp-arquitectura-modulos.mdc) y [contrato SP](docs/ACCESO_BD_SOLO_SP.md).

Referencias funcionales (no implementaciones equivalentes ni certificaciones): [Dolibarr, partida doble](https://wiki.dolibarr.org/index.php/Module_Accounting_Advanced), [Odoo, cierre](https://www.odoo.com/documentation/17.0/es/applications/finance/accounting/reporting/year_end.html) y [Contífico, cierre de período](https://contifico.portaldeclientes.siigo.ec/basedeconocimiento/cerrar-periodo-contable/). Referencias técnicas: [React](https://react.dev/), [Python JSON](https://docs.python.org/3/library/json.html), [PostgreSQL](https://www.postgresql.org/docs/current/), [RabbitMQ confirmations](https://www.rabbitmq.com/docs/confirms), [MongoDB data modeling](https://www.mongodb.com/docs/manual/data-modeling/).

## 8. Soporte y mantenimiento

Registrar problemas en [GitHub Issues](https://github.com/jquezada1984/ErpGenieSolutions2025/issues), especificando rama/commit, servicio, perfil Compose, pasos de reproducción y logs **sin secretos ni datos personales**. Ante cambios de contrato, actualizar el README del servicio, el mapa del ERP y las pruebas relacionadas.
