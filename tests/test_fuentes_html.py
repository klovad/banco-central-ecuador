import json
from datetime import date

import pytest

from banco_central_ecuador.fuentes.balanza_comercial_paises import parser as bc
from banco_central_ecuador.fuentes.divisas_negociadas import enlaces
from banco_central_ecuador.fuentes.divisas_negociadas import parser as dv


@pytest.mark.parametrize(
    ("nombre", "esperado"),
    [
        ("cane0110.htm", (date(2010, 1, 31), "MENSUAL")),
        ("cane_092026.htm", (date(2026, 9, 30), "MENSUAL")),
        ("cane_IIIT_26.htm", (date(2026, 9, 30), "TRIMESTRAL")),
        ("caneIVT25.htm", (date(2025, 12, 31), "TRIMESTRAL")),
        ("cane_anual_25.htm", (date(2025, 12, 31), "ANUAL")),
        ("analisis_cvd2010.pdf", None),
    ],
)
def test_periodo_archivo(nombre, esperado):
    assert dv.periodo_archivo(nombre) == esperado


def _pagina(periodo, filas):
    cuerpo = "".join(
        "<tr>" + "".join(f"<td>{c}</td>" for c in f) + "</tr>" for f in filas
    )
    return f"""<html><head><meta charset="utf-8"></head><body><table>
    <tr><td>Período: {periodo}</td></tr>
    <tr><td>DIVISAS</td><td>COMPRAS</td><td>VENTAS</td></tr>{cuerpo}</table></body></html>"""


def test_divisas_formato_nuevo_con_lado_vacio_y_total_sin_etiqueta():
    html = _pagina("Septiembre de 2026", [
        ["EURO (EUR)", "137.970.591", "158.702.673", "1,15026", "156.355.011", "181.632.238", "1,16167"],
        ["NUEVO SOL PERUANO (PEN)", "37.425.000", "10.000.000", "0,26720", "", "", ""],
        ["CORONAS NORUEGAS", "-", "-", "-", "1.400", "390", "0,27834"],
        ["", "168.702.673", "181.632.628"],
    ])  # fmt: skip
    valores, rechazos = dv.leer_texto(html, "cane_092026.htm", "f")
    assert not rechazos
    por = {(v.moneda, v.operacion): v for v in valores}
    assert por[("EUR", "COMPRA")].valor_moneda == 137970591
    assert ("PEN", "VENTA") not in por and ("NOK", "COMPRA") not in por
    assert por[("NOK", "VENTA")].valor_usd == 390  # código por equivalencia del BCE
    assert por[("TOTAL", "VENTA")].valor_usd == 181632628


def test_divisas_formato_2010_con_codigo_en_celda_aparte():
    html = _pagina("Enero de 2010 (datos provisionales)", [
        ["EURO", "(EUR)", "96,035,080", "123,989,084", "1.29108", "85,420,017", "123,352,826", "1.4441"],
        ["TOTAL", "USD", "123,989,084", "123,352,826"],
    ])  # fmt: skip
    valores, _ = dv.leer_texto(html, "cane0110.htm", "f")
    eur = next(v for v in valores if v.moneda == "EUR" and v.operacion == "COMPRA")
    assert eur.valor_moneda == 96035080 and eur.valor_usd == 123989084


def test_divisas_periodo_distinto_falla():
    html = _pagina("Abril de 2022", [["EURO (EUR)", "1", "1", "1,0", "1", "1", "1,0"],
                                     ["TOTAL USD", "1", "1"]])  # fmt: skip
    with pytest.raises(dv.PeriodoDistinto):
        dv.leer_texto(html, "cane0424.htm", "f")


def test_divisas_enlaces():
    html = '<a href="/documentos/MercadosInternacionales/Cotizaciones/CantidadesNegociadas/cane_092026.htm">'
    assert list(enlaces(html)) == ["cane_092026.htm"]


def _informe(*mapas):
    scripts = []
    for titulo, subtitulo, datos in mapas:
        x = {"x": {"hc_opts": {"title": {"text": titulo}, "subtitle": {"text": subtitulo},
                               "series": [{"name": "s", "data": datos}]}}}  # fmt: skip
        scripts.append(
            f'<script type="application/json" data-for="htmlwidget-1">{json.dumps(x)}</script>'
        )
    return "<html>" + "".join(scripts) + "</html>"


def _pais(nombre, iso, es, en, valor):
    return {"iso_a3": iso, "nom_pais_clean": nombre, "name": nombre, "value": valor,
            "pais_es": es, "pais_en": en}  # fmt: skip


def test_comercio_mapas_corte_y_codigo_confiable():
    html = _informe(
        ("Mapa 1. Destinos de las exportaciones del Ecuador",
         "En millones de USD FOB, Enero - Octubre 2026",
         [_pais("France", "FRA", "Francia", "France", 10.0),
          _pais("Guayana Francesa", "FRA", "Francia", "France", 1.0),
          _pais("Aguas Internacionales", None, None, None, 0.5)]),
        ("Mapa 7. Balanza comercial del Ecuador por país", "En millones USD FOB, Enero - Octubre 2026",
         [_pais("France", "FRA", "Francia", "France", 3.0)]),
    )  # fmt: skip
    valores = bc.leer_texto(html)
    assert {v.corte for v in valores} == {date(2026, 10, 31)}
    por = {v.pais: v for v in valores}
    assert len(valores) == 3  # el mapa de balanza no se carga
    assert por["France"].iso_a3 == "FRA"
    assert por["Guayana Francesa"].iso_a3 is None  # el código del mapa es de Francia
    assert por["Aguas Internacionales"].tipo == "AGREGADO"
    assert por["France"].flujo == "EXPORTACION" and por["France"].grupo == "TOTAL"


@pytest.mark.parametrize(
    ("titulo", "esperado"),
    [
        (
            "Mapa 2. Destinos de las exportaciones petroleras del Ecuador",
            ("EXPORTACION", "PETROLERA"),
        ),
        (
            "Mapa3. Destinos de las exportaciones no petroleras del Ecuador",
            ("EXPORTACION", "NO_PETROLERA"),
        ),
        (
            "Mapa 6. Origen de las importaciones no petroleras del Ecuador",
            ("IMPORTACION", "NO_PETROLERA"),
        ),
        ("Mapa 8. Balanza comercial petrolera del Ecuador por país", None),
    ],
)
def test_comercio_titulo_de_mapa(titulo, esperado):
    assert bc.mapa(titulo) == esperado


def test_comercio_corte_solo_enero_y_titulo_raro():
    assert bc.corte("En millones de USD FOB, Enero 2026") == date(2026, 1, 31)
    with pytest.raises(ValueError):
        bc.mapa("Mapa 10. Inversión por país")
