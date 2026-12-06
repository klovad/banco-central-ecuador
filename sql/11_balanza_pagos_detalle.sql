-- Detalle de cuentas del boletín de balanza de pagos: servicios, ingreso primario, ingreso
-- secundario y financiamiento excepcional, en fact_cuadro_periodo (años y trimestres).

INSERT INTO banco_central.dim_cuadro
    (codigo_cuadro, titulo, fuente, archivo, hoja, metodologia, unidad_origen, frecuencias, naturaleza, nota)
VALUES
('SERVICIOS', 'Balanza de servicios', 'balanza_pagos',
 'boletin<NN>/5_Servicios.xlsx', 'Servicios-Anual-Trimestral', 'MBP6 (FMI)',
 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO',
 'Doce categorías del MBP6 (transportes, viajes, financieros…) con su detalle. Cada concepto en tres rubros: saldo (código), crédito (.CR) y débito (.DB); saldo = crédito − débito (regla BDP_S1). La fila de transportes difiere de la suma de sus modos en hasta 1,5 musd y el total de servicios cuadra con los modos: ni transportes ni el total se marcan como suma de sus componentes. Desde 2016.'),
('INGRESO_PRIMARIO', 'Ingreso primario', 'balanza_pagos',
 'boletin<NN>/6_Ingreso_primario.xlsx', 'IP-Anual-Trimestral', 'MBP6 (FMI)',
 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO',
 'Remuneración de empleados y renta de la inversión (directa, de cartera, otra inversión, activos de reserva). Saldo (código), crédito (.CR) y débito (.DB). Los intereses de otra inversión excluyen los bonos (nota de la fuente). Desde 2016.'),
('INGRESO_SECUNDARIO', 'Ingreso secundario', 'balanza_pagos',
 'boletin<NN>/7_Ingreso_secundario.xlsx', 'IS-Anual-Trimestral', 'MBP6 (FMI)',
 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO',
 'Transferencias corrientes del gobierno general y de sociedades, hogares e ISFLSH, por crédito (.CR) y débito (.DB). Las remesas de trabajadores son "de las cuales" de las transferencias personales: estas no se marcan como su suma. Desde 2016.'),
('FINANCIAMIENTO_EXCEPCIONAL', 'Financiamiento excepcional', 'balanza_pagos',
 'boletin<NN>/2_Financiamiento_Excepcional.xlsx', 'Finanexcep Anual-Trimestral', 'MBP6 (FMI)',
 'Millones de USD', 'TRIMESTRAL, ANUAL', 'FLUJO',
 'Partidas de memorando de la BdP: condonación de deudas, refinanciamiento, giros sobre préstamos de apoyo a la balanza de pagos y atrasos (acumulación, cancelación, refinanciamiento, condonación). En 2020 el anual reparte distinto que los trimestres entre amortizaciones e intereses (regla BCE_T2). Desde 2016.')
ON CONFLICT (codigo_cuadro) DO NOTHING;

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('BDP_S1', 'Detalle de la BdP (servicios, ingreso primario y secundario): saldo = crédito − débito en cada concepto, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$SELECT s.codigo_cuadro, s.codigo_rubro, s.fecha_id, s.periodicidad, s.valor_musd AS saldo,
           cr.valor_musd - db.valor_musd AS credito_menos_debito
    FROM banco_central.vw_cuadro_valor s
    JOIN banco_central.vw_cuadro_valor cr
      ON cr.codigo_cuadro = s.codigo_cuadro AND cr.codigo_rubro = s.codigo_rubro || '.CR'
     AND cr.fecha_id = s.fecha_id AND cr.periodicidad = s.periodicidad
    JOIN banco_central.vw_cuadro_valor db
      ON db.codigo_cuadro = s.codigo_cuadro AND db.codigo_rubro = s.codigo_rubro || '.DB'
     AND db.fecha_id = s.fecha_id AND db.periodicidad = s.periodicidad
    WHERE s.codigo_cuadro IN ('SERVICIOS', 'INGRESO_PRIMARIO', 'INGRESO_SECUNDARIO')
      AND abs(s.valor_musd - (cr.valor_musd - db.valor_musd)) > 0.5$q$),
('BDP_C2', 'Totales de servicios, ingreso primario e ingreso secundario (saldo, crédito y débito) = los de la BdP normalizada, ±0,5 musd', 'banco_central.fact_cuadro_periodo', 'WARN',
 $q$WITH m(codigo_cuadro, codigo_rubro, rubro_bdp) AS (VALUES
      ('SERVICIOS', 'S', 'S'), ('SERVICIOS', 'S.CR', 'S.X'), ('SERVICIOS', 'S.DB', 'S.M'),
      ('INGRESO_PRIMARIO', 'IP', 'CC.IP'), ('INGRESO_PRIMARIO', 'IP.CR', 'CC.IP.CR'), ('INGRESO_PRIMARIO', 'IP.DB', 'CC.IP.DB'),
      ('INGRESO_SECUNDARIO', 'IS', 'CC.IS'), ('INGRESO_SECUNDARIO', 'IS.CR', 'CC.IS.CR'), ('INGRESO_SECUNDARIO', 'IS.DB', 'CC.IS.DB'))
    SELECT d.codigo_cuadro, d.codigo_rubro, d.fecha_id, d.periodicidad, d.valor_musd AS detalle, n.valor_musd AS bdp
    FROM m
    JOIN banco_central.vw_cuadro_valor d ON d.codigo_cuadro = m.codigo_cuadro AND d.codigo_rubro = m.codigo_rubro
    JOIN banco_central.vw_cuadro_valor n
      ON n.codigo_cuadro = 'BDP_NORMALIZADA' AND n.codigo_rubro = m.rubro_bdp
     AND n.fecha_id = d.fecha_id AND n.periodicidad = d.periodicidad
    WHERE abs(d.valor_musd - n.valor_musd) > 0.5$q$)
ON CONFLICT (codigo) DO NOTHING;
