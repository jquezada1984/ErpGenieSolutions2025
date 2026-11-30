import axios from 'axios';
import { attachUnauthorizedInterceptor } from '../utils/sessionAuth';

const GATEWAY_URL = import.meta.env.VITE_GATEWAY_URL || 'http://localhost:3002';

const apiClient = axios.create({
  baseURL: GATEWAY_URL,
  headers: { 'Content-Type': 'application/json' },
});
attachUnauthorizedInterceptor(apiClient);

apiClient.interceptors.request.use((config) => {
  const token = localStorage.getItem('accessToken');
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
    try {
      const payload = JSON.parse(atob(token.split('.')[1]));
      const body =
        config.data && typeof config.data === 'object' && !(config.data instanceof FormData)
          ? config.data
          : null;
      if (!config.headers['X-Company-Id'] && !config.headers['x-company-id']) {
        if (body?.id_empresa) {
          config.headers['X-Company-Id'] = body.id_empresa;
        } else if (payload.id_empresa) {
          config.headers['X-Company-Id'] = payload.id_empresa;
        }
      }
      if (payload.sub || payload.id) {
        config.headers['X-User-Id'] = payload.sub || payload.id;
      }
    } catch {
      /* ignore */
    }
  }
  return config;
});

function companyHeaders(idEmpresa) {
  return idEmpresa ? { 'X-Company-Id': idEmpresa } : {};
}

export function extractApiError(err) {
  return (
    err?.response?.data?.error ||
    err?.response?.data?.message ||
    err?.message ||
    'Error de API'
  );
}

export const crearPedidoProveedor = (body, idEmpresa) =>
  apiClient
    .post('/api/pedidos-proveedor', body, { headers: companyHeaders(idEmpresa) })
    .then((r) => r.data);

export const validarPedidoProveedor = (id, idEmpresa) =>
  apiClient
    .post(`/api/pedidos-proveedor/${id}/validar`, {}, { headers: companyHeaders(idEmpresa) })
    .then((r) => r.data);

export const anularPedidoProveedor = (id, idEmpresa) =>
  apiClient
    .post(`/api/pedidos-proveedor/${id}/anular`, {}, { headers: companyHeaders(idEmpresa) })
    .then((r) => r.data);

export const recepcionDesdePedido = (id, body, idEmpresa) =>
  apiClient
    .post(`/api/pedidos-proveedor/${id}/recepcion`, body, {
      headers: companyHeaders(idEmpresa),
    })
    .then((r) => r.data);
