from datetime import date, datetime

import pytest

from banco_central_ecuador.fuentes.movimiento_deuda import parser as p

ENCABEZADO_NUEVO = {
    2: ("", "Saldo", datetime(2026, 3, 31)), 3: ("Desembolsos", "Efectivos", ""),
    4: ("", "Refinanciados", ""), 5: ("", "Capitalización de intereses", ""),
    6: ("", "Total", ""), 7: ("Amortizaciones", "Efectivas", "Del período"),
    8: ("", "", "De períodos anteriores"), 9: ("", "", "Recursos propios"),
    10: ("", "Refinanciadas y condonadas", ""), 11: ("", "", "Total"),
    12: ("Costos financieros", "Intereses Efectivos", "Del período"),
    13: ("", "", "De períodos anteriores"), 14: ("", "Intereses Refinanciados", ""),
    15: ("", "Comisiones", "Del período"), 16: ("", "", "De períodos anteriores"),
    17: ("", "Condonación", ""), 18: ("", "", "Total"), 19: ("", "", "Ajustes"),
    20: ("", "Saldo", datetime(2026, 6, 30)), 21: ("Atrasos", "", "Capital"),
    22: ("", "", "Intereses"), 23: ("Saldo ", datetime(2026, 6, 30), "+ Atr. intereses"),
    24: ("Atrasos del período", "", "Capital"), 25: ("", "", "Intereses"),
    26: ("", "", "Interés de mora"),
}  # fmt: skip


def _fila(etiqueta, valor=None, completa=True):
    cols = [None, etiqueta] + [None] * 25
    if valor is not None:
        for c in range(2, 27) if completa else (2, 20):
            cols[c] = valor
    return tuple(cols)


def _hoja(cuerpo, encabezado=ENCABEZADO_NUEVO):
    filas = [(None,) * 27 for _ in range(9)]
    for r in range(3):
        filas.append(
            tuple([None, None] + [encabezado[c][r] or None for c in range(2, 27)])
        )
    return filas + cuerpo


CUERPO = [
    _fila("INVERSION DE CARTERA"),
    _fila("Bonos Soberanos", 10.0, completa=False),
    _fila("Bono PETROECUADOR (2)", 5.0, completa=False),
    _fila("I. TOTAL INVERSION DE CARTERA", 15.0),
    _fila("PRESTAMOS"),
    _fila("FMI", 3.0, completa=False),
    _fila("Autoridades Monetarias", 3.0),
    _fila("Gobierno", 1.0, completa=False),
    _fila("BEDE", 2.0, completa=False),
    _fila("Gobierno", 3.0),
    _fila("Otros sectores (sociedades privadas)", 4.0, completa=False),
    _fila("III. TOTAL PRESTAMOS", 10.0),
    _fila("TOTAL I+II+III", 25.0),
    _fila("(1) Datos provisionales"),
]


def test_periodo_hoja():
    assert p.periodo_hoja("2025An") == (date(2025, 12, 31), "ANUAL")
    assert p.periodo_hoja("2026.II") == (date(2026, 6, 30), "TRIMESTRAL")
    assert p.periodo_hoja("Índice") is None


def test_niveles_y_agrupaciones():
    valores = p.leer_hoja(_hoja(CUERPO), "2026.II")
    filas = {(v.seccion, v.agrupacion, v.instrumento, v.nivel)
             for v in valores if v.concepto == "SALDO_FINAL"}  # fmt: skip
    assert filas == {
        ("Inversión de cartera", "Inversión de cartera", "Bonos Soberanos", "INSTRUMENTO"),
        ("Inversión de cartera", "Inversión de cartera", "Bono PETROECUADOR", "INSTRUMENTO"),
        ("Inversión de cartera", "TOTAL", "Total inversión de cartera", "TOTAL_SECCION"),
        ("Préstamos", "Autoridades monetarias", "FMI", "INSTRUMENTO"),
        ("Préstamos", "Préstamos", "Autoridades monetarias", "SUBTOTAL"),
        ("Préstamos", "Gobierno", "Gobierno", "INSTRUMENTO"),
        ("Préstamos", "Gobierno", "BEDE", "INSTRUMENTO"),
        ("Préstamos", "Préstamos", "Gobierno", "SUBTOTAL"),
        ("Préstamos", "Otros sectores (sociedades privadas)",
         "Otros sectores (sociedades privadas)", "INSTRUMENTO"),
        ("Préstamos", "TOTAL", "Total préstamos", "TOTAL_SECCION"),
        ("Préstamos", "TOTAL", "Total I + II + III", "TOTAL"),
    }  # fmt: skip
    assert {v.concepto for v in valores if v.nivel == "TOTAL"} >= {"DES_REF", "CF_COND"}


def test_encabezado_viejo_es_otro_concepto():
    viejo = dict(ENCABEZADO_NUEVO)
    viejo[4] = ("", "", "Bienes y Servicios")
    valores = p.leer_hoja(_hoja(CUERPO, viejo), "2018An")
    assert "DES_BYS" in {v.concepto for v in valores}
    assert "DES_REF" not in {v.concepto for v in valores}


def test_encabezado_desconocido_falla():
    raro = dict(ENCABEZADO_NUEVO)
    raro[19] = ("", "", "Revalorización")
    with pytest.raises(ValueError, match="columna 20"):
        p.leer_hoja(_hoja(CUERPO, raro), "2026.II")


def test_filas_sin_total_fallan():
    with pytest.raises(ValueError, match="sin total"):
        p.leer_hoja(_hoja(CUERPO[:3]), "2026.II")
