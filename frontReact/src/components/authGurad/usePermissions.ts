import { useState, useCallback } from 'react';
import { useLazyQuery, gql } from '@apollo/client';
import { menuClient } from '../../config/apollo-client';


// GraphQL queries para permisos - Ahora van por el gateway
const GET_PERMISOS_POR_PERFIL = gql`
  query GetPermisosPorPerfil($id_perfil: ID!) {
    permisosPorPerfil(id_perfil: $id_perfil) {
      id_item
      etiqueta
      ruta
      icono
      permitido
      seccion {
        id_seccion
        nombre
        orden
      }
    }
  }
`;

const GET_MENU_LATERAL_POR_PERFIL = gql`
  query GetMenuLateralPorPerfil($id_perfil: ID!) {
    menuLateralPorPerfil(id_perfil: $id_perfil) {
      id_seccion
      nombre
      orden
      icono
      tienePermisos
      items {
        id_item
        etiqueta
        ruta
        icono
        permitido
        parent_id
        orden
        es_clickable
        seccion {
          id_seccion
          nombre
          orden
        }
      }
    }
  }
`;


// Una sola consulta: menú lateral completo (sección + ítems con hijos) en una ida al servidor
const GET_MENU_LATERAL_ORDENADO = gql`
  query GetMenuLateralOrdenado($id_seccion: ID!) {
    menuLateralOrdenado(id_seccion: $id_seccion) {
      id_seccion
      nombre
      orden
      icono
      items {
        id_item
        id_seccion
        parent_id
        etiqueta
        icono
        ruta
        es_clickable
        orden
        muestra_badge
        badge_text
        estado
        children {
          id_item
          id_seccion
          parent_id
          etiqueta
          icono
          ruta
          es_clickable
          orden
          muestra_badge
          badge_text
          estado
        }
      }
    }
  }
`;

const GET_OPCIONES_MENU_SUPERIOR = gql`
  query GetOpcionesMenuSuperior($id_perfil: ID!) {
    opcionesMenuSuperior(id_perfil: $id_perfil)
  }
`;

const GET_ID_SECCION_POR_NOMBRE = gql`
  query GetIdSeccionPorNombre($nombre: String!) {
    idSeccionPorNombre(nombre: $nombre)
  }
`;

const GET_PERFIL_CON_PERMISOS = gql`
  query GetPerfilConPermisos($id_perfil: ID!) {
    perfilConPermisos(id_perfil: $id_perfil) {
      id_perfil
      nombre
      estado
      totalPermisos
      permisosActivos
      secciones {
        id_seccion
        nombre
        orden
        icono
        tienePermisos
        items {
          id_item
          etiqueta
          ruta
          icono
          permitido
          parent_id
          orden
          es_clickable
          seccion {
            id_seccion
            nombre
            orden
          }
        }
      }
    }
  }
`;

export interface PermisoMenu {
  id_item: string;
  etiqueta: string;
  ruta?: string;
  icono?: string;
  permitido: boolean;
  parent_id?: string | null;
  orden?: number;
  es_clickable?: boolean;
  seccion: {
    id_seccion: string;
    nombre: string;
    orden: number;
  };
}


export interface SeccionConPermisos {
  id_seccion: string;
  nombre: string;
  orden: number;
  icono?: string;
  tienePermisos: boolean;
  items: PermisoMenu[];
}

// Nueva interfaz para el menú ordenado jerárquico
export interface MenuItemOrdenado {
  id_item: string;
  id_seccion: string;
  parent_id?: string;
  etiqueta: string;
  icono?: string;
  ruta?: string;
  es_clickable: boolean;
  orden: number;
  muestra_badge: boolean;
  badge_text?: string;
  estado: boolean;
  created_by?: string;
  created_at?: string;
  updated_by?: string;
  updated_at?: string;
  children?: MenuItemOrdenado[]; // Para submenús
}

// Interfaz para el menú lateral ordenado
export interface MenuLateralOrdenado {
  id_seccion: string;
  nombre: string;
  orden: number;
  icono?: string;
  items: MenuItemOrdenado[];
}

export interface PerfilConPermisos {
  id_perfil: string;
  nombre: string;
  estado: boolean;
  totalPermisos: number;
  permisosActivos: number;
  secciones: SeccionConPermisos[];
}

export interface UsePermissionsReturn {
  // Estado
  loading: boolean;
  /** Solo secciones / opciones superiores (no incluye árbol lateral). */
  loadingMenuPrincipal: boolean;
  error: string | null;
  
  // Datos
  permisos: PermisoMenu[];
  menuLateral: SeccionConPermisos[];
  menuLateralOrdenado: MenuLateralOrdenado[];
  opcionesMenuSuperior: string[];
  perfilCompleto: PerfilConPermisos | null;
  
  // Funciones
  cargarPermisos: (id_perfil: string) => Promise<void>;
  cargarMenuLateral: (id_perfil: string) => Promise<void>;
  getIdSeccionPorNombre: (nombre: string) => Promise<string | null>;
  cargarMenuLateralOrdenado: (id_seccion: string) => Promise<void>;
  limpiarMenuLateralOrdenado: () => void;
  cargarOpcionesMenuSuperior: (id_perfil: string) => Promise<void>;
  cargarPerfilCompleto: (id_perfil: string) => Promise<void>;
  
  // Utilidades
  tienePermiso: (ruta: string) => boolean;
  tienePermisoEnModulo: (modulo: string) => boolean;
  obtenerItemsPorSeccion: (nombreSeccion: string) => PermisoMenu[];
}

/** Estado interno — usar vía PermissionsProvider, no directamente en Header/Sidebar. */
export const usePermissionsState = (): UsePermissionsReturn => {
  const [permisos, setPermisos] = useState<PermisoMenu[]>([]);
  const [menuLateral, setMenuLateral] = useState<SeccionConPermisos[]>([]);
  const [menuLateralOrdenado, setMenuLateralOrdenado] = useState<MenuLateralOrdenado[]>([]);
  const [opcionesMenuSuperior, setOpcionesMenuSuperior] = useState<string[]>([]);
  const [perfilCompleto, setPerfilCompleto] = useState<PerfilConPermisos | null>(null);
  const [error, setError] = useState<string | null>(null);

  // Queries GraphQL usando el cliente específico para permisos (MenuNestJs)
  const [getPermisosPorPerfil, { loading: loadingPermisos }] = useLazyQuery(GET_PERMISOS_POR_PERFIL, {
    client: menuClient,
  });
  const [getMenuLateralPorPerfil, { loading: loadingMenuLateral }] = useLazyQuery(GET_MENU_LATERAL_POR_PERFIL, {
    client: menuClient,
    fetchPolicy: 'network-only',
  });
  const [getMenuLateralOrdenadoQuery, { loading: loadingMenuLateralOrdenado }] = useLazyQuery(GET_MENU_LATERAL_ORDENADO, {
    client: menuClient,
    fetchPolicy: 'network-only',
  });
  const [getOpcionesMenuSuperior, { loading: loadingOpciones }] = useLazyQuery(GET_OPCIONES_MENU_SUPERIOR, {
    client: menuClient,
    fetchPolicy: 'network-only',
  });
  const [getPerfilConPermisos, { loading: loadingPerfil }] = useLazyQuery(GET_PERFIL_CON_PERMISOS, { client: menuClient });
  const [getIdSeccionPorNombreQuery] = useLazyQuery(GET_ID_SECCION_POR_NOMBRE, { client: menuClient });

  const loadingMenuPrincipal =
    loadingPermisos || loadingMenuLateral || loadingOpciones || loadingPerfil;
  const loading =
    loadingMenuPrincipal || loadingMenuLateralOrdenado;

  // Cargar permisos por perfil
  const cargarPermisos = useCallback(async (id_perfil: string) => {
    try {
      setError(null);
      const { data } = await getPermisosPorPerfil({
        variables: { id_perfil },
        fetchPolicy: 'network-only',
      });
      
      if (data?.permisosPorPerfil) {
        setPermisos(data.permisosPorPerfil);
      }
    } catch (err: any) {
      setError(err.message || 'Error al cargar permisos');
    }
  }, [getPermisosPorPerfil]);

  // Cargar menú lateral por perfil (no vacía el árbol ordenado: eso lo controla el Sidebar)
  const cargarMenuLateral = useCallback(async (id_perfil: string) => {
    try {
      setError(null);
      const { data } = await getMenuLateralPorPerfil({ variables: { id_perfil } });
      
      if (data?.menuLateralPorPerfil) {
        setMenuLateral(data.menuLateralPorPerfil);
      } else {
        setMenuLateral([]);
      }
    } catch (err: any) {
      setError(err.message || 'Error al cargar menú lateral');
      setMenuLateral([]);
    }
  }, [getMenuLateralPorPerfil]);

  // Obtener id_seccion por nombre de sección (respaldo cuando menuLateral no incluye la sección)
  const getIdSeccionPorNombre = useCallback(async (nombre: string): Promise<string | null> => {
    try {
      const { data } = await getIdSeccionPorNombreQuery({ variables: { nombre } });
      return data?.idSeccionPorNombre ?? null;
    } catch (err) {
      return null;
    }
  }, [getIdSeccionPorNombreQuery]);

  // Cargar menú lateral ordenado: una sola petición al backend (que hace una sola consulta a la BD)
  const cargarMenuLateralOrdenado = useCallback(async (id_seccion: string) => {
    try {
      setError(null);
      const { data, error } = await getMenuLateralOrdenadoQuery({
        variables: { id_seccion },
      });
      if (error) throw new Error(error.message);
      const menu = data?.menuLateralOrdenado;
      if (menu) setMenuLateralOrdenado([menu]);
      else setMenuLateralOrdenado([]);
    } catch (err: any) {
      setError(err.message || 'Error al cargar menú lateral ordenado');
      setMenuLateralOrdenado([]);
    }
  }, [getMenuLateralOrdenadoQuery]);

  const limpiarMenuLateralOrdenado = useCallback(() => {
    setMenuLateralOrdenado([]);
  }, []);

  // Cargar opciones del menú superior
  const cargarOpcionesMenuSuperior = useCallback(async (id_perfil: string) => {
    try {
      setError(null);
      const { data } = await getOpcionesMenuSuperior({ variables: { id_perfil } });
      
      if (data?.opcionesMenuSuperior) {
        setOpcionesMenuSuperior(data.opcionesMenuSuperior);
      } else {
        setOpcionesMenuSuperior([]);
      }
    } catch (err: any) {
      setError(err.message || 'Error al cargar opciones del menú superior');
      setOpcionesMenuSuperior([]);
    }
  }, [getOpcionesMenuSuperior]);

  // Cargar perfil completo con permisos
  const cargarPerfilCompleto = useCallback(async (id_perfil: string) => {
    try {
      setError(null);
      const { data } = await getPerfilConPermisos({
        variables: { id_perfil },
        fetchPolicy: 'network-only',
      });
      
      if (data?.perfilConPermisos) {
        setPerfilCompleto(data.perfilConPermisos);
        // También actualizar los otros estados
        setPermisos(data.perfilConPermisos.secciones.flatMap((s: any) => s.items));
        setMenuLateral(data.perfilConPermisos.secciones);
        
        // Mapear secciones a opciones del menú superior
        const opciones = data.perfilConPermisos.secciones
          .map((s: any) => s.nombre) // Usar el nombre real de la sección
          .filter(Boolean);
        setOpcionesMenuSuperior(opciones);
        
      }
    } catch (err: any) {
      setError(err.message || 'Error al cargar perfil completo');
    }
  }, [getPerfilConPermisos]);

  // Verificar si tiene permiso para una ruta específica
  const tienePermiso = useCallback((ruta: string): boolean => {
    return permisos.some(permiso => 
      permiso.permitido && permiso.ruta === ruta
    );
  }, [permisos]);

  // Verificar si tiene permisos en un módulo específico
  const tienePermisoEnModulo = useCallback((modulo: string): boolean => {
    return opcionesMenuSuperior.includes(modulo);
  }, [opcionesMenuSuperior]);

  // Obtener items por sección
  const obtenerItemsPorSeccion = useCallback((nombreSeccion: string): PermisoMenu[] => {
    return permisos.filter(permiso => 
      permiso.permitido && permiso.seccion.nombre === nombreSeccion
    );
  }, [permisos]);


  return {
    loading,
    loadingMenuPrincipal,
    error,
    permisos,
    menuLateral,
    menuLateralOrdenado,
    opcionesMenuSuperior,
    perfilCompleto,
    cargarPermisos,
    cargarMenuLateral,
    getIdSeccionPorNombre,
    cargarMenuLateralOrdenado,
    limpiarMenuLateralOrdenado,
    cargarOpcionesMenuSuperior,
    cargarPerfilCompleto,
    tienePermiso,
    tienePermisoEnModulo,
    obtenerItemsPorSeccion,
  };
};
