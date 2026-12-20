import React, { useState } from 'react';
import { gql, useQuery } from '@apollo/client';
import { Alert, Button, Card, CardBody, CardTitle, Form, Input, Label, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { crearFacturaCliente, crearPedidoFacturable, facturarPedido } from '../../../_apis_/financiero';
import TerceroPicker from '../comun/TerceroPicker';

const Q = gql`
  query PedidosFacturables($id_empresa: String!) {
    pedidosFacturables(id_empresa: $id_empresa) {
      id_pedido
      numero
      fecha
      descripcion
      total
      estado
      id_tercero
      tercero_nombre
      id_factura
    }
  }
`;

const PedidosFacturables: React.FC = () => {
  const { idEmpresa } = useConfigEmpresaScope();
  const { data, loading, error, refetch } = useQuery(Q, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const [idTercero, setIdTercero] = useState('');
  const [fecha, setFecha] = useState(new Date().toISOString().slice(0, 10));
  const [descripcion, setDescripcion] = useState('');
  const [total, setTotal] = useState('');
  const [aviso, setAviso] = useState<string | null>(null);
  const [errorForm, setErrorForm] = useState<string | null>(null);

  const guardar = async (e: React.FormEvent) => {
    e.preventDefault();
    setAviso(null);
    setErrorForm(null);
    try {
      await crearPedidoFacturable({
        id_tercero: idTercero,
        fecha,
        descripcion,
        total: Number(total),
      });
      setDescripcion('');
      setTotal('');
      setAviso('Pedido creado.');
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo guardar.');
    }
  };

  const facturar = async (pedido: any) => {
    setErrorForm(null);
    setAviso(null);
    try {
      const creada = (await crearFacturaCliente({
        id_tercero: pedido.id_tercero,
        tipo_factura: 'estandar',
        fecha_factura: new Date().toISOString().slice(0, 10),
        origen: pedido.numero,
        lineas: [
          {
            descripcion: pedido.descripcion,
            cantidad: 1,
            precio_unitario: Number(pedido.total),
            orden: 1,
          },
        ],
      })) as { id_factura?: string };
      if (!creada?.id_factura) throw new Error('La factura no devolvió identificador.');
      await facturarPedido(pedido.id_pedido, { id_factura: creada.id_factura });
      setAviso(`Pedido ${pedido.numero} facturado en borrador.`);
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo facturar.');
    }
  };

  const filas = data?.pedidosFacturables || [];

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">Pedidos facturables</CardTitle>
        <p className="text-muted">Al facturar se crea un borrador de factura cliente con una línea por el total.</p>
        {error && <Alert color="danger">{error.message}</Alert>}
        {aviso && <Alert color="success">{aviso}</Alert>}
        {errorForm && <Alert color="danger">{errorForm}</Alert>}
        <Form onSubmit={guardar} className="row g-2 mb-4">
          <div className="col-md-3">
            <Label>Cliente</Label>
            <TerceroPicker idEmpresa={idEmpresa} rol="cliente" value={idTercero} onChange={setIdTercero} />
          </div>
          <div className="col-md-2">
            <Label>Fecha</Label>
            <Input type="date" value={fecha} onChange={(e) => setFecha(e.target.value)} required />
          </div>
          <div className="col-md-4">
            <Label>Descripción</Label>
            <Input value={descripcion} onChange={(e) => setDescripcion(e.target.value)} required />
          </div>
          <div className="col-md-2">
            <Label>Total</Label>
            <Input type="number" min="0.01" step="0.01" value={total} onChange={(e) => setTotal(e.target.value)} required />
          </div>
          <div className="col-md-1 d-flex align-items-end">
            <Button color="primary" disabled={!idTercero}>
              Crear
            </Button>
          </div>
        </Form>
        {loading ? (
          <Spinner size="sm" />
        ) : (
          <Table responsive hover size="sm">
            <thead>
              <tr>
                <th>Número</th>
                <th>Fecha</th>
                <th>Cliente</th>
                <th>Descripción</th>
                <th>Estado</th>
                <th className="text-end">Total</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {filas.map((f: any) => (
                <tr key={f.id_pedido}>
                  <td>{f.numero}</td>
                  <td>{f.fecha}</td>
                  <td>{f.tercero_nombre}</td>
                  <td>{f.descripcion}</td>
                  <td>{f.estado}</td>
                  <td className="text-end">{Number(f.total).toFixed(2)}</td>
                  <td>
                    {f.estado === 'BORRADOR' && (
                      <Button size="sm" color="success" outline onClick={() => facturar(f)}>
                        Facturar
                      </Button>
                    )}
                  </td>
                </tr>
              ))}
              {!filas.length && (
                <tr>
                  <td colSpan={7} className="text-muted">
                    Sin pedidos.
                  </td>
                </tr>
              )}
            </tbody>
          </Table>
        )}
      </CardBody>
    </Card>
  );
};

export default PedidosFacturables;
