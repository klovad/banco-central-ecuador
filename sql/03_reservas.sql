-- BCE: reservas internacionales (docs/fuentes/bce_reservas.md). Cuadros en fact_cuadro_periodo.

INSERT INTO banco_central.dim_cuadro
    (codigo_cuadro, titulo, fuente, archivo, hoja, metodologia, unidad_origen, frecuencias, naturaleza, nota)
VALUES
('RESERVAS_INTERNACIONALES',
 'Reservas Internacionales (RI): composición',
 'reservas', 'ReservasInternacionales.xlsx', 'Mensual ene 2000-oct 2026; Anual 2000-2025',
 'Código Orgánico Monetario y Financiero art. 137; resoluciones 076-2015-M, 635-2020-M y JPRM-2022-008-M',
 'Millones de USD', 'MENSUAL, ANUAL', 'SALDO',
 'Desde el COMyF (sep-2014) la RILD pasa a llamarse Reservas Internacionales (RI). La metodología de cálculo cambió el 1-ene-2021 (incluye oro monetario) y el 23-feb-2022. La posición con ALADI se publica hasta 2020 y la posición SUCRE de 2013 a 2020.'),
('RESERVA_MONETARIA_HISTORICA',
 'Reserva Monetaria Internacional (RMI), 1927-1999',
 'reservas', 'ReservasInternacionales.xlsx; RI.xlsx', 'Anual 1927-1999; RMI y RILD (columna RMI)',
 'Definición de RMI cambiante: 1927, 1946, 1948, 1970 y 1976 (notas de la fuente)',
 'Millones de USD', 'ANUAL, MENSUAL', 'SALDO',
 'RMI neta = activos − pasivos internacionales. Anual 1927-1999 y mensual 1990-01 a 1999-12 (RI.xlsx). La RILD 2000-2014 de RI.xlsx no se carga: repite el total de RESERVAS_INTERNACIONALES. Antes de 2000 los valores quedan en staging hasta que ref.dim_fecha cubra esas fechas (regla BCE_F1).')
ON CONFLICT (codigo_cuadro) DO NOTHING;

CREATE OR REPLACE VIEW banco_central.vw_reservas_mes AS
SELECT f.fecha_id,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'RI')  AS reservas_internacionales_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '1')   AS posicion_neta_divisas_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '1.1') AS caja_divisas_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '1.2') AS depositos_netos_exterior_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '1.3') AS inversiones_exterior_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '2')   AS oro_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '3')   AS deg_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '4')   AS posicion_reserva_fmi_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '5')   AS posicion_aladi_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = '6')   AS posicion_sucre_musd
FROM banco_central.fact_cuadro_periodo f
JOIN banco_central.dim_rubro r USING (rubro_id)
JOIN banco_central.dim_cuadro c USING (cuadro_id)
WHERE c.codigo_cuadro = 'RESERVAS_INTERNACIONALES' AND f.periodicidad = 'MENSUAL'
GROUP BY f.fecha_id;
COMMENT ON VIEW banco_central.vw_reservas_mes IS 'Reservas internacionales a fin de mes y su composición, en millones de USD, desde 2000-01. Fuente: BCE, ReservasInternacionales.xlsx. Antes de sep-2014 el total se llamaba RILD. NULL = la fuente no publica ese componente en el mes (ALADI hasta 2020; SUCRE 2013-2020).';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('RES_F1', 'Frescura: el último mes de reservas tiene menos de 75 días', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT max(d.fecha) AS ultimo_mes
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro r USING (rubro_id)
    JOIN banco_central.dim_cuadro c USING (cuadro_id)
    JOIN ref.dim_fecha d USING (fecha_id)
    WHERE c.codigo_cuadro = 'RESERVAS_INTERNACIONALES' AND f.periodicidad = 'MENSUAL'
    HAVING max(d.fecha) < current_date - 75$q$),
('RES_K1', 'Cada mes publicado tiene el total RI', 'banco_central.fact_cuadro_periodo', 'ERROR',
 $q$SELECT DISTINCT f.fecha_id
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro r USING (rubro_id)
    JOIN banco_central.dim_cuadro c USING (cuadro_id)
    WHERE c.codigo_cuadro = 'RESERVAS_INTERNACIONALES' AND f.periodicidad = 'MENSUAL'
    EXCEPT
    SELECT f.fecha_id
    FROM banco_central.fact_cuadro_periodo f
    JOIN banco_central.dim_rubro r USING (rubro_id)
    JOIN banco_central.dim_cuadro c USING (cuadro_id)
    WHERE c.codigo_cuadro = 'RESERVAS_INTERNACIONALES' AND f.periodicidad = 'MENSUAL'
      AND r.codigo_rubro = 'RI'$q$)
ON CONFLICT (codigo) DO NOTHING;
