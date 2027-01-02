-- La correspondencia entre las ramas de la inversión directa y la CIIU pasa de `ref` a este
-- repositorio: es el único que la usa (G18). ref-ecuador borra la suya en su migración 04,
-- que debe aplicarse después de esta.

CREATE TABLE banco_central.puente_rama_bce_ciiu (
    rama_bce         TEXT NOT NULL,
    rama_bce_norm    TEXT NOT NULL,
    ciiu_seccion     TEXT NOT NULL REFERENCES ref.dim_actividad (ciiu_codigo),
    correspondencia  TEXT NOT NULL CHECK (correspondencia IN ('EXACTA', 'APROXIMADA')),
    nota             TEXT NOT NULL,
    PRIMARY KEY (rama_bce_norm, ciiu_seccion)
);
COMMENT ON TABLE banco_central.puente_rama_bce_ciiu IS 'Ramas de actividad propias del BCE (inversión directa por rama) → sección CIIU 4. Una fila por par rama × sección. EXACTA: la sección corresponde a la rama; APROXIMADA: la sección cubre solo parte de la rama o incluye más actividades (ver nota).';
COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.rama_bce IS 'Nombre de la rama como la publica el BCE, con ortografía correcta.';
COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.rama_bce_norm IS 'Nombre de la rama normalizado (nucleo_ecuador.texto.normalizar_nombre), para unir con dim_rama_bce.';
COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.ciiu_seccion IS 'Sección CIIU 4 (fila de nivel 1 de ref.dim_actividad).';
COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.correspondencia IS 'EXACTA o APROXIMADA.';
COMMENT ON COLUMN banco_central.puente_rama_bce_ciiu.nota IS 'Qué cubre la sección respecto de la rama.';

INSERT INTO banco_central.puente_rama_bce_ciiu (rama_bce, rama_bce_norm, ciiu_seccion, correspondencia, nota) VALUES
('Agricultura, silvicultura, caza y pesca', 'AGRICULTURA SILVICULTURA CAZA Y PESCA', 'A', 'EXACTA', 'Sección A (agricultura, ganadería, silvicultura y pesca)'),
('Explotación de minas y canteras', 'EXPLOTACION DE MINAS Y CANTERAS', 'B', 'EXACTA', 'Sección B'),
('Industria manufacturera', 'INDUSTRIA MANUFACTURERA', 'C', 'EXACTA', 'Sección C'),
('Electricidad, gas y agua', 'ELECTRICIDAD GAS Y AGUA', 'D', 'EXACTA', 'La sección D cubre electricidad y gas'),
('Electricidad, gas y agua', 'ELECTRICIDAD GAS Y AGUA', 'E', 'APROXIMADA', 'La sección E incluye el suministro de agua, pero también alcantarillado, desechos y descontaminación'),
('Construcción', 'CONSTRUCCION', 'F', 'EXACTA', 'Sección F'),
('Comercio', 'COMERCIO', 'G', 'EXACTA', 'Sección G (comercio al por mayor y al por menor; reparación de vehículos)'),
('Transporte, almacenamiento y comunicaciones', 'TRANSPORTE ALMACENAMIENTO Y COMUNICACIONES', 'H', 'EXACTA', 'La sección H cubre transporte y almacenamiento'),
('Transporte, almacenamiento y comunicaciones', 'TRANSPORTE ALMACENAMIENTO Y COMUNICACIONES', 'J', 'APROXIMADA', 'La sección J incluye las telecomunicaciones (división 61), pero también edición, audiovisual e informática'),
('Servicios prestados a las empresas', 'SERVICIOS PRESTADOS A LAS EMPRESAS', 'K', 'APROXIMADA', 'Actividades financieras y de seguros: el BCE las incluye en esta rama (nota 2 de ID_Rama.xlsx)'),
('Servicios prestados a las empresas', 'SERVICIOS PRESTADOS A LAS EMPRESAS', 'M', 'APROXIMADA', 'Actividades profesionales, científicas y técnicas: parte de los servicios a empresas'),
('Servicios prestados a las empresas', 'SERVICIOS PRESTADOS A LAS EMPRESAS', 'N', 'APROXIMADA', 'Actividades de servicios administrativos y de apoyo: parte de los servicios a empresas'),
('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'O', 'APROXIMADA', 'Administración pública y defensa (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)'),
('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'P', 'APROXIMADA', 'Enseñanza (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)'),
('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'Q', 'APROXIMADA', 'Salud y asistencia social (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)'),
('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'R', 'APROXIMADA', 'Artes, entretenimiento y recreación (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)'),
('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'S', 'APROXIMADA', 'Otras actividades de servicios (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)'),
('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'T', 'APROXIMADA', 'Hogares como empleadores (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)'),
('Servicios comunales, sociales y personales', 'SERVICIOS COMUNALES SOCIALES Y PERSONALES', 'U', 'APROXIMADA', 'Organizaciones extraterritoriales (en la CIIU rev. 2, gran división 9: servicios comunales, sociales y personales)');

CREATE OR REPLACE VIEW banco_central.vw_inversion_directa_rama AS
SELECT d.fecha_id, d.fecha, f.periodicidad, r.rama_bce, r.tipo, f.flujo_neto_musd,
       p.ciiu_secciones, p.correspondencia
FROM banco_central.fact_inversion_directa_rama f
JOIN banco_central.dim_rama_bce r USING (rama_bce_id)
JOIN ref.dim_fecha d USING (fecha_id)
LEFT JOIN (
    SELECT rama_bce_norm, string_agg(ciiu_seccion, ', ' ORDER BY ciiu_seccion) AS ciiu_secciones,
           CASE WHEN count(*) = 1 AND bool_and(correspondencia = 'EXACTA') THEN 'EXACTA' ELSE 'APROXIMADA' END AS correspondencia
    FROM banco_central.puente_rama_bce_ciiu GROUP BY rama_bce_norm
) p ON p.rama_bce_norm = r.rama_bce_norm;
COMMENT ON VIEW banco_central.vw_inversion_directa_rama IS 'Flujo neto de inversión directa por rama del BCE (millones de USD), con las secciones CIIU 4 que le corresponden según banco_central.puente_rama_bce_ciiu. correspondencia = EXACTA solo si la rama equivale a una única sección; las ramas que abarcan varias secciones no se reparten entre ellas (no se infiere la distribución).';

COMMENT ON TABLE banco_central.dim_rama_bce IS 'Ramas de actividad propias del BCE en la inversión directa (9 ramas y TOTAL). No son CIIU: la correspondencia con secciones CIIU 4 está en puente_rama_bce_ciiu, unida por rama_bce_norm.';
COMMENT ON COLUMN banco_central.dim_rama_bce.rama_bce_norm IS 'Nombre normalizado (nucleo_ecuador.texto.normalizar_nombre), llave de puente_rama_bce_ciiu.';

UPDATE meta_banco_central.regla_calidad
SET descripcion = 'Toda rama del BCE tiene correspondencia en banco_central.puente_rama_bce_ciiu; si no, agregarla con una migración',
    consulta = replace(consulta, 'ref.puente_rama_bce_ciiu', 'banco_central.puente_rama_bce_ciiu')
WHERE codigo = 'IED_R1';
