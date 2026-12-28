"""Utilidades compartidas por los pasos de código de la fábrica de módulos (solo stdlib)."""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Optional

REPO = Path(__file__).resolve().parents[3]
FABRICA = Path(__file__).resolve().parents[1]
CAPAS = ("sql", "sp", "python", "nest", "gateway", "front", "menu")

for _flujo in (sys.stdout, sys.stderr):
    if hasattr(_flujo, "reconfigure"):
        _flujo.reconfigure(encoding="utf-8", errors="replace")


def run_dir() -> Path:
    """RUN desde FABRICA_RUN (lo pone `obs.py paso`) o desde el primer argumento."""
    valor = os.environ.get("FABRICA_RUN") or (sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "")
    if not valor:
        sys.exit("FALLO: falta RUN (variable FABRICA_RUN o primer argumento)")
    run = Path(valor).resolve()
    if not run.is_dir():
        sys.exit(f"FALLO: no existe la carpeta RUN {run}")
    return run


def cargar_manifiesto(run: Path) -> Dict:
    ruta = run / "manifiesto.json"
    if not ruta.exists():
        sys.exit("FALLO: falta manifiesto.json en RUN (lo crea 01-analizar)")
    try:
        man = json.loads(ruta.read_text(encoding="utf-8-sig"))
    except json.JSONDecodeError as e:
        sys.exit(f"FALLO: manifiesto.json no es JSON válido: {e}")
    man.setdefault("archivos", {})
    for capa in CAPAS:
        man["archivos"].setdefault(capa, [])
    return man


def archivos(man: Dict, *capas: str) -> List[str]:
    vistos: List[str] = []
    for capa in capas:
        for rel in man["archivos"].get(capa, []):
            rel = rel.replace("\\", "/")
            if rel not in vistos:
                vistos.append(rel)
    return vistos


def leer(rel: str) -> str:
    return (REPO / rel).read_text(encoding="utf-8", errors="replace")


def git(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "-C", str(REPO), *args], capture_output=True, text=True,
                          encoding="utf-8", errors="replace")


def existe_en_base(base: Optional[str], rel: str) -> bool:
    return bool(base) and git("cat-file", "-e", f"{base}:{rel}").returncode == 0


def lineas_nuevas(base: Optional[str], rel: str) -> List[str]:
    """Líneas añadidas respecto a `base` (todas si el archivo no existía en `base`)."""
    if not existe_en_base(base, rel):
        return leer(rel).splitlines() if (REPO / rel).exists() else []
    diff = git("diff", "--unified=0", base, "--", rel).stdout
    return [l[1:] for l in diff.splitlines() if l.startswith("+") and not l.startswith("+++")]


def cambiados_desde(base: Optional[str]) -> List[str]:
    """Archivos modificados o nuevos (sin seguimiento) respecto a `base`, con `/`."""
    salida: List[str] = []
    if base:
        salida += [l.strip() for l in git("diff", "--name-only", base).stdout.splitlines() if l.strip()]
    salida += [l.strip() for l in git("ls-files", "--others", "--exclude-standard").stdout.splitlines() if l.strip()]
    return sorted({s.replace("\\", "/") for s in salida if not s.startswith("fabricas/")})


def sin_comentarios_sql(texto: str) -> str:
    texto = re.sub(r"/\*.*?\*/", " ", texto, flags=re.S)
    return re.sub(r"--[^\n]*", " ", texto)


def database_url() -> str:
    env = REPO / ".env"
    if not env.exists():
        sys.exit("FALLO: no existe .env en la raíz del repo (DATABASE_URL)")
    m = re.search(r"^DATABASE_URL=(.+)$", env.read_text(encoding="utf-8", errors="ignore"), re.M)
    if not m:
        sys.exit("FALLO: DATABASE_URL no está en .env de la raíz")
    return m.group(1).strip().strip('"').strip("'")


def guardar_json(run: Path, nombre: str, datos) -> Path:
    ruta = run / nombre
    ruta.write_text(json.dumps(datos, ensure_ascii=False, indent=2), encoding="utf-8")
    return ruta
