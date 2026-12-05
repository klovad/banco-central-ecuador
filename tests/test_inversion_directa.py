from datetime import date

import pytest

from banco_central_ecuador.fuentes.inversion_directa import parser as p

FFFD = chr(0xFFFD)


def _hoja(filas):
    return [
        ("Rama de actividad econ" + FFFD + "mica / per" + FFFD + "odo", "A" + FFFD + "os",
         None, None),
        (None, 2025, "2025-III (4)", "2025-IV (5)"),
        *filas,
        ("(1) Datos provisionales", None, None, None),
    ]  # fmt: skip


def test_ramas_con_total_y_notas():
    filas = [(r.replace("ó", FFFD) + (" (2)" if "empresas" in r else ""), 1000.0, 400.0,
              600.0) for r in p.RAMAS] + [("TOTAL", 9000.0, 3600.0, 5400.0)]  # fmt: skip
    valores = p.leer_filas(_hoja(filas), "RAMA", "f.xlsx")
    total = [v for v in valores if v.nombre == "TOTAL"]
    assert {(v.fecha, v.periodicidad) for v in total} == {
        (date(2025, 12, 31), "ANUAL"), (date(2025, 9, 30), "TRIMESTRAL"),
        (date(2025, 12, 31), "TRIMESTRAL")}  # fmt: skip
    assert total[0].tipo == "AGREGADO" and total[0].agrupacion == "TOTAL"
    construccion = next(v for v in valores if v.nombre == "Construcción")
    assert construccion.tipo == "RAMA" and construccion.agrupacion == "TOTAL"
    assert construccion.nombre_norm == "CONSTRUCCION"


def test_rama_nueva_falla():
    filas = [(r, 1.0, 1.0, 1.0) for r in p.RAMAS[:3]] + [("Turismo", 1.0, 1.0, 1.0)]
    with pytest.raises(ValueError, match="Turismo"):
        p.leer_filas(_hoja(filas), "RAMA", "f.xlsx")


def test_tipos_de_pais_por_estructura():
    assert p.tipo_pais("EUROPA") == "REGION"
    assert p.tipo_pais("Otros países (EUROPA)") == "AGREGADO"
    assert p.tipo_pais("TOTAL") == "AGREGADO"
    assert p.tipo_pais("Colombia") == "PAIS"


def test_estructura_de_paises_es_un_arbol_con_otros_unicos():
    codigos = [linea.codigo for linea in p.LINEAS_PAIS]
    assert len(codigos) == len(set(codigos))
    assert {linea.padre for linea in p.LINEAS_PAIS if linea.padre} <= set(codigos)
    otros = [c for c in codigos if c.startswith("Otros países")]
    assert len(otros) == 5
