-- Solo entorno aislado. Revisar y aprobar; requiere migración 002 previamente aplicada.
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL READ COMMITTED;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU03_ACCESO_BETA') OR NOT has_column_privilege('di_beta_seguridad','seguridad.sesion_usuario','fecha_cierre','UPDATE') THEN RAISE EXCEPTION 'Aplicar y verificar migracion 002 primero'; END IF;
END $$;
GRANT UPDATE(hash_contrasena) ON seguridad.cuenta_personal TO di_beta_seguridad;
GRANT UPDATE(fecha_revocacion,motivo_revocacion) ON seguridad.sesion_usuario TO di_beta_seguridad;
GRANT SELECT(id_cuenta,fecha_creacion,fecha_consumo,fecha_revocacion), UPDATE(fecha_revocacion) ON seguridad.token_seguridad TO di_beta_seguridad;
COMMIT;
