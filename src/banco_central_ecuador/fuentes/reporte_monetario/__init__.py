"""BCE: reporte monetario semanal (perfil: docs/fuentes/bce_reporte_monetario.md).

La página índice lista unos 360 archivos `BMS_DDMMAAAA.xlsx`; cada uno republica la serie
mensual completa, así que basta el más reciente. Destino:
data/raw/reporte_monetario/<AAAA-MM-DD>/BMS_DDMMAAAA.xlsx, con la fecha del nombre.
"""

from __future__ import annotations

import logging
import re
from datetime import date

import psycopg

from banco_central_ecuador.config.settings import RAW_DIR
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.fuentes.reporte_monetario import parser as p
from banco_central_ecuador.nucleo import descarga, meta
from banco_central_ecuador.nucleo.cuadro import guardar_staging, refrescar

log = logging.getLogger(__name__)

INDICE = "https://contenido.bce.fin.ec/reporte-monetario-semanal-indices/"
BASE = "https://contenido.bce.fin.ec"
CARPETA = RAW_DIR / "reporte_monetario"
_RE_ENLACE = re.compile(r"""href=["']([^"']*/BMS_(\d{8})[^"'/]*\.xlsx)["']""", re.I)


def enlaces(html: str) -> dict[date, str]:
    """Fecha del reporte → URL absoluta, desde el HTML de la página índice."""
    out = {}
    for url, _ in _RE_ENLACE.findall(html):
        try:
            fecha = p.fecha_de_nombre(url.rsplit("/", 1)[-1])
        except ValueError:
            continue
        out[fecha] = url if url.startswith("http") else BASE + url
    return out


class ReporteMonetario(Fuente):
    nombre = "reporte_monetario"
    dominio = "banco_central"
    descripcion = (
        "BCE reporte monetario semanal: oferta monetaria y panoramas (mensual)"
    )

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        if en_disco:
            archivos = sorted(CARPETA.glob("????-??-??/BMS_*.xlsx"))
            if not archivos:
                return []
            r = archivos[-1]
            return [Archivo("", "bms", date.fromisoformat(r.parent.name), r)]
        publicados = enlaces(descarga.leer_texto(INDICE))
        if not publicados:
            raise ValueError("La página índice no trae enlaces BMS_*.xlsx")
        fecha = max(publicados)
        url = publicados[fecha]
        destino = CARPETA / fecha.isoformat() / url.rsplit("/", 1)[-1]
        return [Archivo(url, "bms", fecha, destino)]

    def descargar(self, archivos: list[Archivo]) -> list[Archivo]:
        for a in archivos:
            descarga.bajar(a.url, a.destino)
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
            cuadros = p.leer(a.destino, source_file)
            numero = f"BMS {a.fecha_corte:%d-%m-%Y}"
            n = 0
            for c in cuadros:
                res.cambiadas += guardar_staging(conn, c, source_file, a.fecha_corte,
                                                 numero_publicacion=numero)  # fmt: skip
                res.rechazos.extend(c.rechazos)
                n += len(c.valores)
            corte = max(v.fecha for c in cuadros for v in c.valores)
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   corte, n, corrida_id)  # fmt: skip
            res.filas += n
            cargado = True
        if cargado or reprocesar:
            refrescar(conn, self.nombre)
        return res
