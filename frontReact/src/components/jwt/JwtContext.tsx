import React, { createContext, useContext, useReducer, useEffect, useRef } from 'react';
import { useMutation, useLazyQuery } from '@apollo/client';
import { gql } from '@apollo/client';
import { isValidToken, setSession } from './Jwt';
import { usePermissions } from '../authGurad/PermissionsProvider';
import { clearSessionAndRedirectToLogin, getJwtExpMs } from '../../utils/sessionAuth';

const LOGIN_MUTATION = gql`
  mutation Login($email: String!, $password: String!) {
    login(email: $email, password: $password) {
      accessToken
      user {
        id
        email
        firstName
        lastName
        id_perfil
      }
      dbConnection {
        ok
        latencyMs
        databaseName
        hostHint
      }
    }
  }
`;

const GET_ME_QUERY = gql`
  query GetMe {
    me {
      user {
        id
        email
        firstName
        lastName
        id_perfil
      }
    }
  }
`;

// Consulta adicional para obtener perfil completo
const GET_USER_PROFILE = gql`
  query GetUserProfile($userId: ID!) {
    user(id: $userId) {
      id
      email
      firstName
      lastName
      id_perfil
    }
  }
`;

interface User {
  id: string;
  email: string;
  firstName: string;
  lastName: string;
  id_perfil?: string; // Opcional por si no viene en el login
}

interface AuthState {
  isAuthenticated: boolean;
  isInitialized: boolean;
  user: User | null;
}

const initialState: AuthState = {
  isAuthenticated: false,
  isInitialized: false,
  user: null,
};

const handlers: Record<string, (state: AuthState, action: any) => AuthState> = {
  INITIALIZE: (state: AuthState, action: any) => ({
    ...state,
    isAuthenticated: action.payload.isAuthenticated,
    isInitialized: true,
    user: action.payload.user,
  }),
  LOGIN: (state: AuthState, action: any) => ({
    ...state,
    isAuthenticated: true,
    user: action.payload.user,
  }),
  LOGOUT: (state: AuthState) => ({
    ...state,
    isAuthenticated: false,
    user: null,
  }),
};

const reducer = (state: AuthState, action: any) =>
  handlers[action.type] ? handlers[action.type](state, action) : state;

const AuthContext = createContext<{
  isAuthenticated: boolean;
  isInitialized: boolean;
  user: User | null;
  signInWithEmailAndPassword: (email: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
  updateToken: (newToken: string) => void;
}>({
  isAuthenticated: false,
  isInitialized: false,
  user: null,
  signInWithEmailAndPassword: async () => {},
  logout: async () => {},
  updateToken: () => {},
});

function AuthProvider({ children }: { children: React.ReactNode }) {
  const [state, dispatch] = useReducer(reducer, initialState);
  const [loginMutation] = useMutation(LOGIN_MUTATION);
  const [getMe] = useLazyQuery(GET_ME_QUERY);
  const { cargarOpcionesMenuSuperior } = usePermissions();
  const expiryTimerRef = useRef<number | null>(null);

  const clearExpiryTimer = () => {
    if (expiryTimerRef.current != null) {
      window.clearTimeout(expiryTimerRef.current);
      expiryTimerRef.current = null;
    }
  };

  const scheduleExpiryTimer = (token: string | null) => {
    clearExpiryTimer();
    const expMs = getJwtExpMs(token);
    if (!expMs) return;
    const msLeft = expMs - Date.now();
    if (msLeft <= 0) {
      clearSessionAndRedirectToLogin('token-expired');
      return;
    }
    expiryTimerRef.current = window.setTimeout(() => {
      clearSessionAndRedirectToLogin('token-expired');
    }, msLeft);
  };

  // Sincronizar estado React cuando otro módulo fuerza el cierre de sesión
  useEffect(() => {
    const onExpired = () => {
      clearExpiryTimer();
      setSession('');
      dispatch({ type: 'LOGOUT' });
    };
    window.addEventListener('erp:session-expired', onExpired);
    return () => {
      window.removeEventListener('erp:session-expired', onExpired);
      clearExpiryTimer();
    };
  }, []);

  useEffect(() => {
    const initialize = async () => {
      try {
        
        // Limpiar token expirado al inicializar
        const storedToken = localStorage.getItem('accessToken');
        if (storedToken && !isValidToken(storedToken)) {
          localStorage.removeItem('accessToken');
        }
        
        const accessToken = localStorage.getItem('accessToken');
        
        if (accessToken && isValidToken(accessToken)) {
          setSession(accessToken);
          scheduleExpiryTimer(accessToken);

          // Inicializar como autenticado INMEDIATAMENTE si el token es válido
          dispatch({
            type: 'INITIALIZE',
            payload: {
              isAuthenticated: true,
              user: null, // Se cargará después
            },
          });
          
          // Intentar cargar datos del usuario en segundo plano (sin bloquear)
          setTimeout(async () => {
            try {
              const { data, error } = await getMe();
              
              if (data && data.me && data.me.user) {
                // Actualizar con los datos del usuario
                dispatch({
                  type: 'LOGIN',
                  payload: {
                    user: data.me.user,
                  },
                });
              } else {
                // Intentar obtener el perfil del token directamente
                try {
                  const token = localStorage.getItem('accessToken');
                  if (token) {
                    const payload = JSON.parse(atob(token.split('.')[1]));
                    
                    if (payload.id_perfil) {
                      // Crear un usuario temporal con el id_perfil del token
                      const tempUser = {
                        id: payload.sub || payload.id || 'temp',
                        email: payload.email || 'usuario@temp.com',
                        firstName: payload.firstName || 'Usuario',
                        lastName: payload.lastName || 'Temporal',
                        id_perfil: payload.id_perfil
                      };
                      
                      dispatch({
                        type: 'LOGIN',
                        payload: {
                          user: tempUser,
                        },
                      });
                    }
                  }
                } catch (tokenError) {
                  // Sin log en consola para evitar ruido en producción.
                }
                
                // NO desloguear - mantener la sesión válida
                // El token es válido localmente, el problema puede ser del backend
              }
            } catch (error) {
              // NO desloguear - mantener la sesión válida
            }
          }, 100); // Pequeño delay para no bloquear la UI
        } else {
          dispatch({
            type: 'INITIALIZE',
            payload: {
              isAuthenticated: false,
              user: null,
            },
          });
        }
      } catch (err) {
        dispatch({
          type: 'INITIALIZE',
          payload: {
            isAuthenticated: false,
            user: null,
          },
        });
      }
    };

    initialize();
  }, [getMe]);

  const signInWithEmailAndPassword = async (email: string, password: string) => {
    try {
      const result = await loginMutation({
        variables: { email, password },
      });
      
      // Verificar si hay errores de GraphQL en la respuesta
      if (result.errors && result.errors.length > 0) {
        const graphQLError = result.errors[0];
        throw new Error(graphQLError.message || 'Error de GraphQL');
      }
      
      const { data } = result;
      
      if (!data || !data.login) {
        throw new Error('Respuesta inválida del servidor');
      }
      
      const { accessToken, user } = data.login;

      if (!accessToken) {
        throw new Error('No se recibió token de acceso del servidor');
      }

      // Validar el token antes de guardar y autenticar
      if (!isValidToken(accessToken)) {
        setSession('');
        throw new Error('Token inválido o expirado. Por favor, intente nuevamente.');
      }

      setSession(accessToken);
      scheduleExpiryTimer(accessToken);

      dispatch({
        type: 'LOGIN',
        payload: {
          user,
        },
      });

      // Cargar opciones del menú superior después del login exitoso
      if (user?.id_perfil) {
        try {
          await cargarOpcionesMenuSuperior(user.id_perfil);
        } catch (error) {}
      } else {
        // Intentar obtener el perfil del usuario
        try {
          const { data: profileData } = await getMe();
          if (profileData?.me?.user?.id_perfil) {
            await cargarOpcionesMenuSuperior(profileData.me.user.id_perfil);
          }
        } catch (error) {}
      }
    } catch (error: any) {
      // Extraer mensaje de error específico
      let errorMessage = 'Error al iniciar sesión';
      
      if (error.graphQLErrors && error.graphQLErrors.length > 0) {
        const graphQLError = error.graphQLErrors[0];
        errorMessage = graphQLError.message || 'Error de GraphQL';
      } else if (error.networkError) {
        errorMessage =
          'No se pudo conectar con el servidor GraphQL. Compruebe que el API Gateway esté en ejecución (puerto 3002) y que InicioNestJs esté arriba (puerto 3001). Si desarrolla sin gateway, defina VITE_GRAPHQL_URL=http://localhost:3001/graphql en un archivo .env del front.';
      } else if (error.message) {
        errorMessage = error.message;
      }
      
      // Asegurar que el error se propague correctamente
      const authError = new Error(errorMessage);
      authError.name = 'AuthError';
      throw authError;
    }
  };

  const logout = async () => {
    clearExpiryTimer();
    setSession('');
    dispatch({
      type: 'LOGOUT',
    });
  };

  const updateToken = (newToken: string) => {
    setSession(newToken);
    scheduleExpiryTimer(newToken || null);
  };

  return (
    <AuthContext.Provider
      value={{
        ...state,
        signInWithEmailAndPassword,
        logout,
        updateToken,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export { AuthContext, AuthProvider };
