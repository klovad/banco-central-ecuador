# BCE: deuda externa

- **Páginas:** `contenido.bce.fin.ec/deuda-externa-total/`, `/movimiento-de-la-deuda-externa-publica/`,
  `/movimiento-de-la-deuda-externa-privada/`, `/serie-historica-deuda-externa/` (1938–1961).
- Muestra en `data/raw/deuda_externa/2026-11-30/`.

## `DeudaExternaTotalMensual.xlsx`

- Mensual, **2008-01 a 2026-09**. Columnas: deuda externa pública, privada y total (millones
  de USD), % del PIB de cada una y variaciones.
- El periodo va como `2008 Enero` en el primer mes del año y luego solo `Febrero`, `Marzo`…
- **"Porcentaje" que no es porcentaje:** "DEUDA PÚBLICA % PIB" trae 0,17 (fracción). Las
  columnas de % del PIB y de variación no se cargan (derivadas).
- Hay una versión anual (`DeudaExternaTotalAnual.xlsx`), no perfilada.

## `DeudaExternaPublica.xlsx`

- Encabezado en 3 filas: concepto (`SALDO INICIAL`, `DESEMBOLSOS`, `AMORTIZACIONES`,
  `INTERESES`, `Ajustes`, `SALDO FINAL`, atrasos de intereses, % del PIB), subconcepto
  (efectivos, refinanciados, capitalización de intereses…) y letras de fórmula (`a`, `b`,
  `f=b+c+d+e`).
- **Dos bloques en la misma hoja:** anual 1996–2025 y luego mensual desde `2000 Enero`
  hasta 2026-09.
- En el bloque mensual, `SALDO INICIAL` es el del **año** y se repite en todos los meses: no
  es el saldo al inicio de cada mes.
- Millones de USD.

## Implementación (2026-12-02)

- Fuente `deuda_externa` (`src/banco_central_ecuador/fuentes/deuda_externa/`), lector
  `nucleo/largo.py` y migración `sql/07_deuda_externa.sql`. Cada corte va a
  `data/raw/deuda_externa/<Last-Modified>/` (el de esta carga: 2026-11-19).
- `DEUDA_EXTERNA_TOTAL`: códigos `PUB`, `PRIV`, `TOTAL`. `DEUDA_EXTERNA_PUBLICA`: códigos =
  letras de fórmula (`a` … `p`); las columnas se verifican por esa letra. Los flujos
  mensuales son **acumulados en el año** (BC11).
- Hallazgos: la deuda pública del archivo total es el saldo final **más** los atrasos de
  intereses (`p`); el saldo inicial no empalma con el final del año anterior en 2019
  (+1.944 musd) y 2021 (−557 musd).

## Deuda privada (2026-12-12)

- `DeudaExternaPrivada.xlsx` (página `/movimiento-de-la-deuda-externa-privada/`) →
  `DEUDA_EXTERNA_PRIVADA` (migración `sql/12`): mismo formato que la pública, anual desde
  2007 y mensual desde 2008-01, con flujos acumulados en el año (BC11). Códigos `a` … `m`,
  con amortizaciones e intereses "no registrados"; fórmula de la fuente m = a + d − h + l.
- Hallazgos: cuadra en todos los periodos, el anual es igual a diciembre, el saldo final
  coincide con la deuda privada de la deuda total (`DEU_C2`) y el saldo inicial empalma con
  el final del año anterior en todos los años (`DEU_I3`).

## Para el modelo

- Cuadros `DEUDA_EXTERNA_TOTAL` (saldo) y `DEUDA_EXTERNA_PUBLICA` (saldo y flujos por
  rubro) en `fact_cuadro_periodo`.
- Regla: saldo final = saldo inicial + desembolsos − amortizaciones + ajustes, en el anual.
