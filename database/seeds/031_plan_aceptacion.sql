-- Plan inequívocamente ficticio; no se crean planes institucionales por inferencia.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET LOCAL lock_timeout='10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo instancia de aceptación 127.0.0.1:5433'; END IF;
 IF (SELECT count(*) FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('CU16_TITULACION_BETA','CU17_INVESTIGACION_BETA'))<>2 THEN RAISE EXCEPTION 'Falta migracion 031'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
INSERT INTO academico.plan_curricular(codigo_plan,carrera_referencia) VALUES('C2A05-FICTICIO','C2A05 FICTICIO - SIN VALIDEZ INSTITUCIONAL') ON CONFLICT(carrera_referencia,codigo_plan) DO NOTHING;
DO $$ BEGIN
 IF (SELECT count(*) FROM academico.plan_curricular WHERE codigo_plan='C2A05-FICTICIO' AND carrera_referencia='C2A05 FICTICIO - SIN VALIDEZ INSTITUCIONAL')<>1 THEN RAISE EXCEPTION 'Marcador ficticio ambiguo'; END IF;
END $$;
COMMIT;
