import React from 'react';
import { gql, useQuery } from '@apollo/client';
import { Alert, Card, CardBody, CardTitle, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';

const Q = gql`
  query EstadisticasFacturas($id_empresa: String!, $es_cliente: Boolean!) {
    estadisticasFacturas(id_empresa: $id_empresa, es_cliente: $es_cliente) {
      periodo
      estado
      cantidad
      total
      impuestos
    }
  }
`;

const EstadisticasFactura: React.FC<{ lado: 'cliente' | 'proveedor' }> = ({ lado }) => {
  const { idEmpresa } = useConfigEmpresaScope();
  const esCliente = lado === 'cliente';
  const { data, loading, error } = useQuery(Q, {
    variables: { id_empresa: idEmpresa, es_cliente: esCliente },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const filas = data?.estadisticasFacturas || [];
  const totales = filas.reduce(
    (acc: { n: number; total: number; imp: number }, f: any) => ({
      n: acc.n + Number(f.cantidad || 0),
      total: acc.total + Number(f.total || 0),
      imp: acc.imp + Number(f.impuestos || 0),
    }),
    { n: 0, total: 0, imp: 0 },
  );

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <CardTitle tag="h4">Estadísticas de facturas {esCliente ? 'cliente' : 'proveedor'}</CardTitle>
        <p className="text-muted">Agrupado por mes y estado. Las plantillas no entran en el cálculo.</p>
        {error && <Alert color="danger">{error.message}</Alert>}
        {loading ? (
          <Spinner size="sm" />
        ) : (
          <Table responsive hover size="sm">
            <thead>
              <tr>
                <th>Periodo</th>
                <th>Estado</th>
                <th className="text-end">Cantidad</th>
                <th className="text-end">Impuestos</th>
                <th className="text-end">Total</th>
              </tr>
            </thead>
            <tbody>
              {filas.map((f: any) => (
                <tr key={`${f.periodo}-${f.estado}`}>
                  <td>{f.periodo}</td>
                  <td>{f.estado}</td>
                  <td className="text-end">{f.cantidad}</td>
                  <td className="text-end">{Number(f.impuestos).toFixed(2)}</td>
                  <td className="text-end">{Number(f.total).toFixed(2)}</td>
                </tr>
              ))}
              <tr className="fw-semibold">
                <td colSpan={2}>Total</td>
                <td className="text-end">{totales.n}</td>
                <td className="text-end">{totales.imp.toFixed(2)}</td>
                <td className="text-end">{totales.total.toFixed(2)}</td>
              </tr>
            </tbody>
          </Table>
        )}
      </CardBody>
    </Card>
  );
};

export default EstadisticasFactura;
