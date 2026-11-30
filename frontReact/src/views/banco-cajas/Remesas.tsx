import React, { useEffect, useState } from 'react';
import {
  Alert,
  Badge,
  Button,
  Card,
  CardBody,
  CardTitle,
  Container,
  FormGroup,
  Label,
} from 'reactstrap';
import { gql, useLazyQuery, useQuery } from '@apollo/client';
import { useNavigate } from 'react-router-dom';
import ReactTable from 'react-table';
import 'react-table/react-table.css';
import useJwtPayload from '../../hooks/useJwtPayload';
import SelectEmpresa from '../../components/SelectEmpresa';
import { anularRemesa, depositarRemesa } from '../../_apis_/bancoCaja';

const GET_EMPRESAS = gql`
  query GetEmpresasRemesas {
    empresas {
      id_empresa
      nombre
      ruc
      estado
    }
  }
`;

const GET_REMESAS = gql`
  query GetRemesas($id_empresa: ID!) {
    remesas(id_empresa: $id_empresa) {
      id_remesa
      numero
      fecha
      total
      estado
      id_cuenta_bancaria
      pagos {
        id_remesa_pago
        id_pago
      }
    }
  }
`;

const Remesas: React.FC = () => {
  const navigate = useNavigate();
  const payload = useJwtPayload();
  const scope = payload?.scope_acceso || 'EMPRESA';
  const [selectedIdEmpresa, setSelectedIdEmpresa] = useState('');
  const idEmpresa =
    scope === 'GLOBAL' ? selectedIdEmpresa : payload?.id_empresa || '';
  const [error, setError] = useState<string | null>(null);
  const [rows, setRows] = useState<any[]>([]);

  const { data: empresasData } = useQuery(GET_EMPRESAS, {
    skip: scope !== 'GLOBAL',
  });
  const [loadRemesas, { loading }] = useLazyQuery(GET_REMESAS, {
    fetchPolicy: 'network-only',
    onCompleted: (d) => setRows(d?.remesas || []),
    onError: (e) => setError(e.message),
  });

  useEffect(() => {
    if (!idEmpresa) {
      setRows([]);
      return;
    }
    loadRemesas({ variables: { id_empresa: idEmpresa } });
  }, [idEmpresa, loadRemesas]);

  const refrescar = () => {
    if (idEmpresa) loadRemesas({ variables: { id_empresa: idEmpresa } });
  };

  const onDepositar = async (id: string) => {
    setError(null);
    try {
      await depositarRemesa(id);
      refrescar();
    } catch (e: any) {
      setError(e?.response?.data?.error || e?.message || 'Error al depositar');
    }
  };

  const onAnular = async (id: string) => {
    setError(null);
    try {
      await anularRemesa(id);
      refrescar();
    } catch (e: any) {
      setError(e?.response?.data?.error || e?.message || 'Error al anular');
    }
  };

  const columns = [
    { Header: 'Número', accessor: 'numero' },
    { Header: 'Fecha', accessor: 'fecha' },
    {
      Header: 'Total',
      id: 'total',
      accessor: (r: any) => Number(r.total || 0).toFixed(2),
      className: 'text-end',
    },
    {
      Header: 'Pagos',
      id: 'pagos',
      accessor: (r: any) => (r.pagos || []).length,
    },
    {
      Header: 'Estado',
      accessor: 'estado',
      Cell: ({ value }: any) => (
        <Badge
          color={
            value === 'DEPOSITADA' ? 'success' : value === 'ANULADA' ? 'secondary' : 'warning'
          }
        >
          {value}
        </Badge>
      ),
    },
    {
      Header: 'Acciones',
      id: 'acciones',
      sortable: false,
      Cell: ({ original }: any) => (
        <div className="d-flex gap-1">
          {original.estado === 'BORRADOR' && (
            <>
              <Button size="sm" color="primary" onClick={() => onDepositar(original.id_remesa)}>
                Depositar
              </Button>
              <Button size="sm" color="danger" outline onClick={() => onAnular(original.id_remesa)}>
                Anular
              </Button>
            </>
          )}
        </div>
      ),
    },
  ];

  return (
    <Container fluid className="py-3">
      <Card>
        <CardBody>
          <div className="d-flex justify-content-between align-items-center mb-3">
            <CardTitle tag="h4" className="mb-0">
              Remesas de cobros
            </CardTitle>
            <Button
              color="primary"
              disabled={!idEmpresa}
              onClick={() => navigate('/banco-cajas/remesas/nueva')}
            >
              Nueva remesa
            </Button>
          </div>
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
            <ReactTable
              data={rows}
              columns={columns}
              defaultPageSize={10}
              className="-striped -highlight"
              loading={loading}
              noDataText="Sin remesas"
            />
          )}
        </CardBody>
      </Card>
    </Container>
  );
};

export default Remesas;
