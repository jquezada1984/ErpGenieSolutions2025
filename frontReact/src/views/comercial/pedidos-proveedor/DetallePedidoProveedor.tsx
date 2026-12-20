import React, { useMemo, useState } from 'react';
import {
  Alert,
  Badge,
  Button,
  Card,
  CardBody,
  CardTitle,
  Col,
  Container,
  FormGroup,
  Input,
  Label,
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
  Row,
  Table,
} from 'reactstrap';
import { gql, useQuery } from '@apollo/client';
import { useNavigate, useParams } from 'react-router-dom';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import {
  anularPedidoProveedor,
  extractApiError,
  recepcionDesdePedido,
  validarPedidoProveedor,
} from '../../../_apis_/comercial';

const DETALLE = gql`
  query PedidoProveedorDetalle($id_pedido_proveedor: ID!, $id_empresa: ID!) {
    pedidoProveedor(id_pedido_proveedor: $id_pedido_proveedor, id_empresa: $id_empresa) {
      id_pedido_proveedor
      numero
      id_tercero
      fecha_pedido
      fecha_entrega_prevista
      estado_pedido
      subtotal
      total
      nota_interna
      lineas {
        id_pedido_proveedor_linea
        id_item
        descripcion
        cantidad
        precio_unitario
        cantidad_recibida
        orden
      }
    }
  }
`;

const ALMACENES = gql`
  query AlmacenesRecepcionPedido($id_empresa: ID) {
    almacenesPorEmpresa(id_empresa: $id_empresa) {
      id_almacen
      nombre
      almacen_ref
    }
  }
`;

const DetallePedidoProveedor: React.FC = () => {
  const { id } = useParams<{ id: string }>();
  const navigate = useNavigate();
  const scope = useConfigEmpresaScope();
  const { idEmpresa, ready } = scope;

  const [msg, setMsg] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [modalRec, setModalRec] = useState(false);
  const [idAlmacen, setIdAlmacen] = useState('');
  const [cantRecibir, setCantRecibir] = useState<Record<string, number>>({});

  const q = useQuery(DETALLE, {
    variables: { id_pedido_proveedor: id, id_empresa: idEmpresa },
    skip: !id || !ready || !idEmpresa,
    fetchPolicy: 'network-only',
  });

  const almQ = useQuery(ALMACENES, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa || !modalRec,
    fetchPolicy: 'network-only',
  });

  const ped = q.data?.pedidoProveedor;
  const lineas = ped?.lineas || [];
  const almacenes = useMemo(() => almQ.data?.almacenesPorEmpresa || [], [almQ.data]);

  const openRecepcion = () => {
    const init: Record<string, number> = {};
    lineas.forEach((l: any) => {
      const pend = Number(l.cantidad) - Number(l.cantidad_recibida || 0);
      init[l.id_pedido_proveedor_linea] = pend > 0 ? pend : 0;
    });
    setCantRecibir(init);
    setModalRec(true);
  };

  const run = async (fn: () => Promise<any>, okMsg: string) => {
    setBusy(true);
    setErr(null);
    setMsg(null);
    try {
      await fn();
      setMsg(okMsg);
      await q.refetch();
    } catch (e: any) {
      setErr(extractApiError(e));
    } finally {
      setBusy(false);
    }
  };

  const confirmarRecepcion = async () => {
    const payloadLineas = Object.entries(cantRecibir)
      .filter(([, c]) => Number(c) > 0)
      .map(([id_pedido_proveedor_linea, cantidad]) => ({
        id_pedido_proveedor_linea,
        cantidad: Number(cantidad),
        id_almacen: idAlmacen || null,
      }));
    if (!payloadLineas.length) {
      setErr('Indique cantidades a recibir');
      return;
    }
    await run(
      () =>
        recepcionDesdePedido(
          id!,
          { id_empresa: idEmpresa, lineas: payloadLineas },
          idEmpresa,
        ),
      'Recepción creada',
    );
    setModalRec(false);
  };

  return (
    <Container fluid className="py-3">
      <Card>
        <CardBody>
          <div className="d-flex justify-content-between align-items-center mb-3">
            <CardTitle tag="h4" className="mb-0">
              Pedido {ped?.numero || '…'}
            </CardTitle>
            <Button color="link" onClick={() => navigate('/comercial/pedidos-proveedor')}>
              Volver al listado
            </Button>
          </div>

          <ConfigEmpresaBar
            scope={scope}
            hideWhenEmpresa
            emptyMessage="Seleccione una empresa"
          />

          {q.error && <Alert color="danger">{q.error.message}</Alert>}
          {err && <Alert color="danger">{err}</Alert>}
          {msg && <Alert color="success">{msg}</Alert>}

          {ped && (
            <>
              <Row className="mb-3">
                <Col md={3}>
                  <Label className="text-muted">Estado</Label>
                  <div>
                    <Badge color="primary">{ped.estado_pedido}</Badge>
                  </div>
                </Col>
                <Col md={3}>
                  <Label className="text-muted">Fecha</Label>
                  <div>{String(ped.fecha_pedido).slice(0, 10)}</div>
                </Col>
                <Col md={3}>
                  <Label className="text-muted">Total</Label>
                  <div>{Number(ped.total || 0).toFixed(2)}</div>
                </Col>
              </Row>

              <Table size="sm" bordered responsive>
                <thead>
                  <tr>
                    <th>Descripción</th>
                    <th className="text-end">Cant.</th>
                    <th className="text-end">Recibido</th>
                    <th className="text-end">P.U.</th>
                    <th className="text-end">Importe</th>
                  </tr>
                </thead>
                <tbody>
                  {lineas.map((l: any) => (
                    <tr key={l.id_pedido_proveedor_linea}>
                      <td>{l.descripcion}</td>
                      <td className="text-end">{Number(l.cantidad).toFixed(3)}</td>
                      <td className="text-end">{Number(l.cantidad_recibida || 0).toFixed(3)}</td>
                      <td className="text-end">{Number(l.precio_unitario).toFixed(4)}</td>
                      <td className="text-end">
                        {(Number(l.cantidad) * Number(l.precio_unitario)).toFixed(2)}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </Table>

              <div className="d-flex flex-wrap gap-2">
                {ped.estado_pedido === 'BORRADOR' && (
                  <Button
                    color="primary"
                    disabled={busy}
                    onClick={() =>
                      run(() => validarPedidoProveedor(id!, idEmpresa), 'Pedido validado')
                    }
                  >
                    Validar pedido
                  </Button>
                )}
                {['PEDIDO', 'RECIBIDO_PARCIAL'].includes(ped.estado_pedido) && (
                  <Button color="success" disabled={busy} onClick={openRecepcion}>
                    Crear recepción
                  </Button>
                )}
                {!['RECIBIDO', 'ANULADO'].includes(ped.estado_pedido) && (
                  <Button
                    color="danger"
                    outline
                    disabled={busy}
                    onClick={() =>
                      run(() => anularPedidoProveedor(id!, idEmpresa), 'Pedido anulado')
                    }
                  >
                    Anular
                  </Button>
                )}
                <Button
                  color="secondary"
                  outline
                  onClick={() => navigate('/financiero/facturas-proveedor/listado')}
                >
                  Ir a facturas proveedor
                </Button>
              </div>
            </>
          )}
        </CardBody>
      </Card>

      <Modal isOpen={modalRec} toggle={() => setModalRec(false)}>
        <ModalHeader toggle={() => setModalRec(false)}>Recepción desde pedido</ModalHeader>
        <ModalBody>
          <FormGroup>
            <Label>Almacén (requerido para productos)</Label>
            <Input
              type="select"
              value={idAlmacen}
              onChange={(e) => setIdAlmacen(e.target.value)}
            >
              <option value="">Seleccione…</option>
              {almacenes.map((a: any) => (
                <option key={a.id_almacen} value={a.id_almacen}>
                  {a.almacen_ref || a.nombre} — {a.nombre}
                </option>
              ))}
            </Input>
          </FormGroup>
          {lineas.map((l: any) => {
            const pend = Number(l.cantidad) - Number(l.cantidad_recibida || 0);
            if (pend <= 0) return null;
            return (
              <FormGroup key={l.id_pedido_proveedor_linea}>
                <Label>
                  {l.descripcion} (pend. {pend})
                </Label>
                <Input
                  type="number"
                  step="0.001"
                  max={pend}
                  value={cantRecibir[l.id_pedido_proveedor_linea] ?? 0}
                  onChange={(e) =>
                    setCantRecibir((p) => ({
                      ...p,
                      [l.id_pedido_proveedor_linea]: Number(e.target.value) || 0,
                    }))
                  }
                />
              </FormGroup>
            );
          })}
        </ModalBody>
        <ModalFooter>
          <Button color="secondary" onClick={() => setModalRec(false)}>
            Cancelar
          </Button>
          <Button color="primary" disabled={busy} onClick={confirmarRecepcion}>
            Confirmar recepción
          </Button>
        </ModalFooter>
      </Modal>
    </Container>
  );
};

export default DetallePedidoProveedor;
