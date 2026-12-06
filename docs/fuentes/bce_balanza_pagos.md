# BCE: balanza de pagos (MBP6)

- **Página:** `contenido.bce.fin.ec/boletin-de-resultados-de-balanza-de-pagos-indice/`
  (boletines 71 a 96). Cada boletín tiene un `indice.htm` con 11 archivos `.xlsx`.
- **Boletín 96** (último al perfilar): `documentos/Estadisticas/SectorExterno/BalanzaPagos/boletin96/`.
  Muestra en `data/raw/balanza_pagos/boletin96/`.

| Archivo | Contenido | Perfilado |
|---|---|---|
| `1_BP_Normalizada.xlsx` | Balanza de pagos normalizada: cuenta corriente, bienes y servicios, ingreso primario y secundario, cuenta de capital, cuenta financiera, errores y omisiones. 153 filas | Sí |
| `2_Financiamiento_Excepcional.xlsx` | Financiamiento excepcional | No |
| `3_Posicion_Inversion_internacional.xlsx` | PII: inversión directa, de cartera, otra inversión, activos de reserva. 73 filas | Sí |
| `4_Bienes.xlsx` | Exportaciones e importaciones: petroleras (crudo, derivados) y no petroleras por producto (camarón, banano, cacao, enlatados…). 53 filas | Sí |
| `5_Servicios.xlsx`, `6_Ingreso_primario.xlsx`, `7_Ingreso_secundario.xlsx` | Detalle de cada cuenta. El ingreso secundario incluye la línea de remesas | No |
| `8_ID.xlsx`, `8_1_ID_Rama.xlsx`, `8_2_ID_Pais.xlsx` | Inversión directa (ver `bce_inversion_directa.md`) | — |
| `9_Movimiento_Deuda.xlsx` | Movimiento de la deuda externa por instrumento | No |

## Formato

- Una fila por rubro y una columna por periodo, **2016 a 2026-II**.
- **Etiquetas de periodo distintas en cada archivo:** `I-2016` en la BdP normalizada,
  `2025 I` en la PII, `2025-I` en bienes. En la BdP normalizada el año va **intercalado**
  después de sus cuatro trimestres (`I-2016, II-2016, III-2016, IV-2016, 2016`); en la PII y
  en bienes, los años van primero (`Años`) y los trimestres después (`Trimestres`).
- La jerarquía va en la **sangría** del texto (espacios al inicio) y en MAYÚSCULAS para los
  totales.
- Notas al pie pegadas a las etiquetas (`BIENES (2) (3)`, `Petroleras (2)`) y como filas al
  final (`(1) Datos provisionales`, `(2) Incluye bienes adquiridos…`, `Fuente: …`).
- Millones de USD. En la PII hay filas de activos en 0 en todos los años (inversión directa
  en el exterior).
- **Revisiones:** cada boletín revisa trimestres anteriores.

## Implementación (2026-12-01)

- Fuente `balanza_pagos` (`src/banco_central_ecuador/fuentes/balanza_pagos/`), lector
  `nucleo/estructura.py` y migración `sql/06_balanza_pagos.sql`.
- Descubre el último boletín en la página índice (`boletin<NN>`) y baja `1_BP_Normalizada`,
  `3_Posicion_Inversion_internacional` y `4_Bienes` a `data/raw/balanza_pagos/boletin<NN>/`.
  `numero_publicacion` = "Boletín NN"; fecha de publicación = `Last-Modified`.
- La nota "(1) Datos provisionales" no marca qué periodos lo son: `estado_cifra` queda con
  el valor por defecto y no se infiere.
- El árbol de cada cuadro está declarado en el parser (BC10). Primera carga: 145 rubros en
  la BdP normalizada, 66 en la PII y 45 en bienes; 13.034 valores.
- Hallazgos: todas las identidades se cumplen; en bienes, las importaciones superan a
  SENAE + ajustes en 0 a 175 musd y los bienes de consumo a no duraderos + duraderos en
  todos los periodos (componentes no publicados). Las remesas de la BdP coinciden con
  `hogares.fact_remesas_mes`. Los activos de reserva de la PII no coinciden con la RI de
  `reservas` (conceptos distintos).

## Detalle de cuentas (2026-12-06)

- Se agregaron `5_Servicios`, `6_Ingreso_primario`, `7_Ingreso_secundario` y
  `2_Financiamiento_Excepcional` (cuadros `SERVICIOS`, `INGRESO_PRIMARIO`,
  `INGRESO_SECUNDARIO`, `FINANCIAMIENTO_EXCEPCIONAL`; migración `sql/11`). 12.896 valores.
- Servicios e ingreso primario publican cada concepto como saldo seguido de "Crédito" y
  "Débito": se arman tres árboles (saldo, `.CR`, `.DB`) y `BDP_S1` verifica saldo = crédito
  − débito. En ingreso secundario los componentes cuelgan del crédito o del débito.
- Encabezados: en servicios e ingreso primario el año va sobre sus trimestres y la columna
  anual sigue al IV trimestre; en ingreso secundario los años están en una fila y los
  trimestres en la siguiente. El lector combina las filas de encabezado.
- Hallazgos: los totales coinciden con la BdP normalizada (`BDP_C2`). En servicios, la fila
  de transportes difiere de la suma de sus modos en hasta 1,5 musd y el total de servicios
  cuadra con los modos: ninguno de los dos se marca como suma. En financiamiento
  excepcional, 2020-III no cuadra por 1,01 musd y el anual de 2020 reparte unos 188 musd
  distinto que los trimestres entre amortizaciones e intereses (avisos `BCE_J1`,
  `BCE_T2`).
- `9_Movimiento_Deuda.xlsx` queda fuera: una hoja por periodo, en miles de USD, con detalle
  por bono cuyos nombres cambian entre periodos. Pide una fuente propia.

## Para el modelo

- Cuadros `BDP_NORMALIZADA` (flujo), `PII` (saldo) y `BIENES` (flujo) en `fact_cuadro_periodo`,
  con periodicidad `TRIMESTRAL` y `ANUAL`.
- Identidad: cuenta corriente + cuenta de capital − cuenta financiera + errores y omisiones = 0.
- La línea de remesas del ingreso secundario se concilia contra hogares desde 2025-T1 (`REM_X1`).
