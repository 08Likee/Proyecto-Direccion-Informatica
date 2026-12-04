-- Dos ambientes inequívocamente ficticios, sólo para C2 A04. No altera el catálogo real.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET LOCAL lock_timeout='10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo instancia de aceptación 127.0.0.1:5433'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU15_AMBIENTES_BETA') OR NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU14_EVENTOS_BETA') THEN RAISE EXCEPTION 'Falta migracion 030'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
INSERT INTO administrativo.ambiente(nombre_ambiente) SELECT v.nombre FROM (VALUES ('C2A04 FICTICIO A - SIN VALIDEZ INSTITUCIONAL'),('C2A04 FICTICIO B - SIN VALIDEZ INSTITUCIONAL')) v(nombre) WHERE NOT EXISTS(SELECT 1 FROM administrativo.ambiente a WHERE a.nombre_ambiente=v.nombre);
DO $$ BEGIN
 IF (SELECT count(*) FROM administrativo.ambiente WHERE nombre_ambiente='C2A04 FICTICIO A - SIN VALIDEZ INSTITUCIONAL')<>1 OR (SELECT count(*) FROM administrativo.ambiente WHERE nombre_ambiente='C2A04 FICTICIO B - SIN VALIDEZ INSTITUCIONAL')<>1 THEN RAISE EXCEPTION 'Marcadores ficticios ambiguos'; END IF;
END $$;
COMMIT;
