# KORVENA — Contabilidad: fases 3, 4 y 5

## 3. Integración asíncrona y resiliencia

**PostgreSQL → Outbox → relay RabbitMQ → worker → ContabilidadPython → motor SQL + Inbox.**

- Finanzas (factura cliente, pago, notas, donaciones, préstamos, nómina, pagos varios e impuestos) e inventario (ajustes) registran el evento junto al documento en PostgreSQL. Se conservan los contratos de la cola antigua: los mensajes anteriores sin versión usan un identificador determinista; no se reejecuta automáticamente el histórico.
- Outbox único por empresa, tipo y origen; publicación persistente con confirmación y `mandatory`. La caída entre publicación y commit podría repetir el envío, no el asiento. El Inbox y el motor comparten transacción. El bloqueo transaccional por empresa serializa Contabilización/cierre para evitar carreras; medir contención bajo carga.
- Reintentos del relay indefinidos, backoff acotado. Worker: tres reintentos (10/60/300 segundos); errores permanentes o agotamiento van a DLQ. Tanto reenvío como DLQ requieren confirmación. El relay no borra historial. El correo sigue su canal anterior.
- No se cancela un préstamo hasta contabilizar y verificar su origen con el motor. Los préstamos históricos deben conciliarse antes de cancelar. No se recrean asientos históricos.
- PostgreSQL es el registro de verdad: MongoDB no se usa para asientos, eventos o saldos porque se requiere atomicidad con el documento. Puede evaluarse separadamente para documentos no contables.

## 4. Reportes y cierre

- Balance de comprobación: saldo inicial, debe/haber del rango y saldo final; libro mayor con apertura anterior al rango y orden determinista; estado de resultados incluye costos; balance general distingue resultado no cerrado y diferencia de la ecuación contable.
- Preflight: pendientes, borradores, asientos inválidos, documentos no contabilizados (incluidos históricos), diferencia del balance y cuentas no clasificadas. Se revalida en SQL bajo bloqueo al cerrar; sin cierre si hay inconsistencias. Se registra auditoría del actor.
- Cierre mensual no liquida cuentas nominales; cierre anual SQL administrativo, año calendario, diario general y cuenta patrimonial explícitos, periodos continuos con anteriores cerrados y último abierto. Registra asiento de cierre, conserva comparabilidad del estado de resultados y bloquea reapertura implícita. No está expuesto al gateway ni al frontend; definir roles y autorización antes de hacerlo.
- El frontend presenta preflight y nuevos saldos. No se ha certificado cumplimiento fiscal SRI ni la presentación de todos los estados NIIF; se requiere revisión contable.

## 5. Pruebas

- Pruebas unitarias por servicio y regresión SQL de fases 1–2.
- `ContabilidadNestJs/tests/integracion_fases345.py`: PostgreSQL real en loopback, base VACÍA dedicada `korvena_contab_test`, esquema sintético extraído del DDL; reaplicación 18–19, rollback del documento/outbox, confirmación de relay simulada, caída entre contabilización/inbox, token, empresa, cinco consumidores concurrentes, reportes, cierre y reentrega. No usa DATABASE_URL.
- `ContabilidadWorker/tests/test_rabbit_integracion.py`: broker real aislado, vhost local `korvena_test`; comprueba TTL/reenvío, preservación de identidad y DLQ. La ejecución requiere un RabbitMQ real; workflow dedicado para integración.
- No sustituyen homologación del esquema completo, pruebas de roles de producción, navegación React/gateway, failover de clúster, volumen, restauración de respaldo, ni validación de catálogos/asientos por contador.

## Despliegue controlado (NO aplicado a producción)

1. Coordinar ventana y respaldo consistente PostgreSQL + broker. Inventariar pendientes, asientos históricos y colas. Suspender productores y consumidores; detener el relay anterior si existe. Conservar la cola principal y su tipo clásico; no borrar ni purgar.
2. Verificar migraciones previas del esquema de módulos, luego 14–17 **si aún faltan** y 18, 19 en orden con el rol de migración. No volver a aplicar 14–17 por encima de 19. Verificar objetos, PK/FK, privilegios, duplicados, estados y fuentes históricas en homologación antes de cualquier producción.
3. Configurar `DATABASE_URL` de los servicios contables/financieros/inventario y `ACCOUNTING_OUTBOX_DATABASE_URL` apuntando a la misma base PostgreSQL (usuarios diferentes por función si corresponde). No usar SQLite. Configurar URLs internas, token exclusivo para worker y credenciales RabbitMQ desde un gestor de secretos. Rotar toda credencial previamente expuesta en Git; quitar el valor vigente del archivo no elimina el historial.
4. Roles PostgreSQL: propietario de migración separado del rol de aplicación; otorgar explícitamente a productores autorizados EXECUTE de `fn_contab_encolar_evento(uuid,text,uuid,jsonb)` y acceso mínimo a sus fuentes/Outbox; relay SELECT/UPDATE de Outbox y API contable SELECT Outbox + SELECT/INSERT Inbox y funciones/vínculos del motor. Otorgar SELECT/INSERT auditoría y EXECUTE de `sp_contab_cerrar_periodo(uuid,uuid,uuid)` sólo a la cuenta de servicio autorizada, y el cierre anual sólo al rol contable administrativo. Revisar permisos heredados, RLS y claims por empresa; no crear grants a PUBLIC. Las migraciones no inventan nombres de roles operativos. Para funciones invoker también se requieren permisos sobre las tablas que consultan/modifican.
5. RabbitMQ 3.13: vhost y credenciales dedicados, TLS y permisos mínimos en producción. Configurar política para reintentos quorum y dead lettering al menos una vez (verificar feature flags requeridos y salud de las mayorías). Ejemplo para la cola predeterminada:

   ```sh
   rabbitmqctl set_policy -p <vhost> contab-retry '^erp\.accounting\.retry\.' '{"dead-letter-strategy":"at-least-once","overflow":"reject-publish"}' --apply-to quorum_queues
   ```

   El exchange, colas, política y publisher confirms deben verificarse en broker real. La alta disponibilidad de la cola principal clásica no se modifica automáticamente: migración futura con cutover específico.

6. Desplegar en conjunto APIs, gateway, frontend, worker/relay y productores; comprobar health, red, permisos y un evento sintético. Reactivar productores. Monitorizar antigüedad Outbox, Inbox pendiente, DLQ, reintentos y discrepancias. En caso de fallo, pausar productores y consumidores; preservar eventos y BD; reparar hacia delante o restaurar respaldo consistente mediante procedimiento aprobado, no eliminar asientos.
7. Consulta administrativa del pendiente: `python outbox_relay.py --estado --empresa UUID`. Tras investigar DLQ y corregir causa: `python outbox_relay.py --reintentar UUID_EVENTO --empresa UUID_EMPRESA`; sólo si no existe Inbox. No purgar DLQ ni reprocesar mensajes antiguos sin análisis del origen/empresa. El CLI administrativo requiere rol y control de acceso independiente.

## Referencias técnicas revisadas

- [PostgreSQL SELECT / SKIP LOCKED](https://www.postgresql.org/docs/current/sql-select.html)
- [RabbitMQ confirms](https://www.rabbitmq.com/docs/confirms), [quorum queues](https://www.rabbitmq.com/docs/3.13/quorum-queues)
- [Python JSON](https://docs.python.org/3/library/json.html), [React](https://react.dev/reference/react)
- [Odoo contabilidad](https://www.odoo.com/documentation/19.0/applications/finance/accounting.html), [Dolibarr contabilidad](https://wiki.dolibarr.org/index.php/Module_Accounting_Advanced), [Contífico ayuda](https://contifico.portaldeclientes.siigo.com/)
- [MongoDB transacciones](https://www.mongodb.com/docs/manual/core/transactions/)
