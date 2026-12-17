"""Parser de la balanza comercial por países (perfil: docs/fuentes/bce_balanza_comercial_paises.md).

El informe es un HTML de R Markdown con los datos en JSON de sus gráficos
(`<script type="application/json" data-for="htmlwidget-…">`). Se leen solo los **mapas**
de exportaciones e importaciones (totales, petroleras, no petroleras): traen todos los
países con su `iso_a3` y el valor FOB en millones de USD **acumulado del año** hasta el
mes del corte. Los mapas de balanza comercial (exportaciones − importaciones) no se cargan
(derivados, BC5); tampoco las series mensuales ni las tablas (pocos socios, redondeadas).

- El mapa se identifica por su título ("Destinos de las exportaciones petroleras…",
  "Origen de las importaciones…") y el corte por el subtítulo ("Enero - Octubre 2026"). Un
  título desconocido o un corte ilegible hacen fallar la carga.
- **El código ISO del mapa no siempre es el del socio.** El BCE lo asigna por la geometría
  del mapa: Guayana Francesa y Polinesia Francesa salen con `FRA` y "Francia", Papúa Nueva
  Guinea con `GIN` y "Guinea". El país reportado es el nombre propio de cada entrada
  (`nom_pais_clean`, único en cada mapa), y el código solo se toma si ese nombre es el que
  el mapa asocia al código (`pais_es` o `pais_en`); si no, se resuelve por alias.
- "Aguas Internacionales", "No Definido", "Sin Estadisticas" y "Pacífico, Islas Del" no son
  países (ni un país identificable): van como
  AGREGADO.
"""

from __future__ import annotations

import json
import re
from dataclasses import dataclass
from datetime import date
from pathlib import Path

from banco_central_ecuador.nucleo.cuadro import fin_de_mes
from banco_central_ecuador.nucleo.largo import mes
from banco_central_ecuador.nucleo.texto import normalizar_nombre

_RE_WIDGET = re.compile(
    r'<script type="application/json" data-for="[^"]+">([\s\S]*?)</script>'
)
_RE_CORTE = re.compile(r"ENERO\s+(?:A\s+)?([A-Z]+)\s+(\d{4})")
_RE_SOLO_ENERO = re.compile(r"ENERO\s+(\d{4})")
NO_PAISES = {
    "AGUAS INTERNACIONALES",
    "NO DEFINIDO",
    "SIN ESTADISTICAS",
    "PACIFICO ISLAS DEL",
}


@dataclass(frozen=True)
class ValorComercio:
    corte: date
    flujo: str  # EXPORTACION o IMPORTACION
    grupo: str  # TOTAL, PETROLERA o NO_PETROLERA
    pais: str
    tipo: str  # PAIS o AGREGADO
    iso_a3: str | None
    fob_musd: float


def mapa(titulo: str) -> tuple[str, str] | None:
    """Título del mapa → (flujo, grupo); None para los de balanza comercial."""
    t = normalizar_nombre(titulo)
    if "BALANZA COMERCIAL" in t:
        return None
    if "EXPORTACIONES" in t:
        flujo = "EXPORTACION"
    elif "IMPORTACIONES" in t:
        flujo = "IMPORTACION"
    else:
        raise ValueError(f"mapa desconocido: {titulo!r}")
    if "NO PETROLERAS" in t:
        return flujo, "NO_PETROLERA"
    if "PETROLERAS" in t:
        return flujo, "PETROLERA"
    return flujo, "TOTAL"


def corte(subtitulo: str) -> date:
    """'… Enero - Octubre 2026' → 2026-10-31; 'Enero 2026' (solo el primer mes) → 2026-01-31."""
    t = normalizar_nombre(subtitulo)
    m = _RE_CORTE.search(t)
    if m and mes(m[1]):
        return fin_de_mes(int(m[2]), mes(m[1]))
    m = _RE_SOLO_ENERO.search(t)
    if m:
        return fin_de_mes(int(m[1]), 1)
    raise ValueError(f"corte ilegible: {subtitulo!r}")


def leer_texto(texto: str) -> list[ValorComercio]:
    out: list[ValorComercio] = []
    vistos: set[tuple[str, str]] = set()
    for m in _RE_WIDGET.finditer(texto):
        try:
            hc = json.loads(m.group(1)).get("x", {}).get("hc_opts")
        except json.JSONDecodeError:
            continue
        if not hc:
            continue
        datos = [s.get("data") for s in hc.get("series") or []]
        datos = [d for d in datos if isinstance(d, list) and d and isinstance(d[0], dict)
                 and "iso_a3" in d[0]]  # fmt: skip
        if not datos:
            continue  # no es un mapa
        titulo = (hc.get("title") or {}).get("text", "")
        clave = mapa(titulo)
        if clave is None:
            continue
        if clave in vistos:
            raise ValueError(f"mapa repetido: {titulo!r}")
        vistos.add(clave)
        fecha = corte((hc.get("subtitle") or {}).get("text", ""))
        for d in datos:
            for x in d:
                nombre = (x.get("nom_pais_clean") or x.get("name") or "").strip()
                if not nombre or x.get("value") is None:
                    raise ValueError(f"{titulo!r}: entrada sin nombre o sin valor: {x}")
                propios = {
                    normalizar_nombre(x[k]) for k in ("pais_es", "pais_en") if x.get(k)
                }
                iso = x.get("iso_a3") if normalizar_nombre(nombre) in propios else None
                no_pais = normalizar_nombre(nombre) in NO_PAISES
                out.append(ValorComercio(fecha, *clave, nombre,
                                         "AGREGADO" if no_pais else "PAIS", iso or None,
                                         float(x["value"])))  # fmt: skip
    if not out:
        raise ValueError("el informe no trae mapas de exportaciones ni importaciones")
    claves = [(v.flujo, v.grupo, v.pais) for v in out]
    if len(claves) != len(set(claves)):
        raise ValueError(
            f"países repetidos en un mapa: {sorted({k for k in claves if claves.count(k) > 1})[:5]}"
        )
    if len({v.corte for v in out}) != 1:
        raise ValueError(
            f"mapas con cortes distintos: {sorted({v.corte for v in out})}"
        )
    return out


def leer(ruta: Path) -> list[ValorComercio]:
    return leer_texto(ruta.read_text(encoding="utf-8"))
