-- Propuesta de permisos de desarrollo: NO ejecutar en producción.
-- Crear previamente LOGIN di_beta_seguridad sin membresías ni privilegios administrativos.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo base aislada de pruebas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) THEN RAISE EXCEPTION 'Falta LOGIN dedicado seguro'; END IF;
 IF EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'No debe pertenecer a otros roles'; END IF;
 IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('seguridad','administrativo','academico','transversal','asistencia') AND (c.relowner=(SELECT oid FROM pg_roles WHERE rolname='di_beta_seguridad') OR (c.relkind IN ('r','v','m','p') AND (has_table_privilege('di_beta_seguridad',c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER,REFERENCES') OR has_any_column_privilege('di_beta_seguridad',c.oid,'SELECT,INSERT,UPDATE,REFERENCES'))))) THEN RAISE EXCEPTION 'El rol ya tiene privilegios: revisar antes de aplicar'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.modulo WHERE codigo_modulo='M01') THEN RAISE EXCEPTION 'Falta catálogo M01'; END IF;
END $$;
-- Identificador técnico provisional para auditoría. No crea permisos institucionales.
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU03_ACCESO_BETA','Cuenta personal y acceso (beta)','Identificador técnico provisional para eventos CU-03',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M01';
GRANT CONNECT ON DATABASE direccion_informatica_pruebas TO di_beta_seguridad;
GRANT USAGE ON SCHEMA seguridad TO di_beta_seguridad;
GRANT SELECT ON seguridad.cuenta_personal,seguridad.sesion_usuario,seguridad.asignacion_rol,seguridad.rol,seguridad.rol_permiso,seguridad.permiso,seguridad.funcionalidad,seguridad.modulo TO di_beta_seguridad;
GRANT INSERT(hash_identificador_sesion,fecha_inicio,fecha_expiracion,id_cuenta),UPDATE(fecha_cierre) ON seguridad.sesion_usuario TO di_beta_seguridad;
GRANT UPDATE(nombre_visible,idioma_preferido,tema_preferido) ON seguridad.cuenta_personal TO di_beta_seguridad;
GRANT INSERT(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad) ON seguridad.auditoria TO di_beta_seguridad;
-- Las secuencias de identidad se otorgan únicamente a las dos tablas de inserción.
DO $$ BEGIN
 EXECUTE format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('seguridad.sesion_usuario','id_sesion'));
 EXECUTE format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('seguridad.auditoria','id_auditoria'));
END $$;
COMMIT;
