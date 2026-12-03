-- BCE: deuda externa (docs/fuentes/bce_deuda_externa.md): saldo total mensual (pública,
-- privada, total) y movimiento de la deuda pública, en fact_cuadro_periodo.

INSERT INTO banco_central.dim_cuadro
    (codigo_cuadro, titulo, fuente, archivo, hoja, metodologia, unidad_origen, frecuencias, naturaleza, nota)
VALUES
('DEUDA_EXTERNA_TOTAL', 'Deuda externa total', 'deuda_externa',
 'DeudaExternaTotalMensual.xlsx', 'Deuda Externa Total', NULL,
 'Millones de USD', 'MENSUAL', 'SALDO',
 'Saldo a fin de mes de la deuda externa pública (PUB), privada (PRIV) y total (TOTAL). PUB incluye los atrasos de intereses: es igual a p (saldo final más atrasos) de DEUDA_EXTERNA_PUBLICA. Las columnas de % del PIB y de variación no se cargan (derivadas). Desde 2008-01.'),
('DEUDA_EXTERNA_PUBLICA', 'Movimiento de la deuda externa pública', 'deuda_externa',
 'DeudaExternaPublica.xlsx', 'Deuda Externa Pública', NULL,
 'Millones de USD', 'MENSUAL, ANUAL', 'SALDO',
 'Códigos = letras de fórmula de la fuente: n (saldo final) = a (saldo inicial del año) + f (desembolsos) − i (amortizaciones) + m (ajustes); p = n + o (atrasos de intereses). Desembolsos, amortizaciones, intereses y ajustes van ACUMULADOS EN EL AÑO: en el dato mensual, de enero a ese mes; en el anual, el año completo (por eso el anual es igual a diciembre). Anual desde 1996 (1996-1999 solo en staging, BC6) y mensual desde 2000-01.')
ON CONFLICT (codigo_cuadro) DO NOTHING;

CREATE OR REPLACE VIEW banco_central.vw_deuda_externa_mes AS
SELECT f.fecha_id,
       max(f.valor_musd) FILTER (WHERE c.codigo_cuadro = 'DEUDA_EXTERNA_TOTAL' AND r.codigo_rubro = 'PUB')   AS deuda_publica_musd,
       max(f.valor_musd) FILTER (WHERE c.codigo_cuadro = 'DEUDA_EXTERNA_TOTAL' AND r.codigo_rubro = 'PRIV')  AS deuda_privada_musd,
       max(f.valor_musd) FILTER (WHERE c.codigo_cuadro = 'DEUDA_EXTERNA_TOTAL' AND r.codigo_rubro = 'TOTAL') AS deuda_total_musd,
       max(f.valor_musd) FILTER (WHERE c.codigo_cuadro = 'DEUDA_EXTERNA_PUBLICA' AND r.codigo_rubro = 'o')   AS atrasos_intereses_publica_musd
FROM banco_central.fact_cuadro_periodo f
JOIN banco_central.dim_rubro r USING (rubro_id)
JOIN banco_central.dim_cuadro c USING (cuadro_id)
WHERE c.codigo_cuadro IN ('DEUDA_EXTERNA_TOTAL', 'DEUDA_EXTERNA_PUBLICA') AND f.periodicidad = 'MENSUAL'
GROUP BY f.fecha_id;
COMMENT ON VIEW banco_central.vw_deuda_externa_mes IS 'Saldo de la deuda externa pública, privada y total a fin de mes (desde 2008-01) y atrasos de intereses de la deuda pública (desde 2000-01), en millones de USD. Fuente: BCE, DeudaExternaTotalMensual.xlsx y DeudaExternaPublica.xlsx. Los flujos de la deuda pública (acumulados en el año) están en vw_cuadro_valor, cuadro DEUDA_EXTERNA_PUBLICA.';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('DEU_K1', 'Cada mes de la deuda externa total tiene pública, privada y total, y cada periodo de la deuda pública tiene su saldo final', 'banco_central.fact_cuadro_periodo', 'ERROR',
 $q$SELECT codigo_cuadro, fecha_id, periodicidad, count(*) AS rubros
    FROM banco_central.vw_cuadro_valor
    WHERE (codigo_cuadro = 'DEUDA_EXTERNA_TOTAL' AND codigo_rubro IN ('PUB', 'PRIV', 'TOTAL'))
       OR (codigo_cuadro = 'DEUDA_EXTERNA_PUBLICA' AND codigo_rubro = 'n')
    GROUP BY codigo_cuadro, fecha_id, periodicidad
    HAVING count(*) < CASE codigo_cuadro WHEN 'DEUDA_EXTERNA_TOTAL' THEN 3 ELSE 1 END$q$),
('DEU_I2', 'Deuda pública: el saldo inicial de cada año es el saldo final del año anterior, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT i.fecha_id, i.valor_musd AS saldo_inicial, f.valor_musd AS saldo_final_anterior
    FROM banco_central.vw_cuadro_valor i
    JOIN banco_central.vw_cuadro_valor f
      ON f.codigo_cuadro = i.codigo_cuadro AND f.codigo_rubro = 'n' AND f.periodicidad = 'ANUAL'
     AND f.fecha = (i.fecha - INTERVAL '1 year')::date
    WHERE i.codigo_cuadro = 'DEUDA_EXTERNA_PUBLICA' AND i.codigo_rubro = 'a' AND i.periodicidad = 'ANUAL'
      AND abs(i.valor_musd - f.valor_musd) > 0.5$q$),
('DEU_C1', 'La deuda pública de la deuda externa total coincide con el saldo final más atrasos de intereses (p) del movimiento de la deuda pública, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT t.fecha_id, t.valor_musd AS total_publica, p.valor_musd AS movimiento
    FROM banco_central.vw_cuadro_valor t
    JOIN banco_central.vw_cuadro_valor p
      ON p.codigo_cuadro = 'DEUDA_EXTERNA_PUBLICA' AND p.codigo_rubro = 'p'
     AND p.fecha_id = t.fecha_id AND p.periodicidad = 'MENSUAL'
    WHERE t.codigo_cuadro = 'DEUDA_EXTERNA_TOTAL' AND t.codigo_rubro = 'PUB' AND t.periodicidad = 'MENSUAL'
      AND abs(t.valor_musd - p.valor_musd) > 0.5$q$),
('DEU_F1', 'Frescura: el último mes de la deuda externa total tiene menos de 100 días', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT max(fecha) AS ultimo_mes FROM banco_central.vw_cuadro_valor
    WHERE codigo_cuadro = 'DEUDA_EXTERNA_TOTAL' AND periodicidad = 'MENSUAL'
    HAVING max(fecha) < current_date - 100$q$)
ON CONFLICT (codigo) DO NOTHING;
