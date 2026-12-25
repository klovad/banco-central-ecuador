"""Línea de comandos: `uv run banco-central-ecuador <etapa>` (etapas en nucleo_ecuador.cli)."""

import sys

from nucleo_ecuador.cli import crear_main

from banco_central_ecuador.config.settings import DOMINIO
from banco_central_ecuador.fuentes import FUENTES

main = crear_main(DOMINIO, FUENTES)

if __name__ == "__main__":
    sys.exit(main())
