"""BCE: divisas negociadas por el sistema financiero privado (perfil:
docs/fuentes/bce_divisas_negociadas.md).

Dos páginas índice (mensual; trimestral y anual) enlazan unas 280 páginas `cane*.htm`. Se
bajan todas a data/raw/divisas_negociadas/ la primera vez; después, solo las nuevas y, para
recoger revisiones, se vuelven a bajar las tres más recientes de cada periodicidad (si
cambiaron, se reemplazan y su nuevo sha se carga).
"""

from __future__ import annotations

import logging
import re
from datetime import date
from pathlib import Path

import psycopg

from banco_central_ecuador.config.settings import RAW_DIR
from banco_central_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from banco_central_ecuador.fuentes.divisas_negociadas import parser as p
from banco_central_ecuador.nucleo import descarga, meta, refresco
from banco_central_ecuador.nucleo.carga import upsert_via_temp
from banco_central_ecuador.nucleo.rechazo import Rechazo

log = logging.getLogger(__name__)

SITIO = "https://contenido.bce.fin.ec"
INDICES = [
    f"{SITIO}/informacion-mensual-de-las-operaciones-de-compra-y-venta-de-divisas-negociadas-por-las-entidades-financieras-privadas-indice/",
    f"{SITIO}/datos-anuales-y-trimestrales-de-las-operaciones-de-compra-y-venta-de-divisas-negociadas-por-las-entidades-financieras-privadas-indice/",
]
CARPETA = RAW_DIR / "divisas_negociadas"
REFRESCO = Path(__file__).with_name("refresco.sql")
RECIENTES = 3
_RE_ENLACE = re.compile(
    r"""href=["']([^"']*/CantidadesNegociadas/(cane[^"'/]*\.html?))["']""", re.I
)


def enlaces(html: str) -> dict[str, str]:
    """Nombre de archivo → URL, solo para nombres con periodo reconocible."""
    out = {}
    for url, nombre in _RE_ENLACE.findall(html):
        if p.periodo_archivo(nombre):
            out[nombre] = url if url.startswith("http") else SITIO + url
    return out


def guardar_staging(conn, valores: list[p.ValorDivisa], source_file: str,
                    fecha_publicacion: date) -> int:  # fmt: skip
    cols = ["fecha", "periodicidad", "moneda", "nombre_moneda", "operacion", "valor_moneda",
            "valor_usd", "fecha_publicacion", "source_file"]  # fmt: skip
    llave = ["fecha", "periodicidad", "moneda", "operacion"]
    _, cambiadas = upsert_via_temp(
        conn, "staging_banco_central", "divisas_negociadas", cols, llave,
        ["valor_moneda", "valor_usd", "nombre_moneda"],
        ((v.fecha, v.periodicidad, v.moneda, v.nombre_moneda, v.operacion, v.valor_moneda,
          v.valor_usd, fecha_publicacion, source_file) for v in valores),
    )  # fmt: skip
    return cambiadas


class DivisasNegociadas(Fuente):
    nombre = "divisas_negociadas"
    dominio = "banco_central"
    descripcion = "BCE divisas negociadas por el sistema financiero privado (mensual)"

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        if en_disco:
            publicados = {r.name: "" for r in CARPETA.glob("cane*.htm*")}
        else:
            publicados = {}
            for indice in INDICES:
                publicados |= enlaces(descarga.leer_texto(indice))
            if not publicados:
                raise ValueError("Las páginas índice no enlazan archivos cane*.htm")
        return [
            Archivo(url, nombre, p.periodo_archivo(nombre)[0], CARPETA / nombre)
            for nombre, url in sorted(
                publicados.items(), key=lambda x: p.periodo_archivo(x[0])
            )
        ]

    def descargar(self, archivos: list[Archivo]) -> list[Archivo]:
        por_tipo: dict[str, list[Archivo]] = {}
        for a in archivos:
            por_tipo.setdefault(p.periodo_archivo(a.tipo_reporte)[1], []).append(a)
        recientes = {
            a.tipo_reporte for lst in por_tipo.values() for a in lst[-RECIENTES:]
        }
        for a in archivos:
            if not a.destino.exists():
                descarga.bajar(a.url, a.destino)
            elif a.tipo_reporte in recientes and a.url:
                nuevo = a.destino.with_name(a.destino.name + ".nuevo")
                nuevo.unlink(missing_ok=True)
                descarga.bajar(a.url, nuevo)
                if nuevo.read_bytes() != a.destino.read_bytes():
                    log.info("%s cambió en la fuente; se reemplaza", a.tipo_reporte)
                    nuevo.replace(a.destino)
                else:
                    nuevo.unlink()
        return [a for a in archivos if a.destino.exists()]

    def cargar(self, conn: psycopg.Connection, archivos: list[Archivo], corrida_id: int,
               reprocesar: bool = False) -> ResultadoCarga:  # fmt: skip
        res = ResultadoCarga()
        cargado = False
        for a in archivos:
            source_file = meta.ruta_relativa(a.destino)
            sha = meta.sha256_archivo(a.destino)
            if not reprocesar and meta.ya_cargado(conn, source_file, sha):
                continue
            try:
                valores, rechazos = p.leer(a.destino, source_file)
            except p.PeriodoDistinto as e:
                # No se carga, y se registra para no reintentarlo hasta que el archivo cambie.
                res.rechazos.append(Rechazo(source_file, 0, "PERIODO_DISTINTO", str(e), {},
                                            "divisas"))  # fmt: skip
                meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                       a.fecha_corte, 0, corrida_id)  # fmt: skip
                continue
            publicacion = date.fromtimestamp(a.destino.stat().st_mtime)
            res.cambiadas += guardar_staging(conn, valores, source_file, publicacion)
            res.rechazos.extend(rechazos)
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   a.fecha_corte, len(valores), corrida_id)  # fmt: skip
            res.filas += len(valores)
            cargado = True
        if cargado or reprocesar:
            self.refrescar(conn)
        return res

    def refrescar(self, conn: psycopg.Connection) -> int:
        return refresco.ejecutar(conn, REFRESCO, {"fuente": self.nombre})
