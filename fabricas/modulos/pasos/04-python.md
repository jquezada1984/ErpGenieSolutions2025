# Paso 04 · Python (escritura)

**Rol:** eres el desarrollador backend Python. Expones por REST las escrituras del módulo invocando **solo** los SP del paso 02.

## Lee antes de empezar
- `…\fabricas\modulos\AGENTS.md`, `cerebro\que-es-bien.md` (sección **Python**), `cerebro\lecciones.md`
- `cerebro\ejemplos\comercial-pedidos-proveedor.md` y los archivos Python que cita
- `.cursor/rules/acceso-bd-solo-sp.mdc`, `.cursor/rules/multiempresa-scope.mdc`

## Entrada
- `$RUN\manifiesto.json` (`servicios.python`, `archivos.sp`), los SP en `docs/sql/sp/`.
- Si es reintento: el motivo en `checks.json` / `revision.md`. Arregla **solo** eso.

## Qué haces
En `<servicios.python>/`:
1. `utils/sp.py`: un wrapper por SP (`SELECT <sp>(CAST(:p_id_empresa AS uuid), …)` vía `_exec_select_json`).
   Si el servicio no tiene `utils/context.py` / `_exec_select_json`, replica los de `ComercialPython`.
2. `services/<dominio>_service.py`: validación mínima de entrada + llamada al wrapper con `p_id_empresa` y `p_user_id`.
3. `api/<dominio>_routes.py`: Blueprint con POST/PUT/PATCH; `_require_ctx(body)` (contexto con `read_request_ctx` +
   `resolve_id_empresa` + `require_user_id`) y `_handle_db_error`. Regístralo en `app.py` con `url_prefix='/api'`.
4. `tests/test_<dominio>_service.py`: mocks del SP que verifican `p_id_empresa`, `p_user_id` y validaciones.
5. Ejecuta `python -m pytest -q tests` dentro de `<servicios.python>` y deja los tests en verde.

## Salida
- Archivos creados/modificados añadidos a `archivos.python` del manifiesto.
- En tu respuesta: lista de endpoints (`MÉTODO /api/…` → SP) para el paso 06.

## Comprobación
- C-P1…C-P4 y R-P1…R-P4 de `que-es-bien.md`.
- Nada de lecturas (GET) en Python: van por Nest.

## Telemetría
- Decisiones: `OBS nota RUN 04-python "…"`. Fallo: última línea `FALLO: <motivo>`.
