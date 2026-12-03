-- Solo base aislada. Metadatos corregibles, sin alterar actuaciones ni originales.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU05_DOCUMENTOS_CORRESPONDENCIA_BETA') THEN RAISE EXCEPTION 'Falta migracion 012'; END IF;
 IF EXISTS (SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU05_CORREGIR_CORRESPONDENCIA_BETA') THEN RAISE EXCEPTION 'Migracion ya aplicada'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT 'CU05_CORREGIR_CORRESPONDENCIA_BETA','Corregir metadatos de correspondencia','MODIFICAR','Rectificacion con motivo e historial; no modifica actuaciones ni originales',false,true,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p WHERE r.codigo_rol='DIRECTOR' AND p.codigo_permiso='CU05_CORREGIR_CORRESPONDENCIA_BETA';
GRANT UPDATE(tipo_correspondencia,numero_referencia,asunto,remitente,destinatario,modalidad) ON administrativo.correspondencia TO di_beta_seguridad;
COMMIT;
