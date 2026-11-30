import React, { useCallback, useEffect, useMemo, useState } from 'react';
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
  Row,
} from 'reactstrap';
import { gql, useLazyQuery } from '@apollo/client';
import { useNavigate } from 'react-router-dom';
import ReactTable from 'react-table';
import 'react-table/react-table.css';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';

const LISTADO = gql`
  query PedidosProveedorListado($id_empresa: ID!, $estado_pedido: String) {
    pedidosProveedor(id_empresa: $id_empresa, estado_pedido: $estado_pedido) {
      id_pedido_proveedor
      numero
      id_tercero
      fecha_pedido
      fecha_entrega_prevista
      estado_pedido
      subtotal
      total
    }
  }
`;

const badgeColor = (estado: string) => {
  switch (String(estado || '').toUpperCase()) {
    case 'BORRADOR':
      return 'secondary';
    case 'PEDIDO':
      return 'primary';
    case 'RECIBIDO_PARCIAL':
      return 'warning';
    case 'RECIBIDO':
      return 'success';
    case 'ANULADO':
      return 'danger';
    default:
      return 'light';
  }
};

const PedidosProveedor: React.FC = () => {
  const navigate = useNavigate();
  const scope = useConfigEmpresaScope();
  const { idEmpresa, ready } = scope;
  const [filtroEstado, setFiltroEstado] = useState('');

  const [load, { data, loading, error }] = useLazyQuery(LISTADO, {
    fetchPolicy: 'network-only',
  });

  const refresh = useCallback(() => {
    if (!idEmpresa) return;
    load({
      variables: {
        id_empresa: idEmpresa,
        estado_pedido: filtroEstado || null,
      },
    });
  }, [idEmpresa, filtroEstado, load]);

  useEffect(() => {
    if (ready) refresh();
  }, [ready, refresh]);

  const rows = data?.pedidosProveedor || [];

  const columns = useMemo(
    () => [
      {
        Header: 'Número',
        accessor: 'numero',
        Cell: ({ original }: any) => (
          <Button
            color="link"
            className="p-0"
            onClick={() => navigate(`/comercial/pedidos-proveedor/${original.id_pedido_proveedor}`)}
          >
            {original.numero}
          </Button>
        ),
      },
      {
        Header: 'Fecha',
        accessor: 'fecha_pedido',
        Cell: ({ value }: any) => (value ? String(value).slice(0, 10) : '—'),
      },
      {
        Header: 'Entrega',
        accessor: 'fecha_entrega_prevista',
        Cell: ({ value }: any) => (value ? String(value).slice(0, 10) : '—'),
      },
      {
        Header: 'Total',
        accessor: 'total',
        className: 'text-end',
        Cell: ({ value }: any) => Number(value || 0).toFixed(2),
      },
      {
        Header: 'Estado',
        accessor: 'estado_pedido',
        Cell: ({ value }: any) => <Badge color={badgeColor(value)}>{value}</Badge>,
      },
    ],
    [navigate],
  );

  return (
    <Container fluid className="py-3">
      <Card>
        <CardBody>
          <div className="d-flex justify-content-between align-items-center mb-3">
            <CardTitle tag="h4" className="mb-0">
              Pedidos a proveedor
            </CardTitle>
            <Button
              color="primary"
              disabled={!idEmpresa}
              onClick={() => navigate('/comercial/pedidos-proveedor/nuevo')}
            >
              Nuevo pedido
            </Button>
          </div>

          <ConfigEmpresaBar
            scope={scope}
            hideWhenEmpresa
            emptyMessage="Seleccione una empresa para listar pedidos."
          />

          {idEmpresa && (
            <Row className="mb-3">
              <Col md={3}>
                <FormGroup>
                  <Label>Estado</Label>
                  <Input
                    type="select"
                    value={filtroEstado}
                    onChange={(e) => setFiltroEstado(e.target.value)}
                  >
                    <option value="">Todos</option>
                    <option value="BORRADOR">Borrador</option>
                    <option value="PEDIDO">Pedido</option>
                    <option value="RECIBIDO_PARCIAL">Recibido parcialmente</option>
                    <option value="RECIBIDO">Recibido</option>
                    <option value="ANULADO">Anulado</option>
                  </Input>
                </FormGroup>
              </Col>
            </Row>
          )}

          {error && (
            <Alert color="danger" fade={false}>
              {error.message}
            </Alert>
          )}

          {idEmpresa && (
            <ReactTable
              data={rows}
              columns={columns}
              loading={loading}
              defaultPageSize={10}
              className="-striped -highlight"
              noDataText="Sin pedidos"
            />
          )}
        </CardBody>
      </Card>
    </Container>
  );
};

export default PedidosProveedor;
