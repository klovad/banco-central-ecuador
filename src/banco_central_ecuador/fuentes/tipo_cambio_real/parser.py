"""Parser del ITCER (perfil: docs/fuentes/bce_tipo_cambio_real.md).

Hoja `Base 2018=100`: columna B = índice efectivo real; C…R = bilateral real con 16 socios,
nombrados en la fila 3. Un bloque anual (1995–2025) y uno mensual (`1995 Enero`, luego
`Febrero`…). El anual se guarda tal como se publica: no es el promedio de los meses (BC12).

El archivo trae U+FFFD en lugar de tildes (`M�xico`): cada socio se declara con su nombre
correcto y se compara con `nucleo.estructura.coincide`.
"""

from __future__ import annotations

from pathlib import Path

import openpyxl

from banco_central_ecuador.nucleo.cuadro import texto
from banco_central_ecuador.nucleo.estructura import coincide
from banco_central_ecuador.nucleo.indice import TODOS, ValorIndice
from banco_central_ecuador.nucleo.largo import Columna, leer_largo

HOJA = "Base 2018=100"
SOCIOS = [
    "Estados Unidos de América", "China", "Colombia", "México", "Perú", "Alemania",
    "Panamá", "España", "Japón", "Brasil", "Rusia", "Corea del Sur", "Países Bajos",
    "Chile", "Italia", "Vietnam",
]  # fmt: skip
COLUMNAS = [Columna(1, TODOS, "ITCER efectivo real", "")] + [
    Columna(2 + k, s, s, s) for k, s in enumerate(SOCIOS)
]


def leer_filas(filas: list[tuple], source_file: str) -> list[ValorIndice]:
    grupos = filas[1]
    for col, esperado in ((1, "EFECTIVO REAL"), (2, "BILATERAL REAL")):
        visto = texto(grupos[col]) if col < len(grupos) else ""
        if not coincide(visto, esperado):
            raise ValueError(f"ITCER: la columna {col + 1} de la fila 2 trae {visto!r}; "
                             f"se esperaba {esperado!r}")  # fmt: skip
    c = leer_largo(filas, "ITCER", source_file, COLUMNAS, 2, coincide)
    if c.rechazos:
        raise ValueError(
            f"ITCER: celdas no numéricas: {[r.detalle for r in c.rechazos][:3]}"
        )
    return [
        ValorIndice(
            "ITCER_EFECTIVO", TODOS, "AGREGADO", v.fecha, v.periodicidad, v.valor_musd
        )
        if v.codigo_rubro == TODOS
        else ValorIndice(
            "ITCER_BILATERAL",
            v.codigo_rubro,
            "PAIS",
            v.fecha,
            v.periodicidad,
            v.valor_musd,
        )  # fmt: skip
        for v in c.valores
    ]


def leer(ruta: Path, source_file: str) -> list[ValorIndice]:
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    try:
        if HOJA not in wb.sheetnames:
            raise ValueError(
                f"ITCER: no está la hoja {HOJA!r} (cambio de base?): {wb.sheetnames}"
            )
        filas = list(wb[HOJA].iter_rows(values_only=True))
    finally:
        wb.close()
    return leer_filas(filas, source_file)
