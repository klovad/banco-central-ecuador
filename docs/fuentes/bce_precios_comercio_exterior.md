# BCE: índices de precios de comercio exterior y términos de intercambio

- **Página:** `contenido.bce.fin.ec/serie-historica-indices-de-precios-comercio-exterior-y-terminos-de-intercambio/`.
  Hay páginas aparte con el detalle de exportación e importación (`indices_precios_exportacion.xlsx`, no perfilado).
- **Archivo:** `documentos/informacioneconomica/SectorExterno/IndicesPrecios/sh_indices_precios_ce_ti.xlsx`.
  Muestra en `data/raw/precios_comercio_exterior/2026-11-30/`.

## Formato

- 3 hojas: `IPX` (índice general de precios de exportación), `IPM` (importación) e `ITI`
  (términos de intercambio).
- Base **enero – diciembre 2024 = 100** (subtítulo de la hoja).
- Mensual, **1990-01 a 2026-09**, con el periodo como texto `AAAA-MM`. Unas 445 filas por hoja.
- La hoja `IPX` tiene 16 columnas declaradas, pero el perfil solo muestra el índice general ⚠️:
  revisar si hay subíndices por grupo al implementar.

## Implementación (2026-12-02)

- Fuente `precios_comercio_exterior`, migración `sql/08_indices_externos.sql`. Corte en
  `data/raw/precios_comercio_exterior/<Last-Modified>/` (esta carga: 2026-11-13).
- La hoja `IPX` solo trae el índice general (las 16 columnas declaradas están vacías). La base
  se verifica en IPX e IPM; ITI no la repite. ITI = IPX / IPM × 100 en todos los meses
  (`ITI_C1`).

## Para el modelo

- `fact_indice_externo_mes` con `IPX`, `IPM` e `ITI`, país reportado `TODOS`.
- Regla: ITI ≈ IPX / IPM × 100 (±0,5).
