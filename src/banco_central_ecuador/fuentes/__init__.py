"""Registro de fuentes. Agregar una fuente = crear `fuentes/<nombre>/` con una subclase
de `Fuente` y registrarla aquí. El orden de FUENTES es el orden de `actualizar`.

Las fuentes planificadas, con su prioridad, están en docs/fuentes_datos.md.
"""

from banco_central_ecuador.fuentes.balanza_comercial_paises import (
    BalanzaComercialPaises,
)
from banco_central_ecuador.fuentes.balanza_pagos import BalanzaPagos
from banco_central_ecuador.fuentes.base import Archivo, Fuente
from banco_central_ecuador.fuentes.deuda_externa import DeudaExterna
from banco_central_ecuador.fuentes.divisas_negociadas import DivisasNegociadas
from banco_central_ecuador.fuentes.inversion_directa import InversionDirecta
from banco_central_ecuador.fuentes.movimiento_deuda import MovimientoDeuda
from banco_central_ecuador.fuentes.precios_comercio_exterior import (
    PreciosComercioExterior,
)
from banco_central_ecuador.fuentes.reporte_monetario import ReporteMonetario
from banco_central_ecuador.fuentes.reservas import Reservas
from banco_central_ecuador.fuentes.tipo_cambio_real import TipoCambioReal

FUENTES: dict[str, type[Fuente]] = {
    Reservas.nombre: Reservas,
    ReporteMonetario.nombre: ReporteMonetario,
    BalanzaPagos.nombre: BalanzaPagos,
    DeudaExterna.nombre: DeudaExterna,
    MovimientoDeuda.nombre: MovimientoDeuda,
    InversionDirecta.nombre: InversionDirecta,
    TipoCambioReal.nombre: TipoCambioReal,
    PreciosComercioExterior.nombre: PreciosComercioExterior,
    DivisasNegociadas.nombre: DivisasNegociadas,
    BalanzaComercialPaises.nombre: BalanzaComercialPaises,
}

__all__ = ["Archivo", "Fuente", "FUENTES"]
