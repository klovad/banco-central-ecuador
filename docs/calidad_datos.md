# Calidad de datos

Cada regla es una consulta en `meta_banco_central.regla_calidad` que devuelve las filas que
fallan. **ERROR** revierte la carga de la fuente (el esquema `banco_central` queda como
estaba); **WARN** publica y registra (contrato §5, G8).

## Reglas mínimas del contrato

| Regla | Cómo se cumple |
|---|---|
| Encabezado esperado | El parser falla (la fuente queda en error y no se publica) si la hoja no tiene la fila de años, los rubros esperados (`1` … `RI`) o las columnas de la hoja 1927–1999 |
| Codificación sin U+FFFD | El lector de cuadros falla si una etiqueta trae U+FFFD |
| Llaves resueltas | Etiqueta sin código o rubro duplicado → `staging_banco_central.rechazo` (`RUBRO_SIN_CODIGO`, `RUBRO_DUPLICADO`) |
| Valores de dominio | Texto en una celda numérica que no es "sin dato" (`-`, vacío) → rechazo `VALOR_NO_NUMERICO` |
| Grano único, FK válidas | Llaves primarias y foráneas de las tablas |

## Reglas implementadas

| Código | Regla | Severidad | Migración |
|---|---|---|---|
| `BCE_J1` | En cada periodo, los componentes (con su signo) suman al rubro padre, ±0,5 musd | WARN | `02` |
| `BCE_T1` | Saldos: el anual es igual a diciembre (o al IV trimestre), ±0,5 musd | WARN | `02` |
| `BCE_T2` | Flujos: los cuatro trimestres suman el anual, ±0,5 musd | WARN | `02` |
| `BCE_F1` | Valores de staging sin fecha en `ref.dim_fecha` (historia anterior a 2000, BC6) | WARN | `02` |
| `BCE_F2` | Todo valor de staging con fecha válida llegó a `fact_cuadro_periodo` | ERROR | `02` |
| `BCE_F3` | Todo cuadro de staging está en `dim_cuadro` | ERROR | `02` |
| `RES_F1` | Frescura: el último mes de reservas tiene menos de 75 días | WARN | `03` |
| `RES_K1` | Cada mes publicado de reservas tiene el total RI | ERROR | `03` |
| `RI_C1` | Las reservas del panorama del BCE coinciden con el total de `RESERVAS_INTERNACIONALES`, ±0,5 musd | WARN | `04` |
| `RM_F1` | Frescura: el último mes del reporte monetario tiene menos de 75 días | WARN | `04` |
| `RM_K1` | Cada mes de los panoramas tiene sus tres grandes rubros (I, II, III) | ERROR | `04` |
| `RM_I1` | Panoramas: I + II = III en cada mes, ±1 musd | WARN | `05` |
| `BDP_K1` | Cada periodo de la BdP normalizada tiene CC, CK, CF y EO | ERROR | `06` |
| `BDP_I1` | Cuenta corriente + cuenta de capital − cuenta financiera + errores y omisiones = 0, ±1 musd | WARN | `06` |
| `BDP_I2` | Bienes + servicios = bienes y servicios, ±0,5 musd | WARN | `06` |
| `BDP_C1` | Exportaciones, importaciones y saldo del cuadro de bienes = los de la BdP normalizada, ±0,5 musd | WARN | `06` |
| `BDP_F1` | Frescura: el último trimestre de la BdP tiene menos de 200 días | WARN | `06` |
| `DEU_K1` | Cada mes de la deuda total tiene pública, privada y total; cada periodo de la deuda pública, su saldo final | ERROR | `07` |
| `DEU_I2` | Deuda pública: saldo inicial del año = saldo final del año anterior, ±0,5 musd | WARN | `07` |
| `DEU_C1` | Deuda pública de la deuda total = saldo final más atrasos de intereses (`p`) del movimiento, ±0,5 musd | WARN | `07` |
| `DEU_C2` | Deuda privada de la deuda total = saldo final (`m`) del movimiento de la deuda privada, ±0,5 musd | WARN | `12` |
| `DEU_I3` | Deuda privada: saldo inicial del año = saldo final del año anterior, ±0,5 musd | WARN | `12` |
| `DEU_F1` | Frescura: el último mes de la deuda externa total tiene menos de 100 días | WARN | `07` |
| `IDX_F1` | Valores de índices en staging sin fecha en `ref.dim_fecha` (1990–1999, BC6) | WARN | `08` |
| `IDX_F2` | Todo valor de índice en staging con fecha válida llegó a `fact_indice_externo` | ERROR | `08` |
| `IDX_K1` | Cada mes de precios tiene IPX, IPM e ITI, y cada mes del ITCER tiene el efectivo | ERROR | `08` |
| `ITI_C1` | ITI = IPX / IPM × 100, ±0,5 puntos | WARN | `08` |
| `IDX_F3` | Frescura: el último mes de cada índice externo tiene menos de 100 días | WARN | `08` |
| `BDP_S1` | Detalle de la BdP: saldo = crédito − débito en cada concepto, ±0,5 musd | WARN | `11` |
| `BDP_C2` | Totales de servicios, ingreso primario y secundario = BdP normalizada, ±0,5 musd | WARN | `11` |
| `MDE_K1` | Cada periodo del movimiento de la deuda tiene el total I + II + III con saldo final | ERROR | `13` |
| `MDE_J1` | Movimiento de la deuda: subtotales, totales de sección y total cuadran con sus miembros, ±0,002 musd | WARN | `13` |
| `MDE_T1` | Movimiento de la deuda: saldo final anual = el del IV trimestre, por sección, ±0,5 musd | WARN | `13` |
| `DIV_K1` | Cada periodo de divisas tiene el TOTAL de compras y de ventas | ERROR | `14` |
| `DIV_J1` | Divisas: la suma de las monedas en USD es el TOTAL, ±10 USD | WARN | `14` |
| `DIV_T1` | Divisas: meses → trimestre y trimestres → año, ±1.000 USD | WARN | `14` |
| `DIV_F1` | Frescura de divisas: último mes con menos de 100 días | WARN | `14` |
| `COM_J1` | Comercio por países: petroleras + no petroleras = total, ±0,5 musd | WARN | `15` |
| `COM_C1` | Comercio por países: total a fin de trimestre = mercancías SENAE de BIENES, ±1 musd | WARN | `15` |
| `COM_F1` | Frescura del comercio por países: último corte con menos de 120 días | WARN | `15` |
| `GEO_P1` | Todo país reportado (tipo PAIS) está resuelto contra `ref.dim_pais` | WARN | `09` |
| `IED_K1` | Cada periodo de la inversión directa tiene el TOTAL por rama y por país | ERROR | `10` |
| `IED_J1` | Cada agrupación (región, TOTAL) es la suma de sus miembros, y el TOTAL por rama la de las 9 ramas, ±0,5 musd | WARN | `10` |
| `IED_T2` | Los cuatro trimestres suman el año, ±0,5 musd | WARN | `10` |
| `IED_C1` | TOTAL por rama = TOTAL por país = inversión directa (pasivos) de la BdP normalizada, ±0,5 musd | WARN | `10` |
| `IED_F1` | Frescura: el último trimestre de inversión directa tiene menos de 200 días | WARN | `10` |
| `IED_R1` | Toda rama del BCE tiene correspondencia en `puente_rama_bce_ciiu` | WARN | `10`, `17` |
| `REM_X1` | Desde 2025-T1, en trimestres completos: remesas de trabajadores de la BdP (crédito y débito) = suma de los 3 meses en `hogares.fact_remesas_mes` (`tipo_transaccion` RECIBIDAS y ENVIADAS), ±0,5 musd. Solo lectura sobre hogares | WARN | `06` |

Además, la fuente `reservas` compara la RILD de `RI.xlsx` con el total RI y deja un aviso
si difieren (BC7).

**Primera carga (2026-11-30):** todas en 0, salvo `BCE_F1` con 2 grupos esperados
(histórico anual 1927–1999 y mensual 1990–1999). La historia en staging también cuadra:
RMI = activos − pasivos en los 73 años con ambos datos. En el reporte monetario, `BCE_J1`
encontró 250 meses en que `c.1` de IMS3 no cuadraba: la fuente no publica su fórmula y se
resolvió con la regla explícita BC9. Las reservas del panorama del BCE coinciden con las de
la fuente `reservas` en todos los meses (`RI_C1`).

**Balanza de pagos (2026-12-01):** todas en 0. Las sumas de los tres cuadros cuadran en
todos los periodos (`BCE_J1`), salvo dos rubros de BIENES marcados como que no cuadran
(BC10); los trimestres suman el año (`BCE_T2`) y la PII anual es igual al IV trimestre
(`BCE_T1`). Las remesas coinciden al centavo con hogares en los 4 trimestres completos que
hay (2025-III a 2026-II). Se probó comparar los activos de reserva de la PII con la RI de
`reservas` y **no es una identidad**: difieren de −645 a +11 musd según el trimestre (MBP6
frente a la definición monetaria del BCE), así que no quedó como regla.

**Deuda externa (2026-12-02):** la identidad del movimiento (saldo final = saldo inicial +
desembolsos − amortizaciones + ajustes) se cumple en todos los periodos y la revisa
`BCE_J1`, porque es el árbol del cuadro (la regla `DEU_I1` planificada no hizo falta). El
anual es igual a diciembre (`BCE_T1`). La deuda pública del archivo total incluye los
atrasos de intereses: coincide al centavo con `p`, no con el saldo final `n`. `DEU_I2`
encuentra dos quiebres de la fuente: el saldo inicial de 2019 supera en 1.944 musd al final
de 2018, y el de 2021 es 557 musd menor que el final de 2020. Quedan como avisos.

**Índices externos (2026-12-02):** todas en 0, salvo `IDX_F1` con la historia de 1990–1999
esperada. ITI = IPX / IPM × 100 en todos los meses.

**Historia anterior a 2000 e inversión directa (2026-12-02):** con `ref.dim_fecha` desde
1927, `BCE_F1` e `IDX_F1` quedaron en 0. `BCE_T1` encontró 5 años (1990, 1993, 1997, 1998 y
1999) en que la RMI anual de `ReservasInternacionales.xlsx` difiere de diciembre en `RI.xlsx`
entre 0,5 y 1,6 musd: son dos archivos del BCE y queda como aviso. La inversión directa
cuadra en todos los niveles y coincide con la BdP (`IED_C1`); todos sus países y ramas se
resuelven contra `ref` (`GEO_P1`, `IED_R1` en 0).

**Detalle de la BdP (2026-12-06):** `BDP_S1` y `BDP_C2` en 0. Quedan como avisos
conocidos del financiamiento excepcional: `BCE_J1` (2 filas, 2020-III) y `BCE_T2` (20 filas:
el anual de 2020 reparte distinto entre amortizaciones e intereses, y la acumulación de
atrasos de 2017 y 2018 difiere de la suma de trimestres).

**Movimiento de la deuda (2026-12-16):** `MDE_J1` encuentra una diferencia (total de
cartera 2018, saldo más atrasos: 3.000 millones) y `MDE_T1` ocho (2021, 2024 y 2025; en
2025 la hoja anual tiene 2.284 musd más en préstamos que la del IV trimestre). Son de la
fuente y quedan como avisos. Se probó comparar el total con la deuda pública de
`DeudaExternaPublica.xlsx` y no es una identidad (67.223 frente a 52.534 musd en 2026-II).

**Fuentes HTML (2026-12-16):** `DIV_J1`, `COM_J1`, `COM_C1` y `GEO_P1` en 0. `DIV_T1`
marca 13 diferencias entre meses, trimestres y años de divisas (revisiones entre
publicaciones; la mayor, 0,5 %).

## Reglas pendientes (con su fuente)

| Código | Regla | Severidad |
|---|---|---|
