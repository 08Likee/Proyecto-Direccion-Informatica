-- Exclusiva de la base beta. Sin cambios en las tablas originales.
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL READ COMMITTED;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU02_ADMINISTRAR_ROLES_BETA') OR to_regclass('seguridad.v_auditoria_m01_beta') IS NULL THEN RAISE EXCEPTION 'Falta migracion 006'; END IF;
 IF EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU01_ADMIN_CUENTAS_BETA') OR to_regprocedure('seguridad.beta_asignar_roles(bigint,text[])') IS NOT NULL THEN RAISE EXCEPTION 'Migracion 007 ya existente'; END IF;
 IF has_table_privilege('di_beta_seguridad','seguridad.asignacion_rol','INSERT,UPDATE,DELETE') OR has_any_column_privilege('di_beta_seguridad','seguridad.asignacion_rol','INSERT,UPDATE') THEN RAISE EXCEPTION 'Privilegios directos de asignacion inesperados'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU01_ADMIN_CUENTAS_BETA','Administración de cuentas','Rectificación de identificador y estado',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M01';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT 'CU01_ADMINISTRAR_CUENTAS_BETA','Administrar cuentas del personal','ADMINISTRAR','Permiso reservado al titular',true,true,id_funcionalidad FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU01_ADMIN_CUENTAS_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p WHERE r.codigo_rol='DIRECTOR' AND r.es_protegido AND p.codigo_permiso='CU01_ADMINISTRAR_CUENTAS_BETA';
GRANT UPDATE(identificador_personal,estado_cuenta) ON seguridad.cuenta_personal TO di_beta_seguridad;
-- Frontera de persistencia de asignaciones: los triggers originales siguen activos,
-- incluido el constraint diferido de titularidad. No concede DML directo sobre asignaciones.
CREATE FUNCTION seguridad.beta_asignar_roles(p_cuenta bigint,p_roles text[]) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE instante timestamptz;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 IF current_database() <> 'direccion_informatica_pruebas' OR current_setting('transaction_isolation') <> 'read committed' THEN RAISE EXCEPTION 'Entorno incompatible'; END IF;
 IF p_roles IS NULL OR cardinality(p_roles) NOT BETWEEN 1 AND 100 OR array_position(p_roles,NULL) IS NOT NULL OR (SELECT count(DISTINCT x) FROM unnest(p_roles) x) <> cardinality(p_roles) THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Lista invalida'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.cuenta_personal WHERE id_cuenta=p_cuenta AND estado_cuenta IN ('ACTIVA','PENDIENTE_ACTIVACION')) THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Cuenta no asignable'; END IF;
 IF EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=p_cuenta AND a.fecha_fin IS NULL AND r.es_protegido) THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Titularidad protegida'; END IF;
 IF (SELECT count(*) FROM seguridad.rol WHERE codigo_rol=ANY(p_roles) AND estado_rol='ACTIVO' AND NOT es_protegido AND codigo_rol<>'DIRECTOR') <> cardinality(p_roles) THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Rol no asignable'; END IF;
 instante:=clock_timestamp();
 IF EXISTS(SELECT 1 FROM seguridad.asignacion_rol WHERE id_cuenta=p_cuenta AND (fecha_inicio>=instante OR fecha_fin>instante)) THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Asignacion programada requiere revision'; END IF;
 UPDATE seguridad.asignacion_rol a SET fecha_fin=instante FROM seguridad.rol r WHERE a.id_rol=r.id_rol AND a.id_cuenta=p_cuenta AND a.fecha_fin IS NULL AND NOT r.es_protegido AND NOT(r.codigo_rol=ANY(p_roles));
 INSERT INTO seguridad.asignacion_rol(fecha_inicio,id_cuenta,id_rol)
 SELECT instante,p_cuenta,r.id_rol FROM seguridad.rol r WHERE r.codigo_rol=ANY(p_roles) AND NOT EXISTS(SELECT 1 FROM seguridad.asignacion_rol a WHERE a.id_cuenta=p_cuenta AND a.id_rol=r.id_rol AND a.fecha_fin IS NULL);
 -- Ejecutar las restricciones diferidas con los privilegios del propietario,
 -- sin conceder lectura de transferencia_titularidad al usuario de aplicación.
 SET CONSTRAINTS seguridad.trg_titularidad_final_asignacion IMMEDIATE;
 SET CONSTRAINTS seguridad.trg_titularidad_final_asignacion DEFERRED;
 UPDATE seguridad.sesion_usuario SET fecha_revocacion=greatest(clock_timestamp(),fecha_inicio),motivo_revocacion='CAMBIO_ASIGNACION_ROL' WHERE id_cuenta=p_cuenta AND fecha_cierre IS NULL AND fecha_revocacion IS NULL;
END $$;
REVOKE ALL ON FUNCTION seguridad.beta_asignar_roles(bigint,text[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION seguridad.beta_asignar_roles(bigint,text[]) TO di_beta_seguridad;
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
 OR (f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('CONSULTAR_ROLES','CREAR_ROL','MODIFICAR_PERMISOS_ROL','MODIFICAR_ASIGNACIONES'))
 OR (f.codigo_funcionalidad='CU01_ADMIN_CUENTAS_BETA' AND a.accion IN ('RECTIFICAR_IDENTIFICADOR','DESACTIVAR_CUENTA','REACTIVAR_CUENTA')));
REVOKE ALL ON seguridad.v_auditoria_m01_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_m01_beta TO di_beta_seguridad;
COMMIT;
