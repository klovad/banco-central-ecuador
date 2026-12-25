"""Utilidades de las fuentes de este repositorio.

Lo común a todos los repositorios viene del paquete `nucleo_ecuador`; aquí queda lo propio:
los lectores de cuadros del BCE (cuadro, estructura, largo, indice, html_tabla).
"""

from nucleo_ecuador import descarga, refresco
from nucleo_ecuador.meta import Meta

from banco_central_ecuador.config.settings import DOMINIO

meta = Meta(DOMINIO)

__all__ = ["descarga", "meta", "refresco"]
