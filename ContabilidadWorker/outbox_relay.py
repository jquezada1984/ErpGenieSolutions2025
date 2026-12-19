"""Relay del Outbox: cada fila se publica con confirmación y se marca después."""
from __future__ import annotations
import argparse
import json
import logging
import os
import time
from uuid import UUID

import pika
import psycopg2

from rabbit_conn import amqp_params
from topology import EXCHANGE, declare

logger = logging.getLogger('ContabilidadOutbox')


def publicar_uno(conn, channel):
    # El lock de fila evita que varios relays tomen el mismo evento; no hace I/O ilimitado.
    with conn:
        with conn.cursor() as cur:
            cur.execute("""SELECT id_evento,tipo_evento,datos,intentos FROM public.contab_evento_outbox
                WHERE publicado_en IS NULL AND proximo_intento<=now()
                ORDER BY proximo_intento,creado_en,id_evento LIMIT 1 FOR UPDATE SKIP LOCKED""")
            row = cur.fetchone()
            if row is None:
                return False
            evento, routing, datos, intentos = row
            body = json.dumps({**datos, 'id_evento': str(evento)}, separators=(',', ':')).encode('utf-8')
            try:
                channel.basic_publish(exchange=EXCHANGE, routing_key=routing, body=body, mandatory=True,
                    properties=pika.BasicProperties(content_type='application/json', delivery_mode=2,
                                                   message_id=str(evento)))
            except Exception as exc:
                # El evento permanece pendiente aunque RabbitMQ no esté disponible o sea no enrutable.
                espera = min(300, 2 ** min(intentos + 1, 9))
                cur.execute("""UPDATE public.contab_evento_outbox SET intentos=intentos+1,
                    ultimo_error=%s,proximo_intento=now()+%s*interval '1 second' WHERE id_evento=%s""",
                    (type(exc).__name__, espera, evento))
                logger.warning('Publicación no confirmada id=%s; próximo intento en %ss', evento, espera)
                return True
            # Si el proceso cae entre confirmación y commit, se publica de nuevo con el MISMO UUID.
            cur.execute("""UPDATE public.contab_evento_outbox SET publicado_en=now(),
                intentos=intentos+1,ultimo_error=NULL WHERE id_evento=%s""", (evento,))
            return True


def reintentar(conn, empresa, evento):
    """Operación administrativa tras corregir la causa de una DLQ; no borra historial de Inbox."""
    with conn, conn.cursor() as cur:
        cur.execute('SELECT public.fn_contab_bloquear_empresa(%s::uuid)', (empresa,))
        cur.execute("""UPDATE public.contab_evento_outbox o SET publicado_en=NULL,proximo_intento=now(),
            ultimo_error='REPLAY_ADMIN' WHERE id_empresa=%s::uuid AND id_evento=%s::uuid
            AND NOT EXISTS(SELECT 1 FROM public.contab_evento_inbox i WHERE i.id_empresa=o.id_empresa AND i.id_evento=o.id_evento)""",
            (empresa, evento))
        return cur.rowcount == 1


def estado(conn, empresa):
    with conn, conn.cursor() as cur:
        cur.execute("""SELECT o.id_evento,o.tipo_evento,o.id_origen,o.creado_en,o.publicado_en,
            o.intentos,o.ultimo_error,i.procesado_en FROM public.contab_evento_outbox o
            LEFT JOIN public.contab_evento_inbox i ON i.id_empresa=o.id_empresa AND i.id_evento=o.id_evento
            WHERE o.id_empresa=%s::uuid AND i.id_evento IS NULL ORDER BY o.creado_en LIMIT 200""", (empresa,))
        return cur.fetchall()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--empresa', type=UUID)
    parser.add_argument('--reintentar', type=UUID)
    parser.add_argument('--estado', action='store_true')
    args = parser.parse_args()
    dsn = os.getenv('ACCOUNTING_OUTBOX_DATABASE_URL')
    if not dsn:
        parser.error('Configure ACCOUNTING_OUTBOX_DATABASE_URL explícitamente')
    if args.estado or args.reintentar:
        if not args.empresa:
            parser.error('--empresa es obligatorio')
        conn = psycopg2.connect(dsn, connect_timeout=5, application_name='contab-outbox-admin')
        try:
            if args.reintentar:
                print('Reencolado' if reintentar(conn, str(args.empresa), str(args.reintentar)) else 'No existe pendiente')
            else:
                print(json.dumps(estado(conn, str(args.empresa)), default=str, indent=2))
        finally:
            conn.close()
        return
    url = os.getenv('RABBITMQ_URL')
    if not url:
        parser.error('Configure RABBITMQ_URL')
    while True:
        conn = amqp = None
        try:
            conn = psycopg2.connect(dsn, connect_timeout=5, application_name='contab-outbox-relay')
            amqp = pika.BlockingConnection(amqp_params(url))
            channel = amqp.channel()
            declare(channel)
            while channel.is_open:
                if not publicar_uno(conn, channel):
                    amqp.sleep(1)
                else:
                    amqp.process_data_events(time_limit=0)
        except KeyboardInterrupt:
            return
        except Exception as exc:
            logger.warning('Relay no disponible (%s), reconexión en 5s', type(exc).__name__)
            time.sleep(5)
        finally:
            if conn:
                conn.close()
            if amqp and amqp.is_open:
                amqp.close()


if __name__ == '__main__':
    logging.basicConfig(level=os.getenv('LOG_LEVEL', 'INFO'))
    main()
