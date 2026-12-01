"""Lector de cuadros jerárquicos del BCE y su paso a staging (decisión BC3).

Los reportes del BCE vienen en formato de presentación (docs/architecture.md): una fila
por rubro, una columna por periodo, la jerarquía en el prefijo de la etiqueta
(`1.`, `1.1`) y notas al pie pegadas al texto. `leer_ancho()` convierte una hoja así en
rubros (el árbol) y valores (rubro × periodo), sin pandas, con openpyxl.

Lo que no se puede interpretar no se adivina: una etiqueta sin código reconocible o una
celda con texto donde se espera un número vuelve como rechazo, con la fila original.
"""

from __future__ import annotations

import calendar
import re
from collections.abc import Iterable
from dataclasses import dataclass, field
from datetime import date

import psycopg

from banco_central_ecuador.fuentes.base import Rechazo
from banco_central_ecuador.nucleo.carga import upsert_via_temp

MESES = {
    "ENE": 1, "FEB": 2, "MAR": 3, "ABR": 4, "MAY": 5, "JUN": 6,
    "JUL": 7, "AGO": 8, "SEP": 9, "SET": 9, "OCT": 10, "NOV": 11, "DIC": 12,
}  # fmt: skip

# Celdas que la fuente usa para "sin dato": no generan valor ni rechazo.
SIN_DATO = {"", "-", "--", "—", "n.d.", "nd", "s.d."}

_RE_CODIGO = re.compile(r"^(\d+(?:\.\d+)*)\.?\s+(.*)$")
_RE_NOTA = re.compile(r"\((\*+|\d+)\)")
_RE_FORMULA = re.compile(r"\([^()]*\+[^()]*\)")
_RE_ANIO = re.compile(r"^(1[89]\d\d|20\d\d)$")


@dataclass(frozen=True)
class Rubro:
    codigo: str
    etiqueta: str
    etiqueta_original: str
    nivel: int
    codigo_padre: str | None
    orden: int
    signo: int = 1
    notas_pie: str | None = None


@dataclass(frozen=True)
class Valor:
    codigo_rubro: str
    fecha: date
    periodicidad: str
    valor_musd: float


@dataclass
class Cuadro:
    codigo: str
    rubros: list[Rubro] = field(default_factory=list)
    valores: list[Valor] = field(default_factory=list)
    rechazos: list[Rechazo] = field(default_factory=list)


def fin_de_mes(anio: int, mes: int) -> date:
    return date(anio, mes, calendar.monthrange(anio, mes)[1])


def texto(valor) -> str:
    """Texto de celda sin espacios sobrantes (las etiquetas del BCE traen relleno)."""
    return " ".join(str(valor).split()) if valor is not None else ""


def limpiar_etiqueta(original: str) -> tuple[str, str | None]:
    """Quita fórmulas `(1.1+1.2)` y separa marcas de nota `(***)`, `(2)`."""
    notas = " ".join(m.group(0) for m in _RE_NOTA.finditer(original)) or None
    limpia = _RE_FORMULA.sub("", original)
    limpia = _RE_NOTA.sub("", limpia)
    return " ".join(limpia.split()), notas


def codigo_de_etiqueta(etiqueta: str) -> tuple[str, str] | None:
    """'1.1 Caja en divisas' → ('1.1', 'Caja en divisas'); None si no hay prefijo numérico."""
    m = _RE_CODIGO.match(etiqueta)
    return (m.group(1), m.group(2)) if m else None


def es_numero(valor) -> bool:
    return isinstance(valor, (int, float)) and not isinstance(valor, bool)


def _fila_anios(filas: list[tuple], desde_col: int) -> int | None:
    """Primera fila cuyas celdas de datos no vacías son TODAS años (al menos uno). Una fila
    de valores no califica aunque algún número parezca un año."""
    for i, fila in enumerate(filas):
        celdas = [texto(v) for v in fila[desde_col:] if texto(v)]
        if celdas and all(_RE_ANIO.match(t) for t in celdas):
            return i
    return None


def leer_ancho(
    filas: Iterable[tuple],
    codigo_cuadro: str,
    source_file: str,
    totales: dict[str, tuple[str, str]],
    cols_etiqueta: range,
) -> Cuadro:
    """Lee una hoja con rubros en filas y periodos en columnas.

    - `filas`: valores de la hoja (`ws.iter_rows(values_only=True)`), desde la fila 1.
    - `totales`: etiqueta limpia (sin fórmula) de las filas de total → (código, etiqueta
      legible), p. ej. {"RI": ("RI", "Reservas Internacionales")}. El total es el nivel 0 y
      padre de los rubros de nivel 1.
    - `cols_etiqueta`: columnas (base 0) donde puede estar la etiqueta. Se toma la última
      celda con texto: el BCE repite la etiqueta del padre en la columna anterior.

    Encabezado: una fila con años (celdas combinadas: el año solo en la primera) y, si la
    fila siguiente trae `Ene…Dic`, es mensual; si no, anual.
    """
    filas = list(filas)
    cuadro = Cuadro(codigo_cuadro)
    primera_dato = cols_etiqueta.stop
    i_anio = _fila_anios(filas, primera_dato)
    if i_anio is None:
        raise ValueError(f"{codigo_cuadro}: no se encontró la fila de años")
    fila_anio = filas[i_anio]
    siguiente = filas[i_anio + 1] if i_anio + 1 < len(filas) else ()
    mensual = any(texto(v)[:3].upper() in MESES for v in siguiente[primera_dato:])

    # Columna → (fecha, periodicidad), arrastrando el año de las celdas combinadas.
    periodos: dict[int, tuple[date, str]] = {}
    anio = None
    for c in range(primera_dato, len(fila_anio)):
        t = texto(fila_anio[c])
        if _RE_ANIO.match(t):
            anio = int(t)
        if anio is None:
            continue
        if mensual:
            mes = MESES.get(
                texto(siguiente[c] if c < len(siguiente) else "")[:3].upper()
            )
            if mes:
                periodos[c] = (fin_de_mes(anio, mes), "MENSUAL")
        elif _RE_ANIO.match(t):
            periodos[c] = (date(anio, 12, 31), "ANUAL")
    if not periodos:
        raise ValueError(f"{codigo_cuadro}: no se interpretó ningún periodo")

    inicio = i_anio + (2 if mensual else 1)
    codigos_vistos: set[str] = set()
    pendientes_nivel1: list[int] = []
    codigo_total = None
    for i in range(inicio, len(filas)):
        fila = filas[i]
        datos = [fila[c] for c in periodos if c < len(fila)]
        if not any(es_numero(v) for v in datos):
            continue  # notas, fuente, filas vacías
        etiquetas = [
            texto(fila[c]) for c in cols_etiqueta if c < len(fila) and texto(fila[c])
        ]
        original = etiquetas[-1] if etiquetas else ""
        if "�" in original:
            raise ValueError(f"{codigo_cuadro}: etiqueta con U+FFFD en la fila {i + 1}")
        limpia, notas = limpiar_etiqueta(original)
        cod = codigo_de_etiqueta(limpia)
        if limpia in totales:
            (codigo, etiqueta), nivel, padre = totales[limpia], 0, None
            codigo_total = codigo
        elif cod:
            codigo, etiqueta = cod
            nivel = codigo.count(".") + 1
            padre = codigo.rsplit(".", 1)[0] if nivel > 1 else None
        else:
            cuadro.rechazos.append(Rechazo(source_file, i + 1, "RUBRO_SIN_CODIGO",
                                           f"{codigo_cuadro}: etiqueta {original!r}",
                                           {"etiqueta": original}, codigo_cuadro))  # fmt: skip
            continue
        if codigo in codigos_vistos:
            cuadro.rechazos.append(Rechazo(source_file, i + 1, "RUBRO_DUPLICADO",
                                           f"{codigo_cuadro}: código {codigo}",
                                           {"etiqueta": original}, codigo_cuadro))  # fmt: skip
            continue
        codigos_vistos.add(codigo)
        if nivel == 1:
            pendientes_nivel1.append(len(cuadro.rubros))
        cuadro.rubros.append(Rubro(codigo, etiqueta, original, nivel, padre,
                                   len(cuadro.rubros) + 1, 1, notas))  # fmt: skip
        for c, (fecha, periodicidad) in periodos.items():
            v = fila[c] if c < len(fila) else None
            if es_numero(v):
                cuadro.valores.append(Valor(codigo, fecha, periodicidad, float(v)))
            elif texto(v).lower() not in SIN_DATO:
                cuadro.rechazos.append(Rechazo(source_file, i + 1, "VALOR_NO_NUMERICO",
                                               f"{codigo_cuadro} {codigo} {fecha}: {v!r}",
                                               {"etiqueta": original, "valor": str(v)},
                                               codigo_cuadro))  # fmt: skip
    if codigo_total:  # los rubros de nivel 1 cuelgan del total
        for k in pendientes_nivel1:
            r = cuadro.rubros[k]
            cuadro.rubros[k] = Rubro(r.codigo, r.etiqueta, r.etiqueta_original, r.nivel,
                                     codigo_total, r.orden, r.signo, r.notas_pie)  # fmt: skip
    return cuadro


def guardar_staging(
    conn: psycopg.Connection,
    cuadro: Cuadro,
    source_file: str,
    fecha_publicacion: date,
    estado_cifra: str = "definitiva",
    numero_publicacion: str | None = None,
) -> int:
    """Sube rubros y valores a staging_banco_central (COPY + CDC). Devuelve los valores
    nuevos o cambiados."""
    cols_r = ["codigo_cuadro", "codigo_rubro", "etiqueta", "etiqueta_original", "nivel",
              "codigo_padre", "orden", "signo", "notas_pie", "source_file"]  # fmt: skip
    llave_r = ["codigo_cuadro", "codigo_rubro"]
    upsert_via_temp(
        conn, "staging_banco_central", "cuadro_rubro", cols_r, llave_r,
        [c for c in cols_r if c not in llave_r and c != "source_file"],
        ((cuadro.codigo, r.codigo, r.etiqueta, r.etiqueta_original, r.nivel,
          r.codigo_padre, r.orden, r.signo, r.notas_pie, source_file)
         for r in cuadro.rubros),
    )  # fmt: skip
    cols_v = ["codigo_cuadro", "codigo_rubro", "fecha", "periodicidad", "valor_musd",
              "estado_cifra", "fecha_publicacion", "numero_publicacion", "source_file"]  # fmt: skip
    llave_v = ["codigo_cuadro", "codigo_rubro", "fecha", "periodicidad"]
    _, cambiadas = upsert_via_temp(
        conn, "staging_banco_central", "cuadro_valor", cols_v, llave_v,
        ["valor_musd", "estado_cifra"],
        ((cuadro.codigo, v.codigo_rubro, v.fecha, v.periodicidad, round(v.valor_musd, 6),
          estado_cifra, fecha_publicacion, numero_publicacion, source_file)
         for v in cuadro.valores),
    )  # fmt: skip
    return cambiadas
