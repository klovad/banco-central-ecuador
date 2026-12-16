-- BCE: movimiento de la deuda externa privada (DeudaExternaPrivada.xlsx), mismo formato que
-- el de la deuda pública (docs/fuentes/bce_deuda_externa.md, BC11).

INSERT INTO banco_central.dim_cuadro
    (codigo_cuadro, titulo, fuente, archivo, hoja, metodologia, unidad_origen, frecuencias, naturaleza, nota)
VALUES
('DEUDA_EXTERNA_PRIVADA', 'Movimiento de la deuda externa privada', 'deuda_externa',
 'DeudaExternaPrivada.xlsx', 'Deuda Externa Privada', NULL,
 'Millones de USD', 'MENSUAL, ANUAL', 'SALDO',
 'Códigos = letras de fórmula de la fuente: m (saldo final) = a (saldo inicial del año) + d (desembolsos) − h (amortizaciones) + l (ajustes); k = intereses. Amortizaciones e intereses incluyen montos "no registrados". Desembolsos, amortizaciones, intereses y ajustes van ACUMULADOS EN EL AÑO (BC11): el anual es igual a diciembre. Anual desde 2007 y mensual desde 2008-01.')
ON CONFLICT (codigo_cuadro) DO NOTHING;

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('DEU_C2', 'La deuda privada de la deuda externa total coincide con el saldo final (m) del movimiento de la deuda privada, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT t.fecha_id, t.valor_musd AS total_privada, p.valor_musd AS movimiento
    FROM banco_central.vw_cuadro_valor t
    JOIN banco_central.vw_cuadro_valor p
      ON p.codigo_cuadro = 'DEUDA_EXTERNA_PRIVADA' AND p.codigo_rubro = 'm'
     AND p.fecha_id = t.fecha_id AND p.periodicidad = 'MENSUAL'
    WHERE t.codigo_cuadro = 'DEUDA_EXTERNA_TOTAL' AND t.codigo_rubro = 'PRIV' AND t.periodicidad = 'MENSUAL'
      AND abs(t.valor_musd - p.valor_musd) > 0.5$q$),
('DEU_I3', 'Deuda privada: el saldo inicial de cada año es el saldo final del año anterior, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT i.fecha_id, i.valor_musd AS saldo_inicial, f.valor_musd AS saldo_final_anterior
    FROM banco_central.vw_cuadro_valor i
    JOIN banco_central.vw_cuadro_valor f
      ON f.codigo_cuadro = i.codigo_cuadro AND f.codigo_rubro = 'm' AND f.periodicidad = 'ANUAL'
     AND f.fecha = (i.fecha - INTERVAL '1 year')::date
    WHERE i.codigo_cuadro = 'DEUDA_EXTERNA_PRIVADA' AND i.codigo_rubro = 'a' AND i.periodicidad = 'ANUAL'
      AND abs(i.valor_musd - f.valor_musd) > 0.5$q$)
ON CONFLICT (codigo) DO NOTHING;
