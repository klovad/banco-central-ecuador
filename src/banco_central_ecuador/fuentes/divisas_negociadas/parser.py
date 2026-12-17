"""Parser de divisas negociadas por el sistema financiero privado
(perfil: docs/fuentes/bce_divisas_negociadas.md).

Cada página (mes, trimestre o año) trae una tabla: por moneda, compras y ventas con el valor
en la moneda (a), el valor en USD (b) y la cotización implícita (b/a), y la fila TOTAL USD.

- El periodo sale del nombre del archivo y se contrasta con el "Período: …" de la página: si
  no coinciden, la carga falla.
- La moneda se identifica por el código ISO 4217 que trae la etiqueta (`EURO (EUR)`; en
  2010, en una celda aparte). En 2023 algunas páginas lo omiten: se toma de `MONEDAS`, la
  equivalencia nombre → código que el propio BCE publica en las demás páginas. Un nombre
  sin código ni equivalencia va a rechazo.
- Los valores son las seis últimas celdas de la fila, por posición (a, b, b/a de compras y
  de ventas); "-" o celda vacía = sin operación en ese lado. Una fila con solo dos números
  y sin etiqueta (o "TOTAL") es el total. Filas repetidas idénticas se cuentan una vez.
- Los separadores cambian entre años (`96,035,080` / `1.29108` y `137.970.591` / `1,15026`):
  el decimal de cada página se toma de la columna de cotización, que siempre lo trae.
- La cotización no se guarda: es b/a (BC5).
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import date
from pathlib import Path

from banco_central_ecuador.nucleo.cuadro import fin_de_mes
from banco_central_ecuador.nucleo.html_tabla import decodificar, filas
from banco_central_ecuador.nucleo.largo import mes
from banco_central_ecuador.nucleo.rechazo import Rechazo
from banco_central_ecuador.nucleo.texto import normalizar_nombre

_ROMANOS = {"I": 1, "II": 2, "III": 3, "IV": 4}
_RE_NOMBRES = (
    (re.compile(r"^cane(\d{2})(\d{2})\.html?$", re.I), "MMAA"),
    (re.compile(r"^cane_(\d{2})(\d{4})\.html?$", re.I), "MMAAAA"),
    (re.compile(r"^cane_?(IV|I{1,3})T_?(\d{2})\.html?$", re.I), "TRIM"),
    (re.compile(r"^cane_anual_(\d{2})\.html?$", re.I), "ANUAL"),
)
_RE_ISO = re.compile(r"(?:^|\s)\(?([A-Z]{3})\)?$")
_RE_NUM = re.compile(r"^-?[\d.,]+$")
_RE_VALOR = re.compile(r"^(-?[\d.,]+|-|#¡?DIV/0!)$")

# Equivalencia nombre → código, tal como la publica el BCE en las páginas que traen el
# código (incluye sus erratas: "LIBRA ESTERLIMA", "RAND SUAFRICA").
MONEDAS = {
    "EURO": "EUR", "YEN JAPONES": "JPY", "FRANCO SUIZO": "CHF", "LIBRA ESTERLINA": "GBP",
    "LIBRA ESTERLIMA": "GBP", "DOLAR CANADIENSE": "CAD", "CORONA SUECA": "SEK",
    "CORONA NORUEGA": "NOK", "CORONAS NORUEGAS": "NOK", "CORONA NORUEGAS": "NOK",
    "CORONAS NORUEGA": "NOK", "CORONA DANESA": "DKK", "CORONAS DANESAS": "DKK",
    "DOLAR AUSTRALIANO": "AUD", "DOLAR DE SINGAPUR": "SGD", "CORONA CHECA": "CZK",
    "RENMINBI YUAN CHINO": "CNY", "RENMINBI YUSN CHINO": "CNY", "NUEVO PESO MEXICANO": "MXN",
    "BAHT TAILANDES": "THB", "NUEVO SOL PERUANO": "PEN", "PESO COLOMBIANO": "COP",
    "PESO CHILENO": "CLP", "REAL BRASILERO": "BRL", "PESO ARGENTINO": "ARS",
    "PESO URUGUAYO": "UYU", "DOLAR NEOZELANDES": "NZD", "RAND SUDAFRICA": "ZAR",
    "RAND SUAFRICA": "ZAR", "DOLAR HONG KONG": "HKD", "PESO DOMINICANO": "DOP",
    "PARAGUAY GUARANI": "PYG", "DIRHAM DE EMIRATOS": "AED",
}  # fmt: skip


# Páginas cuyo encabezado trae un periodo distinto del nombre del archivo y en las que se
# verificó que manda el nombre (regla explícita, contrato §2b):
# - cane0423.htm dice "Abril de 2022", pero sus totales no son los de cane0422.htm y abril +
#   mayo + junio de 2023 suman el II trimestre de 2023 (cane_IIT_23.htm) al dólar.
PERIODO_SEGUN_NOMBRE = {"cane0423.htm"}


TOTALES = {"", "TOTAL", "TOTALUSD"}


class PeriodoDistinto(ValueError):
    """El periodo de la página no es el que dice el nombre del archivo."""


@dataclass(frozen=True)
class ValorDivisa:
    fecha: date
    periodicidad: str
    moneda: str  # ISO 4217, o TOTAL
    nombre_moneda: str
    operacion: str  # COMPRA o VENTA
    valor_moneda: float | None
    valor_usd: float


def periodo_archivo(nombre: str) -> tuple[date, str] | None:
    for regex, tipo in _RE_NOMBRES:
        m = regex.match(nombre)
        if not m:
            continue
        if tipo == "MMAA":
            return fin_de_mes(2000 + int(m[2]), int(m[1])), "MENSUAL"
        if tipo == "MMAAAA":
            return fin_de_mes(int(m[2]), int(m[1])), "MENSUAL"
        if tipo == "TRIM":
            return fin_de_mes(
                2000 + int(m[2]), 3 * _ROMANOS[m[1].upper()]
            ), "TRIMESTRAL"
        return date(2000 + int(m[1]), 12, 31), "ANUAL"
    return None


def _periodo_texto(texto: str, fecha: date, periodicidad: str) -> bool:
    """¿El "Período: …" de la página describe (fecha, periodicidad)?"""
    t = normalizar_nombre(texto)
    if str(fecha.year) not in t:
        return False
    meses = [n for p in t.split() if (n := mes(p))]
    if periodicidad == "ANUAL":
        return "ANUAL" in t or meses[:2] == [1, 12]
    if periodicidad == "MENSUAL":
        return meses[:1] == [fecha.month]
    return len(meses) >= 2 and meses[0] == fecha.month - 2 and meses[1] == fecha.month


def numero(celda: str, decimal: str) -> float:
    miles = "." if decimal == "," else ","
    return float(celda.replace(miles, "").replace(decimal, "."))


def leer_texto(texto: str, nombre_archivo: str, source_file: str):
    fecha, periodicidad = periodo_archivo(nombre_archivo)
    tabla = filas(texto)
    textos = [c for f in tabla for c in f]
    i_per = next(
        (i for i, c in enumerate(textos) if normalizar_nombre(c).startswith("PERIODO")),
        None,
    )
    descripcion = None
    if i_per is not None:
        descripcion = textos[i_per]
        if normalizar_nombre(descripcion) in ("PERIODO",):
            descripcion = textos[i_per + 1]
    if nombre_archivo in PERIODO_SEGUN_NOMBRE:
        pass
    elif descripcion is None or not _periodo_texto(descripcion, fecha, periodicidad):
        raise PeriodoDistinto(f"{nombre_archivo}: el periodo de la página ({descripcion!r}) no es "
                         f"{periodicidad} {fecha}")  # fmt: skip
    filas_valores = []
    for k, f in enumerate(tabla):
        numeros = [c for c in f if _RE_NUM.match(c)]
        if len(numeros) < 2:
            continue
        no_vacias = [c for c in f if c]
        etiqueta_total = " ".join(c for c in no_vacias if not _RE_NUM.match(c))
        # El total viene como "TOTAL USD", "TOTAL | USD", "TOTALUSD" o sin etiqueta.
        if (
            len(numeros) == 2
            and normalizar_nombre(etiqueta_total).replace(" ", "") in TOTALES
        ):
            filas_valores.append((k, etiqueta_total, numeros))  # total
        elif len(f) >= 7 and all(_RE_VALOR.match(c) or not c for c in f[-6:]):
            etiqueta = " ".join(c for c in f[:-6] if c)
            filas_valores.append((k, etiqueta, [c or "-" for c in f[-6:]]))
        else:
            filas_valores.append((k, etiqueta_total, no_vacias))  # irá a rechazo
    cotizaciones = [
        v[2] for _, _, v in filas_valores if len(v) == 6 and _RE_NUM.match(v[2])
    ]
    if cotizaciones:
        decimal = "," if any("," in c and "." not in c for c in cotizaciones) else "."
    else:  # sin cotizaciones (anual 2023): el separador de miles que se repite
        todos = [c for _, _, v in filas_valores for c in v if _RE_NUM.match(c)]
        if any(c.count(".") > 1 for c in todos):
            decimal = ","
        elif any(c.count(",") > 1 for c in todos):
            decimal = "."
        else:
            raise ValueError(
                f"{nombre_archivo}: no se puede saber el separador decimal"
            )

    def num(c: str) -> float | None:
        return numero(c, decimal) if _RE_NUM.match(c) else None

    valores, rechazos, vistas = [], [], {}
    for k, etiqueta, v in filas_valores:
        clave = normalizar_nombre(etiqueta)
        if len(v) == 2 and (not clave or clave.startswith("TOTAL")):
            for operacion, b in (("COMPRA", v[0]), ("VENTA", v[1])):
                valores.append(ValorDivisa(fecha, periodicidad, "TOTAL", "Total", operacion,
                                           None, num(b) or 0.0))  # fmt: skip
            continue
        m = _RE_ISO.search(etiqueta)
        nombre = " ".join(_RE_ISO.sub("", etiqueta).split()) if m else etiqueta
        codigo = m[1] if m else MONEDAS.get(normalizar_nombre(nombre))
        if len(v) != 6 or not codigo:
            motivo = "FILA_INCOMPLETA" if len(v) != 6 else "MONEDA_SIN_CODIGO"
            rechazos.append(Rechazo(source_file, k + 1, motivo, f"{nombre_archivo}: {etiqueta!r}",
                                    {"valores": v}, "divisas"))  # fmt: skip
            continue
        if codigo in vistas:
            if vistas[codigo] != v:
                rechazos.append(Rechazo(source_file, k + 1, "MONEDA_REPETIDA",
                                        f"{nombre_archivo}: {codigo} con valores distintos",
                                        {"valores": v}, "divisas"))  # fmt: skip
            continue
        vistas[codigo] = v
        for operacion, (a, b) in (("COMPRA", v[0:2]), ("VENTA", v[3:5])):
            if num(b) is None:
                continue  # sin operación
            valores.append(ValorDivisa(fecha, periodicidad, codigo, nombre, operacion,
                                       num(a), num(b)))  # fmt: skip
    if not any(v.moneda == "TOTAL" for v in valores):
        raise ValueError(f"{nombre_archivo}: no se encontró la fila TOTAL")
    return valores, rechazos


def leer(ruta: Path, source_file: str):
    return leer_texto(decodificar(ruta.read_bytes()), ruta.name, source_file)
