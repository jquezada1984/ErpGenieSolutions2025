"""Topología de contabilidad; conserva la cola principal preexistente."""
import os

EXCHANGE = os.getenv('RABBITMQ_EXCHANGE', 'erp.events')
QUEUE = os.getenv('RABBITMQ_QUEUE', 'erp.accounting')
ROUTING_KEY = os.getenv('RABBITMQ_ROUTING_KEY', 'financiero.#')
ROUTING_INVENTARIO = os.getenv('RABBITMQ_ROUTING_INVENTARIO', 'inventario.#')
REDELIVERY = QUEUE + '.redelivery'
DLQ = QUEUE + '.dlq'
RETRY_DELAYS_MS = (10_000, 60_000, 300_000)


def retry_queue(index):
    return QUEUE + '.retry.' + str(index + 1)


def declare(channel):
    channel.exchange_declare(exchange=EXCHANGE, exchange_type='topic', durable=True)
    # No cambiar argumentos de una cola existente; migración a quorum principal requiere cutover.
    channel.queue_declare(queue=QUEUE, durable=True)
    channel.queue_bind(queue=QUEUE, exchange=EXCHANGE, routing_key=ROUTING_KEY)
    channel.queue_bind(queue=QUEUE, exchange=EXCHANGE, routing_key=ROUTING_INVENTARIO)
    channel.exchange_declare(exchange=REDELIVERY, exchange_type='direct', durable=True)
    channel.queue_bind(queue=QUEUE, exchange=REDELIVERY, routing_key='accounting')
    channel.queue_declare(queue=DLQ, durable=True, arguments={'x-queue-type': 'quorum'})
    for i, delay in enumerate(RETRY_DELAYS_MS):
        channel.queue_declare(queue=retry_queue(i), durable=True, arguments={
            'x-queue-type': 'quorum',
            'x-message-ttl': delay,
            'x-dead-letter-exchange': REDELIVERY,
            'x-dead-letter-routing-key': 'accounting',
            'x-dead-letter-strategy': 'at-least-once',
            'x-overflow': 'reject-publish',
        })
    channel.confirm_delivery()
