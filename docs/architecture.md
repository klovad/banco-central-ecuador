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
| `src/banco_central_ecuador/nucleo/` | Lo propio de estas fuentes: lectores de los cuadros del BCE. Lo común (descargas, COPY + CDC, calidad, migraciones, orquestación) viene del paquete [`nucleo-ecuador`](https://github.com/klovad/nucleo-ecuador) |
| `sql/NN_*.sql` | Migraciones; registro en `meta_banco_central.schema_migrations` |

## Pieza común a casi todas las fuentes: lector de cuadros jerárquicos

Los cuadros del BCE comparten el mismo formato de presentación (`fuentes/bce_*.md`).
`nucleo/cuadro.py` (implementado con reservas) tiene:

- `leer_ancho()`: encuentra la fila de años (celdas combinadas: el año solo en la primera
  columna) y, si la siguiente trae `Ene…Dic`, la lee como mensual; para cada fila con
  números toma la **última** etiqueta con texto (el BCE repite la del padre en la columna
  anterior), separa fórmulas `(1.1+1.2)` y notas `(***)`, y deduce código, nivel y padre
  del prefijo (`1.`, `1.1`). Los totales (`RI`) se pasan por parámetro y son el nivel 0.
- `guardar_staging()`: sube rubros y valores a `staging_banco_central.cuadro_rubro` y
  `cuadro_valor` (COPY + CDC).

Con el reporte monetario se agregaron los prefijos romanos y por letra (`I.` → `a.` →
`c.1.2`; las letras cuelgan del último romano), el signo desde la fórmula del padre (con
resta e igualdad: `(c.1.1 - c.1.2)`, `(I + II = e + f)`), la marca `(-)` y el salto de
columnas semanales (fecha en vez de mes). El refresco a consumo es común a todas las
fuentes de cuadros: `nucleo/cuadro_refresco.sql`, filtrado por `dim_cuadro.fuente`.

## Cuadros sin códigos: estructura declarada

`nucleo/estructura.py` (con la balanza de pagos, BC10) lee cuadros cuyas etiquetas no traen
código: el parser declara la lista de líneas esperadas (código, padre, signo) en el orden de
la hoja y el lector exige que cada fila coincida, ignorando tildes, notas, numeración y los
U+FFFD de la fuente. Las filas por sector institucional que siguen a una línea marcada se
vuelven sus componentes (`.BC`, `.SCD`, `.GG`, `.OS`). Interpreta años y trimestres
(`I-2016`, `2025 I`, `2025-I`) en cualquier orden de columnas.

## Cuadros en formato largo

`nucleo/largo.py` (con la deuda externa) lee cuadros con un periodo por fila y un rubro por
columna. Cada columna se declara con el encabezado o la letra de fórmula que debe traer; la
primera columna puede mezclar años (`1996`) y meses (`2008 Enero`, luego `Febrero`…).

## Comandos

- `banco-central-ecuador actualizar [--fuentes …] [--sin-descarga] [--reprocesar]`: por
  fuente, en una transacción: descarga, staging, refresco y calidad.
- `banco-central-ecuador refrescar [--fuentes …]`: solo staging → consumo, todas las fuentes
  en una transacción, y calidad. Para cuando cambia `ref` (BC14).

## Portabilidad

Sin PL/pgSQL ni triggers. El mapeo a catálogos es `staging_banco_central.t →
staging.banco_central.t`, `banco_central.t → gold.banco_central.t`.
