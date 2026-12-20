// Prueba autónoma con PostgreSQL embebido (PGlite); no usa DATABASE_URL ni datos reales.
// Instalar @electric-sql/pglite en un entorno de pruebas y ejecutar node este archivo.
import { PGlite } from '@electric-sql/pglite';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const root = new URL('../../', import.meta.url);
const read = p => readFileSync(new URL(p, root), 'utf8');
const pg = new PGlite();
const dump = read('docs/BaseDatos.sql');
for (const table of ['plan_contable','cuenta_contable','asiento_contable','movimiento_contable','factura','factura_linea','cuenta_contable_defecto','cuenta_iva','diario_contable','periodo_contable','tercero']) {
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
console.log('OK: ambas migraciones se crean en PostgreSQL');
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
await q("UPDATE asiento_contable SET estado='REVERSED' WHERE id_asiento_contable=$1",[asiento.id_asiento_contable]);
const rev=id(500);
await q("INSERT INTO asiento_contable(id_asiento_contable,id_empresa,id_diario_contable,numero_asiento,fecha_asiento,concepto,total_debe,total_haber,estado) VALUES ($1,$2,$3,'R','2026-12-18','REV',115,115,'APROBADO')",[rev,A,DA]);
await q("INSERT INTO movimiento_contable(id_asiento_contable,id_cuenta_contable,concepto,debe,haber,orden) SELECT $1,id_cuenta_contable,'REV',haber,debe,orden FROM movimiento_contable WHERE id_asiento_contable=$2",[rev,asiento.id_asiento_contable]);
const mayor=(await q("SELECT * FROM libro_mayor($1,$2,'2026-12-01','2026-12-31')",[A,REV])).rows;
assert.equal(mayor.length,2);assert.equal(Number(mayor.at(-1).saldo_acum),0);
let balance=(await q("SELECT * FROM balance_comprobacion($1,'2026-12-01','2026-12-31')",[A])).rows;
assert.equal(Number(balance.find(r=>r.cuenta_id===REV).saldo),0);
const resultados=(await q("SELECT * FROM estado_resultados($1::uuid,'2026-12-01','2026-12-31')",[A])).rows;
assert.equal(Number(resultados.find(r=>r.tipo_cuenta==='INGRESO').total),0);
const generales=(await q("SELECT * FROM balance_general_saldos($1,'2026-12-31')",[A])).rows;
assert.equal(Number(generales.find(r=>r.tipo_cuenta==='ACTIVO').saldo),15);
const draft=id(501);
await q("INSERT INTO asiento_contable(id_asiento_contable,id_empresa,id_diario_contable,numero_asiento,fecha_asiento,concepto,total_debe,total_haber,estado) VALUES ($1,$2,$3,'D','2026-12-18','D',999,999,'BORRADOR')",[draft,A,DA]);
await q("INSERT INTO movimiento_contable(id_asiento_contable,id_cuenta_contable,concepto,debe,haber,orden) VALUES ($1,$2,'D',999,0,1)",[draft,REV]);
const old=id(502);
await q("INSERT INTO asiento_contable(id_asiento_contable,id_empresa,id_diario_contable,numero_asiento,fecha_asiento,concepto,total_debe,total_haber,estado) VALUES ($1,$2,$3,'O','2026-11-18','O',500,500,'APROBADO')",[old,A,DA]);
await q("INSERT INTO movimiento_contable(id_asiento_contable,id_cuenta_contable,concepto,debe,haber,orden) VALUES ($1,$2,'O',500,0,1)",[old,REV]);
const svc=read('ContabilidadNestJs/src/services/operativa-contable.service.ts');
const sql=svc.split('async saldosPorCuenta(')[1].match(/`SELECT[\s\S]*?ORDER BY c.codigo ASC`/)[0].slice(1,-1).replace('${extraWhere}','AND a.id_diario_contable = $4');
const saldos=(await q(sql,[A,'2026-12-01','2026-12-31',DA])).rows;
assert.equal(Number(saldos.find(r=>r.cuenta_id===REV).saldo),0);
assert.equal(saldos.some(r=>r.cuenta_id===EXP),false);
console.log('OK: reversos compensados, filtros de fecha, diario y borradores respetados');
await pg.close();
