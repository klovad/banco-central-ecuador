"""Parser de deuda externa (perfil: docs/fuentes/bce_deuda_externa.md).

- DeudaExternaTotalMensual.xlsx → DEUDA_EXTERNA_TOTAL: saldo a fin de mes de la deuda
  externa pública, privada y total, desde 2008-01. Las columnas de % del PIB y de
  variación no se cargan (derivadas, BC5).
- DeudaExternaPublica.xlsx → DEUDA_EXTERNA_PUBLICA: movimiento de la deuda pública, con
  un bloque anual (1996–2025) y uno mensual (desde 2000-01) en la misma hoja. Las columnas
  se verifican por su letra de fórmula (`a`, `f=b+c+d+e`, `n=a+f-i+m`), y el árbol sigue
  esas fórmulas. La columna de % del PIB no se carga.
- DeudaExternaPrivada.xlsx → DEUDA_EXTERNA_PRIVADA: movimiento de la deuda privada, con el
  mismo formato (anual desde 2007, mensual desde 2008-01).

**Los flujos mensuales son acumulados en el año.** En el bloque mensual, `SALDO INICIAL` es
el del año y se repite en todos los meses, y desembolsos, amortizaciones, intereses y
ajustes van acumulados desde enero: así cumple cada mes la fórmula de la fuente
`n = a + f − i + m` (may-2000: 13.372,4 + 430,1 − 263,3 − 92,3 = 13.446,9). Se guardan tal
como se publican y la etiqueta lo dice; no se restan para obtener el flujo del mes (BC5).
En el bloque anual, el acumulado en el año es el total del año.
"""

from __future__ import annotations

from pathlib import Path

import openpyxl

from banco_central_ecuador.nucleo.cuadro import Cuadro, texto
from banco_central_ecuador.nucleo.estructura import coincide
from banco_central_ecuador.nucleo.largo import Columna as C
from banco_central_ecuador.nucleo.largo import leer_largo

ACUM = " (acumulado en el año)"

TOTAL = [
    C(1, "PUB", "Deuda externa pública", "DEUDA EXTERNA PÚBLICA", "TOTAL"),
    C(2, "PRIV", "Deuda externa privada", "DEUDA EXTERNA PRIVADA", "TOTAL"),
    C(3, "TOTAL", "Deuda externa total", "TOTAL DEUDA EXTERNA"),
]

PUBLICA = [
    C(1, "a", "Saldo inicial del año", "a", "n"),
    C(2, "b", "Desembolsos efectivos" + ACUM, "b", "f"),
    C(3, "c", "Desembolsos refinanciados" + ACUM, "c", "f"),
    C(4, "d", "Capitalización de intereses" + ACUM, "d", "f"),
    C(5, "e", "Descuento" + ACUM, "e", "f"),
    C(6, "f", "Desembolsos" + ACUM, "f", "n"),
    C(7, "g", "Amortizaciones efectivas" + ACUM, "g", "i"),
    C(8, "h", "Amortizaciones refinanciadas y condonadas" + ACUM, "h", "i"),
    C(9, "i", "Amortizaciones" + ACUM, "i", "n", -1),
    C(10, "j", "Intereses efectivos" + ACUM, "j", "l"),
    C(11, "k", "Intereses refinanciados y condonados" + ACUM, "k", "l"),
    C(12, "l", "Intereses" + ACUM, "l"),
    C(13, "m", "Ajustes" + ACUM, "m", "n"),
    C(14, "n", "Saldo final", "n", "p"),
    C(15, "o", "Atrasos de intereses acumulados a fin de periodo", "o", "p"),
    C(16, "p", "Saldo final más atrasos de intereses", "p"),
]


# Mismo formato que la pública, sin atrasos de intereses y con amortizaciones e intereses
# "no registrados". Fórmula de la fuente: m = a + d − h + l.
PRIVADA = [
    C(1, "a", "Saldo inicial del año", "a", "m"),
    C(2, "b", "Desembolsos efectivos" + ACUM, "b", "d"),
    C(3, "c", "Desembolsos refinanciados" + ACUM, "c", "d"),
    C(4, "d", "Desembolsos" + ACUM, "d", "m"),
    C(5, "e", "Amortizaciones efectivas" + ACUM, "e", "h"),
    C(6, "f", "Amortizaciones refinanciadas y condonadas" + ACUM, "f", "h"),
    C(7, "g", "Amortizaciones no registradas" + ACUM, "g", "h"),
    C(8, "h", "Amortizaciones" + ACUM, "h", "m", -1),
    C(9, "i", "Intereses efectivos" + ACUM, "i", "k"),
    C(10, "j", "Intereses no registrados" + ACUM, "j", "k"),
    C(11, "k", "Intereses" + ACUM, "k"),
    C(12, "l", "Ajustes" + ACUM, "l", "m"),
    C(13, "m", "Saldo final", "m"),
]


def _letra(celda: str, marca: str) -> bool:
    return texto(celda).split("=")[0].strip() == marca


# archivo → (código de cuadro, columnas, fila de marcas (base 0), comparación)
ARCHIVOS = {
    "DeudaExternaTotalMensual.xlsx": ("DEUDA_EXTERNA_TOTAL", TOTAL, 1, coincide),
    "DeudaExternaPublica.xlsx": ("DEUDA_EXTERNA_PUBLICA", PUBLICA, 3, _letra),
    "DeudaExternaPrivada.xlsx": ("DEUDA_EXTERNA_PRIVADA", PRIVADA, 3, _letra),
}


def leer(ruta: Path, source_file: str) -> Cuadro:
    codigo, columnas, fila_marcas, comparar = ARCHIVOS[ruta.name]
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    try:
        filas = list(wb.worksheets[0].iter_rows(values_only=True))
    finally:
        wb.close()
    return leer_largo(filas, codigo, source_file, columnas, fila_marcas, comparar)
