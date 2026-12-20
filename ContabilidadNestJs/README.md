# ContabilidadNestJs — consultas contables

API GraphQL de lectura del módulo contable. El motor de escrituras reside en PostgreSQL y ContabilidadPython.

## Arquitectura y responsabilidad

- NestJS / TypeScript, GraphQL (Apollo) y TypeORM sobre PostgreSQL.
- Puerto en Compose: **3005**; perfil: **Dev + Prod**. El fallback de main.ts sin PORT es 3004; los Dockerfile de este servicio fijan 3005.
- El navegador usa `gateway-api:3002` (`/graphql` o GET REST que consulta el servicio). No llama al contenedor directamente.
- Escritura habitual: [ContabilidadPython](../ContabilidadPython/README.md). Respetar empresa efectiva (JWT/contexto); las consultas complejas pueden invocar funciones SQL.

## Organización

- `src/resolvers/`: diarios, plan, cuentas, período, asientos, transferencia y operativa.
- `src/services/operativa-contable.service.ts`, `reporte-contable.service.ts`: libro mayor, balance de comprobación, estado de resultados y balance general.
- `src/security/empresa.guard.ts`: validación del alcance.
- `src/dto/` y `src/entities/`: contratos y entidades.
- `migrations/`: fuente versionada de funciones y esquema contable.

## Migraciones, reglas e informes

- 14–15: integridad y reportes/facturas.
- 16–17: motor de contabilización transaccional y adaptadores.
- 18: Outbox/Inbox.
- 19: saldos inicial/final, estado de resultados con costos, balance y cierre seguro.

Las consultas contables incluyen asientos aprobados y reversos según las funciones SQL;
el saldo inicial del libro mayor corresponde al período anterior al rango. El cierre
mensual se escribe desde ContabilidadPython; el anual es una operación SQL administrativa.
No aplicar migraciones automáticamente ni volver a aplicar 14–17 después de 19.

## Validación

`tests/integridad-contable.mjs` y `tests/motor-contable.mjs` contienen regresiones SQL PGlite.
`tests/integracion_fases345.py` exige PostgreSQL local, base **vacía** de pruebas
`korvena_contab_test` y `KORVENA_TEST_DSN` explícito. No usa la base del ERP.
Ver [fase 1](../docs/auditoria/FASE_1_INTEGRIDAD_CONTABLE_SEGURIDAD.md),
[fase 2](../docs/auditoria/FASE_2_MOTOR_CONTABILIZACION.md) y
[fases 3–5](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).

## Desarrollo

Desde esta carpeta, con PostgreSQL de **desarrollo** y variables apropiadas:

```bash
npm install --legacy-peer-deps
npm run start:dev
npm run build
npm test
```

Configurar `DATABASE_URL`, `PORT`, CORS y las variables de autenticación requeridas por el servicio (ver Docker y configuración). No reutilizar secretos productivos; el esquema se prepara mediante scripts/migraciones, no automáticamente mediante estas órdenes.

[Arquitectura general y mapa de servicios](../README.md) · [Índice técnico](../docs/README.md).
