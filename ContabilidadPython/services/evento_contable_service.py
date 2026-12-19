"""Inbox transaccional: la marca de consumo y el asiento se confirman juntos."""
import json
from uuid import UUID, uuid5, NAMESPACE_URL

from marshmallow import ValidationError
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError
from utils.db import db
from services import transferencia_contable_service as transferencia
from services import documento_asiento_service as documentos

DOCUMENTOS = {
    'financiero.nota.creada': ('NOTA', 'id_nota'),
    'financiero.donacion.validada': ('DONACION', 'id_donacion'),
    'financiero.prestamo.registrado': ('PRESTAMO', 'id_prestamo'),
    'financiero.prestamo.cancelado': ('PRESTAMO_CANCELAR', 'id_prestamo'),
    'financiero.nomina.validada': ('NOMINA', 'id_nomina'),
    'financiero.pago_vario.validado': ('PAGO_VARIO', 'id_pago_vario'),
    'financiero.impuesto.validado': ('IMPUESTO', 'id_impuesto'),
}


def _uuid(valor, campo):
    try:
        return str(UUID(str(valor)))
    except (ValueError, TypeError) as exc:
        raise ValidationError({campo: ['UUID requerido']}) from exc


def normalizar_evento(empresa, body):
    if not isinstance(body, dict):
        raise ValidationError({'evento': ['Objeto JSON requerido']})
    empresa = _uuid(empresa, 'id_empresa')
    if _uuid(body.get('id_empresa'), 'id_empresa') != empresa:
        raise ValidationError({'id_empresa': ['Empresa de evento no coincide']})
    tipo = body.get('event')
    version = body.get('version', 0)
    if type(version) is not int or version not in (0, 1):
        raise ValidationError({'version': ['Versión de evento no soportada']})
    datos = {'event': tipo, 'version': 1, 'id_empresa': empresa}
    if tipo == 'financiero.factura.validada':
        origen = _uuid(body.get('id_factura'), 'id_factura')
        direccion = body.get('tipo')
        if direccion not in ('cliente', 'proveedor'):
            raise ValidationError({'tipo': ['Dirección factura requerida']})
        datos.update(id_factura=origen, tipo=direccion)
    elif tipo == 'financiero.pago.registrado':
        origen = _uuid(body.get('id_pago'), 'id_pago')
        datos.update(id_pago=origen)
    elif tipo == 'inventario.ajuste.registrado':
        origen = _uuid(body.get('id_origen') or body.get('id_inventario') or body.get('id_cambio_masivo_stock'), 'id_origen')
        modulo = body.get('modulo_origen')
        if modulo not in ('AJUSTE_STOCK', 'CAMBIO_MASIVO_STOCK'):
            raise ValidationError({'modulo_origen': ['Módulo de inventario requerido']})
        datos.update(id_origen=origen, modulo_origen=modulo)
    elif isinstance(tipo, str) and tipo in DOCUMENTOS:
        doc, campo = DOCUMENTOS[tipo]
        origen = _uuid(body.get('id_documento') or body.get(campo), 'id_documento')
        if body.get('tipo_documento', doc) != doc:
            raise ValidationError({'tipo_documento': ['Tipo no coincide con evento']})
        datos.update(id_documento=origen, tipo_documento=doc)
    else:
        raise ValidationError({'event': ['Evento desconocido']})
    if version == 1:
        evento = _uuid(body.get('id_evento'), 'id_evento')
    else:
        # Cola anterior a migración: clave determinista; motor protege además por origen.
        evento = str(uuid5(NAMESPACE_URL, f'korvena:contabilidad:v0:{empresa}:{tipo}:{origen}'))
    return evento, tipo, origen, datos, version


def _aplicar(empresa, tipo, origen, datos):
    if tipo in ('financiero.factura.validada', 'financiero.pago.registrado'):
        # Documento anulado antes de ser contabilizado: no crear un asiento inexistente.
        # Los productores validan/anulan bajo el mismo bloqueo de empresa.
        tabla, pk = ('factura', 'id_factura') if tipo == 'financiero.factura.validada' else ('pago', 'id_pago')
        fuente = db.session.execute(text(f"""SELECT estado,id_asiento_contable FROM public.{tabla}
             WHERE id_empresa=CAST(:e AS uuid) AND {pk}=CAST(:o AS uuid) FOR UPDATE"""),
             {'e': empresa, 'o': origen}).mappings().first()
        if fuente and fuente['estado'] == 'ANULADA' and fuente['id_asiento_contable'] is None:
            if tabla == 'factura':
                transferida = db.session.execute(text("""SELECT EXISTS(SELECT 1 FROM factura_linea
                    WHERE id_factura=CAST(:o AS uuid) AND (transferido OR id_asiento_contable IS NOT NULL))"""), {'o': origen}).scalar_one()
                if transferida:
                    raise ValidationError({'origen': ['Factura anulada con líneas contabilizadas']})
            else:
                inconsistente = db.session.execute(text("""SELECT EXISTS(SELECT 1 FROM movimiento_bancario m
                    WHERE m.id_empresa=CAST(:e AS uuid) AND m.id_pago_origen=CAST(:o AS uuid)
                    AND (m.id_asiento_contable IS NOT NULL OR NOT EXISTS(SELECT 1 FROM movimiento_bancario r
                    WHERE r.id_empresa=m.id_empresa AND r.id_movimiento_reversado=m.id_movimiento_bancario)))"""),
                    {'e': empresa,'o': origen}).scalar_one()
                if inconsistente:
                    raise ValidationError({'origen': ['Pago anulado sin reversión bancaria íntegra']})
            return {'omitido': True, 'motivo': 'ORIGEN_ANULADO_SIN_ASIENTO'}
    if tipo == 'financiero.factura.validada':
        return transferencia._procesar_factura_en_transaccion(empresa, origen, datos['tipo'] == 'cliente', confirmar=False)
    if tipo == 'financiero.pago.registrado':
        return transferencia.procesar_pago(empresa, origen, confirmar=False)
    if tipo == 'inventario.ajuste.registrado':
        return transferencia.procesar_ajuste_inventario(empresa, origen, datos['modulo_origen'], confirmar=False)
    return documentos.procesar_documento(empresa, datos['tipo_documento'], origen, confirmar=False)


def procesar_evento(empresa, body):
    evento, tipo, origen, datos, version = normalizar_evento(empresa, body)
    empresa = datos['id_empresa']
    args = {'e': empresa, 'i': evento, 't': tipo, 'o': origen, 'd': json.dumps(datos)}
    try:
        db.session.execute(text('SELECT public.fn_contab_bloquear_empresa(CAST(:e AS uuid))'), args)
        if version == 1:
            # No aceptar id_evento inventado ni datos modificados del Outbox.
            valido = db.session.execute(text("""SELECT EXISTS(SELECT 1 FROM public.contab_evento_outbox
                WHERE id_empresa=CAST(:e AS uuid) AND id_evento=CAST(:i AS uuid)
                  AND tipo_evento=:t AND id_origen=CAST(:o AS uuid) AND datos=CAST(:d AS jsonb))"""),args).scalar_one()
            if not valido:
                raise ValidationError({'evento': ['Evento no corresponde al Outbox']})
        previo = db.session.execute(text("""SELECT datos,resultado FROM public.contab_evento_inbox
            WHERE id_empresa=CAST(:e AS uuid) AND id_evento=CAST(:i AS uuid)"""), args).mappings().first()
        if previo:
            if previo['datos'] != datos:
                raise ValidationError({'evento': ['UUID repetido con datos diferentes']})
            db.session.commit()
            return {'success': True, 'id_evento': evento, 'duplicado': True, 'resultado': previo['resultado']}
        resultado = _aplicar(empresa, tipo, origen, datos)
        if not isinstance(resultado, dict) or 'raw' in resultado:
            raise RuntimeError('Respuesta inesperada del motor')
        db.session.execute(text("""INSERT INTO public.contab_evento_inbox(id_empresa,id_evento,tipo_evento,id_origen,datos,resultado)
            VALUES(CAST(:e AS uuid),CAST(:i AS uuid),:t,CAST(:o AS uuid),CAST(:d AS jsonb),CAST(:r AS jsonb))"""),
            {**args, 'r': json.dumps(resultado, default=str)})
        db.session.commit()
        return {'success': True, 'id_evento': evento, 'duplicado': False, 'resultado': resultado}
    except DBAPIError as exc:
        db.session.rollback()
        if getattr(exc.orig, 'pgcode', None) == 'P0001':
            raise ValidationError({'contabilidad': [exc.orig.diag.message_primary]}) from exc
        raise
    except Exception:
        db.session.rollback()
        raise
