import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { gql, useApolloClient, useQuery } from '@apollo/client';
import { Alert, Badge, Button, Card, CardBody, CardTitle, Spinner, Table } from 'reactstrap';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { crearFacturaCliente, crearFacturaProveedor } from '../../../_apis_/financiero';

type Lado = 'cliente' | 'proveedor';

const LISTA_CLIENTE = gql`
  query PlantillasCliente($id_empresa: String!) {
    facturasCliente(id_empresa: $id_empresa, tipo_factura: "plantilla", limit: 200) {
      items {
        id_factura
        numero_factura
        fecha_factura
        estado
        total_factura
        tercero_nombre
        id_tercero
      }
    }
  }
`;

const LISTA_PROVEEDOR = gql`
  query PlantillasProveedor($id_empresa: String!) {
    facturasProveedor(id_empresa: $id_empresa, tipo_factura: "plantilla", limit: 200) {
      items {
        id_factura
        numero_factura
        fecha_factura
        estado
        total_factura
        tercero_nombre
        id_tercero
      }
    }
  }
`;

const DETALLE_CLIENTE = gql`
  query DetallePlantillaCliente($id_factura: String!, $id_empresa: String!) {
    facturaCliente(id_factura: $id_factura, id_empresa: $id_empresa) {
      id_tercero
      nota_publica
      lineas {
        id_item
        descripcion
        cantidad
        precio_unitario
        descuento_porcentaje
      }
    }
  }
`;

const DETALLE_PROVEEDOR = gql`
  query DetallePlantillaProveedor($id_factura: String!, $id_empresa: String!) {
    facturaProveedor(id_factura: $id_factura, id_empresa: $id_empresa) {
      id_tercero
      nota_publica
      lineas {
        id_item
        descripcion
        cantidad
        precio_unitario
        descuento_porcentaje
      }
    }
  }
`;

const PlantillasFactura: React.FC<{ lado: Lado }> = ({ lado }) => {
  const { idEmpresa } = useConfigEmpresaScope();
  const client = useApolloClient();
  const [aviso, setAviso] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState<string | null>(null);
  const esCliente = lado === 'cliente';
  const { data, loading, error: qError, refetch } = useQuery(esCliente ? LISTA_CLIENTE : LISTA_PROVEEDOR, {
    variables: { id_empresa: idEmpresa },
    skip: !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const items = (esCliente ? data?.facturasCliente?.items : data?.facturasProveedor?.items) || [];
  const alta = esCliente
    ? '/financiero/facturas-clientes/nueva?tipo=plantilla'
    : '/financiero/facturas-proveedor/nueva?tipo=plantilla';

  const generar = async (id: string) => {
    if (!idEmpresa) return;
    setAviso(null);
    setError(null);
    setOcupado(id);
    try {
      const { data: det } = await client.query({
        query: esCliente ? DETALLE_CLIENTE : DETALLE_PROVEEDOR,
        variables: { id_factura: id, id_empresa: idEmpresa },
        fetchPolicy: 'network-only',
      });
      const factura = esCliente ? det?.facturaCliente : det?.facturaProveedor;
      const lineas = (factura?.lineas || []).map((l: any, i: number) => ({
        id_item: l.id_item || null,
        descripcion: l.descripcion,
        cantidad: Number(l.cantidad),
        precio_unitario: Number(l.precio_unitario),
        descuento_porcentaje: Number(l.descuento_porcentaje || 0),
        orden: i + 1,
      }));
      if (!factura?.id_tercero || !lineas.length) {
        setError('La plantilla no tiene tercero o líneas para copiar.');
        return;
      }
      const body = {
        id_tercero: factura.id_tercero,
        tipo_factura: 'estandar',
        fecha_factura: new Date().toISOString().slice(0, 10),
        nota_publica: factura.nota_publica || undefined,
        lineas,
      };
      const creada = esCliente ? await crearFacturaCliente(body) : await crearFacturaProveedor(body);
      const nuevoId = (creada as { id_factura?: string })?.id_factura;
      setAviso(nuevoId ? `Borrador creado (${nuevoId}).` : 'Borrador creado.');
      refetch();
    } catch (e: any) {
      setError(e?.response?.data?.error || e?.message || 'No se pudo generar la factura.');
    } finally {
      setOcupado(null);
    }
  };

  return (
    <Card>
      <CardBody>
        <ConfigEmpresaBar hideWhenEmpresa emptyMessage="Seleccione una empresa." />
        <div className="d-flex justify-content-between align-items-center mb-3">
          <CardTitle tag="h4" className="mb-0">
            Plantillas de factura {esCliente ? 'cliente' : 'proveedor'}
          </CardTitle>
          <Button color="primary" tag={Link} to={alta}>
            Nueva plantilla
          </Button>
        </div>
        {aviso && <Alert color="success">{aviso}</Alert>}
        {error && <Alert color="danger">{error}</Alert>}
        {qError && <Alert color="danger">{qError.message}</Alert>}
        {loading ? (
          <Spinner size="sm" />
        ) : (
          <Table responsive hover size="sm">
            <thead>
              <tr>
                <th>Fecha</th>
                <th>{esCliente ? 'Cliente' : 'Proveedor'}</th>
                <th>Número</th>
                <th>Estado</th>
                <th className="text-end">Total</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {items.map((f: any) => (
                <tr key={f.id_factura}>
                  <td>{f.fecha_factura}</td>
                  <td>{f.tercero_nombre || '—'}</td>
                  <td>{f.numero_factura || '—'}</td>
                  <td>
                    <Badge color="secondary">{f.estado}</Badge>
                  </td>
                  <td className="text-end">{Number(f.total_factura || 0).toFixed(2)}</td>
                  <td className="text-end">
                    <Button
                      size="sm"
                      color="success"
                      outline
                      disabled={ocupado === f.id_factura}
                      onClick={() => generar(f.id_factura)}
                    >
                      Generar factura
                    </Button>
                  </td>
                </tr>
              ))}
              {!items.length && (
                <tr>
                  <td colSpan={6} className="text-muted">
                    No hay plantillas. Cree una con tipo «Plantilla de factura».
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

export default PlantillasFactura;
