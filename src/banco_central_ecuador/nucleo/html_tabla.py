"""Lectura de tablas de páginas HTML del BCE (exportadas desde Excel o generadas con R)."""

from __future__ import annotations

import html
import re
from html.parser import HTMLParser

_RE_CHARSET = re.compile(rb"""charset=["']?([\w-]+)""", re.I)


def decodificar(raw: bytes) -> str:
    """Texto de la página con el charset que declara (windows-1252 en las exportadas de
    Excel); utf-8 si no declara ninguno."""
    m = _RE_CHARSET.search(raw[:4000])
    return raw.decode(m.group(1).decode() if m else "utf-8", errors="strict")


class _Filas(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.filas: list[list[str]] = []
        self._fila: list[str] | None = None
        self._celda: list[str] | None = None
        self._ignorar = 0

    def handle_starttag(self, tag, attrs):
        if tag in ("script", "style"):
            self._ignorar += 1
        elif tag == "tr":
            self._fila = []
        elif tag in ("td", "th") and self._fila is not None:
            self._celda = []

    def handle_endtag(self, tag):
        if tag in ("script", "style"):
            self._ignorar -= 1
        elif tag in ("td", "th") and self._fila is not None and self._celda is not None:
            self._fila.append(" ".join("".join(self._celda).split()))
            self._celda = None
        elif tag == "tr" and self._fila is not None:
            self.filas.append(self._fila)
            self._fila = None

    def handle_data(self, data):
        if self._celda is not None and not self._ignorar:
            self._celda.append(data)


def filas(texto: str) -> list[list[str]]:
    """Celdas de texto de cada <tr> de la página (todas las tablas, en orden)."""
    p = _Filas()
    p.feed(texto)
    return [[html.unescape(c) for c in f] for f in p.filas]
