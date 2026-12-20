import React from 'react';
import { gql, useQuery } from '@apollo/client';
import { Alert, Card, CardBody, CardTitle, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';

const Q = gql`
  query MargenesMensuales($id_empresa: String!) {
    margenesMensuales(id_empresa: $id_empresa) {
      periodo
      ventas
      compras
      margen
    }
  }
`;

const Margenes: React.FC = () => {
  const { idEmpresa } = useConfigEmpresaScope();
  const { data, loading, error } = useQuery(Q, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const filas = data?.margenesMensuales || [];

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">Márgenes</CardTitle>
        <p className="text-muted">
          Ventas validadas a clientes menos compras validadas a proveedores, por mes.
        </p>
        {error && <Alert color="danger">{error.message}</Alert>}
        {loading ? (
          <Spinner size="sm" />
        ) : (
          <Table responsive hover size="sm">
            <thead>
              <tr>
                <th>Periodo</th>
                <th className="text-end">Ventas</th>
                <th className="text-end">Compras</th>
                <th className="text-end">Margen</th>
              </tr>
            </thead>
            <tbody>
              {filas.map((f: any) => (
                <tr key={f.periodo}>
                  <td>{f.periodo}</td>
                  <td className="text-end">{Number(f.ventas).toFixed(2)}</td>
                  <td className="text-end">{Number(f.compras).toFixed(2)}</td>
                  <td className="text-end">{Number(f.margen).toFixed(2)}</td>
                </tr>
              ))}
              {!filas.length && (
                <tr>
                  <td colSpan={4} className="text-muted">
                    No hay facturas validadas para calcular márgenes.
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

export default Margenes;
