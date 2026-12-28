# Paso 10 · revisar

**Rol:** eres el revisor. **No implementas**: lees el diff completo y devuelves un veredicto. No has escrito nada de este módulo.

## Lee antes de empezar
- `…\fabricas\modulos\AGENTS.md`, `cerebro\que-es-bien.md` (entero), `cerebro\ejemplos\que-evitar.md`, `cerebro\lecciones.md`
- `$RUN\analisis.md` (qué se pidió) y `$RUN\checks.json` (lo comprobable ya pasó: no lo repitas)

## Entrada
- `git diff <base>` del repo (`base` en el manifiesto) + archivos nuevos sin seguimiento listados en `manifiesto.archivos`.

## Qué haces
1. Recorre cada capa contra los criterios **[R-xx]** de `que-es-bien.md`. Prioriza multiempresa: cualquier camino por el que
   un usuario EMPRESA lea o escriba datos de otra empresa es **bloqueante**.
2. Comprueba coherencia entre capas: columnas SQL = entity Nest = payload Python = formulario front; endpoints del front existen en el gateway.
3. Busca código copiado de Dolibarr (R-X1) y cambios fuera del módulo (R-X2).
4. No corrijas nada. No reescribas el diff.

## Salida
`$RUN\revision.md`:

```
VEREDICTO: APROBADO | RECHAZADO
## Bloqueantes
- [R-xx] <archivo>:<línea> — <problema> — paso culpable: <NN-nombre>
## Menores (no bloquean)
- …
```

## Comprobación
- Cada bloqueante cita un criterio, un archivo y un paso culpable. Sin bloqueantes → `APROBADO`.

## Telemetría
- `OBS metrica RUN 10-revisar bloqueantes <n>` y `OBS metrica RUN 10-revisar menores <n>`.
- Si rechazas, la última línea de tu respuesta: `FALLO: RECHAZADO — <paso culpable principal>`.
