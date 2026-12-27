import axios from 'axios';
import { attachUnauthorizedInterceptor } from '../utils/sessionAuth';
import { applySessionHeaders, companyIdDesdeSesion } from '../utils/companyIdSesion';

const GATEWAY_URL = import.meta.env.VITE_GATEWAY_URL || 'http://localhost:3002';

const apiClient = axios.create({
  baseURL: GATEWAY_URL,
  headers: { 'Content-Type': 'application/json' },
});
attachUnauthorizedInterceptor(apiClient);

apiClient.interceptors.request.use((config) => {
  applySessionHeaders(config);
  return config;
});

function companyHeaders(idEmpresa) {
  const sessionId = companyIdDesdeSesion(
    typeof localStorage !== 'undefined' ? localStorage.getItem('accessToken') : null,
  );
  const id = idEmpresa || sessionId;
  return id ? { 'X-Company-Id': id } : {};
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
