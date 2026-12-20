/**
 * Proxy escritura Comercial → ComercialPython (pedidos a proveedor).
 */
const axios = require('axios');
const { ctxHeaders } = require('../utils/requestContext');

const BASE_URL = process.env.COMERCIAL_PY_BASE_URL || 'http://comercial-python-service:3020';
const TIMEOUT = parseInt(process.env.COMERCIAL_PY_TIMEOUT || '15000', 10);

const http = axios.create({
  baseURL: BASE_URL,
  timeout: TIMEOUT,
});

async function crearPedidoProveedor(body, req) {
  const headers = await ctxHeaders(req, body || {});
  const res = await http.post('/api/pedidos-proveedor', body || {}, { headers });
  return res.data;
}

async function validarPedidoProveedor(id, req) {
  const headers = await ctxHeaders(req, {});
  const res = await http.post(
    `/api/pedidos-proveedor/${encodeURIComponent(id)}/validar`,
    {},
    { headers },
  );
  return res.data;
}

async function anularPedidoProveedor(id, req) {
  const headers = await ctxHeaders(req, {});
  const res = await http.post(
    `/api/pedidos-proveedor/${encodeURIComponent(id)}/anular`,
    {},
    { headers },
  );
  return res.data;
}

async function recepcionDesdePedido(id, body, req) {
  const headers = await ctxHeaders(req, body || {});
  const res = await http.post(
    `/api/pedidos-proveedor/${encodeURIComponent(id)}/recepcion`,
    body || {},
    { headers },
  );
  return res.data;
}

module.exports = {
  crearPedidoProveedor,
  validarPedidoProveedor,
  anularPedidoProveedor,
  recepcionDesdePedido,
};
