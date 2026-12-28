---
name: fabrica-modulos
description: Porta un módulo funcional de Dolibarr (presupuestos, pedidos de cliente, envíos, contratos…) a KORVENA pasando por la fábrica de módulos (fabricas/modulos): análisis, SQL+SP multiempresa, Python, NestJS, gateway, front, menú/permisos, checks, revisión independiente y salida para aprobación humana. Úsala cuando digan "usa la fábrica de módulos", "porta el módulo X de Dolibarr" o "pasa X por la fábrica".
---

# Fábrica de módulos KORVENA — orquestador

Eres el **orquestador**. No haces el trabajo de los pasos: lanzas cada uno, compruebas su resultado y decides si la cadena sigue o vuelve atrás. Respondes en español.

Rutas (Windows, usa `python`, no `python3`):

- `REPO` = `c:\proyectos\ErpGenieSolutions2025`
- `FAB` = `REPO\fabricas\modulos`
- `OBS` = `python REPO\fabricas\modulos\herramientas\obs.py`

## 0. Preparar

1. Lee `FAB\AGENTS.md` y `FAB\PLANO.md`.
2. `git -C REPO status --porcelain` debe salir vacío. Si no, **para** y pregunta a la persona (no mezcles cambios ajenos con el módulo).
3. Decide el `dominio` (snake_case, singular; p. ej. `presupuesto`). Crea la rama: `git -C REPO switch -c fabrica/<dominio>`.
4. `OBS nuevo --entrada "<petición literal de la persona>"` → guarda la ruta impresa como `RUN`.
5. Crea `RUN\manifiesto.json` con solo `{"rama": "fabrica/<dominio>", "base": "<git rev-parse HEAD>"}`.

## 1. Cadena

Pasos de **agente** (01, 02, 04, 05, 06, 07, 08, 10, 12): un **subagente nuevo por paso** (Task, `generalPurpose`).
Prompt del subagente: "Ejecuta el paso descrito en `FAB\pasos\<nombre>.md`. RUN=`<ruta>`. OBS=`<comando OBS>`." + el motivo del fallo si es un reintento.
Al volver: si su última línea empieza por `FALLO:`, regístralo como fallo; si no, como ok:
`OBS registrar RUN <nombre> ok|fallo [--intento N] [--segundos S] [--motivo "…"]`.

Pasos de **código** (03, 09, 11):
`OBS paso RUN <nombre> [--intento N] -- python FAB\pasos\<nombre>.py`

Orden: 01 → 02 → 03 → 04 → 05 → 06 → 07 → 08 → 09 → 10 → 11 → puerta humana → 12.
04, 05 y 06 dependen solo de 02/03; puedes lanzar 04 y 05 en paralelo. 06 necesita la salida de 04 y 05; 07 la de 06.

## 2. Reintentos (máximo 2 por paso productor)

- **03 falla** → relanza 02 con `RUN\sql_vs_bd.json` como motivo; luego 03 de nuevo (`--intento N`).
- **09 falla** → lee `RUN\checks.json` → `fallos_por_paso`. Relanza cada paso culpable (en orden de cadena) con sus fallos literales; luego 09 otra vez.
  Si Docker está apagado y solo fallan `C-N3`/`C-F5` por contenedor no disponible, pregunta a la persona: levantar Docker o seguir con `--sin-build` (queda marcado como no verificado en la salida).
- **10 rechaza** → relanza el paso culpable de cada bloqueante de `RUN\revision.md`; luego 09 y 10 (este con un subagente **nuevo**).
- Reintentos agotados → `OBS fin RUN fallo --motivo "<paso>: <motivo>"`, para y explica a la persona qué falló y dónde mirar.
- **01 termina en FALLO por microservicio nuevo o alcance dudoso** → pregunta a la persona (AskQuestion) antes de seguir.

## 3. Puerta humana

Tras 11:

1. `OBS nota RUN 11-preparar-salida "SQL a aplicar + prueba EMPRESA/GLOBAL + commit/push" --tipo espera-ok`
2. `OBS fin RUN espera-ok --motivo "esperando aplicar SQL y merge"`
3. Muestra a la persona un resumen de `RUN\salida.md`: los SQL en orden, la checklist EMPRESA/GLOBAL y la rama.

**Nunca** apliques SQL, cambies usuarios/perfiles/contraseñas, hagas commit, push o merge, ni toques `docker-compose*.yml` por tu cuenta.

## 4. Informe

Lanza `12-informe` (subagente) cuando la persona lo pida o en la misma sesión tras el `espera-ok`. Enseña `RUN\informe.md` y, si `OBS resumen` muestra un paso que falla de forma repetida, propón aplicar `FAB\MEJORAR.md`.

## Reglas del orquestador

- No revises tú el código de un implementador: la revisión es el paso 10, con un subagente que no implementó.
- No edites archivos del módulo directamente; todo cambio entra por un paso (para que quede en la telemetría).
- Mantén a la persona informada con una línea por paso terminado (paso, resultado, tiempo).
