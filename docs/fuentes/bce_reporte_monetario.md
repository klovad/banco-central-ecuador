# BCE: reporte monetario semanal (BMS)

- **Página:** `contenido.bce.fin.ec/reporte-monetario-semanal-indices/` (lista unos 360
  archivos; los PDF del boletín están en `/boletin-monetario-semanal-indices/`).
- **Archivo:** `documentos/PublicacionesNotas/Catalogo/Coyuntura/s731/BMS_DDMMAAAA.xlsx`.
  El último al perfilar es `BMS_19112026.xlsx` (4,9 MB). La fecha va en el nombre como
  DDMMAAAA y no siempre es viernes (`BMS_19112026`, `BMS_29042026`).
- Cada reporte **vuelve a publicar la serie completa**: basta el último para cargar la
  historia; los anteriores solo sirven para ver revisiones.

## Hojas

| Hoja | Contenido | ¿Entra? |
|---|---|---|
| `IMS1` | Principales indicadores monetarios | No (resumen de otras hojas) |
| `IMS1.1` | Oferta monetaria (M1) y liquidez total (M2): especies monetarias, moneda fraccionaria, dinero electrónico, depósitos a la vista, M1, cuasidinero… Mensual desde 2010-01 | **Sí** |
| `IMS2` | Reservas internacionales | No: ya viene de `reservas` |
| `IMS3` | Panorama del BCE: activos externos, activos internos, crédito interno… Mensual desde 2006-01, unas 270 columnas | **Sí** |
| `IMS4`, `IMS5` | Balance sectorial del BCE, sistema de balances | P3 |
| `IMS6`, `IMS7`, `IMS9`, `IMS11`, `IMS12` | Otras sociedades de depósito y financieras, bancos privados | No: bancos (G14) |
| `IMS8` | Panorama monetario | **Sí** |
| `IMS10` | Panorama financiero | **Sí** |
| `IMS13`, `IMS14` | Captaciones del sistema financiero, crédito al sector privado | No: bancos (G14) |

## Formato

- Encabezado de 3 filas: título, "En millones de dólares", "Menú Principal".
- `IMS1.1`: el año va en la columna A solo en enero (`2010 | Enero`, luego `Febrero`…); una
  fila de letras de fórmula (`a | b | c | d | e=a+b+c+d`) debajo del encabezado.
- `IMS3`, `IMS8`: **una columna por mes**; el año en una fila y `Ene…Dic` en la siguiente.
  La jerarquía va en prefijos (`I.`, `a.`, `c.1.2`) y sangría. Todas las etiquetas están en
  la columna A, con muchos espacios al inicio (el perfil inicial las tomó por vacías al
  truncarlas). Al final hay columnas semanales con fecha en vez de mes.
- Notas al pie numeradas en las etiquetas (`Cuasidinero (5)`).

## Implementación (2026-11-30)

- Fuente `reporte_monetario` (`src/banco_central_ecuador/fuentes/reporte_monetario/`),
  migraciones `sql/04_reporte_monetario.sql` y `sql/05_identidad_panoramas.sql`.
- Descubre el último `BMS_DDMMAAAA.xlsx` en la página índice (la fecha sale del nombre) y lo
  guarda en `data/raw/reporte_monetario/<AAAA-MM-DD>/`.
- `OFERTA_MONETARIA` (IMS1.1): códigos = letras de la fila de fórmulas (`a` … `k`). Árbol
  M2 (`g`) = M1 (`e`) + cuasidinero (`f`); M1 = `a`+`b`+`c`+`d`. La base monetaria (`k`)
  tiene `cuadra_con_hijos = false` porque comparte `a`, `b`, `c` con M1. Los
  multiplicadores (`l`, `m`) no se cargan. El dinero electrónico (`c`) solo tiene datos
  2014–2018; vacío = sin dato.
- Panoramas (IMS3, IMS8, IMS10): prefijos romanos y de letra; signos desde la fórmula del
  padre; en IMS3 `c.1.2` resta por regla explícita (BC9). Las columnas semanales
  (6, 13 y 19 de noviembre de 2026) no se cargan (BC8).
- Hallazgos de la primera carga: M1, M2 y base monetaria cuadran con sus componentes; las
  reservas del panorama del BCE coinciden con `RESERVAS_INTERNACIONALES` en los 250 meses;
  I + II = III con diferencias de hasta 0,72 musd (5 meses).
