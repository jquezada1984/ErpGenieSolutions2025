// Cargar variables de entorno
require('dotenv').config();

const fastify = require('fastify')({
  logger: {
    level: 'info',
    transport: {
      target: 'pino-pretty',
      options: {
        colorize: true,
        translateTime: 'HH:MM:ss Z',
        ignore: 'pid,hostname'
      }
    }
  },
  trustProxy: true
});
const terceroPython = require('./services/terceroPython');
const { buildFastifyErrorReply } = require('./utils/sanitize-gateway-error');

const corsOriginList = (process.env.CORS_ORIGIN?.split(',') ?? [])
  .map((o) => o.trim())
  .filter(Boolean);

if (corsOriginList.length === 0) {
  console.error('❌ ERROR: CORS_ORIGIN debe estar definido en .env (orígenes separados por coma).');
  process.exit(1);
}

// Configuración (puerto 3002 para coincidir con el frontend y Docker)
const config = {
  port: process.env.GATEWAY_PORT || 3002,
  pythonService: process.env.PYTHON_SERVICE_URL,
  nestjsService: process.env.NESTJS_SERVICE_URL,
  menuService: process.env.MENU_SERVICE_URL, // Agregar servicio de menú
  cors: {
    origin: corsOriginList,
    credentials: true,
  },
};

// Debug: Imprimir variables de entorno
console.log('🔍 DEBUG - Variables de entorno:');
console.log('process.env.PYTHON_SERVICE_URL:', process.env.PYTHON_SERVICE_URL);
console.log('process.env.NESTJS_SERVICE_URL:', process.env.NESTJS_SERVICE_URL);
console.log('process.env.MENU_SERVICE_URL:', process.env.MENU_SERVICE_URL); // Agregar
console.log('process.env.GATEWAY_PORT:', process.env.GATEWAY_PORT);
console.log('process.env.CORS_ORIGIN:', process.env.CORS_ORIGIN);
console.log('process.env.NODE_ENV:', process.env.NODE_ENV);
console.log('---');

// Validar variables de entorno requeridas
if (!config.pythonService) {
  console.error('❌ ERROR: PYTHON_SERVICE_URL no está configurado en las variables de entorno');
  console.error('Valor actual:', process.env.PYTHON_SERVICE_URL);
  process.exit(1);
}

if (!config.nestjsService) {
  console.error('❌ ERROR: NESTJS_SERVICE_URL no está configurado en las variables de entorno');
  console.error('Valor actual:', process.env.NESTJS_SERVICE_URL);
  process.exit(1);
}

if (!config.menuService) {
  console.error('❌ ERROR: MENU_SERVICE_URL no está configurado en las variables de entorno');
  console.error('Valor actual:', process.env.MENU_SERVICE_URL);
  process.exit(1);
}

// Registrar plugins
fastify.register(require('@fastify/cors'), config.cors);
fastify.register(require('@fastify/helmet'));
fastify.register(require('@fastify/multipart'), {
  limits: {
    fileSize: 10 * 1024 * 1024, // 10MB
  },
});

// Registrar rutas
fastify.register(require('./routes/empresas'), { prefix: '/api' });
fastify.register(require('./routes/perfil'), { prefix: '/api' });
fastify.register(require('./routes/sucursal'), { prefix: '/api' });
fastify.register(require('./routes/tercero'), { prefix: '/api' });
fastify.register(require('./routes/socio'), { prefix: '/api' });
fastify.register(require('./routes/contacto'), { prefix: '/api' });
fastify.register(require('./routes/item'), { prefix: '/api' });
fastify.register(require('./routes/banco-caja'), { prefix: '/api' });
fastify.register(require('./routes/gasto'), { prefix: '/api' });
fastify.register(require('./routes/comercial'), { prefix: '/api' });
fastify.register(require('./routes/inventario'), { prefix: '/api' });

fastify.register(require('./routes/menu'), { prefix: '/api' });
fastify.register(require('./routes/usuarios'), { prefix: '/api' });
fastify.register(require('./routes/health'), { prefix: '/api' });
fastify.register(require('./routes/graphql'), { prefix: '' });
fastify.register(require('./routes/media'), { prefix: '/api' });
fastify.register(require('./routes/directorio'), { prefix: '/api' });
fastify.register(require('./routes/contabilidad'), { prefix: '/api' });
fastify.register(require('./routes/financiero'), { prefix: '/api' });
fastify.register(require('./routes/documentos'), { prefix: '/api' });
fastify.register(require('./routes/catalogos'), { prefix: '/api' });
fastify.register(require('./routes/config'), { prefix: '/api' });
fastify.register(require('./routes/estadoArchivo'), { prefix: '/api' });

fastify.post('/api/terceros', async (request, reply) => {
  return terceroPython.crearTercero(request.body, request);
});

// Serializador personalizado para respuestas consistentes
fastify.setSerializerCompiler(({ schema, method, url, httpStatus }) => {
  return function (data) {
    if (Buffer.isBuffer(data)) return data;
    if (typeof data === 'string') return data;
    // Si ya es una respuesta estructurada, devolverla tal como está
    if (data && typeof data === 'object' && data.hasOwnProperty('success')) {
      return JSON.stringify(data);
    }
    // Si no, envolverla en el formato estándar
    return JSON.stringify({
      success: true,
      data: data,
      timestamp: new Date().toISOString()
    });
  };
});

// Hook para manejo de errores (en producción: mensajes genéricos al cliente)
fastify.setErrorHandler((error, request, reply) => {
  fastify.log.error({ err: error, url: request.url, method: request.method });
  const { statusCode, body } = buildFastifyErrorReply(error);
  reply.status(statusCode).send(body);
});

// Hook para logging de requests
fastify.addHook('onRequest', (request, reply, done) => {
  fastify.log.info({
    method: request.method,
    url: request.url,
    ip: request.ip,
    userAgent: request.headers['user-agent']
  });
  done();
});

// Hook para logging de responses
fastify.addHook('onResponse', (request, reply, done) => {
  fastify.log.info({
    method: request.method,
    url: request.url,
    statusCode: reply.statusCode,
    responseTime: reply.getResponseTime()
  });
  done();
});

// Iniciar servidor
const start = async () => {
  try {
    await fastify.listen({ 
      port: config.port, 
      host: '0.0.0.0' 
    });
    
    console.log('🚀 API Gateway ejecutándose en: http://localhost:' + config.port);
    console.log('📊 Configuración:');
    console.log(`   - Puerto: ${config.port}`);
    console.log(`   - Python Service: ${config.pythonService}`);
    console.log(`   - NestJS Service: ${config.nestjsService}`);
    console.log('==================================================');
    console.log('📡 Endpoints disponibles:');
    console.log(`   - GET  /api/empresas`);
    console.log(`   - GET  /api/empresas/:id`);
    console.log(`   - POST /api/empresas`);
    console.log(`   - PUT  /api/empresas/:id`);
    console.log(`   - DELETE /api/empresas/:id`);
    console.log(`   - GET  /api/perfiles`);
    console.log(`   - GET  /api/perfiles/:id`);
    console.log(`   - POST /api/perfiles`);
    console.log(`   - PUT  /api/perfiles/:id`);
    console.log(`   - DELETE /api/perfiles/:id`);
    console.log(`   - PUT  /api/perfiles/:id/estado`);
    console.log(`   - GET  /api/empresas/:empresaId/perfiles`);
    console.log(`   - POST /api/sucursales`);
    console.log(`   - PUT  /api/sucursales/:id`);
    console.log(`   - DELETE /api/sucursales/:id`);
    console.log(`   - PATCH /api/sucursales/:id/estado`);
    console.log(`   - POST /api/menu-secciones`);
    console.log(`   - PUT  /api/menu-secciones/:id`);
    console.log(`   - DELETE /api/menu-secciones/:id`);
    console.log(`   - POST /api/menu-items`);
    console.log(`   - PUT  /api/menu-items/:id`);
    console.log(`   - DELETE /api/menu-items/:id`);
    console.log(`   - GET  /api/health`);
    console.log(`   - GET  /api/status`);
    console.log('==================================================');
    
  } catch (err) {
    fastify.log.error(err);
    process.exit(1);
  }
};

start(); 