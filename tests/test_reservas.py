from datetime import date, datetime

import openpyxl
import pytest

from banco_central_ecuador.fuentes.reservas import parser as p


def _libro(tmp_path, cambiar_encabezado=False):
    wb = openpyxl.Workbook()
    wb.remove(wb.active)
    m = wb.create_sheet("Mensual ene 2000-feb 2000")
    m.append([])
    m.append([None, None, None, None, "2000", None])
    m.append([None, None, None, None, "Ene", "Feb"])
    m.append([None, "1. Posición neta en divisas (1.1)", None, None, 5, 6])
    m.append([None, "1. Posición neta en divisas (1.1)", "1.1 Caja", None, 5, 6])
    m.append([None, "2. Oro (***)", None, None, 1, 1])
    m.append([None, "RI (1+2)", None, None, 6, 7])
    a = wb.create_sheet("Anual 2000-2000")
    a.append([None, None, None, "2000"])
    a.append(["1. Posición neta en divisas", None, None, 6])
    a.append(["1. Posición neta en divisas", "1.1 Caja", None, 6])
    a.append(["2. Oro (***)", None, None, 1])
    a.append(["RI (1+2)", None, None, 7])
    h = wb.create_sheet("Anual 1927-1999")
    h.append(
        [None, "Año", "RESERVA MONETARIA INTERNACIONAL NETA", "ACTIVOS"]
        + [None] * 5
        + ["PASIVOS"]
    )
    sub = [None, None, None]
    for col in range(3, 14):
        sub.append(p.COLUMNAS_1927[col][1])
    if cambiar_encabezado:
        sub[4] = "Plata"
    h.append(sub)
    h.append([None, "1998", 10, 15, 5, "-", 10, None, None, 5, 5, None, None, None])
    h.append([None, "1999", 11, 16, 6, "-", 10, None, None, 5, 5, None, None, None])
    ruta = tmp_path / "ReservasInternacionales.xlsx"
    wb.save(ruta)

    ri = openpyxl.Workbook()
    ws = ri.active
    ws.title = "RMI y RILD"
    ws.append([None, "RMI", " RILD"])
    ws.append([datetime(1999, 12, 31), 11, None])
    ws.append([datetime(2000, 1, 31), None, 6])
    ws.append([datetime(2000, 2, 29), None, 8.0])
    ruta_ri = tmp_path / "RI.xlsx"
    ri.save(ruta_ri)
    return ruta, ruta_ri


def test_composicion_une_mensual_y_anual(tmp_path):
    ruta, _ = _libro(tmp_path)
    c = p.leer_composicion(ruta, "x")
    assert [r.codigo for r in c.rubros] == ["1", "1.1", "2", "RI"]
    assert {(v.periodicidad, v.fecha) for v in c.valores if v.codigo_rubro == "RI"} == {
        ("MENSUAL", date(2000, 1, 31)),
        ("MENSUAL", date(2000, 2, 29)),
        ("ANUAL", date(2000, 12, 31)),
    }


def test_historica_anual_pasivos_restan_y_guion_es_sin_dato(tmp_path):
    ruta, _ = _libro(tmp_path)
    c = p.leer_historica_anual(ruta, "x")
    signos = {r.codigo: (r.signo, r.codigo_padre) for r in c.rubros}
    assert signos["P"] == (-1, "RMI") and signos["A"] == (1, "RMI")
    assert not [v for v in c.valores if v.codigo_rubro == "A.2"]  # solo "-"
    rmi = {v.fecha: v.valor_musd for v in c.valores if v.codigo_rubro == "RMI"}
    assert rmi == {date(1998, 12, 31): 10, date(1999, 12, 31): 11}


def test_historica_anual_encabezado_inesperado_falla(tmp_path):
    ruta, _ = _libro(tmp_path, cambiar_encabezado=True)
    with pytest.raises(ValueError, match="se esperaba"):
        p.leer_historica_anual(ruta, "x")


def test_ri_solo_rmi_y_compara_rild(tmp_path):
    ruta, ruta_ri = _libro(tmp_path)
    cuadro, rild = p.leer_ri(ruta_ri, "y")
    assert cuadro.rubros == []
    assert [(v.codigo_rubro, v.fecha) for v in cuadro.valores] == [
        ("RMI", date(1999, 12, 31))
    ]
    difieren = p.comparar_rild(rild, p.leer_composicion(ruta, "x"))
    assert difieren == ["2000-02: RILD 8.00 vs RI 7.00"]
