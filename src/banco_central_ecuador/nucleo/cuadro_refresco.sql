-- staging_banco_central.cuadro_* → banco_central.dim_rubro y fact_cuadro_periodo, solo para
-- los cuadros que dim_cuadro asigna a la fuente que se refresca (parámetro "fuente").
-- Separador entre sentencias: ";" seguido de una línea en blanco.

INSERT INTO banco_central.dim_rubro AS d (cuadro_id, codigo_rubro, etiqueta, etiqueta_original,
    nivel, orden, signo, notas_pie, cuadra_con_hijos)
SELECT c.cuadro_id, s.codigo_rubro, s.etiqueta, s.etiqueta_original, s.nivel, s.orden, s.signo,
       s.notas_pie, s.cuadra_con_hijos
FROM staging_banco_central.cuadro_rubro s
JOIN banco_central.dim_cuadro c ON c.codigo_cuadro = s.codigo_cuadro AND c.fuente = %(fuente)s
ON CONFLICT (cuadro_id, codigo_rubro) DO UPDATE
SET etiqueta = EXCLUDED.etiqueta, etiqueta_original = EXCLUDED.etiqueta_original,
    nivel = EXCLUDED.nivel, orden = EXCLUDED.orden, signo = EXCLUDED.signo,
    notas_pie = EXCLUDED.notas_pie, cuadra_con_hijos = EXCLUDED.cuadra_con_hijos
WHERE (d.etiqueta, d.etiqueta_original, d.nivel, d.orden, d.signo, d.notas_pie, d.cuadra_con_hijos)
      IS DISTINCT FROM (EXCLUDED.etiqueta, EXCLUDED.etiqueta_original, EXCLUDED.nivel,
                        EXCLUDED.orden, EXCLUDED.signo, EXCLUDED.notas_pie, EXCLUDED.cuadra_con_hijos);

UPDATE banco_central.dim_rubro d
SET rubro_padre_id = p.rubro_id
FROM staging_banco_central.cuadro_rubro s
JOIN banco_central.dim_cuadro c ON c.codigo_cuadro = s.codigo_cuadro AND c.fuente = %(fuente)s
LEFT JOIN banco_central.dim_rubro p ON p.cuadro_id = c.cuadro_id AND p.codigo_rubro = s.codigo_padre
WHERE d.cuadro_id = c.cuadro_id AND d.codigo_rubro = s.codigo_rubro
  AND d.rubro_padre_id IS DISTINCT FROM p.rubro_id;

INSERT INTO banco_central.fact_cuadro_periodo AS f (fecha_id, rubro_id, periodicidad, valor_musd,
    estado_cifra, fecha_publicacion, numero_publicacion, source_file)
SELECT d.fecha_id, r.rubro_id, s.periodicidad, s.valor_musd, s.estado_cifra, s.fecha_publicacion,
       s.numero_publicacion, s.source_file
FROM staging_banco_central.cuadro_valor s
JOIN banco_central.dim_cuadro c ON c.codigo_cuadro = s.codigo_cuadro AND c.fuente = %(fuente)s
JOIN banco_central.dim_rubro r ON r.cuadro_id = c.cuadro_id AND r.codigo_rubro = s.codigo_rubro
JOIN ref.dim_fecha d ON d.fecha = s.fecha
ON CONFLICT (fecha_id, rubro_id, periodicidad) DO UPDATE
SET valor_musd = EXCLUDED.valor_musd, estado_cifra = EXCLUDED.estado_cifra,
    fecha_publicacion = EXCLUDED.fecha_publicacion, numero_publicacion = EXCLUDED.numero_publicacion,
    source_file = EXCLUDED.source_file
WHERE (f.valor_musd, f.estado_cifra) IS DISTINCT FROM (EXCLUDED.valor_musd, EXCLUDED.estado_cifra);
