from datetime import date

import pytest

from banco_central_ecuador.nucleo.cuadro import (
    codigo_de_etiqueta,
    leer_ancho,
    limpiar_etiqueta,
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
    assert codigo_de_etiqueta("1.1 Caja en divisas") == ("1.1", "Caja en divisas")
    assert codigo_de_etiqueta("3. DEG") == ("3", "DEG")
    assert codigo_de_etiqueta("Oro monetario") is None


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
