import React, { useEffect, useMemo, useState } from 'react';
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
  Table,
} from 'reactstrap';
import { gql, useLazyQuery, useQuery } from '@apollo/client';
import useJwtPayload from '../../hooks/useJwtPayload';
import SelectEmpresa from '../../components/SelectEmpresa';
import { conciliarBancaria, reabrirConciliacion } from '../../_apis_/bancoCaja';

const GET_EMPRESAS = gql`
  query GetEmpresasConciliacion {
    empresas {
      id_empresa
      nombre
      ruc
      estado
    }
  }
`;

const GET_CUENTAS = gql`
  query GetCuentasConc($id_empresa: ID) {
    cuentasBancarias(id_empresa: $id_empresa) {
      id_cuenta_bancaria
      referencia
      etiqueta_cuenta
      numero_cuenta
      banco { nombre }
    }
  }
`;

const GET_PERIODOS = gql`
  query GetPeriodosConc($id_empresa: String!) {
    periodosContables(id_empresa: $id_empresa) {
      id_periodo_contable
      anio
      mes
      fecha_inicio
      fecha_fin
      estado
    }
  }
`;

const GET_MOVIMIENTOS = gql`
  query MovConc(
    $id_empresa: ID!
    $id_cuenta_bancaria: ID!
    $fecha_inicio: String!
    $fecha_fin: String!
  ) {
    movimientosParaConciliacion(
      id_empresa: $id_empresa
      id_cuenta_bancaria: $id_cuenta_bancaria
      fecha_inicio: $fecha_inicio
      fecha_fin: $fecha_fin
    ) {
      id_movimiento_bancario
      fecha_movimiento
      concepto
      numero_documento
      tipo_movimiento
      monto
      conciliado
      id_conciliacion_bancaria
    }
  }
`;

const GET_CONC = gql`
  query ConcActual(
    $id_empresa: ID!
    $id_cuenta_bancaria: ID!
    $id_periodo_contable: ID!
  ) {
    conciliacionBancaria(
      id_empresa: $id_empresa
      id_cuenta_bancaria: $id_cuenta_bancaria
      id_periodo_contable: $id_periodo_contable
    ) {
      id_conciliacion_bancaria
      saldo_libro
      saldo_banco
      diferencia
      estado
      fecha_conciliacion
    }
  }
`;

const labelCuenta = (c: any) => {
  const ref = c?.referencia || c?.etiqueta_cuenta || c?.numero_cuenta || '—';
  const banco = c?.banco?.nombre ? ` (${c.banco.nombre})` : '';
  return `${ref}${banco}`;
};

const ConciliacionBancariaPage: React.FC = () => {
  const payload = useJwtPayload();
  const scope = payload?.scope_acceso || 'EMPRESA';
  const [selectedIdEmpresa, setSelectedIdEmpresa] = useState('');
  const idEmpresa =
    scope === 'GLOBAL' ? selectedIdEmpresa : payload?.id_empresa || '';

  const [idCuenta, setIdCuenta] = useState('');
  const [idPeriodo, setIdPeriodo] = useState('');
  const [saldoBanco, setSaldoBanco] = useState('');
  const [selected, setSelected] = useState<Record<string, boolean>>({});
  const [error, setError] = useState<string | null>(null);
  const [okMsg, setOkMsg] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const { data: empresasData } = useQuery(GET_EMPRESAS, {
    skip: scope !== 'GLOBAL',
  });
  const [loadCuentas, { data: cuentasData }] = useLazyQuery(GET_CUENTAS, {
    fetchPolicy: 'network-only',
  });
  const [loadPeriodos, { data: periodosData }] = useLazyQuery(GET_PERIODOS, {
    fetchPolicy: 'network-only',
  });
  const [loadMovs, { data: movsData, loading: loadingMovs }] = useLazyQuery(
    GET_MOVIMIENTOS,
    { fetchPolicy: 'network-only' },
  );
  const [loadConc, { data: concData }] = useLazyQuery(GET_CONC, {
    fetchPolicy: 'network-only',
  });

  useEffect(() => {
    if (!idEmpresa) return;
    loadCuentas({ variables: { id_empresa: idEmpresa } });
    loadPeriodos({ variables: { id_empresa: idEmpresa } });
  }, [idEmpresa, loadCuentas, loadPeriodos]);

  const periodo = useMemo(
    () =>
      (periodosData?.periodosContables || []).find(
        (p: any) => p.id_periodo_contable === idPeriodo,
      ),
    [periodosData, idPeriodo],
  );

  useEffect(() => {
    if (!idEmpresa || !idCuenta || !periodo) return;
    loadMovs({
      variables: {
        id_empresa: idEmpresa,
        id_cuenta_bancaria: idCuenta,
        fecha_inicio: periodo.fecha_inicio,
        fecha_fin: periodo.fecha_fin,
      },
    });
    loadConc({
      variables: {
        id_empresa: idEmpresa,
        id_cuenta_bancaria: idCuenta,
        id_periodo_contable: idPeriodo,
      },
    });
  }, [idEmpresa, idCuenta, periodo, idPeriodo, loadMovs, loadConc]);

  useEffect(() => {
    const movs = movsData?.movimientosParaConciliacion || [];
    const next: Record<string, boolean> = {};
    movs.forEach((m: any) => {
      next[m.id_movimiento_bancario] = !!m.conciliado;
    });
    setSelected(next);
    const conc = concData?.conciliacionBancaria;
    if (conc?.saldo_banco != null) {
      setSaldoBanco(String(conc.saldo_banco));
    }
  }, [movsData, concData]);

  const saldoLibroCalc = useMemo(() => {
    const movs = movsData?.movimientosParaConciliacion || [];
    return movs.reduce((acc: number, m: any) => {
      if (!selected[m.id_movimiento_bancario]) return acc;
      const tipo = String(m.tipo_movimiento || '').toUpperCase();
      const monto = Number(m.monto || 0);
      if (['EGRESO', 'RETIRO', 'CARGO', 'DEBITO'].includes(tipo)) return acc - monto;
      return acc + monto;
    }, 0);
  }, [movsData, selected]);

  const diferencia = Number(saldoBanco || 0) - saldoLibroCalc;

  const guardar = async () => {
    setError(null);
    setOkMsg(null);
    if (!idEmpresa || !idCuenta || !idPeriodo) {
      setError('Seleccione empresa, cuenta y periodo.');
      return;
    }
    setSaving(true);
    try {
      const ids = Object.keys(selected).filter((k) => selected[k]);
      const res = await conciliarBancaria({
        id_empresa: idEmpresa,
        id_cuenta_bancaria: idCuenta,
        id_periodo_contable: idPeriodo,
        saldo_banco: Number(saldoBanco || 0),
        ids_movimientos: ids,
      });
      setOkMsg(
        `Conciliación ${res?.data?.estado || 'guardada'}. Diferencia: ${
          res?.data?.diferencia ?? diferencia
        }`,
      );
      loadConc({
        variables: {
          id_empresa: idEmpresa,
          id_cuenta_bancaria: idCuenta,
          id_periodo_contable: idPeriodo,
        },
      });
      loadMovs({
        variables: {
          id_empresa: idEmpresa,
          id_cuenta_bancaria: idCuenta,
          fecha_inicio: periodo.fecha_inicio,
          fecha_fin: periodo.fecha_fin,
        },
      });
    } catch (e: any) {
      setError(e?.response?.data?.error || e?.message || 'Error al conciliar');
    } finally {
      setSaving(false);
    }
  };

  const reabrir = async () => {
    const id = concData?.conciliacionBancaria?.id_conciliacion_bancaria;
    if (!id) return;
    setSaving(true);
    setError(null);
    try {
      await reabrirConciliacion(id);
      setOkMsg('Conciliación reabierta.');
      loadConc({
        variables: {
          id_empresa: idEmpresa,
          id_cuenta_bancaria: idCuenta,
          id_periodo_contable: idPeriodo,
        },
      });
      loadMovs({
        variables: {
          id_empresa: idEmpresa,
          id_cuenta_bancaria: idCuenta,
          fecha_inicio: periodo.fecha_inicio,
          fecha_fin: periodo.fecha_fin,
        },
      });
    } catch (e: any) {
      setError(e?.response?.data?.error || e?.message || 'Error al reabrir');
    } finally {
      setSaving(false);
    }
  };

  const conc = concData?.conciliacionBancaria;

  return (
    <Container fluid className="py-3">
      <Card>
        <CardBody>
          <CardTitle tag="h4">Conciliación bancaria</CardTitle>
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
          {okMsg && <Alert color="success">{okMsg}</Alert>}

          {idEmpresa && (
            <Row className="g-3 mb-3">
              <Col md={5}>
                <FormGroup>
                  <Label>Cuenta bancaria</Label>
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
              <Col md={4}>
                <FormGroup>
                  <Label>Periodo contable</Label>
                  <Input
                    type="select"
                    value={idPeriodo}
                    onChange={(e) => setIdPeriodo(e.target.value)}
                  >
                    <option value="">Seleccione…</option>
                    {(periodosData?.periodosContables || []).map((p: any) => (
                      <option key={p.id_periodo_contable} value={p.id_periodo_contable}>
                        {p.anio}-{String(p.mes).padStart(2, '0')} ({p.estado})
                      </option>
                    ))}
                  </Input>
                </FormGroup>
              </Col>
              <Col md={3}>
                <FormGroup>
                  <Label>Saldo según banco</Label>
                  <Input
                    type="number"
                    step="0.01"
                    value={saldoBanco}
                    onChange={(e) => setSaldoBanco(e.target.value)}
                  />
                </FormGroup>
              </Col>
            </Row>
          )}

          {conc && (
            <Alert color={conc.estado === 'CONCILIADA' ? 'success' : 'warning'} className="mb-3">
              Estado: <Badge>{conc.estado}</Badge> · Libro: {Number(conc.saldo_libro).toFixed(2)} ·
              Banco: {Number(conc.saldo_banco).toFixed(2)} · Diferencia:{' '}
              {Number(conc.diferencia).toFixed(2)}
              {conc.id_conciliacion_bancaria && (
                <Button
                  size="sm"
                  color="link"
                  className="ms-2"
                  disabled={saving}
                  onClick={reabrir}
                >
                  Reabrir
                </Button>
              )}
            </Alert>
          )}

          {idCuenta && idPeriodo && (
            <>
              <div className="d-flex justify-content-between align-items-center mb-2">
                <div>
                  Saldo libro (seleccionados): <strong>{saldoLibroCalc.toFixed(2)}</strong> ·
                  Diferencia: <strong>{diferencia.toFixed(2)}</strong>
                </div>
                <Button color="primary" disabled={saving || loadingMovs} onClick={guardar}>
                  Guardar conciliación
                </Button>
              </div>
              <Table responsive bordered size="sm">
                <thead>
                  <tr>
                    <th />
                    <th>Fecha</th>
                    <th>Documento</th>
                    <th>Concepto</th>
                    <th>Tipo</th>
                    <th className="text-end">Monto</th>
                  </tr>
                </thead>
                <tbody>
                  {(movsData?.movimientosParaConciliacion || []).map((m: any) => (
                    <tr key={m.id_movimiento_bancario}>
                      <td>
                        <Input
                          type="checkbox"
                          checked={!!selected[m.id_movimiento_bancario]}
                          onChange={(e) =>
                            setSelected((prev) => ({
                              ...prev,
                              [m.id_movimiento_bancario]: e.target.checked,
                            }))
                          }
                        />
                      </td>
                      <td>{m.fecha_movimiento}</td>
                      <td>{m.numero_documento || '—'}</td>
                      <td>{m.concepto || '—'}</td>
                      <td>{m.tipo_movimiento || '—'}</td>
                      <td className="text-end">{Number(m.monto).toFixed(2)}</td>
                    </tr>
                  ))}
                  {!loadingMovs &&
                    (movsData?.movimientosParaConciliacion || []).length === 0 && (
                      <tr>
                        <td colSpan={6} className="text-center text-muted">
                          Sin movimientos en el periodo
                        </td>
                      </tr>
                    )}
                </tbody>
              </Table>
            </>
          )}
        </CardBody>
      </Card>
    </Container>
  );
};

export default ConciliacionBancariaPage;
