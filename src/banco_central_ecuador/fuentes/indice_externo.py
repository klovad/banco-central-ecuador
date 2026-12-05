"""Base común de las fuentes de índices externos (ITCER y precios de comercio exterior).

Cada una es un archivo de nombre fijo que el BCE reemplaza con la serie completa. Cada corte
va a data/raw/<fuente>/<AAAA-MM-DD>/, con la fecha `Last-Modified` del servidor (también la
fecha de publicación).
"""

from __future__ import annotations

import logging
from collections.abc import Callable
from datetime import date
from pathlib import Path

import psycopg

from banco_central_ecuador.config.settings import RAW_DIR
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.nucleo import descarga, indice, meta

log = logging.getLogger(__name__)


class FuenteIndiceExterno(Fuente):
    url: str
    leer: Callable[[Path, str], list[indice.ValorIndice]]

    @property
    def carpeta(self) -> Path:
        return RAW_DIR / self.nombre

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        nombre_archivo = self.url.rsplit("/", 1)[-1]
        if en_disco:
            rutas = sorted(self.carpeta.glob(f"????-??-??/{nombre_archivo}"))
            if not rutas:
                return []
            r = rutas[-1]
            return [Archivo("", nombre_archivo, date.fromisoformat(r.parent.name), r)]
        fecha = descarga.last_modified(self.url)
        destino = self.carpeta / fecha.isoformat() / nombre_archivo
        return [Archivo(self.url, nombre_archivo, fecha, destino)]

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
            valores = type(self).leer(a.destino, source_file)
            res.cambiadas += indice.guardar_staging(
                conn, valores, source_file, a.fecha_corte
            )
            corte = max(v.fecha for v in valores)
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   corte, len(valores), corrida_id)  # fmt: skip
            res.filas += len(valores)
            cargado = True
        if cargado or reprocesar:
            indice.refrescar(conn, self.nombre)
        return res

    def refrescar(self, conn: psycopg.Connection) -> int:
        return indice.refrescar(conn, self.nombre)
