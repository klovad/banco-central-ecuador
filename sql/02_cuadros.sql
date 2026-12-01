-- Cuadros jerárquicos del BCE (decisión BC3, docs/modelo.md): un staging y un hecho
-- genéricos para todos los reportes en formato de presentación (reservas, panoramas,
-- oferta monetaria, balanza de pagos, deuda). Cada fuente registra sus cuadros en
-- dim_cuadro con su propia migración; los rubros salen del archivo.

-- Staging: rubros (árbol) y valores tal como salen del parser, por cuadro.
CREATE TABLE IF NOT EXISTS staging_banco_central.cuadro_rubro (
    codigo_cuadro        TEXT NOT NULL,
    codigo_rubro         TEXT NOT NULL,
    etiqueta             TEXT NOT NULL,
    etiqueta_original    TEXT NOT NULL,
    nivel                SMALLINT NOT NULL CHECK (nivel >= 0),
    codigo_padre         TEXT,
    orden                INT NOT NULL,
    signo                SMALLINT NOT NULL DEFAULT 1 CHECK (signo IN (-1, 1)),
    notas_pie            TEXT,
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (codigo_cuadro, codigo_rubro)
);

CREATE TABLE IF NOT EXISTS staging_banco_central.cuadro_valor (
    codigo_cuadro        TEXT NOT NULL,
    codigo_rubro         TEXT NOT NULL,
    fecha                DATE NOT NULL,
    periodicidad         TEXT NOT NULL CHECK (periodicidad IN ('MENSUAL', 'TRIMESTRAL', 'ANUAL')),
    valor_musd           NUMERIC(20, 6) NOT NULL,
    estado_cifra         TEXT NOT NULL CHECK (estado_cifra IN ('provisional', 'semidefinitiva', 'definitiva')),
    fecha_publicacion    DATE NOT NULL,
    numero_publicacion   TEXT,
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (codigo_cuadro, codigo_rubro, fecha, periodicidad),
    FOREIGN KEY (codigo_cuadro, codigo_rubro) REFERENCES staging_banco_central.cuadro_rubro
);

-- Consumo
CREATE TABLE IF NOT EXISTS banco_central.dim_cuadro (
    cuadro_id      SERIAL PRIMARY KEY,
    codigo_cuadro  TEXT NOT NULL UNIQUE,
    titulo         TEXT NOT NULL,
    fuente         TEXT NOT NULL,
    archivo        TEXT NOT NULL,
    hoja           TEXT NOT NULL,
    metodologia    TEXT,
    unidad_origen  TEXT NOT NULL,
    frecuencias    TEXT NOT NULL,
    naturaleza     TEXT NOT NULL CHECK (naturaleza IN ('SALDO', 'FLUJO')),
    nota           TEXT
);
COMMENT ON TABLE banco_central.dim_cuadro IS 'Cuadros publicados por el BCE que se cargan en fact_cuadro_periodo. Uno por reporte lógico; cada fuente registra los suyos en su migración.';
COMMENT ON COLUMN banco_central.dim_cuadro.codigo_cuadro IS 'Código estable del cuadro (p. ej. RESERVAS_INTERNACIONALES).';
COMMENT ON COLUMN banco_central.dim_cuadro.titulo IS 'Título del cuadro tal como lo publica el BCE.';
COMMENT ON COLUMN banco_central.dim_cuadro.fuente IS 'Fuente de este repo que lo carga (meta_banco_central.source_files.fuente).';
COMMENT ON COLUMN banco_central.dim_cuadro.archivo IS 'Nombre del archivo publicado.';
COMMENT ON COLUMN banco_central.dim_cuadro.hoja IS 'Hoja u hojas del archivo de donde sale.';
COMMENT ON COLUMN banco_central.dim_cuadro.metodologia IS 'Metodología o norma que declara la fuente.';
COMMENT ON COLUMN banco_central.dim_cuadro.unidad_origen IS 'Unidad publicada por la fuente; en el hecho todo queda en millones de USD (BC4).';
COMMENT ON COLUMN banco_central.dim_cuadro.frecuencias IS 'Periodicidades publicadas (MENSUAL, TRIMESTRAL, ANUAL).';
COMMENT ON COLUMN banco_central.dim_cuadro.naturaleza IS 'SALDO (fin de periodo) o FLUJO (acumulado en el periodo). Define cómo cuadran anual y subperiodos (regla BCE_T1).';
COMMENT ON COLUMN banco_central.dim_cuadro.nota IS 'Notas metodológicas de la fuente, resumidas.';

CREATE TABLE IF NOT EXISTS banco_central.dim_rubro (
    rubro_id           SERIAL PRIMARY KEY,
    cuadro_id          INT NOT NULL REFERENCES banco_central.dim_cuadro,
    codigo_rubro       TEXT NOT NULL,
    etiqueta           TEXT NOT NULL,
    etiqueta_original  TEXT NOT NULL,
    nivel              SMALLINT NOT NULL CHECK (nivel >= 0),
    rubro_padre_id     INT REFERENCES banco_central.dim_rubro,
    orden              INT NOT NULL,
    signo              SMALLINT NOT NULL DEFAULT 1 CHECK (signo IN (-1, 1)),
    notas_pie          TEXT,
    UNIQUE (cuadro_id, codigo_rubro)
);
COMMENT ON TABLE banco_central.dim_rubro IS 'Líneas de cada cuadro del BCE con su jerarquía. Se registran desde el archivo; un rubro nuevo aparece en la siguiente carga.';
COMMENT ON COLUMN banco_central.dim_rubro.cuadro_id IS 'Cuadro al que pertenece (dim_cuadro).';
COMMENT ON COLUMN banco_central.dim_rubro.codigo_rubro IS 'Código reconstruido del prefijo de la etiqueta (1, 1.1, I.c.1.2) o asignado por el parser para totales y columnas (RI, RMI).';
COMMENT ON COLUMN banco_central.dim_rubro.etiqueta IS 'Etiqueta limpia: sin prefijo numérico, fórmula ni notas al pie.';
COMMENT ON COLUMN banco_central.dim_rubro.etiqueta_original IS 'Etiqueta literal de la fuente (sin espacios sobrantes).';
COMMENT ON COLUMN banco_central.dim_rubro.nivel IS '0 = total del cuadro; 1, 2, ... = profundidad en el árbol.';
COMMENT ON COLUMN banco_central.dim_rubro.rubro_padre_id IS 'Rubro del que es componente; NULL solo en el total del cuadro (atributo de dimensión, no llave de hecho).';
COMMENT ON COLUMN banco_central.dim_rubro.orden IS 'Posición en el cuadro publicado.';
COMMENT ON COLUMN banco_central.dim_rubro.signo IS '+1 o -1: cómo suma a su padre (p. ej. los pasivos restan de la reserva monetaria neta).';
COMMENT ON COLUMN banco_central.dim_rubro.notas_pie IS 'Marcas de nota al pie separadas de la etiqueta, p. ej. (***).';

CREATE TABLE IF NOT EXISTS banco_central.fact_cuadro_periodo (
    fecha_id            INT NOT NULL REFERENCES ref.dim_fecha,
    rubro_id            INT NOT NULL REFERENCES banco_central.dim_rubro,
    periodicidad        TEXT NOT NULL CHECK (periodicidad IN ('MENSUAL', 'TRIMESTRAL', 'ANUAL')),
    valor_musd          NUMERIC(20, 6) NOT NULL,
    estado_cifra        TEXT NOT NULL CHECK (estado_cifra IN ('provisional', 'semidefinitiva', 'definitiva')),
    fecha_publicacion   DATE NOT NULL,
    numero_publicacion  TEXT,
    source_file         TEXT NOT NULL,
    fecha_carga         TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, rubro_id, periodicidad)
);
CREATE INDEX IF NOT EXISTS fact_cuadro_periodo_rubro_idx ON banco_central.fact_cuadro_periodo (rubro_id, periodicidad, fecha_id);
COMMENT ON TABLE banco_central.fact_cuadro_periodo IS 'Valor de cada rubro de los cuadros del BCE por periodo, en millones de USD. Guarda todas las periodicidades que publica la fuente. Último valor publicado (las revisiones quedan en staging por el CDC).';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.fecha_id IS 'Último día del periodo (AAAAMMDD): fin de mes, de trimestre o 31-dic.';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.rubro_id IS 'Rubro (dim_rubro), que determina el cuadro.';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.periodicidad IS 'MENSUAL, TRIMESTRAL o ANUAL, según la columna publicada.';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.valor_musd IS 'Millones de USD. Las celdas que la fuente deja vacías o con "-" no generan fila.';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.estado_cifra IS 'provisional cuando la fuente lo marca; si no, definitiva.';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.numero_publicacion IS 'Número de boletín o fecha del reporte semanal, cuando la fuente lo trae.';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.source_file IS 'Archivo de origen, relativo a data/raw/.';
COMMENT ON COLUMN banco_central.fact_cuadro_periodo.fecha_carga IS 'Momento de la carga.';

CREATE OR REPLACE VIEW banco_central.vw_cuadro_valor AS
SELECT c.codigo_cuadro, c.titulo AS cuadro, r.codigo_rubro, r.etiqueta, r.nivel,
       p.codigo_rubro AS codigo_padre, f.fecha_id, d.fecha, f.periodicidad, f.valor_musd,
       f.estado_cifra, f.fecha_publicacion
FROM banco_central.fact_cuadro_periodo f
JOIN banco_central.dim_rubro r USING (rubro_id)
JOIN banco_central.dim_cuadro c USING (cuadro_id)
LEFT JOIN banco_central.dim_rubro p ON p.rubro_id = r.rubro_padre_id
JOIN ref.dim_fecha d USING (fecha_id);
COMMENT ON VIEW banco_central.vw_cuadro_valor IS 'fact_cuadro_periodo con cuadro, rubro, padre y fecha legibles. Punto de partida para consultas ad hoc.';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('BCE_J1', 'En cada periodo, los componentes (con su signo) suman al rubro padre, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT c.codigo_cuadro, p.codigo_rubro, f.fecha_id, f.periodicidad, f.valor_musd AS padre,
           sum(h.signo * fh.valor_musd) AS suma_componentes
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro p ON p.rubro_id = f.rubro_id
    JOIN banco_central.dim_cuadro c ON c.cuadro_id = p.cuadro_id
    JOIN banco_central.dim_rubro h ON h.rubro_padre_id = p.rubro_id
    JOIN banco_central.fact_cuadro_periodo fh
      ON fh.rubro_id = h.rubro_id AND fh.fecha_id = f.fecha_id AND fh.periodicidad = f.periodicidad
    GROUP BY c.codigo_cuadro, p.codigo_rubro, f.fecha_id, f.periodicidad, f.valor_musd
    HAVING abs(f.valor_musd - sum(h.signo * fh.valor_musd)) > 0.5$q$),
('BCE_T1', 'Saldos: el valor anual es igual al de diciembre (o al IV trimestre), ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT c.codigo_cuadro, r.codigo_rubro, a.fecha_id, a.valor_musd AS anual, s.valor_musd AS cierre, s.periodicidad
    FROM banco_central.fact_cuadro_periodo a
    JOIN banco_central.dim_rubro r ON r.rubro_id = a.rubro_id
    JOIN banco_central.dim_cuadro c ON c.cuadro_id = r.cuadro_id AND c.naturaleza = 'SALDO'
    JOIN banco_central.fact_cuadro_periodo s
      ON s.rubro_id = a.rubro_id AND s.fecha_id = a.fecha_id AND s.periodicidad IN ('MENSUAL', 'TRIMESTRAL')
    WHERE a.periodicidad = 'ANUAL' AND abs(a.valor_musd - s.valor_musd) > 0.5$q$),
('BCE_T2', 'Flujos: los cuatro trimestres suman el anual, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT c.codigo_cuadro, r.codigo_rubro, a.fecha_id, a.valor_musd AS anual, sum(t.valor_musd) AS trimestres
    FROM banco_central.fact_cuadro_periodo a
    JOIN banco_central.dim_rubro r ON r.rubro_id = a.rubro_id
    JOIN banco_central.dim_cuadro c ON c.cuadro_id = r.cuadro_id AND c.naturaleza = 'FLUJO'
    JOIN banco_central.fact_cuadro_periodo t
      ON t.rubro_id = a.rubro_id AND t.periodicidad = 'TRIMESTRAL' AND t.fecha_id / 10000 = a.fecha_id / 10000
    WHERE a.periodicidad = 'ANUAL'
    GROUP BY c.codigo_cuadro, r.codigo_rubro, a.fecha_id, a.valor_musd
    HAVING count(*) = 4 AND abs(a.valor_musd - sum(t.valor_musd)) > 0.5$q$),
('BCE_F1', 'Valores en staging sin fecha en ref.dim_fecha (no llegan a consumo hasta que empresas-ecuador extienda ref.dim_fecha)', 'staging_banco_central.cuadro_valor', 'WARN',
 $q$SELECT s.codigo_cuadro, s.periodicidad, min(s.fecha) AS desde, max(s.fecha) AS hasta, count(*) AS valores
    FROM staging_banco_central.cuadro_valor s
    LEFT JOIN ref.dim_fecha d ON d.fecha = s.fecha
    WHERE d.fecha_id IS NULL
    GROUP BY s.codigo_cuadro, s.periodicidad$q$),
('BCE_F2', 'Todo valor de staging con fecha válida llegó a fact_cuadro_periodo', 'banco_central.fact_cuadro_periodo', 'ERROR',
 $q$SELECT s.codigo_cuadro, s.codigo_rubro, s.fecha, s.periodicidad
    FROM staging_banco_central.cuadro_valor s
    JOIN ref.dim_fecha d ON d.fecha = s.fecha
    JOIN banco_central.dim_cuadro c ON c.codigo_cuadro = s.codigo_cuadro
    LEFT JOIN banco_central.dim_rubro r ON r.cuadro_id = c.cuadro_id AND r.codigo_rubro = s.codigo_rubro
    LEFT JOIN banco_central.fact_cuadro_periodo f
      ON f.rubro_id = r.rubro_id AND f.fecha_id = d.fecha_id AND f.periodicidad = s.periodicidad
    WHERE f.rubro_id IS NULL$q$),
('BCE_F3', 'Todo cuadro de staging está registrado en dim_cuadro', 'banco_central.dim_cuadro', 'ERROR',
 $q$SELECT DISTINCT s.codigo_cuadro FROM staging_banco_central.cuadro_rubro s
    LEFT JOIN banco_central.dim_cuadro c USING (codigo_cuadro) WHERE c.cuadro_id IS NULL$q$)
ON CONFLICT (codigo) DO NOTHING;
