import React, { useMemo, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { gql, useQuery } from '@apollo/client';
import { Alert, Button, Card, CardBody, CardTitle, Form, Input, Label, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { crearImpuestoEspecial } from '../../../_apis_/financiero';

const TITULOS: Record<string, { codigo: string; titulo: string }> = {
  '/financiero/impuestos/sociales-fiscales': { codigo: 'SOCIAL', titulo: 'Impuestos sociales y fiscales' },
  '/financiero/impuestos/igst': { codigo: 'IGST', titulo: 'IGST' },
  '/financiero/impuestos/cgst': { codigo: 'CGST', titulo: 'CGST' },
  '/financiero/impuestos/sgst': { codigo: 'SGST', titulo: 'SGST' },
};

const Q = gql`
  query ImpuestosEspeciales($id_empresa: String!, $codigo: String!) {
    impuestosEspeciales(id_empresa: $id_empresa, codigo: $codigo) {
      id_impuesto_especial
      periodo
      base
      tasa
      monto
      estado
    }
  }
`;

const ImpuestoEspecial: React.FC = () => {
  const { pathname } = useLocation();
  const meta = TITULOS[pathname] || TITULOS['/financiero/impuestos/sociales-fiscales'];
  const { idEmpresa } = useConfigEmpresaScope();
  const { data, loading, error, refetch } = useQuery(Q, {
    variables: { id_empresa: idEmpresa, codigo: meta.codigo },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const periodoDefault = useMemo(() => new Date().toISOString().slice(0, 7), []);
  const [periodo, setPeriodo] = useState(periodoDefault);
  const [base, setBase] = useState('');
  const [tasa, setTasa] = useState('');
  const [aviso, setAviso] = useState<string | null>(null);
  const [errorForm, setErrorForm] = useState<string | null>(null);
  const monto = (Number(base) * Number(tasa)) / 100;

  const guardar = async (e: React.FormEvent) => {
    e.preventDefault();
    setAviso(null);
    setErrorForm(null);
    try {
      await crearImpuestoEspecial({
        codigo: meta.codigo,
        periodo,
        base: Number(base),
        tasa: Number(tasa),
      });
      setBase('');
      setAviso('Periodo registrado.');
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo guardar.');
    }
  };

  const filas = data?.impuestosEspeciales || [];

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">{meta.titulo}</CardTitle>
        <p className="text-muted">Un registro por empresa, código y periodo (YYYY-MM). El monto es base × tasa.</p>
        {error && <Alert color="danger">{error.message}</Alert>}
        {aviso && <Alert color="success">{aviso}</Alert>}
        {errorForm && <Alert color="danger">{errorForm}</Alert>}
        <Form onSubmit={guardar} className="row g-2 mb-4">
          <div className="col-md-2">
            <Label>Periodo</Label>
            <Input type="month" value={periodo} onChange={(e) => setPeriodo(e.target.value)} required />
          </div>
          <div className="col-md-2">
            <Label>Base</Label>
            <Input type="number" min="0" step="0.01" value={base} onChange={(e) => setBase(e.target.value)} required />
          </div>
          <div className="col-md-2">
            <Label>Tasa %</Label>
            <Input type="number" min="0" step="0.01" value={tasa} onChange={(e) => setTasa(e.target.value)} required />
          </div>
          <div className="col-md-2">
            <Label>Monto</Label>
            <Input readOnly value={Number.isFinite(monto) ? monto.toFixed(2) : '0.00'} />
          </div>
          <div className="col-md-2 d-flex align-items-end">
            <Button color="primary">Registrar</Button>
          </div>
        </Form>
        {loading ? (
          <Spinner size="sm" />
        ) : (
          <Table responsive hover size="sm">
            <thead>
              <tr>
                <th>Periodo</th>
                <th className="text-end">Base</th>
                <th className="text-end">Tasa %</th>
                <th className="text-end">Monto</th>
                <th>Estado</th>
              </tr>
            </thead>
            <tbody>
              {filas.map((f: any) => (
                <tr key={f.id_impuesto_especial}>
                  <td>{f.periodo}</td>
                  <td className="text-end">{Number(f.base).toFixed(2)}</td>
                  <td className="text-end">{Number(f.tasa).toFixed(2)}</td>
                  <td className="text-end">{Number(f.monto).toFixed(2)}</td>
                  <td>{f.estado}</td>
                </tr>
              ))}
              {!filas.length && (
                <tr>
                  <td colSpan={5} className="text-muted">
                    Sin registros de este impuesto.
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

export default ImpuestoEspecial;
