"""Paso 09 · checks automáticos (criterios [C-xx] de cerebro/que-es-bien.md).

Revisa los archivos del manifiesto (y solo las líneas nuevas respecto a `base` cuando el
archivo ya existía) y compila lo tocado. Cada fallo indica el paso que debe reintentar.

  python 09-checks.py [RUN] [--sin-build]

--sin-build omite la compilación TypeScript (Docker apagado); queda anotado como aviso,
nunca como OK silencioso. Salida: RUN/checks.json. Código 1 si algún check falla.
"""
from __future__ import annotations

import re
import shutil
import subprocess
import sys
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Dict, List, Optional

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
import fabrica_comun as fc  # noqa: E402

PASO = {"S": "02-disenar-sql", "P": "04-python", "N": "05-nest", "G": "06-gateway",
        "F": "07-front", "M": "08-menu-permisos", "X": "01-analizar"}
PASO_CAPA = {"sql": "S", "sp": "S", "python": "P", "nest": "N", "gateway": "G", "front": "F", "menu": "M"}
UUID = r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"


@dataclass
class Resultado:
    criterio: str
    archivo: str
    ok: bool
    detalle: str
    paso: str = ""
    omitido: bool = False


R: List[Resultado] = []


def anotar(criterio: str, archivo: str, ok: bool, detalle: str = "", omitido: bool = False) -> None:
    R.append(Resultado(criterio, archivo, ok, detalle, PASO[criterio.split("-")[1][0]], omitido))


# ---------------------------------------------------------------- SQL

def bloques_create_table(texto: str):
    for m in re.finditer(r"CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?(?:public\.)?\"?(\w+)\"?\s*\(", texto, re.I):
        nivel, i = 1, m.end()
        while i < len(texto) and nivel:
            nivel += {"(": 1, ")": -1}.get(texto[i], 0)
            i += 1
        yield m.group(1).lower(), texto[m.end():i - 1]


def checks_sql(man: Dict) -> None:
    hijas = {k.lower(): v.lower() for k, v in (man.get("tablas_hijas") or {}).items()}
    prefijo = (man.get("prefijo_sp") or "").lower()
    textos = {rel: fc.sin_comentarios_sql(fc.leer(rel)) for rel in fc.archivos(man, "sql", "sp") if (fc.REPO / rel).exists()}
    todo = "\n".join(textos.values())
    for rel, texto in textos.items():
        for tabla, cuerpo in bloques_create_table(texto):
            con_empresa = re.search(r"\bid_empresa\s+uuid\b[^,]*\bNOT\s+NULL", cuerpo, re.I) is not None
            if con_empresa:
                anotar("C-S1", rel, True, tabla)
            elif tabla in hijas:
                padre = hijas[tabla]
                ok = re.search(rf"REFERENCES\s+(?:public\.)?{padre}\b", cuerpo, re.I) is not None
                anotar("C-S1", rel, ok, f"{tabla} es hija de {padre}" + ("" if ok else " pero no tiene REFERENCES a ella"))
            else:
                anotar("C-S1", rel, False, f"{tabla}: falta id_empresa uuid NOT NULL (o declararla en tablas_hijas)")
            if con_empresa:
                uniques = re.findall(r"UNIQUE\s*\(([^)]*)\)", cuerpo, re.I)
                uniques += re.findall(rf"CREATE\s+UNIQUE\s+INDEX[^;]*?ON\s+(?:public\.)?{tabla}\s*(?:USING\s+\w+\s*)?\(([^)]*)\)", todo, re.I)
                malos = [u for u in uniques if "id_empresa" not in u.lower()]
                if re.search(r"^\s*\w+\s+[^,\n]*\bUNIQUE\b(?!\s*\()", cuerpo, re.I | re.M):
                    malos.append("UNIQUE en línea de columna")
                anotar("C-S2", rel, not malos, f"{tabla}: UNIQUE sin id_empresa: {malos}" if malos else tabla)
            faltan = [c for c in ("created_by", "updated_by", "created_at", "updated_at")
                      if not re.search(rf"^\s*{c}\b", cuerpo, re.I | re.M)
                      and not re.search(rf"ADD\s+(?:COLUMN\s+)?(?:IF\s+NOT\s+EXISTS\s+)?{c}\b", todo, re.I)]
            anotar("C-S3", rel, not faltan, f"{tabla}: faltan {faltan}" if faltan else tabla)
        for m in re.finditer(r"CREATE\s+(?:OR\s+REPLACE\s+)?(?:FUNCTION|PROCEDURE)\s+(?:public\.)?(\w+)\s*\(", texto, re.I):
            nombre = m.group(1).lower()
            if not nombre.startswith("sp_"):
                continue
            nivel, i = 1, m.end()
            while i < len(texto) and nivel:
                nivel += {"(": 1, ")": -1}.get(texto[i], 0)
                i += 1
            args = texto[m.end():i - 1]
            ok_emp = re.search(r"\bp_id_empresa\s+uuid\b", args, re.I) is not None
            ok_pre = not prefijo or nombre.startswith(prefijo)
            detalle = nombre
            if not ok_emp:
                detalle += ": falta parámetro p_id_empresa uuid"
            if not ok_pre:
                detalle += f": no empieza por {prefijo}"
            anotar("C-S4", rel, ok_emp and ok_pre, detalle)
    for rel in fc.archivos(man, "sql", "sp", "menu"):
        if not (fc.REPO / rel).exists():
            continue
        texto = fc.sin_comentarios_sql(fc.leer(rel))
        malos = re.findall(r"\b(DROP\s+TABLE|TRUNCATE)\b", texto, re.I)
        malos += [d for d in re.findall(r"DELETE\s+FROM[^;]*;", texto, re.I | re.S) if not re.search(r"\bWHERE\b", d, re.I)]
        anotar("C-S5" if rel not in fc.archivos(man, "menu") else "C-M1", rel, not malos,
               f"sentencias destructivas: {[' '.join(x.split())[:60] for x in malos]}" if malos else "sin sentencias destructivas")


def checks_menu(man: Dict) -> None:
    existentes = {u.lower() for u in man.get("menu_items_existentes") or []}
    for rel in fc.archivos(man, "menu"):
        if not (fc.REPO / rel).exists():
            continue
        texto = fc.sin_comentarios_sql(fc.leer(rel))
        tiene = "perfil_menu_permiso" in texto and re.search(r"ON\s+CONFLICT\s*\(\s*id_perfil\s*,\s*id_item\s*\)", texto, re.I)
        anotar("C-M1", rel, bool(tiene), "INSERT perfil_menu_permiso con ON CONFLICT (id_perfil, id_item)"
               if tiene else "falta INSERT en perfil_menu_permiso con ON CONFLICT (id_perfil, id_item)")
        sentencias = texto.split(";")
        nuevos = set()
        for s in sentencias:
            if re.search(r"INSERT\s+INTO\s+(?:public\.)?menu_item\b", s, re.I):
                u = re.search(UUID, s)
                if u:
                    nuevos.add(u.group(0).lower())
        con_permiso = set()
        for s in sentencias:
            if re.search(r"INSERT\s+INTO\s+(?:public\.)?perfil_menu_permiso\b", s, re.I):
                con_permiso |= {u.lower() for u in re.findall(UUID, s)}
        sin = sorted(nuevos - con_permiso - existentes)
        anotar("C-M2", rel, bool(nuevos) and not sin,
               f"items sin permiso: {sin}" if sin else (f"{len(nuevos)} items con permiso" if nuevos else "no se encontró ningún INSERT INTO menu_item"))


# ---------------------------------------------------------------- Python

SQL_PROHIBIDO = [
    (re.compile(r"\b(INSERT\s+INTO|DELETE\s+FROM)\b", re.I), "SQL de escritura embebido"),
    (re.compile(r"\bUPDATE\s+[\w.\"]+\s+SET\b", re.I), "UPDATE embebido"),
    (re.compile(r"\bSELECT\b(?!\s+(?:\*\s+FROM\s+)?(?:public\.)?(?:sp_|fn_))"), "SELECT que no invoca sp_/fn_"),
    (re.compile(r"\.session\.(add|add_all|delete|merge|bulk_\w+)\("), "escritura ORM"),
    (re.compile(r"\.query(\.|\()"), "consulta ORM"),
]


def checks_python(man: Dict, base: Optional[str]) -> None:
    pys = [r for r in fc.archivos(man, "python") if r.endswith(".py") and (fc.REPO / r).exists()]
    for rel in pys:
        malas = []
        for linea in fc.lineas_nuevas(base, rel):
            codigo = linea.split("#", 1)[0] if not linea.strip().startswith(("'", '"')) else linea
            for patron, motivo in SQL_PROHIBIDO:
                if patron.search(codigo) and "/tests/" not in f"/{rel}":
                    malas.append(f"{motivo}: {linea.strip()[:80]}")
        anotar("C-P1", rel, not malas, "; ".join(malas[:3]) if malas else "solo invoca SP")
        texto = fc.leer(rel)
        if re.search(r"/api/[^/]*_routes\.py$", rel):
            ok = any(x in texto for x in ("read_request_ctx", "_require_ctx", "resolve_id_empresa"))
            anotar("C-P2", rel, ok, "contexto multiempresa en rutas" if ok else "las rutas no usan read_request_ctx/resolve_id_empresa")
        if re.search(r"/services/[^/]*\.py$", rel):
            faltan = []
            for m in re.finditer(r"\b(sp_[a-z0-9_]+)\(", texto):
                nivel, i = 1, m.end()
                while i < len(texto) and nivel:
                    nivel += {"(": 1, ")": -1}.get(texto[i], 0)
                    i += 1
                if "p_id_empresa" not in texto[m.end():i]:
                    faltan.append(m.group(1))
            anotar("C-P3", rel, not faltan, f"llamadas sin p_id_empresa: {sorted(set(faltan))}" if faltan else "p_id_empresa en cada SP")
        comp = subprocess.run([sys.executable, "-m", "py_compile", str(fc.REPO / rel)], capture_output=True, text=True)
        anotar("C-P4", rel, comp.returncode == 0, "compila" if comp.returncode == 0 else comp.stderr.strip()[-300:])
    servicio = (man.get("servicios") or {}).get("python")
    if pys and servicio and (fc.REPO / servicio / "tests").is_dir():
        p = subprocess.run([sys.executable, "-m", "pytest", "-q", "tests"], cwd=fc.REPO / servicio,
                           capture_output=True, text=True, encoding="utf-8", errors="replace")
        ultima = (p.stdout.strip().splitlines() or [""])[-1]
        anotar("C-P4", f"{servicio}/tests", p.returncode == 0, f"pytest: {ultima}")


# ---------------------------------------------------------------- TypeScript (Docker)

def contenedor_de(carpeta: str) -> Optional[str]:
    compose = fc.REPO / "docker-compose.dev.yml"
    if not compose.exists():
        return None
    m = re.search(rf"context:\s*\./{re.escape(carpeta)}\s*\n(?:.*\n){{0,3}}?\s*container_name:\s*(\S+)", compose.read_text(encoding="utf-8"))
    return m.group(1) if m else None


def tsc(criterio: str, carpeta: str, rels: List[str], sin_build: bool) -> None:
    if not rels:
        return
    if sin_build:
        anotar(criterio, carpeta, True, "OMITIDO (--sin-build): compilación no verificada", omitido=True)
        return
    cont = contenedor_de(carpeta)
    if not cont or not shutil.which("docker"):
        anotar(criterio, carpeta, False, f"no se encontró contenedor/docker para {carpeta}; usa --sin-build si Docker está apagado")
        return
    viva = subprocess.run(["docker", "inspect", "-f", "{{.State.Running}}", cont], capture_output=True, text=True)
    if viva.stdout.strip() != "true":
        anotar(criterio, carpeta, False, f"el contenedor {cont} no está corriendo (levanta docker compose dev o usa --sin-build)")
        return
    p = subprocess.run(["docker", "exec", cont, "npx", "tsc", "--noEmit", "-p", "tsconfig.json"],
                       capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=600)
    relativos = [r[len(carpeta) + 1:] for r in rels]
    errores = [l for l in (p.stdout + p.stderr).splitlines() if "error TS" in l and any(r in l.replace("\\", "/") for r in relativos)]
    anotar(criterio, carpeta, not errores, "\n".join(errores[:10]) if errores else f"tsc sin errores en {len(rels)} archivos tocados")


# ---------------------------------------------------------------- Nest

def checks_nest(man: Dict, base: Optional[str], sin_build: bool) -> None:
    servicio = (man.get("servicios") or {}).get("nest") or ""
    queries = man.get("queries_graphql") or []
    tss = [r for r in fc.archivos(man, "nest") if r.endswith(".ts") and (fc.REPO / r).exists()]
    for rel in [r for r in tss if r.endswith(".resolver.ts")]:
        nuevas = "\n".join(fc.lineas_nuevas(base, rel))
        anotar("C-N1", rel, "@Mutation" not in nuevas, "sin @Mutation" if "@Mutation" not in nuevas else "declara @Mutation: Nest es solo lectura")
        segmentos = fc.leer(rel).split("@Query(")[1:]
        if queries:
            segmentos = [s for s in segmentos if any(re.search(rf"name:\s*['\"]{q}['\"]|\b{q}\s*\(", s) for q in queries)]
        sin = [re.search(r"name:\s*['\"](\w+)", s).group(1) if re.search(r"name:\s*['\"](\w+)", s) else s[:30].strip()
               for s in segmentos if not re.search(r"@Args\(\s*['\"]id_empresa['\"]", s)]
        anotar("C-N2", rel, bool(segmentos) and not sin,
               f"queries sin @Args('id_empresa'): {sin}" if sin else (f"{len(segmentos)} queries con id_empresa" if segmentos else "no se encontraron las queries del manifiesto"))
    tsc("C-N3", servicio, [r for r in tss if r.startswith(servicio + "/")], sin_build)


# ---------------------------------------------------------------- Gateway

def cuerpo_funcion(texto: str, nombre_regex: str) -> Dict[str, str]:
    out = {}
    for m in re.finditer(rf"function\s+({nombre_regex})\s*\([^)]*\)\s*\{{", texto):
        nivel, i = 1, m.end()
        while i < len(texto) and nivel:
            nivel += {"{": 1, "}": -1}.get(texto[i], 0)
            i += 1
        out[m.group(1)] = texto[m.end():i - 1]
    return out


def checks_gateway(man: Dict) -> None:
    jss = [r for r in fc.archivos(man, "gateway") if r.endswith(".js") and (fc.REPO / r).exists()]
    for rel in jss:
        texto = fc.leer(rel)
        if re.search(r"gateway-api/src/services/\w*Python\.js$", rel) and re.search(r"axios|fetch\(", texto):
            ok = "ctxHeaders(" in texto or "resolveCtxHeaders(" in texto
            anotar("C-G1", rel, ok, "usa ctxHeaders" if ok else "llama a Python sin ctxHeaders/resolveCtxHeaders")
        chk = subprocess.run(["node", "--check", str(fc.REPO / rel)], capture_output=True, text=True) if shutil.which("node") else None
        if chk is None:
            anotar("C-G4", rel, False, "node no está instalado en el host")
        else:
            anotar("C-G4", rel, chk.returncode == 0, "sintaxis OK" if chk.returncode == 0 else chk.stderr.strip()[-300:])
    queries = man.get("queries_graphql") or []
    gql = "gateway-api/src/routes/graphql.js"
    if not queries:
        return
    texto = fc.leer(gql)
    predicados = cuerpo_funcion(texto, r"is\w+GraphqlQuery")
    alineacion = "\n".join(cuerpo_funcion(texto, r"assert\w*EmpresaAlignment").values())
    for q in queries:
        pred = next((n for n, cuerpo in predicados.items() if re.search(rf"['\"]{q}\b", cuerpo)), None)
        usado = pred is not None and len(re.findall(rf"\b{pred}\(", texto)) >= 2
        anotar("C-G2", gql, usado, f"{q} → {pred}" if usado else f"la query {q} no está en ningún is…GraphqlQuery usado en getTargetService")
        cubierta = pred is not None and re.search(rf"\b{pred}\(", alineacion) is not None
        anotar("C-G3", gql, cubierta, f"{q} validada por empresa" if cubierta
               else f"la query {q} no está cubierta por assert…EmpresaAlignment (un usuario EMPRESA podría pedir otra id_empresa)")


# ---------------------------------------------------------------- Front

ANY = re.compile(r"(:\s*any\b|\bas\s+any\b|<any>|\bany\[\]|@ts-ignore|@ts-expect-error)")
PUERTO = re.compile(r"(localhost:(?!3002\b)\d{4}|127\.0\.0\.1:\d{4})")


def checks_front(man: Dict, base: Optional[str], sin_build: bool) -> None:
    subcomp = {s.replace("\\", "/") for s in man.get("front_subcomponentes") or []}
    fronts = [r for r in fc.archivos(man, "front") if (fc.REPO / r).exists()]
    for rel in fronts:
        if rel.startswith("frontReact/src/views/") and rel.endswith(".tsx") and rel not in subcomp:
            texto = fc.leer(rel)
            ok = "useConfigEmpresaScope" in texto or "isScopeGlobal" in texto
            anotar("C-F1", rel, ok, "gestiona alcance de empresa" if ok else "vista sin useConfigEmpresaScope/isScopeGlobal (o declararla en front_subcomponentes)")
        nuevas = fc.lineas_nuevas(base, rel)
        if rel.endswith((".ts", ".tsx")):
            malas = [l.strip()[:80] for l in nuevas if ANY.search(l)]
            anotar("C-F3", rel, not malas, f"any/ts-ignore: {malas[:3]}" if malas else "tipado estricto")
        puertos = [l.strip()[:80] for l in nuevas if PUERTO.search(l)]
        anotar("C-F4", rel, not puertos, f"URL directa a servicio: {puertos[:3]}" if puertos else "solo gateway")
    rutas = man.get("rutas_front") or []
    router = "frontReact/src/routes/Router.tsx"
    if rutas:
        texto = fc.leer(router)
        for ruta in rutas:
            path = ruta.lstrip("/")
            m = re.search(rf"path:\s*['\"]{re.escape(path)}['\"]\s*,\s*element:\s*<(\w+)", texto)
            if not m:
                anotar("C-F2", router, False, f"ruta {ruta} no está en Router.tsx")
                continue
            lazy = re.search(rf"const\s+{m.group(1)}\s*=\s*Loadable\(\s*lazy\(", texto) is not None
            anotar("C-F2", router, lazy, f"{ruta} → {m.group(1)} lazy" if lazy else f"{m.group(1)} no se carga con Loadable(lazy(...))")
        estaticos = [l.strip() for l in fc.lineas_nuevas(base, router) if re.match(r"\s*import\s+\w+\s+from\s+['\"]\.\./views/", l)]
        anotar("C-F2", router, not estaticos, f"imports estáticos de vistas: {estaticos[:3]}" if estaticos else "sin imports estáticos de vistas")
    tsc("C-F5", "frontReact", [r for r in fronts if r.endswith((".ts", ".tsx"))], sin_build)


# ---------------------------------------------------------------- main

def main() -> None:
    sin_build = "--sin-build" in sys.argv
    run = fc.run_dir()
    man = fc.cargar_manifiesto(run)
    base = man.get("base") or None
    if base and fc.git("cat-file", "-e", base).returncode != 0:
        sys.exit(f"FALLO: la base {base} del manifiesto no existe en git")
    for capa in fc.CAPAS:
        lista = fc.archivos(man, capa)
        crit = f"C-{PASO_CAPA[capa]}0"
        if not lista:
            R.append(Resultado(crit, f"archivos.{capa}", False, f"el manifiesto no lista archivos de la capa {capa}", PASO[PASO_CAPA[capa]]))
        for rel in lista:
            if not (fc.REPO / rel).exists():
                R.append(Resultado(crit, rel, False, "archivo del manifiesto no existe", PASO[PASO_CAPA[capa]]))
    checks_sql(man)
    checks_menu(man)
    checks_python(man, base)
    checks_nest(man, base, sin_build)
    checks_gateway(man)
    checks_front(man, base, sin_build)

    declarados = set(fc.archivos(man, *fc.CAPAS))
    extra = [f for f in fc.cambiados_desde(base) if f not in declarados] if base else []
    fallos = [r for r in R if not r.ok]
    por_paso: Dict[str, List[str]] = {}
    for f in fallos:
        por_paso.setdefault(f.paso, []).append(f"[{f.criterio}] {f.archivo}: {f.detalle}")
    fc.guardar_json(run, "checks.json", {
        "ok": not fallos,
        "total": len(R),
        "omitidos": [asdict(r) for r in R if r.omitido],
        "fuera_de_manifiesto": extra,
        "fallos_por_paso": dict(sorted(por_paso.items())),
        "resultados": [asdict(r) for r in R],
    })
    for r in R:
        marca = "OMIT" if r.omitido else ("OK  " if r.ok else "FALLO")
        print(f"{marca} [{r.criterio}] {r.archivo} — {r.detalle.splitlines()[0] if r.detalle else ''}")
    for f in extra[:15]:
        print(f"AVISO archivo cambiado fuera del manifiesto (revisar R-X2): {f}")
    if len(extra) > 15:
        print(f"AVISO … y {len(extra) - 15} archivos más fuera del manifiesto (lista completa en checks.json)")
    if fallos:
        resumen = ", ".join(f"{p}({len(v)})" for p, v in sorted(por_paso.items()))
        print(f"FALLO: {len(fallos)} de {len(R)} checks; reintentar {resumen}")
        sys.exit(1)
    omit = sum(1 for r in R if r.omitido)
    print(f"OK: {len(R)} checks" + (f" ({omit} omitidos por --sin-build)" if omit else ""))


if __name__ == "__main__":
    main()
