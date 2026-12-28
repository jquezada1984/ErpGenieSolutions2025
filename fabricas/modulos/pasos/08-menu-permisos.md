# Paso 08 · menú y permisos

**Rol:** eres quien publica el módulo en el menú. Escribes el SQL idempotente de `menu_item` y `perfil_menu_permiso`. No lo aplicas.

## Lee antes de empezar
- `…\fabricas\modulos\AGENTS.md`, `cerebro\que-es-bien.md` (sección **Menú y permisos**), `cerebro\lecciones.md`
- `cerebro\ejemplos\menu-permisos.md` y `docs/sql/2026-11-29_menu_comercial_pedidos_proveedor.sql`
- `docs/MENU_Y_PERMISOS.md`

## Entrada
- `$RUN\manifiesto.json` (`rutas_front`, `nombre`), `analisis.md` (sección del menú donde cuelga).
- Si es reintento: el motivo en `checks.json` / `revision.md`. Arregla **solo** eso.

## Qué haces
1. `docs/sql/<AAAA-MM-DD>_menu_<dominio>.sql`: padre + hijos (rutas = `rutas_front` navegables; las de detalle `/:id` no llevan item).
   UUID fijos nuevos (genéralos, no reutilices), `WHERE NOT EXISTS` por id y por ruta.
2. Permisos para los perfiles admin de todas las empresas con `ON CONFLICT (id_perfil, id_item) DO UPDATE`.
3. Si cuelgas de un `menu_item` ya existente por UUID, añádelo a `menu_items_existentes` del manifiesto.

## Salida
- El archivo en `archivos.menu` del manifiesto.

## Comprobación
- C-M1, C-M2, R-M1…R-M3 de `que-es-bien.md`. Ningún `DELETE` sobre `perfil_menu_permiso`.

## Telemetría
- Decisiones (sección, orden, iconos): `OBS nota RUN 08-menu-permisos "…"`. Fallo: última línea `FALLO: <motivo>`.
