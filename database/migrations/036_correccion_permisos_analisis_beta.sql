-- C2/A09: el control diferido del adjunto se ejecuta también al COMMIT,
-- fuera del contexto SECURITY DEFINER de fn_adjunto_privado_cu31_beta.
-- No se otorga acceso directo a mensaje_archivo ni se altera el control físico.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET LOCAL lock_timeout='10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo aceptación 127.0.0.1:5433'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS(SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_proc WHERE oid=to_regprocedure('asistencia.fn_adjunto_privado_cu31_beta(bigint,bigint,bigint,bigint,text,text,varchar,bigint,varchar)') AND prosecdef AND pg_get_userbyid(proowner)='di_pruebas_propietario') OR to_regprocedure('asistencia.fn_original_privado_cu31_beta(bigint,bigint,bigint,bigint)') IS NULL THEN RAISE EXCEPTION 'Falta migración 035'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
-- Verificar cuerpo original y ámbito de ejecución antes de elevar el contexto.
DO $guard$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_proc p WHERE p.oid=to_regprocedure('asistencia.fn_adjunto_fuente_final()') AND p.prorettype='trigger'::regtype AND pg_get_userbyid(p.proowner)='di_pruebas_propietario' AND p.proconfig=ARRAY['search_path=pg_catalog'] AND btrim(regexp_replace(p.prosrc,'[[:space:]]+',' ','g'))=btrim(regexp_replace($body$
DECLARE v_m bigint;
BEGIN
    IF TG_OP='DELETE' THEN v_m:=OLD.id_mensaje; ELSE v_m:=NEW.id_mensaje; END IF;
    IF EXISTS(SELECT 1 FROM asistencia.mensaje_archivo ma JOIN administrativo.archivo_documental a USING(id_archivo)
        WHERE ma.id_mensaje=v_m AND a.procedencia_archivo<>'CONVERSACIONAL' AND NOT EXISTS (
            SELECT 1 FROM asistencia.fuente_mensaje f WHERE f.id_mensaje=ma.id_mensaje AND f.tipo_fuente='ARCHIVO' AND f.id_archivo=ma.id_archivo AND f.tipo_recurso IS NOT NULL)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Adjunto institucional requiere fuente contextual en el mismo mensaje';
    END IF;
    RETURN NULL;
END;
$body$,'[[:space:]]+',' ','g'))) THEN RAISE EXCEPTION 'Función física de integridad no reconocida'; END IF;
 IF (SELECT count(*) FROM pg_trigger WHERE tgfoid='asistencia.fn_adjunto_fuente_final()'::regprocedure)<>2 OR (SELECT count(*) FROM pg_trigger WHERE tgfoid='asistencia.fn_adjunto_fuente_final()'::regprocedure AND tgdeferrable AND tginitdeferred AND tgenabled='O' AND NOT tgisinternal AND ((tgrelid='asistencia.mensaje_archivo'::regclass AND tgname='trg_adjunto_fuente_final' AND tgtype=5) OR (tgrelid='asistencia.fuente_mensaje'::regclass AND tgname='trg_fuente_adjunto_final' AND tgtype=9)))<>2 THEN RAISE EXCEPTION 'Controles diferidos no reconocidos'; END IF;
 IF has_any_column_privilege('di_beta_seguridad','asistencia.mensaje_archivo','SELECT,INSERT,UPDATE,REFERENCES') OR has_table_privilege('di_beta_seguridad','asistencia.mensaje_archivo','DELETE,TRUNCATE,TRIGGER') OR has_any_column_privilege('di_beta_portal','asistencia.mensaje_archivo','SELECT,INSERT,UPDATE,REFERENCES') OR has_table_privilege('di_beta_portal','asistencia.mensaje_archivo','DELETE,TRUNCATE,TRIGGER') THEN RAISE EXCEPTION 'Permisos directos de adjuntos no esperados'; END IF;
END $guard$;
ALTER FUNCTION asistencia.fn_adjunto_fuente_final() SECURITY DEFINER;
ALTER FUNCTION asistencia.fn_adjunto_fuente_final() SET search_path=pg_catalog;
REVOKE ALL ON FUNCTION asistencia.fn_adjunto_fuente_final() FROM PUBLIC,di_beta_seguridad,di_beta_portal;
-- PostgreSQL comprueba EXECUTE al crear el trigger; el disparo existente se
-- conserva. El cuerpo devuelve NULL o lanza 23514, sin proyectar datos.
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_proc WHERE oid='asistencia.fn_adjunto_fuente_final()'::regprocedure AND prosecdef AND pg_get_userbyid(proowner)='di_pruebas_propietario' AND proconfig=ARRAY['search_path=pg_catalog']) OR has_function_privilege('di_beta_seguridad','asistencia.fn_adjunto_fuente_final()','EXECUTE') OR has_function_privilege('di_beta_portal','asistencia.fn_adjunto_fuente_final()','EXECUTE') THEN RAISE EXCEPTION 'Aislamiento del control diferido no verificado'; END IF;
END $$;
COMMIT;
