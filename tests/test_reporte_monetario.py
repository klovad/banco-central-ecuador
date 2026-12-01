from datetime import date

import pytest

from banco_central_ecuador.fuentes.reporte_monetario import enlaces
from banco_central_ecuador.fuentes.reporte_monetario import parser as p

ENCABEZADO = (
    "Período", None, "Especies Monetarias en Circulación (1)", "Moneda Fraccionaria",
    "Dinero Electrónico (2)", "Depósitos a la vista (3) ", "OFERTA MONETARIA M1 (4)",
    "Cuasidinero (5)", "LIQUIDEZ TOTAL M2 (6)", "Reservas Bancarias (7) ", "Caja BCE",
    "Caja OSD", "BASE MONETARIA BM (8)", "Multiplicador  M1/BM (9)", "Multiplicador M2/BM (9)",
)  # fmt: skip
FORMULAS = (
    None, None, "a", "b", "c", "d    ", "e=a+b+c+d", "f", "g=e+f", "h", "i", "j",
    "k=a+b+c+h+i+j", "l=e/k", "m=g/k",
)  # fmt: skip


def _oferta(encabezado=ENCABEZADO):
    return [
        ("1.1. OFERTA MONETARIA",),
        encabezado,
        FORMULAS,
        (2025, "Diciembre", 10, 1, None, 5, 16, 20, 36, 3, 1, 1, 16, 1.0, 2.25),
        (2026, "Enero", 11, 1, None, 6, 18, 21, 39, 3, 1, 1, 17, 1.06, 2.29),
        (None, "Septiembre ", 12, 1, None, 6, 19, 22, 41, 3, 1, 1, 18, 1.05, 2.27),
        ("(1) Nota",),
    ]


def test_oferta_formato_largo_sin_multiplicadores():
    c = p.leer_oferta(_oferta(), "x")
    assert [r.codigo for r in c.rubros] == list("abcdefghijk")
    assert {r.codigo: r.cuadra_con_hijos for r in c.rubros}["k"] is False
    assert {r.codigo: r.codigo_padre for r in c.rubros}["e"] == "g"
    fechas = sorted({v.fecha for v in c.valores})
    assert fechas == [date(2025, 12, 31), date(2026, 1, 31), date(2026, 9, 30)]
    assert not [v for v in c.valores if v.codigo_rubro == "c"]  # vacío = sin dato
    assert max(v.valor_musd for v in c.valores) < 100  # los multiplicadores no entran


def test_oferta_columna_renombrada_falla():
    enc = list(ENCABEZADO)
    enc[7] = "Cuasidinero ampliado"
    with pytest.raises(ValueError, match="se esperaba"):
        p.leer_oferta(_oferta(tuple(enc)), "x")


def test_fecha_de_nombre_y_enlaces():
    assert p.fecha_de_nombre("BMS_29042026.xlsx") == date(2026, 4, 29)
    html = (
        '<a href="/documentos/PublicacionesNotas/Catalogo/Coyuntura/s731/BMS_06112026.xlsx">x</a>'
        "<a href='https://contenido.bce.fin.ec/documentos/x/BMS_19112026.xlsx'>y</a>"
        '<a href="/documentos/Estadisticas/SectorMonFin/IMS_910_09012026.pdf">z</a>'
    )
    e = enlaces(html)
    assert max(e) == date(2026, 11, 19)
    assert e[date(2026, 11, 6)].startswith("https://contenido.bce.fin.ec/documentos/")
    assert len(e) == 2
