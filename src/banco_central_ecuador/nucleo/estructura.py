"""Lector de cuadros con estructura declarada (balanza de pagos, PII, bienes).

Los cuadros del boletín de balanza de pagos no traen códigos en las etiquetas y su sangría
no alcanza para reconstruir el árbol: "Adquisición neta de activos financieros" y sus
componentes tienen la misma, y las filas por sector institucional ("Banco Central",
"Gobierno General"…) no tienen ninguna. Por eso el árbol se declara en el parser como una
lista de `Linea` en el orden de la hoja, con código, padre y signo, y el lector la recorre
fila por fila:

- cada fila con etiqueta debe coincidir con la línea esperada; si no, la carga falla
  (encabezado esperado, contrato §5): un cambio de presentación no pasa en silencio;
- las filas por sector institucional que siguen a una línea con `sectores=True` son sus
  componentes, con código `<línea>.<sector>` (BC, SCD, GG, OS);
- las filas sin números que no son la línea esperada (notas al pie, fuente) se saltan;
- una fila sin etiqueta con algún valor distinto de cero va a rechazo
  (`FILA_SIN_ETIQUETA`); si solo trae ceros se salta.

El BCE publica estos archivos con caracteres dañados (`Cr�dito`, U+FFFD). La etiqueta
guardada es la declarada en la línea, con su ortografía; para comparar, cada U+FFFD de la
fuente vale por un carácter cualquiera.

Periodos: una fila de encabezado con años (`2016`, número o texto) y trimestres (`I-2016`,
`2025 I`, `2025-I`), en cualquier orden. Fechas: 31-dic para el año y fin del último mes
para el trimestre.
"""

from __future__ import annotations

import re
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import date

from banco_central_ecuador.nucleo.cuadro import (
    SIN_DATO,
    Cuadro,
    Rubro,
    Valor,
    es_numero,
    fin_de_mes,
    texto,
)
from banco_central_ecuador.nucleo.rechazo import Rechazo
from banco_central_ecuador.nucleo.texto import normalizar_nombre


@dataclass(frozen=True)
class Linea:
    """Una fila esperada del cuadro.

    - `etiqueta`: texto con que se guarda (ortografía correcta).
    - `fuente`: texto que trae la hoja, si difiere de `etiqueta` más allá de tildes,
      mayúsculas, notas `(2)` y numeración `1.` (p. ej. "Materia primas").
    - `cuadra`: False si la suma de sus componentes no lo explica (ver `cuadra_con_hijos`).
    - `sectores`: le siguen filas por sector institucional.
    """

    codigo: str
    etiqueta: str
    padre: str | None = None
    signo: int = 1
    cuadra: bool = True
    sectores: bool = False
    fuente: str | None = None


SECTORES = {
    "BANCO CENTRAL": ("BC", "Banco Central"),
    "SOCIEDADES CAPTADORAS DE DEPOSITOS EXCEPTO EL BANCO CENTRAL": (
        "SCD",
        "Sociedades captadoras de depósitos, excepto el Banco Central",
    ),
    "GOBIERNO GENERAL": ("GG", "Gobierno general"),
    "OTROS SECTORES": ("OS", "Otros sectores"),
}

_RE_NOTA = re.compile(r"\((\*+|\d+)\)")
_RE_NUMERACION = re.compile(r"^\d+\.\s*")
_ROMANOS = {"I": 1, "II": 2, "III": 3, "IV": 4}
_RE_ANIO = re.compile(r"^(20\d\d|19\d\d)$")
_RE_TRIM = (
    re.compile(r"^(?P<q>IV|I{1,3})\s*-\s*(?P<a>\d{4})$"),
    re.compile(r"^(?P<a>\d{4})\s*[- ]\s*(?P<q>IV|I{1,3})$"),
)


def periodo(valor) -> tuple[date, str] | None:
    """Celda de encabezado → (fecha de cierre, periodicidad), o None."""
    if es_numero(valor) and float(valor).is_integer():
        valor = str(int(valor))
    t = _RE_NOTA.sub("", texto(valor)).strip()
    if _RE_ANIO.match(t):
        return date(int(t), 12, 31), "ANUAL"
    for regex in _RE_TRIM:
        m = regex.match(t)
        if m:
            return fin_de_mes(int(m["a"]), 3 * _ROMANOS[m["q"]]), "TRIMESTRAL"
    return None


def separar_notas(original: str) -> tuple[str, str | None]:
    notas = " ".join(m.group(0) for m in _RE_NOTA.finditer(original)) or None
    return " ".join(_RE_NOTA.sub("", original).split()), notas


def coincide(original: str, esperado: str) -> bool:
    """¿La etiqueta de la hoja es `esperado`? Ignora tildes, mayúsculas, signos, notas al
    pie y numeración inicial; cada U+FFFD de la hoja vale por un carácter."""
    limpia = _RE_NUMERACION.sub("", separar_notas(original)[0])
    partes = [normalizar_nombre(p) for p in limpia.split("�")]
    patron = ".".join(re.escape(p) for p in partes)
    return re.fullmatch(patron, normalizar_nombre(esperado)) is not None


def _sector(original: str) -> tuple[str, str] | None:
    for clave, valor in SECTORES.items():
        if coincide(original, clave):
            return valor
    return None


def _es_encabezado(fila: tuple) -> dict[int, tuple[date, str]]:
    """Periodos de una fila candidata a encabezado: al menos dos, y ningún número con
    decimales (eso ya es una fila de valores)."""
    if any(es_numero(v) and not float(v).is_integer() for v in fila):
        return {}
    periodos = {c: p for c, v in enumerate(fila) if (p := periodo(v))}
    return periodos if len(periodos) >= 2 else {}


def _encabezado(filas: list[tuple]) -> tuple[int, dict[int, tuple[date, str]]]:
    """Fila de periodos. Si hay varias seguidas (años en una y trimestres en otra, o el año
    sobre sus trimestres), manda la que tiene más periodos y las otras solo completan
    columnas que esa no tiene. Devuelve la última fila del bloque de encabezado."""
    candidatas = []
    for i, fila in enumerate(filas):
        periodos = _es_encabezado(fila)
        if periodos:
            candidatas.append((i, periodos))
        elif candidatas:
            break
    if not candidatas:
        raise ValueError("no se encontró la fila de periodos")
    principal = max(candidatas, key=lambda c: len(c[1]))[1]
    periodos = dict(principal)
    for _, otros in candidatas:
        for c, p in otros.items():
            periodos.setdefault(c, p)
    if len(set(periodos.values())) != len(periodos):
        raise ValueError("periodos repetidos en el encabezado")
    return candidatas[-1][0], periodos


def credito_debito(base: str, etiqueta: str, padre: str | None, hijos=(), signo: int = 1,
                   fuente: str | None = None, cuadra: bool = True) -> list[Linea]:  # fmt: skip
    """Concepto que la hoja publica como saldo seguido de sus filas "Crédito" y "Débito"
    (servicios, ingreso primario), y luego sus subconceptos (`hijos`, otras llamadas a esta
    función). Arma tres árboles paralelos, verificados por BCE_J1: saldos (`base`),
    créditos (`base.CR`) y débitos (`base.DB`); BDP_S1 verifica saldo = crédito − débito.
    `cuadra` se aplica a los tres."""
    pcr = f"{padre}.CR" if padre else None
    pdb = f"{padre}.DB" if padre else None
    out = [
        Linea(base, etiqueta, padre, signo, cuadra=cuadra, fuente=fuente),
        Linea(
            f"{base}.CR", f"{etiqueta}, crédito", pcr, cuadra=cuadra, fuente="Crédito"
        ),
        Linea(f"{base}.DB", f"{etiqueta}, débito", pdb, cuadra=cuadra, fuente="Débito"),
    ]
    for h in hijos:
        out += h
    return out


def leer_estructura(
    filas: Iterable[tuple],
    codigo_cuadro: str,
    source_file: str,
    lineas: list[Linea],
) -> Cuadro:
    filas = list(filas)
    i_enc, periodos = _encabezado(filas)
    primera = min(periodos)
    cuadro = Cuadro(codigo_cuadro)
    padres: dict[str, str | None] = {}
    k = 0  # próxima línea esperada
    ultima: Linea | None = None
    for i in range(i_enc + 1, len(filas)):
        fila = filas[i]
        etiquetas = [texto(v) for v in fila[:primera] if texto(v)]
        original = etiquetas[-1] if etiquetas else ""
        con_numeros = any(es_numero(fila[c]) for c in periodos if c < len(fila))
        if not original:
            # Una fila sin etiqueta y solo con ceros no tiene dato (PII, boletín 96, fila 79).
            if any(
                es_numero(fila[c]) and fila[c] != 0 for c in periodos if c < len(fila)
            ):
                cuadro.rechazos.append(Rechazo(source_file, i + 1, "FILA_SIN_ETIQUETA",
                                               f"{codigo_cuadro}: fila con valores y sin etiqueta",
                                               {"valores": [str(v) for v in fila if v is not None]},
                                               codigo_cuadro))  # fmt: skip
            continue
        sector = _sector(original) if ultima and ultima.sectores else None
        if sector:
            codigo = f"{ultima.codigo}.{sector[0]}"
            etiqueta, padre, signo, cuadra = sector[1], ultima.codigo, 1, True
        elif k < len(lineas) and coincide(
            original, lineas[k].fuente or lineas[k].etiqueta
        ):
            ultima = lineas[k]
            k += 1
            codigo, etiqueta = ultima.codigo, ultima.etiqueta
            padre, signo, cuadra = ultima.padre, ultima.signo, ultima.cuadra
        elif not con_numeros:
            continue  # notas al pie, fuente
        else:
            esperada = lineas[k].etiqueta if k < len(lineas) else "(fin del cuadro)"
            raise ValueError(f"{codigo_cuadro}: fila {i + 1} trae {original!r}; "
                             f"se esperaba {esperada!r}")  # fmt: skip
        if codigo in padres:
            raise ValueError(
                f"{codigo_cuadro}: código repetido {codigo} (fila {i + 1})"
            )
        padres[codigo] = padre
        _, notas = separar_notas(original)
        etiqueta_original = etiqueta + (f" {notas}" if notas else "")
        cuadro.rubros.append(Rubro(codigo, etiqueta, etiqueta_original, 0, padre,
                                   len(cuadro.rubros) + 1, signo, notas, cuadra))  # fmt: skip
        for c, (fecha, periodicidad) in periodos.items():
            v = fila[c] if c < len(fila) else None
            if es_numero(v):
                cuadro.valores.append(Valor(codigo, fecha, periodicidad, float(v)))
            elif texto(v).lower() not in SIN_DATO:
                cuadro.rechazos.append(Rechazo(source_file, i + 1, "VALOR_NO_NUMERICO",
                                               f"{codigo_cuadro} {codigo} {fecha}: {v!r}",
                                               {"etiqueta": etiqueta, "valor": str(v)},
                                               codigo_cuadro))  # fmt: skip
    if k < len(lineas):
        raise ValueError(f"{codigo_cuadro}: falta la línea {lineas[k].etiqueta!r}")
    faltan = {p for p in padres.values() if p and p not in padres}
    if faltan:
        raise ValueError(f"{codigo_cuadro}: padres no declarados {sorted(faltan)}")

    def nivel(codigo: str) -> int:
        n, p = 0, padres[codigo]
        while p:
            n, p = n + 1, padres[p]
        return n

    cuadro.rubros = [
        Rubro(
            r.codigo,
            r.etiqueta,
            r.etiqueta_original,
            nivel(r.codigo),
            r.codigo_padre,
            r.orden,
            r.signo,
            r.notas_pie,
            r.cuadra_con_hijos,
        )  # fmt: skip
        for r in cuadro.rubros
    ]
    return cuadro
