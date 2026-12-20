import React, { useEffect, useState } from 'react';
import { gql, useApolloClient } from '@apollo/client';
import { Input } from 'reactstrap';

const BUSCAR_CLIENTES = gql`
  query BuscarClientesPicker($id_empresa: ID!, $busqueda: String, $limite: Int) {
    clientesBusqueda(id_empresa: $id_empresa, busqueda: $busqueda, limite: $limite) {
      id_tercero
      nombre
    }
  }
`;

const BUSCAR_PROVEEDORES = gql`
  query BuscarProveedoresPicker($id_empresa: ID!, $busqueda: String, $limite: Int) {
    proveedoresBusqueda(id_empresa: $id_empresa, busqueda: $busqueda, limite: $limite) {
      id_tercero
      nombre
    }
  }
`;

type Props = {
  idEmpresa?: string | null;
  rol: 'cliente' | 'proveedor';
  value: string;
  onChange: (id: string) => void;
};

const TerceroPicker: React.FC<Props> = ({ idEmpresa, rol, value, onChange }) => {
  const client = useApolloClient();
  const [texto, setTexto] = useState('');
  const [opciones, setOpciones] = useState<Array<{ id_tercero: string; nombre: string }>>([]);

  useEffect(() => {
    if (!idEmpresa || texto.trim().length < 2) {
      setOpciones([]);
      return;
    }
    const t = setTimeout(async () => {
      try {
        const { data } = await client.query({
          query: rol === 'cliente' ? BUSCAR_CLIENTES : BUSCAR_PROVEEDORES,
          variables: { id_empresa: idEmpresa, busqueda: texto.trim(), limite: 20 },
          fetchPolicy: 'network-only',
        });
        const rows = rol === 'cliente' ? data?.clientesBusqueda : data?.proveedoresBusqueda;
        setOpciones(rows || []);
      } catch {
        setOpciones([]);
      }
    }, 300);
    return () => clearTimeout(t);
  }, [client, idEmpresa, rol, texto]);

  return (
    <div>
      <Input
        placeholder={rol === 'cliente' ? 'Buscar cliente…' : 'Buscar proveedor…'}
        value={texto}
        onChange={(e) => setTexto(e.target.value)}
      />
      <Input className="mt-1" type="select" value={value} onChange={(e) => onChange(e.target.value)}>
        <option value="">Seleccione…</option>
        {opciones.map((o) => (
          <option key={o.id_tercero} value={o.id_tercero}>
            {o.nombre}
          </option>
        ))}
      </Input>
    </div>
  );
};

export default TerceroPicker;
