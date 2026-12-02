-- Solo entorno aislado; conserva el modelo v0.7.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF to_regprocedure('seguridad.beta_asignar_roles(bigint,text[])') IS NULL THEN RAISE EXCEPTION 'Falta migracion 007'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='cuenta_personal' \gexec
GRANT INSERT(nombre_completo,nombre_visible,correo_institucional,identificador_personal,estado_cuenta,idioma_preferido,tema_preferido,fecha_creacion), UPDATE(correo_verificado_en) ON seguridad.cuenta_personal TO di_beta_seguridad;
GRANT SELECT(id_token,tipo_token,correo_destino,hash_token,fecha_expiracion),INSERT(tipo_token,correo_destino,hash_token,fecha_creacion,fecha_expiracion,id_cuenta),UPDATE(fecha_consumo) ON seguridad.token_seguridad TO di_beta_seguridad;
DO $$ BEGIN
 EXECUTE format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('seguridad.cuenta_personal','id_cuenta'));
 EXECUTE format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('seguridad.token_seguridad','id_token'));
END $$;
CREATE OR REPLACE VIEW seguridad.v_auditoria_m01_beta WITH (security_barrier=true) AS
SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo AS actor,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CUENTA_PERSONAL','AUDITORIA','ROL') THEN a.tipo_recurso ELSE NULL END AS tipo_recurso,
 a.resultado,a.canal
FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
WHERE m.codigo_modulo='M01' AND a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO')
 AND ((f.codigo_funcionalidad='CU03_ACCESO_BETA' AND a.accion IN ('INICIO_SESION','CIERRE_SESION','CAMBIO_PREFERENCIAS','CAMBIO_NOMBRE_VISIBLE','CAMBIO_CONTRASENA','CAPTURA_INVITACION','CAPTURA_RECUPERACION','ACTIVAR_CUENTA','RECUPERAR_CONTRASENA'))
 OR (f.codigo_funcionalidad='CU01_CONSULTA_BETA' AND a.accion='CONSULTAR_CUENTAS')
 OR (f.codigo_funcionalidad='CU04_AUDITORIA_BETA' AND a.accion='CONSULTAR_DETALLE_AUDITORIA')
 OR (f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('CONSULTAR_ROLES','CREAR_ROL','MODIFICAR_PERMISOS_ROL','MODIFICAR_ASIGNACIONES'))
 OR (f.codigo_funcionalidad='CU01_ADMIN_CUENTAS_BETA' AND a.accion IN ('RECTIFICAR_IDENTIFICADOR','DESACTIVAR_CUENTA','REACTIVAR_CUENTA','CREAR_CUENTA')));
REVOKE ALL ON seguridad.v_auditoria_m01_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_m01_beta TO di_beta_seguridad;
COMMIT;
