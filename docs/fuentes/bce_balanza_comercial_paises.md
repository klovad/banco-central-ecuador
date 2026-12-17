# BCE: balanza comercial por países

- **Página índice:** `/balanza-comercial-por-paises-indice/` (unos 230 informes: PDF de 2006
  a 2020 aprox. y HTML después). Archivos
  `documentos/Estadisticas/SectorExterno/BalanzaPagos/balanzaComercial/ebcaAAAAMM.html`.
- Muestra en `data/raw/_perfil_html/`: `ebca202612.html` (21 MB, datos enero–octubre 2026,
  publicado el 2026-12-16) y `ebca202609.html` (48 MB). **AAAAMM es la publicación, no el
  último mes de datos.**

## Formato

- Informe R Markdown con gráficos interactivos; los datos van en JSON dentro del HTML
  (`<script type="application/json" data-for="htmlwidget-…">`):
  - **Mapas (Highcharts)**, uno por flujo (exportaciones totales, petroleras, no petroleras,
    importaciones): **todos los países** (unos 165) con `iso_a3`, nombre en español e
    inglés y el valor FOB en millones de USD **acumulado del año** (enero–mes del corte).
  - **Series mensuales (Plotly)** desde 2016-01 de los ~10 principales socios de cada flujo,
    redondeadas a 0,1.
  - Tablas HTML con los 20 principales socios, el acumulado del año y el del año anterior,
    participación y variación (derivadas).
- Agrupaciones en los gráficos de torta (Unión Europea, Comunidad Andina, Otros países).

## Implementación (2026-12-16)

- Fuente `balanza_comercial_paises`, migración `sql/15_balanza_comercial_paises.sql`:
  `fact_comercio_pais`, `vw_comercio_pais` y la columna `dim_pais_reportado.alfa3_fuente`
  (BC17). Solo hay 12 informes HTML (2025-11 a 2026-12); los anteriores son PDF y no se
  cargan.
- Primera carga: 8.601 valores, 12 cortes (2025-11 a 2026-10), 235 países y agregados.
  El informe 2026-12 solo trae los mapas de exportaciones.
- Hallazgos:
  - **El código ISO del mapa no es siempre el del socio:** Guayana Francesa y Polinesia
    Francesa vienen con `FRA`, Papúa Nueva Guinea con `GIN`. Se usa el nombre propio de cada
    entrada y el código solo si coincide con él; si no, alias. Se pidieron 28 alias a
    empresas-ecuador y ya están: todos los países resuelven (`GEO_P1` en 0).
  - Petroleras + no petroleras = total en todos los cortes (`COM_J1`) y el total coincide
    con las mercancías según la SENAE del cuadro BIENES en los cortes trimestrales (dic-2025,
    mar y jun-2026; diferencias < 0,1 musd) (`COM_C1`).
  - El AAAAMM del archivo no es el corte: `ebca202511` y `ebca202512` traen noviembre y
    diciembre de 2025; desde 2026 el corte va unos dos meses atrás de la publicación.

## Para el modelo (propuesta inicial)

- `fact_comercio_pais`: corte (último mes de datos) × flujo (EXPORTACION, IMPORTACION) ×
  grupo (TOTAL, PETROLERA, NO_PETROLERA) × país, con `fob_acumulado_anio_musd` tal como lo
  publica el mapa (acumulado enero–mes, como BC11). El país se resuelve por el `iso_a3`
  que trae la fuente contra `ref.dim_pais.alfa3` (código explícito, no alias).
- Solo los mapas: las series Plotly cubren pocos socios y vienen redondeadas, y las tablas
  repiten datos de los mapas con columnas derivadas.
- Carga: el informe más reciente en cada corrida; la historia, con los informes HTML de
  diciembre de cada año (el acumulado de diciembre es el año completo). Son archivos de
  20 a 50 MB.
- Reglas: total de exportaciones de los mapas = exportaciones de bienes de la BdP / SENAE
  del mismo periodo (a definir); petroleras + no petroleras = total.
