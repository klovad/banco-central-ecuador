-- Índices externos del BCE: tipo de cambio real (ITCER efectivo y bilateral por socio) e
-- índices de precios de comercio exterior y términos de intercambio (IPX, IPM, ITI).
-- Perfiles: docs/fuentes/bce_tipo_cambio_real.md, docs/fuentes/bce_precios_comercio_exterior.md.

CREATE TABLE IF NOT EXISTS staging_banco_central.indice_externo (
    codigo_indice        TEXT NOT NULL,
    pais_reportado       TEXT NOT NULL,
    tipo_pais            TEXT NOT NULL CHECK (tipo_pais IN ('PAIS', 'REGION', 'AGREGADO')),
    fecha                DATE NOT NULL,
    periodicidad         TEXT NOT NULL CHECK (periodicidad IN ('MENSUAL', 'ANUAL')),
    valor_indice         NUMERIC(14, 6) NOT NULL,
    fecha_publicacion    DATE NOT NULL,
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (codigo_indice, pais_reportado, fecha, periodicidad)
);

CREATE TABLE IF NOT EXISTS banco_central.dim_indice_externo (
    indice_externo_id  SERIAL PRIMARY KEY,
    codigo_indice      TEXT NOT NULL UNIQUE,
    nombre             TEXT NOT NULL,
    base               TEXT NOT NULL,
    fuente             TEXT NOT NULL,
    archivo            TEXT NOT NULL,
    nota               TEXT
);
COMMENT ON TABLE banco_central.dim_indice_externo IS 'Índices externos que publica el BCE: tipo de cambio real efectivo y bilateral (ITCER) y precios de comercio exterior (IPX, IPM, ITI). Una fila por índice.';
COMMENT ON COLUMN banco_central.dim_indice_externo.indice_externo_id IS 'Llave sustituta.';
COMMENT ON COLUMN banco_central.dim_indice_externo.codigo_indice IS 'ITCER_EFECTIVO, ITCER_BILATERAL, IPX, IPM o ITI.';
COMMENT ON COLUMN banco_central.dim_indice_externo.nombre IS 'Nombre del índice.';
COMMENT ON COLUMN banco_central.dim_indice_externo.base IS 'Periodo base = 100 que publica la fuente. Un cambio de base es una serie nueva: el parser falla si la hoja trae otra.';
COMMENT ON COLUMN banco_central.dim_indice_externo.fuente IS 'Fuente del repo que lo carga (fuentes/<nombre>).';
COMMENT ON COLUMN banco_central.dim_indice_externo.archivo IS 'Archivo y hoja de origen.';
COMMENT ON COLUMN banco_central.dim_indice_externo.nota IS 'Lectura del índice.';

INSERT INTO banco_central.dim_indice_externo (codigo_indice, nombre, base, fuente, archivo, nota) VALUES
('ITCER_EFECTIVO', 'Índice de tipo de cambio efectivo real', '2018 = 100', 'tipo_cambio_real',
 'IndicesTipoCambioReal-2018_100.xlsx, hoja Base 2018=100',
 'Frente a una canasta de socios comerciales. Sube = depreciación real (el Ecuador gana competitividad). País reportado TODOS.'),
('ITCER_BILATERAL', 'Índice de tipo de cambio real bilateral', '2018 = 100', 'tipo_cambio_real',
 'IndicesTipoCambioReal-2018_100.xlsx, hoja Base 2018=100',
 'Frente a cada socio (16 países). Sube = depreciación real frente a ese socio.'),
('IPX', 'Índice general de precios de exportación', 'Enero - diciembre 2024 = 100', 'precios_comercio_exterior',
 'sh_indices_precios_ce_ti.xlsx, hoja IPX', 'País reportado TODOS.'),
('IPM', 'Índice general de precios de importación', 'Enero - diciembre 2024 = 100', 'precios_comercio_exterior',
 'sh_indices_precios_ce_ti.xlsx, hoja IPM', 'País reportado TODOS.'),
('ITI', 'Índice de términos de intercambio', 'Enero - diciembre 2024 = 100', 'precios_comercio_exterior',
 'sh_indices_precios_ce_ti.xlsx, hoja ITI', 'ITI = IPX / IPM × 100 (regla ITI_C1). Sube = las exportaciones compran más importaciones. País reportado TODOS.')
ON CONFLICT (codigo_indice) DO NOTHING;

CREATE TABLE IF NOT EXISTS banco_central.dim_pais_reportado (
    pais_reportado_id  SERIAL PRIMARY KEY,
    nombre_reportado   TEXT NOT NULL UNIQUE,
    tipo               TEXT NOT NULL CHECK (tipo IN ('PAIS', 'REGION', 'AGREGADO')),
    pais_id            INT,
    estado_resolucion  TEXT NOT NULL CHECK (estado_resolucion IN ('RESUELTA', 'PENDIENTE_REF', 'NO_RESUELTA', 'NO_APLICA'))
);
COMMENT ON TABLE banco_central.dim_pais_reportado IS 'País, región o agregado tal como lo nombra el BCE (patrón G12): la llave del hecho nunca es NULL aunque el país no esté resuelto contra ref.dim_pais.';
COMMENT ON COLUMN banco_central.dim_pais_reportado.pais_reportado_id IS 'Llave sustituta.';
COMMENT ON COLUMN banco_central.dim_pais_reportado.nombre_reportado IS 'Nombre como lo publica el BCE, con la ortografía corregida (el archivo trae U+FFFD en lugar de tildes). TODOS = el índice no es por socio.';
COMMENT ON COLUMN banco_central.dim_pais_reportado.tipo IS 'PAIS, REGION o AGREGADO, según la estructura del cuadro (no se infiere del nombre).';
COMMENT ON COLUMN banco_central.dim_pais_reportado.pais_id IS 'País en ref.dim_pais. NULL mientras ref.dim_pais no exista o el nombre no tenga alias (pedido a empresas-ecuador).';
COMMENT ON COLUMN banco_central.dim_pais_reportado.estado_resolucion IS 'RESUELTA, PENDIENTE_REF (ref.dim_pais aún no existe), NO_RESUELTA (sin alias) o NO_APLICA (regiones y agregados).';

CREATE TABLE IF NOT EXISTS banco_central.fact_indice_externo (
    fecha_id            INT NOT NULL REFERENCES ref.dim_fecha,
    indice_externo_id   INT NOT NULL REFERENCES banco_central.dim_indice_externo,
    pais_reportado_id   INT NOT NULL REFERENCES banco_central.dim_pais_reportado,
    periodicidad        TEXT NOT NULL CHECK (periodicidad IN ('MENSUAL', 'ANUAL')),
    valor_indice        NUMERIC(14, 6) NOT NULL,
    fecha_publicacion   DATE NOT NULL,
    source_file         TEXT NOT NULL,
    fecha_carga         TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, indice_externo_id, pais_reportado_id, periodicidad)
);
COMMENT ON TABLE banco_central.fact_indice_externo IS 'Valor de cada índice externo por periodo y país reportado. Guarda el anual que publica la fuente: en el ITCER no es el promedio de los meses (BC12). Último valor publicado; las revisiones quedan en staging.';
COMMENT ON COLUMN banco_central.fact_indice_externo.fecha_id IS 'Fin de mes, o 31-dic para el anual (AAAAMMDD).';
COMMENT ON COLUMN banco_central.fact_indice_externo.indice_externo_id IS 'Índice (dim_indice_externo).';
COMMENT ON COLUMN banco_central.fact_indice_externo.pais_reportado_id IS 'Socio del ITCER bilateral, o TODOS (dim_pais_reportado).';
COMMENT ON COLUMN banco_central.fact_indice_externo.periodicidad IS 'MENSUAL o ANUAL, según la fila publicada.';
COMMENT ON COLUMN banco_central.fact_indice_externo.valor_indice IS 'Valor del índice en la base de dim_indice_externo.base.';
COMMENT ON COLUMN banco_central.fact_indice_externo.fecha_publicacion IS 'Fecha de publicación del archivo (Last-Modified del servidor).';
COMMENT ON COLUMN banco_central.fact_indice_externo.source_file IS 'Archivo de origen en data/raw.';
COMMENT ON COLUMN banco_central.fact_indice_externo.fecha_carga IS 'Momento de la carga.';

CREATE OR REPLACE VIEW banco_central.vw_indice_externo AS
SELECT i.codigo_indice, i.nombre AS indice, i.base, p.nombre_reportado AS pais_reportado, p.tipo AS tipo_pais,
       p.pais_id, p.estado_resolucion, f.fecha_id, d.fecha, f.periodicidad, f.valor_indice, f.fecha_publicacion
FROM banco_central.fact_indice_externo f
JOIN banco_central.dim_indice_externo i USING (indice_externo_id)
JOIN banco_central.dim_pais_reportado p USING (pais_reportado_id)
JOIN ref.dim_fecha d USING (fecha_id);
COMMENT ON VIEW banco_central.vw_indice_externo IS 'Índices externos del BCE (ITCER efectivo y bilateral, IPX, IPM, ITI) en formato largo, con el índice, su base y el país reportado. Mensual (fin de mes) y anual (31-dic) según la fuente.';

CREATE OR REPLACE VIEW banco_central.vw_indices_externos_mes AS
SELECT f.fecha_id,
       max(f.valor_indice) FILTER (WHERE i.codigo_indice = 'ITCER_EFECTIVO') AS itcer_efectivo,
       max(f.valor_indice) FILTER (WHERE i.codigo_indice = 'IPX') AS ipx,
       max(f.valor_indice) FILTER (WHERE i.codigo_indice = 'IPM') AS ipm,
       max(f.valor_indice) FILTER (WHERE i.codigo_indice = 'ITI') AS iti
FROM banco_central.fact_indice_externo f
JOIN banco_central.dim_indice_externo i USING (indice_externo_id)
WHERE f.periodicidad = 'MENSUAL' AND i.codigo_indice <> 'ITCER_BILATERAL'
GROUP BY f.fecha_id;
COMMENT ON VIEW banco_central.vw_indices_externos_mes IS 'Índices externos agregados por mes: ITCER efectivo (2018 = 100) e IPX, IPM e ITI (enero-diciembre 2024 = 100). Los bilaterales por socio están en vw_indice_externo.';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('IDX_F1', 'Valores de índices en staging sin fecha en ref.dim_fecha (anteriores a 2000; no llegan a consumo hasta que empresas-ecuador extienda ref.dim_fecha)', 'staging_banco_central.indice_externo', 'WARN',
 $q$SELECT s.codigo_indice, s.periodicidad, min(s.fecha) AS desde, max(s.fecha) AS hasta, count(*) AS valores
    FROM staging_banco_central.indice_externo s
    LEFT JOIN ref.dim_fecha d ON d.fecha = s.fecha
    WHERE d.fecha_id IS NULL
    GROUP BY s.codigo_indice, s.periodicidad$q$),
('IDX_F2', 'Todo valor de índice en staging con fecha válida llegó a fact_indice_externo', 'banco_central.fact_indice_externo', 'ERROR',
 $q$SELECT s.codigo_indice, s.pais_reportado, s.fecha, s.periodicidad
    FROM staging_banco_central.indice_externo s
    JOIN ref.dim_fecha d ON d.fecha = s.fecha
    LEFT JOIN banco_central.dim_indice_externo i ON i.codigo_indice = s.codigo_indice
    LEFT JOIN banco_central.dim_pais_reportado p ON p.nombre_reportado = s.pais_reportado
    LEFT JOIN banco_central.fact_indice_externo f
      ON f.fecha_id = d.fecha_id AND f.indice_externo_id = i.indice_externo_id
     AND f.pais_reportado_id = p.pais_reportado_id AND f.periodicidad = s.periodicidad
    WHERE f.fecha_id IS NULL$q$),
('ITI_C1', 'Términos de intercambio: ITI = IPX / IPM × 100, ±0,5 puntos', 'banco_central.fact_indice_externo', 'WARN',
 $q$SELECT fecha_id, ipx, ipm, iti, round(ipx / ipm * 100, 2) AS iti_calculado
    FROM banco_central.vw_indices_externos_mes
    WHERE abs(iti - ipx / ipm * 100) > 0.5$q$),
('IDX_K1', 'Cada mes de precios de comercio exterior tiene IPX, IPM e ITI, y cada mes del ITCER tiene el efectivo', 'banco_central.fact_indice_externo', 'ERROR',
 $q$SELECT fecha_id, itcer_efectivo, ipx, ipm, iti
    FROM banco_central.vw_indices_externos_mes
    WHERE (num_nonnulls(ipx, ipm, iti) BETWEEN 1 AND 2)
       OR (itcer_efectivo IS NULL AND fecha_id BETWEEN (SELECT min(fecha_id) FROM banco_central.vw_indices_externos_mes WHERE itcer_efectivo IS NOT NULL)
                                                  AND (SELECT max(fecha_id) FROM banco_central.vw_indices_externos_mes WHERE itcer_efectivo IS NOT NULL))$q$),
('IDX_F3', 'Frescura: el último mes de cada índice externo tiene menos de 100 días', 'banco_central.fact_indice_externo', 'WARN',
 $q$SELECT codigo_indice, max(fecha) AS ultimo_mes FROM banco_central.vw_indice_externo
    WHERE periodicidad = 'MENSUAL'
    GROUP BY codigo_indice
    HAVING max(fecha) < current_date - 100$q$)
ON CONFLICT (codigo) DO NOTHING;
