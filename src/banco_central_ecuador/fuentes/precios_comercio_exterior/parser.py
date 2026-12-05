"""Parser de precios de comercio exterior (perfil: docs/fuentes/bce_precios_comercio_exterior.md).

Tres hojas (`IPX`, `IPM`, `ITI`), cada una con una sola serie mensual (`AAAA-MM`) desde
1990-01, encabezada por una fila `Mes | <nombre del índice>`. La hoja de exportaciones solo
trae el índice general (los subíndices por grupo están en otros archivos, no cargados).

La base (`Enero - diciembre 2024 = 100`) se verifica en IPX e IPM: si cambia, es una serie
nueva y la carga falla. ITI es el cociente IPX / IPM × 100 y no repite la base.
"""

from __future__ import annotations

from pathlib import Path

import openpyxl

from banco_central_ecuador.nucleo.cuadro import texto
from banco_central_ecuador.nucleo.estructura import coincide
from banco_central_ecuador.nucleo.indice import TODOS, ValorIndice
from banco_central_ecuador.nucleo.largo import Columna, leer_largo

BASE = "Enero - diciembre 2024 = 100"
# hoja → (encabezado de la columna B, ¿verifica la base?)
HOJAS = {
    "IPX": ("Índice General EXP", True),
    "IPM": ("Índice General IMP", True),
    "ITI": ("Índice de Términos de Intercambio (ITI)", False),
}


def leer_hoja(filas: list[tuple], hoja: str, source_file: str) -> list[ValorIndice]:
    encabezado, con_base = HOJAS[hoja]
    i_enc = next(
        (i for i, f in enumerate(filas) if f and coincide(texto(f[0]), "Mes")), None
    )
    if i_enc is None:
        raise ValueError(f"{hoja}: no está la fila de encabezado 'Mes'")
    if con_base and not any(f and coincide(texto(f[0]), BASE) for f in filas[:i_enc]):
        raise ValueError(f"{hoja}: no dice {BASE!r} (¿cambió la base?)")
    c = leer_largo(filas, hoja, source_file, [Columna(1, hoja, hoja, encabezado)], i_enc,
                   coincide)  # fmt: skip
    if c.rechazos:
        raise ValueError(
            f"{hoja}: celdas no numéricas: {[r.detalle for r in c.rechazos][:3]}"
        )
    if {v.periodicidad for v in c.valores} != {"MENSUAL"}:
        raise ValueError(f"{hoja}: se esperaban solo meses")
    return [ValorIndice(hoja, TODOS, "AGREGADO", v.fecha, "MENSUAL", v.valor_musd)
            for v in c.valores]  # fmt: skip


def leer(ruta: Path, source_file: str) -> list[ValorIndice]:
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    try:
        faltan = [h for h in HOJAS if h not in wb.sheetnames]
        if faltan:
            raise ValueError(f"Faltan las hojas {faltan} (hojas: {wb.sheetnames})")
        out = []
        for hoja in HOJAS:
            out += leer_hoja(
                list(wb[hoja].iter_rows(values_only=True)), hoja, source_file
            )
    finally:
        wb.close()
    return out
