# Fábrica de módulos KORVENA

## Qué hace

Recibe **un módulo funcional de Dolibarr** (p. ej. `propal` = presupuestos, `expedition` = envíos)
y entrega **una rama local de KORVENA** con el módulo portado por capas:

SQL (tablas + SP) → Python (escritura) → NestJS (lectura GraphQL) → gateway → frontReact → menú y permisos,

más un `salida.md` con los SQL a aplicar y la checklist de prueba EMPRESA/GLOBAL.

La fábrica **no aplica SQL, no hace push ni merge**: eso es la puerta humana.

## Rutas fijas

| Qué | Ruta |
|---|---|
| Repo KORVENA | `c:\proyectos\ErpGenieSolutions2025` |
| Fábrica | `c:\proyectos\ErpGenieSolutions2025\fabricas\modulos` |
| Dolibarr (develop 25.0.0-beta, solo inspiración) | `C:\proyectos\dolibarcodigo\dolibarr-develop\htdocs` |
| Telemetría | `python fabricas\modulos\herramientas\obs.py …` (en Windows es `python`, no `python3`) |
| Ejecuciones | `fabricas\modulos\runs\<id>\` (ignorado por git) |

## Cómo se ejecuta

En Cursor: skill **`fabrica-modulos`** (`.cursor/skills/fabrica-modulos/SKILL.md`). Sigue `PLANO.md`.

## Reglas que no se saltan

1. **Multiempresa en todas las capas.** Ninguna tabla, SP, query, ruta ni pantalla sin `id_empresa`.
   Detalle comprobable en `cerebro/que-es-bien.md`.
2. **Quien implementa no revisa.** El paso `10-revisar` lo hace otro subagente que no escribió el código.
3. **Nada sale fuera sin OK de una persona:** aplicar SQL en la BD, cambiar datos de usuarios/perfiles,
   push, merge, tocar `docker-compose*.yml`, crear un microservicio nuevo.
4. **Máximo 2 reintentos por paso.** Al tercer fallo la ejecución termina en `fallo` con el motivo.
5. **Dolibarr es GPLv3: inspiración, no copia.** Se leen tablas, estados y reglas de negocio;
   no se pega código PHP/SQL/JS ni textos largos de Dolibarr.
6. **Alcance:** solo el módulo pedido. No refactorizar módulos existentes, no migrar Python legado a SP.
7. Responder y documentar en **español**.

## Mapa del cerebro

- `cerebro/que-es-bien.md` — criterios de calidad por capa (lo que revisa 09 y 10).
- `cerebro/contexto.md` — reglas del repo, patrones de referencia y mapeo Dolibarr → KORVENA.
- `cerebro/lecciones.md` — errores ya vistos; leer antes de cada paso.
- `cerebro/ejemplos/` — módulos buenos (y qué evitar) para copiar el patrón técnico.
