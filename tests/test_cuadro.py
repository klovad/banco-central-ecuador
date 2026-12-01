from datetime import date, datetime

import pytest

from banco_central_ecuador.nucleo.cuadro import (
    codigo_de_etiqueta,
    leer_ancho,
    limpiar_etiqueta,
    signos_de_formula,
)

TOTAL = {"RI": ("RI", "Reservas Internacionales")}


def test_limpiar_etiqueta_quita_formula_y_separa_notas():
    assert limpiar_etiqueta("1. Posición neta en divisas (1.1+1.2+1.3)   ") == (
        "1. Posición neta en divisas",
        None,
    )
    assert limpiar_etiqueta("2. Oro (***)") == ("2. Oro", "(***)")
    assert limpiar_etiqueta("BIENES (2) (3)") == ("BIENES", "(2) (3)")
    assert limpiar_etiqueta("RI (1+2+3+4+5+6)") == ("RI", None)


def test_codigo_de_etiqueta():
    assert codigo_de_etiqueta("1.1 Caja en divisas") == (
        "NUMERICO",
        "1.1",
        "Caja en divisas",
    )
    assert codigo_de_etiqueta("3. DEG") == ("NUMERICO", "3", "DEG")
    assert codigo_de_etiqueta("II. ACTIVOS INTERNOS") == (
        "ROMANO",
        "II",
        "ACTIVOS INTERNOS",
    )
    assert codigo_de_etiqueta("c.1.2.1 Depósitos") == ("LETRA", "c.1.2.1", "Depósitos")
    assert codigo_de_etiqueta("e.1.1.1. Emisión nueva") == (
        "LETRA",
        "e.1.1.1",
        "Emisión nueva",
    )
    assert codigo_de_etiqueta("Oro monetario") is None


def test_signos_de_formula():
    assert signos_de_formula("c.1 Neto (c.1.1 - c.1.2)") == {"c.1.1": 1, "c.1.2": -1}
    assert signos_de_formula("e.1 Circ. (e.1.1 + e.1.2- e.1.3)") == {
        "e.1.1": 1,
        "e.1.2": 1,
        "e.1.3": -1,
    }
    assert signos_de_formula("III. PASIVOS (I + II = e + f)(8)") == {"e": 1, "f": 1}
    assert signos_de_formula("c.4 Crédito (empresas)") == {}


def test_limpiar_etiqueta_quita_resta_y_marca_menos():
    assert limpiar_etiqueta("d. Otros (d.1 - d.2)") == ("d. Otros", None)
    assert limpiar_etiqueta("e.1.3 (-) Caja bancos privados") == (
        "e.1.3 Caja bancos privados",
        None,
    )
    assert limpiar_etiqueta("c.4 Crédito (empresas)(9)") == (
        "c.4 Crédito (empresas)",
        "(9)",
    )


def test_panorama_romanos_letras_y_signos_desde_formula():
    filas = [
        (None, None, "2026", None, None),
        (None, None, "Sep", "Oct", datetime(2026, 11, 6)),  # columna semanal: se ignora
        ("I. ACTIVOS EXTERNOS (a + b) (5)", None, 10, 11, 99),
        ("    a. Reservas (7)", None, 8, 9, 99),
        ("    b. Otros (b.1-b.2)", None, 2, 2, 99),
        ("        b.1 Activos", None, 3, 3, 99),
        ("        b.2 Pasivos", None, 1, 1, 99),
        ("III. PASIVOS (I + II = e + f)", None, 10, 11, 99),
        ("e. Pasivos", None, 10, 11, 99),
    ]
    c = leer_ancho(filas, "P", "f.xlsx", {}, range(0, 2))
    arbol = {r.codigo: (r.nivel, r.codigo_padre, r.signo) for r in c.rubros}
    assert arbol == {
        "I": (1, None, 1),
        "a": (2, "I", 1),
        "b": (2, "I", 1),
        "b.1": (3, "b", 1),
        "b.2": (3, "b", -1),
        "III": (1, None, 1),
        "e": (2, "III", 1),
    }
    assert {v.fecha for v in c.valores} == {date(2026, 9, 30), date(2026, 10, 31)}


def _hoja_mensual():
    # Como "Mensual ene 2000-oct 2026": año combinado en la fila de años, meses abajo,
    # etiqueta del padre repetida en la columna anterior del hijo.
    return [
        (None, "titulo", None, None, None, None, None),
        (None, None, None, None, "2000", None, "2001"),
        (None, None, None, None, "Nov", "Dic", "Ene"),
        (None, "1. Posición neta (1.1+1.2)", None, None, 10, 12, 14),
        (None, "1. Posición neta (1.1+1.2)", "1.1 Caja", None, 4, 5, 6),
        (None, None, "1.2 Depósitos", None, 6, 7, 8),
        (None, "2. Oro (***)", None, None, 1, "-", 2),
        (None, "3. Otro", None, None, None, None, "n/d raro"),
        (None, "RI (1+2+3)", None, None, 11, 12, 16),
        (None, "(1) Nota al pie", None, None, None, None, None),
    ]


def test_leer_ancho_mensual_arrastra_anio_y_arma_el_arbol():
    c = leer_ancho(_hoja_mensual(), "X", "f.xlsx", TOTAL, range(0, 4))
    arbol = {r.codigo: (r.nivel, r.codigo_padre, r.etiqueta) for r in c.rubros}
    assert arbol == {
        "1": (1, "RI", "Posición neta"),
        "1.1": (2, "1", "Caja"),
        "1.2": (2, "1", "Depósitos"),
        "2": (1, "RI", "Oro"),
        "RI": (0, None, "Reservas Internacionales"),
    }
    assert {r.codigo: r.notas_pie for r in c.rubros}["2"] == "(***)"
    fechas = sorted({v.fecha for v in c.valores})
    assert fechas == [date(2000, 11, 30), date(2000, 12, 31), date(2001, 1, 31)]
    assert all(v.periodicidad == "MENSUAL" for v in c.valores)
    # "-" es sin dato: Oro tiene 2 valores, no 3.
    assert len([v for v in c.valores if v.codigo_rubro == "2"]) == 2
    # Texto donde va un número: rechazo, no NULL ni cero. La fila "3. Otro" no tiene
    # ningún número, así que se ignora como fila sin datos.
    assert c.rechazos == []


def test_leer_ancho_rechaza_texto_en_celda_numerica_y_etiqueta_sin_codigo():
    filas = _hoja_mensual()
    filas[7] = (None, "3. Otro", None, None, 1, "n/d raro", 2)
    filas.insert(8, (None, "Sin prefijo", None, None, 1, 2, 3))
    c = leer_ancho(filas, "X", "f.xlsx", TOTAL, range(0, 4))
    motivos = sorted(r.motivo for r in c.rechazos)
    assert motivos == ["RUBRO_SIN_CODIGO", "VALOR_NO_NUMERICO"]


def test_leer_ancho_anual():
    filas = [
        (None, None, None, "2000", "2001", "2002"),
        ("1. A", None, None, 1, 2, 3),
        ("RI (1)", None, None, 1, 2, 3),
    ]
    c = leer_ancho(filas, "X", "f.xlsx", TOTAL, range(0, 3))
    assert {v.periodicidad for v in c.valores} == {"ANUAL"}
    assert sorted({v.fecha for v in c.valores}) == [
        date(2000, 12, 31),
        date(2001, 12, 31),
        date(2002, 12, 31),
    ]


def test_leer_ancho_sin_fila_de_anios_falla():
    with pytest.raises(ValueError, match="fila de años"):
        leer_ancho([(None, "1. A", 1, 2)], "X", "f.xlsx", TOTAL, range(0, 2))


def test_signo_explicito_cuando_el_padre_no_publica_formula():
    filas = [
        (None, "2026", None),
        (None, "Sep", "Oct"),
        ("c.1 Crédito neto (6)", 4, 5),
        ("c.1.1 Crédito", 10, 11),
        ("c.1.2 Depósitos", 6, 6),
    ]
    sin = leer_ancho(filas, "P", "f", {}, range(0, 1))
    con = leer_ancho(filas, "P", "f", {}, range(0, 1), {"c.1.2": -1})
    assert {r.codigo: r.signo for r in sin.rubros}["c.1.2"] == 1
    assert {r.codigo: r.signo for r in con.rubros}["c.1.2"] == -1
