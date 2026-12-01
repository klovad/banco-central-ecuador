# Calidad de datos

Cada regla es una consulta en `meta_banco_central.regla_calidad` que devuelve las filas que
fallan. **ERROR** revierte la carga de la fuente (el esquema `banco_central` queda como
estaba); **WARN** publica y registra (contrato §5, G8).

## Reglas mínimas del contrato

Encabezado esperado, codificación sin U+FFFD, llaves resueltas (lo que no resuelve va a
`staging_banco_central.rechazo`), grano único y FK válidas: **ERROR**. Variación de filas
mayor a ±30% y frescura: **WARN**.

## Reglas propias

| Código | Regla | Severidad |
|---|---|---|
| `BCE_K1` | Grano único en cada hecho | ERROR |
| `BCE_R1` | Todo rubro leído existe en `dim_rubro` de su cuadro; uno nuevo va a cuarentena | ERROR |
| `BCE_P1` | Toda etiqueta de periodo se interpreta (`I-2016`, `2025 I`, `2025-I`, `2025-III (4)`, `2008 Enero`, `AAAA-MM`) | ERROR |
| `BCE_J1` | En cada periodo, los hijos suman al padre (±0,5 musd por redondeo) | WARN |
| `BCE_T1` | En los flujos, los cuatro trimestres suman el anual; en los saldos, el IV trimestre es igual al anual | WARN |
| `BDP_I1` | Cuenta corriente + cuenta de capital − cuenta financiera + errores y omisiones = 0 | WARN |
| `DEU_I1` | Deuda pública anual: saldo final = saldo inicial + desembolsos − amortizaciones + ajustes | WARN |
| `RI_C1` | Las reservas del panorama del BCE a fin de mes coinciden con `RESERVAS_MENSUAL` | WARN |
| `IED_C1` | La suma de ramas y la de países (solo `tipo = PAIS`) coinciden con la IED de la BdP | WARN |
| `ITI_C1` | ITI ≈ IPX / IPM × 100 (±0,5) | WARN |
| `REM_X1` | Solo desde 2025-T1: el crédito de remesas de la BdP coincide con la suma de los 3 meses del trimestre en `hogares.fact_remesas_mes` con `descr_tipo_transaccion = RECIBIDAS`; el débito, con `ENVIADAS`. Solo lectura sobre hogares | WARN |
| `GEO_P1` | El % de países reportados con estado distinto de `RESUELTA` (sin contar regiones) no sube entre corridas | WARN |
