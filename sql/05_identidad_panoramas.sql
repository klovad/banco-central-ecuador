-- Identidad contable de los panoramas monetarios: activos externos netos (I) + activos
-- internos netos (II) = pasivos (III). En la primera carga (2026-11-30) se cumple en los 750
-- meses de los tres panoramas con diferencias de hasta 0,72 musd por redondeo.

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('RM_I1', 'Panoramas: I + II = III en cada mes, ±1 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT codigo_cuadro, fecha_id, i, ii, iii, i + ii - iii AS diferencia FROM (
      SELECT codigo_cuadro, fecha_id,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'I')   AS i,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'II')  AS ii,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'III') AS iii
      FROM banco_central.vw_cuadro_valor
      WHERE codigo_cuadro LIKE 'PANORAMA%' AND periodicidad = 'MENSUAL'
      GROUP BY codigo_cuadro, fecha_id) x
    WHERE abs(i + ii - iii) > 1$q$)
ON CONFLICT (codigo) DO NOTHING;
