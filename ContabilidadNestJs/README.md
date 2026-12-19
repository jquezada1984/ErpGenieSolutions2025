# ContabilidadNestJs

Backend de Contabilidad desarrollado con NestJS y GraphQL.

## Características

- **NestJS**: Framework de Node.js para aplicaciones escalables
- **GraphQL**: API moderna y eficiente
- **TypeORM**: ORM para TypeScript y JavaScript
- **PostgreSQL**: Base de datos relacional
- **Docker**: Contenedorización para desarrollo y producción

## Entidades Principales

- **CuentaContable**: Plan de cuentas contables
- **AsientoContable**: Asientos contables
- **MovimientoContable**: Movimientos de cada asiento
- **BalanceGeneral**: Balances generales

## Instalación

```bash
# Instalar dependencias
npm install

# Configurar variables de entorno
cp env.example .env

# Ejecutar en desarrollo
npm run start:dev
```

## Docker

```bash
# Desarrollo
docker build -f Dockerfile.dev -t contabilidad-nestjs-dev .

# Producción
docker build -f Dockerfile -t contabilidad-nestjs .
```

## Endpoints

- **GraphQL Playground**: http://localhost:3004/graphql
- **Health Check**: http://localhost:3004/health

## Puerto

El servicio se ejecuta en el puerto **3004**.

## Motor de contabilización (Fase 2)

Ver [diseño, migraciones, pruebas y límites](../docs/auditoria/FASE_2_MOTOR_CONTABILIZACION.md).
En homologación, aplicar 16 y 17 **después** de 12–15 y del esquema financiero requerido,
antes de desplegar los adaptadores Python. Las migraciones no se ejecutan automáticamente
desde NestJS. Las pruebas SQL autónomas usan PGlite y no requieren una base del ERP.

## Contabilidad: fases 3–5

Migraciones 18–19, Outbox/Inbox, reportes y cierre: [manual técnico y pruebas](../docs/auditoria/FASES_3_4_5_CONTABILIDAD.md).
