# Arquitectura

Igual que el resto del ecosistema (`../economia-ecuador-docs/arquitectura_global.md`):
medallón en una sola base, SQL puro para `staging → consumo`, código por fuente.

```
contenido.bce.fin.ec  (páginas índice HTML → enlaces .xlsx directos)
  → data/raw/<fuente>/<corte>/   (sha256 en meta_banco_central.source_files)
  → parser por fuente: pasa de formato ancho a filas, reconstruye el árbol de rubros,
    separa notas al pie, interpreta etiquetas de periodo, normaliza a millones de USD
    (lo que no resuelve → staging_banco_central.rechazo)
  → staging_banco_central.<fuente>_<cuadro>   (COPY + CDC por columnas)
  → reglas de calidad (ERROR bloquea)
  → banco_central.dim_* / fact_* / vw_*   (COMMENT ON en todo)
```

## Código

| Ruta | Contenido |
|---|---|
| `src/banco_central_ecuador/fuentes/<nombre>/` | Una carpeta por fuente con `descubrir`/`descargar`/`cargar` (G5) y su `refresco.sql` |
| `src/banco_central_ecuador/nucleo/` | Red con reintentos, `source_files`, COPY + CDC, calidad, normalización de texto |
| `sql/NN_*.sql` | Migraciones; registro en `meta_banco_central.schema_migrations` |

## Pieza común a casi todas las fuentes: lector de cuadros jerárquicos

Los cuadros del BCE comparten el mismo formato de presentación (`fuentes/bce_*.md`). Se
propone un solo lector en `nucleo/cuadro.py` que reciba la hoja y devuelva filas
`(rubro, nivel, padre, periodo, periodicidad, valor, notas)`:

1. Encuentra la fila de encabezado de periodos (una o dos filas: año y mes o trimestre).
2. Interpreta cada etiqueta de periodo a `fecha_id` y periodicidad, quitando notas `(n)`.
3. Para cada fila con números, toma la etiqueta de la primera celda de texto no vacía y
   deduce el nivel de la sangría o del prefijo (`I.`, `a.`, `c.1.2`, `1.1`).
4. Descarta filas de notas, fuente y letras de fórmula.

## Portabilidad

Sin PL/pgSQL ni triggers. El mapeo a catálogos es `staging_banco_central.t →
staging.banco_central.t`, `banco_central.t → gold.banco_central.t`.
