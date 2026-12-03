-- Solo base aislada. Rectificacion y verificacion de correo.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF to_regprocedure('seguridad.beta_operar_transferencia(text,text,bigint,text,text)') IS NULL THEN RAISE EXCEPTION 'Falta migracion 014'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
GRANT UPDATE(correo_institucional,correo_pendiente_verificacion) ON seguridad.cuenta_personal TO di_beta_seguridad;
GRANT UPDATE(referencia_fotografia) ON seguridad.cuenta_personal TO di_beta_seguridad;
CREATE OR REPLACE VIEW seguridad.v_auditoria_m01_beta WITH (security_barrier=true) AS
SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo AS actor,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CUENTA_PERSONAL','AUDITORIA','ROL','TRANSFERENCIA_TITULARIDAD') THEN a.tipo_recurso ELSE NULL END AS tipo_recurso,
 a.resultado,a.canal
FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
WHERE m.codigo_modulo='M01' AND a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO')
 AND ((f.codigo_funcionalidad='CU03_ACCESO_BETA' AND a.accion IN ('INICIO_SESION','CIERRE_SESION','CAMBIO_PREFERENCIAS','CAMBIO_NOMBRE_VISIBLE','CAMBIO_CONTRASENA','CAPTURA_INVITACION','CAPTURA_RECUPERACION','ACTIVAR_CUENTA','RECUPERAR_CONTRASENA','CAPTURA_VERIFICACION_CORREO','CAMBIO_FOTOGRAFIA','RETIRAR_FOTOGRAFIA'))
 OR (f.codigo_funcionalidad='CU01_CONSULTA_BETA' AND a.accion='CONSULTAR_CUENTAS')
 OR (f.codigo_funcionalidad='CU04_AUDITORIA_BETA' AND a.accion='CONSULTAR_DETALLE_AUDITORIA')
 OR (f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('CONSULTAR_ROLES','CREAR_ROL','MODIFICAR_PERMISOS_ROL','MODIFICAR_ASIGNACIONES','INICIAR_TRANSFERENCIA','ACEPTAR_TRANSFERENCIA','RECHAZAR_TRANSFERENCIA','CANCELAR_TRANSFERENCIA','TRANSFERENCIA_IDENTIDAD_FALLIDA'))
 OR (f.codigo_funcionalidad='CU01_ADMIN_CUENTAS_BETA' AND a.accion IN ('RECTIFICAR_IDENTIFICADOR','DESACTIVAR_CUENTA','REACTIVAR_CUENTA','CREAR_CUENTA','SOLICITAR_CORREO','CANCELAR_CORREO','CONFIRMAR_CORREO')));
REVOKE ALL ON seguridad.v_auditoria_m01_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_m01_beta TO di_beta_seguridad;
COMMIT;
