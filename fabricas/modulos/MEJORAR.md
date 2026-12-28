# Cómo mejorar la fábrica

La fábrica se mejora con datos, no con intuición.

1. Cada 3–5 ejecuciones: `python fabricas\modulos\herramientas\obs.py resumen`.
2. Mira **la pieza que más falla** y sus últimos motivos. Arregla solo esa:
   - Falla un paso de agente por lo mismo dos veces → añade la regla a `cerebro/que-es-bien.md`
     o un ejemplo a `cerebro/ejemplos/`, y cítalo en `pasos/<paso>.md`.
   - Un error que 10-revisar encuentra a mano más de una vez → conviértelo en un check de `09-checks.py`.
   - Un check de 09 da falsos positivos → afínalo (o declara la excepción en el manifiesto) y anota por qué.
   - Un paso tarda mucho → mira su log; normalmente lee demasiado de Dolibarr o del repo.
3. Las notas `--tipo leccion` de las ejecuciones se pasan a `cerebro/lecciones.md` (una línea, con fecha).
4. Si cambia una regla del repo (`.cursor/rules/*.mdc`), actualiza `cerebro/contexto.md` y `cerebro/que-es-bien.md`.
5. No añadas pasos nuevos sin que `resumen` muestre un hueco que los justifique.
