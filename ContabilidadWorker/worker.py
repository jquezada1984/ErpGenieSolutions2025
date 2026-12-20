"""Consumidor contable: ACK solo tras commit del Inbox o reenvío confirmado."""
from __future__ import annotations

import json
import logging
import os
import sys
import time

import pika
import requests

from rabbit_conn import amqp_params
from topology import EXCHANGE, QUEUE, DLQ, REDELIVERY, RETRY_DELAYS_MS, retry_queue, declare

logging.basicConfig(level=os.getenv('LOG_LEVEL', 'INFO'),
                    format='%(asctime)s [%(levelname)s] %(name)s: %(message)s')
logger = logging.getLogger('ContabilidadWorker')
RABBITMQ_URL = os.getenv('RABBITMQ_URL', '')
CONTABILIDAD_PY_BASE_URL = (os.getenv('CONTABILIDAD_PY_BASE_URL') or
                           'http://contabilidad-python-service:5002').rstrip('/')
PREFETCH = int(os.getenv('RABBITMQ_PREFETCH', '2'))
EVENTOS = frozenset({
    'financiero.factura.validada', 'financiero.pago.registrado',
    'financiero.nota.creada', 'financiero.donacion.validada',
    'financiero.prestamo.registrado', 'financiero.prestamo.cancelado',
    'financiero.nomina.validada', 'financiero.pago_vario.validado',
    'financiero.impuesto.validado', 'inventario.ajuste.registrado',
})


class EventoInvalido(ValueError):
    pass


class ErrorHTTP(RuntimeError):
    def __init__(self, status):
        self.status = status
        super().__init__(f'ContabilidadPython HTTP {status}')


def _post(path: str, id_empresa: str, body: dict) -> dict:
    token = os.getenv('CONTABILIDAD_WORKER_TOKEN', '')
    if not token:
        raise RuntimeError('Configure CONTABILIDAD_WORKER_TOKEN')
    res = requests.post(f'{CONTABILIDAD_PY_BASE_URL}{path}', json=body, headers={
        'X-Accounting-Worker-Token': token, 'Content-Type': 'application/json',
        'X-Company-Id': str(id_empresa),
    }, timeout=(5, 65), allow_redirects=False)
    if not 200 <= res.status_code < 300:
        raise ErrorHTTP(res.status_code)
    data = res.json()
    if not isinstance(data, dict) or data.get('success') is not True:
        raise RuntimeError('Respuesta de contabilización sin confirmación')
    return data


def procesar_evento(payload: dict):
    if not isinstance(payload, dict) or not isinstance(payload.get('event'), str) or payload['event'] not in EVENTOS:
        raise EventoInvalido('Evento desconocido')
    if not payload.get('id_empresa'):
        raise EventoInvalido('Evento sin id_empresa')
    return _post('/api/transferencia-contable/procesar-evento', payload['id_empresa'], payload)


def _reenviar(channel, method, properties, body, intento, permanente, error):
    headers = dict(getattr(properties, 'headers', None) or {})
    destino = DLQ if permanente or intento >= len(RETRY_DELAYS_MS) else retry_queue(intento)
    # No propagar expiration del mensaje original; TTL pertenece a la cola.
    headers['x-contab-attempt'] = intento if destino == DLQ else intento + 1
    headers['x-contab-error'] = error
    headers['x-contab-routing'] = headers.get('x-contab-routing') or method.routing_key
    headers.pop('x-death', None)  # metadata del broker; nuestro contador conserva la política
    channel.basic_publish(exchange='', routing_key=destino, body=body, mandatory=True,
                          properties=pika.BasicProperties(
                              delivery_mode=2, content_type='application/json',
                              message_id=getattr(properties, 'message_id', None),
                              headers=headers))
    # confirm_delivery habilitado al declarar; NackError/UnroutableError impiden el ACK.
    channel.basic_ack(delivery_tag=method.delivery_tag)
    logger.warning('Evento reenviado a %s intento=%d causa=%s', destino, intento, error)


def on_message(channel, method, properties, body):
    headers = getattr(properties, 'headers', None) or {}
    intento = headers.get('x-contab-attempt', 0)
    try:
        if type(intento) is not int or intento < 0 or intento > len(RETRY_DELAYS_MS):
            intento = len(RETRY_DELAYS_MS)
            raise EventoInvalido('Contador de reintentos inválido')
        try:
            payload = json.loads(body.decode('utf-8'))
        except (ValueError, UnicodeError) as exc:
            raise EventoInvalido('JSON inválido') from exc
        if not isinstance(payload, dict):
            raise EventoInvalido('Objeto JSON requerido')
        routing = method.routing_key if method.exchange == EXCHANGE else headers.get('x-contab-routing')
        if method.exchange not in (EXCHANGE, REDELIVERY) or routing != payload.get('event'):
            raise EventoInvalido('Routing de evento inválido')
        procesar_evento(payload)
    except Exception as exc:
        # Un 400 puede ser una cuenta sin configurar o un periodo aún no abierto: reintentos acotados.
        permanente = isinstance(exc, EventoInvalido) or isinstance(exc, ErrorHTTP) and exc.status in (401, 403, 422)
        error = f'HTTP_{exc.status}' if isinstance(exc, ErrorHTTP) else type(exc).__name__
        try:
            _reenviar(channel, method, properties, body, intento, permanente, error)
        except Exception:
            logger.error('No se confirmó el reenvío; se conserva el original para redelivery')
            if channel.is_open:
                channel.basic_nack(delivery_tag=method.delivery_tag, requeue=True)
            raise
        return
    channel.basic_ack(delivery_tag=method.delivery_tag)


def connect_and_consume():
    connection = pika.BlockingConnection(amqp_params(RABBITMQ_URL))
    try:
        channel = connection.channel()
        declare(channel)
        channel.basic_qos(prefetch_count=PREFETCH)
        channel.basic_consume(queue=QUEUE, on_message_callback=on_message, auto_ack=False)
        logger.info('Escuchando %s', QUEUE)
        channel.start_consuming()
    finally:
        if connection.is_open:
            connection.close()


def main():
    backoff = 2
    while True:
        try:
            connect_and_consume()
        except KeyboardInterrupt:
            return 0
        except Exception as exc:
            logger.warning('Conexión/consumo fallido (%s); reconectando en %ss', type(exc).__name__, backoff)
        time.sleep(backoff)
        backoff = min(backoff * 2, 30)


if __name__ == '__main__':
    if not RABBITMQ_URL or not os.getenv('CONTABILIDAD_WORKER_TOKEN'):
        sys.exit('Configure RABBITMQ_URL y CONTABILIDAD_WORKER_TOKEN')
    sys.exit(main())
