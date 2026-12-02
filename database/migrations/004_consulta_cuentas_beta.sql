-- Catálogo técnico provisional de CU-01, no otorga titularidad ni crea cuentas.
-- Ejecutar únicamente en base aislada con el propietario real de sus tablas.
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL READ COMMITTED;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU03_ACCESO_BETA') THEN RAISE EXCEPTION 'Falta migracion 002'; END IF;
 IF EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU01_CONSULTA_BETA') OR EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU01_CONSULTAR_CUENTAS_BETA') THEN RAISE EXCEPTION 'Catalogo ya existe; no sobrescribir'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.rol WHERE codigo_rol='DIRECTOR' AND es_protegido AND estado_rol='ACTIVO') THEN RAISE EXCEPTION 'Falta rol protegido'; END IF;
END $$;
-- Usar el propietario real para satisfacer la restricción del rol protegido.
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU01_CONSULTA_BETA','Consulta administrativa de cuentas','Código provisional, solo consulta',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M01';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT 'CU01_CONSULTAR_CUENTAS_BETA','Consultar cuentas del personal','CONSULTAR','Permiso provisional de consulta CU-01',true,true,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU01_CONSULTA_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p WHERE r.codigo_rol='DIRECTOR' AND p.codigo_permiso='CU01_CONSULTAR_CUENTAS_BETA';
COMMIT;
