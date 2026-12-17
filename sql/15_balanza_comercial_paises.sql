-- BCE: balanza comercial por países (docs/fuentes/bce_balanza_comercial_paises.md): FOB
-- acumulado del año por país, de los mapas del informe mensual.

ALTER TABLE banco_central.dim_pais_reportado ADD COLUMN IF NOT EXISTS alfa3_fuente TEXT;
COMMENT ON COLUMN banco_central.dim_pais_reportado.alfa3_fuente IS 'Código ISO 3166-1 alfa-3 cuando la fuente lo publica (balanza comercial por países). Si está, la resolución usa ref.dim_pais.alfa3; si no, ref.alias_pais por nombre.';

CREATE TABLE IF NOT EXISTS staging_banco_central.comercio_pais (
    corte                DATE NOT NULL,
    flujo                TEXT NOT NULL CHECK (flujo IN ('EXPORTACION', 'IMPORTACION')),
    grupo                TEXT NOT NULL CHECK (grupo IN ('TOTAL', 'PETROLERA', 'NO_PETROLERA')),
    pais                 TEXT NOT NULL,
    pais_norm            TEXT NOT NULL,
    tipo                 TEXT NOT NULL CHECK (tipo IN ('PAIS', 'AGREGADO')),
    alfa3                TEXT,
    fob_acum_musd        NUMERIC(18, 6) NOT NULL,
    fecha_publicacion    DATE NOT NULL,
    numero_publicacion   TEXT NOT NULL,
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (corte, flujo, grupo, pais)
);

CREATE TABLE IF NOT EXISTS banco_central.fact_comercio_pais (
    fecha_id            INT NOT NULL REFERENCES ref.dim_fecha,
    flujo               TEXT NOT NULL CHECK (flujo IN ('EXPORTACION', 'IMPORTACION')),
    grupo               TEXT NOT NULL CHECK (grupo IN ('TOTAL', 'PETROLERA', 'NO_PETROLERA')),
    pais_reportado_id   INT NOT NULL REFERENCES banco_central.dim_pais_reportado,
    fob_acum_musd       NUMERIC(18, 6) NOT NULL,
    fecha_publicacion   DATE NOT NULL,
    numero_publicacion  TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    fecha_carga         TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, flujo, grupo, pais_reportado_id)
);
COMMENT ON TABLE banco_central.fact_comercio_pais IS 'Exportaciones (por destino) e importaciones (por origen) de bienes por país, FOB en millones de USD ACUMULADO DEL AÑO hasta el mes del corte (enero–mes), como lo publican los mapas del informe de balanza comercial por países. No se resta para obtener el mes (BC5). Desde los informes HTML (2025-11 en adelante).';
COMMENT ON COLUMN banco_central.fact_comercio_pais.fecha_id IS 'Corte: fin del último mes del acumulado (AAAAMMDD).';
COMMENT ON COLUMN banco_central.fact_comercio_pais.flujo IS 'EXPORTACION (país de destino) o IMPORTACION (país de origen).';
COMMENT ON COLUMN banco_central.fact_comercio_pais.grupo IS 'TOTAL, PETROLERA o NO_PETROLERA; petroleras + no petroleras = total (regla COM_J1).';
COMMENT ON COLUMN banco_central.fact_comercio_pais.pais_reportado_id IS 'País (dim_pais_reportado), resuelto por el código alfa-3 que trae la fuente o por alias. Aguas internacionales, no definido y sin estadísticas son AGREGADO.';
COMMENT ON COLUMN banco_central.fact_comercio_pais.fob_acum_musd IS 'Valor FOB acumulado del año, millones de USD.';
COMMENT ON COLUMN banco_central.fact_comercio_pais.fecha_publicacion IS 'Fecha de publicación del informe (Last-Modified del servidor).';
COMMENT ON COLUMN banco_central.fact_comercio_pais.numero_publicacion IS 'Informe de origen (ebcaAAAAMM: año y mes de publicación, no del corte). Si dos informes traen el mismo corte, queda el más reciente.';
COMMENT ON COLUMN banco_central.fact_comercio_pais.source_file IS 'Archivo de origen en data/raw.';
COMMENT ON COLUMN banco_central.fact_comercio_pais.fecha_carga IS 'Momento de la carga.';

CREATE OR REPLACE VIEW banco_central.vw_comercio_pais AS
SELECT d.fecha_id, d.fecha AS corte, f.flujo, f.grupo, p.nombre_reportado AS pais, p.tipo,
       rp.alfa3 AS pais_alfa3, rp.nombre AS pais_nombre_iso, f.fob_acum_musd, f.numero_publicacion
FROM banco_central.fact_comercio_pais f
JOIN banco_central.dim_pais_reportado p USING (pais_reportado_id)
LEFT JOIN ref.dim_pais rp ON rp.pais_id = p.pais_id
JOIN ref.dim_fecha d USING (fecha_id);
COMMENT ON VIEW banco_central.vw_comercio_pais IS 'Exportaciones por destino e importaciones por origen de bienes, FOB acumulado del año (enero–corte) en millones de USD, por país con su código ISO. Fuente: BCE, balanza comercial por países (mapas del informe).';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('COM_J1', 'Comercio por países: petroleras + no petroleras = total, por corte y flujo, ±0,5 musd', 'banco_central.fact_comercio_pais', 'WARN',
 $q$SELECT fecha_id, flujo,
           sum(fob_acum_musd) FILTER (WHERE grupo = 'TOTAL') AS total,
           sum(fob_acum_musd) FILTER (WHERE grupo <> 'TOTAL') AS petroleras_mas_no_petroleras
    FROM banco_central.fact_comercio_pais
    GROUP BY fecha_id, flujo
    HAVING count(DISTINCT grupo) = 3
       AND abs(sum(fob_acum_musd) FILTER (WHERE grupo = 'TOTAL') - sum(fob_acum_musd) FILTER (WHERE grupo <> 'TOTAL')) > 0.5$q$),
('COM_C1', 'Comercio por países: exportaciones e importaciones totales acumuladas a fin de trimestre = mercancías según la SENAE del cuadro BIENES (suma de los trimestres del año), ±1 musd', 'banco_central.fact_comercio_pais', 'WARN',
 $q$WITH c AS (
      SELECT f.fecha_id, d.fecha, d.anio, f.flujo, sum(f.fob_acum_musd) AS comercio
      FROM banco_central.fact_comercio_pais f JOIN ref.dim_fecha d USING (fecha_id)
      WHERE f.grupo = 'TOTAL' AND d.mes IN (3, 6, 9, 12)
      GROUP BY f.fecha_id, d.fecha, d.anio, f.flujo),
    b AS (
      SELECT d.anio, v.fecha, CASE v.codigo_rubro WHEN 'X.SENAE' THEN 'EXPORTACION' ELSE 'IMPORTACION' END AS flujo, v.valor_musd
      FROM banco_central.vw_cuadro_valor v JOIN ref.dim_fecha d USING (fecha_id)
      WHERE v.codigo_cuadro = 'BIENES' AND v.codigo_rubro IN ('X.SENAE', 'M.SENAE') AND v.periodicidad = 'TRIMESTRAL')
    SELECT c.fecha_id, c.flujo, c.comercio, sum(b.valor_musd) AS bienes_senae
    FROM c JOIN b ON b.anio = c.anio AND b.flujo = c.flujo AND b.fecha <= c.fecha
    GROUP BY c.fecha_id, c.flujo, c.comercio
    HAVING count(*) = extract(month FROM max(c.fecha))::int / 3
       AND abs(c.comercio - sum(b.valor_musd)) > 1$q$),
('COM_F1', 'Frescura: el último corte del comercio por países tiene menos de 120 días', 'banco_central.fact_comercio_pais', 'WARN',
 $q$SELECT max(d.fecha) AS ultimo_corte
    FROM banco_central.fact_comercio_pais f JOIN ref.dim_fecha d USING (fecha_id)
    HAVING max(d.fecha) < current_date - 120$q$)
ON CONFLICT (codigo) DO NOTHING;
