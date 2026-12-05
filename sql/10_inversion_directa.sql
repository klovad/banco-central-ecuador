-- BCE: inversión directa por rama y por país (docs/fuentes/bce_inversion_directa.md). La
-- fuente publica MILES de USD; se guarda en millones (valor / 1000).

CREATE TABLE IF NOT EXISTS staging_banco_central.inversion_directa (
    cuadro               TEXT NOT NULL CHECK (cuadro IN ('RAMA', 'PAIS')),
    nombre_reportado     TEXT NOT NULL,
    nombre_norm          TEXT NOT NULL,
    tipo                 TEXT NOT NULL CHECK (tipo IN ('RAMA', 'PAIS', 'REGION', 'AGREGADO')),
    agrupacion           TEXT NOT NULL,
    fecha                DATE NOT NULL,
    periodicidad         TEXT NOT NULL CHECK (periodicidad IN ('TRIMESTRAL', 'ANUAL')),
    flujo_neto_miles_usd NUMERIC(18, 3) NOT NULL,
    fecha_publicacion    DATE NOT NULL,
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (cuadro, nombre_reportado, fecha, periodicidad)
);

CREATE TABLE IF NOT EXISTS banco_central.dim_rama_bce (
    rama_bce_id    SERIAL PRIMARY KEY,
    rama_bce       TEXT NOT NULL UNIQUE,
    rama_bce_norm  TEXT NOT NULL UNIQUE,
    tipo           TEXT NOT NULL CHECK (tipo IN ('RAMA', 'AGREGADO'))
);
COMMENT ON TABLE banco_central.dim_rama_bce IS 'Ramas de actividad propias del BCE en la inversión directa (9 ramas y TOTAL). No son CIIU: la correspondencia con secciones CIIU 4 está en ref.puente_rama_bce_ciiu (empresas-ecuador), unida por rama_bce_norm.';
COMMENT ON COLUMN banco_central.dim_rama_bce.rama_bce_id IS 'Llave sustituta.';
COMMENT ON COLUMN banco_central.dim_rama_bce.rama_bce IS 'Rama como la publica el BCE, con la ortografía corregida (el archivo trae U+FFFD).';
COMMENT ON COLUMN banco_central.dim_rama_bce.rama_bce_norm IS 'Nombre normalizado (nucleo.texto.normalizar_nombre), llave de ref.puente_rama_bce_ciiu.';
COMMENT ON COLUMN banco_central.dim_rama_bce.tipo IS 'RAMA o AGREGADO (TOTAL).';

CREATE TABLE IF NOT EXISTS banco_central.fact_inversion_directa_rama (
    fecha_id           INT NOT NULL REFERENCES ref.dim_fecha,
    periodicidad       TEXT NOT NULL CHECK (periodicidad IN ('TRIMESTRAL', 'ANUAL')),
    rama_bce_id        INT NOT NULL REFERENCES banco_central.dim_rama_bce,
    flujo_neto_musd    NUMERIC(18, 6) NOT NULL,
    fecha_publicacion  DATE NOT NULL,
    source_file        TEXT NOT NULL,
    fecha_carga        TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, periodicidad, rama_bce_id)
);
COMMENT ON TABLE banco_central.fact_inversion_directa_rama IS 'Flujo neto de inversión directa en el Ecuador por rama de actividad del BCE, por trimestre y año, en millones de USD (la fuente publica miles: valor / 1000). Negativo = desinversión neta. Último valor publicado.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.fecha_id IS 'Fin de trimestre, o 31-dic para el anual (AAAAMMDD).';
COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.periodicidad IS 'TRIMESTRAL o ANUAL; los cuatro trimestres suman el año (regla IED_T2).';
COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.rama_bce_id IS 'Rama (dim_rama_bce); TOTAL = suma de las 9 ramas.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.flujo_neto_musd IS 'Flujo neto en millones de USD.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';
COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.source_file IS 'Archivo de origen en data/raw.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_rama.fecha_carga IS 'Momento de la carga.';

CREATE TABLE IF NOT EXISTS banco_central.fact_inversion_directa_pais (
    fecha_id             INT NOT NULL REFERENCES ref.dim_fecha,
    periodicidad         TEXT NOT NULL CHECK (periodicidad IN ('TRIMESTRAL', 'ANUAL')),
    pais_reportado_id    INT NOT NULL REFERENCES banco_central.dim_pais_reportado,
    agrupacion_id        INT NOT NULL REFERENCES banco_central.dim_pais_reportado,
    flujo_neto_musd      NUMERIC(18, 6) NOT NULL,
    fecha_publicacion    DATE NOT NULL,
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, periodicidad, pais_reportado_id)
);
COMMENT ON TABLE banco_central.fact_inversion_directa_pais IS 'Flujo neto de inversión directa en el Ecuador por país de origen, por trimestre y año, en millones de USD (la fuente publica miles). Mezcla países, regiones y agregados: para no sumar dos veces, sumar solo las filas sin miembros (vw_inversion_directa_pais.es_hoja) o los miembros de una agrupación.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.fecha_id IS 'Fin de trimestre, o 31-dic para el anual (AAAAMMDD).';
COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.periodicidad IS 'TRIMESTRAL o ANUAL.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.pais_reportado_id IS 'País, región o agregado como lo nombra el BCE (dim_pais_reportado).';
COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.agrupacion_id IS 'Región o agregado inmediato que contiene la fila en el cuadro (p. ej. COMUNIDAD ANDINA para Colombia, AMÉRICA para COMUNIDAD ANDINA, TOTAL para las regiones). TOTAL apunta a sí mismo. La regla IED_J1 verifica que cada agrupación sea la suma de sus miembros.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.flujo_neto_musd IS 'Flujo neto en millones de USD.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';
COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.source_file IS 'Archivo de origen en data/raw.';
COMMENT ON COLUMN banco_central.fact_inversion_directa_pais.fecha_carga IS 'Momento de la carga.';

CREATE OR REPLACE VIEW banco_central.vw_inversion_directa_rama AS
SELECT d.fecha_id, d.fecha, f.periodicidad, r.rama_bce, r.tipo, f.flujo_neto_musd,
       p.ciiu_secciones, p.correspondencia
FROM banco_central.fact_inversion_directa_rama f
JOIN banco_central.dim_rama_bce r USING (rama_bce_id)
JOIN ref.dim_fecha d USING (fecha_id)
LEFT JOIN (
    SELECT rama_bce_norm, string_agg(ciiu_seccion, ', ' ORDER BY ciiu_seccion) AS ciiu_secciones,
           CASE WHEN count(*) = 1 AND bool_and(correspondencia = 'EXACTA') THEN 'EXACTA' ELSE 'APROXIMADA' END AS correspondencia
    FROM ref.puente_rama_bce_ciiu GROUP BY rama_bce_norm
) p ON p.rama_bce_norm = r.rama_bce_norm;
COMMENT ON VIEW banco_central.vw_inversion_directa_rama IS 'Flujo neto de inversión directa por rama del BCE (millones de USD), con las secciones CIIU 4 que le corresponden según ref.puente_rama_bce_ciiu. correspondencia = EXACTA solo si la rama equivale a una única sección; las ramas que abarcan varias secciones no se reparten entre ellas (no se infiere la distribución).';

CREATE OR REPLACE VIEW banco_central.vw_inversion_directa_pais AS
SELECT d.fecha_id, d.fecha, f.periodicidad, p.nombre_reportado AS pais_reportado, p.tipo,
       a.nombre_reportado AS agrupacion, rp.alfa3 AS pais_alfa3, rp.nombre AS pais_nombre_iso,
       f.flujo_neto_musd,
       NOT EXISTS (SELECT 1 FROM banco_central.fact_inversion_directa_pais m
                   WHERE m.agrupacion_id = f.pais_reportado_id AND m.pais_reportado_id <> f.pais_reportado_id
                     AND m.fecha_id = f.fecha_id AND m.periodicidad = f.periodicidad) AS es_hoja
FROM banco_central.fact_inversion_directa_pais f
JOIN banco_central.dim_pais_reportado p ON p.pais_reportado_id = f.pais_reportado_id
JOIN banco_central.dim_pais_reportado a ON a.pais_reportado_id = f.agrupacion_id
LEFT JOIN ref.dim_pais rp ON rp.pais_id = p.pais_id
JOIN ref.dim_fecha d ON d.fecha_id = f.fecha_id;
COMMENT ON VIEW banco_central.vw_inversion_directa_pais IS 'Flujo neto de inversión directa por país de origen (millones de USD), con su agrupación en el cuadro y el país ISO (ref.dim_pais). es_hoja = la fila no tiene miembros: sumar solo esas filas da el TOTAL sin contar dos veces. Venezuela aparece en la Comunidad Andina hasta 2006-I y luego en resto de América con otro nombre (nota de la fuente).';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('IED_K1', 'Cada periodo de la inversión directa tiene el TOTAL por rama y por país', 'banco_central.fact_inversion_directa_pais', 'ERROR',
 $q$SELECT coalesce(r.fecha_id, p.fecha_id) AS fecha_id, coalesce(r.periodicidad, p.periodicidad) AS periodicidad
    FROM (SELECT f.fecha_id, f.periodicidad FROM banco_central.fact_inversion_directa_rama f
          JOIN banco_central.dim_rama_bce d USING (rama_bce_id) WHERE d.rama_bce = 'TOTAL') r
    FULL JOIN (SELECT f.fecha_id, f.periodicidad FROM banco_central.fact_inversion_directa_pais f
               JOIN banco_central.dim_pais_reportado d USING (pais_reportado_id) WHERE d.nombre_reportado = 'TOTAL') p
      USING (fecha_id, periodicidad)
    WHERE r.fecha_id IS NULL OR p.fecha_id IS NULL$q$),
('IED_J1', 'Inversión directa: cada agrupación (región, TOTAL) es la suma de sus miembros, y el TOTAL por rama la de las 9 ramas, ±0,5 musd', 'banco_central.fact_inversion_directa_pais', 'WARN',
 $q$SELECT 'PAIS' AS cuadro, g.fecha_id, g.periodicidad, a.nombre_reportado AS agrupacion, g.flujo_neto_musd AS valor, sum(m.flujo_neto_musd) AS suma
    FROM banco_central.fact_inversion_directa_pais g
    JOIN banco_central.dim_pais_reportado a ON a.pais_reportado_id = g.pais_reportado_id
    JOIN banco_central.fact_inversion_directa_pais m
      ON m.agrupacion_id = g.pais_reportado_id AND m.pais_reportado_id <> g.pais_reportado_id
     AND m.fecha_id = g.fecha_id AND m.periodicidad = g.periodicidad
    GROUP BY g.fecha_id, g.periodicidad, a.nombre_reportado, g.flujo_neto_musd
    HAVING abs(g.flujo_neto_musd - sum(m.flujo_neto_musd)) > 0.5
    UNION ALL
    SELECT 'RAMA', t.fecha_id, t.periodicidad, 'TOTAL', t.flujo_neto_musd, sum(f.flujo_neto_musd)
    FROM banco_central.fact_inversion_directa_rama t
    JOIN banco_central.dim_rama_bce dt ON dt.rama_bce_id = t.rama_bce_id AND dt.tipo = 'AGREGADO'
    JOIN banco_central.fact_inversion_directa_rama f ON f.fecha_id = t.fecha_id AND f.periodicidad = t.periodicidad
    JOIN banco_central.dim_rama_bce df ON df.rama_bce_id = f.rama_bce_id AND df.tipo = 'RAMA'
    GROUP BY t.fecha_id, t.periodicidad, t.flujo_neto_musd
    HAVING abs(t.flujo_neto_musd - sum(f.flujo_neto_musd)) > 0.5$q$),
('IED_T2', 'Inversión directa: los cuatro trimestres suman el año, ±0,5 musd', 'banco_central.fact_inversion_directa_pais', 'WARN',
 $q$SELECT 'PAIS' AS cuadro, a.pais_reportado_id AS id, a.fecha_id, a.flujo_neto_musd AS anual, sum(t.flujo_neto_musd) AS trimestres
    FROM banco_central.fact_inversion_directa_pais a
    JOIN ref.dim_fecha da ON da.fecha_id = a.fecha_id
    JOIN banco_central.fact_inversion_directa_pais t ON t.pais_reportado_id = a.pais_reportado_id AND t.periodicidad = 'TRIMESTRAL'
    JOIN ref.dim_fecha dt ON dt.fecha_id = t.fecha_id AND dt.anio = da.anio
    WHERE a.periodicidad = 'ANUAL'
    GROUP BY a.pais_reportado_id, a.fecha_id, a.flujo_neto_musd
    HAVING count(*) = 4 AND abs(a.flujo_neto_musd - sum(t.flujo_neto_musd)) > 0.5
    UNION ALL
    SELECT 'RAMA', a.rama_bce_id, a.fecha_id, a.flujo_neto_musd, sum(t.flujo_neto_musd)
    FROM banco_central.fact_inversion_directa_rama a
    JOIN ref.dim_fecha da ON da.fecha_id = a.fecha_id
    JOIN banco_central.fact_inversion_directa_rama t ON t.rama_bce_id = a.rama_bce_id AND t.periodicidad = 'TRIMESTRAL'
    JOIN ref.dim_fecha dt ON dt.fecha_id = t.fecha_id AND dt.anio = da.anio
    WHERE a.periodicidad = 'ANUAL'
    GROUP BY a.rama_bce_id, a.fecha_id, a.flujo_neto_musd
    HAVING count(*) = 4 AND abs(a.flujo_neto_musd - sum(t.flujo_neto_musd)) > 0.5$q$),
('IED_C1', 'El TOTAL de inversión directa por rama, el TOTAL por país y la inversión directa (pasivos) de la BdP normalizada coinciden, ±0,5 musd', 'banco_central.fact_inversion_directa_pais', 'WARN',
 $q$SELECT p.fecha_id, p.periodicidad, p.flujo_neto_musd AS total_pais, r.flujo_neto_musd AS total_rama, b.valor_musd AS bdp
    FROM banco_central.fact_inversion_directa_pais p
    JOIN banco_central.dim_pais_reportado dp ON dp.pais_reportado_id = p.pais_reportado_id AND dp.nombre_reportado = 'TOTAL'
    JOIN banco_central.fact_inversion_directa_rama r ON r.fecha_id = p.fecha_id AND r.periodicidad = p.periodicidad
    JOIN banco_central.dim_rama_bce dr ON dr.rama_bce_id = r.rama_bce_id AND dr.tipo = 'AGREGADO'
    LEFT JOIN banco_central.vw_cuadro_valor b
      ON b.codigo_cuadro = 'BDP_NORMALIZADA' AND b.codigo_rubro = 'CF.P.ID'
     AND b.fecha_id = p.fecha_id AND b.periodicidad = p.periodicidad
    WHERE abs(p.flujo_neto_musd - r.flujo_neto_musd) > 0.5
       OR abs(p.flujo_neto_musd - b.valor_musd) > 0.5$q$),
('IED_F1', 'Frescura: el último trimestre de inversión directa tiene menos de 200 días', 'banco_central.fact_inversion_directa_pais', 'WARN',
 $q$SELECT max(d.fecha) AS ultimo_trimestre
    FROM banco_central.fact_inversion_directa_pais f JOIN ref.dim_fecha d USING (fecha_id)
    WHERE f.periodicidad = 'TRIMESTRAL'
    HAVING max(d.fecha) < current_date - 200$q$),
('IED_R1', 'Toda rama del BCE tiene correspondencia en ref.puente_rama_bce_ciiu; si no, pedirla a empresas-ecuador', 'banco_central.dim_rama_bce', 'WARN',
 $q$SELECT r.rama_bce, r.rama_bce_norm FROM banco_central.dim_rama_bce r
    WHERE r.tipo = 'RAMA'
      AND NOT EXISTS (SELECT 1 FROM ref.puente_rama_bce_ciiu p WHERE p.rama_bce_norm = r.rama_bce_norm)$q$)
ON CONFLICT (codigo) DO NOTHING;
