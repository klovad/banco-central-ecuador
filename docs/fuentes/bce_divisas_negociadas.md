# BCE: divisas negociadas por el sistema financiero privado

- **Páginas índice:**
  - mensual: `/informacion-mensual-de-las-operaciones-de-compra-y-venta-de-divisas-negociadas-por-las-entidades-financieras-privadas-indice/` (unos 200 archivos desde 2010-01);
  - trimestral y anual: `/datos-anuales-y-trimestrales-de-las-operaciones-de-compra-y-venta-de-divisas-negociadas-por-las-entidades-financieras-privadas-indice/` (unos 80);
  - boletín de análisis (PDF/HTML, no se carga): `/boletin-de-divisas-negociadas-indice/`.
- **Archivos:** `documentos/MercadosInternacionales/Cotizaciones/CantidadesNegociadas/`, con
  nombres que cambiaron: `cane0110.htm` (MMAA), `cane_092026.htm` (MMAAAA),
  `cane_IIIT_26.htm` / `caneIVT25.htm` (trimestre), `cane_anual_25.htm` (año). Muestra en
  `data/raw/_perfil_html/`.
- **Alcance (G14):** agregado del sistema financiero privado por moneda, sin detalle por
  entidad: es mercado cambiario del país frente al resto del mundo, no choca con bancos.

## Formato

- Una tabla HTML (Excel exportado, `windows-1252` o `utf-8`): por moneda, compras y ventas
  con valor en la moneda (a), valor en USD (b) y cotización implícita (b/a), y una fila
  `TOTAL USD`.
- La moneda va con su código ISO 4217 en la etiqueta: `EURO (EUR)`, `PESO COLOMBIANO
  (COP)`; en 2010 el código va en otra celda (`EURO | (EUR)`).
- **Separadores que cambian:** `96,035,080` y `1.29108` en 2010–2015; `137.970.591` y
  `1,15026` desde 2016 aprox.
- La lista de monedas cambia entre periodos (11 a 15). "(datos provisionales)" y notas
  `(1)` en el periodo.
- Unidades: moneda original y USD (no millones).

## Implementación (2026-12-16)

- Fuente `divisas_negociadas`, migración `sql/14_divisas_negociadas.sql`: `dim_moneda`,
  `fact_divisas_negociadas`, `vw_divisas_negociadas` (BC16). Archivos en
  `data/raw/divisas_negociadas/`; en cada corrida se vuelven a bajar los tres más recientes
  de cada periodicidad para recoger revisiones.
- Primera carga: 284 páginas, 7.292 valores, 27 monedas; mensual 2010-01 a 2026-09,
  trimestral y anual desde 2010.
- Lectura por posición (las seis últimas celdas): las celdas vacías o "-" son el lado sin
  operación. Las monedas sin código toman el de la equivalencia que el BCE publica en las
  demás páginas.
- Hallazgos:
  - `cane0423.htm` dice "Abril de 2022", pero abril + mayo + junio de 2023 suman el II
    trimestre de 2023 al dólar: manda el nombre del archivo (`PERIODO_SEGUN_NOMBRE`).
  - El anual de 2023 no trae cotizaciones; el separador decimal sale de los miles.
  - Las monedas suman el total en todas las páginas (`DIV_J1`). Los meses no siempre suman
    el trimestre ni los trimestres el año (`DIV_T1`, 13 casos; el mayor, ventas 2025:
    18 millones, 0,5 %): revisiones entre publicaciones.

## Para el modelo (propuesta inicial)

- `fact_divisas_negociadas`: periodo (mes, trimestre, año) × moneda × operación (COMPRA,
  VENTA), con `valor_moneda` y `valor_usd`. La cotización (b/a) es derivada y no se guarda
  (BC5). `dim_moneda` con el código ISO 4217 que trae la etiqueta (no se infiere).
- Reglas: suma de monedas = TOTAL USD; los tres meses suman el trimestre y los cuatro
  trimestres el año.
