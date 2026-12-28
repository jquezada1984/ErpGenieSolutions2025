"""Paso 11 · preparar salida para la puerta humana.

No aplica SQL, no hace commit ni push. Comprueba que 09 y 10 aprobaron y que estamos en la
rama de la fábrica, y escribe RUN/salida.md con: SQL a aplicar en orden, archivos por capa,
checklist de prueba EMPRESA/GLOBAL y el commit sugerido.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Dict, List

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
import fabrica_comun as fc  # noqa: E402

TITULOS = {"sql": "Tablas", "sp": "Stored procedures", "python": "Python (escritura)", "nest": "NestJS (lectura)",
           "gateway": "Gateway", "front": "Front", "menu": "Menú y permisos"}


def main() -> None:
    run = fc.run_dir()
    man = fc.cargar_manifiesto(run)
    problemas: List[str] = []

    checks_path = run / "checks.json"
    checks: Dict = json.loads(checks_path.read_text(encoding="utf-8-sig")) if checks_path.exists() else {}
    if not checks:
        problemas.append("falta checks.json (correr 09-checks)")
    elif not checks.get("ok"):
        problemas.append("09-checks tiene fallos pendientes")
    revision = run / "revision.md"
    if not revision.exists():
        problemas.append("falta revision.md (correr 10-revisar)")
    elif "VEREDICTO: APROBADO" not in revision.read_text(encoding="utf-8-sig"):
        problemas.append("10-revisar no aprobó")
    rama_actual = fc.git("rev-parse", "--abbrev-ref", "HEAD").stdout.strip()
    if man.get("rama") and rama_actual != man["rama"]:
        problemas.append(f"rama actual {rama_actual} ≠ rama de la fábrica {man['rama']}")
    if problemas:
        for p in problemas:
            print("  -", p)
        sys.exit(f"FALLO: no se puede preparar la salida: {problemas[0]}")

    sql_bd_path = run / "sql_vs_bd.json"
    sql_bd = json.loads(sql_bd_path.read_text(encoding="utf-8-sig")) if sql_bd_path.exists() else {}
    base = man.get("base")
    nuevos = set(fc.git("ls-files", "--others", "--exclude-standard").stdout.split())
    todos = fc.archivos(man, *fc.CAPAS)

    l: List[str] = [f"# Salida — {man.get('nombre', man.get('dominio', 'módulo'))} (Dolibarr `{man.get('modulo_dolibarr', '?')}`)", ""]
    l += [f"- Rama local: `{rama_actual}` (base `{(base or '?')[:10]}`)",
          f"- Servicios: Python `{man.get('servicios', {}).get('python')}`, Nest `{man.get('servicios', {}).get('nest')}`",
          f"- Checks: {checks.get('total', 0)} OK · revisión: APROBADO", ""]

    omitidos = checks.get("omitidos") or []
    if omitidos:
        l += ["> **Atención:** la compilación TypeScript **no se verificó** (`--sin-build`). Levanta Docker y corre",
              "> `npx tsc --noEmit` en el front y en el Nest antes de hacer merge.", ""]

    l += ["## 1. SQL a aplicar (en este orden, lo haces tú)", ""]
    n = 1
    for capa in ("sql", "sp", "menu"):
        for rel in fc.archivos(man, capa):
            l.append(f"{n}. `{rel}` — {TITULOS[capa]}")
            n += 1
    objetos = sql_bd.get("objetos") or []
    if objetos:
        l += ["", "Efecto esperado (según 03, contra la BD actual):", ""]
        l += [f"- {o['tipo']} `{o['nombre']}`: {o['accion']}" for o in objetos]
    for a in sql_bd.get("avisos") or []:
        l.append(f"- AVISO: {a}")

    l += ["", "## 2. Prueba manual multiempresa", ""]
    rutas = man.get("rutas_front") or []
    l += [f"Tras aplicar el SQL y reiniciar `{man.get('servicios', {}).get('nest')}` y `{man.get('servicios', {}).get('python')}` (y el gateway):", "",
          "**Usuario EMPRESA** (alcance «Solo su empresa»):",
          "- [ ] Ve el menú del módulo (superior y lateral).",
          "- [ ] No ve combo de empresas; el listado solo trae datos de su empresa.",
          "- [ ] Crear → aparece en el listado; acciones de estado funcionan.",
          "- [ ] Forzar otra `id_empresa` (cabecera o variable GraphQL) devuelve error, no datos.",
          "",
          "**Usuario GLOBAL** (alcance «Todas las empresas»):",
          "- [ ] Sin empresa seleccionada: aviso «Seleccione una empresa…», no lista.",
          "- [ ] Con empresa A y luego B: cada listado solo trae lo de esa empresa; lo creado en A no aparece en B.",
          "- [ ] La numeración es independiente por empresa.", ""]
    if rutas:
        l += ["Rutas: " + ", ".join(f"`{r}`" for r in rutas), ""]

    l += ["## 3. Archivos por capa", ""]
    for capa in fc.CAPAS:
        lista = fc.archivos(man, capa)
        if lista:
            l.append(f"**{TITULOS[capa]}**")
            l += [f"- `{r}`" + (" (nuevo)" if r in nuevos or not fc.existe_en_base(base, r) else "") for r in lista]
            l.append("")
    extra = checks.get("fuera_de_manifiesto") or []
    if extra:
        l += ["**Cambiados fuera del manifiesto (revisar antes de incluirlos):**"] + [f"- `{e}`" for e in extra] + [""]

    l += ["## 4. Commit / push / merge (lo haces tú)", "", "```powershell",
          "git add " + " ".join(f'"{r}"' for r in todos),
          f'git commit -m "feat({man.get("dominio", "modulo")}): portar {man.get("nombre", "")} (inspirado en Dolibarr {man.get("modulo_dolibarr", "")})"',
          f"git push -u origin {rama_actual}", "```", ""]

    (run / "salida.md").write_text("\n".join(l), encoding="utf-8")
    print("\n".join(l))
    print(f"OK: salida preparada en {run / 'salida.md'} — esperando OK de la persona")


if __name__ == "__main__":
    main()
