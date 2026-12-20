import React, { useEffect, useState } from 'react';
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
import { gql, useLazyQuery, useQuery } from '@apollo/client';
import { useNavigate } from 'react-router-dom';
import useJwtPayload from '../../hooks/useJwtPayload';
import SelectEmpresa from '../../components/SelectEmpresa';
import { agregarPagoRemesa, crearRemesa } from '../../_apis_/bancoCaja';

const GET_EMPRESAS = gql`
  query GetEmpresasNuevaRemesa {
    empresas {
      id_empresa
      nombre
      ruc
      estado
    }
  }
`;

const GET_CUENTAS = gql`
  query GetCuentasRemesa($id_empresa: ID) {
    cuentasBancarias(id_empresa: $id_empresa) {
      id_cuenta_bancaria
      referencia
      etiqueta_cuenta
      numero_cuenta
      banco { nombre }
    }
  }
`;

const GET_COBROS = gql`
  query CobrosRemesa($id_empresa: String!) {
    cobrosCliente(id_empresa: $id_empresa, limit: 200, estado: "VALIDADA") {
      items {
        id_pago
        numero_pago
        fecha_pago
        monto
        estado
        concepto
      }
    }
  }
`;

const labelCuenta = (c: any) => {
  const ref = c?.referencia || c?.etiqueta_cuenta || c?.numero_cuenta || '—';
  const banco = c?.banco?.nombre ? ` (${c.banco.nombre})` : '';
  return `${ref}${banco}`;
};

const NuevaRemesa: React.FC = () => {
  const navigate = useNavigate();
  const payload = useJwtPayload();
  const scope = payload?.scope_acceso || 'EMPRESA';
  const [selectedIdEmpresa, setSelectedIdEmpresa] = useState('');
  const idEmpresa =
    scope === 'GLOBAL' ? selectedIdEmpresa : payload?.id_empresa || '';

  const [idCuenta, setIdCuenta] = useState('');
  const [fecha, setFecha] = useState(new Date().toISOString().slice(0, 10));
  const [selectedPagos, setSelectedPagos] = useState<Record<string, boolean>>({});
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const { data: empresasData } = useQuery(GET_EMPRESAS, {
    skip: scope !== 'GLOBAL',
  });
  const [loadCuentas, { data: cuentasData }] = useLazyQuery(GET_CUENTAS, {
    fetchPolicy: 'network-only',
  });
  const [loadCobros, { data: cobrosData, loading: loadingCobros }] = useLazyQuery(
    GET_COBROS,
    { fetchPolicy: 'network-only' },
  );

  useEffect(() => {
    if (!idEmpresa) return;
    loadCuentas({ variables: { id_empresa: idEmpresa } });
    loadCobros({ variables: { id_empresa: idEmpresa } });
  }, [idEmpresa, loadCuentas, loadCobros]);

  const cobros = cobrosData?.cobrosCliente?.items || [];

  const guardar = async () => {
    setError(null);
    if (!idEmpresa || !idCuenta) {
      setError('Seleccione empresa y cuenta bancaria.');
      return;
    }
    const ids = Object.keys(selectedPagos).filter((k) => selectedPagos[k]);
    if (!ids.length) {
      setError('Seleccione al menos un cobro.');
      return;
    }
    setSaving(true);
    try {
      const created = await crearRemesa({
        id_empresa: idEmpresa,
        id_cuenta_bancaria: idCuenta,
        fecha,
      });
      const idRemesa =
        created?.data?.id_remesa || created?.id_remesa || created?.data?.id;
      if (!idRemesa) throw new Error('No se obtuvo id de remesa');
      for (const idPago of ids) {
        await agregarPagoRemesa(idRemesa, { id_pago: idPago });
      }
      navigate('/banco-cajas/remesas');
    } catch (e: any) {
      setError(e?.response?.data?.error || e?.message || 'Error al crear remesa');
    } finally {
      setSaving(false);
    }
  };

  return (
    <Container fluid className="py-3">
      <Card>
        <CardBody>
          <CardTitle tag="h4">Nueva remesa de cobros</CardTitle>
          {scope === 'GLOBAL' && (
            <FormGroup className="mb-3" style={{ maxWidth: 420 }}>
              <Label>Empresa</Label>
              <SelectEmpresa
                value={selectedIdEmpresa}
                onChange={(v) => setSelectedIdEmpresa(v || '')}
                empresas={(empresasData?.empresas || []).filter((e: any) => e.estado)}
              />
            </FormGroup>
          )}
          {!idEmpresa && (
            <Alert color="info">Seleccione una empresa para continuar.</Alert>
          )}
          {error && <Alert color="danger">{error}</Alert>}

          {idEmpresa && (
            <>
              <Row className="g-3 mb-3">
                <Col md={6}>
                  <FormGroup>
                    <Label>Cuenta destino</Label>
                    <Input
                      type="select"
                      value={idCuenta}
                      onChange={(e) => setIdCuenta(e.target.value)}
                    >
                      <option value="">Seleccione…</option>
                      {(cuentasData?.cuentasBancarias || []).map((c: any) => (
                        <option key={c.id_cuenta_bancaria} value={c.id_cuenta_bancaria}>
                          {labelCuenta(c)}
                        </option>
                      ))}
                    </Input>
                  </FormGroup>
                </Col>
                <Col md={3}>
                  <FormGroup>
                    <Label>Fecha</Label>
                    <Input
                      type="date"
                      value={fecha}
                      onChange={(e) => setFecha(e.target.value)}
                    />
                  </FormGroup>
                </Col>
              </Row>

              <h5 className="mt-2">Cobros validados</h5>
              <Table responsive bordered size="sm">
                <thead>
                  <tr>
                    <th />
                    <th>Número</th>
                    <th>Fecha</th>
                    <th>Concepto</th>
                    <th className="text-end">Monto</th>
                  </tr>
                </thead>
                <tbody>
                  {cobros.map((p: any) => (
                    <tr key={p.id_pago}>
                      <td>
                        <Input
                          type="checkbox"
                          checked={!!selectedPagos[p.id_pago]}
                          onChange={(e) =>
                            setSelectedPagos((prev) => ({
                              ...prev,
                              [p.id_pago]: e.target.checked,
                            }))
                          }
                        />
                      </td>
                      <td>{p.numero_pago}</td>
                      <td>{p.fecha_pago}</td>
                      <td>{p.concepto || '—'}</td>
                      <td className="text-end">{Number(p.monto).toFixed(2)}</td>
                    </tr>
                  ))}
                  {!loadingCobros && cobros.length === 0 && (
                    <tr>
                      <td colSpan={5} className="text-center text-muted">
                        No hay cobros validados disponibles
                      </td>
                    </tr>
                  )}
                </tbody>
              </Table>

              <div className="d-flex gap-2">
                <Button color="primary" disabled={saving} onClick={guardar}>
                  Guardar remesa
                </Button>
                <Button color="secondary" outline onClick={() => navigate('/banco-cajas/remesas')}>
                  Cancelar
                </Button>
              </div>
            </>
          )}
        </CardBody>
      </Card>
    </Container>
  );
};

export default NuevaRemesa;
