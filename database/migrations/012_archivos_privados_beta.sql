-- Entorno beta aislado; sin cambios en tablas originales.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA') OR NOT EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='SOL_CASOS_DOCUMENTOS_BETA') OR NOT EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='SOL_TRAMITES_DOCUMENTOS_BETA') THEN RAISE EXCEPTION 'Aplicar migraciones 009 y 010'; END IF;
 IF EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU05_DOCUMENTOS_CORRESPONDENCIA_BETA') THEN RAISE EXCEPTION 'Migracion ya aplicada'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT 'CU05_DOCUMENTOS_CORRESPONDENCIA_BETA','Gestionar documentos de correspondencia','CONSULTAR','Acceso contextual; las altas requieren tambien permiso de registro',false,true,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso) SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p WHERE r.codigo_rol='DIRECTOR' AND p.codigo_permiso='CU05_DOCUMENTOS_CORRESPONDENCIA_BETA';
GRANT SELECT(referencia_almacenamiento,tipo_contenido,tamano_bytes,hash_contenido),INSERT(referencia_almacenamiento,tipo_contenido,tamano_bytes,hash_contenido) ON administrativo.archivo_documental TO di_beta_seguridad;
GRANT SELECT,INSERT ON administrativo.correspondencia_archivo TO di_beta_seguridad;
COMMIT;
