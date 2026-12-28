# Fábrica de módulos (para la persona)

Porta un módulo de Dolibarr a KORVENA respetando multiempresa, SP y el patrón de microservicios.

## Lanzarla

En el chat de Cursor:

> Usa la fábrica de módulos para portar **presupuestos** (`propal`) de Dolibarr.

El agente carga la skill `fabrica-modulos`, crea una rama local `fabrica/<dominio>` y ejecuta los pasos de `PLANO.md`.

## Qué te toca a ti

Cuando termine verás `fabricas\modulos\runs\<id>\salida.md` con:

1. Los SQL a aplicar **en orden** (tablas → SP → menú/permisos).
2. La checklist de prueba con un usuario **EMPRESA** y uno **GLOBAL**.
3. Los archivos cambiados por capa, para revisar y hacer commit/push/merge.

La fábrica nunca aplica SQL ni hace push por su cuenta.

## Ver cómo va

```powershell
python fabricas\modulos\herramientas\obs.py ver fabricas\modulos\runs\<id>
python fabricas\modulos\herramientas\obs.py resumen
```

Para mejorarla: `MEJORAR.md`.
