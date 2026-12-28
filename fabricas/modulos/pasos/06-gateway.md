# Paso 06 · gateway

**Rol:** eres el desarrollador del gateway (Fastify). Conectas el front con Python (escritura) y Nest (lectura), propagando el contexto multiempresa.

## Lee antes de empezar
- `…\fabricas\modulos\AGENTS.md`, `cerebro\que-es-bien.md` (sección **Gateway**), `cerebro\lecciones.md`
- `gateway-api/src/utils/requestContext.js` (`ctxHeaders`, `resolveCtxHeaders`)
- `gateway-api/src/services/comercialPython.js`, `gateway-api/src/routes/comercial.js`, `gateway-api/src/routes/graphql.js`, `gateway-api/src/app.js`

## Entrada
- `$RUN\manifiesto.json` (`servicios`, `queries_graphql`), endpoints del paso 04 y queries del paso 05.
- Si es reintento: el motivo en `checks.json` / `revision.md`. Arregla **solo** eso.

## Qué haces
1. Si el servicio Python ya tiene `services/<servicio>Python.js` en el gateway, añade funciones ahí; si no, créalo siguiendo `comercialPython.js` (`await ctxHeaders(req, body)`).
2. Rutas POST/PUT/PATCH en `routes/<archivo del servicio>.js` (o uno nuevo registrado en `app.js` con prefijo `/api`).
3. En `routes/graphql.js`:
   - Añade las queries del dominio al predicado `is<Servicio>GraphqlQuery` del servicio (o crea uno) para enrutarlas al Nest.
   - Añade ese predicado a la validación de empresa: hoy `assertGastoEmpresaAlignment` solo cubre Gastos. Extiéndela de forma mínima
     (p. ej. `if (!isGastoGraphqlQuery(query) && !is<Dominio>GraphqlQuery(query)) return;`) sin cambiar su comportamiento para Gastos.
4. No toques `docker-compose*.yml` ni variables de entorno (si hicieran falta: `FALLO:` con `--tipo espera-ok`).

## Salida
- Archivos añadidos a `archivos.gateway` del manifiesto.
- En tu respuesta: tabla `MÉTODO /api/… → servicio` y queries enrutadas.

## Comprobación
- C-G1…C-G4 y R-G1, R-G2 de `que-es-bien.md`. `node --check` en cada `.js` tocado.

## Telemetría
- Decisiones: `OBS nota RUN 06-gateway "…"`. Fallo: última línea `FALLO: <motivo>`.
