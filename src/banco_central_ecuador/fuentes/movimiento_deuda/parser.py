"""Parser del movimiento de la deuda externa pública por instrumento
(9_Movimiento_Deuda.xlsx del boletín de balanza de pagos; perfil:
docs/fuentes/bce_movimiento_deuda.md).

Una hoja por periodo (`2016An` … `2025An`, `2016.I` … `2026.II`), en **miles de USD**. Cada
hoja lista instrumentos y deudores por sección (inversión de cartera, créditos comerciales,
préstamos) con 25 columnas de movimiento (saldo inicial, desembolsos, amortizaciones,
costos financieros, ajustes, saldo final, atrasos).

- **Columnas:** el encabezado tuvo cinco variantes entre 2016 y 2026, y en cinco columnas
  cambia el concepto (p. ej. la 4 pasa de "Bienes y servicios" a "Refinanciados"). Cada
  columna se identifica por la etiqueta de su encabezado (`COLUMNAS`): variantes distintas
  son conceptos distintos, no se asume que signifiquen lo mismo. Una etiqueta desconocida
  hace fallar la carga.
- **Filas:** los instrumentos cambian entre periodos (bonos que se emiten y se cancelan),
  así que no se declaran: se descubren. La hoja cierra cada grupo con una fila de
  subtotal por sector (Gobierno, Autoridades Monetarias, Bancos, Otros sectores…) que trae
  las 25 columnas llenas, y cada sección con su total (`I. TOTAL …`). Los miembros de un
  subtotal son las filas desde el subtotal anterior de la misma sección. La regla MDE_J1
  verifica cada subtotal y total.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import date, datetime
from pathlib import Path

import openpyxl

from banco_central_ecuador.nucleo.cuadro import es_numero, fin_de_mes, texto
from banco_central_ecuador.nucleo.estructura import separar_notas
from banco_central_ecuador.nucleo.texto import normalizar_nombre

PRIMERA_COL, ULTIMA_COL = 2, 26
FILAS_ENCABEZADO = (9, 10, 11)  # base 0: filas 10 a 12 de la hoja

# columna → {etiqueta normalizada del encabezado: (código, nombre del concepto)}
COLUMNAS: dict[int, dict[str, tuple[str, str]]] = {
    2: {"SALDO": ("SALDO_INICIAL", "Saldo al inicio del periodo")},
    3: {"EFECTIVOS": ("DES_EFE", "Desembolsos efectivos")},
    4: {"BIENES Y SERVICIOS": ("DES_BYS", "Desembolsos en bienes y servicios"),
        "REFINANCIADOS": ("DES_REF", "Desembolsos refinanciados")},
    5: {"CAPITALIZ INTERESES": ("DES_CAP", "Desembolsos por capitalización de intereses"),
        "CAPITALIZACION DE INTERESES": ("DES_CAP", "Desembolsos por capitalización de intereses"),
        "DESCUENTO": ("DES_DESC", "Desembolsos: descuento")},
    6: {"TOTAL": ("DES_TOT", "Desembolsos, total")},
    7: {"DEL PERIODO": ("AMO_EFE_DP", "Amortizaciones efectivas del periodo")},
    8: {"DE PERIODOS ANTERIORES": ("AMO_EFE_PA", "Amortizaciones efectivas de periodos anteriores")},
    9: {"RECURSOS PROPIOS": ("AMO_EFE_RP", "Amortizaciones efectivas con recursos propios")},
    10: {"CONDONAC DEL PERIODO": ("AMO_COND_DP", "Amortizaciones condonadas del periodo"),
         "REFINANCIADAS Y CONDONADAS": ("AMO_REF", "Amortizaciones refinanciadas y condonadas")},
    11: {"TOTAL": ("AMO_TOT", "Amortizaciones, total")},
    12: {"DEL PERIODO": ("INT_EFE_DP", "Intereses efectivos del periodo")},
    13: {"DE PERIODOS ANTERIORES": ("INT_EFE_PA", "Intereses efectivos de periodos anteriores")},
    14: {"RECURSOS PROPIOS": ("INT_EFE_RP", "Intereses efectivos con recursos propios"),
         "INTERESES REFINANCIADOS": ("INT_REF", "Intereses refinanciados")},
    15: {"DEL PERIODO": ("COM_DP", "Comisiones del periodo")},
    16: {"DE PERIODOS ANTERIORES": ("COM_PA", "Comisiones de periodos anteriores")},
    17: {"CONDONAC DEL PERIODO": ("CF_COND_DP", "Costos financieros condonados del periodo"),
         "CONDONACION": ("CF_COND", "Costos financieros: condonación")},
    18: {"TOTAL": ("CF_TOT", "Costos financieros, total")},
    19: {"AJUSTES": ("AJUSTES", "Ajustes")},
    20: {"SALDO": ("SALDO_FINAL", "Saldo al final del periodo")},
    21: {"CAPITAL": ("ATR_CAP", "Atrasos acumulados de capital")},
    22: {"INTERESES": ("ATR_INT", "Atrasos acumulados de intereses")},
    23: {"ATR INTERESES": ("SALDO_MAS_ATR", "Saldo final más atrasos de intereses")},
    24: {"CAPITAL": ("ATRP_CAP", "Atrasos del periodo: capital")},
    25: {"INTERESES": ("ATRP_INT", "Atrasos del periodo: intereses")},
    26: {"INTERES DE MORA": ("ATRP_MORA", "Atrasos del periodo: interés de mora")},
}  # fmt: skip

SECCIONES = {
    "INVERSION DE CARTERA": "Inversión de cartera",
    "CREDITOS COMERCIALES": "Créditos comerciales",
    "PRESTAMOS": "Préstamos",
}
SECTORES = {
    "GOBIERNO": "Gobierno",
    "AUTORIDADES MONETARIAS": "Autoridades monetarias",
    "BANCOS": "Bancos",
    "OTROS SECTORES SOCIEDADES PUBLICAS": "Otros sectores (sociedades públicas)",
    "OTROS SECTORES SOCIEDADES PRIVADAS": "Otros sectores (sociedades privadas)",
}
TOTAL = "TOTAL I II III"
_RE_TOTAL_SECCION = re.compile(r"^(I{1,3})\s*\.?\s*TOTAL\s+(.*)$")
_RE_HOJA_ANUAL = re.compile(r"^(\d{4})An$")
_RE_HOJA_TRIM = re.compile(r"^(\d{4})\.(IV|I{1,3})$")
_ROMANOS = {"I": 1, "II": 2, "III": 3, "IV": 4}


@dataclass(frozen=True)
class ValorDeuda:
    fecha: date
    periodicidad: str
    seccion: str
    agrupacion: str  # sector del subtotal que lo cierra, o la sección para los totales
    instrumento: str
    nivel: str  # INSTRUMENTO, SUBTOTAL, TOTAL_SECCION o TOTAL
    concepto: str
    nombre_concepto: str
    miles_usd: float


def periodo_hoja(nombre: str) -> tuple[date, str] | None:
    if m := _RE_HOJA_ANUAL.match(nombre):
        return date(int(m[1]), 12, 31), "ANUAL"
    if m := _RE_HOJA_TRIM.match(nombre):
        return fin_de_mes(int(m[1]), 3 * _ROMANOS[m[2]]), "TRIMESTRAL"
    return None


def columnas_de(filas: list[tuple], hoja: str) -> dict[int, tuple[str, str]]:
    """Columna → (código, nombre) según la etiqueta más baja del encabezado (sin fechas)."""
    out = {}
    for c in range(PRIMERA_COL, ULTIMA_COL + 1):
        etiquetas = [
            texto(filas[r][c]) for r in FILAS_ENCABEZADO
            if c < len(filas[r]) and filas[r][c] is not None
            and not isinstance(filas[r][c], datetime) and texto(filas[r][c])
        ]  # fmt: skip
        clave = normalizar_nombre(etiquetas[-1]) if etiquetas else ""
        if clave not in COLUMNAS[c]:
            raise ValueError(f"{hoja}: la columna {c + 1} trae {etiquetas!r}; "
                             f"se esperaba una de {sorted(COLUMNAS[c])}")  # fmt: skip
        out[c] = COLUMNAS[c][clave]
    return out


def leer_hoja(filas: list[tuple], hoja: str) -> list[ValorDeuda]:
    fecha, periodicidad = periodo_hoja(hoja)
    columnas = columnas_de(filas, hoja)
    out: list[ValorDeuda] = []
    seccion = None
    pendientes: list[tuple[str, tuple]] = []  # filas del grupo abierto

    def emitir(nombre, agrupacion, nivel, fila):
        for c, (cod, nom) in columnas.items():
            v = fila[c] if c < len(fila) else None
            if es_numero(v):
                out.append(ValorDeuda(fecha, periodicidad, seccion, agrupacion, nombre, nivel,
                                      cod, nom, float(v)))  # fmt: skip
            elif texto(v) not in ("", "-"):
                raise ValueError(f"{hoja}: {nombre!r} col {c + 1} trae {v!r}")

    vistos: set[tuple[str, str, str]] = set()
    for i in range(max(FILAS_ENCABEZADO) + 1, len(filas)):
        fila = filas[i]
        original = texto(fila[1]) if len(fila) > 1 else ""
        if not original:
            continue
        nombre, _ = separar_notas(original)
        clave = normalizar_nombre(nombre)
        numeros = [fila[c] for c in columnas if c < len(fila) and es_numero(fila[c])]
        if clave in SECCIONES and not numeros:
            if pendientes:
                raise ValueError(f"{hoja}: filas sin subtotal antes de {nombre!r}")
            seccion = SECCIONES[clave]
            continue
        if not numeros:
            continue  # notas al pie, fuente
        if seccion is None:
            raise ValueError(
                f"{hoja}: fila {i + 1} {nombre!r} antes de la primera sección"
            )
        completa = len(numeros) == len(columnas)
        m = _RE_TOTAL_SECCION.match(clave)
        if clave == TOTAL:
            emitir("Total I + II + III", "TOTAL", "TOTAL", fila)
        elif m:
            # Las filas sueltas sin subtotal (p. ej. sociedades privadas) quedan con su
            # propio nombre como agrupación si es un sector, o con la sección.
            for n, f in pendientes:
                ag = SECTORES.get(normalizar_nombre(n), seccion)
                emitir(n, ag, "INSTRUMENTO", f)
            pendientes = []
            emitir(f"Total {seccion.lower()}", "TOTAL", "TOTAL_SECCION", fila)
        elif clave in SECTORES and completa and pendientes:
            sector = SECTORES[clave]
            for n, f in pendientes:
                emitir(n, sector, "INSTRUMENTO", f)
            pendientes = []
            emitir(sector, seccion, "SUBTOTAL", fila)
        else:
            pendientes.append((nombre, fila))
            continue
        llave = (seccion, out[-1].agrupacion, out[-1].instrumento)
        if llave in vistos:
            raise ValueError(f"{hoja}: fila repetida {llave}")
        vistos.add(llave)
    if pendientes:
        raise ValueError(
            f"{hoja}: filas sin total al final: {[n for n, _ in pendientes]}"
        )
    return out


def leer(ruta: Path) -> list[ValorDeuda]:
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    try:
        out = []
        for hoja in wb.sheetnames:
            if periodo_hoja(hoja) is None:
                continue  # índice
            out += leer_hoja(list(wb[hoja].iter_rows(values_only=True)), hoja)
    finally:
        wb.close()
    if not out:
        raise ValueError("9_Movimiento_Deuda: no se leyó ninguna hoja de periodo")
    return out
