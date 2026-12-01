"""Ejecuta el `refresco.sql` de una fuente: staging → esquema banco_central.

Convención (igual que empresas-ecuador): sentencias separadas por ";" seguido de una línea
en blanco. Corre dentro de la transacción que abre el orquestador, así que si una regla de
calidad ERROR falla después, todo se revierte.
"""

from __future__ import annotations

import logging
from pathlib import Path

import psycopg

log = logging.getLogger(__name__)


def sentencias(ruta: Path) -> list[str]:
    texto = ruta.read_text(encoding="utf-8")
    partes = [p.strip() for p in texto.split(";\n\n")]
    return [p.rstrip(";") for p in partes if p and not all(
        linea.strip().startswith("--") or not linea.strip() for linea in p.splitlines())]  # fmt: skip


def ejecutar(conn: psycopg.Connection, ruta: Path) -> int:
    total = 0
    for sql in sentencias(ruta):
        cur = conn.execute(sql)
        n = cur.rowcount if cur.rowcount and cur.rowcount > 0 else 0
        total += n
        primera = next(
            linea
            for linea in sql.splitlines()
            if linea.strip() and not linea.strip().startswith("--")
        )
        log.info("%s: %d filas — %s", ruta.parent.name, n, primera.strip()[:90])
    return total
