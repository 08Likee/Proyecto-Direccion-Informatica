-- C2 R06.2: acceso inicial CU31 por rol configurable independiente. Sin cambios de tablas ni credenciales.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN ISOLATION LEVEL READ COMMITTED;
SET LOCAL lock_timeout='10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo aceptación 127.0.0.1:5433'; END IF;
 IF to_regclass('asistencia.aceptacion_condiciones') IS NULL OR to_regprocedure('seguridad.beta_asignar_roles(bigint,text[])') IS NULL THEN RAISE EXCEPTION 'Falta migración 038 o 007'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_class WHERE oid='seguridad.rol_permiso'::regclass AND pg_get_userbyid(relowner)='di_pruebas_propietario') THEN RAISE EXCEPTION 'Propietario no reconocido'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM seguridad.rol WHERE codigo_rol='CFG_ASISTENTE_BETA' OR lower(btrim(nombre))=lower('Acceso al asistente inteligente')) THEN RAISE EXCEPTION 'Rol existente: revisar; no repetir migración'; END IF;
 IF (SELECT count(*) FROM seguridad.permiso WHERE codigo_permiso='CU31_USAR_ASISTENTE_BETA' AND disponible AND NOT reservado_director)<>1 THEN RAISE EXCEPTION 'Permiso CU31 no reconocido'; END IF;
END $$;
INSERT INTO seguridad.rol(codigo_rol,nombre,descripcion,tipo_rol,es_protegido,estado_rol)
VALUES ('CFG_ASISTENTE_BETA','Acceso al asistente inteligente','Acceso inicial CU31; revocable mediante asignación de roles. No concede lectura institucional ni aceptación de condiciones.','CONFIGURABLE',false,'ACTIVO');
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p
WHERE r.codigo_rol='CFG_ASISTENTE_BETA' AND p.codigo_permiso='CU31_USAR_ASISTENTE_BETA' AND p.disponible AND NOT p.reservado_director;
-- Única asignación inicial: cuentas ordinarias activas o pendientes con otro rol vigente.
-- No se modifican asignaciones previas, roles protegidos, sesiones ni condiciones.
WITH instante AS (SELECT statement_timestamp() AS t), nuevas AS (
 INSERT INTO seguridad.asignacion_rol(fecha_inicio,id_cuenta,id_rol)
 SELECT i.t,c.id_cuenta,r.id_rol FROM seguridad.cuenta_personal c CROSS JOIN instante i CROSS JOIN seguridad.rol r
 WHERE r.codigo_rol='CFG_ASISTENTE_BETA' AND c.estado_cuenta IN ('ACTIVA','PENDIENTE_ACTIVACION')
 AND EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol rr USING(id_rol) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_inicio<=i.t AND a.fecha_fin IS NULL AND rr.estado_rol='ACTIVO' AND NOT rr.es_protegido)
 AND NOT EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol rr USING(id_rol) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_fin IS NULL AND rr.es_protegido)
 RETURNING id_asignacion
) SELECT count(*) AS asignaciones_iniciales_cu31 FROM nuevas;
DO $$ BEGIN
 IF (SELECT count(*) FROM seguridad.rol_permiso rp JOIN seguridad.rol r USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE r.codigo_rol='CFG_ASISTENTE_BETA')<>1 OR NOT EXISTS(SELECT 1 FROM seguridad.rol_permiso rp JOIN seguridad.rol r USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE r.codigo_rol='CFG_ASISTENTE_BETA' AND p.codigo_permiso='CU31_USAR_ASISTENTE_BETA') THEN RAISE EXCEPTION 'Rol inicial no acotado'; END IF;
 IF has_table_privilege('di_beta_seguridad','seguridad.asignacion_rol','INSERT,UPDATE,DELETE') OR has_any_column_privilege('di_beta_seguridad','seguridad.asignacion_rol','INSERT,UPDATE') THEN RAISE EXCEPTION 'Privilegios directos de asignación inesperados'; END IF;
END $$;
COMMIT;
