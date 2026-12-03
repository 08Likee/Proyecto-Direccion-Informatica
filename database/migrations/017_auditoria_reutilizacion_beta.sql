-- Entorno aislado. Auditoría de ámbitos y reutilización de originales.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF to_regclass('transversal.vw_adjuntos_publicos_beta') IS NULL OR to_regclass('seguridad.v_auditoria_m01_beta') IS NULL THEN RAISE EXCEPTION 'Faltan migraciones previas'; END IF;
 IF has_any_column_privilege('di_beta_seguridad','seguridad.auditoria','SELECT') THEN RAISE EXCEPTION 'No se permite lectura directa de auditoria'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT v.codigo,v.nombre,CASE WHEN v.codigo='CU05_REUTILIZAR_ARCHIVO_BETA' THEN 'MODIFICAR' ELSE 'CONSULTAR' END,v.descripcion,false,true,f.id_funcionalidad FROM (VALUES
 ('CU04_CONSULTAR_AUDITORIA_M02_BETA','Consultar auditoría documental','Metadatos M02 sin acceso al recurso','CU04_AUDITORIA_BETA'),
 ('CU04_CONSULTAR_AUDITORIA_M04_BETA','Consultar auditoría de servicios','Metadatos M04 sin acceso al recurso','CU04_AUDITORIA_BETA'),
 ('CU05_REUTILIZAR_ARCHIVO_BETA','Reutilizar archivos de correspondencia','Vínculo autorizado a original existente','CU05_CORRESPONDENCIA_BETA')
) v(codigo,nombre,descripcion,funcionalidad) JOIN seguridad.funcionalidad f ON f.codigo_funcionalidad=v.funcionalidad;
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso) SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p WHERE r.codigo_rol='DIRECTOR' AND p.codigo_permiso IN ('CU04_CONSULTAR_AUDITORIA_M02_BETA','CU04_CONSULTAR_AUDITORIA_M04_BETA','CU05_REUTILIZAR_ARCHIVO_BETA');
CREATE VIEW seguridad.v_auditoria_beta WITH (security_barrier=true) AS
 SELECT id_auditoria,fecha_hora,id_cuenta_actor,actor,codigo_modulo,accion,tipo_recurso,resultado,canal FROM seguridad.v_auditoria_m01_beta
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION') THEN a.tipo_recurso ELSE NULL END,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
 LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO') AND (
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA' AND a.accion IN ('CONSULTAR_CORRESPONDENCIA','REGISTRAR_CORRESPONDENCIA','CORREGIR_CORRESPONDENCIA','REGISTRAR_ACTUACION_CORRESPONDENCIA','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO','REUTILIZAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.accion IN ('CONSULTAR_SOLICITUDES','CONSULTAR_SOLICITUD','CONSULTAR_RESPALDOS_SOLICITUD','REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU27_AVISOS_BETA' AND a.accion IN ('LEER_AVISO','MARCAR_NO_LEIDO')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS')));
REVOKE ALL ON seguridad.v_auditoria_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_beta TO di_beta_seguridad;
COMMIT;
