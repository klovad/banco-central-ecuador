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

## Para el modelo

- Cuadros `BDP_NORMALIZADA` (flujo), `PII` (saldo) y `BIENES` (flujo) en `fact_cuadro_periodo`,
  con periodicidad `TRIMESTRAL` y `ANUAL`.
- Identidad: cuenta corriente + cuenta de capital − cuenta financiera + errores y omisiones = 0.
- La línea de remesas del ingreso secundario se concilia contra hogares desde 2025-T1 (`REM_X1`).
