"""BCE: inversión directa por rama y por país (perfil: docs/fuentes/bce_inversion_directa.md).

Dos archivos de nombre fijo con la serie completa. Cada corte va a
data/raw/inversion_directa/<AAAA-MM-DD>/, con la fecha `Last-Modified` del servidor.
"""

from __future__ import annotations

import logging
from datetime import date
from pathlib import Path

import psycopg

from banco_central_ecuador.config.settings import RAW_DIR
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.fuentes.inversion_directa import parser as p
from banco_central_ecuador.nucleo import descarga, meta, refresco
from banco_central_ecuador.nucleo.carga import upsert_via_temp

log = logging.getLogger(__name__)

BASE = ("https://contenido.bce.fin.ec/documentos/Estadisticas/SectorExterno/BalanzaPagos/"
        "InversionExtranjera/Directa/")  # fmt: skip
CARPETA = RAW_DIR / "inversion_directa"
REFRESCO = Path(__file__).with_name("refresco.sql")


def guardar_staging(conn: psycopg.Connection, valores: list[p.ValorIED], source_file: str,
                    fecha_publicacion: date) -> int:  # fmt: skip
    cols = ["cuadro", "nombre_reportado", "nombre_norm", "tipo", "agrupacion", "fecha",
            "periodicidad", "flujo_neto_miles_usd", "fecha_publicacion", "source_file"]  # fmt: skip
    llave = ["cuadro", "nombre_reportado", "fecha", "periodicidad"]
    _, cambiadas = upsert_via_temp(
        conn, "staging_banco_central", "inversion_directa", cols, llave,
        ["flujo_neto_miles_usd", "tipo", "agrupacion", "nombre_norm"],
        ((v.cuadro, v.nombre, v.nombre_norm, v.tipo, v.agrupacion, v.fecha, v.periodicidad,
          round(v.miles_usd, 3), fecha_publicacion, source_file) for v in valores),
    )  # fmt: skip
    return cambiadas


class InversionDirecta(Fuente):
    nombre = "inversion_directa"
    dominio = "banco_central"
    descripcion = "BCE inversión directa por rama y por país (trimestral y anual)"

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        out = []
        for nombre in p.ARCHIVOS:
            if en_disco:
                rutas = sorted(CARPETA.glob(f"????-??-??/{nombre}"))
                if rutas:
                    r = rutas[-1]
                    fecha = date.fromisoformat(r.parent.name)
                    out.append(Archivo("", nombre, fecha, r))
                continue
            fecha = descarga.last_modified(BASE + nombre)
            out.append(Archivo(BASE + nombre, nombre, fecha,
                               CARPETA / fecha.isoformat() / nombre))  # fmt: skip
        return out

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
            valores = p.leer(a.destino, source_file)
            res.cambiadas += guardar_staging(conn, valores, source_file, a.fecha_corte)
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
