"""Parser de inversión directa por rama y por país (perfil: docs/fuentes/bce_inversion_directa.md).

Ambos archivos tienen una fila por rama o país y una columna por periodo: años 2000–2025 y
trimestres `2000-I` … `2026-II (7)`. La unidad es **miles de USD** (el refresco divide entre
1000). Los cuadros se leen con estructura declarada (`nucleo.estructura`, BC10): el árbol de
regiones y países sale del orden de la hoja y se verifica (`IED_J1`).

- Las filas "Otros países" se repiten bajo cada región: se guardan como
  "Otros países (<REGIÓN>)", tipo AGREGADO, para que el nombre sea único.
- Venezuela figura en la Comunidad Andina ("Venezuela") y en resto de América
  ("Venezuela (República Bolivariana De)"): desde 2006-II pasó de un grupo al otro (nota 2 de
  la fuente). Son dos filas del cuadro; las dos resuelven al mismo país ISO.
- El tipo (PAIS, REGION, AGREGADO) sale de la estructura declarada, no del nombre.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date
from pathlib import Path

import openpyxl

from banco_central_ecuador.nucleo.estructura import Linea as L
from banco_central_ecuador.nucleo.estructura import leer_estructura
from banco_central_ecuador.nucleo.texto import normalizar_nombre

RAMAS = [
    "Agricultura, silvicultura, caza y pesca", "Comercio", "Construcción",
    "Electricidad, gas y agua", "Explotación de minas y canteras", "Industria manufacturera",
    "Servicios comunales, sociales y personales", "Servicios prestados a las empresas",
    "Transporte, almacenamiento y comunicaciones",
]  # fmt: skip
LINEAS_RAMA = [L(r, r, "TOTAL") for r in RAMAS] + [L("TOTAL", "TOTAL")]


def _otros(region: str) -> L:
    return L(
        f"Otros países ({region})",
        f"Otros países ({region})",
        region,
        fuente="Otros países",
    )


def _paises(region: str, nombres: list[str]) -> list[L]:
    return [L(n, n, region) for n in nombres] + [_otros(region)]


REGIONES = ["AMÉRICA", "COMUNIDAD ANDINA", "RESTO DE AMÉRICA", "EUROPA", "ASIA", "ÁFRICA",
            "OCEANÍA"]  # fmt: skip
LINEAS_PAIS = [
    L("AMÉRICA", "AMÉRICA", "TOTAL"),
    L("Estados Unidos de América", "Estados Unidos de América", "AMÉRICA"),
    L("COMUNIDAD ANDINA", "COMUNIDAD ANDINA", "AMÉRICA"),
    *[L(n, n, "COMUNIDAD ANDINA") for n in ("Bolivia", "Colombia", "Perú", "Venezuela")],
    L("RESTO DE AMÉRICA", "RESTO DE AMÉRICA", "AMÉRICA"),
    *_paises("RESTO DE AMÉRICA", [
        "Antillas Holandesas", "Argentina", "Bahamas", "Barbados", "Belice", "Bermuda",
        "Brasil", "Canadá", "Chile", "Costa Rica", "Curazao", "Islas Caimán",
        "Islas Vírgenes Británicas", "México", "Panamá", "República Dominicana", "Uruguay",
        "Venezuela (República Bolivariana De)"]),
    L("EUROPA", "EUROPA", "TOTAL"),
    *_paises("EUROPA", [
        "Alemania", "Austria", "Bélgica", "Dinamarca", "Eslovenia", "España",
        "Federación De Rusia", "Finlandia", "Francia", "Irlanda", "Islandia", "Italia",
        "Lituania", "Noruega", "Países Bajos", "Reino Unido", "Rumania", "Suecia", "Suiza"]),
    L("ASIA", "ASIA", "TOTAL"),
    *_paises("ASIA", ["China", "Chipre", "Filipinas", "Israel", "Japón",
                      "República De Corea Del Sur", "Singapur", "Taiwán (República De China)"]),
    L("ÁFRICA", "ÁFRICA", "TOTAL"),
    *_paises("ÁFRICA", ["Argelia", "Guinea Ecuatorial", "Liberia"]),
    L("OCEANÍA", "OCEANÍA", "TOTAL"),
    *_paises("OCEANÍA", ["Australia", "Islas Salomón", "Nueva Zelandia", "Samoa"]),
    L("OTROS", "OTROS", "TOTAL"),
    L("TOTAL", "TOTAL"),
]  # fmt: skip


def tipo_pais(codigo: str) -> str:
    if codigo in REGIONES:
        return "REGION"
    if codigo in ("TOTAL", "OTROS") or codigo.startswith("Otros países ("):
        return "AGREGADO"
    return "PAIS"


@dataclass(frozen=True)
class ValorIED:
    cuadro: str  # RAMA o PAIS
    nombre: str
    tipo: str
    agrupacion: str
    fecha: date
    periodicidad: str
    miles_usd: float

    @property
    def nombre_norm(self) -> str:
        return normalizar_nombre(self.nombre)


# archivo → (cuadro, líneas)
ARCHIVOS = {
    "ID_Rama.xlsx": ("RAMA", LINEAS_RAMA),
    "ID_Pais.xlsx": ("PAIS", LINEAS_PAIS),
}


def leer_filas(filas: list[tuple], cuadro: str, source_file: str) -> list[ValorIED]:
    lineas = ARCHIVOS["ID_Rama.xlsx" if cuadro == "RAMA" else "ID_Pais.xlsx"][1]
    c = leer_estructura(filas, f"IED_{cuadro}", source_file, lineas)
    if c.rechazos:
        raise ValueError(
            f"IED_{cuadro}: rechazos {[r.detalle for r in c.rechazos][:3]}"
        )
    padre = {r.codigo: r.codigo_padre or r.codigo for r in c.rubros}
    out = []
    for v in c.valores:
        if cuadro == "RAMA":
            tipo = "AGREGADO" if v.codigo_rubro == "TOTAL" else "RAMA"
        else:
            tipo = tipo_pais(v.codigo_rubro)
        out.append(ValorIED(cuadro, v.codigo_rubro, tipo, padre[v.codigo_rubro], v.fecha,
                            v.periodicidad, v.valor_musd))  # fmt: skip
    return out


def leer(ruta: Path, source_file: str) -> list[ValorIED]:
    cuadro, _ = ARCHIVOS[ruta.name]
    wb = openpyxl.load_workbook(ruta, read_only=True, data_only=True)
    try:
        filas = list(wb.worksheets[0].iter_rows(values_only=True))
    finally:
        wb.close()
    return leer_filas(filas, cuadro, source_file)
