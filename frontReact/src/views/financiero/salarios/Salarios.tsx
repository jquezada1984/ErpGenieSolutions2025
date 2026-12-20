import React, { useMemo, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { gql, useQuery } from '@apollo/client';
import { Alert, Button, Card, CardBody, CardTitle, Form, Input, Label, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { crearNomina, validarNomina } from '../../../_apis_/financiero';

const EMPLEADOS = gql`
  query EmpleadosNomina($id_empresa: String!) {
    empleadosNomina(id_empresa: $id_empresa) {
      id_usuario
      nombre_completo
      salario
      puesto_trabajo
    }
  }
`;

const NOMINAS = gql`
  query NominasSalario($id_empresa: String!) {
    nominasSalario(id_empresa: $id_empresa) {
      id_nomina
      empleado_nombre
      periodo
      monto_bruto
      monto_neto
      fecha_pago
      estado
    }
  }
`;

const Salarios: React.FC = () => {
  const { pathname } = useLocation();
  const modo = pathname.endsWith('/estadisticas')
    ? 'estadisticas'
    : pathname.endsWith('/pagos')
      ? 'pagos'
      : pathname.endsWith('/nuevo')
        ? 'nuevo'
        : 'listado';
  const { idEmpresa } = useConfigEmpresaScope();
  const qEmp = useQuery(EMPLEADOS, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa || modo === 'estadisticas',
    fetchPolicy: 'network-only',
  });
  const qNom = useQuery(NOMINAS, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const empleados = qEmp.data?.empleadosNomina || [];
  const nominas = qNom.data?.nominasSalario || [];
  const [idUsuario, setIdUsuario] = useState('');
  const [periodo, setPeriodo] = useState(new Date().toISOString().slice(0, 7));
  const [bruto, setBruto] = useState('');
  const [neto, setNeto] = useState('');
  const [aviso, setAviso] = useState<string | null>(null);
  const [errorForm, setErrorForm] = useState<string | null>(null);

  const alElegir = (id: string) => {
    setIdUsuario(id);
    const emp = empleados.find((e: any) => e.id_usuario === id);
    if (emp?.salario != null) {
      setBruto(String(emp.salario));
      setNeto(String(emp.salario));
    }
  };

  const guardar = async (e: React.FormEvent) => {
    e.preventDefault();
    setAviso(null);
    setErrorForm(null);
    try {
      await crearNomina({
        id_usuario: idUsuario,
        periodo,
        monto_bruto: Number(bruto),
        monto_neto: Number(neto),
      });
      setAviso('Nómina en borrador.');
      qNom.refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo guardar.');
    }
  };

  const validar = async (id: string) => {
    setErrorForm(null);
    try {
      await validarNomina(id);
      qNom.refetch();
    } catch (err: any) {
      setErrorForm(err?.response?.data?.error || err?.message || 'No se pudo validar.');
    }
  };

  const stats = useMemo(() => {
    const map = new Map<string, { n: number; bruto: number; neto: number }>();
    nominas
      .filter((n: any) => n.estado === 'VALIDADA')
      .forEach((n: any) => {
        const prev = map.get(n.periodo) || { n: 0, bruto: 0, neto: 0 };
        prev.n += 1;
        prev.bruto += Number(n.monto_bruto || 0);
        prev.neto += Number(n.monto_neto || 0);
        map.set(n.periodo, prev);
      });
    return Array.from(map.entries()).sort((a, b) => b[0].localeCompare(a[0]));
  }, [nominas]);

  const titulo =
    modo === 'nuevo'
      ? 'Nuevo salario'
      : modo === 'pagos'
        ? 'Pagos de salarios'
        : modo === 'estadisticas'
          ? 'Estadísticas de salarios'
          : 'Listado de empleados';

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">{titulo}</CardTitle>
        {(qEmp.error || qNom.error) && (
          <Alert color="danger">{qEmp.error?.message || qNom.error?.message}</Alert>
        )}
        {aviso && <Alert color="success">{aviso}</Alert>}
        {errorForm && <Alert color="danger">{errorForm}</Alert>}

        {modo === 'listado' &&
          (qEmp.loading ? (
            <Spinner size="sm" />
          ) : (
            <Table responsive hover size="sm">
              <thead>
                <tr>
                  <th>Empleado</th>
                  <th>Puesto</th>
                  <th className="text-end">Salario de ficha</th>
                </tr>
              </thead>
              <tbody>
                {empleados.map((e: any) => (
                  <tr key={e.id_usuario}>
                    <td>{e.nombre_completo || '—'}</td>
                    <td>{e.puesto_trabajo || '—'}</td>
                    <td className="text-end">{e.salario != null ? Number(e.salario).toFixed(2) : '—'}</td>
                  </tr>
                ))}
                {!empleados.length && (
                  <tr>
                    <td colSpan={3} className="text-muted">
                      No hay usuarios marcados como empleado en esta empresa.
                    </td>
                  </tr>
                )}
              </tbody>
            </Table>
          ))}

        {modo === 'nuevo' && (
          <Form onSubmit={guardar} className="row g-2">
            <div className="col-md-4">
              <Label>Empleado</Label>
              <Input type="select" value={idUsuario} onChange={(e) => alElegir(e.target.value)} required>
                <option value="">Seleccione…</option>
                {empleados.map((e: any) => (
                  <option key={e.id_usuario} value={e.id_usuario}>
                    {e.nombre_completo || e.id_usuario}
                  </option>
                ))}
              </Input>
            </div>
            <div className="col-md-2">
              <Label>Periodo</Label>
              <Input type="month" value={periodo} onChange={(e) => setPeriodo(e.target.value)} required />
            </div>
            <div className="col-md-2">
              <Label>Bruto</Label>
              <Input type="number" min="0.01" step="0.01" value={bruto} onChange={(e) => setBruto(e.target.value)} required />
            </div>
            <div className="col-md-2">
              <Label>Neto</Label>
              <Input type="number" min="0.01" step="0.01" value={neto} onChange={(e) => setNeto(e.target.value)} required />
            </div>
            <div className="col-md-2 d-flex align-items-end">
              <Button color="primary" disabled={!idUsuario}>
                Crear borrador
              </Button>
            </div>
          </Form>
        )}

        {modo === 'pagos' &&
          (qNom.loading ? (
            <Spinner size="sm" />
          ) : (
            <Table responsive hover size="sm">
              <thead>
                <tr>
                  <th>Periodo</th>
                  <th>Empleado</th>
                  <th className="text-end">Bruto</th>
                  <th className="text-end">Neto</th>
                  <th>Estado</th>
                  <th>Pago</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {nominas.map((n: any) => (
                  <tr key={n.id_nomina}>
                    <td>{n.periodo}</td>
                    <td>{n.empleado_nombre}</td>
                    <td className="text-end">{Number(n.monto_bruto).toFixed(2)}</td>
                    <td className="text-end">{Number(n.monto_neto).toFixed(2)}</td>
                    <td>{n.estado}</td>
                    <td>{n.fecha_pago || '—'}</td>
                    <td>
                      {n.estado === 'BORRADOR' && (
                        <Button size="sm" color="success" outline onClick={() => validar(n.id_nomina)}>
                          Validar pago
                        </Button>
                      )}
                    </td>
                  </tr>
                ))}
                {!nominas.length && (
                  <tr>
                    <td colSpan={7} className="text-muted">
                      Sin nóminas.
                    </td>
                  </tr>
                )}
              </tbody>
            </Table>
          ))}

        {modo === 'estadisticas' && (
          <Table responsive hover size="sm">
            <thead>
              <tr>
                <th>Periodo</th>
                <th className="text-end">Pagos validados</th>
                <th className="text-end">Bruto</th>
                <th className="text-end">Neto</th>
              </tr>
            </thead>
            <tbody>
              {stats.map(([periodoKey, v]) => (
                <tr key={periodoKey}>
                  <td>{periodoKey}</td>
                  <td className="text-end">{v.n}</td>
                  <td className="text-end">{v.bruto.toFixed(2)}</td>
                  <td className="text-end">{v.neto.toFixed(2)}</td>
                </tr>
              ))}
              {!stats.length && (
                <tr>
                  <td colSpan={4} className="text-muted">
                    Aún no hay salarios validados.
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

export default Salarios;
