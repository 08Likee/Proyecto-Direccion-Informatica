-- C2/A09. Archivo privado y fuente contextual; no se alteran tablas.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET LOCAL lock_timeout='10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo aceptación 127.0.0.1:5433'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS(SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU31_ASISTENTE_BETA') OR to_regprocedure('asistencia.fn_fuente_consulta_cu31_beta(bigint,bigint,bigint,jsonb)') IS NULL OR to_regprocedure('asistencia.fn_adjunto_privado_cu31_beta(bigint,bigint,bigint,bigint,text,text,varchar,bigint,varchar)') IS NOT NULL THEN RAISE EXCEPTION 'Falta 034 o migración ya aplicada'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_class WHERE oid='asistencia.archivo_conversacional'::regclass AND pg_get_userbyid(relowner)='di_pruebas_propietario') OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='asistencia.mensaje_archivo'::regclass AND tgname='trg_adjunto_contexto' AND NOT tgisinternal) THEN RAISE EXCEPTION 'Diseño físico no reconocido'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
CREATE FUNCTION asistencia.fn_adjunto_privado_cu31_beta(p_actor bigint,p_chat bigint,p_usuario bigint,p_respuesta bigint,p_nombre text,p_ref text,p_mime varchar,p_tamano bigint,p_hash varchar) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v_id bigint;
BEGIN
 IF p_actor IS NULL OR p_chat IS NULL OR p_usuario IS NULL OR p_respuesta IS NULL OR p_nombre IS NULL OR length(p_nombre) NOT BETWEEN 1 AND 250 OR p_ref IS NULL OR p_ref !~ '^beta-privado:[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$' OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet') OR p_tamano IS NULL OR p_tamano NOT BETWEEN 12 AND 10000000 OR p_hash IS NULL OR p_hash !~ '^[a-f0-9]{64}$' THEN RAISE EXCEPTION 'Metadatos no admitidos'; END IF;
 PERFORM 1 FROM asistencia.conversacion v JOIN asistencia.mensaje_conversacion u USING(id_conversacion) JOIN asistencia.mensaje_conversacion r ON r.id_conversacion=v.id_conversacion AND r.id_mensaje_respondido=u.id_mensaje WHERE v.id_cuenta=p_actor AND v.id_conversacion=p_chat AND u.id_mensaje=p_usuario AND r.id_mensaje=p_respuesta AND u.tipo_emisor='USUARIO' AND r.tipo_emisor='SISTEMA' AND u.ambito_consulta='DOCUMENTAL' AND r.ambito_consulta='DOCUMENTAL' AND r.numero_mensaje=u.numero_mensaje+1 FOR UPDATE OF u,r;
 IF NOT FOUND OR EXISTS(SELECT 1 FROM asistencia.mensaje_archivo WHERE id_mensaje=p_usuario) OR EXISTS(SELECT 1 FROM asistencia.fuente_mensaje WHERE id_mensaje IN (p_usuario,p_respuesta)) OR (SELECT count(*) FROM asistencia.archivo_conversacional WHERE id_conversacion=p_chat)>=5 THEN RAISE EXCEPTION 'Turno no disponible'; END IF;
 INSERT INTO administrativo.archivo_documental(nombre_original,tipo_soporte,referencia_almacenamiento,tipo_contenido,tamano_bytes,hash_contenido,procedencia_archivo,fecha_registro_archivo) VALUES(p_nombre,'DIGITAL',p_ref,p_mime,p_tamano,p_hash,'CONVERSACIONAL',clock_timestamp()) RETURNING id_archivo INTO v_id;
 INSERT INTO asistencia.archivo_conversacional(id_archivo,id_conversacion) VALUES(v_id,p_chat);
 INSERT INTO asistencia.mensaje_archivo(id_mensaje,id_archivo) VALUES(p_usuario,v_id);
 INSERT INTO asistencia.fuente_mensaje(tipo_fuente,referencia_ubicacion_origen,fecha_consulta_fuente,id_mensaje,id_archivo) VALUES('ARCHIVO','CU31_DOCUMENTAL_V1',clock_timestamp(),p_respuesta,v_id);
 RETURN v_id;
END $$;
CREATE FUNCTION asistencia.fn_original_privado_cu31_beta(p_actor bigint,p_chat bigint,p_mensaje bigint,p_archivo bigint) RETURNS TABLE(nombre text,referencia text,hash varchar,tamano bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT a.nombre_original,a.referencia_almacenamiento,a.hash_contenido,a.tamano_bytes FROM asistencia.conversacion v JOIN asistencia.mensaje_conversacion r USING(id_conversacion) JOIN asistencia.mensaje_conversacion u ON u.id_mensaje=r.id_mensaje_respondido AND u.id_conversacion=v.id_conversacion JOIN asistencia.mensaje_archivo ma ON ma.id_mensaje=u.id_mensaje JOIN asistencia.archivo_conversacional ac ON ac.id_archivo=ma.id_archivo AND ac.id_conversacion=v.id_conversacion JOIN administrativo.archivo_documental a ON a.id_archivo=ac.id_archivo JOIN asistencia.fuente_mensaje f ON f.id_mensaje=r.id_mensaje AND f.id_archivo=a.id_archivo
 WHERE v.id_cuenta=p_actor AND v.id_conversacion=p_chat AND r.id_mensaje=p_mensaje AND a.id_archivo=p_archivo AND a.procedencia_archivo='CONVERSACIONAL' AND a.tipo_soporte='DIGITAL' AND r.tipo_emisor='SISTEMA' AND u.tipo_emisor='USUARIO' AND r.ambito_consulta='DOCUMENTAL' AND u.ambito_consulta='DOCUMENTAL' AND r.numero_mensaje=u.numero_mensaje+1 AND f.tipo_fuente='ARCHIVO' AND f.referencia_ubicacion_origen='CU31_DOCUMENTAL_V1' AND f.id_fuente_consulta IS NULL AND f.tipo_recurso IS NULL AND f.id_recurso IS NULL
$$;
REVOKE ALL ON FUNCTION asistencia.fn_adjunto_privado_cu31_beta(bigint,bigint,bigint,bigint,text,text,varchar,bigint,varchar),asistencia.fn_original_privado_cu31_beta(bigint,bigint,bigint,bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION asistencia.fn_adjunto_privado_cu31_beta(bigint,bigint,bigint,bigint,text,text,varchar,bigint,varchar),asistencia.fn_original_privado_cu31_beta(bigint,bigint,bigint,bigint) TO di_beta_seguridad;
COMMIT;
