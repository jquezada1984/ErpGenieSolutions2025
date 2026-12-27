import axios from 'axios';
import { attachUnauthorizedInterceptor } from '../utils/sessionAuth';
import { applySessionHeaders } from '../utils/companyIdSesion';

// URL base del Gateway API
const GATEWAY_URL = import.meta.env.VITE_GATEWAY_URL || 'http://localhost:3002';

// Configurar axios para el Gateway
const apiClient = axios.create({
  baseURL: GATEWAY_URL,
  headers: {
    'Content-Type': 'application/json',
  },
});
attachUnauthorizedInterceptor(apiClient);

apiClient.interceptors.request.use(
  (config) => {
    applySessionHeaders(config);
    return config;
  },
  (error) => {
    return Promise.reject(error);
  }
);

// Interceptor para manejar errores
apiClient.interceptors.response.use(
  (response) => response,
  (error) => {
    console.error('❌ Error en API Socio:', error.response?.data || error.message);

    // Extraer el mensaje de error específico de la respuesta
    if (error.response?.data?.error) {
      const customError = new Error(error.response.data.error);
      customError.status = error.response.status;
      customError.data = error.response.data;
      throw customError;
    }

    throw error;
  }
);

// ===== CATÁLOGOS / SELECTS (GET) - REST a través del Gateway =====

// Listar roles de socio
export const listarRolesSocio = async () => {
  try {
    const response = await apiClient.get('/api/socio/selects/rol-socio');
    const body = response.data;
    if (Array.isArray(body)) return body;
    if (body && Array.isArray(body.data)) return body.data;
    return [];
  } catch (error) {
    console.error('❌ Error al listar roles de socio:', error);
    throw error;
  }
};

// Listar terceros disponibles para socio
export const listarTercerosDisponibles = async (params) => {
  try {
    const response = await apiClient.get('/api/socio/selects/terceros', { params });
    const body = response.data;
    if (Array.isArray(body)) return body;
    if (body && Array.isArray(body.data)) return body.data;
    return [];
  } catch (error) {
    console.error('❌ Error al listar terceros disponibles para socio:', error);
    throw error;
  }
};

// ===== MUTACIONES (POST/PUT/PATCH) - Python a través del Gateway =====

// Crear socio
export const crearSocio = async (data) => {
  try {
    const response = await apiClient.post('/api/socio', data);
    return response.data;
  } catch (error) {
    console.error('❌ Error completo:', error.response?.data);
    //console.error('❌ Error al crear socio:', error);
    throw error;
  }
};

// Actualizar socio
export const actualizarSocio = async (id, data) => {
  try {
    const response = await apiClient.put(`/api/socio/${id}`, data);
    return response.data;
  } catch (error) {
    console.error('❌ Error al actualizar socio:', error);
    throw error;
  }
};

// Cambiar estado de socio
export const toggleEstadoSocio = async (id) => {
  try {
    const response = await apiClient.patch(`/api/socio/${id}/estado`);
    return response.data;
  } catch (error) {
    console.error('❌ Error al cambiar estado de socio:', error);
    throw error;
  }
};
