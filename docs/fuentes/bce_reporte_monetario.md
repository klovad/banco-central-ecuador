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
  La jerarquía va en prefijos (`I.`, `a.`, `c.1.2`) y sangría, y **algunas filas no tienen
  etiqueta en la columna A**: hay que buscarla en las columnas siguientes.
- Notas al pie numeradas en las etiquetas (`Cuasidinero (5)`).
