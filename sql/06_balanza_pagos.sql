-- BCE: boletín de balanza de pagos (docs/fuentes/bce_balanza_pagos.md): BdP normalizada,
-- posición de inversión internacional y bienes, en fact_cuadro_periodo (años y trimestres).

INSERT INTO banco_central.dim_cuadro
    (codigo_cuadro, titulo, fuente, archivo, hoja, metodologia, unidad_origen, frecuencias, naturaleza, nota)
VALUES
('BDP_NORMALIZADA', 'Balanza de pagos normalizada', 'balanza_pagos',
 'boletin<NN>/1_BP_Normalizada.xlsx', 'BdP Anual-Trimestral', 'MBP6 (FMI)',
 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO',
 'Cuenta corriente, cuenta de capital, préstamo neto, cuenta financiera y errores y omisiones. Códigos: CC (cuenta corriente), B y S (bloques de bienes y de servicios), CK (capital), PN (préstamo neto), CF (financiera; A activos, P pasivos, RES reservas), EO. Sectores institucionales como sufijo: BC, SCD, GG, OS. Desde 2016; cada boletín revisa trimestres anteriores.'),
('PII', 'Posición de inversión internacional', 'balanza_pagos',
 'boletin<NN>/3_Posicion_Inversion_internacional.xlsx', 'PII', 'MBP6 (FMI)',
 'Millones de USD', 'TRIMESTRAL, ANUAL', 'SALDO',
 'Saldos a fin de periodo. PIIN = inversión directa (ID) + cartera (CAR) + otra inversión (OI) + activos de reserva (RES); cada categoría = activos (A) − pasivos (P). Los bonos de la deuda externa se valoran a precio nominal (nota de la fuente). Desde 2016.'),
('BIENES', 'Exportaciones e importaciones de bienes', 'balanza_pagos',
 'boletin<NN>/4_Bienes.xlsx', 'Bienes-Anual-Trimestral', 'MBP6 (FMI)',
 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO',
 'Exportaciones por producto (petroleras y no petroleras) e importaciones por uso o destino económico (CUODE), según la SENAE, más los ajustes de balanza de pagos. Las importaciones y los bienes de consumo no se explican completos con los componentes publicados (cuadra_con_hijos = false). Desde 2016.')
ON CONFLICT (codigo_cuadro) DO NOTHING;

CREATE OR REPLACE VIEW banco_central.vw_balanza_pagos_trimestre AS
SELECT f.fecha_id,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'CC')     AS cuenta_corriente_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'B')      AS bienes_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'S')      AS servicios_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'CC.IP')  AS ingreso_primario_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'CC.IS')  AS ingreso_secundario_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'CK')     AS cuenta_capital_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'PN')     AS prestamo_neto_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'CF')     AS cuenta_financiera_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'CF.RES') AS activos_reserva_musd,
       max(f.valor_musd) FILTER (WHERE r.codigo_rubro = 'EO')     AS errores_omisiones_musd
FROM banco_central.fact_cuadro_periodo f
JOIN banco_central.dim_rubro r USING (rubro_id)
JOIN banco_central.dim_cuadro c USING (cuadro_id)
WHERE c.codigo_cuadro = 'BDP_NORMALIZADA' AND f.periodicidad = 'TRIMESTRAL'
GROUP BY f.fecha_id;
COMMENT ON VIEW banco_central.vw_balanza_pagos_trimestre IS 'Grandes cuentas de la balanza de pagos por trimestre (fecha_id = fin de trimestre), en millones de USD, desde 2016. Fuente: BCE, boletín de balanza de pagos (BdP normalizada, MBP6). Cuenta corriente + cuenta de capital = préstamo neto; préstamo neto − cuenta financiera + errores y omisiones = 0. Último boletín publicado.';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('BDP_K1', 'Cada periodo de la BdP normalizada tiene cuenta corriente, de capital, financiera y errores y omisiones', 'banco_central.fact_cuadro_periodo', 'ERROR',
 $q$SELECT fecha_id, periodicidad, count(*) AS cuentas
    FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro = 'BDP_NORMALIZADA' AND codigo_rubro IN ('CC', 'CK', 'CF', 'EO')
    GROUP BY fecha_id, periodicidad
    HAVING count(*) < 4$q$),
('BDP_I1', 'BdP: cuenta corriente + cuenta de capital − cuenta financiera + errores y omisiones = 0, ±1 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT fecha_id, periodicidad, cc + ck - cf + eo AS diferencia FROM (
      SELECT fecha_id, periodicidad,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'CC') AS cc,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'CK') AS ck,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'CF') AS cf,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'EO') AS eo
      FROM banco_central.vw_cuadro_valor
      WHERE codigo_cuadro = 'BDP_NORMALIZADA'
      GROUP BY fecha_id, periodicidad) x
    WHERE abs(cc + ck - cf + eo) > 1$q$),
('BDP_I2', 'BdP: bienes + servicios = bienes y servicios, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT fecha_id, periodicidad, b + s - bys AS diferencia FROM (
      SELECT fecha_id, periodicidad,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'B')      AS b,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'S')      AS s,
             max(valor_musd) FILTER (WHERE codigo_rubro = 'CC.BYS') AS bys
      FROM banco_central.vw_cuadro_valor
      WHERE codigo_cuadro = 'BDP_NORMALIZADA'
      GROUP BY fecha_id, periodicidad) x
    WHERE abs(b + s - bys) > 0.5$q$),
('BDP_C1', 'Exportaciones, importaciones y saldo del cuadro de bienes coinciden con los de la BdP normalizada, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT b.codigo_rubro, b.fecha_id, b.periodicidad, b.valor_musd AS bienes, n.valor_musd AS bdp
    FROM banco_central.vw_cuadro_valor b
    JOIN banco_central.vw_cuadro_valor n
      ON n.codigo_cuadro = 'BDP_NORMALIZADA' AND n.fecha_id = b.fecha_id
     AND n.periodicidad = b.periodicidad
     AND n.codigo_rubro = CASE b.codigo_rubro WHEN 'X' THEN 'B.X' WHEN 'M' THEN 'B.M' ELSE 'B' END
    WHERE b.codigo_cuadro = 'BIENES' AND b.codigo_rubro IN ('X', 'M', 'SALDO')
      AND abs(b.valor_musd - n.valor_musd) > 0.5$q$),
('REM_X1', 'Remesas de trabajadores de la BdP (crédito y débito) = suma de los 3 meses del trimestre en hogares.fact_remesas_mes (RECIBIDAS y ENVIADAS), ±0,5 musd. Solo desde 2025-T1 y trimestres completos; solo lectura sobre hogares', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$WITH h AS (
      SELECT d.anio, d.trimestre, r.tipo_transaccion, sum(r.monto_usd) / 1e6 AS musd
      FROM hogares.fact_remesas_mes r
      JOIN ref.dim_fecha d USING (fecha_id)
      GROUP BY d.anio, d.trimestre, r.tipo_transaccion
      HAVING count(DISTINCT d.mes) = 3)
    SELECT v.fecha_id, v.codigo_rubro, v.valor_musd AS bdp, h.musd AS hogares
    FROM banco_central.vw_cuadro_valor v
    JOIN ref.dim_fecha d USING (fecha_id)
    JOIN h ON h.anio = d.anio AND h.trimestre = d.trimestre
     AND h.tipo_transaccion = CASE v.codigo_rubro WHEN 'CC.IS.CR.SOC.REM' THEN 'RECIBIDAS' ELSE 'ENVIADAS' END
    WHERE v.codigo_cuadro = 'BDP_NORMALIZADA' AND v.periodicidad = 'TRIMESTRAL'
      AND v.codigo_rubro IN ('CC.IS.CR.SOC.REM', 'CC.IS.DB.SOC.REM')
      AND v.fecha >= DATE '2025-03-31'
      AND abs(v.valor_musd - h.musd) > 0.5$q$),
('BDP_F1', 'Frescura: el último trimestre de la BdP tiene menos de 200 días (el BCE publica con unos 5 meses de rezago)', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT max(fecha) AS ultimo_trimestre FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro = 'BDP_NORMALIZADA' AND periodicidad = 'TRIMESTRAL'
    HAVING max(fecha) < current_date - 200$q$)
ON CONFLICT (codigo) DO NOTHING;
