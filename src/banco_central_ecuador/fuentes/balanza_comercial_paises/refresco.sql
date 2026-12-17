-- staging_banco_central.comercio_pais → dim_pais_reportado y fact_comercio_pais.

INSERT INTO banco_central.dim_pais_reportado (nombre_reportado, nombre_norm, tipo, pais_id, estado_resolucion, alfa3_fuente)
SELECT DISTINCT ON (pais) pais, pais_norm, tipo, NULL::int,
       CASE WHEN tipo = 'PAIS' THEN 'NO_RESUELTA' ELSE 'NO_APLICA' END, alfa3
FROM staging_banco_central.comercio_pais
ORDER BY pais, alfa3 NULLS LAST
ON CONFLICT (nombre_reportado) DO UPDATE SET alfa3_fuente = EXCLUDED.alfa3_fuente
WHERE banco_central.dim_pais_reportado.alfa3_fuente IS DISTINCT FROM EXCLUDED.alfa3_fuente
  AND EXCLUDED.alfa3_fuente IS NOT NULL;

UPDATE banco_central.dim_pais_reportado d
SET pais_id = r.pais_id,
    estado_resolucion = CASE WHEN r.pais_id IS NULL THEN 'NO_RESUELTA' ELSE 'RESUELTA' END
FROM (
    SELECT d2.pais_reportado_id, coalesce(pi.pais_id, a.pais_id) AS pais_id
    FROM banco_central.dim_pais_reportado d2
    LEFT JOIN ref.dim_pais pi ON pi.alfa3 = d2.alfa3_fuente
    LEFT JOIN ref.alias_pais a ON a.nombre_norm = d2.nombre_norm
    WHERE d2.tipo = 'PAIS'
) r
WHERE r.pais_reportado_id = d.pais_reportado_id
  AND (d.pais_id IS DISTINCT FROM r.pais_id
       OR d.estado_resolucion <> CASE WHEN r.pais_id IS NULL THEN 'NO_RESUELTA' ELSE 'RESUELTA' END);

INSERT INTO banco_central.fact_comercio_pais AS f
    (fecha_id, flujo, grupo, pais_reportado_id, fob_acum_musd, fecha_publicacion, numero_publicacion, source_file)
SELECT d.fecha_id, s.flujo, s.grupo, p.pais_reportado_id, s.fob_acum_musd, s.fecha_publicacion,
       s.numero_publicacion, s.source_file
FROM staging_banco_central.comercio_pais s
JOIN banco_central.dim_pais_reportado p ON p.nombre_reportado = s.pais
JOIN ref.dim_fecha d ON d.fecha = s.corte
ON CONFLICT (fecha_id, flujo, grupo, pais_reportado_id) DO UPDATE
SET fob_acum_musd = EXCLUDED.fob_acum_musd, fecha_publicacion = EXCLUDED.fecha_publicacion,
    numero_publicacion = EXCLUDED.numero_publicacion, source_file = EXCLUDED.source_file,
    fecha_carga = now()
WHERE f.fob_acum_musd IS DISTINCT FROM EXCLUDED.fob_acum_musd
