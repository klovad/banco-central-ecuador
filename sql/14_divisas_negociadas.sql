-- BCE: divisas negociadas por el sistema financiero privado (docs/fuentes/bce_divisas_negociadas.md).

CREATE TABLE IF NOT EXISTS staging_banco_central.divisas_negociadas (
    fecha                DATE NOT NULL,
    periodicidad         TEXT NOT NULL CHECK (periodicidad IN ('MENSUAL', 'TRIMESTRAL', 'ANUAL')),
    moneda               TEXT NOT NULL,
    nombre_moneda        TEXT NOT NULL,
    operacion            TEXT NOT NULL CHECK (operacion IN ('COMPRA', 'VENTA')),
    valor_moneda         NUMERIC(24, 2),
    valor_usd            NUMERIC(20, 2) NOT NULL,
    fecha_publicacion    DATE NOT NULL,
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha, periodicidad, moneda, operacion)
);

CREATE TABLE IF NOT EXISTS banco_central.dim_moneda (
    moneda_id   SERIAL PRIMARY KEY,
    codigo_iso  TEXT NOT NULL UNIQUE,
    nombre      TEXT NOT NULL
);
COMMENT ON TABLE banco_central.dim_moneda IS 'Monedas extranjeras negociadas, por su código ISO 4217 tal como lo trae la etiqueta del BCE (EURO (EUR)); TOTAL para la fila de total en USD.';
COMMENT ON COLUMN banco_central.dim_moneda.moneda_id IS 'Llave sustituta.';
COMMENT ON COLUMN banco_central.dim_moneda.codigo_iso IS 'Código ISO 4217 (EUR, COP, JPY…) o TOTAL.';
COMMENT ON COLUMN banco_central.dim_moneda.nombre IS 'Nombre como lo publica el BCE en el periodo más reciente (EURO, PESO COLOMBIANO…).';

CREATE TABLE IF NOT EXISTS banco_central.fact_divisas_negociadas (
    fecha_id           INT NOT NULL REFERENCES ref.dim_fecha,
    periodicidad       TEXT NOT NULL CHECK (periodicidad IN ('MENSUAL', 'TRIMESTRAL', 'ANUAL')),
    moneda_id          INT NOT NULL REFERENCES banco_central.dim_moneda,
    operacion          TEXT NOT NULL CHECK (operacion IN ('COMPRA', 'VENTA')),
    valor_moneda       NUMERIC(24, 2),
    valor_usd          NUMERIC(20, 2) NOT NULL,
    fecha_publicacion  DATE NOT NULL,
    source_file        TEXT NOT NULL,
    fecha_carga        TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, periodicidad, moneda_id, operacion)
);
COMMENT ON TABLE banco_central.fact_divisas_negociadas IS 'Compras y ventas de divisas de las entidades financieras privadas, por moneda, mes, trimestre y año. Agregado del sistema (sin detalle por entidad). La cotización implícita (valor_usd / valor_moneda) no se guarda (derivada).';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.fecha_id IS 'Fin del mes, del trimestre o 31-dic (AAAAMMDD).';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.periodicidad IS 'MENSUAL, TRIMESTRAL o ANUAL, según la página publicada (el BCE publica las tres por separado).';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.moneda_id IS 'Moneda (dim_moneda); TOTAL = total en USD de la página.';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.operacion IS 'COMPRA o VENTA de la divisa por las entidades financieras.';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.valor_moneda IS 'Monto en la moneda extranjera (unidades, no millones). NULL en TOTAL.';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.valor_usd IS 'Monto en USD (unidades, no millones).';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.fecha_publicacion IS 'Fecha del archivo descargado.';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.source_file IS 'Archivo de origen en data/raw.';
COMMENT ON COLUMN banco_central.fact_divisas_negociadas.fecha_carga IS 'Momento de la carga.';

CREATE OR REPLACE VIEW banco_central.vw_divisas_negociadas AS
SELECT d.fecha_id, d.fecha, f.periodicidad, m.codigo_iso AS moneda, m.nombre AS nombre_moneda,
       f.operacion, f.valor_moneda, f.valor_usd
FROM banco_central.fact_divisas_negociadas f
JOIN banco_central.dim_moneda m USING (moneda_id)
JOIN ref.dim_fecha d USING (fecha_id);
COMMENT ON VIEW banco_central.vw_divisas_negociadas IS 'Compras y ventas de divisas del sistema financiero privado por moneda (montos en la moneda y en USD, no en millones), mensual desde 2010 y trimestral y anual. Moneda TOTAL = total en USD. Fuente: BCE (EFI).';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('DIV_K1', 'Cada periodo de divisas negociadas tiene el TOTAL de compras y de ventas', 'banco_central.fact_divisas_negociadas', 'ERROR',
 $q$SELECT fecha_id, periodicidad
    FROM banco_central.vw_divisas_negociadas
    GROUP BY fecha_id, periodicidad
    HAVING count(*) FILTER (WHERE moneda = 'TOTAL') <> 2$q$),
('DIV_J1', 'Divisas: la suma de las monedas en USD es el TOTAL, ±10 USD', 'banco_central.fact_divisas_negociadas', 'WARN',
 $q$SELECT fecha_id, periodicidad, operacion,
           max(valor_usd) FILTER (WHERE moneda = 'TOTAL') AS total,
           sum(valor_usd) FILTER (WHERE moneda <> 'TOTAL') AS suma
    FROM banco_central.vw_divisas_negociadas
    GROUP BY fecha_id, periodicidad, operacion
    HAVING abs(max(valor_usd) FILTER (WHERE moneda = 'TOTAL') - sum(valor_usd) FILTER (WHERE moneda <> 'TOTAL')) > 10$q$),
('DIV_T1', 'Divisas: el TOTAL de los tres meses es el del trimestre y el de los cuatro trimestres el del año, ±1.000 USD', 'banco_central.fact_divisas_negociadas', 'WARN',
 $q$WITH t AS (
      SELECT v.fecha_id, v.periodicidad, v.operacion, v.valor_usd, d.anio, d.trimestre
      FROM banco_central.vw_divisas_negociadas v JOIN ref.dim_fecha d USING (fecha_id)
      WHERE v.moneda = 'TOTAL')
    SELECT q.fecha_id, q.periodicidad, q.operacion, q.valor_usd, sum(s.valor_usd) AS suma, count(*) AS partes
    FROM t q
    JOIN t s ON s.operacion = q.operacion AND s.anio = q.anio
     AND ((q.periodicidad = 'TRIMESTRAL' AND s.periodicidad = 'MENSUAL' AND s.trimestre = q.trimestre)
       OR (q.periodicidad = 'ANUAL' AND s.periodicidad = 'TRIMESTRAL'))
    GROUP BY q.fecha_id, q.periodicidad, q.operacion, q.valor_usd
    HAVING count(*) = CASE q.periodicidad WHEN 'TRIMESTRAL' THEN 3 ELSE 4 END
       AND abs(q.valor_usd - sum(s.valor_usd)) > 1000$q$),
('DIV_F1', 'Frescura: el último mes de divisas negociadas tiene menos de 100 días', 'banco_central.fact_divisas_negociadas', 'WARN',
 $q$SELECT max(fecha) AS ultimo_mes FROM banco_central.vw_divisas_negociadas
    WHERE periodicidad = 'MENSUAL'
    HAVING max(fecha) < current_date - 100$q$)
ON CONFLICT (codigo) DO NOTHING;
