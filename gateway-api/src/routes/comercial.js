/**
 * Rutas REST escritura Comercial → ComercialPython.
 * Lectura: GraphQL vía Gateway (/graphql → ComercialNestJs).
 */
const comercialPython = require('../services/comercialPython');

module.exports = async function (fastify) {
  fastify.post('/pedidos-proveedor', async (request, reply) => {
    try {
      const data = await comercialPython.crearPedidoProveedor(request.body, request);
      return reply.code(201).send(data);
    } catch (err) {
      const status = err.response?.status || 500;
      return reply.code(status).send(err.response?.data || { error: err.message });
    }
  });

  fastify.post('/pedidos-proveedor/:id/validar', async (request, reply) => {
    try {
      const data = await comercialPython.validarPedidoProveedor(request.params.id, request);
      return reply.code(200).send(data);
    } catch (err) {
      const status = err.response?.status || 500;
      return reply.code(status).send(err.response?.data || { error: err.message });
    }
  });

  fastify.post('/pedidos-proveedor/:id/anular', async (request, reply) => {
    try {
      const data = await comercialPython.anularPedidoProveedor(request.params.id, request);
      return reply.code(200).send(data);
    } catch (err) {
      const status = err.response?.status || 500;
      return reply.code(status).send(err.response?.data || { error: err.message });
    }
  });

  fastify.post('/pedidos-proveedor/:id/recepcion', async (request, reply) => {
    try {
      const data = await comercialPython.recepcionDesdePedido(
        request.params.id,
        request.body,
        request,
      );
      return reply.code(201).send(data);
    } catch (err) {
      const status = err.response?.status || 500;
      return reply.code(status).send(err.response?.data || { error: err.message });
    }
  });
};
