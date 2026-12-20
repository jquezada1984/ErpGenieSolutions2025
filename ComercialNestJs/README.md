# ComercialNestJs — compras y recepciones

Lecturas GraphQL de pedidos a proveedores y recepciones.

## Arquitectura y responsabilidad

- NestJS / TypeScript, GraphQL (Apollo) y TypeORM sobre PostgreSQL.
- Puerto en Compose: **3019**; perfil: **Dev + Prod**.
- El navegador usa `gateway-api:3002` (`/graphql` o GET REST que consulta el servicio). No llama al contenedor directamente.
- Escritura habitual: [ComercialPython](../ComercialPython/README.md). Respetar empresa efectiva (JWT/contexto); las consultas complejas pueden invocar funciones SQL.

## Organización

- `src/modules/pedido-proveedor/`: consultas de pedidos.
- `src/modules/recepcion/`: consultas de recepciones.
- `src/schema.gql`: contrato.

## Integraciones

Comercial referencia terceros e ítems; Inventario/Financiero representan otros dominios. No confundir el pedido con factura contabilizada. No se documenta un flujo RabbitMQ del pedido que no esté implementado.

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
