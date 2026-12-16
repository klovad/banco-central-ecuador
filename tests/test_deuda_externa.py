from datetime import date

import pytest

from banco_central_ecuador.fuentes.deuda_externa import parser as p
from banco_central_ecuador.nucleo.estructura import coincide
from banco_central_ecuador.nucleo.largo import Columna, leer_largo, periodo


@pytest.mark.parametrize(
    ("celda", "anio", "esperado"),
    [
        (1996, None, (date(1996, 12, 31), "ANUAL", 1996)),
        ("2008  Enero", None, (date(2008, 1, 31), "MENSUAL", 2008)),
        ("Febrero", 2008, (date(2008, 2, 29), "MENSUAL", 2008)),
        ("Septiembre", 2026, (date(2026, 9, 30), "MENSUAL", 2026)),
        ("Febrero", None, None),
        ("Fuente: Banco Central del Ecuador", 2026, None),
        (12351.1, None, None),
    ],
)
def test_periodo(celda, anio, esperado):
    assert periodo(celda, anio) == esperado


COLUMNAS = [
    Columna(1, "PUB", "Pública", "DEUDA EXTERNA PÚBLICA", "TOTAL"),
    Columna(2, "PRIV", "Privada", "DEUDA EXTERNA PRIVADA", "TOTAL"),
    Columna(3, "TOTAL", "Total", "TOTAL DEUDA EXTERNA"),
]
FFFD = chr(0xFFFD)


def _hoja(*filas, encabezado=("Período", f"DEUDA EXTERNA P{FFFD}BLICA",
                              "DEUDA EXTERNA PRIVADA", "TOTAL DEUDA EXTERNA")):  # fmt: skip
    return [(None,) * 4, encabezado, ("", "Millones de USD", "", ""), *filas]


def test_largo_con_anio_solo_en_enero():
    c = leer_largo(
        _hoja(("2025 Enero", 10, 5, 15), ("Febrero", 11, 5, 16), (None, None, None, None),
              ("Fuente: BCE", None, None, None)),
        "DT", "f.xlsx", COLUMNAS, 1, coincide,
    )  # fmt: skip
    assert {v.fecha for v in c.valores} == {date(2025, 1, 31), date(2025, 2, 28)}
    rubros = {r.codigo: r for r in c.rubros}
    assert rubros["PUB"].codigo_padre == "TOTAL" and rubros["PUB"].nivel == 1
    assert rubros["TOTAL"].nivel == 0


def test_largo_columna_cambiada_falla():
    hoja = _hoja(("2025 Enero", 10, 5, 15),
                 encabezado=("Período", "DEUDA PÚBLICA % PIB", "x", "y"))  # fmt: skip
    with pytest.raises(ValueError, match="columna 2"):
        leer_largo(hoja, "DT", "f.xlsx", COLUMNAS, 1, coincide)


def test_largo_periodo_repetido_falla():
    with pytest.raises(ValueError, match="periodo repetido"):
        leer_largo(_hoja(("2025 Enero", 1, 1, 2), ("Enero", 1, 1, 2)),
                   "DT", "f.xlsx", COLUMNAS, 1, coincide)  # fmt: skip


def test_largo_texto_en_valor_va_a_rechazo():
    c = leer_largo(_hoja(("2025 Enero", "n/a", 5, 15)), "DT", "f.xlsx", COLUMNAS, 1,
                   coincide)  # fmt: skip
    assert [r.motivo for r in c.rechazos] == ["VALOR_NO_NUMERICO"]


def test_publica_por_letras_de_formula_y_bloques_anual_y_mensual():
    letras = [None, "a", "b", "c", "d", "e", "f=b+c+d+e", "g", "h", "i=g+h", "j", "k",
              "l=j+k", "m", "n=a+f-i+m", "o", "p=n+o", None]  # fmt: skip
    #          a     b    c  d  e  f    g   h  i   j  k  l   m    n      o  p
    anual = [1996, 100, 10, 0, 0, 0, 10, 5, 0, 5, 3, 0, 3, -1, 104, 1, 105, 0.5]
    mensual = ["2000 Enero", 100, 2, 0, 0, 0, 2, 1, 0, 1, 1, 0, 1, 0, 101, 1, 102, 0.5]
    filas = [("Período", "SALDO INICIAL"), (), (), tuple(letras), tuple(anual), (),
             tuple(mensual)]  # fmt: skip
    c = leer_largo(filas, "DP", "f.xlsx", p.PUBLICA, 3, p._letra)
    rubros = {r.codigo: r for r in c.rubros}
    assert rubros["i"].signo == -1 and rubros["i"].codigo_padre == "n"
    assert rubros["b"].nivel == 3  # p → n → f → b
    assert "acumulado en el año" in rubros["b"].etiqueta
    assert {(v.fecha, v.periodicidad) for v in c.valores} == {
        (date(1996, 12, 31), "ANUAL"), (date(2000, 1, 31), "MENSUAL")}  # fmt: skip
    assert len(c.valores) == 32  # la columna de % del PIB no se carga


def test_publica_letra_cambiada_falla():
    letras = [None, "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m",
              "n", "x", "p"]  # fmt: skip
    with pytest.raises(ValueError, match="se esperaba 'o'"):
        leer_largo([(), (), (), tuple(letras), (1996,) + (1,) * 16], "DP", "f.xlsx",
                   p.PUBLICA, 3, p._letra)  # fmt: skip


def test_privada_sigue_la_formula_de_la_fuente():
    padres = {c.codigo: c.padre for c in p.PRIVADA}
    signos = {c.codigo: c.signo for c in p.PRIVADA}
    assert [k for k, v in padres.items() if v == "m"] == ["a", "d", "h", "l"]
    assert signos["h"] == -1
    assert {k for k, v in padres.items() if v is None} == {"k", "m"}
    assert [c.marca for c in p.PRIVADA] == list("abcdefghijklm")
