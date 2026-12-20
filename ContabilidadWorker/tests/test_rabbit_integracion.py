"""Broker real optativo. Ejecutar únicamente en vhost local dedicado korvena_test."""
import json
import os
import time
from unittest.mock import patch
from urllib.parse import urlparse
from uuid import uuid4

import pika
import pytest

import topology
import worker


@pytest.mark.skipif(not os.getenv('KORVENA_RABBIT_TEST_URL'), reason='Broker de prueba no configurado')
def test_retry_dlq_broker_real(monkeypatch):
    url = os.environ['KORVENA_RABBIT_TEST_URL']
    u = urlparse(url)
    assert u.scheme == 'amqp' and u.hostname == '127.0.0.1' and u.path == '/korvena_test'
    queue = 'korvena.test.' + uuid4().hex
    for mod in (topology, worker):
        monkeypatch.setattr(mod, 'QUEUE', queue)
        monkeypatch.setattr(mod, 'EXCHANGE', queue + '.events')
        monkeypatch.setattr(mod, 'DLQ', queue + '.dlq')
        monkeypatch.setattr(mod, 'REDELIVERY', queue + '.redelivery')
    conn = pika.BlockingConnection(pika.URLParameters(url))
    ch = conn.channel()
    try:
        topology.declare(ch)
        body = json.dumps({'event': 'financiero.factura.validada', 'id_empresa': str(uuid4())}).encode()
        props = pika.BasicProperties(delivery_mode=2, message_id=str(uuid4()))
        ch.basic_publish(exchange=topology.EXCHANGE, routing_key='financiero.factura.validada',
                         body=body, properties=props, mandatory=True)

        def read(q, seconds=15):
            until = time.monotonic() + seconds
            while time.monotonic() < until:
                m, p, b = ch.basic_get(q, auto_ack=False)
                if m:
                    return m, p, b
                conn.sleep(.2)
            pytest.fail('No llegó mensaje a ' + q)

        m, p, b = read(queue)
        with patch.object(worker, 'procesar_evento', side_effect=RuntimeError):
            worker.on_message(ch, m, p, b)
            m, p, b = read(queue, 30)
            assert p.headers['x-contab-attempt'] == 1 and p.message_id == props.message_id
            # Simula último intento, evitando esperas de 60 y 300 segundos.
            p.headers['x-contab-attempt'] = 3
            worker.on_message(ch, m, p, b)
        m, p, b = read(topology.DLQ)
        assert p.message_id == props.message_id and b == body
        ch.basic_ack(m.delivery_tag)
        assert ch.basic_get(queue)[0] is None
    finally:
        if ch.is_open:
            for q in [queue, topology.DLQ] + [topology.retry_queue(i) for i in range(3)]:
                ch.queue_delete(q)
            ch.exchange_delete(topology.EXCHANGE)
            ch.exchange_delete(topology.REDELIVERY)
        conn.close()
