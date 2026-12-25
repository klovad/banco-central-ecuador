"""Fuente de este repositorio: el contrato común (nucleo_ecuador.fuente) con el refresco de
los cuadros del BCE por defecto."""

import psycopg
from nucleo_ecuador import fuente
from nucleo_ecuador.fuente import Archivo, Rechazo, ResultadoCarga

__all__ = ["Archivo", "Fuente", "Rechazo", "ResultadoCarga"]


class Fuente(fuente.Fuente):
    def refrescar(self, conn: psycopg.Connection) -> int:
        """Por defecto, el refresco de los cuadros (nucleo/cuadro_refresco.sql). Las fuentes
        con su propio `refresco.sql` lo redefinen."""
        from banco_central_ecuador.nucleo.cuadro import refrescar

        return refrescar(conn, self.nombre)
