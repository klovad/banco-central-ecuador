-- Resolución de países reportados contra ref.dim_pais (empresas-ecuador, migración 17, E12).
-- El nombre se normaliza como ref.alias_pais.nombre_norm (nucleo.texto.normalizar_nombre:
-- mayúsculas, sin tildes, A-Z0-9 y espacios simples) y se busca ahí.

ALTER TABLE staging_banco_central.indice_externo
    ADD COLUMN IF NOT EXISTS pais_reportado_norm TEXT;
ALTER TABLE banco_central.dim_pais_reportado
    ADD COLUMN IF NOT EXISTS nombre_norm TEXT;
COMMENT ON COLUMN banco_central.dim_pais_reportado.nombre_norm IS 'Nombre normalizado como ref.alias_pais.nombre_norm; llave de la resolución.';

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'dim_pais_reportado_pais_id_fkey') THEN
        ALTER TABLE banco_central.dim_pais_reportado
            ADD CONSTRAINT dim_pais_reportado_pais_id_fkey FOREIGN KEY (pais_id) REFERENCES ref.dim_pais;
    END IF;
END $$;

COMMENT ON COLUMN banco_central.dim_pais_reportado.pais_id IS 'País en ref.dim_pais, resuelto por ref.alias_pais. NULL en regiones y agregados, o si el nombre no tiene alias (NO_RESUELTA: pedir el alias a empresas-ecuador).';
COMMENT ON COLUMN banco_central.dim_pais_reportado.estado_resolucion IS 'RESUELTA (tiene pais_id), NO_RESUELTA (país sin alias en ref.alias_pais), NO_APLICA (regiones y agregados). PENDIENTE_REF quedó de antes de que existiera ref.dim_pais y ya no se asigna.';

CREATE OR REPLACE VIEW banco_central.vw_indice_externo AS
SELECT i.codigo_indice, i.nombre AS indice, i.base, p.nombre_reportado AS pais_reportado, p.tipo AS tipo_pais,
       p.pais_id, p.estado_resolucion, f.fecha_id, d.fecha, f.periodicidad, f.valor_indice, f.fecha_publicacion,
       rp.alfa3 AS pais_alfa3, rp.nombre AS pais_nombre_iso
FROM banco_central.fact_indice_externo f
JOIN banco_central.dim_indice_externo i USING (indice_externo_id)
JOIN banco_central.dim_pais_reportado p USING (pais_reportado_id)
JOIN ref.dim_fecha d USING (fecha_id)
LEFT JOIN ref.dim_pais rp ON rp.pais_id = p.pais_id;
COMMENT ON VIEW banco_central.vw_indice_externo IS 'Índices externos del BCE (ITCER efectivo y bilateral, IPX, IPM, ITI) en formato largo, con el índice, su base, el país reportado y su país ISO (ref.dim_pais; NULL en TODOS). Mensual (fin de mes) y anual (31-dic) según la fuente.';

INSERT INTO meta_banco_central.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('GEO_P1', 'Todo país reportado (tipo PAIS) está resuelto contra ref.dim_pais; si no, pedir el alias a empresas-ecuador', 'banco_central.dim_pais_reportado', 'WARN',
 $q$SELECT nombre_reportado, nombre_norm, estado_resolucion
    FROM banco_central.dim_pais_reportado
    WHERE tipo = 'PAIS' AND estado_resolucion <> 'RESUELTA'$q$)
ON CONFLICT (codigo) DO NOTHING;
