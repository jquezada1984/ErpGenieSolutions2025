"""Paso 03 · verificar SQL contra la BD (solo lectura).

Lee los SQL del manifiesto (sql, sp, menu), extrae tablas, columnas, funciones, FKs,
INSERT/UPDATE y secciones de menú, y los compara con el catálogo de PostgreSQL.
No ejecuta los scripts ni escribe nada: la sesión se abre en modo READ ONLY.

Salida: RUN/sql_vs_bd.json. Código 1 si hay errores (vuelve a 02 o a 08).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path
from typing import Dict, List, Set, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
import fabrica_comun as fc  # noqa: E402

IDENT = r'"?([A-Za-z_]\w*)"?'
TABLA = r'(?:public\.)?' + IDENT
RE_CREATE_TABLE = re.compile(r"CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?" + TABLA + r"\s*\(", re.I)
RE_ADD_COL = re.compile(r"ALTER\s+TABLE\s+(?:IF\s+EXISTS\s+)?(?:ONLY\s+)?" + TABLA +
                        r"\s+ADD\s+(?:COLUMN\s+)?(?:IF\s+NOT\s+EXISTS\s+)?" + IDENT, re.I)
RE_FUNC = re.compile(r"CREATE\s+(?:OR\s+REPLACE\s+)?(FUNCTION|PROCEDURE)\s+" + TABLA + r"\s*\(", re.I)
RE_REF = re.compile(r"REFERENCES\s+" + TABLA + r"\s*(?:\(\s*" + IDENT + r"\s*\))?", re.I)
RE_INSERT = re.compile(r"INSERT\s+INTO\s+" + TABLA + r"\s*\(([^)]*)\)", re.I)
RE_UPDATE = re.compile(r"\bUPDATE\s+" + TABLA + r"(?:\s+(?:AS\s+)?[A-Za-z_]\w*)?\s+SET\s+(.*?)(?:\bWHERE\b|\bRETURNING\b|\bFROM\b|;)", re.I | re.S)
RE_SECCION = re.compile(r"menu_seccion\s+(?:AS\s+)?\w*\s*WHERE\s+(?:\w+\.)?nombre\s*=\s*'([^']+)'", re.I)
NO_COLUMNA = {"CONSTRAINT", "PRIMARY", "UNIQUE", "FOREIGN", "CHECK", "EXCLUDE", "LIKE"}
PASO_POR_CAPA = {"sql": "02-disenar-sql", "sp": "02-disenar-sql", "menu": "08-menu-permisos"}


def cuerpo_parentesis(texto: str, inicio: int) -> str:
    """Contenido entre el '(' en `inicio - 1` y su ')' de cierre."""
    nivel, i = 1, inicio
    while i < len(texto) and nivel:
        nivel += {"(": 1, ")": -1}.get(texto[i], 0)
        i += 1
    return texto[inicio:i - 1]


def partir_nivel_superior(texto: str) -> List[str]:
    partes, nivel, actual = [], 0, []
    for c in texto:
        if c == "(":
            nivel += 1
        elif c == ")":
            nivel -= 1
        if c == "," and nivel == 0:
            partes.append("".join(actual).strip())
            actual = []
        else:
            actual.append(c)
    if "".join(actual).strip():
        partes.append("".join(actual).strip())
    return partes


SINONIMOS = {"character varying": "varchar", "integer": "int", "timestamp without time zone": "timestamp",
             "boolean": "bool", "double precision": "float8"}


def firma(args: str) -> str:
    """Normaliza 'p_a uuid, p_b character varying DEFAULT NULL' → 'p_a uuid,p_b varchar'."""
    partes = []
    for a in partir_nivel_superior(args):
        a = re.split(r"\s+DEFAULT\s+|\s*=\s*", a, flags=re.I)[0]
        a = re.sub(r"\(\s*\d+(?:\s*,\s*\d+)?\s*\)", "", " ".join(a.lower().split()))
        a = re.sub(r"^(in|out|inout)\s+", "", a)
        for largo, corto in SINONIMOS.items():
            a = a.replace(largo, corto)
        partes.append(a)
    return ",".join(partes)


def columnas_de(cuerpo: str) -> List[str]:
    cols = []
    for item in partir_nivel_superior(cuerpo):
        m = re.match(r'"?([A-Za-z_]\w*)"?', item)
        if m and m.group(1).upper() not in NO_COLUMNA:
            cols.append(m.group(1).lower())
    return cols


def analizar(man: Dict) -> Dict:
    info = {"tablas": {}, "add_cols": {}, "funciones": {}, "refs": [], "escrituras": [], "secciones": []}
    for capa in ("sql", "sp", "menu"):
        for rel in fc.archivos(man, capa):
            if not (fc.REPO / rel).exists():
                info.setdefault("faltan", []).append((rel, PASO_POR_CAPA[capa]))
                continue
            texto = fc.sin_comentarios_sql(fc.leer(rel))
            paso = PASO_POR_CAPA[capa]
            for m in RE_CREATE_TABLE.finditer(texto):
                info["tablas"][m.group(1).lower()] = {"cols": columnas_de(cuerpo_parentesis(texto, m.end())),
                                                     "archivo": rel, "paso": paso}
            for m in RE_ADD_COL.finditer(texto):
                info["add_cols"].setdefault(m.group(1).lower(), set()).add(m.group(2).lower())
            for m in RE_FUNC.finditer(texto):
                args = cuerpo_parentesis(texto, m.end())
                info["funciones"][m.group(2).lower()] = {"args": " ".join(args.split()), "archivo": rel, "paso": paso}
            for m in RE_REF.finditer(texto):
                info["refs"].append((m.group(1).lower(), (m.group(2) or "").lower(), rel, paso))
            for m in RE_INSERT.finditer(texto):
                cols = [c.strip().strip('"').lower() for c in m.group(2).split(",") if c.strip()]
                info["escrituras"].append((m.group(1).lower(), cols, rel, paso, "INSERT"))
            for m in RE_UPDATE.finditer(texto):
                if m.group(1).upper() == "SET":
                    continue
                cols = []
                for asig in partir_nivel_superior(m.group(2)):
                    c = re.match(r'"?([A-Za-z_]\w*)"?\s*=', asig)
                    if c:
                        cols.append(c.group(1).lower())
                info["escrituras"].append((m.group(1).lower(), cols, rel, paso, "UPDATE"))
            for m in RE_SECCION.finditer(texto):
                info["secciones"].append((m.group(1), rel, paso))
    return info


def consultar_bd(tablas: Set[str], funciones: Set[str], secciones: Set[str]) -> Tuple[Dict, Dict, Set[str]]:
    try:
        import psycopg2
    except ImportError:
        sys.exit("FALLO: falta psycopg2 en el Python del host (pip install psycopg2-binary)")
    try:
        conn = psycopg2.connect(fc.database_url(), connect_timeout=15)
    except Exception as e:  # noqa: BLE001 — sin imprimir la URL
        sys.exit(f"FALLO: no se pudo conectar a la BD ({type(e).__name__}). ¿VPN/red/Docker?")
    conn.set_session(readonly=True, autocommit=True)
    cols_bd: Dict[str, Set[str]] = {}
    funcs_bd: Dict[str, List[str]] = {}
    secc_bd: Set[str] = set()
    with conn, conn.cursor() as cur:
        if tablas:
            cur.execute("SELECT table_name, column_name FROM information_schema.columns "
                        "WHERE table_schema = 'public' AND table_name = ANY(%s)", (sorted(tablas),))
            for t, c in cur.fetchall():
                cols_bd.setdefault(t, set()).add(c)
        if funciones:
            cur.execute("SELECT p.proname, pg_get_function_identity_arguments(p.oid) FROM pg_proc p "
                        "JOIN pg_namespace n ON n.oid = p.pronamespace "
                        "WHERE n.nspname = 'public' AND p.proname = ANY(%s)", (sorted(funciones),))
            for nombre, args in cur.fetchall():
                funcs_bd.setdefault(nombre, []).append(args)
        if secciones:
            cur.execute("SELECT nombre FROM public.menu_seccion WHERE nombre = ANY(%s)", (sorted(secciones),))
            secc_bd = {r[0] for r in cur.fetchall()}
    conn.close()
    return cols_bd, funcs_bd, secc_bd


def main() -> None:
    run = fc.run_dir()
    man = fc.cargar_manifiesto(run)
    if not fc.archivos(man, "sql", "sp", "menu"):
        sys.exit("FALLO: el manifiesto no lista SQL (archivos.sql / sp / menu)")
    info = analizar(man)
    errores: List[Dict] = []
    avisos: List[str] = []
    for rel, paso in info.get("faltan", []):
        errores.append({"criterio": "C-X0", "archivo": rel, "paso": paso, "detalle": "archivo del manifiesto no existe"})

    nombres_tabla = set(info["tablas"]) | set(info["add_cols"]) | {r[0] for r in info["refs"]} | {e[0] for e in info["escrituras"]}
    cols_bd, funcs_bd, secc_bd = consultar_bd(nombres_tabla, set(info["funciones"]), {s[0] for s in info["secciones"]})

    def columnas_finales(tabla: str) -> Set[str]:
        return cols_bd.get(tabla, set()) | set(info["tablas"].get(tabla, {}).get("cols", [])) | info["add_cols"].get(tabla, set())

    objetos = []
    for t, d in info["tablas"].items():
        en_bd = t in cols_bd
        objetos.append({"tipo": "tabla", "nombre": t, "archivo": d["archivo"], "en_bd": en_bd,
                        "accion": "sin cambios (ya existe)" if en_bd else "crear"})
        if en_bd:
            faltan = [c for c in d["cols"] if c not in cols_bd[t] and c not in info["add_cols"].get(t, set())]
            if faltan:
                errores.append({"criterio": "C-S6", "archivo": d["archivo"], "paso": d["paso"],
                                "detalle": f"la tabla {t} ya existe; CREATE TABLE IF NOT EXISTS no añadirá {faltan}: usar ALTER TABLE ADD COLUMN IF NOT EXISTS"})
    for t, cols in info["add_cols"].items():
        if t not in cols_bd and t not in info["tablas"]:
            errores.append({"criterio": "C-X0", "archivo": "", "paso": "02-disenar-sql",
                            "detalle": f"ALTER TABLE sobre {t}, que no existe ni se crea"})
        for c in sorted(cols):
            objetos.append({"tipo": "columna", "nombre": f"{t}.{c}", "en_bd": c in cols_bd.get(t, set()),
                            "accion": "sin cambios" if c in cols_bd.get(t, set()) else "añadir"})
    for f, d in info["funciones"].items():
        previas = funcs_bd.get(f, [])
        objetos.append({"tipo": "funcion", "nombre": f, "archivo": d["archivo"], "en_bd": bool(previas),
                        "accion": "reemplazar" if previas else "crear"})
        if previas and firma(d["args"]) not in {firma(p) for p in previas}:
            avisos.append(f"{f} ya existe con otra firma {previas}: CREATE OR REPLACE creará una sobrecarga y la vieja quedará (la persona decide si borrarla)")
    for tabla, col, rel, paso in info["refs"]:
        if tabla not in cols_bd and tabla not in info["tablas"]:
            errores.append({"criterio": "C-X0", "archivo": rel, "paso": paso, "detalle": f"FK a tabla inexistente {tabla}"})
        elif col and col not in columnas_finales(tabla):
            errores.append({"criterio": "C-X0", "archivo": rel, "paso": paso, "detalle": f"FK a columna inexistente {tabla}.{col}"})
    for tabla, cols, rel, paso, verbo in info["escrituras"]:
        if tabla not in cols_bd and tabla not in info["tablas"]:
            errores.append({"criterio": "C-X0", "archivo": rel, "paso": paso, "detalle": f"{verbo} sobre tabla inexistente {tabla}"})
            continue
        faltan = [c for c in cols if c not in columnas_finales(tabla)]
        if faltan:
            errores.append({"criterio": "C-X0", "archivo": rel, "paso": paso,
                            "detalle": f"{verbo} en {tabla} usa columnas que no existen: {faltan}"})
    for nombre, rel, paso in info["secciones"]:
        if nombre not in secc_bd:
            errores.append({"criterio": "C-X0", "archivo": rel, "paso": paso, "detalle": f"menu_seccion '{nombre}' no existe en la BD"})

    fc.guardar_json(run, "sql_vs_bd.json", {"ok": not errores, "objetos": objetos, "errores": errores, "avisos": avisos})
    for o in objetos:
        print(f"  {o['tipo']:<8} {o['nombre']:<50} {o['accion']}")
    for a in avisos:
        print(f"  AVISO: {a}")
    for e in errores:
        print(f"  ERROR [{e['criterio']}] {e['archivo']}: {e['detalle']} → {e['paso']}")
    if errores:
        pasos = sorted({e["paso"] for e in errores})
        print(f"FALLO: {len(errores)} errores SQL vs BD; reintentar {', '.join(pasos)}")
        sys.exit(1)
    print(f"OK: {len(objetos)} objetos verificados contra la BD (solo lectura)")


if __name__ == "__main__":
    main()
