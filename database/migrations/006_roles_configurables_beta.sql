-- Roles configurables beta. Ejecutar una sola vez tras 005, exclusivamente en pruebas.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) THEN RAISE EXCEPTION 'Falta LOGIN dedicado seguro'; END IF;
 IF EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN no debe tener membresias'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU01_CONSULTA_BETA') THEN RAISE EXCEPTION 'Falta migracion 004'; END IF;
 IF to_regclass('seguridad.v_auditoria_m01_beta') IS NULL OR EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU02_ROLES_BETA') OR EXISTS (SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU02_ADMINISTRAR_ROLES_BETA') THEN RAISE EXCEPTION 'Estado de migracion 006 incompatible'; END IF;
 IF has_table_privilege('di_beta_seguridad','seguridad.auditoria','SELECT') OR has_any_column_privilege('di_beta_seguridad','seguridad.auditoria','SELECT') THEN RAISE EXCEPTION 'El rol no debe leer auditoria sin filtro'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU02_ROLES_BETA','Administración de roles','Consulta y configuración de roles beta',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M01';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT 'CU02_ADMINISTRAR_ROLES_BETA','Administrar roles configurables','ADMINISTRAR','Permiso provisional reservado al Director',true,true,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU02_ROLES_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p WHERE r.codigo_rol='DIRECTOR' AND r.es_protegido AND p.codigo_permiso='CU02_ADMINISTRAR_ROLES_BETA';
GRANT INSERT(codigo_rol,nombre,descripcion,tipo_rol,es_protegido,estado_rol) ON seguridad.rol TO di_beta_seguridad;
GRANT INSERT(id_rol,id_permiso),DELETE ON seguridad.rol_permiso TO di_beta_seguridad;
GRANT INSERT(datos_anteriores,datos_nuevos) ON seguridad.auditoria TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('seguridad.rol','id_rol')) \gexec
CREATE OR REPLACE VIEW seguridad.v_auditoria_m01_beta WITH (security_barrier=true) AS
SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo AS actor,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CUENTA_PERSONAL','AUDITORIA','ROL') THEN a.tipo_recurso ELSE NULL END AS tipo_recurso,
 a.resultado,a.canal
FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
WHERE m.codigo_modulo='M01' AND a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO')
 AND ((f.codigo_funcionalidad='CU03_ACCESO_BETA' AND a.accion IN ('INICIO_SESION','CIERRE_SESION','CAMBIO_PREFERENCIAS','CAMBIO_NOMBRE_VISIBLE','CAMBIO_CONTRASENA'))
 OR (f.codigo_funcionalidad='CU01_CONSULTA_BETA' AND a.accion='CONSULTAR_CUENTAS')
 OR (f.codigo_funcionalidad='CU04_AUDITORIA_BETA' AND a.accion='CONSULTAR_DETALLE_AUDITORIA')
 OR (f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('CONSULTAR_ROLES','CREAR_ROL','MODIFICAR_PERMISOS_ROL')));
REVOKE ALL ON seguridad.v_auditoria_m01_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_m01_beta TO di_beta_seguridad;
COMMIT;
