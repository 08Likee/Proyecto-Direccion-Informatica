-- Solo entorno aislado. Vista de metadatos de seguridad implementados; no da acceso a JSON ni secretos.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) THEN RAISE EXCEPTION 'Falta LOGIN dedicado seguro'; END IF;
 IF EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN no debe tener membresias'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU01_CONSULTA_BETA') THEN RAISE EXCEPTION 'Falta migracion 004'; END IF;
 IF to_regclass('seguridad.v_auditoria_m01_beta') IS NOT NULL OR EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU04_AUDITORIA_BETA') OR EXISTS (SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU04_CONSULTAR_AUDITORIA_M01_BETA') THEN RAISE EXCEPTION 'Catalogo ya existe: revisar'; END IF;
 IF has_table_privilege('di_beta_seguridad','seguridad.auditoria','SELECT') OR has_any_column_privilege('di_beta_seguridad','seguridad.auditoria','SELECT') THEN RAISE EXCEPTION 'El rol no debe leer auditoria sin filtro'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU04_AUDITORIA_BETA','Consulta de auditoría M01','Alcance provisional: metadatos de seguridad de la beta',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M01';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT 'CU04_CONSULTAR_AUDITORIA_M01_BETA','Consultar auditoría de seguridad','CONSULTAR','Permiso de ámbito M01 beta; no concede acceso a recursos',false,true,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU04_AUDITORIA_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p WHERE r.codigo_rol='DIRECTOR' AND p.codigo_permiso='CU04_CONSULTAR_AUDITORIA_M01_BETA';
CREATE VIEW seguridad.v_auditoria_m01_beta WITH (security_barrier=true) AS
SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo AS actor,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CUENTA_PERSONAL','AUDITORIA') THEN a.tipo_recurso ELSE NULL END AS tipo_recurso,
 a.resultado,a.canal
FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
WHERE m.codigo_modulo='M01' AND a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO')
 AND ((f.codigo_funcionalidad='CU03_ACCESO_BETA' AND a.accion IN ('INICIO_SESION','CIERRE_SESION','CAMBIO_PREFERENCIAS','CAMBIO_NOMBRE_VISIBLE','CAMBIO_CONTRASENA'))
 OR (f.codigo_funcionalidad='CU01_CONSULTA_BETA' AND a.accion='CONSULTAR_CUENTAS')
 OR (f.codigo_funcionalidad='CU04_AUDITORIA_BETA' AND a.accion='CONSULTAR_DETALLE_AUDITORIA'));
REVOKE ALL ON seguridad.v_auditoria_m01_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_m01_beta TO di_beta_seguridad;
COMMIT;
