import React, { useMemo, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { gql, useQuery } from '@apollo/client';
import {
  Alert,
  Button,
  Card,
  CardBody,
  CardTitle,
  Form,
  Input,
  Label,
  Spinner,
  Table,
} from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { crearNotaDocumento } from '../../../_apis_/financiero';

type Clase = 'FACTURA' | 'CREDITO' | 'DEBITO';

const META: Record<string, { clase: Clase; titulo: string; detalle: string }> = {
  '/financiero/reportes/notas-credito': {
    clase: 'CREDITO',
    titulo: 'Notas de crédito',
    detalle: 'Notas tipo crédito y facturas de abono o rectificativas.',
  },
  '/financiero/reportes/notas-debito': {
    clase: 'DEBITO',
    titulo: 'Notas de débito',
    detalle: 'Notas que aumentan el valor de una factura ya emitida.',
  },
};

const Q = gql`
  query ReporteDocumentosFin($id_empresa: String!, $clase: String!) {
    reporteDocumentosFin(id_empresa: $id_empresa, clase: $clase) {
      id
      numero
      fecha
      tercero_nombre
      tipo
      estado
      total
      referencia
    }
  }
`;

const FACTURAS_CLIENTE = gql`
  query FacturasClienteNota($id_empresa: String!) {
    facturasCliente(id_empresa: $id_empresa, estado: "VALIDADA", limit: 100) {
      items {
        id_factura
        numero_factura
        tercero_nombre
        total_factura
      }
    }
  }
`;

const FACTURAS_PROVEEDOR = gql`
  query FacturasProveedorNota($id_empresa: String!) {
    facturasProveedor(id_empresa: $id_empresa, estado: "VALIDADA", limit: 100) {
      items {
        id_factura
        numero_factura
        tercero_nombre
        total_factura
      }
    }
  }
`;

const ReporteDocumentos: React.FC = () => {
  const { pathname } = useLocation();
  const meta = META[pathname] || {
    clase: 'FACTURA' as Clase,
    titulo: 'Facturas',
    detalle: 'Facturas estándar y de anticipo. Las plantillas, abonos y rectificativas van en notas de crédito.',
  };
  const { idEmpresa } = useConfigEmpresaScope();
  const { data, loading, error, refetch } = useQuery(Q, {
    variables: { id_empresa: idEmpresa, clase: meta.clase },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const [lado, setLado] = useState<'cliente' | 'proveedor'>('cliente');
  const qFac = useQuery(lado === 'cliente' ? FACTURAS_CLIENTE : FACTURAS_PROVEEDOR, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa || meta.clase === 'FACTURA',
    fetchPolicy: 'network-only',
  });
  const facturas =
    (lado === 'cliente' ? qFac.data?.facturasCliente?.items : qFac.data?.facturasProveedor?.items) || [];
  const [idFactura, setIdFactura] = useState('');
  const [fecha, setFecha] = useState(new Date().toISOString().slice(0, 10));
  const [motivo, setMotivo] = useState('');
  const [total, setTotal] = useState('');
  const [aviso, setAviso] = useState<string | null>(null);
  const [errorForm, setErrorForm] = useState<string | null>(null);

  const filas = data?.reporteDocumentosFin || [];
  const suma = useMemo(
    () => filas.reduce((acc: number, f: { total?: string }) => acc + Number(f.total || 0), 0),
    [filas],
  );

  const guardar = async (e: React.FormEvent) => {
    e.preventDefault();
    setAviso(null);
    setErrorForm(null);
    try {
      await crearNotaDocumento({
        tipo: meta.clase,
        id_factura: idFactura,
        fecha,
        motivo,
        total: Number(total),
      });
      setMotivo('');
      setTotal('');
      setAviso('Nota registrada.');
      refetch();
    } catch (err: unknown) {
      const e2 = err as { response?: { data?: { error?: string } }; message?: string };
      setErrorForm(e2.response?.data?.error || e2.message || 'No se pudo guardar.');
    }
  };

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">{meta.titulo}</CardTitle>
        <p className="text-muted">{meta.detalle}</p>
        {error && <Alert color="danger">{error.message}</Alert>}
        {aviso && <Alert color="success">{aviso}</Alert>}
        {errorForm && <Alert color="danger">{errorForm}</Alert>}

        {meta.clase !== 'FACTURA' && (
          <Form onSubmit={guardar} className="row g-2 mb-4">
            <div className="col-md-2">
              <Label>Origen</Label>
              <Input type="select" value={lado} onChange={(e) => setLado(e.target.value as 'cliente' | 'proveedor')}>
                <option value="cliente">Factura cliente</option>
                <option value="proveedor">Factura proveedor</option>
              </Input>
            </div>
            <div className="col-md-3">
              <Label>Factura validada</Label>
              <Input type="select" value={idFactura} onChange={(e) => setIdFactura(e.target.value)} required>
                <option value="">Seleccione…</option>
                {facturas.map((f: { id_factura: string; numero_factura?: string; tercero_nombre?: string }) => (
                  <option key={f.id_factura} value={f.id_factura}>
                    {(f.numero_factura || f.id_factura.slice(0, 8)) + ' · ' + (f.tercero_nombre || '')}
                  </option>
                ))}
              </Input>
            </div>
            <div className="col-md-2">
              <Label>Fecha</Label>
              <Input type="date" value={fecha} onChange={(e) => setFecha(e.target.value)} required />
            </div>
            <div className="col-md-2">
              <Label>Total</Label>
              <Input type="number" min="0.01" step="0.01" value={total} onChange={(e) => setTotal(e.target.value)} required />
            </div>
            <div className="col-md-2">
              <Label>Motivo</Label>
              <Input value={motivo} onChange={(e) => setMotivo(e.target.value)} required />
            </div>
            <div className="col-md-1 d-flex align-items-end">
              <Button color="primary" disabled={!idFactura}>
                Crear
              </Button>
            </div>
          </Form>
        )}

        {loading ? (
          <Spinner size="sm" />
        ) : (
          <Table responsive hover size="sm">
            <thead>
              <tr>
                <th>Fecha</th>
                <th>Número</th>
                <th>Tercero</th>
                <th>Tipo</th>
                <th>Estado</th>
                <th>Factura</th>
                <th className="text-end">Total</th>
              </tr>
            </thead>
            <tbody>
              {filas.map((f: { id: string; fecha: string; numero?: string; tercero_nombre?: string; tipo: string; estado: string; referencia?: string; total: string }) => (
                <tr key={f.id}>
                  <td>{String(f.fecha).slice(0, 10)}</td>
                  <td>{f.numero || '—'}</td>
                  <td>{f.tercero_nombre || '—'}</td>
                  <td>{f.tipo}</td>
                  <td>{f.estado}</td>
                  <td>{f.referencia || '—'}</td>
                  <td className="text-end">{Number(f.total).toFixed(2)}</td>
                </tr>
              ))}
              <tr className="fw-semibold">
                <td colSpan={6}>Total ({filas.length})</td>
                <td className="text-end">{suma.toFixed(2)}</td>
              </tr>
            </tbody>
          </Table>
        )}
      </CardBody>
    </Card>
  );
};

export default ReporteDocumentos;
