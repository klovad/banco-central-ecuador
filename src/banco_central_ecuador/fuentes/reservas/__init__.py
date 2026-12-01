"""BCE: reservas internacionales (perfil: docs/fuentes/bce_reservas.md).

Dos archivos de URL fija que el BCE reemplaza con la serie completa. La carpeta de destino
lleva la fecha `Last-Modified` del servidor: data/raw/reservas/<AAAA-MM-DD>/. RI.xlsx
cambia de `Last-Modified` aunque su contenido no cambie (dejó de actualizarse en 2014):
si el archivo nuevo es idéntico al del corte anterior, se descarta y se usa el anterior.
"""

from __future__ import annotations

import email.utils
import logging
import shutil
import urllib.request
from datetime import date
from pathlib import Path

import psycopg

from banco_central_ecuador.config.settings import RAW_DIR
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.fuentes.reservas import parser as p
from banco_central_ecuador.nucleo import descarga, meta, refresco
from banco_central_ecuador.nucleo.cuadro import Cuadro, guardar_staging
from banco_central_ecuador.nucleo.red import con_reintentos

log = logging.getLogger(__name__)

BASE = "https://contenido.bce.fin.ec/documentos/"
ARCHIVOS = {
    "composicion": "informacioneconomica/MonetarioFinanciero/ReservasInternacionales.xlsx",
    "historico_ri": "Estadisticas/SectorMonFin/RILD/RI.xlsx",
}
CARPETA = RAW_DIR / "reservas"
REFRESCO = Path(__file__).with_name("refresco.sql")


def _last_modified(url: str) -> date:
    req = urllib.request.Request(url, method="HEAD", headers=descarga.UA)
    with con_reintentos(
        lambda: urllib.request.urlopen(req, timeout=60), f"HEAD {url}"
    ) as r:
        return email.utils.parsedate_to_datetime(r.headers["Last-Modified"]).date()


def _ultimo_en_disco(nombre: str, antes_de: Path | None = None) -> Path | None:
    cortes = sorted(d for d in CARPETA.glob("????-??-??") if d.is_dir())
    for d in reversed(cortes):
        ruta = d / nombre
        if ruta.exists() and ruta != antes_de:
            return ruta
    return None


class Reservas(Fuente):
    nombre = "reservas"
    dominio = "banco_central"
    descripcion = (
        "BCE reservas internacionales: composición mensual y anual, RMI histórica"
    )

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        out = []
        for tipo, ruta_url in ARCHIVOS.items():
            nombre = Path(ruta_url).name
            if en_disco:
                ruta = _ultimo_en_disco(nombre)
                if ruta:
                    out.append(Archivo(BASE + ruta_url, tipo,
                                       date.fromisoformat(ruta.parent.name), ruta))  # fmt: skip
                continue
            fc = _last_modified(BASE + ruta_url)
            out.append(
                Archivo(BASE + ruta_url, tipo, fc, CARPETA / fc.isoformat() / nombre)
            )
        return out

    def descargar(self, archivos: list[Archivo]) -> list[Archivo]:
        out = []
        for a in archivos:
            nuevo = not a.destino.exists()
            descarga.bajar(a.url, a.destino)
            previo = _ultimo_en_disco(a.destino.name, antes_de=a.destino)
            if (
                nuevo
                and previo
                and meta.sha256_archivo(previo) == meta.sha256_archivo(a.destino)
            ):
                log.info("%s no cambió desde %s; se usa el anterior", a.destino.name,
                         previo.parent.name)  # fmt: skip
                carpeta = a.destino.parent
                a.destino.unlink()
                if not any(carpeta.iterdir()):
                    shutil.rmtree(carpeta)
                a = Archivo(
                    a.url,
                    a.tipo_reporte,
                    date.fromisoformat(previo.parent.name),
                    previo,
                )
            if a.destino.exists():
                out.append(a)
        return out

    def cargar(self, conn: psycopg.Connection, archivos: list[Archivo], corrida_id: int,
               reprocesar: bool = False) -> ResultadoCarga:  # fmt: skip
        res = ResultadoCarga()
        por_tipo = {a.tipo_reporte: a for a in archivos}
        composicion: Cuadro | None = None
        rild: dict = {}
        cargado = False
        for tipo in (
            "composicion",
            "historico_ri",
        ):  # composición primero: RI.xlsx se compara con ella
            a = por_tipo.get(tipo)
            if a is None:
                continue
            source_file = meta.ruta_relativa(a.destino)
            sha = meta.sha256_archivo(a.destino)
            if tipo == "composicion":
                composicion = p.leer_composicion(a.destino, source_file)
                cuadros = [composicion, p.leer_historica_anual(a.destino, source_file)]
            else:
                ri, rild = p.leer_ri(a.destino, source_file)
                cuadros = [ri]
            if not reprocesar and meta.ya_cargado(conn, source_file, sha):
                log.info("%s ya cargado, se omite", source_file)
                continue
            n = 0
            for c in cuadros:
                res.cambiadas += guardar_staging(conn, c, source_file, a.fecha_corte)
                res.rechazos.extend(c.rechazos)
                n += len(c.valores)
            corte = max(v.fecha for c in cuadros for v in c.valores)
            meta.registrar_archivo(conn, source_file, sha, self.nombre, tipo, corte, n,
                                   corrida_id)  # fmt: skip
            res.filas += n
            cargado = True
        if composicion and rild:
            difieren = p.comparar_rild(rild, composicion)
            if difieren:
                res.avisos.append(
                    f"RILD de RI.xlsx difiere del total RI en {len(difieren)} meses: "
                    + "; ".join(difieren[:5])
                )
        if cargado or reprocesar:
            refresco.ejecutar(conn, REFRESCO)
        return res
