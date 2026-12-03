-- Avisos de transferencia atomicos y entrega externa de correo opt-in; solo base aislada.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF to_regclass('seguridad.v_auditoria_beta') IS NULL OR NOT EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU04_CONSULTAR_AUDITORIA_M04_BETA') THEN RAISE EXCEPTION 'Aplicar migracion 017'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
-- Los participantes pueden recibir su propio aviso de transferencia aunque no tengan un rol ordinario.
CREATE FUNCTION transversal.fn_aviso_transferencia_autorizado_beta(p_actor bigint,p_ref text,p_tipo text,p_vigente boolean) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT EXISTS(SELECT 1 FROM seguridad.auditoria au JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 JOIN seguridad.transferencia_titularidad t ON t.id_transferencia::text=au.id_recurso
 JOIN seguridad.asignacion_rol a ON a.id_asignacion=t.id_asignacion_saliente
 JOIN seguridad.cuenta_personal c ON c.id_cuenta=p_actor
 WHERE p_ref='AUDITORIA:'||au.id_auditoria::text AND f.codigo_funcionalidad='CU02_ROLES_BETA'
 AND au.tipo_recurso='TRANSFERENCIA_TITULARIDAD' AND au.resultado='EXITOSO' AND au.canal='WEB' AND au.accion=p_tipo
 AND t.tipo_transferencia='ORDINARIA' AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL
 AND ((p_tipo='INICIAR_TRANSFERENCIA' AND p_actor=t.id_cuenta_nuevo_titular AND au.id_cuenta_actor=a.id_cuenta AND (NOT p_vigente OR t.estado_transferencia='PENDIENTE'))
 OR (p_tipo='ACEPTAR_TRANSFERENCIA' AND au.id_cuenta_actor=t.id_cuenta_nuevo_titular AND p_actor IN (a.id_cuenta,t.id_cuenta_nuevo_titular) AND t.estado_transferencia='ACEPTADA')
 OR (p_tipo='RECHAZAR_TRANSFERENCIA' AND au.id_cuenta_actor=t.id_cuenta_nuevo_titular AND p_actor IN (a.id_cuenta,t.id_cuenta_nuevo_titular) AND t.estado_transferencia='RECHAZADA')
 OR (p_tipo='CANCELAR_TRANSFERENCIA' AND au.id_cuenta_actor=a.id_cuenta AND p_actor IN (a.id_cuenta,t.id_cuenta_nuevo_titular) AND t.estado_transferencia='CANCELADA')));
$$;
CREATE FUNCTION seguridad.fn_aviso_transferencia_beta() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v record; ref text; k text; d bigint; momento timestamptz;
BEGIN
 IF NEW.accion NOT IN ('INICIAR_TRANSFERENCIA','ACEPTAR_TRANSFERENCIA','RECHAZAR_TRANSFERENCIA','CANCELAR_TRANSFERENCIA') OR NEW.resultado<>'EXITOSO' OR NEW.canal<>'WEB' OR NEW.tipo_recurso IS DISTINCT FROM 'TRANSFERENCIA_TITULARIDAD' THEN RETURN NEW; END IF;
 SELECT codigo_funcionalidad INTO k FROM seguridad.funcionalidad WHERE id_funcionalidad=NEW.id_funcionalidad;
 IF k IS DISTINCT FROM 'CU02_ROLES_BETA' THEN RETURN NEW; END IF;
 SELECT t.id_cuenta_nuevo_titular entrante,a.id_cuenta saliente INTO STRICT v FROM seguridad.transferencia_titularidad t JOIN seguridad.asignacion_rol a ON a.id_asignacion=t.id_asignacion_saliente WHERE t.id_transferencia::text=NEW.id_recurso AND t.tipo_transferencia='ORDINARIA';
 ref:='AUDITORIA:'||NEW.id_auditoria::text;
 FOR d IN SELECT DISTINCT x FROM unnest(CASE WHEN NEW.accion='INICIAR_TRANSFERENCIA' THEN ARRAY[v.entrante]::bigint[] ELSE ARRAY[v.entrante,v.saliente]::bigint[] END) x LOOP
  IF transversal.fn_aviso_transferencia_autorizado_beta(d,ref,NEW.accion,true) THEN
   momento:=clock_timestamp();
   INSERT INTO transversal.aviso_pendiente(referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria,fecha_creacion,estado_procesamiento,numero_intentos,fecha_finalizacion,canal_complementario) VALUES(ref,NEW.accion,d,momento,'GENERADO',1,momento,'CORREO');
   INSERT INTO transversal.notificacion(titulo,mensaje,fecha_generacion,referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria) VALUES('Actualizacion de titularidad','Consulte las transferencias en su cuenta personal.',momento,ref,NEW.accion,d);
  END IF;
 END LOOP;
 RETURN NEW;
END $$;
CREATE TRIGGER trg_aviso_transferencia_beta AFTER INSERT ON seguridad.auditoria FOR EACH ROW EXECUTE FUNCTION seguridad.fn_aviso_transferencia_beta();
-- Sin modificar los avisos anteriores ni sus canales historicos.
CREATE OR REPLACE FUNCTION transversal.fn_avisos_propios_beta(actor bigint,filtro text,pagina integer) RETURNS TABLE(id text,tipo text,fecha timestamptz,lectura timestamptz,categoria text,recurso text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT n.id_notificacion::text,n.tipo_notificacion,n.fecha_generacion,n.fecha_lectura,CASE f.codigo_funcionalidad WHEN 'SOL_CASOS_BETA' THEN 'especial' WHEN 'CU02_ROLES_BETA' THEN 'transferencia' ELSE 'tramite' END,au.id_recurso
 FROM transversal.notificacion n JOIN seguridad.auditoria au ON n.referencia_acontecimiento='AUDITORIA:'||au.id_auditoria::text JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 WHERE n.id_cuenta_destinataria=actor AND (transversal.fn_aviso_solicitud_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion,false)) AND (filtro='todos' OR (filtro='leidos' AND n.fecha_lectura IS NOT NULL) OR (filtro='nuevos' AND n.fecha_lectura IS NULL)) AND pagina BETWEEN 1 AND 500 ORDER BY n.fecha_generacion DESC,n.id_notificacion DESC LIMIT 26 OFFSET (greatest(1,least(pagina,500))-1)*25;
$$;
CREATE OR REPLACE FUNCTION transversal.fn_marcar_aviso_beta(actor bigint,aviso bigint,leido boolean) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 UPDATE transversal.notificacion n SET fecha_lectura=CASE WHEN leido THEN coalesce(n.fecha_lectura,greatest(clock_timestamp(),n.fecha_generacion)) ELSE NULL END WHERE n.id_notificacion=aviso AND n.id_cuenta_destinataria=actor AND (transversal.fn_aviso_solicitud_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion,false));
 RETURN FOUND;
END $$;
-- El correo utiliza exclusivamente destinatarios verificados y una lista de prueba autorizada.
CREATE FUNCTION transversal.fn_correo_destino_beta(p_aviso bigint,p_permitidos text[],p_desde timestamptz) RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT lower(btrim(c.correo_institucional)) FROM transversal.notificacion n JOIN seguridad.cuenta_personal c ON c.id_cuenta=n.id_cuenta_destinataria
 WHERE n.id_notificacion=p_aviso AND n.fecha_lectura IS NULL AND n.fecha_generacion>=p_desde AND n.fecha_generacion>=statement_timestamp()-interval '24 hours'
 AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL AND c.correo_pendiente_verificacion IS NULL
 AND cardinality(p_permitidos) BETWEEN 1 AND 20 AND lower(btrim(c.correo_institucional))=ANY(p_permitidos)
 AND (transversal.fn_aviso_solicitud_autorizado_beta(c.id_cuenta,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(c.id_cuenta,n.referencia_acontecimiento,n.tipo_notificacion,true));
$$;
CREATE FUNCTION transversal.fn_correo_preparar_beta(p_permitidos text[],p_desde timestamptz,p_namespace uuid) RETURNS TABLE(intento text,aviso text) LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v record; correo text; huella text; ultimo record; nuevo bigint;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 -- No reenviar un resultado incierto, incluso tras reiniciar el proceso.
 UPDATE transversal.entrega_notificacion e SET estado_entrega='INDETERMINADO',fecha_resultado=clock_timestamp(),detalle_fallo='ENVIO_SIN_RESULTADO' WHERE e.canal_entrega='CORREO' AND e.referencia_destino LIKE 'BETA18:%' AND e.estado_entrega='SOLICITADO' AND e.fecha_solicitud_envio<clock_timestamp()-interval '5 minutes';
 FOR v IN SELECT n.id_notificacion FROM transversal.notificacion n WHERE n.fecha_lectura IS NULL AND n.fecha_generacion>=p_desde AND n.fecha_generacion>=statement_timestamp()-interval '24 hours'
 AND NOT EXISTS(SELECT 1 FROM transversal.entrega_notificacion e WHERE e.id_notificacion=n.id_notificacion AND e.canal_entrega='CORREO' AND (e.estado_entrega<>'FALLIDO' OR e.detalle_fallo IS DISTINCT FROM 'LIMITADO_429' OR e.numero_intento>=3))
 AND NOT EXISTS(SELECT 1 FROM transversal.entrega_notificacion e WHERE e.id_notificacion=n.id_notificacion AND e.canal_entrega='CORREO' AND e.fecha_resultado>statement_timestamp()-interval '60 seconds')
 AND transversal.fn_correo_destino_beta(n.id_notificacion,p_permitidos,p_desde) IS NOT NULL ORDER BY n.fecha_generacion,n.id_notificacion LIMIT 25 LOOP
  correo:=transversal.fn_correo_destino_beta(v.id_notificacion,p_permitidos,p_desde);
  IF correo IS NULL THEN CONTINUE; END IF;
  huella:='BETA18:'||encode(sha256(convert_to(p_namespace::text||':'||correo,'UTF8')),'hex');
  SELECT e.numero_intento,e.referencia_destino INTO ultimo FROM transversal.entrega_notificacion e WHERE e.id_notificacion=v.id_notificacion AND e.canal_entrega='CORREO' ORDER BY e.numero_intento DESC LIMIT 1;
  IF FOUND AND ultimo.referencia_destino IS DISTINCT FROM huella THEN CONTINUE; END IF;
  INSERT INTO transversal.entrega_notificacion(canal_entrega,numero_intento,estado_entrega,referencia_destino,id_notificacion) VALUES('CORREO',coalesce(ultimo.numero_intento,0)+1,'PENDIENTE',huella,v.id_notificacion) RETURNING id_entrega_notificacion INTO nuevo;
  UPDATE transversal.entrega_notificacion e SET estado_entrega='SOLICITADO',fecha_solicitud_envio=clock_timestamp() WHERE e.id_entrega_notificacion=nuevo;
  RETURN QUERY SELECT nuevo::text,v.id_notificacion::text; RETURN;
 END LOOP;
END $$;
CREATE FUNCTION transversal.fn_correo_validar_beta(p_intento bigint,p_permitidos text[],p_desde timestamptz,p_namespace uuid) RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT d.correo FROM transversal.entrega_notificacion e CROSS JOIN LATERAL (SELECT transversal.fn_correo_destino_beta(e.id_notificacion,p_permitidos,p_desde) correo) d WHERE e.id_entrega_notificacion=p_intento AND e.canal_entrega='CORREO' AND e.estado_entrega='SOLICITADO' AND e.referencia_destino='BETA18:'||encode(sha256(convert_to(p_namespace::text||':'||d.correo,'UTF8')),'hex');
$$;
CREATE FUNCTION transversal.fn_correo_finalizar_beta(p_intento bigint,p_estado text,p_codigo text,p_ref text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 IF ((p_estado='ACEPTADO' AND p_codigo='PROVEEDOR_ACEPTO' AND p_ref ~ '^[A-Za-z0-9_-]{1,100}$') OR (p_estado='FALLIDO' AND p_codigo IN ('LIMITADO_429','RECHAZADO','DESTINO_NO_VIGENTE') AND p_ref IS NULL) OR (p_estado='INDETERMINADO' AND p_codigo='RESULTADO_INCIERTO' AND p_ref IS NULL)) IS NOT TRUE THEN RAISE EXCEPTION 'Resultado no admitido'; END IF;
 UPDATE transversal.entrega_notificacion e SET estado_entrega=p_estado,fecha_resultado=clock_timestamp(),referencia_proveedor=p_ref,detalle_fallo=CASE WHEN p_estado='ACEPTADO' THEN NULL ELSE p_codigo END WHERE e.id_entrega_notificacion=p_intento AND e.canal_entrega='CORREO' AND e.referencia_destino LIKE 'BETA18:%' AND e.estado_entrega='SOLICITADO';
 RETURN FOUND;
END $$;
CREATE FUNCTION transversal.fn_correo_historial_beta(p_actor bigint,p_aviso bigint) RETURNS TABLE(intento integer,estado text,fecha timestamptz) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT e.numero_intento,e.estado_entrega::text,coalesce(e.fecha_resultado,e.fecha_solicitud_envio) FROM transversal.entrega_notificacion e JOIN transversal.notificacion n USING(id_notificacion) WHERE e.id_notificacion=p_aviso AND e.canal_entrega='CORREO' AND n.id_cuenta_destinataria=p_actor AND (transversal.fn_aviso_solicitud_autorizado_beta(p_actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(p_actor,n.referencia_acontecimiento,n.tipo_notificacion,false)) ORDER BY e.numero_intento DESC LIMIT 20;
$$;
REVOKE ALL ON FUNCTION transversal.fn_aviso_transferencia_autorizado_beta(bigint,text,text,boolean),seguridad.fn_aviso_transferencia_beta(),transversal.fn_correo_destino_beta(bigint,text[],timestamptz),transversal.fn_correo_preparar_beta(text[],timestamptz,uuid),transversal.fn_correo_validar_beta(bigint,text[],timestamptz,uuid),transversal.fn_correo_finalizar_beta(bigint,text,text,text),transversal.fn_correo_historial_beta(bigint,bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION transversal.fn_correo_preparar_beta(text[],timestamptz,uuid),transversal.fn_correo_validar_beta(bigint,text[],timestamptz,uuid),transversal.fn_correo_finalizar_beta(bigint,text,text,text),transversal.fn_correo_historial_beta(bigint,bigint) TO di_beta_seguridad;
COMMIT;
