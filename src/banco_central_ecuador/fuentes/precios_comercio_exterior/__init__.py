"""BCE: índices de precios de exportación, importación y términos de intercambio
(perfil: docs/fuentes/bce_precios_comercio_exterior.md)."""

from banco_central_ecuador.fuentes.indice_externo import FuenteIndiceExterno
from banco_central_ecuador.fuentes.precios_comercio_exterior import parser


class PreciosComercioExterior(FuenteIndiceExterno):
    nombre = "precios_comercio_exterior"
    dominio = "banco_central"
    descripcion = (
        "BCE índices de precios de comercio exterior y términos de intercambio"
    )
    url = (
        "https://contenido.bce.fin.ec/documentos/informacioneconomica/SectorExterno/"
        "IndicesPrecios/sh_indices_precios_ce_ti.xlsx"
    )
    leer = staticmethod(parser.leer)
