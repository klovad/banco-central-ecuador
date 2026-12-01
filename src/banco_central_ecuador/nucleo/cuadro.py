"""Lector de cuadros jerárquicos del BCE y su paso a staging y consumo (decisión BC3).

Los reportes del BCE vienen en formato de presentación (docs/architecture.md): una fila
por rubro, una columna por periodo, la jerarquía en el prefijo de la etiqueta y notas al
pie pegadas al texto. `leer_ancho()` convierte una hoja así en rubros (el árbol) y valores
(rubro × periodo), con openpyxl. Prefijos reconocidos:

- numéricos: `1.`, `1.1`, `1.1.2` (reservas);
- romanos y letras: `I.` → `a.` → `c.1` → `c.1.2.1` (panoramas monetarios). Las letras
  cuelgan del último romano visto.

El signo con que un componente suma a su padre sale de la fórmula del padre, cuando la
fuente la publica: `(c.1.1 - c.1.2)` da signo −1 a `c.1.2`; en `(I + II = e + f)` cuentan
los términos a la derecha del `=`.

Lo que no se puede interpretar no se adivina: una etiqueta sin código reconocible o una
celda con texto donde se espera un número vuelve como rechazo, con la fila original.
"""

from __future__ import annotations

import calendar
import re
from collections.abc import Iterable
from dataclasses import dataclass, field, replace
from datetime import date
from pathlib import Path

import psycopg

from banco_central_ecuador.nucleo import refresco
from banco_central_ecuador.nucleo.carga import upsert_via_temp
from banco_central_ecuador.nucleo.rechazo import Rechazo

MESES = {
    "ENE": 1, "FEB": 2, "MAR": 3, "ABR": 4, "MAY": 5, "JUN": 6,
    "JUL": 7, "AGO": 8, "SEP": 9, "SET": 9, "OCT": 10, "NOV": 11, "DIC": 12,
}  # fmt: skip

# Celdas que la fuente usa para "sin dato": no generan valor ni rechazo.
SIN_DATO = {"", "-", "--", "—", "n.d.", "nd", "s.d."}

_RE_NUMERICO = re.compile(r"^(\d+(?:\.\d+)*)\.?\s+(.*)$")
_RE_ROMANO = re.compile(r"^([IVXL]+)\.\s+(.*)$")
_RE_LETRA = re.compile(r"^([a-z](?:\.\d+)*)\.?\s+(.*)$")
_RE_NOTA = re.compile(r"\((\*+|\d+)\)")
_TOKEN = r"[A-Za-z0-9]+(?:\.[A-Za-z0-9]+)*"
_RE_FORMULA = re.compile(rf"\(\s*{_TOKEN}(?:\s*[-+=−]\s*{_TOKEN})+\s*\)")
_RE_MENOS = re.compile(r"\(\s*-\s*\)")
_RE_ANIO = re.compile(r"^(1[89]\d\d|20\d\d)$")

REFRESCO = Path(__file__).with_name("cuadro_refresco.sql")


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
    cuadra_con_hijos: bool = True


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
    """Quita fórmulas `(1.1+1.2)`, `(b.1-b.2)` y la marca `(-)`, y separa las notas
    `(***)`, `(2)`."""
    notas = " ".join(m.group(0) for m in _RE_NOTA.finditer(original)) or None
    limpia = _RE_FORMULA.sub("", original)
    limpia = _RE_MENOS.sub("", limpia)
    limpia = _RE_NOTA.sub("", limpia)
    return " ".join(limpia.split()), notas


def signos_de_formula(original: str) -> dict[str, int]:
    """'c.1 Crédito neto (c.1.1 - c.1.2)' → {'c.1.1': 1, 'c.1.2': -1}. Con `=`, solo el
    lado derecho: '(I + II = e + f)' → {'e': 1, 'f': 1}."""
    m = _RE_FORMULA.search(original)
    if not m:
        return {}
    expresion = m.group(0)[1:-1].split("=")[-1].replace("−", "-")
    signos, signo = {}, 1
    for parte in re.findall(rf"[-+]|{_TOKEN}", expresion):
        if parte in "+-":
            signo = -1 if parte == "-" else 1
        else:
            signos[parte] = signo
            signo = 1
    return signos


def codigo_de_etiqueta(etiqueta: str) -> tuple[str, str, str] | None:
    """Prefijo de la etiqueta → (tipo, código, resto). Tipos: NUMERICO, ROMANO, LETRA."""
    for tipo, regex in (("NUMERICO", _RE_NUMERICO), ("ROMANO", _RE_ROMANO),
                        ("LETRA", _RE_LETRA)):  # fmt: skip
        m = regex.match(etiqueta)
        if m:
            return tipo, m.group(1), m.group(2)
    return None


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


def _periodos(filas: list[tuple], codigo_cuadro: str, primera_dato: int):
    i_anio = _fila_anios(filas, primera_dato)
    if i_anio is None:
        raise ValueError(f"{codigo_cuadro}: no se encontró la fila de años")
    fila_anio = filas[i_anio]
    siguiente = filas[i_anio + 1] if i_anio + 1 < len(filas) else ()
    mensual = any(texto(v)[:3].upper() in MESES for v in siguiente[primera_dato:])
    # Columna → (fecha, periodicidad), arrastrando el año de las celdas combinadas.
    # Columnas con fecha en vez de mes (cortes semanales del BMS) no son periodos.
    periodos: dict[int, tuple[date, str]] = {}
    anio = None
    for c in range(primera_dato, max(len(fila_anio), len(siguiente))):
        t = texto(fila_anio[c] if c < len(fila_anio) else None)
        if _RE_ANIO.match(t):
            anio = int(t)
        if anio is None:
            continue
        if mensual:
            celda = siguiente[c] if c < len(siguiente) else None
            mes = (
                MESES.get(texto(celda)[:3].upper()) if isinstance(celda, str) else None
            )
            if mes:
                periodos[c] = (fin_de_mes(anio, mes), "MENSUAL")
        elif _RE_ANIO.match(t):
            periodos[c] = (date(anio, 12, 31), "ANUAL")
    if not periodos:
        raise ValueError(f"{codigo_cuadro}: no se interpretó ningún periodo")
    return periodos, i_anio + (2 if mensual else 1)


def leer_ancho(
    filas: Iterable[tuple],
    codigo_cuadro: str,
    source_file: str,
    totales: dict[str, tuple[str, str]],
    cols_etiqueta: range,
    signos: dict[str, int] | None = None,
) -> Cuadro:
    """Lee una hoja con rubros en filas y periodos en columnas.

    - `filas`: valores de la hoja (`ws.iter_rows(values_only=True)`), desde la fila 1.
    - `totales`: etiqueta limpia (sin fórmula) de las filas de total → (código, etiqueta
      legible), p. ej. {"RI": ("RI", "Reservas Internacionales")}. El total es el nivel 0 y
      padre de los rubros de nivel 1.
    - `cols_etiqueta`: columnas (base 0) donde puede estar la etiqueta. Se toma la última
      celda con texto: el BCE repite la etiqueta del padre en la columna anterior.
    - `signos`: código → signo para los rubros cuyo padre no publica fórmula. Es una regla
      de derivación explícita (contrato §2b): documentarla en el parser con su evidencia.

    Encabezado: una fila con años (celdas combinadas: el año solo en la primera) y, si la
    fila siguiente trae `Ene…Dic`, es mensual; si no, anual.
    """
    filas = list(filas)
    cuadro = Cuadro(codigo_cuadro)
    periodos, inicio = _periodos(filas, codigo_cuadro, cols_etiqueta.stop)
    codigos_vistos: set[str] = set()
    formulas: dict[str, dict[str, int]] = {}
    codigo_total = None
    romano_actual = None
    for i in range(inicio, len(filas)):
        fila = filas[i]
        if not any(es_numero(fila[c]) for c in periodos if c < len(fila)):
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
            tipo, codigo, etiqueta = cod
            partes = codigo.count(".")
            if tipo == "ROMANO":
                nivel, padre, romano_actual = 1, None, codigo
            elif tipo == "LETRA":
                base = 2 if romano_actual else 1
                nivel = base + partes
                padre = codigo.rsplit(".", 1)[0] if partes else romano_actual
            else:
                nivel = partes + 1
                padre = codigo.rsplit(".", 1)[0] if partes else None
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
        formulas[codigo] = signos_de_formula(original)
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
    # Los rubros de nivel 1 sin padre cuelgan del total; el signo sale de la fórmula del padre.
    for k, r in enumerate(cuadro.rubros):
        padre = r.codigo_padre
        if codigo_total and r.nivel == 1 and padre is None:
            padre = codigo_total
        signo = formulas.get(padre, {}).get(r.codigo, 1) if padre else 1
        signo = (signos or {}).get(r.codigo, signo)
        cuadro.rubros[k] = replace(r, codigo_padre=padre, signo=signo)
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
              "codigo_padre", "orden", "signo", "notas_pie", "cuadra_con_hijos",
              "source_file"]  # fmt: skip
    llave_r = ["codigo_cuadro", "codigo_rubro"]
    upsert_via_temp(
        conn, "staging_banco_central", "cuadro_rubro", cols_r, llave_r,
        [c for c in cols_r if c not in llave_r and c != "source_file"],
        ((cuadro.codigo, r.codigo, r.etiqueta, r.etiqueta_original, r.nivel,
          r.codigo_padre, r.orden, r.signo, r.notas_pie, r.cuadra_con_hijos, source_file)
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


def refrescar(conn: psycopg.Connection, fuente: str) -> int:
    """staging_banco_central.cuadro_* → dim_rubro y fact_cuadro_periodo, solo para los
    cuadros que `dim_cuadro` asigna a `fuente`."""
    return refresco.ejecutar(conn, REFRESCO, {"fuente": fuente})
