-- Canal push opt-in sin payload; conserva el esquema físico y las restricciones originales.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF to_regprocedure('transversal.fn_correo_destino_beta(bigint,text[],timestamptz)') IS NULL THEN RAISE EXCEPTION 'Aplicar migracion 018'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
CREATE FUNCTION transversal.fn_push_permitido_beta(p_actor bigint,p_permitidos text[]) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT EXISTS(SELECT 1 FROM seguridad.cuenta_personal cp JOIN seguridad.asignacion_rol a USING(id_cuenta) JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso)
 WHERE cp.id_cuenta=p_actor AND cp.estado_cuenta='ACTIVA' AND cp.correo_verificado_en IS NOT NULL AND cp.correo_pendiente_verificacion IS NULL AND cardinality(p_permitidos) BETWEEN 1 AND 20 AND lower(btrim(cp.correo_institucional))=ANY(p_permitidos)
 AND a.fecha_inicio<=statement_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>statement_timestamp()) AND r.estado_rol='ACTIVO' AND p.disponible AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR') AND p.codigo_permiso='AVISOS_PROPIOS_BETA');
$$;
CREATE FUNCTION transversal.fn_push_estado_beta(p_actor bigint,p_ref text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT EXISTS(SELECT 1 FROM transversal.suscripcion_push s WHERE s.id_cuenta=p_actor AND s.referencia_suscripcion=p_ref AND p_ref ~ '^BETA19:[a-f0-9]{64}$' AND s.fecha_revocacion IS NULL AND s.fecha_expiracion>statement_timestamp());
$$;
CREATE FUNCTION transversal.fn_push_registrar_beta(p_actor bigint,p_ref text,p_material bytea,p_permitidos text[]) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v transversal.suscripcion_push%ROWTYPE;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 IF NOT transversal.fn_push_permitido_beta(p_actor,p_permitidos) OR (p_ref ~ '^BETA19:[a-f0-9]{64}$' AND octet_length(p_material) BETWEEN 29 AND 2076) IS NOT TRUE THEN RETURN false; END IF;
 SELECT * INTO v FROM transversal.suscripcion_push s WHERE s.referencia_suscripcion=p_ref AND s.fecha_revocacion IS NULL FOR UPDATE;
 IF FOUND THEN
  IF v.id_cuenta<>p_actor THEN RETURN false; END IF;
  -- Renovación explícita: registro histórico, nunca reasignación.
  IF v.fecha_expiracion>statement_timestamp() THEN RETURN true; END IF;
  UPDATE transversal.suscripcion_push s SET fecha_revocacion=clock_timestamp(),datos_suscripcion=NULL WHERE s.id_suscripcion_push=v.id_suscripcion_push;
 END IF;
 IF (SELECT count(*) FROM transversal.suscripcion_push s WHERE s.id_cuenta=p_actor AND s.referencia_suscripcion LIKE 'BETA19:%' AND s.fecha_revocacion IS NULL AND s.fecha_expiracion>statement_timestamp())>=5 THEN RETURN false; END IF;
 INSERT INTO transversal.suscripcion_push(referencia_suscripcion,datos_suscripcion,fecha_autorizacion,fecha_expiracion,id_cuenta) VALUES(p_ref,p_material,clock_timestamp(),clock_timestamp()+interval '30 days',p_actor);
 RETURN true;
END $$;
CREATE FUNCTION transversal.fn_push_revocar_beta(p_actor bigint,p_ref text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 UPDATE transversal.suscripcion_push s SET fecha_revocacion=clock_timestamp(),datos_suscripcion=NULL WHERE s.id_cuenta=p_actor AND s.referencia_suscripcion LIKE 'BETA19:%' AND s.fecha_revocacion IS NULL AND (p_ref IS NULL OR s.referencia_suscripcion=p_ref);
 RETURN true;
END $$;
CREATE FUNCTION transversal.fn_push_preparar_beta(p_permitidos text[],p_desde timestamptz) RETURNS TABLE(intento text) LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v record; nuevo bigint;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 UPDATE transversal.entrega_notificacion e SET estado_entrega='INDETERMINADO',fecha_resultado=clock_timestamp(),detalle_fallo='ENVIO_SIN_RESULTADO' WHERE e.canal_entrega='PUSH' AND e.estado_entrega='SOLICITADO' AND e.fecha_solicitud_envio<clock_timestamp()-interval '5 minutes' AND EXISTS(SELECT 1 FROM transversal.suscripcion_push s WHERE s.id_suscripcion_push=e.id_suscripcion_push AND s.referencia_suscripcion LIKE 'BETA19:%');
 SELECT n.id_notificacion,s.id_suscripcion_push INTO v FROM transversal.notificacion n JOIN transversal.suscripcion_push s ON s.id_cuenta=n.id_cuenta_destinataria
 WHERE s.referencia_suscripcion LIKE 'BETA19:%' AND s.fecha_revocacion IS NULL AND s.fecha_expiracion>statement_timestamp() AND n.fecha_generacion>=s.fecha_autorizacion AND n.fecha_generacion>=p_desde AND n.fecha_generacion>=statement_timestamp()-interval '24 hours' AND n.fecha_lectura IS NULL
 AND transversal.fn_push_permitido_beta(s.id_cuenta,p_permitidos) AND transversal.fn_correo_destino_beta(n.id_notificacion,p_permitidos,p_desde) IS NOT NULL
 AND NOT EXISTS(SELECT 1 FROM transversal.entrega_notificacion e WHERE e.id_notificacion=n.id_notificacion AND e.id_suscripcion_push=s.id_suscripcion_push AND e.canal_entrega='PUSH' AND (e.estado_entrega<>'FALLIDO' OR e.detalle_fallo IS DISTINCT FROM 'LIMITADO_429' OR e.numero_intento>=3 OR e.fecha_resultado>statement_timestamp()-interval '60 seconds'))
 ORDER BY n.fecha_generacion,n.id_notificacion,s.id_suscripcion_push LIMIT 1;
 IF NOT FOUND THEN RETURN; END IF;
 INSERT INTO transversal.entrega_notificacion(canal_entrega,numero_intento,estado_entrega,id_notificacion,id_suscripcion_push) SELECT 'PUSH',coalesce(max(e.numero_intento),0)+1,'PENDIENTE',v.id_notificacion,v.id_suscripcion_push FROM transversal.entrega_notificacion e WHERE e.id_notificacion=v.id_notificacion AND e.id_suscripcion_push=v.id_suscripcion_push AND e.canal_entrega='PUSH' RETURNING id_entrega_notificacion INTO nuevo;
 UPDATE transversal.entrega_notificacion e SET estado_entrega='SOLICITADO',fecha_solicitud_envio=clock_timestamp() WHERE e.id_entrega_notificacion=nuevo;
 RETURN QUERY SELECT nuevo::text;
END $$;
CREATE FUNCTION transversal.fn_push_validar_beta(p_intento bigint,p_permitidos text[],p_desde timestamptz) RETURNS TABLE(actor text,referencia text,material bytea) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT s.id_cuenta::text,s.referencia_suscripcion::text,s.datos_suscripcion FROM transversal.entrega_notificacion e JOIN transversal.suscripcion_push s USING(id_suscripcion_push) JOIN transversal.notificacion n USING(id_notificacion)
 WHERE e.id_entrega_notificacion=p_intento AND e.canal_entrega='PUSH' AND e.estado_entrega='SOLICITADO' AND n.id_cuenta_destinataria=s.id_cuenta AND s.referencia_suscripcion LIKE 'BETA19:%' AND s.fecha_revocacion IS NULL AND s.fecha_expiracion>statement_timestamp() AND n.fecha_generacion>=s.fecha_autorizacion AND transversal.fn_push_permitido_beta(s.id_cuenta,p_permitidos) AND transversal.fn_correo_destino_beta(n.id_notificacion,p_permitidos,p_desde) IS NOT NULL;
$$;
CREATE FUNCTION transversal.fn_push_finalizar_beta(p_intento bigint,p_estado text,p_codigo text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE destino bigint;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 IF ((p_estado='ACEPTADO' AND p_codigo='PROVEEDOR_ACEPTO') OR (p_estado='FALLIDO' AND p_codigo IN ('LIMITADO_429','RECHAZADO','DESTINO_NO_VIGENTE','DESTINO_EXPIRADO')) OR (p_estado='INDETERMINADO' AND p_codigo='RESULTADO_INCIERTO')) IS NOT TRUE THEN RAISE EXCEPTION 'Resultado no admitido'; END IF;
 UPDATE transversal.entrega_notificacion e SET estado_entrega=p_estado,fecha_resultado=clock_timestamp(),detalle_fallo=CASE WHEN p_estado='ACEPTADO' THEN NULL ELSE p_codigo END WHERE e.id_entrega_notificacion=p_intento AND e.canal_entrega='PUSH' AND e.estado_entrega='SOLICITADO' AND EXISTS(SELECT 1 FROM transversal.suscripcion_push s WHERE s.id_suscripcion_push=e.id_suscripcion_push AND s.referencia_suscripcion LIKE 'BETA19:%') RETURNING e.id_suscripcion_push INTO destino;
 IF NOT FOUND THEN RETURN false; END IF;
 IF p_codigo='DESTINO_EXPIRADO' THEN UPDATE transversal.suscripcion_push s SET fecha_revocacion=clock_timestamp(),datos_suscripcion=NULL WHERE s.id_suscripcion_push=destino AND s.fecha_revocacion IS NULL; END IF;
 RETURN true;
END $$;
CREATE FUNCTION transversal.fn_push_historial_beta(p_actor bigint,p_aviso bigint) RETURNS TABLE(destino text,intento integer,estado text,fecha timestamptz) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT e.id_suscripcion_push::text,e.numero_intento,e.estado_entrega::text,coalesce(e.fecha_resultado,e.fecha_solicitud_envio) FROM transversal.entrega_notificacion e JOIN transversal.notificacion n USING(id_notificacion) JOIN transversal.suscripcion_push s USING(id_suscripcion_push) WHERE n.id_notificacion=p_aviso AND e.canal_entrega='PUSH' AND n.id_cuenta_destinataria=p_actor AND s.id_cuenta=p_actor AND s.referencia_suscripcion LIKE 'BETA19:%' AND (transversal.fn_aviso_solicitud_autorizado_beta(p_actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(p_actor,n.referencia_acontecimiento,n.tipo_notificacion,false)) ORDER BY e.id_entrega_notificacion DESC LIMIT 20;
$$;
REVOKE ALL ON FUNCTION transversal.fn_push_permitido_beta(bigint,text[]),transversal.fn_push_estado_beta(bigint,text),transversal.fn_push_registrar_beta(bigint,text,bytea,text[]),transversal.fn_push_revocar_beta(bigint,text),transversal.fn_push_preparar_beta(text[],timestamptz),transversal.fn_push_validar_beta(bigint,text[],timestamptz),transversal.fn_push_finalizar_beta(bigint,text,text),transversal.fn_push_historial_beta(bigint,bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION transversal.fn_push_permitido_beta(bigint,text[]),transversal.fn_push_estado_beta(bigint,text),transversal.fn_push_registrar_beta(bigint,text,bytea,text[]),transversal.fn_push_revocar_beta(bigint,text),transversal.fn_push_preparar_beta(text[],timestamptz),transversal.fn_push_validar_beta(bigint,text[],timestamptz),transversal.fn_push_finalizar_beta(bigint,text,text),transversal.fn_push_historial_beta(bigint,bigint) TO di_beta_seguridad;
CREATE OR REPLACE VIEW seguridad.v_auditoria_m01_beta WITH (security_barrier=true) AS
SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo AS actor,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CUENTA_PERSONAL','AUDITORIA','ROL','TRANSFERENCIA_TITULARIDAD') THEN a.tipo_recurso ELSE NULL END AS tipo_recurso,
 a.resultado,a.canal
FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
WHERE m.codigo_modulo='M01' AND a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO')
 AND ((f.codigo_funcionalidad='CU03_ACCESO_BETA' AND a.accion IN ('INICIO_SESION','CIERRE_SESION','CAMBIO_PREFERENCIAS','CAMBIO_NOMBRE_VISIBLE','CAMBIO_CONTRASENA','CAPTURA_INVITACION','ENTREGA_ENLACE_SEGURIDAD','CAPTURA_RECUPERACION','ACTIVAR_CUENTA','RECUPERAR_CONTRASENA','CAPTURA_VERIFICACION_CORREO','CAMBIO_FOTOGRAFIA','RETIRAR_FOTOGRAFIA'))
 OR (f.codigo_funcionalidad='CU01_CONSULTA_BETA' AND a.accion='CONSULTAR_CUENTAS')
 OR (f.codigo_funcionalidad='CU04_AUDITORIA_BETA' AND a.accion='CONSULTAR_DETALLE_AUDITORIA')
 OR (f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('CONSULTAR_ROLES','CREAR_ROL','MODIFICAR_PERMISOS_ROL','MODIFICAR_ASIGNACIONES','INICIAR_TRANSFERENCIA','ACEPTAR_TRANSFERENCIA','RECHAZAR_TRANSFERENCIA','CANCELAR_TRANSFERENCIA','TRANSFERENCIA_IDENTIDAD_FALLIDA'))
 OR (f.codigo_funcionalidad='CU01_ADMIN_CUENTAS_BETA' AND a.accion IN ('RECTIFICAR_IDENTIFICADOR','DESACTIVAR_CUENTA','REACTIVAR_CUENTA','CREAR_CUENTA','SOLICITAR_CORREO','CANCELAR_CORREO','CONFIRMAR_CORREO')));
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
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS')));
COMMIT;
