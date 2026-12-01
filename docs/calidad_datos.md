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

Además, la fuente `reservas` compara la RILD de `RI.xlsx` con el total RI y deja un aviso
si difieren (BC7).

**Primera carga (2026-11-30):** todas en 0, salvo `BCE_F1` con 2 grupos esperados
(histórico anual 1927–1999 y mensual 1990–1999). La historia en staging también cuadra:
RMI = activos − pasivos en los 73 años con ambos datos.

## Reglas pendientes (con su fuente)

| Código | Regla | Severidad |
|---|---|---|
| `BDP_I1` | Cuenta corriente + cuenta de capital − cuenta financiera + errores y omisiones = 0 | WARN |
| `DEU_I1` | Deuda pública anual: saldo final = saldo inicial + desembolsos − amortizaciones + ajustes | WARN |
| `RI_C1` | Las reservas del panorama del BCE a fin de mes coinciden con `RESERVAS_INTERNACIONALES` | WARN |
| `IED_C1` | La suma de ramas y la de países (solo `tipo = PAIS`) coinciden con la IED de la BdP | WARN |
| `ITI_C1` | ITI ≈ IPX / IPM × 100 (±0,5) | WARN |
| `REM_X1` | Solo desde 2025-T1: el crédito de remesas de la BdP coincide con la suma de los 3 meses del trimestre en `hogares.fact_remesas_mes` con `descr_tipo_transaccion = RECIBIDAS`; el débito, con `ENVIADAS`. Solo lectura sobre hogares | WARN |
| `GEO_P1` | El % de países reportados con estado distinto de `RESUELTA` (sin contar regiones) no sube entre corridas | WARN |
