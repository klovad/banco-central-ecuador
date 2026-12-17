-- staging_banco_central.inversion_directa → dim_rama_bce, dim_pais_reportado y los dos
-- hechos de inversión directa. Miles de USD → millones (/ 1000).

INSERT INTO banco_central.dim_rama_bce (rama_bce, rama_bce_norm, tipo)
SELECT DISTINCT nombre_reportado, nombre_norm, CASE tipo WHEN 'RAMA' THEN 'RAMA' ELSE 'AGREGADO' END
FROM staging_banco_central.inversion_directa
WHERE cuadro = 'RAMA'
ON CONFLICT (rama_bce) DO NOTHING;

INSERT INTO banco_central.dim_pais_reportado (nombre_reportado, nombre_norm, tipo, pais_id, estado_resolucion)
SELECT DISTINCT nombre_reportado, nombre_norm, tipo, NULL::int,
       CASE WHEN tipo = 'PAIS' THEN 'NO_RESUELTA' ELSE 'NO_APLICA' END
FROM staging_banco_central.inversion_directa
WHERE cuadro = 'PAIS'
ON CONFLICT (nombre_reportado) DO NOTHING;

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

INSERT INTO banco_central.fact_inversion_directa_rama AS f
    (fecha_id, periodicidad, rama_bce_id, flujo_neto_musd, fecha_publicacion, source_file)
SELECT d.fecha_id, s.periodicidad, r.rama_bce_id, s.flujo_neto_miles_usd / 1000, s.fecha_publicacion, s.source_file
FROM staging_banco_central.inversion_directa s
JOIN banco_central.dim_rama_bce r ON r.rama_bce = s.nombre_reportado
JOIN ref.dim_fecha d ON d.fecha = s.fecha
WHERE s.cuadro = 'RAMA'
ON CONFLICT (fecha_id, periodicidad, rama_bce_id) DO UPDATE
SET flujo_neto_musd = EXCLUDED.flujo_neto_musd, fecha_publicacion = EXCLUDED.fecha_publicacion,
    source_file = EXCLUDED.source_file, fecha_carga = now()
WHERE f.flujo_neto_musd IS DISTINCT FROM EXCLUDED.flujo_neto_musd;

INSERT INTO banco_central.fact_inversion_directa_pais AS f
    (fecha_id, periodicidad, pais_reportado_id, agrupacion_id, flujo_neto_musd, fecha_publicacion, source_file)
SELECT d.fecha_id, s.periodicidad, p.pais_reportado_id, a.pais_reportado_id, s.flujo_neto_miles_usd / 1000,
       s.fecha_publicacion, s.source_file
FROM staging_banco_central.inversion_directa s
JOIN banco_central.dim_pais_reportado p ON p.nombre_reportado = s.nombre_reportado
JOIN banco_central.dim_pais_reportado a ON a.nombre_reportado = s.agrupacion
JOIN ref.dim_fecha d ON d.fecha = s.fecha
WHERE s.cuadro = 'PAIS'
ON CONFLICT (fecha_id, periodicidad, pais_reportado_id) DO UPDATE
SET flujo_neto_musd = EXCLUDED.flujo_neto_musd, agrupacion_id = EXCLUDED.agrupacion_id,
    fecha_publicacion = EXCLUDED.fecha_publicacion, source_file = EXCLUDED.source_file, fecha_carga = now()
WHERE (f.flujo_neto_musd, f.agrupacion_id) IS DISTINCT FROM (EXCLUDED.flujo_neto_musd, EXCLUDED.agrupacion_id)
