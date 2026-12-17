"""BCE: balanza comercial por países (perfil: docs/fuentes/bce_balanza_comercial_paises.md).

La página índice enlaza los informes `ebcaAAAAMM` (PDF hasta 2025, HTML desde 2025-11). Se
cargan solo los HTML, todos, en orden de publicación: cada uno trae el acumulado del año a su
corte, y si dos traen el mismo corte queda el más reciente. Son archivos de 20 a 50 MB en
data/raw/balanza_comercial_paises/; un informe publicado no se vuelve a bajar.
"""

from __future__ import annotations

import logging
import os
import re
from datetime import datetime
from pathlib import Path

import psycopg

from banco_central_ecuador.config.settings import RAW_DIR
from banco_central_ecuador.fuentes.balanza_comercial_paises import parser as p
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.nucleo import descarga, meta, refresco
from banco_central_ecuador.nucleo.carga import upsert_via_temp
from banco_central_ecuador.nucleo.texto import normalizar_nombre

log = logging.getLogger(__name__)

SITIO = "https://contenido.bce.fin.ec"
INDICE = f"{SITIO}/balanza-comercial-por-paises-indice/"
CARPETA = RAW_DIR / "balanza_comercial_paises"
REFRESCO = Path(__file__).with_name("refresco.sql")
_RE_ENLACE = re.compile(r"""href=["']([^"']*/(ebca\d{6}\.html))["']""", re.I)


def enlaces(html: str) -> dict[str, str]:
    return {
        n: (u if u.startswith("http") else SITIO + u)
        for u, n in _RE_ENLACE.findall(html)
    }


def guardar_staging(conn, valores: list[p.ValorComercio], source_file: str, publicacion,
                    numero: str) -> int:  # fmt: skip
    cols = ["corte", "flujo", "grupo", "pais", "pais_norm", "tipo", "alfa3", "fob_acum_musd",
            "fecha_publicacion", "numero_publicacion", "source_file"]  # fmt: skip
    llave = ["corte", "flujo", "grupo", "pais"]
    _, cambiadas = upsert_via_temp(
        conn, "staging_banco_central", "comercio_pais", cols, llave,
        ["fob_acum_musd", "tipo", "alfa3", "numero_publicacion"],
        ((v.corte, v.flujo, v.grupo, v.pais, normalizar_nombre(v.pais), v.tipo, v.iso_a3,
          round(v.fob_musd, 6), publicacion, numero, source_file) for v in valores),
    )  # fmt: skip
    return cambiadas


class BalanzaComercialPaises(Fuente):
    nombre = "balanza_comercial_paises"
    dominio = "banco_central"
    descripcion = "BCE balanza comercial por países: FOB acumulado del año por país"

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        if en_disco:
            publicados = {r.name: "" for r in CARPETA.glob("ebca*.html")}
        else:
            publicados = enlaces(descarga.leer_texto(INDICE))
            if not publicados:
                raise ValueError("La página índice no enlaza informes ebcaAAAAMM.html")
        out = []
        for nombre in sorted(publicados):
            destino = CARPETA / nombre
            if destino.exists():
                fecha = datetime.fromtimestamp(destino.stat().st_mtime).date()
            else:
                fecha = descarga.last_modified(publicados[nombre])
            out.append(Archivo(publicados[nombre], nombre, fecha, destino))
        return out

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
        for a in sorted(archivos, key=lambda x: x.tipo_reporte):
            source_file = meta.ruta_relativa(a.destino)
            sha = meta.sha256_archivo(a.destino)
            if not reprocesar and meta.ya_cargado(conn, source_file, sha):
                continue
            valores = p.leer(a.destino)
            numero = a.destino.stem
            res.cambiadas += guardar_staging(
                conn, valores, source_file, a.fecha_corte, numero
            )
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   valores[0].corte, len(valores), corrida_id)  # fmt: skip
            res.filas += len(valores)
            cargado = True
        if cargado or reprocesar:
            self.refrescar(conn)
        return res

    def refrescar(self, conn: psycopg.Connection) -> int:
        return refresco.ejecutar(conn, REFRESCO, {"fuente": self.nombre})
