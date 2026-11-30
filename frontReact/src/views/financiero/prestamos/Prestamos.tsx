import React, { useState } from 'react';
import { gql, useQuery } from '@apollo/client';
import { Alert, Button, Card, CardBody, CardTitle, Form, Input, Label, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { cancelarPrestamo, crearPrestamo } from '../../../_apis_/financiero';
import TerceroPicker from '../comun/TerceroPicker';

const Q = gql`
  query PrestamosEmpresa($id_empresa: String!) {
    prestamosEmpresa(id_empresa: $id_empresa) {
      id_prestamo
      numero
      tipo
      capital
      tasa_anual
      plazo_meses
      cuota_mensual
      saldo
      fecha_inicio
      estado
      tercero_nombre
    }
  }
`;

const Prestamos: React.FC = () => {
  const { idEmpresa } = useConfigEmpresaScope();
  const { data, loading, error, refetch } = useQuery(Q, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const [tipo, setTipo] = useState('OTORGADO');
  const [idTercero, setIdTercero] = useState('');
  const [capital, setCapital] = useState('');
  const [tasa, setTasa] = useState('0');
  const [plazo, setPlazo] = useState('12');
  const [fecha, setFecha] = useState(new Date().toISOString().slice(0, 10));
  const [aviso, setAviso] = useState<string | null>(null);
  const [errorForm, setErrorForm] = useState<string | null>(null);

  const guardar = async (e: React.FormEvent) => {
    e.preventDefault();
    setAviso(null);
    setErrorForm(null);
    try {
      await crearPrestamo({
        tipo,
        id_tercero: idTercero,
        capital: Number(capital),
        tasa_anual: Number(tasa),
        plazo_meses: Number(plazo),
        fecha_inicio: fecha,
      });
      setCapital('');
      setAviso('Préstamo creado. La cuota mensual se calcula en el servidor.');
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo guardar.');
    }
  };

  const cancelar = async (id: string) => {
    setErrorForm(null);
    try {
      await cancelarPrestamo(id);
      refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo cancelar.');
    }
  };

  const filas = data?.prestamosEmpresa || [];

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">Préstamos</CardTitle>
        {error && <Alert color="danger">{error.message}</Alert>}
        {aviso && <Alert color="success">{aviso}</Alert>}
        {errorForm && <Alert color="danger">{errorForm}</Alert>}
        <Form onSubmit={guardar} className="row g-2 mb-4">
          <div className="col-md-2">
            <Label>Tipo</Label>
            <Input type="select" value={tipo} onChange={(e) => setTipo(e.target.value)}>
              <option value="OTORGADO">Otorgado</option>
              <option value="RECIBIDO">Recibido</option>
            </Input>
          </div>
          <div className="col-md-3">
            <Label>{tipo === 'OTORGADO' ? 'Cliente' : 'Proveedor'}</Label>
            <TerceroPicker
              idEmpresa={idEmpresa}
              rol={tipo === 'OTORGADO' ? 'cliente' : 'proveedor'}
              value={idTercero}
              onChange={setIdTercero}
            />
          </div>
          <div className="col-md-2">
            <Label>Capital</Label>
            <Input type="number" min="0.01" step="0.01" value={capital} onChange={(e) => setCapital(e.target.value)} required />
          </div>
          <div className="col-md-1">
            <Label>Tasa %</Label>
            <Input type="number" min="0" step="0.01" value={tasa} onChange={(e) => setTasa(e.target.value)} />
          </div>
          <div className="col-md-1">
            <Label>Meses</Label>
            <Input type="number" min="1" value={plazo} onChange={(e) => setPlazo(e.target.value)} required />
          </div>
          <div className="col-md-2">
            <Label>Inicio</Label>
            <Input type="date" value={fecha} onChange={(e) => setFecha(e.target.value)} required />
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
                <th>Tipo</th>
                <th>Tercero</th>
                <th>Inicio</th>
                <th className="text-end">Capital</th>
                <th className="text-end">Cuota</th>
                <th className="text-end">Saldo</th>
                <th>Estado</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {filas.map((f: any) => (
                <tr key={f.id_prestamo}>
                  <td>{f.numero}</td>
                  <td>{f.tipo}</td>
                  <td>{f.tercero_nombre}</td>
                  <td>{f.fecha_inicio}</td>
                  <td className="text-end">{Number(f.capital).toFixed(2)}</td>
                  <td className="text-end">{Number(f.cuota_mensual).toFixed(2)}</td>
                  <td className="text-end">{Number(f.saldo).toFixed(2)}</td>
                  <td>{f.estado}</td>
                  <td>
                    {f.estado === 'ACTIVO' && (
                      <Button size="sm" color="warning" outline onClick={() => cancelar(f.id_prestamo)}>
                        Cancelar
                      </Button>
                    )}
                  </td>
                </tr>
              ))}
              {!filas.length && (
                <tr>
                  <td colSpan={9} className="text-muted">
                    Sin préstamos.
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

export default Prestamos;
