"""Parser de las reservas internacionales (perfil: docs/fuentes/bce_reservas.md).

- ReservasInternacionales.xlsx, hojas "Mensual ene 2000-<mes> <año>" y "Anual 2000-<año>":
  formato ancho → cuadro RESERVAS_INTERNACIONALES (mensual y anual).
- ReservasInternacionales.xlsx, hoja "Anual 1927-1999": años en filas, rubros en columnas
  → cuadro RESERVA_MONETARIA_HISTORICA (anual).
- RI.xlsx, hoja "RMI y RILD": columna RMI 1990-01 a 1999-12 → RESERVA_MONETARIA_HISTORICA
  (mensual). La columna RILD (2000-2014) no se carga: repite el total RI de la hoja
  mensual; solo se compara (`comparar_rild`).
"""

from __future__ import annotations

from datetime import date, datetime
from pathlib import Path

import openpyxl

from banco_central_ecuador.nucleo.cuadro import (
    Cuadro,
    Rubro,
    Valor,
    es_numero,
    fin_de_mes,
    leer_ancho,
    texto,
)

CUADRO_RI = "RESERVAS_INTERNACIONALES"
CUADRO_RMI = "RESERVA_MONETARIA_HISTORICA"

ETIQUETA_RMI = "Reserva Monetaria Internacional Neta"
TOTAL_RI = {"RI": ("RI", "Reservas Internacionales")}

# Hoja "Anual 1927-1999": columna (base 0) → (código, etiqueta esperada en la fila 9,
# nivel, padre, signo). Las etiquetas se comparan sin tildes ni mayúsculas.
COLUMNAS_1927 = {
    2: ("RMI", None, 0, None, 1),
    3: ("A", "TOTAL", 1, "RMI", 1),
    4: ("A.1", "Oro Monetario", 2, "A", 1),
    5: ("A.2", "Posición tramo de reserva en el FMI y DEG", 2, "A", 1),
    6: ("A.3", "Numerario y depósitos en moneda extranjera", 2, "A", 1),
    7: ("A.4", "Convenios y acuerdos de pago", 2, "A", 1),
    8: ("A.5", "Otros activos en moneda extranjera", 2, "A", 1),
    9: ("P", "TOTAL", 1, "RMI", -1),
    10: ("P.1", "Corresponsales", 2, "P", 1),
    11: ("P.2", "Convenios y acuerdos de pago", 2, "P", 1),
    12: ("P.3", "Uso de crédito del FMI", 2, "P", 1),
    13: ("P.4", "Otros", 2, "P", 1),
}
ETIQUETAS_TOTAL_1927 = {"A": "Activos internacionales", "P": "Pasivos internacionales"}


def _norm(t: str) -> str:
    from banco_central_ecuador.nucleo.texto import normalizar_nombre

    return normalizar_nombre(t)


def _hoja(wb, prefijo: str):
    for nombre in wb.sheetnames:
        if texto(nombre).lower().startswith(prefijo.lower()):
            return wb[nombre]
    raise ValueError(f"No está la hoja '{prefijo}…' (hojas: {wb.sheetnames})")


def leer_composicion(ruta: Path, source_file: str) -> Cuadro:
    """Hojas mensual y anual 2000-… → un solo cuadro con periodicidad MENSUAL y ANUAL."""
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    mensual = leer_ancho(_hoja(wb, "Mensual").iter_rows(values_only=True), CUADRO_RI,
                         source_file, TOTAL_RI, range(0, 4))  # fmt: skip
    anual = leer_ancho(_hoja(wb, "Anual 2000").iter_rows(values_only=True), CUADRO_RI,
                       source_file, TOTAL_RI, range(0, 3))  # fmt: skip
    for c in (mensual, anual):
        if not c.rubros or c.rubros[0].codigo != "1" or c.rubros[-1].codigo != "RI":
            raise ValueError(
                f"{CUADRO_RI}: encabezado inesperado; rubros {[r.codigo for r in c.rubros]}"
            )
    codigos_m = {r.codigo for r in mensual.rubros}
    faltan = [r.codigo for r in anual.rubros if r.codigo not in codigos_m]
    if faltan:
        raise ValueError(f"{CUADRO_RI}: rubros anuales sin par mensual: {faltan}")
    return Cuadro(CUADRO_RI, mensual.rubros, mensual.valores + anual.valores,
                  mensual.rechazos + anual.rechazos)  # fmt: skip


def leer_historica_anual(ruta: Path, source_file: str) -> Cuadro:
    """Hoja "Anual 1927-1999": años en la columna B, rubros en C..N."""
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    filas = list(_hoja(wb, "Anual 1927").iter_rows(values_only=True))
    i_enc = next(
        (
            i
            for i, f in enumerate(filas)
            if _norm(texto(f[1] if len(f) > 1 else "")) == "ANO"
        ),
        None,
    )
    if i_enc is None:
        raise ValueError(f"{CUADRO_RMI}: no está el encabezado 'Año'")
    sub = filas[i_enc + 1]
    for col, (codigo, esperada, *_) in COLUMNAS_1927.items():
        if esperada and _norm(texto(sub[col])) != _norm(esperada):
            raise ValueError(
                f"{CUADRO_RMI}: columna {col + 1} dice {texto(sub[col])!r}, se esperaba {esperada!r}"
            )
    if "RESERVA MONETARIA INTERNACIONAL" not in _norm(texto(filas[i_enc][2])):
        raise ValueError(f"{CUADRO_RMI}: la columna C no es la RMI")
    cuadro = Cuadro(CUADRO_RMI)
    for orden, (col, (codigo, esperada, nivel, padre, signo)) in enumerate(
        COLUMNAS_1927.items(), start=1
    ):
        etiqueta = (
            ETIQUETA_RMI
            if codigo == "RMI"
            else ETIQUETAS_TOTAL_1927.get(codigo, esperada)
        )
        original = texto(filas[i_enc][col]) if codigo == "RMI" else texto(sub[col])
        cuadro.rubros.append(
            Rubro(codigo, etiqueta, original, nivel, padre, orden, signo)
        )
    for i in range(i_enc + 2, len(filas)):
        f = filas[i]
        anio = texto(f[1] if len(f) > 1 else "")
        if not (anio.isdigit() and len(anio) == 4):
            continue
        for col, (codigo, *_) in COLUMNAS_1927.items():
            v = f[col] if col < len(f) else None
            if es_numero(v):
                cuadro.valores.append(
                    Valor(codigo, date(int(anio), 12, 31), "ANUAL", float(v))
                )
    return cuadro


def leer_ri(ruta: Path, source_file: str) -> tuple[Cuadro, dict[date, float]]:
    """RI.xlsx: RMI mensual (al cuadro histórico) y RILD mensual (solo para comparar)."""
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    filas = list(_hoja(wb, "RMI y RILD").iter_rows(values_only=True))
    enc = next((f for f in filas if texto(f[1] if len(f) > 1 else "") == "RMI"), None)
    if enc is None or "RILD" not in texto(enc[2]):
        raise ValueError("RI.xlsx: no está el encabezado RMI / RILD")
    # Sin rubros: el rubro RMI lo registra la hoja anual 1927-1999 (misma etiqueta, sin
    # pisarla con la de este archivo), que se carga antes.
    cuadro = Cuadro(CUADRO_RMI)
    rild: dict[date, float] = {}
    for f in filas:
        if not isinstance(f[0], datetime):
            continue
        fecha = fin_de_mes(f[0].year, f[0].month)
        if es_numero(f[1]):
            cuadro.valores.append(Valor("RMI", fecha, "MENSUAL", float(f[1])))
        if len(f) > 2 and es_numero(f[2]):
            rild[fecha] = float(f[2])
    return cuadro, rild


def comparar_rild(
    rild: dict[date, float], composicion: Cuadro, tolerancia=0.5
) -> list[str]:
    """Meses en que la RILD de RI.xlsx difiere del total RI de la hoja mensual."""
    ri = {v.fecha: v.valor_musd for v in composicion.valores
          if v.codigo_rubro == "RI" and v.periodicidad == "MENSUAL"}  # fmt: skip
    return [f"{f:%Y-%m}: RILD {x:.2f} vs RI {ri[f]:.2f}"
            for f, x in sorted(rild.items()) if f in ri and abs(x - ri[f]) > tolerancia]  # fmt: skip
