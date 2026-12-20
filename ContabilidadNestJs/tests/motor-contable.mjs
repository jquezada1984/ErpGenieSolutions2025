// Prueba autónoma con PostgreSQL embebido (PGlite); no usa DATABASE_URL ni datos reales.
// Instalar @electric-sql/pglite en un entorno de pruebas y ejecutar node este archivo.
import { PGlite } from '@electric-sql/pglite';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const root = new URL('../../', import.meta.url);
const read = p => readFileSync(new URL(p, root), 'utf8');
const pg = new PGlite();
const dump = read('docs/BaseDatos.sql');
for (const table of ['plan_contable','cuenta_contable','asiento_contable','movimiento_contable','factura','factura_linea','cuenta_contable_defecto','cuenta_iva','diario_contable','periodo_contable','tercero','movimiento_bancario','cuenta_bancaria','pago','nota_credito','movimiento_inventario','configuracion_contabilidad']) {
  const ddl = dump.match(new RegExp('CREATE TABLE public\\.' + table + ' \\(\\n[\\s\\S]*?\\n\\);'))?.[0];
  assert.ok(ddl, table);
  await pg.exec(ddl);
}
// Only columns added by migrations needed for these fixtures.
await pg.exec(`ALTER TABLE factura_linea ADD COLUMN tasa_iva numeric(5,2) DEFAULT 0,
  ADD COLUMN id_cuenta_sugerida uuid, ADD COLUMN vinculado boolean DEFAULT false,
  ADD COLUMN transferido boolean DEFAULT false, ADD COLUMN id_asiento_contable uuid;
  ALTER TABLE movimiento_contable ADD COLUMN fecha_exportacion timestamp;
  ALTER TABLE asiento_contable ADD COLUMN fecha_exportacion timestamp;
  ALTER TABLE asiento_contable ADD UNIQUE(id_empresa, numero_asiento);`);
await pg.exec(read('ContabilidadNestJs/migrations/14_integridad_contable_reportes.sql'));
await pg.exec(read('ContabilidadNestJs/migrations/15_integridad_contable_facturas.sql'));
const fin = read('docs/sql/2026-10-19_financiero_modulos_pendientes.sql');
for (const table of ['donacion','prestamo','nomina_salario','pago_vario','impuesto_especial']) {
  const ddl=fin.match(new RegExp('CREATE TABLE IF NOT EXISTS public\\.' + table + ' \\(\\n[\\s\\S]*?\\n\\);'))?.[0];
  assert.ok(ddl, table); await pg.exec(ddl);
}
await pg.exec(read('ContabilidadNestJs/migrations/16_motor_contabilizacion.sql'));
await pg.exec(read('ContabilidadNestJs/migrations/17_adaptadores_motor_contable.sql'));
console.log('OK: motor y adaptadores instalados en PostgreSQL embebido');
const id = n => '00000000-0000-4000-8000-' + String(n).padStart(12,'0');
const [A,B,PA,PB,AR,REV,VAT,FOREIGN,DA,DB,TA,TB,AP,EXP,VATBUY,DAC] = Array.from({length:16},(_,i)=>id(i+1));
const q = (sql, params=[]) => pg.query(sql,params);
await q('INSERT INTO plan_contable(id_plan_contable,id_empresa,nombre) VALUES ($1,$2,\'A\'),($3,$4,\'B\')',[PA,A,PB,B]);
await q(`INSERT INTO cuenta_contable(id_cuenta_contable,id_plan_contable,codigo,nombre,tipo_cuenta)
 VALUES ($1,$2,'1','CxC','ACTIVO'),($3,$2,'4','Ventas','INGRESO'),($4,$2,'2','IVA venta','PASIVO'),
 ($5,$6,'4','Otra empresa','INGRESO'),($7,$2,'21','CxP','PASIVO'),($8,$2,'5','Compras','GASTO'),($9,$2,'11','IVA compra','ACTIVO')`,[AR,PA,REV,VAT,FOREIGN,PB,AP,EXP,VATBUY]);
await q("INSERT INTO diario_contable(id_diario_contable,id_empresa,codigo,nombre,tipo_diario) VALUES ($1,$2,'VT','Ventas','VENTAS'),($3,$4,'VT','Ventas','VENTAS'),($5,$2,'AC','Compras','COMPRAS')",[DA,A,DB,B,DAC]);
await q("INSERT INTO tercero(id_tercero,id_empresa,cliente,proveedor,nombre) VALUES ($1,$2,true,true,'A'),($3,$4,true,false,'B')",[TA,A,TB,B]);
await q("INSERT INTO periodo_contable(id_empresa,\"año\",mes,fecha_inicio,fecha_fin,estado) VALUES ($1,2026,12,'2026-12-01','2026-12-31','ABIERTO'),($2,2026,12,'2026-12-01','2026-12-31','ABIERTO')",[A,B]);
for (const [tipo,cuenta] of [['TERCERO_CLIENTE',AR],['IVA_VENTA',VAT],['TERCERO_PROVEEDOR',AP],['IVA_COMPRA',VATBUY]]) {
  await q('INSERT INTO cuenta_contable_defecto(id_empresa,tipo_operacion,id_cuenta_contable) VALUES ($1,$2,$3)',[A,tipo,cuenta]);
}
async function factura(n,{empresa=A,tercero=TA,cuenta=REV,base=100,tasa=15,impuestos=15}={}) {
  const f=id(n),l=id(n+100);
  await q("INSERT INTO factura(id_factura,id_empresa,id_tercero,numero_factura,fecha_factura,subtotal,total_impuestos,total_factura,estado) VALUES ($1,$2,$3,$4,'2026-12-18',$5,$6,$7,'VALIDADA')",[f,empresa,tercero,'F'+n,base,impuestos,base+impuestos]);
  await q("INSERT INTO factura_linea(id_factura_linea,id_factura,descripcion,cantidad,precio_unitario,subtotal,tasa_iva,id_cuenta_contable,vinculado,orden) VALUES ($1,$2,'Producto',1,$3,$3,$4,$5,true,1)",[l,f,base,tasa,cuenta]);
  return {f,l};
}
const registrar=(f,cliente=true)=>q("SELECT sp_contab_registrar_facturas($1,$2,'2026-12-01','2026-12-31',$3,$4) AS n",[A,cliente,cliente?'VT':'AC',f]);
const venta=await factura(20);
assert.equal((await registrar(venta.f)).rows[0].n,1);
assert.equal((await registrar(venta.f)).rows[0].n,0);
let asiento=(await q("SELECT * FROM asiento_contable WHERE referencia='F20'")).rows[0];
let movimientos=(await q('SELECT id_cuenta_contable,debe,haber FROM movimiento_contable WHERE id_asiento_contable=$1 ORDER BY orden',[asiento.id_asiento_contable])).rows;
assert.deepEqual(movimientos.map(m=>[m.id_cuenta_contable,Number(m.debe),Number(m.haber)]),[[AR,115,0],[REV,0,100],[VAT,0,15]]);
console.log('OK: venta con IVA, partida doble, reintento idempotente');
const compra=await factura(21,{cuenta:EXP});
assert.equal((await registrar(compra.f,false)).rows[0].n,1);
movimientos=(await q("SELECT m.id_cuenta_contable,m.debe,m.haber FROM movimiento_contable m JOIN asiento_contable a USING(id_asiento_contable) WHERE a.referencia='F21' ORDER BY m.orden")).rows;
assert.deepEqual(movimientos.map(m=>[m.id_cuenta_contable,Number(m.debe),Number(m.haber)]),[[AP,0,115],[EXP,100,0],[VATBUY,15,0]]);
console.log('OK: compra con IVA');
const inconsistente=await factura(22,{tasa:0,impuestos:15});
await assert.rejects(registrar(inconsistente.f), /desglose de impuestos/);
assert.equal((await q("SELECT count(*)::int n FROM asiento_contable WHERE referencia='F22'")).rows[0].n,0);
const otra=await factura(23,{empresa:B,tercero:TB,cuenta:FOREIGN});
const propia=await factura(24);
await assert.rejects(q('SELECT sp_contab_vincular_lineas($1,$2::uuid[],$3)',[A,[propia.l,otra.l],REV]),/no disponibles/);
await assert.rejects(q('SELECT sp_contab_vincular_lineas($1,$2::uuid[],$3)',[A,[propia.l],FOREIGN]),/Cuenta no operativa/);
assert.equal((await registrar(otra.f)).rows[0].n,0);
const sinCuenta=await factura(25);
await q("UPDATE cuenta_contable_defecto SET estado=false WHERE id_empresa=$1 AND tipo_operacion='IVA_VENTA'",[A]);
await assert.rejects(registrar(sinCuenta.f), /Cuenta de IVA/);
assert.equal((await q("SELECT count(*)::int n FROM asiento_contable WHERE referencia='F25'")).rows[0].n,0);
await q("UPDATE cuenta_contable_defecto SET estado=true WHERE id_empresa=$1 AND tipo_operacion='IVA_VENTA'",[A]);
console.log('OK: impuestos desconocidos, falta cuenta IVA, lote multiempresa y cuenta ajena se rechazan');
const OD=id(600), BQ=id(601), INV=id(602), BANK=id(603), BANK2=id(604), PAY=id(605);
await q("INSERT INTO diario_contable(id_diario_contable,id_empresa,codigo,nombre,tipo_diario) VALUES ($1,$4,'OD','Otros','GENERAL'),($2,$4,'BQ','Bancos','BANCO'),($3,$4,'INV','Inventario','GENERAL')",[OD,BQ,INV,A]);
const lineas = JSON.stringify([{id_cuenta_contable:AR,debe:'10.00',haber:'0',concepto:'uno'},{id_cuenta_contable:REV,debe:'0',haber:'10.00',concepto:'dos'}]);
const create=(line=lineas,estado='APROBADO',origen=id(701),fecha='2026-12-18',empresa=A,diario=OD)=>q(
  "SELECT sp_contab_crear_asiento($1,$2,$3,'Manual','manual',$4,$5,NULL,'MANUAL',$6) AS id",[empresa,diario,fecha,line,estado,origen]);
await q("INSERT INTO asiento_contable(id_empresa,id_diario_contable,numero_asiento,fecha_asiento,concepto,total_debe,total_haber,estado) VALUES ($1,$2,'OD-2026-009999','2026-12-18','Legado',1,1,'APROBADO')",[A,OD]);
// Initialize from legacy maximum in a separate year.
await q("INSERT INTO periodo_contable(id_empresa,\"año\",mes,fecha_inicio,fecha_fin,estado) VALUES ($1,2027,1,'2027-01-01','2027-01-31','ABIERTO')",[A]);
await q("INSERT INTO asiento_contable(id_empresa,id_diario_contable,numero_asiento,fecha_asiento,concepto,total_debe,total_haber,estado) VALUES ($1,$2,'OD-2027-009999','2027-01-18','Legado',1,1,'APROBADO')",[A,OD]);
const high=(await create(lineas,'APROBADO',id(700),'2027-01-18')).rows[0].id;
assert.equal((await q("SELECT numero_asiento FROM asiento_contable WHERE id_asiento_contable=$1",[high])).rows[0].numero_asiento,'OD-2027-010000');
const manual=(await create()).rows[0].id;
assert.equal((await create()).rows[0].id,manual);
await assert.rejects(create(lineas.replace('uno','cambio')),/datos diferentes/);
const seq=()=>q("SELECT ultimo FROM contab_motor_secuencia WHERE id_empresa=$1 AND anio=2026",[A]).then(r=>r.rows[0].ultimo);
const antes=await seq();
await assert.rejects(create(lineas.replace('10.00','10.001'),'APROBADO',id(702)),/Movimiento inválido/);
await assert.rejects(create(lineas.replace('10.00','11.00'),'APROBADO',id(702)),/descuadrado/);
await assert.rejects(create(lineas.replace(REV,FOREIGN),'APROBADO',id(702)),/Cuenta no operativa/);
await assert.rejects(create(lineas.replace(REV,AR),'APROBADO',id(702)),/contrapartida distinta/);
await assert.rejects(create(lineas,'APROBADO',id(702),'2026-11-01'),/periodo contable abierto/);
assert.equal(await seq(),antes);
await pg.exec('BEGIN');
await create(lineas,'APROBADO',id(703));
await pg.exec('ROLLBACK');
assert.equal(await seq(),antes);
assert.equal((await q('SELECT count(*)::int n FROM contab_motor_origen WHERE id_origen=$1',[id(703)])).rows[0].n,0);
const draft=(await create(lineas,'BORRADOR',id(704))).rows[0].id;
const periodo=(await q("SELECT id_periodo_contable FROM periodo_contable WHERE id_empresa=$1 AND \"año\"=2026",[A])).rows[0].id_periodo_contable;
await assert.rejects(q("SELECT sp_contab_cerrar_periodo($1,$2,NULL)",[A,periodo]),/BORRADOR/);
await q("SELECT sp_contab_aprobar_asiento($1,$2,NULL)",[A,draft]);
await q("UPDATE cuenta_contable SET estado=false WHERE id_cuenta_contable=$1",[REV]);
const reverse=(await q("SELECT sp_contab_reversar_asiento($1,$2,NULL) id",[A,manual])).rows[0].id;
assert.equal((await q("SELECT sp_contab_reversar_asiento($1,$2,NULL) id",[A,manual])).rows[0].id,reverse);
assert.equal((await q("SELECT estado FROM asiento_contable WHERE id_asiento_contable=$1",[manual])).rows[0].estado,'REVERSED');
assert.deepEqual((await q("SELECT debe,haber FROM movimiento_contable WHERE id_asiento_contable=$1 ORDER BY orden",[reverse])).rows.map(r=>[Number(r.debe),Number(r.haber)]),[[0,10],[10,0]]);
await assert.rejects(q("SELECT sp_contab_reversar_asiento($1,$2,NULL)",[B,manual]),/no encontrado/);
await q("UPDATE cuenta_contable SET estado=true WHERE id_cuenta_contable=$1",[REV]);
console.log('OK: secuencial histórico, idempotencia, conflicto, rollback, alcance, aprobación y reverso exacto');

for (const [tipo,cuenta] of [['TRANSITORIA_BANCARIA',AP],['PRODUCTO_INVENTARIO',AR],['PRODUCTO_AJUSTE_MERMA',EXP],['PRODUCTO_AJUSTE_SOBRANTE',REV],['PRODUCTO_VENTA_NACIONAL',REV],['PRODUCTO_COMPRA_NACIONAL',EXP],['PRESTAMO_CAPITAL',AR],['DONACION',REV],['NOMINA_GASTO',EXP],['TERCERO_USUARIO',AP],['FONDOS_SIN_ASIGNAR',REV],['IMPUESTO_ESPECIAL',EXP],['IVA_PAGO',VAT]]) {
  await q('INSERT INTO cuenta_contable_defecto(id_empresa,tipo_operacion,id_cuenta_contable) VALUES ($1,$2,$3)',[A,tipo,cuenta]);
}
await q("INSERT INTO cuenta_bancaria(id_cuenta_bancaria,id_empresa,id_banco,numero_cuenta,tipo_cuenta,id_moneda,id_cuenta_contable) VALUES ($1,$3,$4,'123','AHORROS',$4,$5),($2,$3,$4,'456','AHORROS',$4,$6)",[BANK,BANK2,A,id(999),AR,REV]);
const bankMovement=(n,bank,doc,origin=null)=>q("INSERT INTO movimiento_bancario(id_movimiento_bancario,id_empresa,id_cuenta_bancaria,fecha_movimiento,numero_documento,concepto,tipo_movimiento,monto,saldo_anterior,saldo_nuevo,id_pago_origen) VALUES ($1,$2,$3,'2026-12-18',$4,'Banco','INGRESO',20,0,20,$5)",[id(n),A,bank,doc,origin]);
await bankMovement(610,BANK,'mismo'); await bankMovement(611,BANK2,'mismo');
const bankPost=(p=null)=>q("SELECT sp_contab_registrar_banco($1,'2026-12-18','2026-12-18',$2) r",[A,p]);
assert.equal((await bankPost()).rows[0].r.asientos_creados,2);
assert.equal((await q("SELECT count(DISTINCT id_asiento_contable)::int n FROM movimiento_bancario WHERE numero_documento='mismo'")).rows[0].n,2);
await q("INSERT INTO pago(id_pago,id_empresa,numero_pago,tipo_pago,id_tercero,id_cuenta_bancaria,fecha_pago,monto,id_moneda,estado) VALUES ($1,$2,'COB-X','COBRO',$3,$4,'2026-12-18',20,$5,'VALIDADA')",[PAY,A,TA,BANK,id(999)]);
await bankMovement(612,BANK,'COB-X',PAY); await bankMovement(613,BANK2,'COB-X');
assert.equal((await bankPost(PAY)).rows[0].r.asientos_creados,1);
assert.equal((await bankPost(PAY)).rows[0].r.asientos_creados,0);
assert.equal((await q("SELECT count(*)::int n FROM pago p JOIN movimiento_bancario m ON m.id_pago_origen=p.id_pago AND m.id_asiento_contable=p.id_asiento_contable WHERE p.id_pago=$1",[PAY])).rows[0].n,1);
assert.equal((await q("SELECT id_asiento_contable FROM movimiento_bancario WHERE id_movimiento_bancario=$1",[id(613)])).rows[0].id_asiento_contable,null);
await q("INSERT INTO movimiento_bancario(id_movimiento_bancario,id_empresa,id_cuenta_bancaria,fecha_movimiento,numero_documento,concepto,tipo_movimiento,monto,saldo_anterior,saldo_nuevo) VALUES ($1,$2,$3,'2026-12-18','EGRESO','Gasto','egreso',-5,20,15)",[id(614),A,BANK]);
assert.equal((await bankPost()).rows[0].r.asientos_creados,2);
await assert.rejects(q("UPDATE movimiento_bancario SET concepto='mutación' WHERE id_movimiento_bancario=$1",[id(614)]),/requiere reverso/);
await assert.rejects(q("INSERT INTO movimiento_bancario(id_empresa,id_cuenta_bancaria,fecha_movimiento,concepto,tipo_movimiento,monto,saldo_anterior,saldo_nuevo,id_movimiento_reversado) VALUES ($1,$2,'2026-12-18','Reversa','reversa',5,15,20,$3)",[A,BANK,id(614)]),/Reverse primero/);
console.log('OK: banco usa UUID exacto, no agrupa referencias repetidas y vincula el pago atómicamente');

const doc=(tipo,idoc)=>q('SELECT sp_contab_asiento_documento($1,$2,$3) r',[A,tipo,idoc]);
const nota=id(620);
await q("UPDATE factura SET numero_factura='FC-2026-020' WHERE id_factura=$1",[venta.f]);
await q("INSERT INTO nota_credito(id_nota_credito,id_empresa,numero_nota,tipo_nota,id_tercero,id_factura,fecha_nota,motivo,subtotal,total_impuestos,total_nota,estado) VALUES ($1,$2,'NC-1','CREDITO',$3,$4,'2026-12-18','Nota',20,3,23,'VALIDADA')",[nota,A,TA,venta.f]);
const noteId=(await doc('NOTA',nota)).rows[0].r.id_asiento_contable;
assert.deepEqual((await q("SELECT id_cuenta_contable,debe,haber FROM movimiento_contable WHERE id_asiento_contable=$1 ORDER BY orden",[noteId])).rows.map(r=>[r.id_cuenta_contable,Number(r.debe),Number(r.haber)]),[[AR,0,23],[REV,20,0],[VAT,3,0]]);
assert.equal((await doc('NOTA',nota)).rows[0].r.omitido,true);
const loan=id(621);
await q("INSERT INTO prestamo(id_prestamo,id_empresa,numero,tipo,id_tercero,capital,plazo_meses,cuota_mensual,saldo,fecha_inicio) VALUES ($1,$2,'PRE-1','OTORGADO',$3,20,2,10,20,'2026-12-18')",[loan,A,TA]);
const loanID=(await doc('PRESTAMO',loan)).rows[0].r.id_asiento_contable;
await q("UPDATE prestamo SET estado='CANCELADO',saldo=0,updated_at='2026-12-19' WHERE id_prestamo=$1",[loan]);
const loanReverse=(await doc('PRESTAMO_CANCELAR',loan)).rows[0].r.id_asiento_contable;
assert.equal((await doc('PRESTAMO_CANCELAR',loan)).rows[0].r.id_asiento_contable,loanReverse);
assert.equal((await q("SELECT id_asiento_contable FROM prestamo WHERE id_prestamo=$1",[loan])).rows[0].id_asiento_contable,loanID);
const don=id(622),nom=id(623),vario=id(624),imp=id(625);
await q("INSERT INTO donacion(id_donacion,id_empresa,id_tercero,fecha,monto,estado) VALUES ($1,$2,$3,'2026-12-18',5,'VALIDADA')",[don,A,TA]);
await q("INSERT INTO nomina_salario(id_nomina,id_empresa,id_usuario,periodo,monto_bruto,monto_neto,fecha_pago,estado) VALUES ($1,$2,$3,'2026-12',10,9,'2026-12-18','VALIDADA')",[nom,A,TA]);
await q("INSERT INTO pago_vario(id_pago_vario,id_empresa,numero,tipo,fecha,monto,estado) VALUES ($1,$2,'PV-1','EGRESO','2026-12-18',5,'VALIDADA')",[vario,A]);
await q("INSERT INTO impuesto_especial(id_impuesto_especial,id_empresa,codigo,periodo,base,tasa,monto,estado) VALUES ($1,$2,'SOCIAL','2026-12',10,10,1,'VALIDADA')",[imp,A]);
for(const [tipo,origen] of [['DONACION',don],['NOMINA',nom],['PAGO_VARIO',vario],['IMPUESTO',imp]]) {
  const d=(await doc(tipo,origen)).rows[0].r;
  assert.equal(d.omitido,false);
  assert.equal((await doc(tipo,origen)).rows[0].r.omitido,true);
  const tot=(await q("SELECT sum(debe) debe,sum(haber) haber FROM movimiento_contable WHERE id_asiento_contable=$1",[d.id_asiento_contable])).rows[0];
  assert.equal(Number(tot.debe),Number(tot.haber));
}
console.log('OK: nota separa IVA; préstamo conserva origen y cancelación no se duplica');
await q("INSERT INTO movimiento_inventario(id_movimiento_inventario,id_empresa,id_item,tipo_movimiento,cantidad,costo_unitario,costo_total,fecha_movimiento,id_origen) VALUES ($1,$2,$3,'AJUSTE_NEGATIVO',1,5,5,'2026-12-18',$4),($5,$2,$3,'AJUSTE_POSITIVO',1,0,0,'2026-12-18',$4)",[id(630),A,id(999),id(631),id(632)]);
const inv=()=>q("SELECT sp_contabilidad_procesar_ajuste_inventario($1,$2,NULL) r",[A,id(631)]);
const inventario=(await inv()).rows[0].r;
assert.equal(inventario.asientos_creados,1); assert.equal(inventario.omitidos_sin_costo,1);
assert.equal((await inv()).rows[0].r.asientos_creados,0);
await q("SELECT sp_contab_cerrar_periodo($1,$2,NULL)",[A,periodo]);
assert.equal((await create()).rows[0].id, manual);
await assert.rejects(create(lineas,'APROBADO',id(705)),/periodo contable abierto/);
assert.equal((await bankPost(PAY)).rows[0].r.asientos_creados,0);
console.log('OK: ajuste con costo, cero omitido, cierre bloquea registros nuevos y permite reintentos conocidos');
await pg.close();
