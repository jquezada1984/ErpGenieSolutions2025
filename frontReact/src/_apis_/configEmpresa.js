import axios from 'axios';
import { attachUnauthorizedInterceptor } from '../utils/sessionAuth';
import { applySessionHeaders } from '../utils/companyIdSesion';

const base = (import.meta.env.VITE_GATEWAY_URL || 'http://localhost:3002').replace(/\/$/, '');
const client = axios.create({ baseURL: `${base}/api/config` });
attachUnauthorizedInterceptor(client);

client.interceptors.request.use((config) => {
  applySessionHeaders(config);
  return config;
});

const unwrap = (res) => {
  const body = res.data;
  if (body && typeof body === 'object' && 'data' in body) return body.data;
  return body;
};

export const obtenerEmpresaConfig = async () => unwrap(await client.get('/empresa'));

export const guardarPanelesConfig = async (paneles) =>
  unwrap(await client.put('/empresa/paneles', { paneles }));

export const guardarAlertasConfig = async (alertas) =>
  unwrap(await client.put('/empresa/alertas', { alertas }));

export const guardarEmailsConfig = async (emails) =>
  unwrap(await client.put('/empresa/emails', { emails }));

export const obtenerSeguridadInstancia = async () =>
  unwrap(await client.get('/instancia/seguridad'));

export const guardarSeguridadInstancia = async (seguridad) =>
  unwrap(await client.put('/instancia/seguridad', { seguridad }));
