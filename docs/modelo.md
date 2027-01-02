# Modelo de datos: dominio Banco Central

**Estado:** dominio **aprobado** el 2026-11-30 (decisión global G14). Implementadas las
migraciones `sql/01` a `sql/16` (§7). BC-D2 y BC-D3 siguen abiertas con su propuesta
(`decisiones.md`); BC-D4 quedó resuelta con `puente_rama_bce_ciiu` (BC18).

Se basa en los perfiles reales de `docs/fuentes/` y cumple el contrato
(`../economia-ecuador-docs/contrato_integracion.md`).

## 1. Alcance

| Bloque | Fuentes | Tabla de consumo |
|---|---|---|
| El BCE como agente | Reservas internacionales (mensual 2000–oct-2026; histórica 1927–2014) | `fact_cuadro_periodo` |
| | Reporte monetario semanal: oferta monetaria, panorama del BCE, panorama monetario, panorama financiero | `fact_cuadro_periodo` |
| El país frente al resto del mundo | Balanza de pagos, posición de inversión internacional, bienes | `fact_cuadro_periodo` |
| | Deuda externa total y pública | `fact_cuadro_periodo` |
| | Inversión directa por rama y por país | `fact_inversion_directa_rama`, `fact_inversion_directa_pais` |
| | Tipo de cambio real, precios de comercio exterior | `fact_deuda_instrumento` | `fecha_id` × `periodicidad` × `instrumento_deuda_id` × `concepto_deuda_id` | `valor_musd` | Movimiento de la deuda externa pública por instrumento; miles de USD / 1.000; flujos del periodo (BC15) |
| `fact_divisas_negociadas` | `fecha_id` × `periodicidad` × `moneda_id` × `operacion` | `valor_moneda`, `valor_usd` | Compras y ventas de divisas del sistema financiero privado, en unidades (BC16) |
| `fact_comercio_pais` | `fecha_id` (corte) × `flujo` × `grupo` × `pais_reportado_id` | `fob_acum_musd` | Exportaciones por destino e importaciones por origen, FOB acumulado del año (BC17) |
| `fact_indice_externo` |

**Fuera de alcance (G14):** tasas de interés y sistema financiero (hojas IMS4–IMS7, IMS9,
IMS11–IMS14 del reporte monetario) → bancos; remesas parroquiales, IPC y salarios de la
IEM → hogares; cuentas nacionales → produccion.

## 2. Dimensiones

Comunes desde `ref` (solo lectura): `ref.dim_fecha`, `ref.dim_actividad`, `ref.dim_pais`
(pedido conjunto con hogares, con `ref.alias_pais`).

| Tabla | Grano | Contenido |
|---|---|---|
| `dim_cuadro` | cuadro publicado | `codigo_cuadro` (`RESERVAS_INTERNACIONALES`, `RESERVA_MONETARIA_HISTORICA`, `OFERTA_MONETARIA`, `PANORAMA_BCE`, `PANORAMA_MONETARIO`, `PANORAMA_FINANCIERO`, `BDP_NORMALIZADA`, `PII`, `BIENES`, `SERVICIOS`, `INGRESO_PRIMARIO`, `INGRESO_SECUNDARIO`, `FINANCIAMIENTO_EXCEPCIONAL`, `DEUDA_EXTERNA_TOTAL`, `DEUDA_EXTERNA_PUBLICA`, `DEUDA_EXTERNA_PRIVADA`), título literal, metodología (MBP6, MEMF), unidad publicada, frecuencia, `naturaleza` (`SALDO` o `FLUJO`) y archivo de origen |
| `dim_rubro` | cuadro × código de rubro | Etiqueta limpia y literal, código reconstruido del prefijo (`1.1`, `III`, `c.1.2`), `nivel`, `rubro_padre_id`, `orden`, `signo` (sale de la fórmula del padre), `notas_pie` (los `(2) (3)` separados de la etiqueta) y `cuadra_con_hijos` (false si el rubro no es la suma de sus componentes, como la base monetaria) |
| `dim_rama_bce` | rama literal | Las 9 ramas de la IED y TOTAL, con `rama_bce_norm`, la llave de `puente_rama_bce_ciiu` (una rama puede tener varias secciones CIIU; no se reparte, BC13) |
| `dim_pais_reportado` | nombre literal | Patrón G12: nombre tal cual, `tipo` (`PAIS`, `REGION`, `AGREGADO`) según la estructura del cuadro, `pais_id` (FK a `ref.dim_pais`) y `estado_resolucion` (`RESUELTA`, `PENDIENTE_REF` mientras `ref.dim_pais` no exista, `NO_RESUELTA` sin alias, `NO_APLICA` para regiones y agregados) |
| `dim_instrumento_deuda` | sección × agrupación × instrumento | Instrumentos y deudores del movimiento de la deuda, descubiertos en la carga, con `nivel` (`INSTRUMENTO`, `SUBTOTAL`, `TOTAL_SECCION`, `TOTAL`) (BC15) |
| `dim_concepto_deuda` | concepto | Las 25 columnas del movimiento de la deuda, con las variantes de encabezado como conceptos distintos (BC15) |
| `dim_moneda` | moneda | Código ISO 4217 de las divisas negociadas, más TOTAL (BC16) |
| `dim_indice_externo` | índice | `ITCER_EFECTIVO`, `ITCER_BILATERAL`, `IPX`, `IPM`, `ITI`, con su año base (ITCER 2018 = 100; IPX/IPM/ITI enero–diciembre 2024 = 100) |

## 3. Hechos

Todas llevan `source_file`, `fecha_carga`, `estado_cifra` (`provisional` cuando la fuente
marca "(1) Datos provisionales" o una nota sobre el periodo; si no, `definitiva`) y
`fecha_publicacion`. El trimestre usa el último día del trimestre; el año, el 31-dic.

| Tabla | Grano | Medidas | Notas |
|---|---|---|---|
| `fact_cuadro_periodo` | `fecha_id` × `rubro_id` × `periodicidad` (`MENSUAL`, `TRIMESTRAL`, `ANUAL`) | `valor_musd` | Un hecho para todos los reportes jerárquicos. Guarda **todas** las periodicidades que publica la fuente (la BdP trae trimestres y años) y la calidad verifica que cuadren. `numero_publicacion` = boletín (BdP: 96) o fecha del reporte semanal |
| `fact_inversion_directa_rama` | `fecha_id` × `periodicidad` × `rama_bce_id` | `flujo_neto_musd` | La fuente publica **miles** de USD: se divide entre 1.000 al cargar y se anota en el `COMMENT` |
| `fact_inversion_directa_pais` | `fecha_id` × `periodicidad` × `pais_reportado_id` | `flujo_neto_musd`, `agrupacion_id` | Igual. Mezcla países, regiones y agregados; `agrupacion_id` es la región inmediata, y `vw_inversion_directa_pais.es_hoja` marca las filas que se pueden sumar sin contar dos veces (BC13) |
| `fact_indice_externo` | `fecha_id` × `indice_externo_id` × `pais_reportado_id` × `periodicidad` (`MENSUAL`, `ANUAL`) | `valor_indice` | El ITCER efectivo y los IPX/IPM/ITI apuntan al país reportado `TODOS` (tipo `AGREGADO`). El ITCER anual se guarda como se publica: no es el promedio de los meses (BC12) |

No se cargan columnas derivadas: variaciones, "% del PIB" (el PIB será de produccion) ni
"SALDO FINAL MAS ATRASOS". Para deflactar se lee `hogares.fact_ipc_indice_mes` (G13).

## 4. Vistas

- `vw_reservas_mes`: RILD y composición a fin de mes.
- `vw_balanza_pagos_trimestre`: cuenta corriente, capital, financiera y errores y omisiones, en columnas.
- `vw_oferta_monetaria_mes`: especies monetarias, depósitos a la vista, M1, cuasidinero, M2 y base monetaria.
- `vw_cuadro_valor`: el hecho con cuadro, rubro, padre y fecha legibles, para consultas ad hoc.
- `vw_deuda_externa_mes`: saldo público, privado y total.
- `vw_inversion_directa_rama` (con sus secciones CIIU y la correspondencia) y
  `vw_inversion_directa_pais` (con el país ISO y `es_hoja`). No hay vista por sección CIIU:
  las ramas con varias secciones no se reparten (BC13).
- `vw_cuadro_vigente`: el último valor publicado de cada rubro.

## 5. Calidad

Ver `calidad_datos.md`.

## 6. Pedidos a empresas-ecuador (`ref`)

| Pedido | Detalle | Fuentes |
|---|---|---|
| `ref.dim_pais` + `ref.alias_pais` | **Aplicado** (empresas-ecuador, migración 17, 2026-12-02). Pedido conjunto con hogares: ISO 3166-1 numérico y alfa-3, nombre en español, y alias de nombres en español del BCE | IED por país, ITCER bilateral (y remesas en hogares) |
| `ref.puente_rama_bce_ciiu` | **Aplicado** (2026-12-02; desde el 2027-01-02 está en `banco_central`, BC18; 19 pares, con la sección K para servicios prestados a las empresas). Las 9 ramas de la IED del BCE → sección CIIU 4 (BC-D4) | IED por rama |
| `ref.dim_fecha` desde 1927-01-01 | **Aplicado** (2026-12-02); la historia ya está en consumo. Antes empezaba en 2000-01-01. La historia anterior (reservas 1927–1999, deuda pública desde 1996) queda en staging hasta entonces (BC6, regla `BCE_F1`) | reservas, deuda externa |

## 7. Estado de implementación

| Fuente | Cuadros | Estado |
|---|---|---|
| `reservas` | `RESERVAS_INTERNACIONALES` (mensual 2000-01 a 2026-10 y anual 2000–2025), `RESERVA_MONETARIA_HISTORICA` (anual 1927–1999, mensual 1990–1999, solo en staging) | **Cargada** (2026-11-30): 3.163 valores en consumo, la historia 1927–1999 en consumo desde el 2026-12-02. Vista `vw_reservas_mes` |
| `balanza_pagos` | `BDP_NORMALIZADA`, `PII`, `BIENES`, `SERVICIOS`, `INGRESO_PRIMARIO`, `INGRESO_SECUNDARIO`, `FINANCIAMIENTO_EXCEPCIONAL` (trimestral 2016-I a 2026-II y anual 2016–2025, boletín 96) | **Cargada** (2026-12-01; detalle 2026-12-06): 25.930 valores. Vista `vw_balanza_pagos_trimestre` |
| `deuda_externa` | `DEUDA_EXTERNA_TOTAL` (mensual 2008-01 a 2026-09), `DEUDA_EXTERNA_PUBLICA` (anual 1996–2025; mensual 2000-01 a 2026-09), `DEUDA_EXTERNA_PRIVADA` (anual 2007–2025; mensual 2008-01 a 2026-09) | **Cargada** (2026-12-02; privada 2026-12-12): 9.462 valores. Vista `vw_deuda_externa_mes` |
| `movimiento_deuda` | Movimiento de la deuda externa pública por instrumento (trimestral 2016-I a 2026-II y anual 2016–2025, boletín 96) | **Cargada** (2026-12-16): 33.188 valores, 56 instrumentos. Vista `vw_deuda_instrumento` |
| `divisas_negociadas` | Compras y ventas por moneda: mensual 2010-01 a 2026-09, trimestral y anual desde 2010 | **Cargada** (2026-12-16): 7.292 valores, 27 monedas. Vista `vw_divisas_negociadas` |
| `balanza_comercial_paises` | FOB acumulado del año por país (12 informes HTML, cortes 2025-11 a 2026-10) | **Cargada** (2026-12-16): 8.601 valores, todos los países resueltos. Vista `vw_comercio_pais` |
| `tipo_cambio_real` | `ITCER_EFECTIVO`, `ITCER_BILATERAL` (16 socios; anual 1995–2025 y mensual 1995-01 a 2026-10) | **Cargada** (2026-12-02): 7.021 valores desde 1995; socios resueltos contra `ref.dim_pais`. Vistas `vw_indice_externo`, `vw_indices_externos_mes` |
| `precios_comercio_exterior` | `IPX`, `IPM`, `ITI` (mensual 1990-01 a 2026-09) | **Cargada** (2026-12-02): 1.323 valores desde 1990 |
| `inversion_directa` | Por rama (9 ramas y TOTAL) y por país (57 países, 7 regiones, 8 agregados); anual 2000–2025 y trimestral 2000-I a 2026-II | **Cargada** (2026-12-02): 10.692 valores; todos los países y ramas resueltos contra `ref`. Vistas `vw_inversion_directa_rama`, `vw_inversion_directa_pais` |
| `reporte_monetario` | `OFERTA_MONETARIA` (2010-01 a 2026-10), `PANORAMA_BCE`, `PANORAMA_MONETARIO`, `PANORAMA_FINANCIERO` (2006-01 a 2026-10) | **Cargada** (2026-11-30): 32.760 valores. Vista `vw_oferta_monetaria_mes` |
