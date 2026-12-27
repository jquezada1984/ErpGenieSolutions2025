import axios from 'axios';
import { attachUnauthorizedInterceptor } from '../utils/sessionAuth';
import { applySessionHeaders } from '../utils/companyIdSesion';

const GATEWAY_URL = import.meta.env.VITE_GATEWAY_URL || 'http://localhost:3002';

const apiClient = axios.create({
  baseURL: GATEWAY_URL,
  headers: { 'Content-Type': 'application/json' },
});
attachUnauthorizedInterceptor(apiClient);

apiClient.interceptors.request.use(
  (config) => {
    applySessionHeaders(config);
    return config;
  },
  (error) => Promise.reject(error)
);

apiClient.interceptors.response.use(
  (response) => response,
  (error) => {
    if (error.response?.data?.error) {
      const err = new Error(error.response.data.error);
      err.status = error.response.status;
      err.data = error.response.data;
      throw err;
    }
    throw error;
  }
);

export const crearContacto = async (payload) => {
  const response = await apiClient.post('/api/contactos', payload);
  return response.data;
};

export const listarContactosByTercero = async (id_tercero) => {
  const response = await apiClient.get(`/api/contactos/tercero/${id_tercero}`);
  return response.data || [];
};

export const obtenerContacto = async (id_contacto) => {
  const response = await apiClient.get(`/api/contactos/${id_contacto}`);
  return response.data;
};

export const actualizarContacto = async (id_contacto, payload) => {
  const response = await apiClient.put(`/api/contactos/${id_contacto}`, payload);
  return response.data;
};

export const toggleContactoEstado = async (id_contacto) => {
  const response = await apiClient.patch(`/api/contactos/${id_contacto}/estado`);
  return response.data;
};
