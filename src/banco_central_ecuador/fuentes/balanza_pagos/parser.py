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
from banco_central_ecuador.nucleo.estructura import credito_debito as cd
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

# --- Detalle de cuentas del boletín (5_Servicios, 6_Ingreso_primario, 7_Ingreso_secundario,
# 2_Financiamiento_Excepcional). Servicios e ingreso primario publican cada concepto como
# saldo seguido de "Crédito" y "Débito": `credito_debito` arma los tres árboles.
#
# Servicios: la fila de transportes difiere de la suma de sus tres modos (hasta 1,5 musd en
# 25 a 32 periodos), pero el total de servicios sí cuadra con los modos: la fila de
# transportes trae algo que el total no. Ni transportes ni el total se marcan como suma de
# sus componentes (cuadra=False, sin deducir el faltante); BDP_C2 compara el total con la
# BdP normalizada.


def _modos(base: str) -> list:
    return [cd(f"{base}.PAS", "Pasajeros", base), cd(f"{base}.FLE", "Fletes", base),
            cd(f"{base}.OTR", "Otros", base)]  # fmt: skip


SERVICIOS = cd("S", "Servicios", None, [
    cd("S.MAN", "Servicios de manufactura sobre insumos físicos pertenecientes a otros", "S",
       fuente="Pertenecientes a otros"),
    cd("S.MRE", "Servicios de mantenimiento y reparación n.i.o.p.", "S",
       fuente="Servicios de mantenimiento y reparacion n.i.o.p"),
    cd("S.TRA", "Transportes", "S", [
        cd("S.TRA.MAR", "Transporte marítimo", "S.TRA", _modos("S.TRA.MAR")),
        cd("S.TRA.AER", "Transporte aéreo", "S.TRA", _modos("S.TRA.AER")),
        cd("S.TRA.TER", "Transporte terrestre", "S.TRA", _modos("S.TRA.TER")),
    ], cuadra=False),
    cd("S.POS", "Servicio postal y de mensajería", "S"),
    cd("S.VIA", "Viajes", "S", [cd("S.VIA.NEG", "De negocios", "S.VIA"),
                                 cd("S.VIA.PER", "Personales", "S.VIA")]),
    cd("S.CON", "Servicios de construcción", "S", [
        cd("S.CON.EXT", "Construcción en el extranjero", "S.CON"),
        cd("S.CON.DEC", "Construcción en la economía declarante", "S.CON")]),
    cd("S.SEG", "Servicios de seguros y pensiones", "S"),
    cd("S.FIN", "Servicios financieros", "S", [
        cd("S.FIN.CEX", "Cargos explícitos y otros servicios financieros", "S.FIN"),
        cd("S.FIN.SIF", "Servicios de intermediación financiera medidos indirectamente (SIFMI)",
           "S.FIN", fuente="Intermediación Financiera Medidos Indirectamente (SIFMI)")]),
    cd("S.PI", "Cargos por el uso de la propiedad intelectual n.i.o.p.", "S",
       fuente="Cargos por el uso de propiedad intelectual n.i.o.p"),
    cd("S.TIC", "Servicios de telecomunicaciones, informática e información", "S", [
        cd("S.TIC.TEL", "Servicios de telecomunicaciones", "S.TIC"),
        cd("S.TIC.INF", "Servicios de informática", "S.TIC"),
        cd("S.TIC.INFO", "Servicios de información", "S.TIC")]),
    cd("S.OSE", "Otros servicios empresariales", "S", [
        cd("S.OSE.ID", "Servicios de investigación y desarrollo", "S.OSE"),
        cd("S.OSE.CONS", "Servicios de consultoría en gestión financiera, recursos humanos y "
           "comercialización", "S.OSE", fuente="Servicios consultoría en gestión financiera, "
           "recursos humanos y comercialización"),
        cd("S.OSE.JUR", "Servicios jurídicos", "S.OSE"),
        cd("S.OSE.CONT", "Servicios contables, de auditoría y asesoría de impuestos", "S.OSE",
           fuente="Servicios contables, de auditoría, asesoría de impuestos"),
        cd("S.OSE.PUB", "Servicios de publicidad, investigación de mercados y encuestas de "
           "opinión pública", "S.OSE"),
        cd("S.OSE.ARQ", "Servicios arquitectónicos e ingeniería", "S.OSE"),
        cd("S.OSE.AMI", "Servicios agrícolas, mineros, industriales y ambientales", "S.OSE"),
        cd("S.OSE.ARR", "Servicios de arrendamiento mercantil (leasing operativo, alquiler)",
           "S.OSE", fuente="Servcios de arrendamiento mercantil (leasing operativo, alquiler)"),
        cd("S.OSE.COM", "Servicios relacionados con el comercio", "S.OSE"),
        cd("S.OSE.OTR", "Otros servicios empresariales n.c.p.", "S.OSE",
           fuente="Otros servicios empresariales")]),
    cd("S.PCR", "Servicios personales, culturales y recreativos", "S", [
        cd("S.PCR.AUD", "Servicios audiovisuales y relacionados", "S.PCR",
           fuente="Servicios audiovisules y relacionados"),
        cd("S.PCR.OTR", "Otros servicios personales, culturales y recreativos", "S.PCR")]),
    cd("S.GOB", "Bienes y servicios del gobierno n.i.o.p.", "S",
       fuente="Bienes y servicios del gobierno n.i.o.p"),
], cuadra=False)  # fmt: skip

_ACC = "Renta procedente de acciones y otras participaciones de capital"
INGRESO_PRIMARIO = cd("IP", "Ingreso primario", None, [
    cd("IP.REM", "Remuneración de empleados", "IP"),
    cd("IP.REN", "Renta de la inversión", "IP", [
        cd("IP.REN.ID", "Inversión directa", "IP.REN", [
            cd("IP.REN.ID.ACC", _ACC, "IP.REN.ID", [
                cd("IP.REN.ID.ACC.DIV", "Dividendos y utilidades distribuidas", "IP.REN.ID.ACC"),
                cd("IP.REN.ID.ACC.UR", "Utilidades reinvertidas", "IP.REN.ID.ACC")],
               fuente="otras participaciones de capital"),
            cd("IP.REN.ID.DEU", "Renta procedente de la deuda", "IP.REN.ID")]),
        cd("IP.REN.CAR", "Inversión de cartera", "IP.REN", [
            cd("IP.REN.CAR.ACC", _ACC, "IP.REN.CAR", fuente="otras participaciones de capital"),
            cd("IP.REN.CAR.DEU", "Renta procedente de la deuda (bonos)", "IP.REN.CAR")]),
        cd("IP.REN.OI", "Otra inversión", "IP.REN", [
            cd("IP.REN.OI.INT", "Intereses de la deuda externa (excluye bonos)", "IP.REN.OI",
               fuente="Intereses deuda externa")]),
        cd("IP.REN.RES", "Activos de reserva", "IP.REN")]),
])  # fmt: skip


SOC = "Sociedades financieras, sociedades no financieras, hogares e ISFLSH"
INGRESO_SECUNDARIO = [
    L("IS", "Ingreso secundario"),
    L("IS.CR", "Ingreso secundario, crédito", fuente="Crédito"),
    L("IS.DB", "Ingreso secundario, débito", fuente="Débito"),
    L("IS.GG", "Gobierno general", "IS"),
    L("IS.GG.CR", "Gobierno general, crédito", "IS.CR", fuente="Crédito"),
    L("IS.GG.CR.IMP", "Impuestos corrientes sobre la renta, el patrimonio, etc.", "IS.GG.CR"),
    L("IS.GG.CR.CS", "Contribuciones sociales", "IS.GG.CR"),
    L("IS.GG.CR.COOP", "Cooperación internacional corriente", "IS.GG.CR"),
    L("IS.GG.DB", "Gobierno general, débito", "IS.DB", fuente="Débito"),
    L("IS.GG.DB.PS", "Prestaciones sociales", "IS.GG.DB"),
    L("IS.GG.DB.COOP", "Cooperación internacional corriente", "IS.GG.DB"),
    L("IS.SOC", SOC, "IS", fuente="Hogares e ISFLSH"),
    *[linea for lado, nombre, padre in (("CR", "crédito", "IS.CR"), ("DB", "débito", "IS.DB"))
      for linea in (
        L(f"IS.SOC.{lado}", f"{SOC}, {nombre}", padre, fuente=nombre.capitalize()),
        # "d/c" = de las cuales: las remesas no tienen por qué ser todas las transferencias.
        L(f"IS.SOC.{lado}.TP", "Transferencias personales", f"IS.SOC.{lado}", cuadra=False),
        L(f"IS.SOC.{lado}.TP.REM", "De las cuales: remesas de trabajadores",
          f"IS.SOC.{lado}.TP", fuente="d/c Remesas de trabajadores"),
        L(f"IS.SOC.{lado}.OTC", "Otras transferencias corrientes", f"IS.SOC.{lado}"),
        L(f"IS.SOC.{lado}.OTC.IND", "Indemnizaciones de seguros no de vida",
          f"IS.SOC.{lado}.OTC"),
        L(f"IS.SOC.{lado}.OTC.DIV", "Transferencias corrientes diversas",
          f"IS.SOC.{lado}.OTC"),
      )],
]  # fmt: skip


def _amo_int(base: str, amo: str = "Amortizaciones", inte: str = "Intereses",
             detalle: bool = True) -> list[L]:  # fmt: skip
    """Amortizaciones e intereses de un rubro del financiamiento excepcional, con su
    apertura "del período" / "de períodos anteriores" cuando la hoja la trae."""
    out = []
    for cod, nombre in (("AMO", amo), ("INT", inte)):
        out.append(L(f"{base}.{cod}", nombre, base))
        if detalle:
            out += [
                L(f"{base}.{cod}.DP", "Del período", f"{base}.{cod}"),
                L(f"{base}.{cod}.PA", "De períodos anteriores", f"{base}.{cod}"),
            ]
    return out


FINANCIAMIENTO_EXCEPCIONAL = [
    L("TC", "Transferencias de capital", "TOTAL"),
    L("TC.CON", "Condonación de deudas", "TC"),
    L("TC.CON.GOB", "Gobierno", "TC.CON"),
    *_amo_int("TC.CON.GOB"),
    L("ID", "Inversión directa", "TOTAL"),
    L("CAR", "Inversión de cartera", "TOTAL"),
    *_amo_int("CAR"),
    L("OI", "Otra inversión", "TOTAL", fuente="Otra inversión (a+b)"),
    L("OI.PR", "Préstamos", "OI", fuente="a. Préstamos"),
    L("OI.PR.GIR", "Giros sobre nuevos préstamos", "OI.PR"),
    L("OI.PR.REF", "Refinanciamiento de deuda", "OI.PR"),
    *_amo_int("OI.PR.REF"),
    L("OI.OP", "Otros pasivos", "OI", fuente="b. Otros pasivos"),
    L("OI.OP.ACU", "Acumulación de atrasos", "OI.OP"),
    *_amo_int("OI.OP.ACU", "Amortizaciones de deudas a largo plazo", "Intereses originales",
              detalle=False),
    L("OI.OP.CAN", "Cancelación de atrasos", "OI.OP"),
    *_amo_int("OI.OP.CAN", detalle=False),
    L("OI.OP.REF", "Refinanciamiento de atrasos", "OI.OP"),
    *_amo_int("OI.OP.REF", detalle=False),
    L("OI.OP.CPA", "Condonación de períodos anteriores", "OI.OP",
      fuente="Condonación períodos anteriores"),
    *_amo_int("OI.OP.CPA", detalle=False),
    L("TOTAL", "Total financiamiento excepcional"),
]  # fmt: skip


# archivo → (código de cuadro, estructura)
ARCHIVOS = {
    "1_BP_Normalizada.xlsx": ("BDP_NORMALIZADA", BDP_NORMALIZADA),
    "3_Posicion_Inversion_internacional.xlsx": ("PII", PII),
    "4_Bienes.xlsx": ("BIENES", BIENES),
    "2_Financiamiento_Excepcional.xlsx": (
        "FINANCIAMIENTO_EXCEPCIONAL",
        FINANCIAMIENTO_EXCEPCIONAL,
    ),
    "5_Servicios.xlsx": ("SERVICIOS", SERVICIOS),
    "6_Ingreso_primario.xlsx": ("INGRESO_PRIMARIO", INGRESO_PRIMARIO),
    "7_Ingreso_secundario.xlsx": ("INGRESO_SECUNDARIO", INGRESO_SECUNDARIO),
}


def leer(ruta: Path, source_file: str) -> Cuadro:
    codigo, lineas = ARCHIVOS[ruta.name]
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    try:
        filas = list(wb.worksheets[0].iter_rows(values_only=True))
    finally:
        wb.close()
    return leer_estructura(filas, codigo, source_file, lineas)
