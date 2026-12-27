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

export const crearCategoriaGasto = (body, idEmpresa) =>
  apiClient
    .post('/api/categoria-gasto', body, { headers: companyHeaders(idEmpresa) })
    .then((r) => r.data);

export const actualizarCategoriaGasto = (id, body, idEmpresa) =>
  apiClient
    .put(`/api/categoria-gasto/${id}`, body, { headers: companyHeaders(idEmpresa) })
    .then((r) => r.data);

export const cambiarEstadoCategoriaGasto = (id, idEmpresa) =>
  apiClient
    .patch(`/api/categoria-gasto/${id}/estado`, {}, { headers: companyHeaders(idEmpresa) })
    .then((r) => r.data);

export const crearGasto = (body, idEmpresa) =>
  apiClient.post('/api/gasto', body, { headers: companyHeaders(idEmpresa) }).then((r) => r.data);

export const actualizarGasto = (id, body, idEmpresa) =>
  apiClient.put(`/api/gasto/${id}`, body, { headers: companyHeaders(idEmpresa) }).then((r) => r.data);

export function extractApiError(err) {
  const d = err?.response?.data;
  if (!d) return err?.message || 'Error de red';
  if (typeof d.error === 'string') return d.error;
  if (d.errors) {
    if (typeof d.errors === 'string') return d.errors;
    try {
      return Object.values(d.errors).flat().join(' | ');
    } catch {
      return 'Error de validación';
    }
  }
  if (typeof d.message === 'string') return d.message;
  return 'Error en la operación';
}
