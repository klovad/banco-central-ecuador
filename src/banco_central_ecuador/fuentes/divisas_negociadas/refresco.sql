-- staging_banco_central.divisas_negociadas → dim_moneda y fact_divisas_negociadas.

INSERT INTO banco_central.dim_moneda (codigo_iso, nombre)
SELECT DISTINCT ON (moneda) moneda, nombre_moneda
FROM staging_banco_central.divisas_negociadas
ORDER BY moneda, fecha DESC
ON CONFLICT (codigo_iso) DO NOTHING;

INSERT INTO banco_central.fact_divisas_negociadas AS f
    (fecha_id, periodicidad, moneda_id, operacion, valor_moneda, valor_usd, fecha_publicacion, source_file)
SELECT d.fecha_id, s.periodicidad, m.moneda_id, s.operacion, s.valor_moneda, s.valor_usd,
       s.fecha_publicacion, s.source_file
FROM staging_banco_central.divisas_negociadas s
JOIN banco_central.dim_moneda m ON m.codigo_iso = s.moneda
JOIN ref.dim_fecha d ON d.fecha = s.fecha
ON CONFLICT (fecha_id, periodicidad, moneda_id, operacion) DO UPDATE
SET valor_moneda = EXCLUDED.valor_moneda, valor_usd = EXCLUDED.valor_usd,
    fecha_publicacion = EXCLUDED.fecha_publicacion, source_file = EXCLUDED.source_file,
    fecha_carga = now()
WHERE (f.valor_moneda, f.valor_usd) IS DISTINCT FROM (EXCLUDED.valor_moneda, EXCLUDED.valor_usd)
