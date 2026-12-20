# Fase 2 — Motor de contabilización

Base: `Contabilidad_john`, Fase 1 (`8b6d63b8cd45bcf0f602e35f89210b43167e438c`).

## Arquitectura

```mermaid
flowchart LR
    A[React / API / worker existente] --> B[ContabilidadPython]
    B --> C[Adaptadores SQL por origen]
    C --> D[Motor PostgreSQL]
    D --> E[Diario + periodo + reglas]
    D --> F[Secuencia + origen idempotente]
    D --> G[Asiento + movimientos + vínculo al documento]
    H[ContabilidadNestJS / GraphQL] --> G
```

Un único escritor lógico de la cabecera y líneas, `sp_contab_crear_asiento`, recibe el asiento normalizado.
Los adaptadores determinan las cuentas a partir de las reglas activas y del documento real; el motor impide
mezclar empresas, registra importes NUMERIC exactos, exige partida doble positiva y contrapartida distinta,
valida exactamente un periodo abierto y un diario activo. Los movimientos, cabecera, secuencia, origen y
vínculo se confirman juntos. Un fallo revierte todo. El motor también valida nuevamente al aprobar un
borrador, revierte copiando las líneas originales al lado contrario y coordina el cierre ya existente.

- `contab_motor_secuencia`: contador por empresa y año inicializado desde el legado; mantiene el formato
  `DIARIO-AAAA-NNNNNN`. No se renombran históricos. El bloqueo transaccional por empresa serializa
  los escritores contables y las operaciones de periodo; facilita un orden común de bloqueo, a costa
  de reducir paralelismo dentro de la misma empresa. Empresas distintas pueden operar en paralelo
  salvo improbable colisión de hash. Debe medirse en PostgreSQL de homologación.
- `contab_motor_origen`: clave empresa, tipo, UUID; restricción de unicidad y FK compuesta.
  Una repetición de la solicitud ya registrada devuelve el asiento anterior incluso si el periodo se cerró;
  una misma clave con datos distintos se rechaza. No se reconstruyen automáticamente orígenes históricos.
- `sp_contab_aprobar_asiento`, `sp_contab_reversar_asiento`, `sp_contab_cerrar_periodo`: protección
  común antes de cambiar estados. Reverso conserva trazabilidad, permite cuentas históricas de la propia
  empresa e invierte exclusivamente los movimientos originales. En el API manual se mantiene la fecha
  del original; el SQL admite fecha explícita para un periodo abierto (por ejemplo cancelación de préstamo).
- REST: se mantiene el contrato de salida de asientos. Puede enviarse `id_solicitud` (UUID) en un asiento
  manual para idempotencia. Sin ese identificador no se deducen duplicados manuales. Importes de escritura
  se convierten en Decimal y se transmiten como cadenas exactas; no se redondean silenciosamente más de
  dos decimales. Los campos numéricos de salida conservan el contrato anterior.

## Adaptadores conectados

| Origen | Política |
|---|---|
| Factura cliente/proveedor | Un asiento por documento completo; cuenta de tercero, base por línea, IVA desglosado por tasa; rechaza ambigüedad de dirección en lotes y contabilización parcial. |
| Banco / cobro / pago | Un asiento por UUID del movimiento, cuenta de banco y transitoria; no agrupa por referencia. Tolera egreso con importe negativo cuando el saldo refleja el sentido correcto. Identificador estable `id_pago_origen`; el legado se relaciona solo con coincidencia inequívoca de empresa, cuenta, fecha, importe, tipo y documento. Afecta el vínculo del pago en la misma transacción. |
| Notas crédito/débito | Contrapartida de tercero, base e IVA separados según cliente/proveedor y tipo de nota; sin cuenta IVA se rechaza en vez de absorber el impuesto. |
| Donación, préstamo, nómina, pago vario e impuesto especial | Se mantienen las reglas del catálogo anterior; se valida el estado, cuenta, importe y empresa. Cancelación de préstamo nuevo invierte el asiento original y conserva su referencia. |
| Ajuste de inventario | Un asiento por movimiento de ajuste, cuenta de inventario contra merma o sobrante; no se permite usar la misma cuenta ni sustituir una regla faltante por una genérica. Los ajustes sin costo aparecen en `omitidos_sin_costo`. |

El movimiento bancario contabilizado no se elimina ni cambia sus datos contables; la anulación bancaria
requiere que su asiento haya sido reversado. Conciliación sigue disponible. Las transferencias bancarias
se registran por movimiento y usan la cuenta transitoria como puente, según la estrategia existente.
No se automatiza aquí la liquidación de esa cuenta contra CxC/CxP.

## Instalación coordinada

1. Respaldar base y validar catálogos, roles de conexión, restricciones y datos históricos en homologación.
2. Confirmar esquema de inventario/bancos/financiero (incluido `docs/sql/2026-10-19_financiero_modulos_pendientes.sql`)
   y migraciones 12 a 15 de Contabilidad. No reejecutar 15 después de 17 porque reemplaza funciones.
3. Aplicar, en orden, `ContabilidadNestJs/migrations/16_motor_contabilizacion.sql` y
   `ContabilidadNestJs/migrations/17_adaptadores_motor_contable.sql`. Ambas usan transacción propia.
4. Desplegar juntos ContabilidadPython y FinancieroPython, preservando la configuración de autenticación
   del worker de Fase 1. Los scripts SQL de reinstalación de documentos/ajustes requieren la migración 16.
5. Verificar que los usuarios de aplicación tienen los permisos mínimos requeridos; no exponer las funciones
   de escritura directamente a usuarios anónimos/REST de Supabase. No se han concedido permisos nuevos aquí.
6. Ejecutar pruebas funcionales/concurrentes y conciliación de históricos antes de promoción.

## Verificación reproducible

- NestJS: Jest 8 pruebas; compilación TypeScript sin emisión.
- ContabilidadPython: 16 pruebas (8 de autenticación y 8 del nuevo adaptador).
- FinancieroPython: 13 pruebas existentes (requiere pytest-mock).
- PostgreSQL embebido, datos exclusivamente sintéticos: ejecutar desde `ContabilidadNestJs`
  `node tests/integridad-contable.mjs` y `node tests/motor-contable.mjs` con
  `@electric-sql/pglite` instalado en un entorno local de pruebas. Se prueban compra, venta, IVA,
  empresa ajena, clave repetida/conflicto, secuencia inicial, rollback explícito, importes inválidos,
  cuenta distinta, aprobación, reverso exacto, múltiples referencias bancarias iguales, egreso con signo,
  vínculo de pago, protección de origen bancario, documentos financieros e inventario, cierre y reintento.

## Límites y decisiones pendientes

- No se aplicaron migraciones a ninguna base real; no hay certificación de concurrencia multi-sesión,
  rendimiento ni despliegue end-to-end. Los tests PGlite usan una instancia embebida y un subconjunto
  sintético del esquema, no la totalidad de restricciones, triggers o permisos de producción.
- Los datos históricos no se modifican. Préstamos históricos cancelados cuya referencia se pudo
  sobrescribir requieren conciliar el documento con su asiento original; no se generan reversos a ciegas.
- No se cubren reglas nuevas de reconocimiento de ingresos, anticipos especiales, retenciones, deducciones
  de nómina, multimoneda, impuestos especiales ecuatorianos o liquidación de cuentas transitorias.
  La nómina conserva la base neta y el préstamo la regla previa; homologar contablemente con el responsable.
- Las referencias ambiguas de facturas con terceros de doble rol y sin numeración identificable deben
  resolverse antes del lote. Eventos con dirección explícita se validan contra el número si es conocido.
  La previsualización sigue siendo aproximada y no representa todo el asiento.
- Ninguna topología RabbitMQ, ACK, reintentos, DLQ, outbox/inbox ni cambios al contrato de eventos se
  implementan en esta fase. Fase 3 cubrirá la recuperación e idempotencia de mensajería; Fase 4 informes/cierres,
  Fase 5 pruebas de integración y producción. El propio cierre se coordinó ahora para evitar carrera al registrar.
- PostgreSQL sigue siendo la fuente de autoridad contable. MongoDB, aun con soporte de transacciones,
  no aporta una ventaja que justifique duplicar el libro y sustituir sus relaciones; podría evaluarse para
  metadatos/documentos no autoritativos. React no requiere nuevas pantallas en esta fase.

## Referencias técnicas y funcionales

- [PostgreSQL: bloqueo explícito](https://www.postgresql.org/docs/16/explicit-locking.html)
- [Python: Decimal](https://docs.python.org/3/library/decimal.html)
- [React: gestión inmutable de arrays de estado](https://react.dev/learn/updating-arrays-in-state)
- [Dolibarr: contabilidad por partida doble](https://wiki.dolibarr.org/index.php/Module_Double_Entry_Accounting)
- [Odoo: contabilidad y facturación](https://www.odoo.com/documentation/18.0/applications/finance/accounting.html)
- [Contífico: asientos contables de compra y origen](https://contifico.portaldeclientes.siigo.ec/basedeconocimiento/consultar-asientos-contables-compra/)
- [RabbitMQ: confiabilidad](https://www.rabbitmq.com/docs/reliability)
- [MongoDB: transacciones](https://www.mongodb.com/docs/manual/core/transactions/)
