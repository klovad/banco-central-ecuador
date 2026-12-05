"""Lector de cuadros en formato largo: un periodo por fila y un rubro por columna.

Lo usan los cuadros de deuda externa. Cada columna se declara en el parser (`Columna`) con
el encabezado o la letra de fórmula que debe traer; si la hoja trae otra cosa, la carga falla
(encabezado esperado, contrato §5).

Periodos en la primera columna:

- un año (`1996`, número o texto) → ANUAL, 31-dic;
- `2008 Enero` (año y mes; el BCE a veces pone dos espacios) → MENSUAL, y fija el año;
- `Febrero` → MENSUAL con el último año visto;
- `2026-09` (AAAA-MM) → MENSUAL.

Las filas cuya primera celda no es un periodo (notas, fuente, vacías) se saltan.
"""

from __future__ import annotations

import re
from collections.abc import Callable
from dataclasses import dataclass
from datetime import date

from banco_central_ecuador.nucleo.cuadro import (
    MESES,
    SIN_DATO,
    Cuadro,
    Rubro,
    Valor,
    es_numero,
    fin_de_mes,
    texto,
)
from banco_central_ecuador.nucleo.rechazo import Rechazo
from banco_central_ecuador.nucleo.texto import normalizar_nombre

MESES_LARGOS = {
    "ENERO": 1, "FEBRERO": 2, "MARZO": 3, "ABRIL": 4, "MAYO": 5, "JUNIO": 6, "JULIO": 7,
    "AGOSTO": 8, "SEPTIEMBRE": 9, "SETIEMBRE": 9, "OCTUBRE": 10, "NOVIEMBRE": 11,
    "DICIEMBRE": 12,
}  # fmt: skip

_RE_ANIO_MES = re.compile(r"^(19\d\d|20\d\d)\s+(\S.*)$")
_RE_ANIO = re.compile(r"^(19\d\d|20\d\d)$")
_RE_ISO = re.compile(r"^(19\d\d|20\d\d)-(0[1-9]|1[0-2])$")


@dataclass(frozen=True)
class Columna:
    """Una columna esperada: posición (base 0), código del rubro, etiqueta, padre, signo,
    si sus componentes la explican (`cuadra`) y `marca`, el texto que debe traer el
    encabezado (o la letra de fórmula) en esa columna."""

    col: int
    codigo: str
    etiqueta: str
    marca: str
    padre: str | None = None
    signo: int = 1
    cuadra: bool = True


def mes(t: str) -> int | None:
    t = normalizar_nombre(t)
    return MESES_LARGOS.get(t) or MESES.get(t[:3])


def periodo(celda, anio: int | None) -> tuple[date, str, int] | None:
    """Primera celda de la fila → (fecha, periodicidad, año vigente), o None."""
    if es_numero(celda) and float(celda).is_integer() and 1900 <= celda <= 2100:
        return date(int(celda), 12, 31), "ANUAL", int(celda)
    t = texto(celda)
    if _RE_ANIO.match(t):
        return date(int(t), 12, 31), "ANUAL", int(t)
    if m := _RE_ISO.match(t):
        return fin_de_mes(int(m.group(1)), int(m.group(2))), "MENSUAL", int(m.group(1))
    m = _RE_ANIO_MES.match(t)
    if m and (n := mes(m.group(2))):
        return fin_de_mes(int(m.group(1)), n), "MENSUAL", int(m.group(1))
    if anio and t and (n := mes(t)):
        return fin_de_mes(anio, n), "MENSUAL", anio
    return None


def leer_largo(
    filas: list[tuple],
    codigo_cuadro: str,
    source_file: str,
    columnas: list[Columna],
    fila_marcas: int,
    coincide: Callable[[str, str], bool],
) -> Cuadro:
    """`fila_marcas`: fila (base 0) donde se verifica la `marca` de cada columna; los datos
    empiezan después. `coincide(celda, marca)` decide si la celda trae la marca."""
    marcas = filas[fila_marcas]
    for c in columnas:
        visto = texto(marcas[c.col]) if c.col < len(marcas) else ""
        if not coincide(visto, c.marca):
            raise ValueError(f"{codigo_cuadro}: la columna {c.col + 1} trae {visto!r}; "
                             f"se esperaba {c.marca!r}")  # fmt: skip
    padres = {c.codigo: c.padre for c in columnas}

    def nivel(codigo: str) -> int:
        n, p = 0, padres[codigo]
        while p:
            n, p = n + 1, padres[p]
        return n

    cuadro = Cuadro(codigo_cuadro)
    cuadro.rubros = [
        Rubro(
            c.codigo,
            c.etiqueta,
            c.etiqueta,
            nivel(c.codigo),
            c.padre,
            k,
            c.signo,
            None,
            c.cuadra,
        )  # fmt: skip
        for k, c in enumerate(columnas, start=1)
    ]
    anio = None
    vistos: set[tuple[date, str]] = set()
    for i in range(fila_marcas + 1, len(filas)):
        fila = filas[i]
        p = periodo(fila[0] if fila else None, anio)
        if p is None:
            continue
        fecha, periodicidad, anio = p
        if (fecha, periodicidad) in vistos:
            raise ValueError(
                f"{codigo_cuadro}: periodo repetido {fecha} (fila {i + 1})"
            )
        vistos.add((fecha, periodicidad))
        for c in columnas:
            v = fila[c.col] if c.col < len(fila) else None
            if es_numero(v):
                cuadro.valores.append(Valor(c.codigo, fecha, periodicidad, float(v)))
            elif texto(v).lower() not in SIN_DATO:
                cuadro.rechazos.append(Rechazo(source_file, i + 1, "VALOR_NO_NUMERICO",
                                               f"{codigo_cuadro} {c.codigo} {fecha}: {v!r}",
                                               {"periodo": texto(fila[0]), "valor": str(v)},
                                               codigo_cuadro))  # fmt: skip
    if not cuadro.valores:
        raise ValueError(f"{codigo_cuadro}: no se interpretó ningún periodo")
    return cuadro
