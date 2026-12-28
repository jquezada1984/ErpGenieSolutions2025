# PLANO — cadena de la fábrica de módulos

`RUN` = carpeta de la ejecución (`fabricas\modulos\runs\<id>`), creada con `obs.py nuevo`.
`OBS` = `python c:\proyectos\ErpGenieSolutions2025\fabricas\modulos\herramientas\obs.py`.
`PASOS` = `c:\proyectos\ErpGenieSolutions2025\fabricas\modulos\pasos`.

## Contrato entre pasos: `RUN\manifiesto.json`

Lo crea `01-analizar` y cada paso añade lo suyo. Los pasos de código (03, 09, 11) solo leen esto.

```json
{
  "modulo_dolibarr": "propal",
  "nombre": "Presupuestos",
  "dominio": "presupuesto",
  "rama": "fabrica/presupuesto",
  "base": "<sha de git rev-parse HEAD al empezar>",
  "servicios": { "python": "ComercialPython", "nest": "ComercialNestJs" },
  "prefijo_sp": "sp_com_presupuesto_",
  "tablas_hijas": { "presupuesto_linea": "presupuesto" },
  "menu_items_existentes": [],
  "queries_graphql": ["presupuestos", "presupuesto"],
  "rutas_front": ["/comercial/presupuestos"],
  "front_subcomponentes": [],
  "archivos": { "sql": [], "sp": [], "python": [], "nest": [], "gateway": [], "front": [], "menu": [] }
}
```

Rutas de `archivos.*` relativas a la raíz del repo, con `/`.

## Cadena

| # | Paso | Tipo | Entra | Sale | Si falla |
|---|---|---|---|---|---|
| 01 | `01-analizar` | agente | módulo Dolibarr pedido | `analisis.md`, `manifiesto.json` | termina en `fallo` (alcance no claro → preguntar) |
| 02 | `02-disenar-sql` | agente | análisis | `docs/sql/AAAA-MM-DD_<dominio>.sql`, `docs/sql/sp/sp_*.sql` | — |
| 03 | `03-verificar-sql` | código | SQL + BD (solo lectura) | `sql_vs_bd.json` | vuelve a 02 |
| 04 | `04-python` | agente | SP | rutas/servicios/`utils/sp.py` + tests | — |
| 05 | `05-nest` | agente | tablas | entities + resolver/service de lectura | — |
| 06 | `06-gateway` | agente | endpoints 04 y queries 05 | services/routes gateway + enrutado GraphQL | — |
| 07 | `07-front` | agente | gateway | `_apis_`, vistas, rutas lazy | — |
| 08 | `08-menu-permisos` | agente | rutas front | `docs/sql/AAAA-MM-DD_menu_<dominio>.sql` | — |
| 09 | `09-checks` | código | manifiesto + diff git | `checks.json` | vuelve al paso que indica cada check |
| 10 | `10-revisar` | agente (otro) | todo el diff | `revision.md` (APROBADO / RECHAZADO + paso culpable) | vuelve al paso culpable |
| 11 | `11-preparar-salida` | código | manifiesto + checks + revisión | `salida.md` | vuelve a 09 |
| — | **puerta humana** | persona | `salida.md` | aplica SQL, prueba EMPRESA/GLOBAL, commit/push/merge | — |
| 12 | `12-informe` | agente | `eventos.jsonl` | `informe.md` | — |

Pasos de código: `OBS paso RUN <nombre> [--intento N] -- python PASOS\<nombre>.py`.
Pasos de agente: subagente con `PASOS\<nombre>.md` + la ruta de `RUN`; al terminar,
`OBS registrar RUN <nombre> ok|fallo [--intento N] [--motivo "…"]`.

## Reintentos

- Máximo **2 reintentos** por paso productor. El reintento recibe el motivo exacto del fallo
  (`logs\<paso>.log`, `checks.json` o `revision.md`).
- 03 falla → reintentar 02. 09 falla → reintentar el `paso` de cada check fallido (en orden de cadena)
  y volver a correr 09. 10 rechaza → reintentar el paso culpable, luego 09 y 10 otra vez.
- Agotados los reintentos: `OBS fin RUN fallo --motivo "<paso>: <motivo>"` y avisar a la persona.

## Puerta humana (`espera-ok`)

Tras 11: `OBS nota RUN 11-preparar-salida "<resumen>" --tipo espera-ok` y `OBS fin RUN espera-ok`.
La persona, siguiendo `salida.md`: aplica los SQL en orden, prueba con un usuario EMPRESA y uno GLOBAL,
y hace commit/push/merge. Después se lanza `12-informe` (puede ir en la misma sesión si la persona da el OK).

## Antes de empezar (lo hace el orquestador)

1. `git status --porcelain` vacío. Si no, parar y preguntar (no mezclar cambios ajenos).
2. `git switch -c fabrica/<dominio>` (rama local) y guardar `git rev-parse HEAD` como `base`.
