"""Pruebas sin broker ni API reales: protocolo de entrega y confirmación."""
import json
from unittest.mock import Mock

import pika
import pytest

import worker
import topology

EVENT={'event':'financiero.factura.validada','id_empresa':'emp-1','id_factura':'fac-1','tipo':'cliente'}
BODY=json.dumps(EVENT).encode()


def delivery(mocker, *, attempt=0, exchange=worker.EXCHANGE, routing=EVENT['event']):
    channel=mocker.Mock(is_open=True)
    method=mocker.Mock(delivery_tag=7,exchange=exchange,routing_key=routing)
    props=pika.BasicProperties(headers={'x-contab-attempt':attempt,'x-contab-routing':EVENT['event']},message_id='event-1')
    return channel,method,props


@pytest.mark.parametrize('evento', sorted(worker.EVENTOS))
def test_eventos_van_al_inbox(mocker, evento):
    post=mocker.patch.object(worker,'_post',return_value={'success':True})
    payload={**EVENT,'event':evento}
    worker.procesar_evento(payload)
    post.assert_called_once_with('/api/transferencia-contable/procesar-evento','emp-1',payload)


def test_evento_invalido_no_llama_http(mocker):
    post=mocker.patch.object(worker,'_post')
    with pytest.raises(worker.EventoInvalido):
        worker.procesar_evento({'event':'otro','id_empresa':'emp'})
    post.assert_not_called()


def test_post_token_y_commit(mocker,monkeypatch):
    monkeypatch.setenv('CONTABILIDAD_WORKER_TOKEN','test-only')
    response=mocker.Mock(status_code=200)
    response.json.return_value={'success':True}
    post=mocker.patch.object(worker.requests,'post',return_value=response)
    assert worker._post('/api/x','emp-1',{})=={'success':True}
    assert post.call_args.kwargs['headers']['X-Accounting-Worker-Token']=='test-only'
    assert post.call_args.kwargs['allow_redirects'] is False


def test_post_no_acepta_http_error_o_sin_confirmacion(mocker,monkeypatch):
    monkeypatch.setenv('CONTABILIDAD_WORKER_TOKEN','test-only')
    resp=mocker.Mock(status_code=500)
    mocker.patch.object(worker.requests,'post',return_value=resp)
    with pytest.raises(worker.ErrorHTTP,match='500'):
        worker._post('/api/x','emp',{})
    resp.status_code=200
    resp.json.return_value={'success':False}
    with pytest.raises(RuntimeError,match='sin confirmación'):
        worker._post('/api/x','emp',{})


def test_ack_solo_exito(mocker):
    mocker.patch.object(worker,'procesar_evento',return_value={'success':True})
    channel,method,props=delivery(mocker)
    worker.on_message(channel,method,props,BODY)
    channel.basic_ack.assert_called_once_with(delivery_tag=7)
    channel.basic_publish.assert_not_called()


@pytest.mark.parametrize('attempt', [0,1,2,3])
def test_reintentos_acotados_y_dlq(mocker,attempt):
    mocker.patch.object(worker,'procesar_evento',side_effect=worker.ErrorHTTP(500))
    channel,method,props=delivery(mocker,attempt=attempt)
    worker.on_message(channel,method,props,BODY)
    dest=topology.retry_queue(attempt) if attempt<3 else topology.DLQ
    args=channel.basic_publish.call_args.kwargs
    assert args['routing_key']==dest and args['mandatory'] is True and args['body']==BODY
    assert args['properties'].message_id=='event-1'
    assert args['properties'].delivery_mode==2
    assert channel.method_calls[0][0]=='basic_publish'
    assert channel.method_calls[1][0]=='basic_ack'


def test_reenvio_no_confirmado_no_ack(mocker):
    mocker.patch.object(worker,'procesar_evento',side_effect=RuntimeError())
    channel,method,props=delivery(mocker)
    channel.basic_publish.side_effect=pika.exceptions.UnroutableError([])
    with pytest.raises(pika.exceptions.UnroutableError):
        worker.on_message(channel,method,props,BODY)
    channel.basic_ack.assert_not_called()
    channel.basic_nack.assert_called_once_with(delivery_tag=7,requeue=True)


def test_malformado_o_suplantacion_dlq(mocker):
    post=mocker.patch.object(worker,'procesar_evento')
    for body in (b'{', json.dumps({**EVENT,'event':'financiero.pago.registrado'}).encode()):
        channel,method,props=delivery(mocker)
        worker.on_message(channel,method,props,body)
        assert channel.basic_publish.call_args.kwargs['routing_key']==topology.DLQ
    post.assert_not_called()


def test_redelivery_usa_routing_original(mocker):
    fn=mocker.patch.object(worker,'procesar_evento')
    channel,method,props=delivery(mocker,attempt=1,exchange=topology.REDELIVERY,routing='accounting')
    worker.on_message(channel,method,props,BODY)
    fn.assert_called_once_with(EVENT)
    channel.basic_ack.assert_called_once()


def test_topologia_durable():
    channel=Mock()
    topology.declare(channel)
    assert channel.confirm_delivery.called
    assert channel.queue_declare.call_count==5
    for call in channel.queue_declare.call_args_list[2:]:
        args=call.kwargs['arguments']
        assert args['x-queue-type']=='quorum'
        assert args['x-overflow']=='reject-publish'
        assert args['x-dead-letter-exchange']==topology.REDELIVERY
