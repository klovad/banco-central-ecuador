from datetime import date

import pytest

from banco_central_ecuador.fuentes.precios_comercio_exterior import parser as pce
from banco_central_ecuador.fuentes.tipo_cambio_real import parser as tcr
from banco_central_ecuador.nucleo.largo import periodo

FFFD = chr(0xFFFD)


def test_periodo_aaaa_mm():
    assert periodo("2026-09", None) == (date(2026, 9, 30), "MENSUAL", 2026)
    assert periodo("2026-13", None) is None


def _itcer(grupos=("EFECTIVO REAL", "BILATERAL  REAL")):
    socios = [s.replace("é", FFFD).replace("á", FFFD).replace("ú", FFFD)
              .replace("í", FFFD).replace("ñ", FFFD) for s in tcr.SOCIOS]  # fmt: skip
    fila = lambda periodo, base: (periodo, base, *[base + k for k in range(16)])  # noqa: E731
    return [
        (None,) * 18,
        (f"Per{FFFD}odo \\ Variable", *grupos, *([None] * 15)),
        (None, None, *socios),
        fila(2024, 100.0),
        (None,) * 18,
        fila("2025 Enero", 101.0),
        fila("Febrero", 102.0),
    ]


def test_itcer_efectivo_y_bilateral():
    valores = tcr.leer_filas(_itcer(), "f.xlsx")
    efectivo = [v for v in valores if v.codigo_indice == "ITCER_EFECTIVO"]
    bilateral = [v for v in valores if v.codigo_indice == "ITCER_BILATERAL"]
    assert len(efectivo) == 3 and len(bilateral) == 48
    assert {v.pais_reportado for v in efectivo} == {"TODOS"}
    assert {v.tipo_pais for v in bilateral} == {"PAIS"}
    assert "México" in {v.pais_reportado for v in bilateral}  # ortografía corregida
    anual = [v for v in efectivo if v.periodicidad == "ANUAL"]
    assert anual[0].fecha == date(2024, 12, 31) and anual[0].valor == 100.0


def test_itcer_grupo_cambiado_falla():
    with pytest.raises(ValueError, match="EFECTIVO REAL"):
        tcr.leer_filas(_itcer(grupos=("NOMINAL", "BILATERAL REAL")), "f.xlsx")


def _hoja_precios(base="Enero - diciembre 2024 = 100", encabezado="Índice General EXP"):
    return [
        (None, None),
        (f"{FFFD}NDICE DE PRECIOS DE EXPORTACIONES", None),
        (base, None),
        (None, None),
        ("Mes", encabezado),
        ("1990-01", 34.65),
        ("1990-02", 34.38),
        (None, None),
        ("Fuente: Banco Central del Ecuador", None),
    ]


def test_precios_lee_serie_mensual():
    valores = pce.leer_hoja(_hoja_precios(), "IPX", "f.xlsx")
    assert [(v.fecha, v.valor) for v in valores] == [
        (date(1990, 1, 31), 34.65), (date(1990, 2, 28), 34.38)]  # fmt: skip
    assert {(v.codigo_indice, v.pais_reportado) for v in valores} == {("IPX", "TODOS")}


def test_precios_cambio_de_base_falla():
    with pytest.raises(ValueError, match="cambió la base"):
        pce.leer_hoja(_hoja_precios(base="2007 = 100"), "IPX", "f.xlsx")


def test_precios_encabezado_cambiado_falla():
    with pytest.raises(ValueError, match="columna 2"):
        pce.leer_hoja(_hoja_precios(encabezado="Índice Petrolero"), "IPX", "f.xlsx")
