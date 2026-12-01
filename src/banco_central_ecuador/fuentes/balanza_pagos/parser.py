"""Parser del boletín de balanza de pagos (perfil: docs/fuentes/bce_balanza_pagos.md).

Se cargan tres archivos del boletín, cada uno con una hoja de años y trimestres desde 2016:

- 1_BP_Normalizada.xlsx → BDP_NORMALIZADA (flujo, MBP6)
- 3_Posicion_Inversion_internacional.xlsx → PII (saldo a fin de periodo)
- 4_Bienes.xlsx → BIENES (flujo)

El árbol de cada cuadro se declara abajo (`nucleo.estructura`). Los signos salen de las
identidades del MBP6 y se verificaron con los números del boletín 96 (regla BCE_J1 en cada
carga):

- saldo = crédito − débito, y exportaciones − importaciones;
- préstamo neto = cuenta corriente + cuenta de capital (nota 5 de la fuente);
- cuenta financiera = adquisición neta de activos − pasivos netos incurridos + activos de
  reserva (I-2016: 1569,60 − 2367,54 + 112,99 = −684,95);
- cada categoría de la PII = activos − pasivos; PII neta = suma de las cuatro categorías.

BIENES y SERVICIOS se publican como bloques aparte de BIENES Y SERVICIOS (que ya se abre en
exportaciones e importaciones): son raíces propias y la regla BDP_I2 verifica que sumen.

En BIENES, dos rubros no se explican con los componentes publicados (`cuadra=False`):

- Importaciones > mercancías según la SENAE + ajustes por BdP, por 0 a 175 musd según el
  periodo (2025: 174,77);
- Bienes de consumo > no duraderos + duraderos en todos los periodos (2016: 127,13;
  2025: 978,31). La hoja no publica el componente que falta y no se deduce.
"""

from __future__ import annotations

from pathlib import Path

import openpyxl

from banco_central_ecuador.nucleo.cuadro import Cuadro
from banco_central_ecuador.nucleo.estructura import Linea as L
from banco_central_ecuador.nucleo.estructura import leer_estructura


def _cuenta_credito_debito(base: str, componentes: list[tuple[str, str]]) -> list[L]:
    """Crédito y débito de una cuenta, con los mismos componentes."""
    out = []
    for lado, etiqueta, signo in (("CR", "Crédito", 1), ("DB", "Débito", -1)):
        out.append(L(f"{base}.{lado}", etiqueta, base, signo))
        out += [L(f"{base}.{lado}.{c}", e, f"{base}.{lado}") for c, e in componentes]
    return out


def _servicios() -> list[L]:
    out = [L("S", "Servicios")]
    for lado, etiqueta, signo in (
        ("X", "Exportaciones", 1),
        ("M", "Importaciones", -1),
    ):
        out.append(L(f"S.{lado}", etiqueta, "S", signo))
        out += [L(f"S.{lado}.{c}", e, f"S.{lado}") for c, e in
                (("TRA", "Transporte"), ("VIA", "Viajes"), ("OTR", "Otros servicios"))]  # fmt: skip
    return out


def _ingreso_primario() -> list[L]:
    out = [L("CC.IP", "Ingreso primario", "CC")]
    for lado, etiqueta, signo, rentas in (
        ("CR", "Crédito", 1, ("ID", "CAR", "OI", "RES")),
        ("DB", "Débito", -1, ("ID", "CAR", "OI")),
    ):
        b = f"CC.IP.{lado}"
        out += [L(b, etiqueta, "CC.IP", signo),
                L(f"{b}.REM", "Remuneración de empleados", b),
                L(f"{b}.REN", "Renta de la inversión", b)]  # fmt: skip
        nombres = {"ID": "Inversión directa", "CAR": "Inversión de cartera",
                   "OI": "Otra inversión", "RES": "Activos de reserva"}  # fmt: skip
        out += [L(f"{b}.REN.{r}", nombres[r], f"{b}.REN") for r in rentas]
    return out


def _ingreso_secundario() -> list[L]:
    out = [L("CC.IS", "Ingreso secundario", "CC")]
    for lado, etiqueta, signo in (("CR", "Crédito", 1), ("DB", "Débito", -1)):
        b = f"CC.IS.{lado}"
        out += [
            L(b, etiqueta, "CC.IS", signo),
            L(f"{b}.GG", "Gobierno general", b),
            L(
                f"{b}.SOC",
                "Sociedades financieras y no financieras, hogares e ISFLSHs",
                b,
            ),
            L(f"{b}.SOC.REM", "Remesas de trabajadores", f"{b}.SOC"),
            L(f"{b}.SOC.OTR", "Otras transferencias corrientes", f"{b}.SOC"),
        ]
    return out


def _cuenta_capital() -> list[L]:
    out = [L("CK", "Cuenta de capital", "PN")]
    soc = "Sociedades financieras y no financieras, hogares e ISFLSHs"
    for lado, etiqueta, signo, ultimo in (
        (
            "CR",
            "Crédito",
            1,
            ("ANP", "Adquisición de activos no financieros no producidos"),
        ),
        (
            "DB",
            "Débito",
            -1,
            ("DNP", "Disposición de activos no financieros no producidos"),
        ),
    ):
        b = f"CK.{lado}"
        out += [L(b, etiqueta, "CK", signo), L(f"{b}.GG", "Gobierno general", b),
                L(f"{b}.SOC", soc, b), L(f"{b}.{ultimo[0]}", ultimo[1], b)]  # fmt: skip
    return out


_OTRA_INVERSION = [
    ("OPC", "Otras participaciones de capital"),
    ("MD", "Monedas y depósitos"),
    ("PR", "Préstamos"),
    ("SEG", "Seguros, pensiones y mecanismos normalizados de garantía"),
    ("CAC", "Créditos y anticipos comerciales"),
]


def _cuenta_financiera() -> list[L]:
    out = [L("CF", "Cuenta financiera")]
    for lado, etiqueta, signo, otras in (
        ("A", "Adquisición neta de activos financieros", 1,
         [("OCC", "Otras cuentas por cobrar", True)]),
        ("P", "Pasivos netos incurridos", -1,
         [("OCP", "Otras cuentas por pagar", True),
          ("DEG", "Derechos especiales de giro", False)]),
    ):  # fmt: skip
        b = f"CF.{lado}"
        out += [
            L(b, etiqueta, "CF", signo),
            L(f"{b}.ID", "Inversión directa", b),
            L(f"{b}.CAR", "Inversión de cartera", b),
            L(f"{b}.CAR.TPC", "Títulos de participación en capital", f"{b}.CAR",
              sectores=True),
            L(f"{b}.CAR.TD", "Títulos de deuda", f"{b}.CAR", sectores=True),
            L(f"{b}.DER", "Derivados financieros (distintos de reservas)", b),
            L(f"{b}.OI", "Otra inversión", b),
        ]  # fmt: skip
        out += [
            L(f"{b}.OI.{c}", e, f"{b}.OI", sectores=True) for c, e in _OTRA_INVERSION
        ]
        out += [L(f"{b}.OI.{c}", e, f"{b}.OI", sectores=s) for c, e, s in otras]
    out.append(L("CF.RES", "Activos de reserva", "CF"))
    return out


BDP_NORMALIZADA = [
    L("CC", "Cuenta corriente", "PN"),
    L("CC.BYS", "Bienes y servicios", "CC"),
    L("CC.BYS.X", "Exportaciones", "CC.BYS"),
    L("CC.BYS.M", "Importaciones", "CC.BYS", -1),
    L("B", "Bienes"),
    L("B.X", "Exportaciones", "B"),
    L("B.M", "Importaciones", "B", -1),
    *_servicios(),
    *_ingreso_primario(),
    *_ingreso_secundario(),
    *_cuenta_capital(),
    L("PN", "Préstamo neto / endeudamiento neto"),
    *_cuenta_financiera(),
    L("EO", "Errores y omisiones netos"),
]


def _pii_categoria(codigo: str, etiqueta: str, activos, pasivos) -> list[L]:
    out = [L(codigo, etiqueta, "PIIN")]
    for lado, nombre, signo, componentes in (("A", "Activos financieros", 1, activos),
                                             ("P", "Pasivos financieros", -1, pasivos)):  # fmt: skip
        b = f"{codigo}.{lado}"
        out.append(L(b, nombre, codigo, signo))
        out += [L(f"{b}.{c}", e, b, sectores=s) for c, e, s in componentes]
    return out


_PII_ID = [("ACC", "Acciones y otras participaciones de capital", False),
           ("OC", "Otro capital", False)]  # fmt: skip
_PII_CAR = [("PC", "Participaciones de capital y en fondos de inversión", False),
            ("TD", "Títulos de deuda", False)]  # fmt: skip
_PII_OI = [("OPC", "Otras participaciones de capital", True),
           ("MD", "Moneda y depósitos", True),
           ("PR", "Préstamos", True),
           ("CAC", "Créditos y anticipos comerciales", True)]  # fmt: skip

PII = [
    L("PIIN", "Posición de inversión internacional neta"),
    *_pii_categoria("ID", "Inversión directa", _PII_ID, _PII_ID),
    *_pii_categoria("CAR", "Inversión de cartera", _PII_CAR, _PII_CAR),
    *_pii_categoria(
        "OI",
        "Otra inversión",
        _PII_OI + [("OCC", "Otras cuentas por cobrar", True)],
        _PII_OI
        + [
            ("OCP", "Otras cuentas por pagar", True),
            ("DEG", "Derechos especiales de giro", False),
        ],
    ),  # fmt: skip
    L("RES", "Activos de reserva", "PIIN"),
]

_PRODUCTOS_NP = [
    ("CAM", "Camarones"), ("BAN", "Banano"), ("PLC", "Concentrado de plomo y cobre"),
    ("ENL", "Enlatados de pescado"), ("MIN", "Otros productos mineros"), ("CAC", "Cacao"),
    ("ORO", "Oro"), ("FLO", "Flores naturales"), ("MET", "Otras manufacturas de metales"),
    ("ACE", "Extractos y aceites vegetales"), ("ELC", "Elaborados de cacao"),
    ("ELB", "Elaborados de banano"), ("MAD", "Otras maderas"), ("FRU", "Otras frutas"),
    ("CHA", "Desperdicios de metales (chatarra)"),
    ("CUE", "Manufacturas de cuero, plástico y caucho"),
    ("CON", "Productos agrícolas en conserva"), ("ART", "Artículos de madera y corcho"),
    ("ATU", "Atún"), ("AGR", "Otros productos agrícolas"), ("OTR", "Otras no petroleras"),
]  # fmt: skip

BIENES = [
    L("X", "Exportaciones", "SALDO"),
    L("X.SENAE", "Mercancías según SENAE", "X"),
    L("X.SENAE.PET", "Petroleras", "X.SENAE"),
    L("X.SENAE.PET.CRU", "Petróleo crudo", "X.SENAE.PET"),
    L("X.SENAE.PET.DER", "Derivados", "X.SENAE.PET"),
    L("X.SENAE.NP", "No petroleras", "X.SENAE"),
    *[L(f"X.SENAE.NP.{c}", e, "X.SENAE.NP") for c, e in _PRODUCTOS_NP],
    L("X.AJ", "Ajustes por balanza de pagos", "X"),
    L("M", "Importaciones", "SALDO", -1, cuadra=False),
    L("M.SENAE", "Mercancías según la SENAE", "M"),
    L("M.SENAE.CON", "Bienes de consumo", "M.SENAE", cuadra=False),
    L("M.SENAE.CON.ND", "No duraderos", "M.SENAE.CON"),
    L("M.SENAE.CON.DUR", "Duraderos", "M.SENAE.CON"),
    L("M.SENAE.CMB", "Combustibles y lubricantes", "M.SENAE"),
    L("M.SENAE.MP", "Materias primas", "M.SENAE", fuente="Materia primas"),
    L("M.SENAE.MP.AGR", "Agrícolas", "M.SENAE.MP"),
    L("M.SENAE.MP.IND", "Industriales", "M.SENAE.MP"),
    L("M.SENAE.MP.MC", "Materiales de construcción", "M.SENAE.MP"),
    L("M.SENAE.CAP", "Bienes de capital", "M.SENAE"),
    L("M.SENAE.CAP.AGR", "Agrícolas", "M.SENAE.CAP"),
    L("M.SENAE.CAP.IND", "Industriales", "M.SENAE.CAP"),
    L("M.SENAE.CAP.TRA", "Equipos de transporte", "M.SENAE.CAP"),
    L("M.SENAE.DIV", "Diversos", "M.SENAE"),
    L("M.AJ", "Ajustes por balanza de pagos", "M"),
    L("SALDO", "Saldo"),
]

# archivo → (código de cuadro, estructura)
ARCHIVOS = {
    "1_BP_Normalizada.xlsx": ("BDP_NORMALIZADA", BDP_NORMALIZADA),
    "3_Posicion_Inversion_internacional.xlsx": ("PII", PII),
    "4_Bienes.xlsx": ("BIENES", BIENES),
}


def leer(ruta: Path, source_file: str) -> Cuadro:
    codigo, lineas = ARCHIVOS[ruta.name]
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    try:
        filas = list(wb.worksheets[0].iter_rows(values_only=True))
    finally:
        wb.close()
    return leer_estructura(filas, codigo, source_file, lineas)
