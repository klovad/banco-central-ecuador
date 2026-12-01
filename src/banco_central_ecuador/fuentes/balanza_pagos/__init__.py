"""BCE: boletín de balanza de pagos (perfil: docs/fuentes/bce_balanza_pagos.md).

La página índice enlaza un `indice.htm` por boletín (`boletin71` … `boletin96`). Cada
boletín revisa los trimestres anteriores y trae la serie completa desde 2016, así que basta
el más reciente. Se bajan tres archivos a data/raw/balanza_pagos/boletin<NN>/; la fecha de
publicación es el `Last-Modified` de la BdP normalizada (en disco, la fecha del archivo,
que se fija al bajarlo).
"""

from __future__ import annotations

import logging
import os
import re
from datetime import date, datetime

import psycopg

from banco_central_ecuador.config.settings import RAW_DIR
from banco_central_ecuador.fuentes.balanza_pagos import parser as p
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.nucleo import descarga, meta
from banco_central_ecuador.nucleo.cuadro import guardar_staging, refrescar

log = logging.getLogger(__name__)

INDICE = (
    "https://contenido.bce.fin.ec/boletin-de-resultados-de-balanza-de-pagos-indice/"
)
BASE = "https://contenido.bce.fin.ec/documentos/Estadisticas/SectorExterno/BalanzaPagos"
CARPETA = RAW_DIR / "balanza_pagos"
_RE_BOLETIN = re.compile(r"/BalanzaPagos/boletin(\d+)/", re.I)


def ultimo_boletin(html: str) -> int:
    numeros = [int(n) for n in _RE_BOLETIN.findall(html)]
    if not numeros:
        raise ValueError("La página índice no enlaza boletines de balanza de pagos")
    return max(numeros)


def _numero(a: Archivo) -> str:
    return "Boletín " + a.destino.parent.name.removeprefix("boletin")


class BalanzaPagos(Fuente):
    nombre = "balanza_pagos"
    dominio = "banco_central"
    descripcion = "BCE balanza de pagos: BdP normalizada, PII y bienes (trimestral)"

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        if en_disco:
            carpetas = sorted(CARPETA.glob("boletin*"),
                              key=lambda c: int(c.name.removeprefix("boletin")))  # fmt: skip
            if not carpetas:
                return []
            out = []
            for nombre in p.ARCHIVOS:
                r = carpetas[-1] / nombre
                if r.exists():
                    fecha = datetime.fromtimestamp(r.stat().st_mtime).date()
                    out.append(Archivo("", nombre, fecha, r))
            return out
        n = ultimo_boletin(descarga.leer_texto(INDICE))
        fecha = descarga.last_modified(f"{BASE}/boletin{n}/{next(iter(p.ARCHIVOS))}")
        return [
            Archivo(
                f"{BASE}/boletin{n}/{nombre}",
                nombre,
                fecha,
                CARPETA / f"boletin{n}" / nombre,
            )  # fmt: skip
            for nombre in p.ARCHIVOS
        ]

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
            c = p.leer(a.destino, source_file)
            res.cambiadas += guardar_staging(conn, c, source_file, a.fecha_corte,
                                             numero_publicacion=_numero(a))  # fmt: skip
            res.rechazos.extend(c.rechazos)
            corte: date = max(v.fecha for v in c.valores)
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   corte, len(c.valores), corrida_id)  # fmt: skip
            res.filas += len(c.valores)
            cargado = True
        if cargado or reprocesar:
            refrescar(conn, self.nombre)
        return res
