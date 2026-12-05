"""Índices externos (ITCER, IPX, IPM, ITI): paso a staging y consumo.

Los parsers devuelven `ValorIndice` (índice × país reportado × periodo); `guardar_staging`
los sube a staging_banco_central.indice_externo con COPY + CDC y `refrescar` los pasa a
dim_pais_reportado y fact_indice_externo (nucleo/indice_refresco.sql).
"""

from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass
from datetime import date
from pathlib import Path

import psycopg

from banco_central_ecuador.nucleo import refresco
from banco_central_ecuador.nucleo.carga import upsert_via_temp
from banco_central_ecuador.nucleo.texto import normalizar_nombre

REFRESCO = Path(__file__).with_name("indice_refresco.sql")
TODOS = "TODOS"


@dataclass(frozen=True)
class ValorIndice:
    codigo_indice: str
    pais_reportado: str
    tipo_pais: str  # PAIS, REGION o AGREGADO
    fecha: date
    periodicidad: str  # MENSUAL o ANUAL
    valor: float


def guardar_staging(conn: psycopg.Connection, valores: Iterable[ValorIndice],
                    source_file: str, fecha_publicacion: date) -> int:  # fmt: skip
    """Devuelve los valores nuevos o cambiados."""
    cols = ["codigo_indice", "pais_reportado", "pais_reportado_norm", "tipo_pais", "fecha",
            "periodicidad", "valor_indice", "fecha_publicacion", "source_file"]  # fmt: skip
    llave = ["codigo_indice", "pais_reportado", "fecha", "periodicidad"]
    _, cambiadas = upsert_via_temp(
        conn, "staging_banco_central", "indice_externo", cols, llave,
        ["valor_indice", "tipo_pais", "pais_reportado_norm"],
        ((v.codigo_indice, v.pais_reportado, normalizar_nombre(v.pais_reportado), v.tipo_pais,
          v.fecha, v.periodicidad, round(v.valor, 6), fecha_publicacion, source_file)
         for v in valores),
    )  # fmt: skip
    return cambiadas


def refrescar(conn: psycopg.Connection, fuente: str) -> int:
    return refresco.ejecutar(conn, REFRESCO, {"fuente": fuente})
