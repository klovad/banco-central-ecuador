"""BCE: índice de tipo de cambio real, base 2018 = 100 (perfil: docs/fuentes/bce_tipo_cambio_real.md)."""

from banco_central_ecuador.fuentes.indice_externo import FuenteIndiceExterno
from banco_central_ecuador.fuentes.tipo_cambio_real import parser


class TipoCambioReal(FuenteIndiceExterno):
    nombre = "tipo_cambio_real"
    dominio = "banco_central"
    descripcion = "BCE índice de tipo de cambio real efectivo y bilateral (2018 = 100)"
    url = (
        "https://contenido.bce.fin.ec/documentos/informacioneconomica/SectorExterno/"
        "IndicesTipoCambioReal-2018_100.xlsx"
    )
    leer = staticmethod(parser.leer)
