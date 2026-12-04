-- C2/A01. Solo catálogo y permisos de tablas existentes; preserva el diseño v0.7.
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
 IF EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU13_PERFILES_BETA') THEN RAISE EXCEPTION 'Migracion ya aplicada; revisar estado'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU13_PERFILES_BETA','Antecedentes curriculares docentes','Perfiles y versiones de antecedentes protegidos',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M02';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT p.codigo,p.nombre,p.operacion,'CU-13: permiso específico; no implica selección ni contratación',false,true,f.id_funcionalidad FROM seguridad.funcionalidad f CROSS JOIN (VALUES ('CU13_CONSULTAR_PERFILES_BETA','Consultar perfiles profesionales','CONSULTAR'),('CU13_REGISTRAR_PERFILES_BETA','Registrar perfiles profesionales','REGISTRAR'),('CU13_MODIFICAR_PERFILES_BETA','Modificar y archivar perfiles','MODIFICAR'),('CU13_DOCUMENTOS_PERFILES_BETA','Acceder a documentos curriculares','CONSULTAR')) p(codigo,nombre,operacion) WHERE f.codigo_funcionalidad='CU13_PERFILES_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p JOIN seguridad.funcionalidad f USING(id_funcionalidad) WHERE r.codigo_rol='DIRECTOR' AND f.codigo_funcionalidad='CU13_PERFILES_BETA';
GRANT SELECT,INSERT ON administrativo.profesional_referencia,administrativo.perfil_profesional,administrativo.perfil_profesional_archivo TO di_beta_seguridad;
GRANT UPDATE(nombre_completo,registro_docente,cedula_identidad) ON administrativo.profesional_referencia TO di_beta_seguridad;
GRANT UPDATE(correo_contacto,telefono_contacto,especialidad,estado_perfil,fecha_recepcion_antecedente) ON administrativo.perfil_profesional TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.profesional_referencia','id_profesional_referencia')) \gexec
-- Misma proyección de metadatos: no se exponen contactos, versiones ni contenido del CV.
CREATE OR REPLACE VIEW seguridad.v_auditoria_beta WITH (security_barrier=true) AS
 SELECT id_auditoria,fecha_hora,id_cuenta_actor,actor,codigo_modulo,accion,tipo_recurso,resultado,canal FROM seguridad.v_auditoria_m01_beta
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION','CUENTA_PERSONAL','PERFIL_PROFESIONAL') THEN a.tipo_recurso ELSE NULL END,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
 LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO') AND (
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA' AND a.accion IN ('CONSULTAR_CORRESPONDENCIA','REGISTRAR_CORRESPONDENCIA','CORREGIR_CORRESPONDENCIA','REGISTRAR_ACTUACION_CORRESPONDENCIA','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO','REUTILIZAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.accion IN ('CONSULTAR_SOLICITUDES','CONSULTAR_SOLICITUD','CONSULTAR_RESPALDOS_SOLICITUD','REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU13_PERFILES_BETA' AND a.accion IN ('CONSULTAR_PERFILES','CONSULTAR_PERFIL','REVISAR_COINCIDENCIAS_PERFIL','REGISTRAR_PERFIL','MODIFICAR_PERFIL','ARCHIVAR_PERFIL','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU27_AVISOS_BETA' AND a.accion IN ('LEER_AVISO','MARCAR_NO_LEIDO','HABILITAR_PUSH','REVOCAR_PUSH')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS','CORREGIR_LISTADO_RESULTADOS','PREPARAR_VERSION_RESULTADOS')))
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,a.tipo_recurso,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='CLI' AND m.codigo_modulo='M01' AND f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('RECUPERAR_TITULARIDAD','CANCELAR_TRANSFERENCIA_EXTRAORDINARIA') AND a.tipo_recurso='TRANSFERENCIA_TITULARIDAD' AND a.resultado='EXITOSO';
REVOKE ALL ON seguridad.v_auditoria_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_beta TO di_beta_seguridad;
COMMIT;
