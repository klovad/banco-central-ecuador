# BCE: movimiento de la deuda externa pública por instrumento

- **Archivo:** `9_Movimiento_Deuda.xlsx` del boletín de balanza de pagos
  (`documentos/Estadisticas/SectorExterno/BalanzaPagos/boletin<NN>/`). Muestra en
  `data/raw/balanza_pagos/boletin96/`.
- **Una hoja por periodo:** `2016An` … `2025An` (años) y `2016.I` … `2026.II` (trimestres),
  más una hoja índice. **Miles de USD.**

## Formato

- Encabezado en las filas 10 a 12: saldo inicial (con su fecha), desembolsos, amortizaciones,
  costos financieros (intereses y comisiones), ajustes, saldo final (con su fecha), atrasos
  acumulados, saldo más atrasos y atrasos del periodo: 25 columnas.
- **Cinco variantes de encabezado** entre 2016 y 2026. En cinco columnas cambia el concepto:
  la 4 pasa de "Bienes y servicios" a "Refinanciados" (2020-III); la 5 es "Capitaliz.
  intereses", "Descuento" (trimestres hasta 2020-II) o "Capitalización de intereses"; la 10
  pasa de "Condonac. del período" a "Refinanciadas y condonadas"; la 14 de "Recursos propios"
  a "Intereses refinanciados"; la 17 de "Condonac. del período" a "Condonación".
- Filas por sección (INVERSION DE CARTERA, CREDITOS COMERCIALES, PRESTAMOS): instrumentos o
  deudores (bonos, PETROECUADOR, FMI, BEDE, municipios, bancos públicos…), cerrados por un
  subtotal de sector (Gobierno, Autoridades Monetarias, Bancos, Otros sectores) que trae las
  25 columnas llenas, y un total por sección (`I. TOTAL …`) y general (`TOTAL I+II+III`).
- Los instrumentos cambian entre periodos (bonos emitidos y cancelados en 2016–2019).

## Implementación (2026-12-16)

- Fuente `movimiento_deuda` (`src/banco_central_ecuador/fuentes/movimiento_deuda/`),
  migración `sql/13_movimiento_deuda.sql`: `dim_instrumento_deuda`, `dim_concepto_deuda`,
  `fact_deuda_instrumento` (millones de USD) y `vw_deuda_instrumento` (BC15).
- Primera carga: 33.188 valores, 56 instrumentos, 6 subtotales, 30 conceptos, 2016-I a
  2026-II.
- Hallazgos:
  - Todos los subtotales y totales cuadran (`MDE_J1`), salvo el total de cartera de 2018
    (anual) en saldo más atrasos: 3.000 millones menos que la suma de sus bonos.
  - El saldo final de la hoja anual difiere del de la hoja del IV trimestre en 2021
    (−2,9 musd), 2024 (−0,8) y 2025 (+2.284, en préstamos) (`MDE_T1`).
  - El total **no** es la deuda externa pública de `DeudaExternaPublica.xlsx`: en 2026-II
    son 67.223 frente a 52.534 musd. El movimiento abarca más deudores; no hay regla que los
    compare.
