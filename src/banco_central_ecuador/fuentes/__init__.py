"""Registro de fuentes. Agregar una fuente = crear `fuentes/<nombre>/` con una subclase
de `Fuente` y registrarla aquí. El orden de FUENTES es el orden de `actualizar`.

Las fuentes planificadas, con su prioridad, están en docs/fuentes_datos.md.
"""

from banco_central_ecuador.fuentes.base import Archivo, Fuente

FUENTES: dict[str, type[Fuente]] = {}

__all__ = ["Archivo", "Fuente", "FUENTES"]
