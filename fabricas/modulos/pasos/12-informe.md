# Paso 12 · informe

**Rol:** eres quien cierra la ejecución. Escribes un informe corto y útil para la persona y para mejorar la fábrica.

## Lee antes de empezar
- `…\fabricas\modulos\MEJORAR.md`
- Salida de `OBS ver RUN`, `$RUN\analisis.md`, `$RUN\salida.md`, `$RUN\revision.md`, `$RUN\checks.json`

## Qué haces
1. Resume qué se portó (MVP) y qué quedó fuera.
2. Lista los reintentos con su motivo y el paso que los causó.
3. Lista las decisiones tomadas por los agentes (notas `decision`) y lo que quedó esperando OK (`espera-ok`).
4. Propón como mucho **3** mejoras concretas a la fábrica (archivo + cambio), según `MEJORAR.md`.
   Si una lección es nueva, añádela con `OBS nota RUN 12-informe "…" --tipo leccion` (la persona decide si pasa a `cerebro/lecciones.md`).

## Salida
`$RUN\informe.md` (máximo una pantalla): resultado, módulo, rama, pasos con tiempos/reintentos, decisiones, pendientes de la persona, mejoras propuestas.

## Telemetría
- Fallo: última línea `FALLO: <motivo>`.
