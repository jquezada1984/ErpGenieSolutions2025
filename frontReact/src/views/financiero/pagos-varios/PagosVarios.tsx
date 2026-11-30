import React, { useState } from 'react';
import { gql, useQuery } from '@apollo/client';
import { Alert, Button, Card, CardBody, CardTitle, Form, Input, Label, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { crearPagoVario, validarPagoVario } from '../../../_apis_/financiero';
import TerceroPicker from '../comun/TerceroPicker';

const Q = gql`
  query PagosVariosEmpresa($id_empresa: String!) {
    pagosVariosEmpresa(id_empresa: $id_empresa) {
      id_pago_vario
      numero
      tipo
      fecha
      monto
      concepto
      estado
      tercero_nombre
    }
  }
`;

const PagosVarios: React.FC = () => {
  const { idEmpresa } = useConfigEmpresaScope();
  const { data, loading, error, refetch } = useQuery(Q, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const [tipo, setTipo] = useState('EGRESO');
  const [idTercero, setIdTercero] = useState('');
  const [fecha, setFecha] = useState(new Date().toISOString().slice(0, 10));
  const [monto, setMonto] = useState('');
  const [concepto, setConcepto] = useState('');
  const [aviso, setAviso] = useState<string | null>(null);
  const [errorForm, setErrorForm] = useState<string | null>(null);

  const guardar = async (e: React.FormEvent) => {
    e.preventDefault();
    setAviso(null);
    setErrorForm(null);
    try {
      await crearPagoVario({
        tipo,
        id_tercero: idTercero || null,
        fecha,
        monto: Number(monto),
        concepto,
      });
      setMonto('');
      setConcepto('');
      setAviso('Pago vario en borrador.');
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo guardar.');
    }
  };

  const validar = async (id: string) => {
    setErrorForm(null);
    try {
      await validarPagoVario(id);
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo validar.');
    }
  };

  const filas = data?.pagosVariosEmpresa || [];

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">Pagos varios</CardTitle>
        <p className="text-muted">Movimientos que no aplican a una factura. El tercero es opcional.</p>
        {error && <Alert color="danger">{error.message}</Alert>}
        {aviso && <Alert color="success">{aviso}</Alert>}
        {errorForm && <Alert color="danger">{errorForm}</Alert>}
        <Form onSubmit={guardar} className="row g-2 mb-4">
          <div className="col-md-2">
            <Label>Tipo</Label>
            <Input type="select" value={tipo} onChange={(e) => setTipo(e.target.value)}>
              <option value="INGRESO">Ingreso</option>
              <option value="EGRESO">Egreso</option>
            </Input>
          </div>
          <div className="col-md-3">
            <Label>Tercero (opcional)</Label>
            <TerceroPicker
              idEmpresa={idEmpresa}
              rol={tipo === 'INGRESO' ? 'cliente' : 'proveedor'}
              value={idTercero}
              onChange={setIdTercero}
            />
          </div>
          <div className="col-md-2">
            <Label>Fecha</Label>
            <Input type="date" value={fecha} onChange={(e) => setFecha(e.target.value)} required />
          </div>
          <div className="col-md-2">
            <Label>Monto</Label>
            <Input type="number" min="0.01" step="0.01" value={monto} onChange={(e) => setMonto(e.target.value)} required />
          </div>
          <div className="col-md-2">
            <Label>Concepto</Label>
            <Input value={concepto} onChange={(e) => setConcepto(e.target.value)} />
          </div>
          <div className="col-md-1 d-flex align-items-end">
            <Button color="primary">Guardar</Button>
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
                <th>Tipo</th>
                <th>Tercero</th>
                <th>Concepto</th>
                <th>Estado</th>
                <th className="text-end">Monto</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {filas.map((f: any) => (
                <tr key={f.id_pago_vario}>
                  <td>{f.numero}</td>
                  <td>{f.fecha}</td>
                  <td>{f.tipo}</td>
                  <td>{f.tercero_nombre || '—'}</td>
                  <td>{f.concepto || '—'}</td>
                  <td>{f.estado}</td>
                  <td className="text-end">{Number(f.monto).toFixed(2)}</td>
                  <td>
                    {f.estado === 'BORRADOR' && (
                      <Button size="sm" color="success" outline onClick={() => validar(f.id_pago_vario)}>
                        Validar
                      </Button>
                    )}
                  </td>
                </tr>
              ))}
              {!filas.length && (
                <tr>
                  <td colSpan={8} className="text-muted">
                    Sin pagos varios.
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

export default PagosVarios;
