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

**Decisión (2026-11-30, aprobada por el usuario):** el dominio modela al BCE como agente
(reservas, panoramas, oferta monetaria) y la relación del país con el resto del mundo que
mide (balanza de pagos, PII, deuda externa, inversión directa, tipo de cambio real, precios
de comercio exterior). No es "macro": macro queda para cuentas nacionales, IMAEc y MIP.

Lo que ya tiene dueño no se carga aquí: tasas y sistema financiero (bancos); remesas
parroquiales, IPC y salarios de la IEM (hogares, G13); cuentas nacionales (macro).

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
(p. ej. saldo más atrasos). Se recalculan en vistas; el PIB será de macro.

## BC6. La historia anterior a 2000 espera a `ref.dim_fecha`

**Decisión (2026-11-30):** `ref.dim_fecha` empieza en 2000-01-01 y su dueño es
empresas-ecuador (G3), así que no se crea una dimensión de fechas propia ni se relaja la
FK. Los valores anteriores (reservas 1927–1999) se cargan a staging y no pasan a consumo;
la regla `BCE_F1` (WARN) los cuenta en cada corrida para que no se pierdan de vista. Cuando
empresas-ecuador extienda `ref.dim_fecha`, el siguiente refresco los publica sin cambios de
código. Pedido registrado en `modelo.md` §6.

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

## Pendientes (propuesta vigente hasta que el usuario decida)

- **BC-D2. Revisiones:** el hecho guarda el último valor publicado; las revisiones quedan en
  staging por el CDC. Hogares hace lo mismo; se propuso como decisión global.
- **BC-D3. Historia:** cargar la serie completa de cada archivo (reservas desde 1927, deuda
  pública desde 1996).
- **BC-D4. Puente de ramas:** pedir `ref.puente_rama_bce_ciiu` a empresas-ecuador.
