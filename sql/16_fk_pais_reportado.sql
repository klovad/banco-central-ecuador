-- Vínculo de banco_central.dim_pais_reportado con ref.dim_pais en las bases nuevas.
-- sql/09 lo crea solo si no existe una restricción con ese nombre, pero busca en toda la
-- base: si hogares-ecuador se instaló antes, su tabla del mismo nombre ya lo usa y se omite.
-- Aquí se busca en la tabla. Donde el vínculo ya existe no cambia nada.

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint
                   WHERE conrelid = 'banco_central.dim_pais_reportado'::regclass
                     AND conname = 'dim_pais_reportado_pais_id_fkey') THEN
        ALTER TABLE banco_central.dim_pais_reportado
            ADD CONSTRAINT dim_pais_reportado_pais_id_fkey FOREIGN KEY (pais_id) REFERENCES ref.dim_pais;
    END IF;
END $$;
