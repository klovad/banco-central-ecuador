"""BCE: deuda externa total mensual y movimiento de la deuda pública
(perfil: docs/fuentes/bce_deuda_externa.md).

Son dos archivos de nombre fijo que el BCE reemplaza en cada actualización, con la serie
completa. Cada corte se guarda en data/raw/deuda_externa/<AAAA-MM-DD>/, con la fecha
`Last-Modified` del servidor, que es también la fecha de publicación.
"""

from __future__ import annotations

import logging
from datetime import date

import psycopg

from banco_central_ecuador.config.settings import RAW_DIR
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.fuentes.deuda_externa import parser as p
from banco_central_ecuador.nucleo import descarga, meta
from banco_central_ecuador.nucleo.cuadro import guardar_staging, refrescar

log = logging.getLogger(__name__)

BASE = "https://contenido.bce.fin.ec/documentos/informacioneconomica/SectorExterno/"
CARPETA = RAW_DIR / "deuda_externa"


class DeudaExterna(Fuente):
    nombre = "deuda_externa"
    dominio = "banco_central"
    descripcion = "BCE deuda externa: total mensual y movimiento de la deuda pública"

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        out = []
        for nombre in p.ARCHIVOS:
            if en_disco:
                rutas = sorted(CARPETA.glob(f"????-??-??/{nombre}"))
                if rutas:
                    r = rutas[-1]
                    out.append(
                        Archivo("", nombre, date.fromisoformat(r.parent.name), r)
                    )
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
            c = p.leer(a.destino, source_file)
            res.cambiadas += guardar_staging(conn, c, source_file, a.fecha_corte)
            res.rechazos.extend(c.rechazos)
            corte = max(v.fecha for v in c.valores)
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   corte, len(c.valores), corrida_id)  # fmt: skip
            res.filas += len(c.valores)
            cargado = True
        if cargado or reprocesar:
            refrescar(conn, self.nombre)
        return res
