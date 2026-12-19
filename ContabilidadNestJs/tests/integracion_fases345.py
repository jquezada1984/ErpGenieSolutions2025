"""Integración real sobre una BD VACÍA local korvena_contab_test; nunca usa DATABASE_URL.

Ejecutar con KORVENA_TEST_DSN=postgresql://...@127.0.0.1:PUERTO/korvena_contab_test.
Crea subconjunto sintético del DDL, instala 14–19 y prueba transacciones/HTTP/inbox/concurrencia.
"""
import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from pathlib import Path
from unittest.mock import Mock
from urllib.parse import urlparse
from uuid import UUID

import psycopg2
from flask import Flask

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'ContabilidadPython'))
sys.path.insert(0, str(ROOT / 'ContabilidadWorker'))
from utils.db import db
from utils.empresa_auth import verificar_empresa
from api.transferencia_contable_routes import transferencia_bp
from api.periodo_contable_routes import periodo_contable_bp
from outbox_relay import publicar_uno, reintentar
import worker

DSN = os.environ.get('KORVENA_TEST_DSN', '')
u = urlparse(DSN)
if u.scheme not in ('postgresql', 'postgres') or u.hostname != '127.0.0.1' or u.path != '/korvena_contab_test':
    raise SystemExit('Requerida BD VACÍA korvena_contab_test sobre loopback explícito')
conn = psycopg2.connect(DSN, connect_timeout=5)
conn.autocommit = True


def q(sql, params=()):
    with conn.cursor() as cur:
        cur.execute(sql, params) if params else cur.execute(sql)
        if cur.description:
            return cur.fetchall()
    return None


def scalar(sql, params=()):
    return q(sql, params)[0][0]


def identificador(n):
    return str(UUID(int=n))


def ddl():
    assert scalar("SELECT count(*) FROM information_schema.tables WHERE table_schema='public'") == 0, 'La BD debe estar vacía'
    dump = (ROOT/'docs/BaseDatos.sql').read_text()
    tablas = ['plan_contable','cuenta_contable','asiento_contable','movimiento_contable','factura','factura_linea',
        'cuenta_contable_defecto','cuenta_iva','diario_contable','periodo_contable','tercero','movimiento_bancario',
        'cuenta_bancaria','pago','nota_credito','movimiento_inventario','configuracion_contabilidad','item']
    for table in tablas:
        q(re.search(r'CREATE TABLE public\.' + table + r' \(\n[\s\S]*?\n\);', dump).group())
    fin = (ROOT/'docs/sql/2026-10-19_financiero_modulos_pendientes.sql').read_text()
    for table in ['donacion','prestamo','nomina_salario','pago_vario','impuesto_especial']:
        q(re.search(r'CREATE TABLE IF NOT EXISTS public\.' + table + r' \(\n[\s\S]*?\n\);', fin).group())
    q("""ALTER TABLE factura_linea ADD COLUMN tasa_iva numeric(5,2) DEFAULT 0,
       ADD COLUMN id_cuenta_sugerida uuid, ADD COLUMN vinculado boolean DEFAULT false,
       ADD COLUMN transferido boolean DEFAULT false, ADD COLUMN id_asiento_contable uuid;
       ALTER TABLE asiento_contable ADD UNIQUE(id_empresa,numero_asiento);
       ALTER TABLE asiento_contable ADD PRIMARY KEY(id_asiento_contable);
       ALTER TABLE movimiento_contable ADD PRIMARY KEY(id_movimiento_contable);
       ALTER TABLE factura ADD PRIMARY KEY(id_factura);
       ALTER TABLE factura_linea ADD PRIMARY KEY(id_factura_linea);
       ALTER TABLE periodo_contable ADD PRIMARY KEY(id_periodo_contable);
       ALTER TABLE cuenta_contable ADD PRIMARY KEY(id_cuenta_contable);
       ALTER TABLE diario_contable ADD PRIMARY KEY(id_diario_contable);
       ALTER TABLE plan_contable ADD PRIMARY KEY(id_plan_contable);""")
    for migration in sorted((ROOT/'ContabilidadNestJs/migrations').glob('1[4-9]_*.sql')):
        q(migration.read_text())
    # Reaplicar las nuevas migraciones: no borrar datos ni duplicar objetos.
    for migration in sorted((ROOT/'ContabilidadNestJs/migrations').glob('1[89]_*.sql')):
        q(migration.read_text())


ddl()
print('OK PostgreSQL real: 14–19 instaladas, 18 y 19 reaplicadas', flush=True)
A,B,PLAN,PLANB,AR,REV,VAT,EXP,COST,EQUITY,DA,OD,TA,TB,PER,PER0,USER = map(identificador,range(1,18))
q("INSERT INTO plan_contable(id_plan_contable,id_empresa,nombre) VALUES (%s,%s,'A'),(%s,%s,'B')",(PLAN,A,PLANB,B))
for account,code,name,typ in [(AR,'1','CxC','ACTIVO'),(REV,'4','Ventas','INGRESO'),(VAT,'2','IVA','PASIVO'),(EXP,'5','Gasto','GASTO'),(COST,'6','Costo','COSTO'),(EQUITY,'3','Patrimonio','PATRIMONIO')]:
    q("INSERT INTO cuenta_contable(id_cuenta_contable,id_plan_contable,codigo,nombre,tipo_cuenta) VALUES (%s,%s,%s,%s,%s)",(account,PLAN,code,name,typ))
q("INSERT INTO diario_contable(id_diario_contable,id_empresa,codigo,nombre,tipo_diario) VALUES (%s,%s,'VT','Ventas','VENTAS'),(%s,%s,'OD','Otros','GENERAL')",(DA,A,OD,A))
q("INSERT INTO tercero(id_tercero,id_empresa,cliente,proveedor,nombre) VALUES (%s,%s,true,false,'A'),(%s,%s,true,false,'B')",(TA,A,TB,B))
q('INSERT INTO periodo_contable(id_periodo_contable,id_empresa,"año",mes,fecha_inicio,fecha_fin,estado) VALUES (%s,%s,2026,12,\'2026-12-01\',\'2026-12-31\',\'ABIERTO\'),(%s,%s,2026,1,\'2026-01-01\',\'2026-11-30\',\'CERRADO\')',(PER,A,PER0,A))
for typ,account in [('TERCERO_CLIENTE',AR),('IVA_VENTA',VAT),('PRODUCTO_VENTA_NACIONAL',REV)]:
    q("INSERT INTO cuenta_contable_defecto(id_empresa,tipo_operacion,id_cuenta_contable) VALUES (%s,%s,%s)",(A,typ,account))


def factura(connection,n):
    f,l=identificador(n),identificador(n+1000)
    with connection.cursor() as cur:
        cur.execute("""INSERT INTO factura(id_factura,id_empresa,id_tercero,numero_factura,fecha_factura,subtotal,total_impuestos,total_factura,estado)
            VALUES(%s,%s,%s,%s,'2026-12-18',100,15,115,'VALIDADA')""",(f,A,TA,f'FC-2026-{n:06}'))
        cur.execute("""INSERT INTO factura_linea(id_factura_linea,id_factura,descripcion,cantidad,precio_unitario,subtotal,tasa_iva,id_cuenta_contable,vinculado,orden)
            VALUES(%s,%s,'Producto',1,100,100,15,%s,true,1)""",(l,f,REV))
        cur.execute("SELECT fn_contab_encolar_evento(%s,'financiero.factura.validada',%s,%s::jsonb)",(A,f,json.dumps({'tipo':'cliente'})))
        event=cur.fetchone()[0]
    return f,event


# Outbox rollback source + event in one transaction.
with psycopg2.connect(DSN) as temp:
    rolled,event_rolled=factura(temp,100)
    temp.rollback()
assert scalar("SELECT count(*) FROM factura WHERE id_factura=%s",(rolled,))==0
assert scalar("SELECT count(*) FROM contab_evento_outbox WHERE id_evento=%s",(event_rolled,))==0
with psycopg2.connect(DSN) as temp:
    f,event=factura(temp,101)
    temp.commit()
assert scalar("SELECT count(*) FROM contab_evento_outbox WHERE id_evento=%s",(event,))==1
assert not scalar("SELECT sp_contab_preflight_cierre(%s,%s)",(A,PER))['apto']

# Relay: simulated broker failure cannot mark published; retry confirmation preserves same UUID.
with closing(psycopg2.connect(DSN)) as relay:
    ch=Mock()
    ch.basic_publish.side_effect=RuntimeError('broker down')
    assert publicar_uno(relay,ch)
    assert scalar("SELECT publicado_en IS NULL FROM contab_evento_outbox WHERE id_evento=%s",(event,))
    q("UPDATE contab_evento_outbox SET proximo_intento=now() WHERE id_evento=%s",(event,))
    ch.basic_publish.side_effect=None
    assert publicar_uno(relay,ch)
    payload=json.loads(ch.basic_publish.call_args.kwargs['body'])
    assert payload['id_evento']==event
    assert ch.basic_publish.call_args.kwargs['mandatory'] is True
    assert scalar("SELECT publicado_en IS NOT NULL FROM contab_evento_outbox WHERE id_evento=%s",(event,))

app=Flask(__name__)
app.config.update(SQLALCHEMY_DATABASE_URI=DSN.replace('postgresql://','postgresql+psycopg2://',1),JWT_SECRET_KEY='synthetic-only-do-not-use-in-production',TESTING=True)
os.environ['CONTABILIDAD_WORKER_TOKEN']='synthetic-worker-only'
db.init_app(app)
app.before_request(verificar_empresa)
app.register_blueprint(transferencia_bp,url_prefix='/api')
app.register_blueprint(periodo_contable_bp,url_prefix='/api')
PATH='/api/transferencia-contable/procesar-evento'
headers={'X-Company-Id':A,'X-Accounting-Worker-Token':os.environ['CONTABILIDAD_WORKER_TOKEN']}
with app.test_client() as cli:
    assert cli.post(PATH,json=payload,headers={'X-Company-Id':A}).status_code==401
    assert cli.post(PATH,json={**payload,'id_empresa':B},headers=headers).status_code==400

# Forced failure at Inbox insert after posting must roll back both accounting and origin.
q("ALTER TABLE contab_evento_inbox ADD CONSTRAINT test_fallo_inbox CHECK(id_evento<>%s::uuid)",(event,))
with app.test_client() as cli:
    assert cli.post(PATH,json=payload,headers=headers).status_code==500
assert scalar("SELECT id_asiento_contable FROM factura WHERE id_factura=%s",(f,)) is None
assert scalar("SELECT count(*) FROM contab_motor_origen WHERE id_origen=%s",(f,))==0
q("ALTER TABLE contab_evento_inbox DROP CONSTRAINT test_fallo_inbox")


def consumir(_):
    with app.test_client() as cli:
        res=cli.post(PATH,json=payload,headers=headers)
        assert res.status_code==200,res.get_json()
        return res.get_json()


with ThreadPoolExecutor(max_workers=5) as pool:
    resultados=list(pool.map(consumir,range(5)))
assert sum(not r['duplicado'] for r in resultados)==1
assert scalar("SELECT count(*) FROM contab_motor_origen WHERE id_origen=%s",(f,))==1
assert scalar("SELECT count(*) FROM contab_evento_inbox WHERE id_evento=%s",(event,))==1
with closing(psycopg2.connect(DSN)) as relay:
    assert not reintentar(relay,A,event)
print('OK Outbox rollback, confirmación/reintento, token, aislamiento, Inbox rollback y 5 sesiones concurrentes',flush=True)

# Reportes: gasto y costo, saldo antes del rango, y cierre.
def asiento(fecha,cuenta,monto,n):
    lineas=[{'id_cuenta_contable':cuenta,'debe':monto,'haber':0,'concepto':'Compra'},
           {'id_cuenta_contable':AR,'debe':0,'haber':monto,'concepto':'Contrapartida'}]
    return scalar("SELECT sp_contab_crear_asiento(%s,%s,%s,'Operación',NULL,%s::jsonb,'APROBADO',%s,'MANUAL',%s)",
                  (A,OD,fecha,json.dumps(lineas),USER,identificador(n)))
asiento('2026-12-18',EXP,10,200)
asiento('2026-12-19',COST,20,201)
assert scalar("SELECT total FROM estado_resultados(%s,'2026-01-01','2026-12-31') WHERE tipo_cuenta='RESULTADO'",(A,))==70
assert scalar("SELECT saldo_inicial FROM balance_comprobacion_detallado(%s,'2026-12-19','2026-12-31') WHERE cuenta_id=%s",(A,AR))==105
assert scalar("SELECT saldo_final FROM balance_comprobacion_detallado(%s,'2026-12-19','2026-12-31') WHERE cuenta_id=%s",(A,AR))==85
assert scalar("SELECT saldo_acum FROM libro_mayor(%s,%s,'2026-12-19','2026-12-31')",(A,AR))==85
assert scalar("SELECT saldo FROM balance_general_saldos(%s,'2026-12-31') WHERE tipo_cuenta='DIFERENCIA_ACTIVO_PASIVO_PATRIMONIO'",(A,))==0
assert scalar("SELECT sp_contab_preflight_cierre(%s,%s)",(A,PER))['apto']
cierre=scalar("SELECT sp_contab_cerrar_ejercicio(%s,2026,%s,%s,%s)",(A,OD,EQUITY,USER))
assert float(cierre['resultado'])==70
assert scalar("SELECT total FROM estado_resultados(%s,'2026-01-01','2026-12-31') WHERE tipo_cuenta='RESULTADO'",(A,))==70
assert scalar("SELECT saldo FROM balance_general_saldos(%s,'2026-12-31') WHERE tipo_cuenta='RESULTADOS_NO_CERRADOS'",(A,))==0
assert scalar("SELECT estado FROM periodo_contable WHERE id_periodo_contable=%s",(PER,))=='CERRADO'
assert scalar("SELECT count(*) FROM contab_cierre_periodo_auditoria WHERE id_periodo=%s",(PER,))==1
try:
    asiento('2026-12-20',COST,1,202)
    raise AssertionError('Se permitió registrar en periodo cerrado')
except psycopg2.Error as exc:
    assert exc.pgcode=='P0001'
assert consumir(0)['duplicado']
print('OK saldos inicial/final, costos, balance, cierre anual, auditoría y bloqueo de período',flush=True)
conn.close()
