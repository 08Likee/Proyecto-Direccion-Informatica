-- C2/A05. Antecedentes de titulación e investigación; sin modificar tablas v0.7.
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
 IF EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('CU16_TITULACION_BETA','CU17_INVESTIGACION_BETA')) THEN RAISE EXCEPTION 'Migracion ya aplicada; revisar estado'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT v.codigo,v.nombre,v.descripcion,m.id_modulo FROM seguridad.modulo m CROSS JOIN (VALUES
 ('CU16_TITULACION_BETA','Antecedentes de titulación','Registro histórico y estado básico con fuente'),
 ('CU17_INVESTIGACION_BETA','Antecedentes de investigación','Trabajos, autorías, fechas diferenciadas y fuente')) v(codigo,nombre,descripcion) WHERE m.codigo_modulo='M02';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT p.codigo,p.nombre,p.operacion,'Permiso específico de aceptación C2 A05',false,true,f.id_funcionalidad FROM seguridad.funcionalidad f JOIN (VALUES
 ('CU16_TITULACION_BETA','CU16_CONSULTAR_TITULACION_BETA','Consultar antecedentes de titulación','CONSULTAR'),
 ('CU16_TITULACION_BETA','CU16_GESTIONAR_TITULACION_BETA','Gestionar antecedentes de titulación','MODIFICAR'),
 ('CU16_TITULACION_BETA','CU16_DOCUMENTOS_TITULACION_BETA','Consultar y registrar respaldos de titulación','CONSULTAR'),
 ('CU17_INVESTIGACION_BETA','CU17_CONSULTAR_INVESTIGACION_BETA','Consultar investigaciones','CONSULTAR'),
 ('CU17_INVESTIGACION_BETA','CU17_GESTIONAR_INVESTIGACION_BETA','Gestionar investigaciones','MODIFICAR'),
 ('CU17_INVESTIGACION_BETA','CU17_DOCUMENTOS_INVESTIGACION_BETA','Consultar y registrar respaldos de investigación','CONSULTAR')) p(funcionalidad,codigo,nombre,operacion) ON p.funcionalidad=f.codigo_funcionalidad;
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p JOIN seguridad.funcionalidad f USING(id_funcionalidad) WHERE r.codigo_rol='DIRECTOR' AND f.codigo_funcionalidad IN ('CU16_TITULACION_BETA','CU17_INVESTIGACION_BETA');
GRANT SELECT ON academico.plan_curricular TO di_beta_seguridad;
GRANT SELECT,INSERT ON administrativo.antecedente_titulacion,administrativo.antecedente_titulacion_archivo,administrativo.trabajo_investigacion,administrativo.autoria_trabajo,administrativo.trabajo_investigacion_archivo TO di_beta_seguridad;
GRANT UPDATE(nombre_estudiante_documentado,id_plan_curricular,modalidad_academica,modalidad_titulacion,estado_titulacion,gestion_referencia,fecha_inicio_proceso,fecha_titulacion) ON administrativo.antecedente_titulacion TO di_beta_seguridad;
GRANT UPDATE(titulo,fecha_realizacion,fecha_publicacion,descripcion) ON administrativo.trabajo_investigacion TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.antecedente_titulacion','id_antecedente_titulacion')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.trabajo_investigacion','id_trabajo_investigacion')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.autoria_trabajo','id_autoria')) \gexec
-- No concede DELETE al login: sólo reemplaza el conjunto de autorías de un trabajo determinado.
-- El servicio guarda anterior y nuevo en auditoría dentro de la misma transacción.
CREATE FUNCTION administrativo.fn_rectificar_autoria_beta(p_id bigint,p_actor bigint,p_autores jsonb) RETURNS boolean LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 IF NOT seguridad.fn_permiso_ambientes_beta(p_actor,'CU17_CONSULTAR_INVESTIGACION_BETA') OR NOT seguridad.fn_permiso_ambientes_beta(p_actor,'CU17_GESTIONAR_INVESTIGACION_BETA') OR NOT seguridad.fn_permiso_ambientes_beta(p_actor,'CU17_DOCUMENTOS_INVESTIGACION_BETA') THEN RETURN false; END IF;
 IF p_autores IS NULL OR jsonb_typeof(p_autores)<>'array' THEN RETURN false; END IF;
 IF jsonb_array_length(p_autores) NOT BETWEEN 1 AND 50 THEN RETURN false; END IF;
 IF EXISTS (SELECT 1 FROM jsonb_array_elements(p_autores) a WHERE jsonb_typeof(a)<>'object' OR NOT (a ? 'nombre' AND a ? 'referencia') OR (jsonb_typeof(a->'nombre') NOT IN ('string','null')) OR (jsonb_typeof(a->'referencia') NOT IN ('string','null')) OR (NULLIF(btrim(a->>'nombre'),'') IS NULL AND NULLIF(btrim(a->>'referencia'),'') IS NULL) OR length(a->>'nombre')>120 OR length(a->>'referencia')>250) THEN RETURN false; END IF;
 PERFORM 1 FROM administrativo.trabajo_investigacion WHERE id_trabajo_investigacion=p_id FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 DELETE FROM administrativo.autoria_trabajo WHERE id_trabajo_investigacion=p_id;
 INSERT INTO administrativo.autoria_trabajo(id_trabajo_investigacion,nombre_autor,referencia_autor) SELECT p_id,a->>'nombre',a->>'referencia' FROM jsonb_array_elements(p_autores) WITH ORDINALITY e(a,n) ORDER BY n;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION administrativo.fn_rectificar_autoria_beta(bigint,bigint,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION administrativo.fn_rectificar_autoria_beta(bigint,bigint,jsonb) TO di_beta_seguridad;
-- Sólo campos de antecedente; el vínculo documental y el original se consultan con otro permiso.
CREATE FUNCTION seguridad.fn_historia_antecedentes_beta(p_tipo varchar,p_id bigint) RETURNS TABLE(id text,accion text,fecha timestamptz,actor text,motivo text,anterior jsonb,nuevo jsonb) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT a.id_auditoria::text,a.accion::text,a.fecha_hora,c.nombre_completo::text,NULL::text,a.datos_anteriores->'datos',a.datos_nuevos->'datos'
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.id_recurso=p_id::text AND a.resultado='EXITOSO' AND a.canal='WEB' AND ((p_tipo='titulacion' AND f.codigo_funcionalidad='CU16_TITULACION_BETA' AND a.tipo_recurso='ANTECEDENTE_TITULACION' AND a.accion IN ('REGISTRAR_TITULACION','CORREGIR_TITULACION')) OR (p_tipo='investigacion' AND f.codigo_funcionalidad='CU17_INVESTIGACION_BETA' AND a.tipo_recurso='TRABAJO_INVESTIGACION' AND a.accion IN ('REGISTRAR_INVESTIGACION','CORREGIR_INVESTIGACION')))
 ORDER BY a.fecha_hora DESC,a.id_auditoria DESC LIMIT 100;
$$;
REVOKE ALL ON FUNCTION seguridad.fn_historia_antecedentes_beta(varchar,bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION seguridad.fn_historia_antecedentes_beta(varchar,bigint) TO di_beta_seguridad;
CREATE OR REPLACE VIEW seguridad.v_auditoria_beta WITH (security_barrier=true) AS
 SELECT id_auditoria,fecha_hora,id_cuenta_actor,actor,codigo_modulo,accion,tipo_recurso,resultado,canal FROM seguridad.v_auditoria_m01_beta
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION','CUENTA_PERSONAL','PERFIL_PROFESIONAL','REGISTRO_DOCENTE','POA','ACTIVIDAD_POA','EVENTO_INSTITUCIONAL','SOLICITUD_AMBIENTE','ANTECEDENTE_TITULACION','TRABAJO_INVESTIGACION') THEN a.tipo_recurso ELSE NULL END,a.resultado,a.canal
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
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU27_AVISOS_BETA' AND a.accion IN ('LEER_AVISO','MARCAR_NO_LEIDO','HABILITAR_PUSH','REVOCAR_PUSH')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS','CORREGIR_LISTADO_RESULTADOS','PREPARAR_VERSION_RESULTADOS')))
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,a.tipo_recurso,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='CLI' AND m.codigo_modulo='M01' AND f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('RECUPERAR_TITULARIDAD','CANCELAR_TRANSFERENCIA_EXTRAORDINARIA') AND a.tipo_recurso='TRANSFERENCIA_TITULARIDAD' AND a.resultado='EXITOSO';
REVOKE ALL ON seguridad.v_auditoria_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_beta TO di_beta_seguridad;
COMMIT;
