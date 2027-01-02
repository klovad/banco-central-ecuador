# BCE: inversión directa por rama y por país

- **Página:** `contenido.bce.fin.ec/datos-inversion-directa/`.
- **Archivos:** `documentos/Estadisticas/SectorExterno/BalanzaPagos/InversionExtranjera/Directa/`
  `ID.xlsx`, `ID_Rama.xlsx`, `ID_Pais.xlsx`, `ID_WEBPUB.xlsx`. Perfilados `ID_Rama` e `ID_Pais`
  (muestra en `data/raw/inversion_directa/2026-11-30/`). El boletín de BdP trae copias
  (`8_1_ID_Rama.xlsx`, `8_2_ID_Pais.xlsx`).

## Formato

- Una fila por rama o país, una columna por periodo: años **2000–2025** y luego trimestres
  hasta **2026-II**. Encabezado en 2 filas (`Años` / periodos).
- **Notas al pie en los periodos:** `2025-III (4)`, `2025-IV (5)`, `2026-I (6)`, `2026-II (7)`,
  y espacios de más (`2024-III `). Las notas marcan cifras provisionales.
- **Unidad: miles de USD** (el total 2001 es 538.568, unos 539 millones), a diferencia del
  resto del BCE, que publica en millones.
- Flujos **netos**: hay valores negativos (desinversión).

### `ID_Rama.xlsx` (20 filas)

- 9 ramas propias del BCE, no CIIU: Agricultura, silvicultura, caza y pesca; Comercio;
  Construcción; Electricidad, gas y agua; Explotación de minas y canteras; Industria
  manufacturera; Servicios comunales, sociales y personales; Servicios prestados a las
  empresas; Transporte, almacenamiento y comunicaciones; más `TOTAL`.
- Notas: `(1) Datos provisionales`, `(2) La rama servicios…`.

### `ID_Pais.xlsx` (81 filas)

- **Países y agregados mezclados:** `AMÉRICA` → `COMUNIDAD ANDINA (2)` → `Bolivia`,
  `Colombia`…; `RESTO DE AMÉRICA` → `Antillas Holandesas`, `Argentina`, `Bahamas`…
- Nombres en español, sin código ISO; incluye territorios (`Antillas Holandesas`) que ya no
  existen como tales.

## Implementación (2026-12-02)

- Fuente `inversion_directa` (`src/banco_central_ecuador/fuentes/inversion_directa/`),
  migración `sql/10_inversion_directa.sql`. Corte en
  `data/raw/inversion_directa/<Last-Modified>/` (esta carga: 2026-09-30).
- Estructura declarada (BC10) para las ramas y el árbol de regiones; "Otros países" se
  guarda por región (BC13). Miles de USD → millones en el refresco.
- Todos los niveles cuadran; el TOTAL coincide con la inversión directa (pasivos) de la BdP
  normalizada en todos los periodos. Los 57 países resuelven contra `ref.alias_pais`.
- La nota (2) dice que "servicios prestados a las empresas" incluye las actividades
  financieras y de seguros: empresas-ecuador agregó la sección K al puente (APROXIMADA).

## Para el modelo (propuesta inicial)

- `fact_inversion_directa_rama` y `fact_inversion_directa_pais`, con `flujo_neto_musd` =
  valor / 1000.
- `dim_rama_bce` con puente a sección CIIU (`banco_central.puente_rama_bce_ciiu`, BC18).
- `dim_pais_reportado`: el `tipo` sale de la estructura (MAYÚSCULAS = agregado); los países
  se resuelven contra `ref.alias_pais`.
