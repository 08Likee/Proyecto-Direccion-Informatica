-- Ejecutar solo en base aislada, por administrador, tras inspección y autorización.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
  IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo base aislada de pruebas'; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_portal' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) THEN RAISE EXCEPTION 'Crear previamente LOGIN dedicado sin privilegios administrativos'; END IF;
  IF EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_portal') THEN RAISE EXCEPTION 'El rol dedicado no debe pertenecer a otros roles'; END IF;
  IF to_regclass('transversal.vw_publicacion_vigente') IS NULL THEN RAISE EXCEPTION 'Falta la vista v0.7'; END IF;
  IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('seguridad','administrativo','academico','transversal','asistencia') AND c.relkind IN ('r','v','m','p') AND c.oid <> 'transversal.vw_publicacion_vigente'::regclass AND (has_table_privilege('di_beta_portal',c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER,REFERENCES') OR has_any_column_privilege('di_beta_portal',c.oid,'SELECT,INSERT,UPDATE,REFERENCES'))) THEN RAISE EXCEPTION 'Rol con acceso previo no permitido'; END IF;
END $$;
GRANT CONNECT ON DATABASE direccion_informatica_pruebas TO di_beta_portal;
GRANT USAGE ON SCHEMA transversal TO di_beta_portal;
GRANT SELECT ON transversal.vw_publicacion_vigente TO di_beta_portal;
COMMIT;
