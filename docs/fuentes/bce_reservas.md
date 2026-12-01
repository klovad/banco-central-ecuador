# BCE: reservas internacionales

- **Página:** `contenido.bce.fin.ec/reservas-internacionales-menu-tab/`.
- **Descarga:** directa. Muestra en `data/raw/reservas/2026-11-30/`.

## `ReservasInternacionales.xlsx` (serie vigente)

- 5 hojas: `Carátula`, `Indice`, `Anual 1927-1999`, `Anual 2000-2025`, `Mensual ene 2000-oct 2026`.
- **Mensual:** formato ancho. Fila 1 = años (2000…2026, una celda por año), fila 2 =
  `Ene…Dic`, una columna por mes hasta 2026-10. Unas 11 filas de rubros (`1. Posición neta
  en divisas`, `1.1 Caja en divisas`…), con la jerarquía en el prefijo numérico. **La
  etiqueta no siempre está en la columna A.** Millones de USD.
- **Anual 1927–1999:** una fila por año; columnas `RESERVA MONETARIA INTERNACIONAL`, activos
  (oro monetario, posición en el tramo de reserva, numerario y depósitos, convenios…).
  Las celdas sin dato traen `-` (texto), no vacío.
- Notas al pie al final (`(1) De conformidad al artículo…`).

## `RI.xlsx` (histórico)

- Hoja `RMI y RILD`: **mensual**, no diaria, de 1990-01-31 a 2014-08-31 (296 filas con fecha).
  `RMI` (reserva monetaria internacional) hasta 1999-12 y `RILD` (reserva internacional de
  libre disponibilidad) desde 2000: las dos columnas **no se solapan**.
- Encabezado repartido en 5 filas. Hay otras hojas de gráfico y una hoja `explicación` con
  texto mensual 2007–2016 que no se carga.
- El archivo parece no actualizarse después de 2014: la serie vigente es la de
  `ReservasInternacionales.xlsx`.

## Implementación (2026-11-30)

- Fuente `reservas` (`src/banco_central_ecuador/fuentes/reservas/`), migración `sql/03_reservas.sql`.
- Cuadro `RESERVAS_INTERNACIONALES`: hojas mensual y anual 2000-…, rubros `1`, `1.1`–`1.3`,
  `2`–`6` y el total `RI`. Las hojas se buscan por prefijo (`Mensual`, `Anual 2000`) porque
  el nombre cambia cada mes.
- Cuadro `RESERVA_MONETARIA_HISTORICA`: hoja 1927–1999 (RMI neta, activos `A.*`, pasivos
  `P.*` con signo −1) y la RMI mensual 1990–1999 de `RI.xlsx`. Queda en staging hasta que
  `ref.dim_fecha` cubra esos años (BC6).
- La RILD de `RI.xlsx` no se carga (BC7): coincide con el total RI en los 176 meses.
- **`Last-Modified`:** `ReservasInternacionales.xlsx` = 2026-11-05; `RI.xlsx` cambia de
  fecha aunque su contenido no cambie. La descarga compara el sha256 con el corte anterior
  y descarta la copia si es idéntica.
- Celdas vacías (ALADI desde 2021, SUCRE fuera de 2013–2020) no generan fila: en
  `vw_reservas_mes` salen NULL.
- No hay una serie diaria pública en estos archivos ⚠️.
