-- Metadatos y actuaciones, exclusivamente en la base aislada. Sin permisos sobre archivos.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU01_ADMIN_CUENTAS_BETA') OR NOT EXISTS (SELECT 1 FROM seguridad.modulo WHERE codigo_modulo='M02') THEN RAISE EXCEPTION 'Falta catalogo previo'; END IF;
 IF EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA') THEN RAISE EXCEPTION 'Migracion ya aplicada'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU05_CORRESPONDENCIA_BETA','Correspondencia','Metadatos y actuaciones de correspondencia beta',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M02';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT p.codigo,p.nombre,p.operacion,'Permiso beta de correspondencia; no incluye archivos',false,true,f.id_funcionalidad FROM seguridad.funcionalidad f CROSS JOIN (VALUES ('CU05_CONSULTAR_CORRESPONDENCIA_BETA','Consultar correspondencia','CONSULTAR'),('CU05_REGISTRAR_CORRESPONDENCIA_BETA','Registrar correspondencia','REGISTRAR'),('CU05_SEGUIMIENTO_CORRESPONDENCIA_BETA','Registrar actuaciones de correspondencia','REGISTRAR')) p(codigo,nombre,operacion) WHERE f.codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p JOIN seguridad.funcionalidad f USING(id_funcionalidad) WHERE r.codigo_rol='DIRECTOR' AND f.codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA';
GRANT USAGE ON SCHEMA administrativo TO di_beta_seguridad;
GRANT SELECT,INSERT ON administrativo.correspondencia,administrativo.actuacion_correspondencia TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.correspondencia','id_correspondencia')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.actuacion_correspondencia','id_actuacion')) \gexec
COMMIT;
