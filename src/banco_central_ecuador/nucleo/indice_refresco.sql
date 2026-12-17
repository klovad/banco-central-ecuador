-- staging_banco_central.indice_externo → dim_pais_reportado y fact_indice_externo, solo
-- para los índices que dim_indice_externo asigna a la fuente %(fuente)s.

INSERT INTO banco_central.dim_pais_reportado (nombre_reportado, nombre_norm, tipo, pais_id, estado_resolucion)
SELECT DISTINCT s.pais_reportado, s.pais_reportado_norm, s.tipo_pais, NULL::int,
       CASE WHEN s.tipo_pais = 'PAIS' THEN 'NO_RESUELTA' ELSE 'NO_APLICA' END
FROM staging_banco_central.indice_externo s
JOIN banco_central.dim_indice_externo i ON i.codigo_indice = s.codigo_indice
WHERE i.fuente = %(fuente)s
ON CONFLICT (nombre_reportado) DO UPDATE SET nombre_norm = EXCLUDED.nombre_norm
WHERE banco_central.dim_pais_reportado.nombre_norm IS DISTINCT FROM EXCLUDED.nombre_norm;

-- Países: se resuelven (o se vuelven a resolver) contra ref.alias_pais en cada refresco.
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

INSERT INTO banco_central.fact_indice_externo AS f
    (fecha_id, indice_externo_id, pais_reportado_id, periodicidad, valor_indice, fecha_publicacion, source_file)
SELECT d.fecha_id, i.indice_externo_id, p.pais_reportado_id, s.periodicidad, s.valor_indice,
       s.fecha_publicacion, s.source_file
FROM staging_banco_central.indice_externo s
JOIN banco_central.dim_indice_externo i ON i.codigo_indice = s.codigo_indice
JOIN banco_central.dim_pais_reportado p ON p.nombre_reportado = s.pais_reportado
JOIN ref.dim_fecha d ON d.fecha = s.fecha
WHERE i.fuente = %(fuente)s
ON CONFLICT (fecha_id, indice_externo_id, pais_reportado_id, periodicidad) DO UPDATE
SET valor_indice = EXCLUDED.valor_indice,
    fecha_publicacion = EXCLUDED.fecha_publicacion,
    source_file = EXCLUDED.source_file,
    fecha_carga = now()
WHERE f.valor_indice IS DISTINCT FROM EXCLUDED.valor_indice
