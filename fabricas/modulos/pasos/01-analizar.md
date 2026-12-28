# Paso 01 · analizar

**Rol:** eres el analista funcional. Lees el módulo de Dolibarr y decides **qué** se porta y **dónde** vive en KORVENA. No escribes código.

## Lee antes de empezar
- `c:\proyectos\ErpGenieSolutions2025\fabricas\modulos\AGENTS.md`
- `…\fabricas\modulos\cerebro\contexto.md` (servicios existentes, mapeo Dolibarr → KORVENA)
- `…\fabricas\modulos\cerebro\lecciones.md`
- En Dolibarr (`C:\proyectos\dolibarcodigo\dolibarr-develop\htdocs`): `install/mysql/tables/llx_<tabla>*.sql`,
  `<modulo>/class/*.class.php` (solo constantes `STATUS_*` y firmas de `create/validate/cancel/…`),
  `langs/es_ES/<modulo>.lang`, `core/modules/mod<Modulo>.class.php` (`rights`). Lee lo justo: no recorras todo el módulo.
- En KORVENA: busca si ya existe algo del dominio (`docs/sql/`, `*/migrations/`, servicios, `frontReact/src/views/`).

## Entrada
- El módulo pedido (texto de la persona) en `$RUN\entrada.txt`.
- `$RUN\manifiesto.json` con `rama` y `base` ya rellenados por el orquestador.

## Qué haces
1. Identifica tablas, estados, acciones (crear, validar, anular, cerrar…) y pantallas (listado, ficha, nuevo) del módulo Dolibarr.
2. Recorta un **MVP**: cabecera + líneas + 2–4 acciones de estado + listado/nuevo/detalle. Lo demás va a "Fuera del MVP".
3. Decide el servicio destino: extender uno existente (`servicios.python` / `servicios.nest`) del mismo dominio.
   Si hace falta un microservicio nuevo, **no lo decidas tú**: `OBS nota RUN 01-analizar "…" --tipo espera-ok` y termina con `FALLO: requiere microservicio nuevo (OK de la persona)`.
4. Comprueba dependencias en KORVENA (terceros, ítems, impuestos, monedas…) y anota cuáles reutilizas.
5. Rellena el manifiesto.

## Salida
- `$RUN\analisis.md`: resumen del módulo Dolibarr, entidades y campos propuestos (en español, ya mapeados),
  estados y transiciones, acciones, pantallas, dependencias KORVENA, "Fuera del MVP", riesgos.
- `$RUN\manifiesto.json` con: `modulo_dolibarr`, `nombre`, `dominio`, `servicios`, `prefijo_sp`
  (`sp_<abrev_servicio>_<dominio>_`, p. ej. `sp_com_presupuesto_`), `tablas_hijas`, `queries_graphql`,
  `rutas_front`, `front_subcomponentes` (vacío si aún no se sabe), `archivos` con listas vacías.
  No toques `rama` ni `base`.

## Comprobación
- `analisis.md` no contiene código ni SQL copiado de Dolibarr.
- Toda entidad del análisis tiene `id_empresa` o es hija declarada en `tablas_hijas`.
- `rutas_front` y `queries_graphql` no chocan con existentes (busca en `Router.tsx` y `gateway-api/src/routes/graphql.js`).

## Telemetría
- Cada decisión propia (recorte del MVP, servicio destino, nombre del dominio): `OBS nota RUN 01-analizar "…"`.
- Si no puedes completar el paso, la última línea de tu respuesta empieza por `FALLO:` y dice el motivo.
