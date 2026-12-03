-- Solo base aislada. Transferencia ordinaria; sin DML directo sobre titularidad.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU05_CORREGIR_CORRESPONDENCIA_BETA') THEN RAISE EXCEPTION 'Falta migracion 013'; END IF;
 IF has_table_privilege('di_beta_seguridad','seguridad.transferencia_titularidad','INSERT,UPDATE,DELETE') OR has_any_column_privilege('di_beta_seguridad','seguridad.transferencia_titularidad','INSERT,UPDATE') OR has_table_privilege('di_beta_seguridad','seguridad.asignacion_rol','INSERT,UPDATE,DELETE') OR has_any_column_privilege('di_beta_seguridad','seguridad.asignacion_rol','INSERT,UPDATE') THEN RAISE EXCEPTION 'Privilegios directos inesperados'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
-- Identidad derivada de sesion vigente; nunca de una cuenta indicada por el cliente.
CREATE FUNCTION seguridad.beta_actor_transferencia(p_hash text) RETURNS bigint LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT c.id_cuenta FROM seguridad.sesion_usuario s JOIN seguridad.cuenta_personal c USING(id_cuenta)
 WHERE s.hash_identificador_sesion=p_hash AND s.fecha_cierre IS NULL AND s.fecha_revocacion IS NULL AND s.fecha_expiracion>clock_timestamp() AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL AND c.hash_contrasena IS NOT NULL;
$$;
CREATE FUNCTION seguridad.beta_director_transferencia(p_actor bigint) RETURNS boolean LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE a.id_cuenta=p_actor AND a.fecha_inicio<=clock_timestamp() AND a.fecha_fin IS NULL AND r.codigo_rol='DIRECTOR' AND r.es_protegido AND r.estado_rol='ACTIVO' AND p.codigo_permiso='CU02_ADMINISTRAR_ROLES_BETA' AND p.disponible);
$$;
CREATE FUNCTION seguridad.beta_consultar_transferencias(p_hash text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE actor bigint; director boolean; candidatos jsonb; registros jsonb;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 actor:=seguridad.beta_actor_transferencia(p_hash); IF actor IS NULL THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='Sesion invalida'; END IF;
 director:=seguridad.beta_director_transferencia(actor);
 SELECT coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) INTO candidatos FROM (SELECT c.id_cuenta::text id,c.nombre_completo nombre,c.correo_institucional correo FROM seguridad.cuenta_personal c WHERE director AND c.id_cuenta<>actor AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL AND c.hash_contrasena IS NOT NULL AND NOT EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_fin IS NULL AND r.es_protegido) ORDER BY c.nombre_completo,c.id_cuenta LIMIT 500) q;
 SELECT coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) INTO registros FROM (SELECT t.id_transferencia::text id,t.estado_transferencia estado,t.fecha_solicitud fecha,t.fecha_cierre cierre,s.nombre_completo saliente,e.nombre_completo entrante,t.id_cuenta_nuevo_titular=actor AS destinatario, a.id_cuenta=actor AS iniciador,t.motivo_cancelacion motivo FROM seguridad.transferencia_titularidad t JOIN seguridad.asignacion_rol a ON a.id_asignacion=t.id_asignacion_saliente JOIN seguridad.cuenta_personal s ON s.id_cuenta=a.id_cuenta JOIN seguridad.cuenta_personal e ON e.id_cuenta=t.id_cuenta_nuevo_titular WHERE t.tipo_transferencia='ORDINARIA' AND (a.id_cuenta=actor OR t.id_cuenta_nuevo_titular=actor) ORDER BY (t.estado_transferencia='PENDIENTE') DESC,t.id_transferencia DESC LIMIT 100) q;
 RETURN jsonb_build_object('director',director,'candidatos',candidatos,'registros',registros);
END $$;
CREATE FUNCTION seguridad.beta_operar_transferencia(p_hash text,p_operacion text,p_id bigint,p_correo text,p_motivo text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE actor bigint; saliente seguridad.asignacion_rol%ROWTYPE; solicitud seguridad.transferencia_titularidad%ROWTYPE; entrante bigint; instante timestamptz; accion text; estado text;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 IF current_database()<>'direccion_informatica_pruebas' OR current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'Entorno incompatible'; END IF;
 actor:=seguridad.beta_actor_transferencia(p_hash); IF actor IS NULL THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='Sesion invalida'; END IF;
 IF p_operacion='INICIAR' THEN
  IF NOT seguridad.beta_director_transferencia(actor) THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='Titularidad requerida'; END IF;
  SELECT a.* INTO STRICT saliente FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=actor AND a.fecha_fin IS NULL AND r.es_protegido AND r.codigo_rol='DIRECTOR';
  IF p_id=actor OR NOT EXISTS(SELECT 1 FROM seguridad.cuenta_personal c WHERE c.id_cuenta=p_id AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL AND c.hash_contrasena IS NOT NULL AND lower(btrim(c.correo_institucional))=p_correo) OR EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) WHERE a.id_cuenta=p_id AND a.fecha_fin IS NULL AND r.es_protegido) THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Destinatario no elegible'; END IF;
  IF EXISTS(SELECT 1 FROM seguridad.transferencia_titularidad WHERE id_asignacion_saliente=saliente.id_asignacion AND estado_transferencia='PENDIENTE') THEN RAISE EXCEPTION USING ERRCODE='23505',MESSAGE='Transferencia pendiente'; END IF;
  INSERT INTO seguridad.transferencia_titularidad(fecha_solicitud,estado_transferencia,tipo_transferencia,id_cuenta_nuevo_titular,id_asignacion_saliente) VALUES(clock_timestamp(),'PENDIENTE','ORDINARIA',p_id,saliente.id_asignacion) RETURNING * INTO solicitud;
  estado:='PENDIENTE'; accion:='INICIAR_TRANSFERENCIA';
 ELSE
  SELECT * INTO solicitud FROM seguridad.transferencia_titularidad WHERE id_transferencia=p_id AND tipo_transferencia='ORDINARIA';
  IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='Transferencia no disponible'; END IF;
  SELECT * INTO STRICT saliente FROM seguridad.asignacion_rol WHERE id_asignacion=solicitud.id_asignacion_saliente;
  IF p_operacion='CANCELAR' THEN
   IF actor<>saliente.id_cuenta OR NOT seguridad.beta_director_transferencia(actor) THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='Operacion no autorizada'; END IF;
   IF p_motivo IS NULL OR btrim(p_motivo)='' OR length(p_motivo)>1000 THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Motivo requerido'; END IF;
   estado:='CANCELADA'; accion:='CANCELAR_TRANSFERENCIA';
  ELSIF p_operacion IN ('ACEPTAR','RECHAZAR') THEN
   IF actor<>solicitud.id_cuenta_nuevo_titular THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='Operacion no autorizada'; END IF;
   estado:=CASE WHEN p_operacion='ACEPTAR' THEN 'ACEPTADA' ELSE 'RECHAZADA' END; accion:=p_operacion||'_TRANSFERENCIA';
  ELSE RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Operacion invalida'; END IF;
  IF solicitud.estado_transferencia<>'PENDIENTE' OR saliente.fecha_fin IS NOT NULL THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Transferencia no vigente'; END IF;
  instante:=clock_timestamp();
  IF estado='ACEPTADA' THEN
   IF NOT seguridad.beta_director_transferencia(saliente.id_cuenta) OR NOT EXISTS(SELECT 1 FROM seguridad.cuenta_personal WHERE id_cuenta=saliente.id_cuenta AND estado_cuenta='ACTIVA' AND correo_verificado_en IS NOT NULL) THEN RAISE EXCEPTION USING ERRCODE='23514',MESSAGE='Titularidad no vigente'; END IF;
   UPDATE seguridad.asignacion_rol SET fecha_fin=instante WHERE id_asignacion=saliente.id_asignacion AND fecha_fin IS NULL;
   INSERT INTO seguridad.asignacion_rol(fecha_inicio,id_cuenta,id_rol) VALUES(instante,actor,saliente.id_rol) RETURNING id_asignacion INTO entrante;
   -- Trigger original revoca al saliente. Revocar tambien al entrante para una nueva sesion.
   UPDATE seguridad.sesion_usuario SET fecha_revocacion=greatest(clock_timestamp(),fecha_inicio),motivo_revocacion='TRANSFERENCIA_TITULARIDAD' WHERE id_cuenta=actor AND fecha_cierre IS NULL AND fecha_revocacion IS NULL;
  END IF;
  UPDATE seguridad.transferencia_titularidad SET estado_transferencia=estado,fecha_cierre=instante,id_asignacion_entrante=entrante,motivo_cancelacion=CASE WHEN estado='CANCELADA' THEN p_motivo END WHERE id_transferencia=solicitud.id_transferencia;
 END IF;
 -- Evaluar restricciones originales como propietario antes de retornar.
 SET CONSTRAINTS seguridad.trg_titularidad_final_asignacion,seguridad.trg_titularidad_final_transferencia IMMEDIATE;
 SET CONSTRAINTS seguridad.trg_titularidad_final_asignacion,seguridad.trg_titularidad_final_transferencia DEFERRED;
 INSERT INTO seguridad.auditoria(accion,tipo_recurso,id_recurso,resultado,canal,fecha_hora,id_cuenta_actor,id_funcionalidad,datos_anteriores,datos_nuevos)
 SELECT accion,'TRANSFERENCIA_TITULARIDAD',solicitud.id_transferencia::text,'EXITOSO','WEB',clock_timestamp(),actor,id_funcionalidad,jsonb_build_object('asignacionSaliente',saliente.id_asignacion::text,'cuentaSaliente',saliente.id_cuenta::text,'estado',CASE WHEN p_operacion='INICIAR' THEN NULL ELSE 'PENDIENTE' END),jsonb_build_object('estado',estado,'cuentaEntrante',solicitud.id_cuenta_nuevo_titular::text,'asignacionEntrante',entrante::text,'motivo',CASE WHEN estado='CANCELADA' THEN p_motivo END) FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU02_ROLES_BETA';
 IF NOT FOUND THEN RAISE EXCEPTION 'Catalogo no configurado'; END IF;
 RETURN jsonb_build_object('id',solicitud.id_transferencia::text,'estado',estado,'requiereInicioSesion',estado='ACEPTADA');
END $$;
REVOKE ALL ON FUNCTION seguridad.beta_actor_transferencia(text),seguridad.beta_director_transferencia(bigint),seguridad.beta_consultar_transferencias(text),seguridad.beta_operar_transferencia(text,text,bigint,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION seguridad.beta_consultar_transferencias(text),seguridad.beta_operar_transferencia(text,text,bigint,text,text) TO di_beta_seguridad;
CREATE OR REPLACE VIEW seguridad.v_auditoria_m01_beta WITH (security_barrier=true) AS
SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo AS actor,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CUENTA_PERSONAL','AUDITORIA','ROL','TRANSFERENCIA_TITULARIDAD') THEN a.tipo_recurso ELSE NULL END AS tipo_recurso,
 a.resultado,a.canal
FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
WHERE m.codigo_modulo='M01' AND a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO')
 AND ((f.codigo_funcionalidad='CU03_ACCESO_BETA' AND a.accion IN ('INICIO_SESION','CIERRE_SESION','CAMBIO_PREFERENCIAS','CAMBIO_NOMBRE_VISIBLE','CAMBIO_CONTRASENA','CAPTURA_INVITACION','CAPTURA_RECUPERACION','ACTIVAR_CUENTA','RECUPERAR_CONTRASENA'))
 OR (f.codigo_funcionalidad='CU01_CONSULTA_BETA' AND a.accion='CONSULTAR_CUENTAS')
 OR (f.codigo_funcionalidad='CU04_AUDITORIA_BETA' AND a.accion='CONSULTAR_DETALLE_AUDITORIA')
 OR (f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('CONSULTAR_ROLES','CREAR_ROL','MODIFICAR_PERMISOS_ROL','MODIFICAR_ASIGNACIONES','INICIAR_TRANSFERENCIA','ACEPTAR_TRANSFERENCIA','RECHAZAR_TRANSFERENCIA','CANCELAR_TRANSFERENCIA','TRANSFERENCIA_IDENTIDAD_FALLIDA'))
 OR (f.codigo_funcionalidad='CU01_ADMIN_CUENTAS_BETA' AND a.accion IN ('RECTIFICAR_IDENTIFICADOR','DESACTIVAR_CUENTA','REACTIVAR_CUENTA','CREAR_CUENTA')));
REVOKE ALL ON seguridad.v_auditoria_m01_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_m01_beta TO di_beta_seguridad;
COMMIT;
