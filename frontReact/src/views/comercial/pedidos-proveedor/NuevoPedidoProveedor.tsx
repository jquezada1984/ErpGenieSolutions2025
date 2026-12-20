import React, { useMemo, useState } from 'react';
import {
  Alert,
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
  Table,
} from 'reactstrap';
import { gql, useQuery } from '@apollo/client';
import { useNavigate } from 'react-router-dom';
import ConfigEmpresaBar from '../../../components/ConfigEmpresaBar';
import SearchableSelect from '../../../components/SearchableSelect';
import { useConfigEmpresaScope } from '../../../hooks/useConfigEmpresaScope';
import { crearPedidoProveedor, extractApiError } from '../../../_apis_/comercial';

const GET_TERCEROS = gql`
  query ProveedoresPedidoNuevo($id_empresa: ID) {
    terceros(id_empresa: $id_empresa) {
      id_tercero
      nombre
      codigo
    }
  }
`;

const GET_ITEMS = gql`
  query ItemsPedidoNuevo($id_empresa: ID) {
    itemsListado(id_empresa: $id_empresa) {
      id_item
      producto_ref
      etiqueta
      precio_compra
      tipoItem {
        codigo
      }
    }
  }
`;

type Linea = {
  id_item: string;
  descripcion: string;
  cantidad: number;
  precio_unitario: number;
};

const today = () => new Date().toISOString().slice(0, 10);

const NuevoPedidoProveedor: React.FC = () => {
  const navigate = useNavigate();
  const scope = useConfigEmpresaScope();
  const { idEmpresa, ready } = scope;

  const [idTercero, setIdTercero] = useState('');
  const [fechaPedido, setFechaPedido] = useState(today());
  const [fechaEntrega, setFechaEntrega] = useState('');
  const [notaInterna, setNotaInterna] = useState('');
  const [lineas, setLineas] = useState<Linea[]>([
    { id_item: '', descripcion: '', cantidad: 1, precio_unitario: 0 },
  ]);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const tercerosQ = useQuery(GET_TERCEROS, {
    variables: { id_empresa: idEmpresa },
    skip: !ready || !idEmpresa,
    fetchPolicy: 'network-only',
  });
  const itemsQ = useQuery(GET_ITEMS, {
    variables: { id_empresa: idEmpresa },
    skip: !ready || !idEmpresa,
    fetchPolicy: 'network-only',
  });

  const terceroOpts = useMemo(
    () =>
      (tercerosQ.data?.terceros || []).map((t: any) => ({
        value: t.id_tercero,
        label: `${t.codigo || ''} ${t.nombre}`.trim(),
      })),
    [tercerosQ.data],
  );

  const itemOpts = useMemo(
    () =>
      (itemsQ.data?.itemsListado || []).map((i: any) => ({
        value: i.id_item,
        label: `${i.producto_ref || ''} — ${i.etiqueta} (${i.tipoItem?.codigo || '?'})`.trim(),
        raw: i,
      })),
    [itemsQ.data],
  );

  const subtotal = lineas.reduce(
    (acc, l) => acc + Number(l.cantidad || 0) * Number(l.precio_unitario || 0),
    0,
  );

  const updateLinea = (idx: number, patch: Partial<Linea>) => {
    setLineas((prev) => prev.map((l, i) => (i === idx ? { ...l, ...patch } : l)));
  };

  const onSelectItem = (idx: number, idItem: string) => {
    const found = itemOpts.find((o: any) => o.value === idItem);
    const raw = found?.raw;
    updateLinea(idx, {
      id_item: idItem,
      descripcion: raw?.etiqueta || '',
      precio_unitario: Number(raw?.precio_compra || 0),
    });
  };

  const onSubmit = async () => {
    setError(null);
    if (!idEmpresa) {
      setError('Seleccione empresa');
      return;
    }
    if (!idTercero) {
      setError('Seleccione proveedor');
      return;
    }
    const validLines = lineas.filter((l) => l.descripcion.trim() && Number(l.cantidad) > 0);
    if (!validLines.length) {
      setError('Agregue al menos una línea');
      return;
    }
    setSaving(true);
    try {
      const res = await crearPedidoProveedor(
        {
          id_empresa: idEmpresa,
          id_tercero: idTercero,
          fecha_pedido: fechaPedido,
          fecha_entrega_prevista: fechaEntrega || null,
          nota_interna: notaInterna || null,
          lineas: validLines.map((l, i) => ({
            id_item: l.id_item || null,
            descripcion: l.descripcion,
            cantidad: Number(l.cantidad),
            precio_unitario: Number(l.precio_unitario),
            orden: i + 1,
          })),
        },
        idEmpresa,
      );
      const id = res?.data?.id_pedido_proveedor;
      if (id) navigate(`/comercial/pedidos-proveedor/${id}`);
      else navigate('/comercial/pedidos-proveedor');
    } catch (e: any) {
      setError(extractApiError(e));
    } finally {
      setSaving(false);
    }
  };

  return (
    <Container fluid className="py-3">
      <Card>
        <CardBody>
          <CardTitle tag="h4">Nuevo pedido a proveedor</CardTitle>

          <ConfigEmpresaBar
            scope={scope}
            hideWhenEmpresa
            emptyMessage="Seleccione una empresa…"
          />

          {error && (
            <Alert color="danger" fade={false}>
              {error}
            </Alert>
          )}

          {idEmpresa && (
            <>
              <Row>
                <Col md={4}>
                  <FormGroup>
                    <Label>Proveedor</Label>
                    <SearchableSelect
                      options={terceroOpts}
                      value={idTercero}
                      onChange={(v) => setIdTercero(typeof v === 'string' ? v : '')}
                      placeholder="Seleccionar tercero"
                    />
                  </FormGroup>
                </Col>
                <Col md={3}>
                  <FormGroup>
                    <Label>Fecha pedido</Label>
                    <Input
                      type="date"
                      value={fechaPedido}
                      onChange={(e) => setFechaPedido(e.target.value)}
                    />
                  </FormGroup>
                </Col>
                <Col md={3}>
                  <FormGroup>
                    <Label>Entrega prevista</Label>
                    <Input
                      type="date"
                      value={fechaEntrega}
                      onChange={(e) => setFechaEntrega(e.target.value)}
                    />
                  </FormGroup>
                </Col>
              </Row>

              <FormGroup>
                <Label>Nota interna</Label>
                <Input
                  type="textarea"
                  rows={2}
                  value={notaInterna}
                  onChange={(e) => setNotaInterna(e.target.value)}
                />
              </FormGroup>

              <div className="d-flex justify-content-between align-items-center mb-2">
                <strong>Líneas</strong>
                <Button
                  size="sm"
                  color="secondary"
                  onClick={() =>
                    setLineas((p) => [
                      ...p,
                      { id_item: '', descripcion: '', cantidad: 1, precio_unitario: 0 },
                    ])
                  }
                >
                  + Línea
                </Button>
              </div>

              <Table size="sm" bordered responsive>
                <thead>
                  <tr>
                    <th style={{ minWidth: 220 }}>Ítem</th>
                    <th>Descripción</th>
                    <th style={{ width: 90 }}>Cant.</th>
                    <th style={{ width: 110 }}>P.U.</th>
                    <th style={{ width: 60 }} />
                  </tr>
                </thead>
                <tbody>
                  {lineas.map((l, idx) => (
                    <tr key={idx}>
                      <td>
                        <SearchableSelect
                          options={itemOpts}
                          value={l.id_item}
                          onChange={(v) => onSelectItem(idx, typeof v === 'string' ? v : '')}
                          placeholder="Producto / servicio"
                        />
                      </td>
                      <td>
                        <Input
                          value={l.descripcion}
                          onChange={(e) => updateLinea(idx, { descripcion: e.target.value })}
                        />
                      </td>
                      <td>
                        <Input
                          type="number"
                          step="0.001"
                          value={l.cantidad}
                          onChange={(e) =>
                            updateLinea(idx, { cantidad: Number(e.target.value) || 0 })
                          }
                        />
                      </td>
                      <td>
                        <Input
                          type="number"
                          step="0.0001"
                          value={l.precio_unitario}
                          onChange={(e) =>
                            updateLinea(idx, { precio_unitario: Number(e.target.value) || 0 })
                          }
                        />
                      </td>
                      <td>
                        <Button
                          size="sm"
                          color="link"
                          className="text-danger"
                          disabled={lineas.length <= 1}
                          onClick={() => setLineas((p) => p.filter((_, i) => i !== idx))}
                        >
                          ×
                        </Button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </Table>

              <div className="text-end mb-3">
                Subtotal: <strong>{subtotal.toFixed(2)}</strong>
              </div>

              <div className="d-flex gap-2 justify-content-end">
                <Button color="secondary" onClick={() => navigate('/comercial/pedidos-proveedor')}>
                  Anular
                </Button>
                <Button color="primary" disabled={saving} onClick={onSubmit}>
                  {saving ? 'Guardando…' : 'Crear borrador'}
                </Button>
              </div>
            </>
          )}
        </CardBody>
      </Card>
    </Container>
  );
};

export default NuevoPedidoProveedor;
