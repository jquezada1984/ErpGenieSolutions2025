# Fase 1 — Integridad contable y seguridad

Base revisada: rama `Contabilidad_john`, commit `5aba286010aeaaf7ab8da728d95e5bc5d0c6484a`. Correcciones candidatas para revisión antes de integrar.

## Cambios

- **Reversos:** mantener el movimiento original en reportes cuando su estado pasa a `REVERSED`; el nuevo asiento de signo inverso lo compensa. Bloqueo de fila en aprobación/reversión y filtros por empresa.
- **Saldos:** usar joins internos sobre el conjunto realmente contabilizado y filtrado; respetar fecha, diario, empresa, rango de cuentas y excluir borradores. Los movimientos se conservan aunque la cuenta posteriormente se inactive.
- **Facturas:** persistir tasa IVA por línea, incluso al recuperar el borrador desde React. Una operación contable por factura con base neta de descuentos, IVA por tasa, cuenta por cobrar/pagar por el total y referencia al asiento. Transacción única, bloqueo de factura, no contabilizar parcialmente ni volver a registrar una factura totalmente transferida. Comprobar que los subtotales, impuesto y total coincidan con el documento; no reconstruir tasas por inferencia. Usar cuenta de IVA por tipo y tasa o la cuenta de defecto correspondiente. Mantener formato de numeración existente, serializando numeración de los flujos modificados.
- **Multiempresa:** comprobar JWT firmado y contexto empresa tanto en REST como en GraphQL, restringir consultas por ID y vinculación de líneas a una cuenta y empresa válidas. Validar cuentas de configuración y planes propios al modificarlos; plantilla compartida disponible para lectura. Worker autenticado con un secreto dedicado no incluido en Git.

## Migraciones requeridas (entorno de pruebas primero)

Aplicar por orden las migraciones preexistentes 12 y 13 si faltan; luego:

1. `ContabilidadNestJs/migrations/14_integridad_contable_reportes.sql`
2. `ContabilidadNestJs/migrations/15_integridad_contable_facturas.sql`

Validar el esquema real y respaldar la base de datos primero. No se ejecutaron migraciones contra la base del ERP. Configurar la misma variable `CONTABILIDAD_WORKER_TOKEN` con un valor aleatorio independiente del JWT, tanto en ContabilidadPython como en ContabilidadWorker, antes de reiniciar ambos. No guardar el valor en Git. Desplegar coordinadamente FinancieroPython, FinancieroNestJs, React y los servicios contables.

## Pruebas

- `ContabilidadNestJs`: compilación TypeScript y Jest (8 pruebas).
- `ContabilidadPython`: `PYTHONPATH=. python -m pytest -q tests/test_empresa_auth.py` (8 pruebas).
- `FinancieroPython`: `PYTHONPATH=. python -m pytest -q tests/test_factura_calc.py` (8 pruebas).
- Prueba SQL reproducible con PostgreSQL embebido: con `@electric-sql/pglite` instalado localmente en ContabilidadNestJs, ejecutar `node tests/integridad-contable.mjs`. Crea únicamente DDL y registros sintéticos, comprueba migraciones, impuestos, asientos de compra/venta, idempotencia, rollback y alcance por empresa, balances y reversos.

## Límites y pendientes

- No se reclasifican ni ajustan automáticamente asientos históricos. Facturas con impuestos no desglosados previamente, facturas parcialmente transferidas o tipos especiales (rectificativas/abonos) requieren revisión y tratamiento específico. No se presume una tasa ni se imputan otros impuestos no identificados como IVA.
- Se requiere una prueba integral del gateway, worker, NestJS, Flask y React con PostgreSQL real de homologación, así como un análisis de datos históricos con referencias a cuentas de otra empresa. No afirmar certificación completa de seguridad ni aplicar los cambios en producción sin esa prueba.
- El formato de numeración se conserva, pero los otros flujos legacy y SP de otros dominios todavía necesitan una revisión transversal de concurrencia.
- No se cambian la topología RabbitMQ ni las políticas de ACK, reintento, DLQ y recuperación. Deben resolverse en su fase correspondiente. No publicar eventos al worker nuevo sin configurar su credencial primero.
- La previsualización de transferencia existente sigue mostrando líneas base y no un desglose completo de todos los movimientos que generará el asiento. Ampliación pendiente.
- Se conserva PostgreSQL como fuente de autoridad transaccional, sin introducir MongoDB para el libro contable.

## Referencias de diseño revisadas

- PostgreSQL: https://www.postgresql.org/docs/current/sql-select.htm
- Python Decimal: https://docs.python.org/3/library/decimal.html
- React: https://react.dev/learn/updating-arrays-in-state
- Dolibarr: https://www.dolibarr.org/presentation-double-entry-accounting.php
- Odoo: https://www.odoo.com/documentation/18.0/applications/finance/accounting/receivables/customer_invoices/credit_notes.html
- Contífico: https://contifico.portaldeclientes.siigo.ec/basedeconocimiento/consultar-asientos-contables-compra/
