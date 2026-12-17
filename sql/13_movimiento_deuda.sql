-- Movimiento de la deuda externa pública por instrumento y deudor (9_Movimiento_Deuda.xlsx
-- del boletín de balanza de pagos; docs/fuentes/bce_movimiento_deuda.md). La fuente publica
-- MILES de USD; se guarda en millones (valor / 1000).

CREATE TABLE IF NOT EXISTS staging_banco_central.deuda_instrumento (
    fecha                DATE NOT NULL,
    periodicidad         TEXT NOT NULL CHECK (periodicidad IN ('TRIMESTRAL', 'ANUAL')),
    seccion              TEXT NOT NULL,
    agrupacion           TEXT NOT NULL,
    instrumento          TEXT NOT NULL,
    nivel                TEXT NOT NULL CHECK (nivel IN ('INSTRUMENTO', 'SUBTOTAL', 'TOTAL_SECCION', 'TOTAL')),
    concepto             TEXT NOT NULL,
    nombre_concepto      TEXT NOT NULL,
    valor_miles_usd      NUMERIC(20, 3) NOT NULL,
    fecha_publicacion    DATE NOT NULL,
    numero_publicacion   TEXT,
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha, periodicidad, seccion, agrupacion, instrumento, concepto)
);

CREATE TABLE IF NOT EXISTS banco_central.dim_instrumento_deuda (
    instrumento_deuda_id  SERIAL PRIMARY KEY,
    seccion               TEXT NOT NULL,
    agrupacion            TEXT NOT NULL,
    instrumento           TEXT NOT NULL,
    nivel                 TEXT NOT NULL CHECK (nivel IN ('INSTRUMENTO', 'SUBTOTAL', 'TOTAL_SECCION', 'TOTAL')),
    UNIQUE (seccion, agrupacion, instrumento)
);
COMMENT ON TABLE banco_central.dim_instrumento_deuda IS 'Instrumentos y deudores de la deuda externa pública como los publica el BCE en el movimiento de la deuda (bonos, créditos comerciales, préstamos por deudor), con sus subtotales y totales. Los instrumentos cambian entre periodos (bonos que se emiten y se cancelan): se descubren en la carga, no se declaran.';
COMMENT ON COLUMN banco_central.dim_instrumento_deuda.instrumento_deuda_id IS 'Llave sustituta.';
COMMENT ON COLUMN banco_central.dim_instrumento_deuda.seccion IS 'Inversión de cartera, Créditos comerciales o Préstamos; TOTAL para el total general.';
COMMENT ON COLUMN banco_central.dim_instrumento_deuda.agrupacion IS 'Sector del subtotal que cierra el grupo en la hoja (Gobierno, Autoridades monetarias, Bancos, Otros sectores…). Para un subtotal, la sección; para los totales, TOTAL. Una fila sin subtotal propio toma su nombre si es un sector, o la sección.';
COMMENT ON COLUMN banco_central.dim_instrumento_deuda.instrumento IS 'Nombre como lo publica el BCE, sin las notas al pie (p. ej. Bonos Soberanos, PETROECUADOR, FMI). El mismo nombre puede repetirse en otra sección o agrupación (Gobierno es deudor en créditos comerciales y en préstamos).';
COMMENT ON COLUMN banco_central.dim_instrumento_deuda.nivel IS 'INSTRUMENTO (fila de detalle), SUBTOTAL (sector), TOTAL_SECCION o TOTAL (I + II + III). Para no sumar dos veces, sumar un solo nivel.';

CREATE TABLE IF NOT EXISTS banco_central.dim_concepto_deuda (
    concepto_deuda_id  SERIAL PRIMARY KEY,
    concepto           TEXT NOT NULL UNIQUE,
    nombre             TEXT NOT NULL
);
COMMENT ON TABLE banco_central.dim_concepto_deuda IS 'Columnas del movimiento de la deuda (saldo inicial, desembolsos, amortizaciones, costos financieros, ajustes, saldo final, atrasos). El encabezado del BCE cambió entre 2016 y 2020: las variantes son conceptos distintos (p. ej. DES_BYS, bienes y servicios, hasta 2020-II; DES_REF, refinanciados, desde 2020-III), no se asume que equivalgan.';
COMMENT ON COLUMN banco_central.dim_concepto_deuda.concepto_deuda_id IS 'Llave sustituta.';
COMMENT ON COLUMN banco_central.dim_concepto_deuda.concepto IS 'Código del concepto (SALDO_INICIAL, DES_TOT, AMO_TOT, CF_TOT, AJUSTES, SALDO_FINAL…).';
COMMENT ON COLUMN banco_central.dim_concepto_deuda.nombre IS 'Nombre del concepto.';

CREATE TABLE IF NOT EXISTS banco_central.fact_deuda_instrumento (
    fecha_id              INT NOT NULL REFERENCES ref.dim_fecha,
    periodicidad          TEXT NOT NULL CHECK (periodicidad IN ('TRIMESTRAL', 'ANUAL')),
    instrumento_deuda_id  INT NOT NULL REFERENCES banco_central.dim_instrumento_deuda,
    concepto_deuda_id     INT NOT NULL REFERENCES banco_central.dim_concepto_deuda,
    valor_musd            NUMERIC(20, 6) NOT NULL,
    fecha_publicacion     DATE NOT NULL,
    numero_publicacion    TEXT,
    source_file           TEXT NOT NULL,
    fecha_carga           TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, periodicidad, instrumento_deuda_id, concepto_deuda_id)
);
COMMENT ON TABLE banco_central.fact_deuda_instrumento IS 'Movimiento de la deuda externa pública por instrumento y deudor, por trimestre y año, en millones de USD (la fuente publica miles: valor / 1000). Los flujos son del periodo (el trimestre o el año), no acumulados. Último boletín publicado.';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.fecha_id IS 'Fin del trimestre, o 31-dic para el anual (AAAAMMDD). El saldo inicial es al cierre del periodo anterior.';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.periodicidad IS 'TRIMESTRAL o ANUAL, según la hoja.';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.instrumento_deuda_id IS 'Instrumento, subtotal o total (dim_instrumento_deuda).';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.concepto_deuda_id IS 'Columna del movimiento (dim_concepto_deuda).';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.valor_musd IS 'Valor en millones de USD.';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.numero_publicacion IS 'Boletín de balanza de pagos.';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.source_file IS 'Archivo de origen en data/raw.';
COMMENT ON COLUMN banco_central.fact_deuda_instrumento.fecha_carga IS 'Momento de la carga.';

CREATE OR REPLACE VIEW banco_central.vw_deuda_instrumento AS
SELECT d.fecha_id, d.fecha, f.periodicidad, i.seccion, i.agrupacion, i.instrumento, i.nivel,
       c.concepto, c.nombre AS nombre_concepto, f.valor_musd, f.numero_publicacion
FROM banco_central.fact_deuda_instrumento f
JOIN banco_central.dim_instrumento_deuda i USING (instrumento_deuda_id)
JOIN banco_central.dim_concepto_deuda c USING (concepto_deuda_id)
JOIN ref.dim_fecha d USING (fecha_id);
COMMENT ON VIEW banco_central.vw_deuda_instrumento IS 'Movimiento de la deuda externa pública por instrumento y deudor (millones de USD), en formato largo. Filtrar un solo nivel (INSTRUMENTO, SUBTOTAL, TOTAL_SECCION o TOTAL) para no sumar dos veces. Desde 2016, trimestral y anual.';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('MDE_K1', 'Cada periodo del movimiento de la deuda tiene el total I + II + III con saldo final', 'banco_central.fact_deuda_instrumento', 'ERROR',
 $q$SELECT DISTINCT f.fecha_id, f.periodicidad
    FROM banco_central.fact_deuda_instrumento f
    WHERE NOT EXISTS (SELECT 1 FROM banco_central.vw_deuda_instrumento t
                      WHERE t.fecha_id = f.fecha_id AND t.periodicidad = f.periodicidad
                        AND t.nivel = 'TOTAL' AND t.concepto = 'SALDO_FINAL')$q$),
('MDE_J1', 'Movimiento de la deuda: cada subtotal es la suma de sus instrumentos, cada total de sección la de sus subtotales y filas sueltas, y el total la de las secciones, ±0,002 musd', 'banco_central.fact_deuda_instrumento', 'WARN',
 $q$WITH v AS (
      SELECT f.fecha_id, f.periodicidad, i.seccion, i.agrupacion, i.instrumento, i.nivel, f.concepto_deuda_id, f.valor_musd
      FROM banco_central.fact_deuda_instrumento f
      JOIN banco_central.dim_instrumento_deuda i USING (instrumento_deuda_id)),
    subtotales AS (SELECT DISTINCT fecha_id, periodicidad, seccion, instrumento AS grupo FROM v WHERE nivel = 'SUBTOTAL'),
    -- Miembro: a qué fila suma cada fila (subtotal de su sector, total de su sección o total general).
    miembro AS (
      SELECT v.fecha_id, v.periodicidad, v.concepto_deuda_id, v.valor_musd,
             CASE WHEN s.grupo IS NOT NULL THEN 'SUBTOTAL' ELSE 'TOTAL_SECCION' END AS nivel_padre,
             CASE WHEN s.grupo IS NOT NULL THEN v.seccion ELSE v.seccion END AS seccion_padre,
             s.grupo AS grupo_padre
      FROM v LEFT JOIN subtotales s
        ON s.fecha_id = v.fecha_id AND s.periodicidad = v.periodicidad AND s.seccion = v.seccion AND s.grupo = v.agrupacion
      WHERE v.nivel = 'INSTRUMENTO'
      UNION ALL
      SELECT fecha_id, periodicidad, concepto_deuda_id, valor_musd, 'TOTAL_SECCION', seccion, NULL FROM v WHERE nivel = 'SUBTOTAL'
      UNION ALL
      SELECT fecha_id, periodicidad, concepto_deuda_id, valor_musd, 'TOTAL', NULL, NULL FROM v WHERE nivel = 'TOTAL_SECCION'),
    suma AS (
      SELECT fecha_id, periodicidad, concepto_deuda_id, nivel_padre, seccion_padre, grupo_padre, sum(valor_musd) AS suma
      FROM miembro GROUP BY 1, 2, 3, 4, 5, 6)
    SELECT p.fecha_id, p.periodicidad, p.nivel, p.seccion, p.instrumento, c.concepto, p.valor_musd, s.suma
    FROM v p
    JOIN suma s ON s.fecha_id = p.fecha_id AND s.periodicidad = p.periodicidad
     AND s.concepto_deuda_id = p.concepto_deuda_id AND s.nivel_padre = p.nivel
     AND (p.nivel = 'TOTAL' OR s.seccion_padre = p.seccion)
     AND (p.nivel <> 'SUBTOTAL' OR s.grupo_padre = p.instrumento)
    JOIN banco_central.dim_concepto_deuda c ON c.concepto_deuda_id = p.concepto_deuda_id
    WHERE p.nivel IN ('SUBTOTAL', 'TOTAL_SECCION', 'TOTAL')
      AND abs(p.valor_musd - s.suma) > 0.002$q$),
('MDE_T1', 'Movimiento de la deuda: el saldo final de la hoja anual es igual al de la hoja del IV trimestre, por sección, ±0,5 musd', 'banco_central.fact_deuda_instrumento', 'WARN',
 $q$SELECT a.fecha_id, a.seccion, a.instrumento, a.valor_musd AS anual, q.valor_musd AS iv_trimestre
    FROM banco_central.vw_deuda_instrumento a
    JOIN banco_central.vw_deuda_instrumento q
      ON q.fecha_id = a.fecha_id AND q.periodicidad = 'TRIMESTRAL' AND q.seccion = a.seccion
     AND q.agrupacion = a.agrupacion AND q.instrumento = a.instrumento AND q.concepto = a.concepto
    WHERE a.periodicidad = 'ANUAL' AND a.concepto = 'SALDO_FINAL' AND a.nivel IN ('TOTAL_SECCION', 'TOTAL')
      AND abs(a.valor_musd - q.valor_musd) > 0.5$q$)
ON CONFLICT (codigo) DO NOTHING;
