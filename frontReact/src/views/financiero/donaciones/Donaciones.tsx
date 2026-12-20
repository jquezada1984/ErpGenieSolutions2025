import React, { useState } from 'react';
import { gql, useQuery } from '@apollo/client';
import { Alert, Button, Card, CardBody, CardTitle, Form, FormGroup, Input, Label, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { crearDonacion, validarDonacion } from '../../../_apis_/financiero';
import TerceroPicker from '../comun/TerceroPicker';

const Q = gql`
  query DonacionesEmpresa($id_empresa: String!) {
    donacionesEmpresa(id_empresa: $id_empresa) {
      id_donacion
      fecha
      monto
      concepto
      estado
      tercero_nombre
    }
  }
`;

function hoy() {
  return new Date().toISOString().slice(0, 10);
}

const Donaciones: React.FC = () => {
  const { idEmpresa } = useConfigEmpresaScope();
  const { data, loading, error, refetch } = useQuery(Q, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const [idTercero, setIdTercero] = useState('');
  const [fecha, setFecha] = useState(hoy());
  const [monto, setMonto] = useState('');
  const [concepto, setConcepto] = useState('');
  const [aviso, setAviso] = useState<string | null>(null);
  const [errorForm, setErrorForm] = useState<string | null>(null);

  const guardar = async (e: React.FormEvent) => {
    e.preventDefault();
    setAviso(null);
    setErrorForm(null);
    try {
      await crearDonacion({ id_tercero: idTercero, fecha, monto: Number(monto), concepto });
      setMonto('');
      setConcepto('');
      setAviso('Donación registrada en borrador.');
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo guardar.');
    }
  };

  const validar = async (id: string) => {
    setErrorForm(null);
    try {
      await validarDonacion(id);
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo validar.');
    }
  };

  const filas = data?.donacionesEmpresa || [];

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">Donaciones</CardTitle>
        {error && <Alert color="danger">{error.message}</Alert>}
        {aviso && <Alert color="success">{aviso}</Alert>}
        {errorForm && <Alert color="danger">{errorForm}</Alert>}
        <Form onSubmit={guardar} className="row g-2 mb-4">
          <div className="col-md-4">
            <Label>Donante (cliente)</Label>
            <TerceroPicker idEmpresa={idEmpresa} rol="cliente" value={idTercero} onChange={setIdTercero} />
          </div>
          <div className="col-md-2">
            <FormGroup>
              <Label>Fecha</Label>
              <Input type="date" value={fecha} onChange={(e) => setFecha(e.target.value)} required />
            </FormGroup>
          </div>
          <div className="col-md-2">
            <FormGroup>
              <Label>Monto</Label>
              <Input type="number" min="0.01" step="0.01" value={monto} onChange={(e) => setMonto(e.target.value)} required />
            </FormGroup>
          </div>
          <div className="col-md-3">
            <FormGroup>
              <Label>Concepto</Label>
              <Input value={concepto} onChange={(e) => setConcepto(e.target.value)} />
            </FormGroup>
          </div>
          <div className="col-md-1 d-flex align-items-end">
            <Button color="primary" disabled={!idTercero}>
              Guardar
            </Button>
          </div>
        </Form>
        {loading ? (
          <Spinner size="sm" />
        ) : (
          <Table responsive hover size="sm">
            <thead>
              <tr>
                <th>Fecha</th>
                <th>Donante</th>
                <th>Concepto</th>
                <th>Estado</th>
                <th className="text-end">Monto</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {filas.map((f: any) => (
                <tr key={f.id_donacion}>
                  <td>{f.fecha}</td>
                  <td>{f.tercero_nombre}</td>
                  <td>{f.concepto || '—'}</td>
                  <td>{f.estado}</td>
                  <td className="text-end">{Number(f.monto).toFixed(2)}</td>
                  <td>
                    {f.estado === 'BORRADOR' && (
                      <Button size="sm" color="success" outline onClick={() => validar(f.id_donacion)}>
                        Validar
                      </Button>
                    )}
                  </td>
                </tr>
              ))}
              {!filas.length && (
                <tr>
                  <td colSpan={6} className="text-muted">
                    Sin donaciones.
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

export default Donaciones;
