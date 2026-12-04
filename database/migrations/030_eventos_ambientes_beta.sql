-- C2/A04. Eventos y solicitudes de ambientes; sin modificar tablas v0.7.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET LOCAL lock_timeout = '10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo instancia de aceptación 127.0.0.1:5433'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_constraint WHERE conname='ck_cuenta_tema' AND pg_get_constraintdef(oid) LIKE '%AZUL_MARINO%') OR NOT EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='CU05_DOCUMENTOS_CORRESPONDENCIA_BETA') OR NOT EXISTS(SELECT 1 FROM seguridad.modulo WHERE codigo_modulo='M02') THEN RAISE EXCEPTION 'Falta cierre C1'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_class WHERE oid='seguridad.rol_permiso'::regclass AND pg_get_userbyid(relowner)='di_pruebas_propietario') OR NOT EXISTS(SELECT 1 FROM seguridad.rol WHERE codigo_rol='DIRECTOR') OR to_regclass('seguridad.v_auditoria_beta') IS NULL THEN RAISE EXCEPTION 'Propietario, rol o vista de aceptación no reconocidos'; END IF;
 IF position('PREPARAR_VERSION_RESULTADOS' in pg_get_viewdef('seguridad.v_auditoria_beta'::regclass))=0 OR position('RECUPERAR_TITULARIDAD' in pg_get_viewdef('seguridad.v_auditoria_beta'::regclass))=0 THEN RAISE EXCEPTION 'Vista de auditoria no corresponde a C1'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU13_PERFILES_BETA') THEN RAISE EXCEPTION 'Falta migracion 027'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU11_12_DOCENTES_BETA') THEN RAISE EXCEPTION 'Falta migracion 028'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU10_POA_BETA') THEN RAISE EXCEPTION 'Falta migracion 029'; END IF;
 IF EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('CU14_EVENTOS_BETA','CU15_AMBIENTES_BETA')) THEN RAISE EXCEPTION 'Migracion ya aplicada; revisar estado'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT v.codigo,v.nombre,v.descripcion,m.id_modulo FROM seguridad.modulo m CROSS JOIN (VALUES
 ('CU14_EVENTOS_BETA','Eventos institucionales','Eventos históricos y planificados, realización y evidencias'),
 ('CU15_AMBIENTES_BETA','Solicitudes y reservas de ambientes','Ocupación conocida, decisión y reserva atómicas')) v(codigo,nombre,descripcion) WHERE m.codigo_modulo='M02';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT p.codigo,p.nombre,p.operacion,'Permiso específico de aceptación C2 A04',false,true,f.id_funcionalidad FROM seguridad.funcionalidad f JOIN (VALUES
 ('CU14_EVENTOS_BETA','CU14_CONSULTAR_EVENTOS_BETA','Consultar eventos','CONSULTAR'),
 ('CU14_EVENTOS_BETA','CU14_GESTIONAR_EVENTOS_BETA','Gestionar eventos','MODIFICAR'),
 ('CU14_EVENTOS_BETA','CU14_DOCUMENTOS_EVENTOS_BETA','Acceder a documentos de eventos','CONSULTAR'),
 ('CU15_AMBIENTES_BETA','CU15_CONSULTAR_AMBIENTES_BETA','Consultar solicitudes y disponibilidad','CONSULTAR'),
 ('CU15_AMBIENTES_BETA','CU15_REGISTRAR_SOLICITUD_BETA','Registrar solicitudes de ambientes','REGISTRAR'),
 ('CU15_AMBIENTES_BETA','CU15_RESOLVER_SOLICITUD_BETA','Resolver solicitudes de ambientes','AUTORIZAR'),
 ('CU15_AMBIENTES_BETA','CU15_DOCUMENTOS_AMBIENTES_BETA','Acceder a documentos de solicitudes','CONSULTAR')) p(funcionalidad,codigo,nombre,operacion) ON p.funcionalidad=f.codigo_funcionalidad;
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p JOIN seguridad.funcionalidad f USING(id_funcionalidad) WHERE r.codigo_rol='DIRECTOR' AND f.codigo_funcionalidad IN ('CU14_EVENTOS_BETA','CU15_AMBIENTES_BETA');
GRANT SELECT ON administrativo.ambiente,administrativo.decision_solicitud_ambiente,administrativo.reserva_ambiente TO di_beta_seguridad;
GRANT SELECT,INSERT ON administrativo.solicitud_ambiente,administrativo.solicitud_ambiente_archivo,administrativo.evento_institucional,administrativo.expositor_evento,administrativo.evento_archivo TO di_beta_seguridad;
GRANT UPDATE(fecha_hora_inicio_real,fecha_hora_fin_real,cantidad_participantes) ON administrativo.evento_institucional TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.solicitud_ambiente','id_solicitud_ambiente')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.evento_institucional','id_evento')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.expositor_evento','id_expositor_evento')) \gexec
-- Atribución efectiva, nunca un rol PostgreSQL de superusuario para la aplicación.
CREATE FUNCTION seguridad.fn_permiso_ambientes_beta(p_actor bigint,p_codigo text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT EXISTS(SELECT 1 FROM seguridad.cuenta_personal c JOIN seguridad.asignacion_rol a USING(id_cuenta) JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE c.id_cuenta=p_actor AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL AND a.fecha_inicio<=statement_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>statement_timestamp()) AND r.estado_rol='ACTIVO' AND p.disponible AND p.codigo_permiso=p_codigo AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR'));
$$;
CREATE FUNCTION administrativo.fn_resolver_ambiente_beta(p_id bigint,p_actor bigint,p_resultado varchar,p_fundamento text) RETURNS text LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE s administrativo.solicitud_ambiente%ROWTYPE;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 IF p_resultado IS NULL OR p_resultado NOT IN ('ACEPTADO','RECHAZADO') OR (p_resultado='RECHAZADO' AND NULLIF(btrim(p_fundamento),'') IS NULL) OR NOT seguridad.fn_permiso_ambientes_beta(p_actor,'CU15_CONSULTAR_AMBIENTES_BETA') OR NOT seguridad.fn_permiso_ambientes_beta(p_actor,'CU15_RESOLVER_SOLICITUD_BETA') OR NOT seguridad.fn_permiso_ambientes_beta(p_actor,'CU15_DOCUMENTOS_AMBIENTES_BETA') THEN RETURN 'DENEGADO'; END IF;
 SELECT * INTO s FROM administrativo.solicitud_ambiente WHERE id_solicitud_ambiente=p_id FOR UPDATE;
 IF NOT FOUND THEN RETURN 'NO_VIGENTE'; END IF;
 PERFORM 1 FROM administrativo.ambiente WHERE id_ambiente=s.id_ambiente_solicitado FOR UPDATE;
 IF NOT FOUND OR EXISTS(SELECT 1 FROM administrativo.decision_solicitud_ambiente WHERE id_solicitud_ambiente=p_id) OR NOT EXISTS(SELECT 1 FROM administrativo.solicitud_ambiente_archivo x JOIN administrativo.archivo_documental a USING(id_archivo) WHERE x.id_solicitud_ambiente=p_id AND a.procedencia_archivo='INSTITUCIONAL') THEN RETURN 'NO_VIGENTE'; END IF;
 IF p_resultado='ACEPTADO' AND EXISTS(SELECT 1 FROM administrativo.reserva_ambiente r JOIN administrativo.solicitud_ambiente sa USING(id_solicitud_ambiente) WHERE sa.id_ambiente_solicitado=s.id_ambiente_solicitado AND r.situacion_reserva='CONFIRMADA' AND r.fecha_hora_inicio_reservada<s.fecha_hora_fin_solicitada AND r.fecha_hora_fin_reservada>s.fecha_hora_inicio_solicitada) THEN RETURN 'CONFLICTO'; END IF;
 INSERT INTO administrativo.decision_solicitud_ambiente(id_solicitud_ambiente,resultado_decision,fecha_decision,fundamento_decision,id_cuenta_decisor) VALUES(p_id,p_resultado,(clock_timestamp() AT TIME ZONE 'America/La_Paz')::date,p_fundamento,p_actor);
 IF p_resultado='ACEPTADO' THEN
  INSERT INTO administrativo.reserva_ambiente(fecha_hora_inicio_reservada,fecha_hora_fin_reservada,situacion_reserva,id_solicitud_ambiente) VALUES(s.fecha_hora_inicio_solicitada,s.fecha_hora_fin_solicitada,'CONFIRMADA',p_id);
 END IF;
 RETURN 'OK';
END $$;
REVOKE ALL ON FUNCTION seguridad.fn_permiso_ambientes_beta(bigint,text),administrativo.fn_resolver_ambiente_beta(bigint,bigint,varchar,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION administrativo.fn_resolver_ambiente_beta(bigint,bigint,varchar,text) TO di_beta_seguridad;
-- Historial acotado; no se divulgan referencias de almacenamiento ni IDs de archivos.
CREATE FUNCTION seguridad.fn_historia_evento_ambiente_beta(p_tipo varchar,p_id bigint) RETURNS TABLE(id text,accion text,fecha timestamptz,actor text,motivo text,anterior jsonb,nuevo jsonb) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT a.id_auditoria::text,a.accion::text,a.fecha_hora,c.nombre_completo::text,a.motivo,
 CASE WHEN a.accion='REGISTRAR_REALIZACION_EVENTO' THEN jsonb_build_object('real',a.datos_anteriores->'real','cantidad',a.datos_anteriores->'cantidad') ELSE NULL END,
 CASE WHEN a.accion='REGISTRAR_REALIZACION_EVENTO' THEN jsonb_build_object('real',a.datos_nuevos->'real','cantidad',a.datos_nuevos->'cantidad') ELSE NULL END
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.id_recurso=p_id::text AND a.resultado='EXITOSO' AND a.canal='WEB' AND ((p_tipo='evento' AND a.tipo_recurso='EVENTO_INSTITUCIONAL' AND f.codigo_funcionalidad='CU14_EVENTOS_BETA' AND a.accion IN ('REGISTRAR_EVENTO','REGISTRAR_REALIZACION_EVENTO')) OR (p_tipo='solicitud' AND a.tipo_recurso='SOLICITUD_AMBIENTE' AND f.codigo_funcionalidad='CU15_AMBIENTES_BETA' AND a.accion IN ('REGISTRAR_SOLICITUD_AMBIENTE','RESOLVER_SOLICITUD_AMBIENTE'))) ORDER BY a.fecha_hora DESC,a.id_auditoria DESC LIMIT 500;
$$;
REVOKE ALL ON FUNCTION seguridad.fn_historia_evento_ambiente_beta(varchar,bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION seguridad.fn_historia_evento_ambiente_beta(varchar,bigint) TO di_beta_seguridad;
-- Aviso interno: nueva petición a autoridades con atribución; resultado al registrador autorizado.
CREATE FUNCTION transversal.fn_aviso_ambiente_autorizado_beta(p_actor bigint,p_ref text,p_tipo text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT EXISTS(SELECT 1 FROM seguridad.auditoria au JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN administrativo.solicitud_ambiente s ON s.id_solicitud_ambiente::text=au.id_recurso
 WHERE p_ref='AUDITORIA:'||au.id_auditoria::text AND au.accion=p_tipo AND au.resultado='EXITOSO' AND au.canal='WEB' AND au.tipo_recurso='SOLICITUD_AMBIENTE' AND f.codigo_funcionalidad='CU15_AMBIENTES_BETA' AND seguridad.fn_permiso_ambientes_beta(p_actor,'CU15_CONSULTAR_AMBIENTES_BETA') AND seguridad.fn_permiso_ambientes_beta(p_actor,'AVISOS_PROPIOS_BETA') AND ((p_tipo='REGISTRAR_SOLICITUD_AMBIENTE' AND seguridad.fn_permiso_ambientes_beta(p_actor,'CU15_RESOLVER_SOLICITUD_BETA') AND seguridad.fn_permiso_ambientes_beta(p_actor,'CU15_DOCUMENTOS_AMBIENTES_BETA')) OR (p_tipo='RESOLVER_SOLICITUD_AMBIENTE' AND p_actor=(SELECT a0.id_cuenta_actor FROM seguridad.auditoria a0 JOIN seguridad.funcionalidad f0 USING(id_funcionalidad) WHERE f0.codigo_funcionalidad='CU15_AMBIENTES_BETA' AND a0.tipo_recurso='SOLICITUD_AMBIENTE' AND a0.id_recurso=s.id_solicitud_ambiente::text AND a0.accion='REGISTRAR_SOLICITUD_AMBIENTE' AND a0.resultado='EXITOSO' ORDER BY a0.id_auditoria LIMIT 1))));
$$;
CREATE FUNCTION seguridad.fn_encolar_aviso_ambiente_beta() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE destinatario bigint; ref text;
BEGIN
 IF NEW.tipo_recurso IS DISTINCT FROM 'SOLICITUD_AMBIENTE' OR NEW.accion NOT IN ('REGISTRAR_SOLICITUD_AMBIENTE','RESOLVER_SOLICITUD_AMBIENTE') OR NEW.resultado<>'EXITOSO' OR NEW.canal<>'WEB' THEN RETURN NEW; END IF;
 ref:='AUDITORIA:'||NEW.id_auditoria::text;
 FOR destinatario IN SELECT c.id_cuenta FROM seguridad.cuenta_personal c WHERE transversal.fn_aviso_ambiente_autorizado_beta(c.id_cuenta,ref,NEW.accion) LOOP
  INSERT INTO transversal.aviso_pendiente(referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria,fecha_creacion,estado_procesamiento,numero_intentos,canal_complementario) VALUES(ref,NEW.accion,destinatario,clock_timestamp(),'PENDIENTE',0,'NINGUNO');
 END LOOP;
 RETURN NEW;
END $$;
CREATE TRIGGER trg_encolar_aviso_ambiente_beta AFTER INSERT ON seguridad.auditoria FOR EACH ROW EXECUTE FUNCTION seguridad.fn_encolar_aviso_ambiente_beta();
REVOKE ALL ON FUNCTION transversal.fn_aviso_ambiente_autorizado_beta(bigint,text,text),seguridad.fn_encolar_aviso_ambiente_beta() FROM PUBLIC;
CREATE OR REPLACE FUNCTION transversal.fn_generar_avisos_beta() RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v record; n integer:=0; t timestamptz;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 FOR v IN SELECT a.* FROM transversal.aviso_pendiente a JOIN seguridad.auditoria au ON a.referencia_acontecimiento='AUDITORIA:'||au.id_auditoria::text JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 WHERE ((f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.tipo_notificacion IN ('REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD')) OR (f.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND a.tipo_notificacion IN ('REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE')) OR (f.codigo_funcionalidad='CU10_POA_BETA' AND a.tipo_notificacion='REGISTRAR_SEGUIMIENTO_POA') OR (f.codigo_funcionalidad='CU15_AMBIENTES_BETA' AND a.tipo_notificacion IN ('REGISTRAR_SOLICITUD_AMBIENTE','RESOLVER_SOLICITUD_AMBIENTE'))) AND a.canal_complementario='NINGUNO' AND a.estado_procesamiento IN ('PENDIENTE','REINTENTO') AND (a.fecha_proximo_intento IS NULL OR a.fecha_proximo_intento<=clock_timestamp()) ORDER BY a.fecha_creacion LIMIT 25 FOR UPDATE OF a SKIP LOCKED LOOP
  BEGIN
   t:=clock_timestamp();
   IF transversal.fn_aviso_solicitud_autorizado_beta(v.id_cuenta_destinataria,v.referencia_acontecimiento,v.tipo_notificacion) OR transversal.fn_aviso_docente_autorizado_beta(v.id_cuenta_destinataria,v.referencia_acontecimiento,v.tipo_notificacion) OR transversal.fn_aviso_poa_autorizado_beta(v.id_cuenta_destinataria,v.referencia_acontecimiento,v.tipo_notificacion) OR transversal.fn_aviso_ambiente_autorizado_beta(v.id_cuenta_destinataria,v.referencia_acontecimiento,v.tipo_notificacion) THEN
    INSERT INTO transversal.notificacion(titulo,mensaje,fecha_generacion,referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria) VALUES(CASE WHEN v.tipo_notificacion='REGISTRAR_SEGUIMIENTO_POA' THEN 'Seguimiento del POA' ELSE 'Actualizacion de solicitud' END,'Existe una actuacion institucional. Consulte el registro desde el sistema.',t,v.referencia_acontecimiento,v.tipo_notificacion,v.id_cuenta_destinataria);
    UPDATE transversal.aviso_pendiente SET estado_procesamiento='GENERADO',numero_intentos=numero_intentos+1,fecha_finalizacion=clock_timestamp(),fecha_proximo_intento=NULL,detalle_incidencia=NULL WHERE (referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria)=(v.referencia_acontecimiento,v.tipo_notificacion,v.id_cuenta_destinataria);
    n:=n+1;
   ELSE
    UPDATE transversal.aviso_pendiente SET estado_procesamiento='SUPRIMIDO',numero_intentos=numero_intentos+1,fecha_finalizacion=t,fecha_proximo_intento=NULL,detalle_incidencia='Destinatario o alcance no vigente' WHERE (referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria)=(v.referencia_acontecimiento,v.tipo_notificacion,v.id_cuenta_destinataria);
   END IF;
  EXCEPTION WHEN OTHERS THEN
   UPDATE transversal.aviso_pendiente SET estado_procesamiento=CASE WHEN numero_intentos>=4 THEN 'FALLIDO' ELSE 'REINTENTO' END,numero_intentos=numero_intentos+1,fecha_finalizacion=CASE WHEN numero_intentos>=4 THEN clock_timestamp() ELSE NULL END,fecha_proximo_intento=CASE WHEN numero_intentos>=4 THEN NULL ELSE clock_timestamp()+interval '60 seconds' END,detalle_incidencia='Generacion interna no completada' WHERE (referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria)=(v.referencia_acontecimiento,v.tipo_notificacion,v.id_cuenta_destinataria);
  END;
 END LOOP;
 RETURN n;
END $$;
CREATE OR REPLACE FUNCTION transversal.fn_avisos_propios_beta(actor bigint,filtro text,pagina integer) RETURNS TABLE(id text,tipo text,fecha timestamptz,lectura timestamptz,categoria text,recurso text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT n.id_notificacion::text,n.tipo_notificacion,n.fecha_generacion,n.fecha_lectura,CASE f.codigo_funcionalidad WHEN 'SOL_CASOS_BETA' THEN 'especial' WHEN 'CU02_ROLES_BETA' THEN 'transferencia' WHEN 'CU11_12_DOCENTES_BETA' THEN 'docente' WHEN 'CU10_POA_BETA' THEN 'poa' WHEN 'CU15_AMBIENTES_BETA' THEN 'ambiente' ELSE 'tramite' END,CASE WHEN f.codigo_funcionalidad='CU10_POA_BETA' THEN (SELECT a.id_poa::text FROM administrativo.actividad_poa a WHERE a.id_actividad_poa::text=au.id_recurso) ELSE au.id_recurso END
 FROM transversal.notificacion n JOIN seguridad.auditoria au ON n.referencia_acontecimiento='AUDITORIA:'||au.id_auditoria::text JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 WHERE n.id_cuenta_destinataria=actor AND (transversal.fn_aviso_solicitud_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion,false) OR transversal.fn_aviso_docente_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_poa_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_ambiente_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion)) AND (filtro='todos' OR (filtro='leidos' AND n.fecha_lectura IS NOT NULL) OR (filtro='nuevos' AND n.fecha_lectura IS NULL)) AND pagina BETWEEN 1 AND 500 ORDER BY n.fecha_generacion DESC,n.id_notificacion DESC LIMIT 26 OFFSET (greatest(1,least(pagina,500))-1)*25;
$$;
CREATE OR REPLACE FUNCTION transversal.fn_marcar_aviso_beta(actor bigint,aviso bigint,leido boolean) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 UPDATE transversal.notificacion n SET fecha_lectura=CASE WHEN leido THEN coalesce(n.fecha_lectura,greatest(clock_timestamp(),n.fecha_generacion)) ELSE NULL END WHERE n.id_notificacion=aviso AND n.id_cuenta_destinataria=actor AND (transversal.fn_aviso_solicitud_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion,false) OR transversal.fn_aviso_docente_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_poa_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_ambiente_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion));
 RETURN FOUND;
END $$;
CREATE OR REPLACE VIEW seguridad.v_auditoria_beta WITH (security_barrier=true) AS
 SELECT id_auditoria,fecha_hora,id_cuenta_actor,actor,codigo_modulo,accion,tipo_recurso,resultado,canal FROM seguridad.v_auditoria_m01_beta
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION','CUENTA_PERSONAL','PERFIL_PROFESIONAL','REGISTRO_DOCENTE','POA','ACTIVIDAD_POA','EVENTO_INSTITUCIONAL','SOLICITUD_AMBIENTE') THEN a.tipo_recurso ELSE NULL END,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
 LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO') AND (
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA' AND a.accion IN ('CONSULTAR_CORRESPONDENCIA','REGISTRAR_CORRESPONDENCIA','CORREGIR_CORRESPONDENCIA','REGISTRAR_ACTUACION_CORRESPONDENCIA','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO','REUTILIZAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.accion IN ('CONSULTAR_SOLICITUDES','CONSULTAR_SOLICITUD','CONSULTAR_RESPALDOS_SOLICITUD','REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU13_PERFILES_BETA' AND a.accion IN ('CONSULTAR_PERFILES','CONSULTAR_PERFIL','REVISAR_COINCIDENCIAS_PERFIL','REGISTRAR_PERFIL','MODIFICAR_PERFIL','ARCHIVAR_PERFIL','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND a.accion IN ('CONSULTAR_IDENTIDADES_DOCENTES','CONSULTAR_REGISTROS_DOCENTES','CONSULTAR_REGISTRO_DOCENTE','REVISAR_COINCIDENCIAS_DOCENTES','REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE','CONSULTAR_ARCHIVOS_DOCENTES','ADJUNTAR_ARCHIVO_DOCENTE','DESCARGAR_ARCHIVO_DOCENTE','CONSULTAR_CANDIDATOS_DOCENTES','VINCULAR_CANDIDATO_DOCENTE','CONSULTAR_INVITACIONES_DOCENTES','REGISTRAR_INVITACION_DOCENTE','ACTUALIZAR_INVITACION_DOCENTE')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU10_POA_BETA' AND a.accion IN ('CONSULTAR_POAS','CONSULTAR_POA','REGISTRAR_POA','CONSULTAR_PRESUPUESTO_POA','CONSULTAR_FUENTE_POA','CONSULTAR_ACTIVIDAD_POA','REGISTRAR_ACTIVIDAD_POA','CORREGIR_ACTIVIDAD_POA','REGISTRAR_SEGUIMIENTO_POA','CONSULTAR_EVIDENCIAS_POA','DESCARGAR_FUENTE_POA','DESCARGAR_EVIDENCIA_POA')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU14_EVENTOS_BETA' AND a.accion IN ('REVISAR_COINCIDENCIAS_EVENTO','CONSULTAR_EVENTOS','CONSULTAR_EVENTO','REGISTRAR_EVENTO','REGISTRAR_REALIZACION_EVENTO','CONSULTAR_ARCHIVOS_EVENTO','DESCARGAR_ARCHIVO_EVENTO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU15_AMBIENTES_BETA' AND a.accion IN ('CONSULTAR_DISPONIBILIDAD','CONSULTAR_SOLICITUDES_AMBIENTE','CONSULTAR_SOLICITUD_AMBIENTE','REGISTRAR_SOLICITUD_AMBIENTE','RESOLVER_SOLICITUD_AMBIENTE','CONSULTAR_ARCHIVOS_AMBIENTE','DESCARGAR_ARCHIVO_AMBIENTE')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU27_AVISOS_BETA' AND a.accion IN ('LEER_AVISO','MARCAR_NO_LEIDO','HABILITAR_PUSH','REVOCAR_PUSH')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS','CORREGIR_LISTADO_RESULTADOS','PREPARAR_VERSION_RESULTADOS')))
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,a.tipo_recurso,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='CLI' AND m.codigo_modulo='M01' AND f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('RECUPERAR_TITULARIDAD','CANCELAR_TRANSFERENCIA_EXTRAORDINARIA') AND a.tipo_recurso='TRANSFERENCIA_TITULARIDAD' AND a.resultado='EXITOSO';
REVOKE ALL ON seguridad.v_auditoria_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_beta TO di_beta_seguridad;
COMMIT;
