# BCE: índice de tipo de cambio real (ITCER)

- **Página:** `contenido.bce.fin.ec/datos-indice-de-tipo-de-cambio-real/`.
- **Archivo:** `documentos/informacioneconomica/SectorExterno/IndicesTipoCambioReal-2018_100.xlsx`
  (base 2018 = 100). Hay una página con las bases anteriores 2007 = 100 y 2014 = 100.
- Muestra en `data/raw/tipo_cambio_real/2026-11-30/`.

## Formato

- Una hoja (`Base 2018=100`). Encabezado en 2 filas: `EFECTIVO REAL` y `BILATERAL REAL`, y
  debajo los 16 socios del bilateral: Estados Unidos de América, China, Colombia, México,
  Perú, Alemania, Panamá, España, Japón, Brasil, Rusia, Corea del Sur, Países Bajos, Chile,
  Italia y Vietnam.
- **Dos bloques:** anual 1995–2025 y luego mensual desde `1995 Enero` hasta **2026-10**
  (el año solo en enero, como en la deuda).
- Socios por nombre en español: se resuelven contra `ref.alias_pais`.

## Implementación (2026-12-02)

- Fuente `tipo_cambio_real` (`src/banco_central_ecuador/fuentes/tipo_cambio_real/`),
  migración `sql/08_indices_externos.sql`. Corte en `data/raw/tipo_cambio_real/<Last-Modified>/`
  (esta carga: 2026-11-19).
- El anual **no** es el promedio de los meses (hasta 10,9 puntos en 1999): se guarda tal como
  se publica (BC12). Los socios van a `dim_pais_reportado` con el nombre corregido y
  `PENDIENTE_REF`.

## Para el modelo (propuesta inicial)

- `fact_indice_externo_mes`: solo el bloque mensual; el anual va en una vista (promedio,
  si coincide con el publicado ⚠️, a verificar al implementar).
