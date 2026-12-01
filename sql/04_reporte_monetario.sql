-- BCE: reporte monetario semanal (docs/fuentes/bce_reporte_monetario.md): oferta monetaria
-- y panoramas del BCE, monetario y financiero, en fact_cuadro_periodo.

-- Un rubro puede tener componentes que no lo explican completo: la base monetaria
-- (k = a+b+c+h+i+j) comparte a, b y c con M1, así que h, i y j cuelgan de ella sin cuadrar.
ALTER TABLE staging_banco_central.cuadro_rubro
    ADD COLUMN IF NOT EXISTS cuadra_con_hijos BOOLEAN NOT NULL DEFAULT true;
ALTER TABLE banco_central.dim_rubro
    ADD COLUMN IF NOT EXISTS cuadra_con_hijos BOOLEAN NOT NULL DEFAULT true;
COMMENT ON COLUMN banco_central.dim_rubro.cuadra_con_hijos IS 'true si el rubro es la suma (con signo) de sus componentes en dim_rubro; false cuando la fuente lo define con componentes que cuelgan de otro rubro (p. ej. la base monetaria). La regla BCE_J1 solo revisa los true.';

UPDATE meta_banco_central.regla_calidad SET consulta =
 $q$SELECT c.codigo_cuadro, p.codigo_rubro, f.fecha_id, f.periodicidad, f.valor_musd AS padre,
           sum(h.signo * fh.valor_musd) AS suma_componentes
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro p ON p.rubro_id = f.rubro_id AND p.cuadra_con_hijos
    JOIN banco_central.dim_cuadro c ON c.cuadro_id = p.cuadro_id
    JOIN banco_central.dim_rubro h ON h.rubro_padre_id = p.rubro_id
    JOIN banco_central.fact_cuadro_periodo fh
      ON fh.rubro_id = h.rubro_id AND fh.fecha_id = f.fecha_id AND fh.periodicidad = f.periodicidad
    GROUP BY c.codigo_cuadro, p.codigo_rubro, f.fecha_id, f.periodicidad, f.valor_musd
    HAVING abs(f.valor_musd - sum(h.signo * fh.valor_musd)) > 0.5$q$
WHERE codigo = 'BCE_J1';

INSERT INTO banco_central.dim_cuadro
    (codigo_cuadro, titulo, fuente, archivo, hoja, metodologia, unidad_origen, frecuencias, naturaleza, nota)
VALUES
('OFERTA_MONETARIA', 'Oferta monetaria (M1) y liquidez total (M2)', 'reporte_monetario',
 'BMS_DDMMAAAA.xlsx', 'IMS1.1', 'Estadísticas monetarias y financieras del BCE',
 'Millones de USD', 'MENSUAL', 'SALDO',
 'Fin de periodo. M1 = especies monetarias + moneda fraccionaria + dinero electrónico + depósitos a la vista; M2 = M1 + cuasidinero; base monetaria = especies + fraccionaria + dinero electrónico + reservas bancarias + caja BCE + caja OSD. Los multiplicadores M1/BM y M2/BM no se cargan (derivados). Desde 2010-01.'),
('PANORAMA_BCE', 'Panorama del Banco Central del Ecuador', 'reporte_monetario',
 'BMS_DDMMAAAA.xlsx', 'IMS3', 'Estadísticas monetarias y financieras del BCE',
 'Millones de USD', 'MENSUAL', 'SALDO',
 'Activos externos netos (I), activos internos netos (II) y pasivos monetarios y otras obligaciones del BCE (III). Cambios de presentación en ene-2009, ene-2014 y ago-2021 (notas de la fuente). Desde 2006-01; las columnas semanales no se cargan.'),
('PANORAMA_MONETARIO', 'Panorama monetario', 'reporte_monetario',
 'BMS_DDMMAAAA.xlsx', 'IMS8', 'Estadísticas monetarias y financieras del BCE',
 'Millones de USD', 'MENSUAL', 'SALDO',
 'Consolida el BCE con las otras sociedades de depósito (excluye la banca pública según nota de la fuente). Reclasificación de sector en dic-2019. Desde 2006-01; las columnas semanales no se cargan.'),
('PANORAMA_FINANCIERO', 'Panorama financiero', 'reporte_monetario',
 'BMS_DDMMAAAA.xlsx', 'IMS10', 'Estadísticas monetarias y financieras del BCE',
 'Millones de USD', 'MENSUAL', 'SALDO',
 'Consolida el panorama monetario con las otras sociedades financieras. Reclasificación de sector en dic-2019. Desde 2006-01; las columnas semanales no se cargan.')
ON CONFLICT (codigo_cuadro) DO NOTHING;

CREATE OR REPLACE VIEW banco_central.vw_oferta_monetaria_mes AS
SELECT f.fecha_id,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'a') AS especies_monetarias_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'b') AS moneda_fraccionaria_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'c') AS dinero_electronico_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'd') AS depositos_vista_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'e') AS m1_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'f') AS cuasidinero_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'g') AS m2_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'h') AS reservas_bancarias_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'i') AS caja_bce_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'j') AS caja_osd_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'k') AS base_monetaria_musd
FROM banco_central.fact_cuadro_periodo f
JOIN banco_central.dim_rubro r USING (rubro_id)
JOIN banco_central.dim_cuadro c USING (cuadro_id)
WHERE c.codigo_cuadro = 'OFERTA_MONETARIA' AND f.periodicidad = 'MENSUAL'
GROUP BY f.fecha_id;
COMMENT ON VIEW banco_central.vw_oferta_monetaria_mes IS 'Oferta monetaria (M1), liquidez total (M2), base monetaria y sus componentes a fin de mes, en millones de USD, desde 2010-01. Fuente: BCE, reporte monetario semanal (hoja IMS1.1). NULL = la fuente no publica el componente ese mes (dinero electrónico solo existió 2014-2018).';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('RI_C1', 'Las reservas del panorama del BCE a fin de mes coinciden con el total de RESERVAS_INTERNACIONALES, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT p.fecha_id, p.valor_musd AS panorama_bce, r.valor_musd AS reservas
    FROM banco_central.vw_cuadro_valor p
    JOIN banco_central.vw_cuadro_valor r
      ON r.fecha_id = p.fecha_id AND r.codigo_cuadro = 'RESERVAS_INTERNACIONALES'
     AND r.codigo_rubro = 'RI' AND r.periodicidad = 'MENSUAL'
    WHERE p.codigo_cuadro = 'PANORAMA_BCE' AND p.codigo_rubro = 'a' AND p.periodicidad = 'MENSUAL'
      AND abs(p.valor_musd - r.valor_musd) > 0.5$q$),
('RM_F1', 'Frescura: el último mes del reporte monetario tiene menos de 75 días', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT max(fecha) AS ultimo_mes FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro = 'OFERTA_MONETARIA' AND periodicidad = 'MENSUAL'
    HAVING max(fecha) < current_date - 75$q$),
('RM_K1', 'Cada mes de los panoramas tiene sus tres grandes rubros (I, II, III)', 'banco_central.fact_cuadro_periodo', 'ERROR',
 $q$SELECT codigo_cuadro, fecha_id, count(*) AS rubros
    FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro LIKE 'PANORAMA%' AND codigo_rubro IN ('I', 'II', 'III') AND periodicidad = 'MENSUAL'
    GROUP BY codigo_cuadro, fecha_id HAVING count(*) < 3$q$)
ON CONFLICT (codigo) DO NOTHING;
