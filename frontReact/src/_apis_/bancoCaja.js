import axios from 'axios';
import { attachUnauthorizedInterceptor } from '../utils/sessionAuth';
import { applySessionHeaders } from '../utils/companyIdSesion';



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



export const listarBancos = (soloActivos = true) =>

  apiClient.get('/api/banco', { params: { soloActivos } }).then((r) => r.data);

export const crearBanco = (body) => apiClient.post('/api/banco', body).then((r) => r.data);

export const actualizarBanco = (id, body) => apiClient.put(`/api/banco/${id}`, body).then((r) => r.data);

export const eliminarBanco = (id) => apiClient.delete(`/api/banco/${id}`).then((r) => r.data);



export const crearCuentaBancaria = (body) =>

  apiClient.post('/api/cuenta-bancaria', body).then((r) => r.data);

export const actualizarCuentaBancaria = (id, body) =>

  apiClient.put(`/api/cuenta-bancaria/${id}`, body).then((r) => r.data);

export const eliminarCuentaBancaria = (id) =>

  apiClient.delete(`/api/cuenta-bancaria/${id}`).then((r) => r.data);



export const crearMovimientoBancario = (body) =>

  apiClient.post('/api/movimiento-bancario', body).then((r) => r.data);

export const actualizarMovimientoBancario = (id, body) =>

  apiClient.put(`/api/movimiento-bancario/${id}`, body).then((r) => r.data);

export const eliminarMovimientoBancario = (id) =>

  apiClient.delete(`/api/movimiento-bancario/${id}`).then((r) => r.data);



export const crearTransferenciaBancaria = (body) =>

  apiClient.post('/api/transferencia-bancaria', body).then((r) => r.data);

export const eliminarTransferenciaBancaria = (id) =>

  apiClient.delete(`/api/transferencia-bancaria/${id}`).then((r) => r.data);



export const conciliarBancaria = (body) =>

  apiClient.post('/api/conciliacion-bancaria', body).then((r) => r.data);

export const reabrirConciliacion = (id) =>

  apiClient.post(`/api/conciliacion-bancaria/${id}/reabrir`).then((r) => r.data);

export const crearRemesa = (body) =>

  apiClient.post('/api/remesa', body).then((r) => r.data);

export const agregarPagoRemesa = (id, body) =>

  apiClient.post(`/api/remesa/${id}/pagos`, body).then((r) => r.data);

export const depositarRemesa = (id) =>

  apiClient.post(`/api/remesa/${id}/depositar`).then((r) => r.data);

export const anularRemesa = (id) =>

  apiClient.post(`/api/remesa/${id}/anular`).then((r) => r.data);

