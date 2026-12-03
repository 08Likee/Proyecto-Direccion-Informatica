\encoding UTF8
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN
   RAISE EXCEPTION 'Solo instancia de aceptacion local 5433';
 END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
INSERT INTO academico.periodo_academico(gestion,identificacion_periodo,tipo_periodo) VALUES
 (2025,'B24 FICTICIO 01','SEMESTRE_REGULAR'),
 (2025,'B24 FICTICIO 02','SEMESTRE_REGULAR'),
 (2026,'B24 FICTICIO 03','SEMESTRE_REGULAR'),
 (2026,'B24 FICTICIO 04','MESA_EXAMINADORA'),
 (2026,'B24 FICTICIO 05','CURSO_VERANO'),
 (2026,'B24 FICTICIO 06','MESA_EXTRAORDINARIA')
ON CONFLICT(gestion,tipo_periodo,identificacion_periodo) DO NOTHING;
SELECT id_periodo_academico,gestion,identificacion_periodo,tipo_periodo FROM academico.periodo_academico WHERE identificacion_periodo LIKE 'B24 FICTICIO %' ORDER BY identificacion_periodo;
COMMIT;
