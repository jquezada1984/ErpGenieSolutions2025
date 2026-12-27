/**
 * API del módulo Inventario vía Gateway (REST).
 * Escritura cabecera inventario → Gateway → InventarioPython.
 * Mismo cliente Axios e interceptores que _apis_/item.js para comportamiento idéntico.
 */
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
    const data = error.response?.data;
    const msg =
      (typeof data?.error === 'string' && data.error) ||
      (typeof data?.message === 'string' && data.message) ||
      error.message ||
      'Error en la petición';
    const err = new Error(msg);
    if (error.response) {
      err.status = error.response.status;
      err.data = data;
    }
    return Promise.reject(err);
  }
);

export const crearInventario = async (body) => {
  const response = await apiClient.post('/api/inventario', body);
  return response.data;
};

export const actualizarInventario = async (id_inventario, body) => {
  const id = encodeURIComponent(String(id_inventario || '').trim());
  const response = await apiClient.put(`/api/inventario/${id}`, body);
  return response.data;
};

export const actualizarEstadoInventario = async (id_inventario, estado) => {
  const response = await apiClient.patch('/api/inventario/estado', {
    id_inventario,
    estado: !!estado,
  });
  return response.data;
};
