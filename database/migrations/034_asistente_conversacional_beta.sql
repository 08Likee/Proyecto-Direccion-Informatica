-- C2/A08. Conversaciones propias y consultas convencionales. Sin DDL de tablas.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET LOCAL lock_timeout = '10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo instancia de aceptación 127.0.0.1:5433'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_constraint WHERE conname='ck_cuenta_tema' AND pg_get_constraintdef(oid) LIKE '%AZUL_MARINO%') OR NOT EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU05_DOCUMENTOS_CORRESPONDENCIA_BETA') OR NOT EXISTS(SELECT 1 FROM seguridad.modulo WHERE codigo_modulo='M02') THEN RAISE EXCEPTION 'Falta cierre C1'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_class WHERE oid='seguridad.rol_permiso'::regclass AND pg_get_userbyid(relowner)='di_pruebas_propietario') OR NOT EXISTS(SELECT 1 FROM seguridad.rol WHERE codigo_rol='DIRECTOR') OR to_regclass('seguridad.v_auditoria_beta') IS NULL THEN RAISE EXCEPTION 'Propietario, rol o vista de aceptación no reconocidos'; END IF;
 IF position('PREPARAR_VERSION_RESULTADOS' in pg_get_viewdef('seguridad.v_auditoria_beta'::regclass))=0 OR position('RECUPERAR_TITULARIDAD' in pg_get_viewdef('seguridad.v_auditoria_beta'::regclass))=0 THEN RAISE EXCEPTION 'Vista de auditoria no corresponde a C1'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU13_PERFILES_BETA') THEN RAISE EXCEPTION 'Falta migracion 027'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU11_12_DOCENTES_BETA') THEN RAISE EXCEPTION 'Falta migracion 028'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU10_POA_BETA') THEN RAISE EXCEPTION 'Falta migracion 029'; END IF;
 IF (SELECT count(*) FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('CU14_EVENTOS_BETA','CU15_AMBIENTES_BETA'))<>2 THEN RAISE EXCEPTION 'Falta migracion 030'; END IF;
 IF (SELECT count(*) FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('CU16_TITULACION_BETA','CU17_INVESTIGACION_BETA'))<>2 THEN RAISE EXCEPTION 'Falta migracion 031'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU24_BUSQUEDA_BETA') OR NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU30_IMPORTACION_BETA') OR NOT EXISTS(SELECT 1 FROM seguridad.modulo WHERE codigo_modulo='M05') OR EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU31_ASISTENTE_BETA') THEN RAISE EXCEPTION 'Modulo no reconocido o migracion ya aplicada'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_class WHERE oid='asistencia.mensaje_conversacion'::regclass AND pg_get_userbyid(relowner)='di_pruebas_propietario') OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='asistencia.fuente_mensaje'::regclass AND tgname='trg_fuente_contexto' AND NOT tgisinternal) THEN RAISE EXCEPTION 'Diseño físico M05 no reconocido'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU31_ASISTENTE_BETA','Asistente de consultas','Conversación privada y consulta convencional autorizada',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M05';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT 'CU31_USAR_ASISTENTE_BETA','Usar asistente privado','CONSULTAR','Requiere titularidad y permisos de fuentes',false,true,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU31_ASISTENTE_BETA';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT 'CU04_CONSULTAR_AUDITORIA_M05_BETA','Consultar auditoría del asistente','CONSULTAR','Solo metadatos; no concede acceso a conversaciones',false,true,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU04_AUDITORIA_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p WHERE r.codigo_rol='DIRECTOR' AND p.codigo_permiso IN ('CU31_USAR_ASISTENTE_BETA','CU04_CONSULTAR_AUDITORIA_M05_BETA');
GRANT USAGE ON SCHEMA asistencia TO di_beta_seguridad;
GRANT SELECT,INSERT ON asistencia.conversacion,asistencia.mensaje_conversacion TO di_beta_seguridad;
GRANT SELECT ON asistencia.fuente_mensaje TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('asistencia.conversacion','id_conversacion')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('asistencia.mensaje_conversacion','id_mensaje')) \gexec
-- El trigger físico bloquea el mensaje mediante FOR UPDATE. La aplicación no recibe UPDATE
-- ni INSERT directo sobre fuentes; estas funciones acotadas preservan el vínculo raíz-registro.
CREATE FUNCTION asistencia.fn_fuente_consulta_cu31_beta(p_actor bigint,p_chat bigint,p_mensaje bigint,p_criterios jsonb) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v_id bigint; v_ambito text;
BEGIN
 v_ambito:=p_criterios->'filtros'->>'ambito';
 IF p_actor IS NULL OR p_chat IS NULL OR p_mensaje IS NULL OR p_criterios IS NULL OR jsonb_typeof(p_criterios) IS DISTINCT FROM 'object' OR jsonb_typeof(p_criterios->'filtros') IS DISTINCT FROM 'object' OR coalesce(p_criterios->>'sello','') !~ '^[a-f0-9]{64}$' OR v_ambito IS NULL OR v_ambito NOT IN ('correspondencia','especial','tramite','docentes','profesionales','poa','actividad','eventos','ambientes','titulacion','investigacion','publicaciones') OR length(p_criterios::text)>4096 THEN RAISE EXCEPTION 'Criterios no admitidos'; END IF;
 PERFORM 1 FROM asistencia.mensaje_conversacion m JOIN asistencia.conversacion v USING(id_conversacion) WHERE m.id_mensaje=p_mensaje AND v.id_conversacion=p_chat AND v.id_cuenta=p_actor AND m.tipo_emisor='SISTEMA' AND m.ambito_consulta='INSTITUCIONAL' FOR UPDATE OF m;
 IF NOT FOUND OR EXISTS(SELECT 1 FROM asistencia.fuente_mensaje WHERE id_mensaje=p_mensaje) THEN RAISE EXCEPTION 'Mensaje no disponible para vincular'; END IF;
 INSERT INTO asistencia.fuente_mensaje(tipo_fuente,referencia_consulta,criterios_consulta,fecha_consulta_fuente,id_mensaje) VALUES('CONSULTA','CU31_BUSQUEDA_REGISTROS_V1',p_criterios,clock_timestamp(),p_mensaje) RETURNING id_fuente_mensaje INTO v_id;
 RETURN v_id;
END $$;
CREATE FUNCTION asistencia.fn_fuente_registro_cu31_beta(p_actor bigint,p_chat bigint,p_mensaje bigint,p_raiz bigint,p_ambito varchar,p_recurso varchar) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v_id bigint;
BEGIN
 IF p_recurso IS NULL OR p_recurso !~ '^[1-9][0-9]{0,18}$' OR p_ambito IS NULL THEN RAISE EXCEPTION 'Referencia no admitida'; END IF;
 IF p_recurso::numeric>9223372036854775807 THEN RAISE EXCEPTION 'Referencia no admitida'; END IF;
 PERFORM 1 FROM asistencia.mensaje_conversacion m JOIN asistencia.conversacion v USING(id_conversacion) WHERE m.id_mensaje=p_mensaje AND v.id_conversacion=p_chat AND v.id_cuenta=p_actor AND m.tipo_emisor='SISTEMA' AND m.ambito_consulta='INSTITUCIONAL' FOR UPDATE OF m;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM asistencia.fuente_mensaje f WHERE f.id_fuente_mensaje=p_raiz AND f.id_mensaje=p_mensaje AND f.tipo_fuente='CONSULTA' AND f.referencia_consulta='CU31_BUSQUEDA_REGISTROS_V1' AND f.criterios_consulta->'filtros'->>'ambito'=p_ambito) OR (SELECT count(*) FROM asistencia.fuente_mensaje WHERE id_mensaje=p_mensaje)>=6 OR EXISTS(SELECT 1 FROM asistencia.fuente_mensaje WHERE id_mensaje=p_mensaje AND tipo_recurso=p_ambito AND id_recurso=p_recurso) THEN RAISE EXCEPTION 'Fuente no admitida'; END IF;
 INSERT INTO asistencia.fuente_mensaje(tipo_fuente,tipo_recurso,id_recurso,fecha_consulta_fuente,id_mensaje,id_fuente_consulta) VALUES('REGISTRO',p_ambito,p_recurso,clock_timestamp(),p_mensaje,p_raiz) RETURNING id_fuente_mensaje INTO v_id;
 RETURN v_id;
END $$;
REVOKE ALL ON FUNCTION asistencia.fn_fuente_consulta_cu31_beta(bigint,bigint,bigint,jsonb),asistencia.fn_fuente_registro_cu31_beta(bigint,bigint,bigint,bigint,varchar,varchar) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION asistencia.fn_fuente_consulta_cu31_beta(bigint,bigint,bigint,jsonb),asistencia.fn_fuente_registro_cu31_beta(bigint,bigint,bigint,bigint,varchar,varchar) TO di_beta_seguridad;
CREATE OR REPLACE VIEW seguridad.v_auditoria_beta WITH (security_barrier=true) AS
 SELECT id_auditoria,fecha_hora,id_cuenta_actor,actor,codigo_modulo,accion,tipo_recurso,resultado,canal FROM seguridad.v_auditoria_m01_beta
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION','CUENTA_PERSONAL','PERFIL_PROFESIONAL','REGISTRO_DOCENTE','POA','ACTIVIDAD_POA','EVENTO_INSTITUCIONAL','SOLICITUD_AMBIENTE','ANTECEDENTE_TITULACION','TRABAJO_INVESTIGACION','FUENTE_BUSQUEDA','IMPORTACION_INSTITUCIONAL','CONVERSACION') THEN a.tipo_recurso ELSE NULL END,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
 LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO') AND (
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA' AND a.accion IN ('CONSULTAR_CORRESPONDENCIA','REGISTRAR_CORRESPONDENCIA','CORREGIR_CORRESPONDENCIA','REGISTRAR_ACTUACION_CORRESPONDENCIA','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO','REUTILIZAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.accion IN ('CONSULTAR_SOLICITUDES','CONSULTAR_SOLICITUD','CONSULTAR_RESPALDOS_SOLICITUD','REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU13_PERFILES_BETA' AND a.accion IN ('CONSULTAR_PERFILES','CONSULTAR_PERFIL','REVISAR_COINCIDENCIAS_PERFIL','REGISTRAR_PERFIL','MODIFICAR_PERFIL','ARCHIVAR_PERFIL','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND a.accion IN ('CONSULTAR_IDENTIDADES_DOCENTES','CONSULTAR_REGISTROS_DOCENTES','CONSULTAR_REGISTRO_DOCENTE','REVISAR_COINCIDENCIAS_DOCENTES','REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE','CONSULTAR_ARCHIVOS_DOCENTES','ADJUNTAR_ARCHIVO_DOCENTE','DESCARGAR_ARCHIVO_DOCENTE','CONSULTAR_CANDIDATOS_DOCENTES','VINCULAR_CANDIDATO_DOCENTE','CONSULTAR_INVITACIONES_DOCENTES','REGISTRAR_INVITACION_DOCENTE','ACTUALIZAR_INVITACION_DOCENTE')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU10_POA_BETA' AND a.accion IN ('CONSULTAR_POAS','CONSULTAR_POA','REGISTRAR_POA','CONSULTAR_PRESUPUESTO_POA','CONSULTAR_FUENTE_POA','CONSULTAR_ACTIVIDAD_POA','REGISTRAR_ACTIVIDAD_POA','CORREGIR_ACTIVIDAD_POA','REGISTRAR_SEGUIMIENTO_POA','CONSULTAR_EVIDENCIAS_POA','DESCARGAR_FUENTE_POA','DESCARGAR_EVIDENCIA_POA')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU14_EVENTOS_BETA' AND a.accion IN ('REVISAR_COINCIDENCIAS_EVENTO','CONSULTAR_EVENTOS','CONSULTAR_EVENTO','REGISTRAR_EVENTO','REGISTRAR_REALIZACION_EVENTO','CONSULTAR_ARCHIVOS_EVENTO','DESCARGAR_ARCHIVO_EVENTO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU15_AMBIENTES_BETA' AND a.accion IN ('CONSULTAR_DISPONIBILIDAD','CONSULTAR_SOLICITUDES_AMBIENTE','CONSULTAR_SOLICITUD_AMBIENTE','REGISTRAR_SOLICITUD_AMBIENTE','RESOLVER_SOLICITUD_AMBIENTE','CONSULTAR_ARCHIVOS_AMBIENTE','DESCARGAR_ARCHIVO_AMBIENTE')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU16_TITULACION_BETA' AND a.accion IN ('CONSULTAR_TITULACIONES','CONSULTAR_TITULACION','REVISAR_COINCIDENCIAS_TITULACION','REGISTRAR_TITULACION','CORREGIR_TITULACION','CONSULTAR_ARCHIVOS_TITULACION','DESCARGAR_ARCHIVO_TITULACION')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU17_INVESTIGACION_BETA' AND a.accion IN ('CONSULTAR_INVESTIGACIONES','CONSULTAR_INVESTIGACION','REVISAR_COINCIDENCIAS_INVESTIGACION','REGISTRAR_INVESTIGACION','CORREGIR_INVESTIGACION','CONSULTAR_ARCHIVOS_INVESTIGACION','DESCARGAR_ARCHIVO_INVESTIGACION')) OR
 (m.codigo_modulo='M05' AND f.codigo_funcionalidad='CU31_ASISTENTE_BETA' AND a.accion IN ('CREAR_CONVERSACION','CONSULTAR_CONVERSACION','REGISTRAR_TURNO_ASISTENTE','ABRIR_FUENTE_ASISTENTE')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU30_IMPORTACION_BETA' AND a.accion IN ('CREAR_TAREA_IMPORTACION','CONSULTAR_TAREA_IMPORTACION','DESCARGAR_FUENTE_IMPORTACION','REVISAR_UNIDAD_IMPORTACION','CONFIRMAR_IMPORTACION','CANCELAR_IMPORTACION')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU24_BUSQUEDA_BETA' AND a.accion IN ('BUSCAR_INFORMACION','ABRIR_FUENTE_BUSQUEDA')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU27_AVISOS_BETA' AND a.accion IN ('LEER_AVISO','MARCAR_NO_LEIDO','HABILITAR_PUSH','REVOCAR_PUSH')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS','CORREGIR_LISTADO_RESULTADOS','PREPARAR_VERSION_RESULTADOS')))
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,a.tipo_recurso,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='CLI' AND m.codigo_modulo='M01' AND f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('RECUPERAR_TITULARIDAD','CANCELAR_TRANSFERENCIA_EXTRAORDINARIA') AND a.tipo_recurso='TRANSFERENCIA_TITULARIDAD' AND a.resultado='EXITOSO';
REVOKE ALL ON seguridad.v_auditoria_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_beta TO di_beta_seguridad;
COMMIT;
