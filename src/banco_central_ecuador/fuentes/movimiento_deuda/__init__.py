"""BCE: movimiento de la deuda externa pública por instrumento (9_Movimiento_Deuda.xlsx del
último boletín de balanza de pagos; perfil: docs/fuentes/bce_movimiento_deuda.md).

Comparte carpeta con la fuente `balanza_pagos` (data/raw/balanza_pagos/boletin<NN>/); la
fecha de publicación es el `Last-Modified` del archivo (en disco, la fecha del archivo, que
se fija al bajarlo).
"""

from __future__ import annotations

import logging
import os
from datetime import date, datetime
from pathlib import Path

import psycopg

from banco_central_ecuador.fuentes.balanza_pagos import (
    BASE,
    CARPETA,
    INDICE,
    ultimo_boletin,
)
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.fuentes.movimiento_deuda import parser as p
from banco_central_ecuador.nucleo import descarga, meta, refresco
from banco_central_ecuador.nucleo.carga import upsert_via_temp

log = logging.getLogger(__name__)

ARCHIVO = "9_Movimiento_Deuda.xlsx"
REFRESCO = Path(__file__).with_name("refresco.sql")


def guardar_staging(conn: psycopg.Connection, valores: list[p.ValorDeuda], source_file: str,
                    fecha_publicacion: date, numero: str) -> int:  # fmt: skip
    cols = ["fecha", "periodicidad", "seccion", "agrupacion", "instrumento", "nivel",
            "concepto", "nombre_concepto", "valor_miles_usd", "fecha_publicacion",
            "numero_publicacion", "source_file"]  # fmt: skip
    llave = [
        "fecha",
        "periodicidad",
        "seccion",
        "agrupacion",
        "instrumento",
        "concepto",
    ]
    _, cambiadas = upsert_via_temp(
        conn, "staging_banco_central", "deuda_instrumento", cols, llave,
        ["valor_miles_usd", "nivel", "nombre_concepto"],
        ((v.fecha, v.periodicidad, v.seccion, v.agrupacion, v.instrumento, v.nivel,
          v.concepto, v.nombre_concepto, round(v.miles_usd, 3), fecha_publicacion, numero,
          source_file) for v in valores),
    )  # fmt: skip
    return cambiadas


class MovimientoDeuda(Fuente):
    nombre = "movimiento_deuda"
    dominio = "banco_central"
    descripcion = (
        "BCE movimiento de la deuda externa pública por instrumento (trimestral)"
    )

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        if en_disco:
            rutas = sorted(CARPETA.glob(f"boletin*/{ARCHIVO}"),
                           key=lambda r: int(r.parent.name.removeprefix("boletin")))  # fmt: skip
            if not rutas:
                return []
            r = rutas[-1]
            return [
                Archivo(
                    "", ARCHIVO, datetime.fromtimestamp(r.stat().st_mtime).date(), r
                )
            ]
        n = ultimo_boletin(descarga.leer_texto(INDICE))
        url = f"{BASE}/boletin{n}/{ARCHIVO}"
        return [Archivo(url, ARCHIVO, descarga.last_modified(url),
                        CARPETA / f"boletin{n}" / ARCHIVO)]  # fmt: skip

    def descargar(self, archivos: list[Archivo]) -> list[Archivo]:
        for a in archivos:
            if not a.destino.exists():
                descarga.bajar(a.url, a.destino)
                t = datetime.combine(a.fecha_corte, datetime.min.time()).timestamp()
                os.utime(a.destino, (t, t))
        return [a for a in archivos if a.destino.exists()]

    def cargar(self, conn: psycopg.Connection, archivos: list[Archivo], corrida_id: int,
               reprocesar: bool = False) -> ResultadoCarga:  # fmt: skip
        res = ResultadoCarga()
        cargado = False
        for a in archivos:
            source_file = meta.ruta_relativa(a.destino)
            sha = meta.sha256_archivo(a.destino)
            if not reprocesar and meta.ya_cargado(conn, source_file, sha):
                log.info("%s ya cargado, se omite", source_file)
                continue
            valores = p.leer(a.destino)
            numero = "Boletín " + a.destino.parent.name.removeprefix("boletin")
            res.cambiadas += guardar_staging(
                conn, valores, source_file, a.fecha_corte, numero
            )
            corte = max(v.fecha for v in valores)
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   corte, len(valores), corrida_id)  # fmt: skip
            res.filas += len(valores)
            cargado = True
        if cargado or reprocesar:
            self.refrescar(conn)
        return res

    def refrescar(self, conn: psycopg.Connection) -> int:
        return refresco.ejecutar(conn, REFRESCO, {"fuente": self.nombre})
