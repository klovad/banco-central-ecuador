# Fuentes de datos

Se mantiene desde `../economia-ecuador-docs/dominios/banco_central.md`. Todas son
descargas directas de `.xlsx` desde `https://contenido.bce.fin.ec/documentos/`; las
páginas índice traen los enlaces en el HTML (no hace falta navegador automatizado).

| Prio. | Fuente (`fuentes/<nombre>`) | Archivo | Periodos (al 2026-11-30) | Perfil |
|---|---|---|---|---|
| P1 | `reservas` | `informacioneconomica/MonetarioFinanciero/ReservasInternacionales.xlsx`; histórico `Estadisticas/SectorMonFin/RILD/RI.xlsx` | Mensual 2000-01 a 2026-10; anual 1927–2025; histórico mensual 1990-01 a 2014-08 | [`fuentes/bce_reservas.md`](fuentes/bce_reservas.md) — **cargada** |
| P1 | `reporte_monetario` | `PublicacionesNotas/Catalogo/Coyuntura/s731/BMS_DDMMAAAA.xlsx` | Semanal; series mensuales desde 2006 (M1 desde 2010) | [`fuentes/bce_reporte_monetario.md`](fuentes/bce_reporte_monetario.md) — **cargada** |
| P1 | `balanza_pagos` | `Estadisticas/SectorExterno/BalanzaPagos/boletin{NN}/1_BP_Normalizada.xlsx` … `9_Movimiento_Deuda.xlsx` | Trimestral 2016-I a 2026-II (boletín 96) | [`fuentes/bce_balanza_pagos.md`](fuentes/bce_balanza_pagos.md) — **cargada** (normalizada, PII, bienes, servicios, ingreso primario y secundario, financiamiento excepcional) |
| P1 | `inversion_directa` | `Estadisticas/SectorExterno/BalanzaPagos/InversionExtranjera/Directa/ID_Rama.xlsx`, `ID_Pais.xlsx` | Anual 2000–2025; trimestral hasta 2026-II | [`fuentes/bce_inversion_directa.md`](fuentes/bce_inversion_directa.md) — **cargada** |
| P1 | `deuda_externa` | `informacioneconomica/SectorExterno/DeudaExternaTotalMensual.xlsx`, `DeudaExternaPublica.xlsx` | Total mensual 2008-01 a 2026-09; pública anual 1996–2025 y mensual 2000-01 a 2026-09 | [`fuentes/bce_deuda_externa.md`](fuentes/bce_deuda_externa.md) — **cargada** (total, pública y privada) |
| P2 | `tipo_cambio_real` | `informacioneconomica/SectorExterno/IndicesTipoCambioReal-2018_100.xlsx` | Anual 1995–2025; mensual 1995-01 a 2026-10 | [`fuentes/bce_tipo_cambio_real.md`](fuentes/bce_tipo_cambio_real.md) — **cargada** |
| P2 | `precios_comercio_exterior` | `informacioneconomica/SectorExterno/IndicesPrecios/sh_indices_precios_ce_ti.xlsx` | Mensual 1990-01 a 2026-09 | [`fuentes/bce_precios_comercio_exterior.md`](fuentes/bce_precios_comercio_exterior.md) — **cargada** |
| P2 | `movimiento_deuda` | `Estadisticas/SectorExterno/BalanzaPagos/boletin{NN}/9_Movimiento_Deuda.xlsx` | Trimestral 2016-I a 2026-II y anual 2016–2025 (una hoja por periodo) | [`fuentes/bce_movimiento_deuda.md`](fuentes/bce_movimiento_deuda.md) — **cargada** |
| P3 | `divisas_negociadas` | `MercadosInternacionales/Cotizaciones/CantidadesNegociadas/cane*.htm` | Mensual 2010-01 a 2026-09; trimestral y anual (HTML) | [`fuentes/bce_divisas_negociadas.md`](fuentes/bce_divisas_negociadas.md) — **cargada** |
| P3 | `balanza_comercial_paises` | `.../BalanzaPagos/balanzaComercial/ebcaAAAAMM.html` | Acumulado del año, cortes 2025-11 a 2026-10 (HTML; antes PDF, no se carga) | [`fuentes/bce_balanza_comercial_paises.md`](fuentes/bce_balanza_comercial_paises.md) — **cargada** |
| P3 | Deuda externa privada (movimiento), servicios, ingreso primario y secundario de la BdP | Mismo boletín y carpeta | — | Sin perfilar |

## Fuera de alcance (G14)

Tasas de interés y sistema financiero → benchmark-bancos. Remesas parroquiales, IPC y
cuadros de salarios de la IEM (4.2.x) → hogares-ecuador. Cuentas nacionales, IMAEc, MIP y
petróleo → produccion.
