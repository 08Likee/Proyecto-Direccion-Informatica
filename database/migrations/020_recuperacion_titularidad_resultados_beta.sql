-- Beta aislada. Operación extraordinaria exclusiva de operador técnico autenticado.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR to_regprocedure('transversal.fn_push_permitido_beta(bigint,text[])') IS NULL THEN RAISE EXCEPTION 'Solo pruebas aisladas con migracion 019'; END IF;
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='di_beta_recuperacion') THEN RAISE EXCEPTION 'Rol tecnico ya existe: revisar antes de migrar'; END IF;
END $$;
CREATE ROLE di_beta_recuperacion NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT CONNECT ON DATABASE direccion_informatica_pruebas TO di_beta_recuperacion;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
CREATE FUNCTION seguridad.beta_recuperacion_operador() RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR NOT pg_has_role(session_user,'di_beta_recuperacion','MEMBER') OR session_user IN ('di_beta_seguridad','di_beta_portal','di_beta_recuperacion') OR NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname=session_user AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='Operador tecnico individual requerido'; END IF;
END $$;
CREATE FUNCTION seguridad.beta_recuperacion_vista(p_destino bigint) RETURNS TABLE(asignacion text,saliente text,entrante text,correo text,pendientes bigint) LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 PERFORM seguridad.beta_recuperacion_operador();
 RETURN QUERY SELECT a.id_asignacion::text,s.nombre_completo::text,e.nombre_completo::text,e.correo_institucional::text,(SELECT count(*) FROM seguridad.transferencia_titularidad t WHERE t.id_asignacion_saliente=a.id_asignacion AND t.estado_transferencia='PENDIENTE') FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.cuenta_personal s ON s.id_cuenta=a.id_cuenta JOIN seguridad.cuenta_personal e ON e.id_cuenta=p_destino WHERE r.codigo_rol='DIRECTOR' AND r.es_protegido AND r.estado_rol='ACTIVO' AND a.fecha_fin IS NULL AND a.fecha_inicio<=clock_timestamp() AND e.id_cuenta<>s.id_cuenta AND e.estado_cuenta='ACTIVA' AND e.correo_verificado_en IS NOT NULL AND e.hash_contrasena IS NOT NULL AND e.correo_pendiente_verificacion IS NULL;
END $$;
CREATE FUNCTION seguridad.beta_recuperar_titularidad(p_asignacion bigint,p_destino bigint,p_correo text,p_motivo text,p_autorizacion text,p_confirmacion text) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE a seguridad.asignacion_rol%ROWTYPE; t bigint; nuevo bigint; instante timestamptz; f bigint; anterior record;
BEGIN
 PERFORM seguridad.beta_recuperacion_operador();
 IF current_setting('transaction_isolation')<>'read committed' OR p_confirmacion IS DISTINCT FROM 'EJECUTAR RECUPERACION' OR p_motivo IS NULL OR length(btrim(p_motivo)) NOT BETWEEN 10 AND 1000 OR p_autorizacion IS NULL OR length(btrim(p_autorizacion)) NOT BETWEEN 5 AND 1000 OR p_motivo ~ '[[:cntrl:]]' OR p_autorizacion ~ '[[:cntrl:]]' THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Confirmacion, motivo y referencia institucional requeridos'; END IF;
 PERFORM pg_advisory_xact_lock(20261126,101);
 SELECT * INTO STRICT a FROM seguridad.asignacion_rol WHERE id_asignacion=p_asignacion;
 IF NOT EXISTS(SELECT 1 FROM seguridad.beta_recuperacion_vista(p_destino) v WHERE v.asignacion=p_asignacion::text AND v.correo=p_correo) THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Titularidad o destinatario cambiaron'; END IF;
 SELECT id_funcionalidad INTO STRICT f FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU02_ROLES_BETA';
 instante:=clock_timestamp();
 FOR anterior IN UPDATE seguridad.transferencia_titularidad SET estado_transferencia='CANCELADA',fecha_cierre=instante,motivo_cancelacion='Procedimiento extraordinario autorizado' WHERE id_asignacion_saliente=p_asignacion AND estado_transferencia='PENDIENTE' RETURNING id_transferencia,id_cuenta_nuevo_titular LOOP
  INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_funcionalidad,datos_nuevos) VALUES('CANCELAR_TRANSFERENCIA_EXTRAORDINARIA','TRANSFERENCIA_TITULARIDAD',anterior.id_transferencia::text,'EXITOSO','CLI',instante,f,jsonb_build_object('operador',session_user,'autorizacion',p_autorizacion));
 END LOOP;
 UPDATE seguridad.asignacion_rol SET fecha_fin=instante WHERE id_asignacion=p_asignacion AND fecha_fin IS NULL;
 INSERT INTO seguridad.asignacion_rol(fecha_inicio,id_cuenta,id_rol) VALUES(instante,p_destino,a.id_rol) RETURNING id_asignacion INTO nuevo;
 INSERT INTO seguridad.transferencia_titularidad(fecha_solicitud,fecha_cierre,estado_transferencia,tipo_transferencia,motivo_recuperacion,referencia_operador_tecnico,referencia_autorizacion_extraordinaria,id_cuenta_nuevo_titular,id_asignacion_saliente,id_asignacion_entrante) VALUES(instante,instante,'EJECUTADA','EXTRAORDINARIA',btrim(p_motivo),session_user,btrim(p_autorizacion),p_destino,p_asignacion,nuevo) RETURNING id_transferencia INTO t;
 UPDATE seguridad.sesion_usuario SET fecha_revocacion=greatest(clock_timestamp(),fecha_inicio),motivo_revocacion='TRANSFERENCIA_TITULARIDAD' WHERE id_cuenta IN (a.id_cuenta,p_destino) AND fecha_cierre IS NULL AND fecha_revocacion IS NULL;
 UPDATE seguridad.token_seguridad SET fecha_revocacion=greatest(clock_timestamp(),fecha_creacion) WHERE id_cuenta IN (a.id_cuenta,p_destino) AND fecha_consumo IS NULL AND fecha_revocacion IS NULL;
 SET CONSTRAINTS seguridad.trg_titularidad_final_asignacion,seguridad.trg_titularidad_final_transferencia IMMEDIATE;
 INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_funcionalidad,motivo,datos_anteriores,datos_nuevos) VALUES('RECUPERAR_TITULARIDAD','TRANSFERENCIA_TITULARIDAD',t::text,'EXITOSO','CLI',instante,f,btrim(p_motivo),jsonb_build_object('cuentaSaliente',a.id_cuenta::text,'asignacion',p_asignacion::text),jsonb_build_object('cuentaEntrante',p_destino::text,'asignacion',nuevo::text,'operador',session_user,'autorizacion',p_autorizacion));
 RETURN t::text;
END $$;
REVOKE ALL ON FUNCTION seguridad.beta_recuperacion_operador(),seguridad.beta_recuperacion_vista(bigint),seguridad.beta_recuperar_titularidad(bigint,bigint,text,text,text,text) FROM PUBLIC;
GRANT USAGE ON SCHEMA seguridad TO di_beta_recuperacion;
GRANT EXECUTE ON FUNCTION seguridad.beta_recuperacion_vista(bigint),seguridad.beta_recuperar_titularidad(bigint,bigint,text,text,text,text) TO di_beta_recuperacion;
-- Los triggers originales impiden editar detalles publicados.
GRANT DELETE ON transversal.detalle_publicacion_resultado TO di_beta_seguridad;
CREATE OR REPLACE VIEW seguridad.v_auditoria_beta WITH (security_barrier=true) AS
 SELECT id_auditoria,fecha_hora,id_cuenta_actor,actor,codigo_modulo,accion,tipo_recurso,resultado,canal FROM seguridad.v_auditoria_m01_beta
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION','CUENTA_PERSONAL') THEN a.tipo_recurso ELSE NULL END,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
 LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO') AND (
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA' AND a.accion IN ('CONSULTAR_CORRESPONDENCIA','REGISTRAR_CORRESPONDENCIA','CORREGIR_CORRESPONDENCIA','REGISTRAR_ACTUACION_CORRESPONDENCIA','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO','REUTILIZAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.accion IN ('CONSULTAR_SOLICITUDES','CONSULTAR_SOLICITUD','CONSULTAR_RESPALDOS_SOLICITUD','REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU27_AVISOS_BETA' AND a.accion IN ('LEER_AVISO','MARCAR_NO_LEIDO','HABILITAR_PUSH','REVOCAR_PUSH')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS','CORREGIR_LISTADO_RESULTADOS','PREPARAR_VERSION_RESULTADOS')))
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,a.tipo_recurso,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='CLI' AND m.codigo_modulo='M01' AND f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('RECUPERAR_TITULARIDAD','CANCELAR_TRANSFERENCIA_EXTRAORDINARIA') AND a.tipo_recurso='TRANSFERENCIA_TITULARIDAD' AND a.resultado='EXITOSO';
COMMIT;
