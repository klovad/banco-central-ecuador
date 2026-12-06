from datetime import date

import pytest

from banco_central_ecuador.fuentes.balanza_pagos import parser as p
from banco_central_ecuador.fuentes.balanza_pagos import ultimo_boletin
from banco_central_ecuador.nucleo.estructura import (
    Linea,
    coincide,
    leer_estructura,
    periodo,
)

FFFD = chr(0xFFFD)


@pytest.mark.parametrize(
    ("celda", "esperado"),
    [
        ("I-2016", (date(2016, 3, 31), "TRIMESTRAL")),
        ("2025 II", (date(2025, 6, 30), "TRIMESTRAL")),
        ("2025-III", (date(2025, 9, 30), "TRIMESTRAL")),
        ("IV-2024 (1)", (date(2024, 12, 31), "TRIMESTRAL")),
        (2016, (date(2016, 12, 31), "ANUAL")),
        ("2017", (date(2017, 12, 31), "ANUAL")),
        ("Años", None),
        (1234.5, None),
    ],
)
def test_periodo(celda, esperado):
    assert periodo(celda) == esperado


def test_coincide_con_caracteres_danados_notas_y_numeracion():
    assert coincide(f"          Cr{FFFD}dito", "Crédito")
    assert coincide(f"1. Inversi{FFFD}n directa", "Inversión directa")
    assert coincide("BIENES (2) (3) ", "Bienes")
    assert coincide(" Derivados financieros \n(distintos de reservas)",
                    "Derivados financieros (distintos de reservas)")  # fmt: skip
    assert not coincide(f"D{FFFD}bito", "Crédito")
    assert not coincide("Bienes de consumo", "Bienes")


LINEAS = [
    Linea("T", "Total"),
    Linea("T.A", "Activos", "T", sectores=True),
    Linea("T.P", "Pasivos", "T", -1),
]


def _hoja(*filas):
    return [("Título", None, None), ("Rubro", "I-2025", "II-2025", "2025"), *filas]


def test_estructura_con_sectores_y_signos():
    c = leer_estructura(
        _hoja(
            ("TOTAL", 5, 7, 12),
            ("     Activos", 8, 9, 17),
            ("Banco Central", 3, 4, 7),
            ("Gobierno General ", 5, 5, 10),
            ("Pasivos (1)", 3, 2, 5),
            ("(1) Datos provisionales", None, None, None),
            (None, 0, 0, None),
        ),
        "X", "f.xlsx", LINEAS,
    )  # fmt: skip
    rubros = {r.codigo: r for r in c.rubros}
    assert list(rubros) == ["T", "T.A", "T.A.BC", "T.A.GG", "T.P"]
    assert rubros["T.A.GG"].codigo_padre == "T.A" and rubros["T.A.GG"].nivel == 2
    assert rubros["T.P"].signo == -1 and rubros["T.P"].notas_pie == "(1)"
    assert rubros["T.A.BC"].etiqueta == "Banco Central"
    assert len(c.valores) == 15 and not c.rechazos
    anual = [v for v in c.valores if v.periodicidad == "ANUAL"]
    assert {v.fecha for v in anual} == {date(2025, 12, 31)}


def test_fila_inesperada_falla():
    with pytest.raises(ValueError, match="se esperaba 'Pasivos'"):
        leer_estructura(
            _hoja(("Total", 1, 1, 2), ("Activos", 1, 1, 2), ("Otra cosa", 1, 1, 2)),
            "X", "f.xlsx", LINEAS,
        )  # fmt: skip


def test_linea_faltante_falla():
    with pytest.raises(ValueError, match="falta la línea 'Pasivos'"):
        leer_estructura(_hoja(("Total", 1, 1, 2), ("Activos", 1, 1, 2)),
                        "X", "f.xlsx", LINEAS)  # fmt: skip


def test_fila_sin_etiqueta_con_valores_va_a_rechazo():
    c = leer_estructura(
        _hoja(("Total", 1, 1, 2), ("Activos", 1, 1, 2), (None, 4, 0, 4),
              ("Pasivos", 0, 0, 0)),
        "X", "f.xlsx", LINEAS,
    )  # fmt: skip
    assert [r.motivo for r in c.rechazos] == ["FILA_SIN_ETIQUETA"]


@pytest.mark.parametrize("codigo", sorted({c for c, _ in p.ARCHIVOS.values()}))
def test_estructuras_declaradas_son_un_arbol(codigo):
    lineas = next(ls for c, ls in p.ARCHIVOS.values() if c == codigo)
    codigos = [linea.codigo for linea in lineas]
    assert len(codigos) == len(set(codigos))
    assert {linea.padre for linea in lineas if linea.padre} <= set(codigos)


def test_ultimo_boletin():
    html = """<a href="/documentos/Estadisticas/SectorExterno/BalanzaPagos/boletin95/indice.htm">
              <a href="/documentos/Estadisticas/SectorExterno/BalanzaPagos/boletin96/indice.htm">"""
    assert ultimo_boletin(html) == 96
    with pytest.raises(ValueError):
        ultimo_boletin("<html></html>")


def test_encabezado_con_anios_y_trimestres_en_filas_distintas():
    from banco_central_ecuador.nucleo.estructura import Linea as Ln

    filas = [
        ("Transacción / Período", 2016, 2017, None, None),
        (None, None, None, "2016-I", "2016-II"),
        ("Total", 10.5, 12.5, 4.25, 6.25),
    ]
    c = leer_estructura(filas, "X", "f.xlsx", [Ln("T", "Total")])
    assert {(v.fecha, v.periodicidad) for v in c.valores} == {
        (date(2016, 12, 31), "ANUAL"), (date(2017, 12, 31), "ANUAL"),
        (date(2016, 3, 31), "TRIMESTRAL"), (date(2016, 6, 30), "TRIMESTRAL")}  # fmt: skip


def test_anio_sobre_sus_trimestres_no_pisa_la_columna():
    from banco_central_ecuador.nucleo.estructura import Linea as Ln

    filas = [
        ("Transacción / Período", 2016, None, None),
        (None, "2016-I", "2016-II", 2016),
        ("Total", 4.25, 6.25, 10.5),
    ]
    c = leer_estructura(filas, "X", "f.xlsx", [Ln("T", "Total")])
    assert sorted((v.periodicidad, v.valor_musd) for v in c.valores) == [
        ("ANUAL", 10.5), ("TRIMESTRAL", 4.25), ("TRIMESTRAL", 6.25)]  # fmt: skip


def test_credito_debito_arma_tres_arboles():
    from banco_central_ecuador.nucleo.estructura import credito_debito

    lineas = credito_debito(
        "S", "Servicios", None, [credito_debito("S.V", "Viajes", "S")]
    )
    padres = {linea.codigo: linea.padre for linea in lineas}
    assert padres == {"S": None, "S.CR": None, "S.DB": None,
                      "S.V": "S", "S.V.CR": "S.CR", "S.V.DB": "S.DB"}  # fmt: skip
    assert [linea.fuente for linea in lineas[:3]] == [None, "Crédito", "Débito"]
