"""Parser del reporte monetario semanal (perfil: docs/fuentes/bce_reporte_monetario.md).

Del libro BMS_DDMMAAAA.xlsx se cargan cuatro hojas, todas con la serie mensual completa:

- IMS1.1 → OFERTA_MONETARIA: formato largo (un mes por fila; el año solo en enero) y una
  columna por agregado, con su letra de fórmula en la fila siguiente al encabezado
  (`a`, `e=a+b+c+d`, `k=a+b+c+h+i+j`). Los multiplicadores (`l=e/k`, `m=g/k`) no se
  cargan: son razones derivadas (BC5).
- IMS3 → PANORAMA_BCE, IMS8 → PANORAMA_MONETARIO, IMS10 → PANORAMA_FINANCIERO: formato
  ancho con prefijos romanos y de letra (`nucleo.cuadro.leer_ancho`). Las columnas
  semanales del final (fecha en vez de mes) no se cargan.
"""

from __future__ import annotations

from datetime import date
from pathlib import Path

import openpyxl

from banco_central_ecuador.nucleo.cuadro import (
    MESES,
    Cuadro,
    Rubro,
    Valor,
    es_numero,
    fin_de_mes,
    leer_ancho,
    limpiar_etiqueta,
    texto,
)
from banco_central_ecuador.nucleo.texto import normalizar_nombre

PANORAMAS = {
    "IMS3": "PANORAMA_BCE",
    "IMS8": "PANORAMA_MONETARIO",
    "IMS10": "PANORAMA_FINANCIERO",
}
CUADRO_OFERTA = "OFERTA_MONETARIA"

# Regla de derivación explícita (contrato §2b). En IMS3, "c.1 Crédito neto al gobierno
# central" no publica su fórmula, pero IMS8 e IMS10 sí ("c.1.1 - c.1.2") y los números de
# IMS3 la cumplen en los 250 meses (ene-2006: 1142,18 - 998,42 = 143,76). La regla BCE_J1
# lo verifica en cada carga.
SIGNOS_EXPLICITOS = {"PANORAMA_BCE": {"c.1.2": -1}}

# IMS1.1: letra de fórmula → (encabezado esperado, etiqueta, nivel, padre, cuadra_con_hijos).
# M2 (g) = M1 (e) + cuasidinero (f); M1 = a+b+c+d. La base monetaria (k = a+b+c+h+i+j)
# comparte a, b y c con M1: no forma árbol, así que sus componentes propios (h, i, j)
# cuelgan de ella sin exigir que sumen (cuadra_con_hijos = False).
COLUMNAS_OFERTA = {
    "a": (
        "Especies Monetarias en Circulación",
        "Especies monetarias en circulación",
        2,
        "e",
        True,
    ),
    "b": ("Moneda Fraccionaria", "Moneda fraccionaria", 2, "e", True),
    "c": ("Dinero Electrónico", "Dinero electrónico", 2, "e", True),
    "d": ("Depósitos a la vista", "Depósitos a la vista", 2, "e", True),
    "e": ("OFERTA MONETARIA M1", "Oferta monetaria (M1)", 1, "g", True),
    "f": ("Cuasidinero", "Cuasidinero", 1, "g", True),
    "g": ("LIQUIDEZ TOTAL M2", "Liquidez total (M2)", 0, None, True),
    "h": ("Reservas Bancarias", "Reservas bancarias", 1, "k", True),
    "i": ("Caja BCE", "Caja BCE", 1, "k", True),
    "j": ("Caja OSD", "Caja de las otras sociedades de depósito", 1, "k", True),
    "k": ("BASE MONETARIA BM", "Base monetaria", 0, None, False),
}
DERIVADAS = {"l", "m"}  # multiplicadores M1/BM y M2/BM

MESES_LARGOS = {
    "ENERO": 1, "FEBRERO": 2, "MARZO": 3, "ABRIL": 4, "MAYO": 5, "JUNIO": 6, "JULIO": 7,
    "AGOSTO": 8, "SEPTIEMBRE": 9, "SETIEMBRE": 9, "OCTUBRE": 10, "NOVIEMBRE": 11,
    "DICIEMBRE": 12,
}  # fmt: skip


def _mes(t: str) -> int | None:
    t = normalizar_nombre(t)
    return MESES_LARGOS.get(t) or MESES.get(t[:3])


def leer_oferta(filas: list[tuple], source_file: str) -> Cuadro:
    i_enc = next((i for i, f in enumerate(filas)
                  if normalizar_nombre(texto(f[0] if f else "")) == "PERIODO"), None)  # fmt: skip
    if i_enc is None:
        raise ValueError(f"{CUADRO_OFERTA}: no está el encabezado 'Período'")
    encabezado, formulas = filas[i_enc], filas[i_enc + 1]
    columnas: dict[int, str] = {}
    for col in range(2, len(formulas)):
        letra = texto(formulas[col]).split("=")[0].strip()
        if not letra:
            continue
        if letra in DERIVADAS:
            continue
        if letra not in COLUMNAS_OFERTA:
            raise ValueError(
                f"{CUADRO_OFERTA}: columna nueva {letra!r} ({texto(encabezado[col])!r})"
            )
        esperado = COLUMNAS_OFERTA[letra][0]
        visto, _ = limpiar_etiqueta(texto(encabezado[col]))
        if normalizar_nombre(visto) != normalizar_nombre(esperado):
            raise ValueError(
                f"{CUADRO_OFERTA}: columna {letra} dice {visto!r}, se esperaba {esperado!r}"
            )
        columnas[col] = letra
    if set(columnas.values()) != set(COLUMNAS_OFERTA):
        faltan = sorted(set(COLUMNAS_OFERTA) - set(columnas.values()))
        raise ValueError(f"{CUADRO_OFERTA}: faltan columnas {faltan}")

    cuadro = Cuadro(CUADRO_OFERTA)
    for orden, (col, letra) in enumerate(sorted(columnas.items()), start=1):
        _, etiqueta, nivel, padre, cuadra = COLUMNAS_OFERTA[letra]
        original, notas = (
            texto(encabezado[col]),
            limpiar_etiqueta(texto(encabezado[col]))[1],
        )
        cuadro.rubros.append(Rubro(letra, etiqueta, original, nivel, padre, orden, 1, notas,
                                   cuadra))  # fmt: skip
    anio = None
    for f in filas[i_enc + 2 :]:
        if f and es_numero(f[0]) and 1990 <= f[0] <= 2100:
            anio = int(f[0])
        mes = _mes(texto(f[1])) if len(f) > 1 and isinstance(f[1], str) else None
        if anio is None or mes is None:
            continue
        fecha = fin_de_mes(anio, mes)
        for col, letra in columnas.items():
            v = f[col] if col < len(f) else None
            if es_numero(v):
                cuadro.valores.append(Valor(letra, fecha, "MENSUAL", float(v)))
    return cuadro


def leer(ruta: Path, source_file: str) -> list[Cuadro]:
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    faltan = [h for h in ("IMS1.1", *PANORAMAS) if h not in wb.sheetnames]
    if faltan:
        raise ValueError(f"BMS sin las hojas {faltan} (hojas: {wb.sheetnames})")
    cuadros = [leer_oferta(list(wb["IMS1.1"].iter_rows(values_only=True)), source_file)]
    for hoja, codigo in PANORAMAS.items():
        c = leer_ancho(wb[hoja].iter_rows(values_only=True), codigo, source_file, {},
                       range(0, 1), SIGNOS_EXPLICITOS.get(codigo))  # fmt: skip
        if (
            not c.rubros
            or c.rubros[0].codigo != "I"
            or "III" not in {r.codigo for r in c.rubros}
        ):
            raise ValueError(
                f"{codigo}: encabezado inesperado; rubros {[r.codigo for r in c.rubros][:5]}"
            )
        cuadros.append(c)
    return cuadros


def fecha_de_nombre(nombre: str) -> date:
    """'BMS_19112026.xlsx' → 2026-11-19."""
    digitos = Path(nombre).stem.split("_")[-1][:8]
    return date(int(digitos[4:8]), int(digitos[2:4]), int(digitos[0:2]))
