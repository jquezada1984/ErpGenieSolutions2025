import React from 'react';
import { Alert } from 'reactstrap';
import { gql, useQuery } from '@apollo/client';
import DashboardModulo, { DashboardAtajos, DashboardKpis } from './DashboardModulo';
import { useConfigEmpresaScope } from '../../hooks/useConfigEmpresaScope';

const Q_PEDIDOS = gql`
  query DashboardComercialPedidos($id_empresa: ID!) {
    pedidosProveedor(id_empresa: $id_empresa) {
      id_pedido_proveedor
      estado_pedido
      total
    }
  }
`;

/** Área Comercial: atajos reales a pedidos proveedor (MVP compra). */
const DashboardComercial: React.FC = () => {
  const { idEmpresa, ready } = useConfigEmpresaScope();
  const q = useQuery(Q_PEDIDOS, {
    variables: { id_empresa: idEmpresa },
    skip: !ready,
    fetchPolicy: 'network-only',
  });

  const pedidos = q.data?.pedidosProveedor || [];
  const borrador = pedidos.filter((p: any) => p.estado_pedido === 'BORRADOR').length;
  const abiertos = pedidos.filter((p: any) =>
    ['PEDIDO', 'RECIBIDO_PARCIAL'].includes(p.estado_pedido),
  ).length;

  return (
    <DashboardModulo
      titulo="Área Comercial"
      subtitulo="Pedidos a proveedor y accesos de compra."
    >
      {q.error && (
        <Alert color="danger" fade={false}>
          {q.error.message}
        </Alert>
      )}
      <DashboardKpis
        loading={q.loading}
        items={[
          {
            label: 'Pedidos',
            value: pedidos.length,
            to: '/comercial/pedidos-proveedor',
          },
          {
            label: 'Borradores',
            value: borrador,
            to: '/comercial/pedidos-proveedor',
          },
          {
            label: 'Por recibir',
            value: abiertos,
            to: '/comercial/pedidos-proveedor',
            tone: abiertos ? 'warning' : 'default',
          },
        ]}
      />
      <DashboardAtajos
        links={[
          {
            label: 'Nuevo pedido proveedor',
            to: '/comercial/pedidos-proveedor/nuevo',
            icon: 'bi bi-plus-circle',
          },
          {
            label: 'Listado pedidos',
            to: '/comercial/pedidos-proveedor',
            icon: 'bi bi-cart-check',
          },
          {
            label: 'Facturas proveedor',
            to: '/financiero/facturas-proveedor/listado',
            icon: 'bi bi-receipt',
          },
          { label: 'Terceros', to: '/terceros', icon: 'bi bi-people' },
        ]}
      />
    </DashboardModulo>
  );
};

export default DashboardComercial;
