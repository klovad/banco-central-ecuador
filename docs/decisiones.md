# Decisiones de diseño (banco-central-ecuador)

Las decisiones de todo el ecosistema están en `../economia-ecuador-docs/decisiones_globales.md`,
y las llaves y convenciones en `../economia-ecuador-docs/contrato_integracion.md`. Aquí van
solo las propias de este repo.

## BC1. Misma base, esquemas propios, `ref` de solo lectura

**Decisión (2026-11-30):** este repo no crea base ni rol. Usa `benchmark_cartera_depositos`
con el rol `bp_etl` y crea solo `meta_banco_central`, `staging_banco_central` y
`banco_central` (G2, G4, G11). `ref` es de empresas-ecuador (G3): se lee y nunca se escribe;
un test lo verifica sobre `sql/`. `marts_lectura` ve solo `banco_central`.

## BC2. El agente es el BCE; alcance según G14

**Decisión (2026-11-30):** el dominio modela al BCE como agente
(reservas, panoramas, oferta monetaria) y la relación del país con el resto del mundo que
mide (balanza de pagos, PII, deuda externa, inversión directa, tipo de cambio real, precios
de comercio exterior). Cuentas nacionales, IMAEc y MIP son de produccion (G17).

Lo que ya tiene dueño no se carga aquí: tasas y sistema financiero (bancos); remesas
parroquiales, IPC y salarios de la IEM (hogares, G13); cuentas nacionales (produccion; antes macro, G17).

## BC3. Un hecho genérico para los reportes jerárquicos

**Decisión (2026-11-30):** los cuadros del BCE (BdP, PII, panoramas, oferta monetaria,
reservas, deuda) tienen cientos de rubros en árbol y cambian de un boletín a otro. Van todos
a `fact_cuadro_periodo` con su árbol en `dim_rubro`, en lugar de una tabla ancha por cuadro.
Las vistas `vw_*` los pasan a columnas para el consumo. Un rubro nuevo va a cuarentena
(`BCE_R1`) hasta que se registre.

## BC4. Unidades normalizadas a millones de USD

**Decisión (2026-11-30):** todo monto se guarda en `_musd`. La inversión directa (miles de USD
en la fuente) se divide entre 1.000 al cargar, y el `COMMENT` de la columna lo dice.

## BC5. Sin columnas derivadas

**Decisión (2026-11-30):** no se cargan variaciones, "% del PIB" ni sumas que la fuente agrega
(p. ej. saldo más atrasos). Se recalculan en vistas; el PIB será de produccion.

## BC6. La historia anterior a 2000 espera a `ref.dim_fecha`

**Decisión (2026-11-30):** `ref.dim_fecha` empieza en 2000-01-01 y su dueño es
empresas-ecuador (G3), así que no se crea una dimensión de fechas propia ni se relaja la
FK. Los valores anteriores (reservas 1927–1999) se cargan a staging y no pasan a consumo;
la regla `BCE_F1` (WARN) los cuenta en cada corrida para que no se pierdan de vista. Cuando
empresas-ecuador extienda `ref.dim_fecha`, el siguiente refresco los publica sin cambios de
código. Pedido registrado en `modelo.md` §6.

**Resuelto (2026-12-02):** empresas-ecuador extendió `ref.dim_fecha` desde 1927-01-01
(su migración 17, E12). `banco-central-ecuador refrescar` pasó a consumo la historia de
reservas (1927–1999), deuda pública (1996–1999) e índices (1990–1999); `BCE_F1` e `IDX_F1`
quedaron en 0.

## BC7. RI.xlsx aporta solo la RMI 1990–1999

**Decisión (2026-11-30):** la columna RILD de `RI.xlsx` (2000-01 a 2014-08) repite el total
de la hoja mensual de `ReservasInternacionales.xlsx` (verificado: 0 meses con diferencia
mayor a 0,5 musd). No se carga para no duplicar la serie; se compara en cada carga y una
diferencia sale como aviso. La RMI mensual va al cuadro histórico, junto a la anual.

## BC8. Reporte monetario: solo la serie mensual del último BMS

**Decisión (2026-11-30):** cada `BMS_DDMMAAAA.xlsx` republica la serie mensual completa, así
que se descarga solo el más reciente de la página índice. Se cargan IMS1.1 (oferta
monetaria) e IMS3, IMS8 e IMS10 (panoramas). Las columnas semanales del final de los
panoramas (cortes a una fecha, provisionales) no se cargan: el hecho solo admite
periodicidades MENSUAL, TRIMESTRAL y ANUAL. Los multiplicadores M1/BM y M2/BM no se cargan
(BC5). Las hojas de otras sociedades de depósito, captaciones y crédito son de bancos (G14).

## BC9. Signo de un componente: fórmula del padre o regla explícita

**Decisión (2026-11-30):** el signo con que un rubro suma a su padre sale de la fórmula que
publica el padre (`(c.1.1 - c.1.2)`). Cuando la fuente no la publica, el signo es +1 salvo
que el parser declare una regla explícita con su evidencia (contrato §2b). Hoy hay una:
en IMS3, `c.1.2` resta de `c.1` (IMS8 e IMS10 publican esa fórmula y los 250 meses de IMS3
la cumplen). La regla `BCE_J1` verifica todas las sumas en cada carga.

## BC10. Cuadros sin códigos: estructura declarada en el parser

**Decisión (2026-12-01):** los cuadros del boletín de balanza de pagos (BdP normalizada,
PII, bienes) no traen códigos en las etiquetas y su sangría no alcanza para el árbol
("Adquisición neta de activos financieros" y sus componentes tienen la misma; las filas por
sector institucional no tienen ninguna). El árbol se declara en el parser, en el orden de la
hoja, con código, padre y signo (`nucleo/estructura.py`). El lector exige que cada fila
coincida con la línea esperada: un cambio de presentación hace fallar la carga en vez de
cargar rubros mal colgados. Los signos siguen las identidades del MBP6 y `BCE_J1` las
verifica en cada carga.

- El BCE publica estos archivos con caracteres dañados (`Cr�dito`, U+FFFD). Se guarda la
  etiqueta declarada, con su ortografía; para comparar, cada U+FFFD vale por un carácter.
- Códigos: siglas de la cuenta (`CC.IP.CR.REN.OI`) y del sector institucional como sufijo
  (`.BC`, `.SCD`, `.GG`, `.OS`).
- BIENES y SERVICIOS se publican como bloques aparte de BIENES Y SERVICIOS, que ya se abre
  en exportaciones e importaciones: son raíces propias y `BDP_I2` verifica que sumen.
- En BIENES, las importaciones y los bienes de consumo no se explican completos con los
  componentes publicados: `cuadra_con_hijos = false`, sin deducir el faltante (G7).
- Conceptos publicados como saldo + "Crédito" + "Débito" (servicios, ingreso primario):
  `credito_debito` arma tres árboles paralelos con códigos `X`, `X.CR`, `X.DB`; `BDP_S1`
  verifica saldo = crédito − débito (2026-12-06).
- Una fila sin etiqueta que solo trae ceros se salta (PII, fila 79 del boletín 96); con
  algún valor distinto de cero va a rechazo.

## BC11. Deuda pública: flujos acumulados en el año, tal como se publican

**Decisión (2026-12-02):** en el movimiento de la deuda externa pública, el bloque mensual
trae desembolsos, amortizaciones, intereses y ajustes acumulados desde enero, con el saldo
inicial del año repetido en todos los meses (la fórmula de la fuente `n = a + f − i + m` se
cumple así cada mes). Se guardan como se publican, con "(acumulado en el año)" en la
etiqueta, y no se restan para obtener el flujo del mes (BC5). El cuadro va como `SALDO`:
cada valor es una posición a fin de periodo (un saldo o un acumulado desde enero), y por
eso el anual es igual a diciembre (`BCE_T1`). Códigos = letras de fórmula de la fuente.

## BC12. Índices externos: se guarda también el anual publicado

**Decisión (2026-12-02):** el modelo aprobado guardaba solo los meses del ITCER y calculaba
el anual en una vista, si coincidía con el promedio. No coincide: el BCE calcula el anual
aparte y difiere del promedio de los meses hasta en 10,9 puntos (1999) y unas décimas en los
años recientes. El hecho pasa a ser `fact_indice_externo` con `periodicidad` (`MENSUAL`,
`ANUAL`) y guarda el anual tal como se publica. IPX, IPM e ITI solo publican meses.

- Los socios del ITCER bilateral van a `dim_pais_reportado` con su nombre corregido (el
  archivo trae U+FFFD) y `estado_resolucion = PENDIENTE_REF` hasta que empresas-ecuador cree
  `ref.dim_pais` y `ref.alias_pais` (pedido enviado el 2026-12-02). La llave del hecho es el
  país reportado, nunca NULL (G12).
- Un cambio de base (ITCER 2018 = 100; IPX e IPM enero–diciembre 2024 = 100) hace fallar la
  carga: es una serie nueva, no una revisión.

## BC13. Inversión directa: agrupación en el hecho y sin reparto entre secciones CIIU

**Decisión (2026-12-02):**

- Por país, el cuadro mezcla países, regiones y agregados. Cada fila del hecho lleva su
  `agrupacion_id` (la región inmediata que la contiene; TOTAL apunta a sí mismo), y
  `vw_inversion_directa_pais.es_hoja` marca las filas sin miembros: sumar solo esas da el
  TOTAL sin contar dos veces. `IED_J1` verifica cada agrupación.
- Las filas "Otros países" se repiten bajo cada región: se guardan como "Otros países
  (<REGIÓN>)", tipo AGREGADO.
- Por rama, la correspondencia con la CIIU viene de `banco_central.puente_rama_bce_ciiu` (BC18). Las ramas
  que abarcan varias secciones (p. ej. servicios comunales → O a U) **no se reparten** entre
  ellas: no hay dato para repartir (G7). Por eso no se hizo la vista
  `vw_inversion_directa_ciiu_anual` del modelo inicial; `vw_inversion_directa_rama` muestra
  las secciones de cada rama y si la correspondencia es EXACTA (una sola sección) o
  APROXIMADA.

## BC14. Refresco de todas las fuentes en una transacción

**Decisión (2026-12-02):** las reglas de calidad son globales (`BCE_F2`, `IDX_F2` revisan
todo el staging). Cuando `ref` cambia fuera de este repo (empresas-ecuador extiende fechas o
agrega alias), refrescar fuente por fuente fallaría: las demás aún no se refrescaron. El
comando `banco-central-ecuador refrescar` pasa staging a consumo en todas las fuentes en
una sola transacción y después corre las reglas (ERROR revierte todo). No lee archivos.

## BC15. Movimiento de la deuda: hecho propio, instrumentos descubiertos y conceptos por encabezado

**Decisión (2026-12-16):** el movimiento de la deuda externa
pública por instrumento (`9_Movimiento_Deuda.xlsx`) va a `fact_deuda_instrumento`
(periodo × instrumento × concepto, millones de USD), con `dim_instrumento_deuda` (sección,
agrupación, instrumento, nivel) y `dim_concepto_deuda`. No cabe en `fact_cuadro_periodo`:
es una matriz de instrumentos × 25 conceptos.

- Los instrumentos no se declaran (cambian entre periodos): se descubren, y la estructura
  se reconoce por las filas de subtotal de sector (las 25 columnas llenas) y de total. Los
  totales se guardan con su `nivel`; `MDE_J1` verifica cada suma.
- Cada columna se identifica por la etiqueta de su encabezado. El BCE cambió cinco columnas
  entre 2016 y 2020; las variantes son conceptos distintos (p. ej. `DES_BYS` y `DES_REF`),
  porque nada en la fuente dice que equivalgan (G7).
- Los flujos son del periodo de la hoja (trimestre o año), no acumulados.

## BC16. Divisas negociadas: hecho propio por moneda y operación

**Decisión (2026-12-16):** `fact_divisas_negociadas` (periodo ×
moneda × operación) con el monto en la moneda y en USD, en unidades (no millones, como los
publica el BCE). La cotización implícita no se guarda (BC5). `dim_moneda` por código ISO
4217 tomado de la etiqueta o, si falta, de la equivalencia que el BCE publica en otras
páginas. Se guardan las tres periodicidades que publica el BCE por separado; no se suman
meses para armar trimestres.

## BC17. Comercio por países: acumulado del año de los mapas del informe

**Decisión (2026-12-16):** `fact_comercio_pais` (corte × flujo ×
grupo × país) con el FOB acumulado del año tal como lo publican los mapas del informe
HTML (como BC11: no se resta para obtener el mes). No se cargan los mapas de balanza (X − M),
ni las series mensuales de los principales socios, ni las tablas. El país reportado es el
nombre propio de cada entrada; el código ISO del mapa se usa solo si corresponde a ese
nombre, porque el BCE lo asigna por geometría (Guayana Francesa → `FRA`). La resolución de
`dim_pais_reportado` en todas las fuentes usa el alfa-3 de la fuente si existe y si no el
alias.

## BC18. El puente entre ramas y CIIU es de este repositorio

**Decisión (2027-01-02):** `puente_rama_bce_ciiu` pasa de `ref` a `banco_central` (`sql/17`),
porque ningún otro dominio la usa (G18). Son los mismos 19 pares.

- Una rama nueva se agrega con una migración; `IED_R1` avisa si falta.
- **Línea base** (`sql/linea_base/17_linea_base.sql`): en una base nueva reemplaza a las
  migraciones 01 a 17, porque la 10 leía el puente de `ref`. Se comprobó que deja la misma
  estructura y las mismas filas. Si `ref` no está cargado, se detiene y lo dice.

## Pendientes (se aplica la propuesta mientras no se decida)

- **BC-D2. Revisiones:** el hecho guarda el último valor publicado; las revisiones quedan en
  staging por el CDC. Hogares hace lo mismo; se propuso como decisión global.
- **BC-D3. Historia:** cargar la serie completa de cada archivo (reservas desde 1927, deuda
  pública desde 1996).
- ~~**BC-D4. Puente de ramas**~~: resuelto el 2026-12-02. empresas-ecuador creó
  `ref.puente_rama_bce_ciiu` (19 pares, EXACTA o APROXIMADA; hoy en `banco_central`, BC18), incluida la sección K para
  "Servicios prestados a las empresas" (la nota 2 de la fuente dice que incluye las
  actividades financieras y de seguros).
