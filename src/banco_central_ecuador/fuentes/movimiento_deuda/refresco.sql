-- staging_banco_central.deuda_instrumento → dim_instrumento_deuda, dim_concepto_deuda y
-- fact_deuda_instrumento. Miles de USD → millones (/ 1000).

INSERT INTO banco_central.dim_instrumento_deuda (seccion, agrupacion, instrumento, nivel)
SELECT DISTINCT seccion, agrupacion, instrumento, nivel
FROM staging_banco_central.deuda_instrumento
ON CONFLICT (seccion, agrupacion, instrumento) DO NOTHING;

INSERT INTO banco_central.dim_concepto_deuda (concepto, nombre)
SELECT DISTINCT concepto, nombre_concepto
FROM staging_banco_central.deuda_instrumento
ON CONFLICT (concepto) DO NOTHING;

INSERT INTO banco_central.fact_deuda_instrumento AS f
    (fecha_id, periodicidad, instrumento_deuda_id, concepto_deuda_id, valor_musd,
     fecha_publicacion, numero_publicacion, source_file)
SELECT d.fecha_id, s.periodicidad, i.instrumento_deuda_id, c.concepto_deuda_id,
       s.valor_miles_usd / 1000, s.fecha_publicacion, s.numero_publicacion, s.source_file
FROM staging_banco_central.deuda_instrumento s
JOIN banco_central.dim_instrumento_deuda i
  ON i.seccion = s.seccion AND i.agrupacion = s.agrupacion AND i.instrumento = s.instrumento
JOIN banco_central.dim_concepto_deuda c ON c.concepto = s.concepto
JOIN ref.dim_fecha d ON d.fecha = s.fecha
ON CONFLICT (fecha_id, periodicidad, instrumento_deuda_id, concepto_deuda_id) DO UPDATE
SET valor_musd = EXCLUDED.valor_musd, fecha_publicacion = EXCLUDED.fecha_publicacion,
    numero_publicacion = EXCLUDED.numero_publicacion, source_file = EXCLUDED.source_file,
    fecha_carga = now()
WHERE f.valor_musd IS DISTINCT FROM EXCLUDED.valor_musd
