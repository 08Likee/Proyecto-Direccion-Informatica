-- C2/A02. Catalogo, vistas, funciones y privilegios; sin modificar tablas v0.7.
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
 IF EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU11_12_DOCENTES_BETA') THEN RAISE EXCEPTION 'Migracion ya aplicada; revisar estado'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT 'CU11_12_DOCENTES_BETA','Solicitudes docentes y cobertura','CU11, CU12 y CU13 proceso 4; sin contratacion',id_modulo FROM seguridad.modulo WHERE codigo_modulo='M02';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT p.codigo,p.nombre,p.operacion,'Permiso especifico de aceptacion; sin efecto laboral',p.reservado,true,f.id_funcionalidad FROM seguridad.funcionalidad f CROSS JOIN (VALUES ('CU11_CONSULTAR_DOCENTES_BETA','Consultar solicitudes docentes','CONSULTAR',false),('CU11_REGISTRAR_DOCENTES_BETA','Registrar solicitudes docentes','REGISTRAR',false),('CU11_CORREGIR_DOCENTES_BETA','Corregir solicitudes docentes','MODIFICAR',false),('CU11_DOCUMENTOS_DOCENTES_BETA','Gestionar respaldos docentes','CONSULTAR',false),('CU12_RESOLVER_DOCENTES_BETA','Resolver solicitudes docentes','AUTORIZAR',true),('CU13_INVITACIONES_BETA','Documentar invitaciones realizadas','REGISTRAR',false)) p(codigo,nombre,operacion,reservado) WHERE f.codigo_funcionalidad='CU11_12_DOCENTES_BETA';
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p JOIN seguridad.funcionalidad f USING(id_funcionalidad) WHERE r.codigo_rol='DIRECTOR' AND f.codigo_funcionalidad='CU11_12_DOCENTES_BETA';
GRANT SELECT,INSERT ON administrativo.registro_docente,administrativo.decision_docente,administrativo.registro_docente_archivo,administrativo.registro_docente_perfil,administrativo.invitacion_profesional TO di_beta_seguridad;
GRANT UPDATE(naturaleza_registro,tipo_actuacion,nombre_docente_documentado,referencia_cobertura,fecha_referencia,modalidad_academica,id_periodo_academico,id_profesional_referencia) ON administrativo.registro_docente TO di_beta_seguridad;
GRANT UPDATE(es_sustento_decision) ON administrativo.registro_docente_archivo TO di_beta_seguridad;
GRANT UPDATE(resultado_invitacion) ON administrativo.invitacion_profesional TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.registro_docente','id_registro_docente')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.invitacion_profesional','id_invitacion')) \gexec
-- Historial de actuaciones: no retorna contenido de CV, hashes ni datos nuevos/anteriores completos.
CREATE FUNCTION seguridad.fn_historia_docente_beta(p_registro bigint) RETURNS TABLE(id text,accion text,fecha timestamptz,actor text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT a.id_auditoria::text,a.accion::text,a.fecha_hora,c.nombre_completo FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE f.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND a.tipo_recurso='REGISTRO_DOCENTE' AND a.id_recurso=p_registro::text AND a.resultado='EXITOSO' AND a.accion IN ('REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE','ADJUNTAR_ARCHIVO_DOCENTE','VINCULAR_CANDIDATO_DOCENTE','REGISTRAR_INVITACION_DOCENTE','ACTUALIZAR_INVITACION_DOCENTE') ORDER BY a.id_auditoria DESC LIMIT 200;
$$;
REVOKE ALL ON FUNCTION seguridad.fn_historia_docente_beta(bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION seguridad.fn_historia_docente_beta(bigint) TO di_beta_seguridad;
-- Autorizacion especifica de avisos internos; no amplía los canales externos del C1.
CREATE FUNCTION transversal.fn_aviso_docente_autorizado_beta(p_actor bigint,p_ref text,p_tipo text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT EXISTS(SELECT 1 FROM seguridad.auditoria au JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 JOIN administrativo.registro_docente d ON d.id_registro_docente::text=au.id_recurso JOIN seguridad.cuenta_personal c ON c.id_cuenta=p_actor
 WHERE p_ref='AUDITORIA:'||au.id_auditoria::text AND au.accion=p_tipo AND au.resultado='EXITOSO' AND au.canal='WEB' AND au.tipo_recurso='REGISTRO_DOCENTE' AND f.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND d.naturaleza_registro='SOLICITUD_INDIVIDUAL' AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL
 AND EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE a.id_cuenta=p_actor AND a.fecha_inicio<=statement_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>statement_timestamp()) AND r.estado_rol='ACTIVO' AND p.disponible AND p.codigo_permiso='CU11_CONSULTAR_DOCENTES_BETA' AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR'))
 AND EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE a.id_cuenta=p_actor AND a.fecha_inicio<=statement_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>statement_timestamp()) AND r.estado_rol='ACTIVO' AND p.disponible AND p.codigo_permiso='AVISOS_PROPIOS_BETA' AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR'))
 AND ((p_tipo IN ('REGISTRAR_DOCENTE','CORREGIR_DOCENTE') AND EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE a.id_cuenta=p_actor AND a.fecha_inicio<=statement_timestamp() AND a.fecha_fin IS NULL AND r.estado_rol='ACTIVO' AND r.codigo_rol='DIRECTOR' AND p.disponible AND p.codigo_permiso='CU12_RESOLVER_DOCENTES_BETA'))
 OR (p_tipo='RESOLVER_DOCENTE' AND p_actor=(SELECT a0.id_cuenta_actor FROM seguridad.auditoria a0 JOIN seguridad.funcionalidad f0 USING(id_funcionalidad) WHERE f0.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND a0.tipo_recurso='REGISTRO_DOCENTE' AND a0.id_recurso=d.id_registro_docente::text AND a0.accion='REGISTRAR_DOCENTE' AND a0.resultado='EXITOSO' ORDER BY a0.id_auditoria LIMIT 1))));
$$;
CREATE FUNCTION seguridad.fn_encolar_aviso_docente_beta() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE destinatario bigint; ref text; registrador bigint;
BEGIN
 IF NEW.tipo_recurso IS DISTINCT FROM 'REGISTRO_DOCENTE' OR NEW.accion NOT IN ('REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE') OR NEW.resultado<>'EXITOSO' OR NEW.canal<>'WEB' THEN RETURN NEW; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.funcionalidad f WHERE f.id_funcionalidad=NEW.id_funcionalidad AND f.codigo_funcionalidad='CU11_12_DOCENTES_BETA') THEN RETURN NEW; END IF;
 IF NOT EXISTS(SELECT 1 FROM administrativo.registro_docente d WHERE d.id_registro_docente::text=NEW.id_recurso AND d.naturaleza_registro='SOLICITUD_INDIVIDUAL') THEN RETURN NEW; END IF;
 SELECT a.id_cuenta_actor INTO registrador FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) WHERE f.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND a.tipo_recurso='REGISTRO_DOCENTE' AND a.id_recurso=NEW.id_recurso AND a.accion='REGISTRAR_DOCENTE' AND a.resultado='EXITOSO' ORDER BY a.id_auditoria LIMIT 1;
 ref:='AUDITORIA:'||NEW.id_auditoria::text;
 FOR destinatario IN SELECT c.id_cuenta FROM seguridad.cuenta_personal c WHERE c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL
 AND EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) AND r.estado_rol='ACTIVO' AND p.disponible AND p.codigo_permiso='CU11_CONSULTAR_DOCENTES_BETA' AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR'))
 AND EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>clock_timestamp()) AND r.estado_rol='ACTIVO' AND p.disponible AND p.codigo_permiso='AVISOS_PROPIOS_BETA' AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR'))
 AND ((NEW.accion IN ('REGISTRAR_DOCENTE','CORREGIR_DOCENTE') AND EXISTS(SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso) WHERE a.id_cuenta=c.id_cuenta AND a.fecha_inicio<=clock_timestamp() AND a.fecha_fin IS NULL AND r.estado_rol='ACTIVO' AND r.codigo_rol='DIRECTOR' AND p.disponible AND p.codigo_permiso='CU12_RESOLVER_DOCENTES_BETA')) OR (NEW.accion='RESOLVER_DOCENTE' AND c.id_cuenta=registrador)) LOOP
  INSERT INTO transversal.aviso_pendiente(referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria,fecha_creacion,estado_procesamiento,numero_intentos,canal_complementario) VALUES(ref,NEW.accion,destinatario,clock_timestamp(),'PENDIENTE',0,'NINGUNO');
 END LOOP;
 RETURN NEW;
END $$;
CREATE TRIGGER trg_encolar_aviso_docente_beta AFTER INSERT ON seguridad.auditoria FOR EACH ROW EXECUTE FUNCTION seguridad.fn_encolar_aviso_docente_beta();
REVOKE ALL ON FUNCTION transversal.fn_aviso_docente_autorizado_beta(bigint,text,text),seguridad.fn_encolar_aviso_docente_beta() FROM PUBLIC;
CREATE OR REPLACE FUNCTION transversal.fn_generar_avisos_beta() RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v record; n integer:=0; t timestamptz;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 FOR v IN SELECT a.* FROM transversal.aviso_pendiente a JOIN seguridad.auditoria au ON a.referencia_acontecimiento='AUDITORIA:'||au.id_auditoria::text JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 WHERE ((f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.tipo_notificacion IN ('REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD')) OR (f.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND a.tipo_notificacion IN ('REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE'))) AND a.canal_complementario='NINGUNO' AND a.estado_procesamiento IN ('PENDIENTE','REINTENTO') AND (a.fecha_proximo_intento IS NULL OR a.fecha_proximo_intento<=clock_timestamp()) ORDER BY a.fecha_creacion LIMIT 25 FOR UPDATE OF a SKIP LOCKED LOOP
  BEGIN
   t:=clock_timestamp();
   IF transversal.fn_aviso_solicitud_autorizado_beta(v.id_cuenta_destinataria,v.referencia_acontecimiento,v.tipo_notificacion) OR transversal.fn_aviso_docente_autorizado_beta(v.id_cuenta_destinataria,v.referencia_acontecimiento,v.tipo_notificacion) THEN
    INSERT INTO transversal.notificacion(titulo,mensaje,fecha_generacion,referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria) VALUES('Actualizacion de solicitud','Existe una actuacion institucional. Consulte el expediente desde el sistema.',t,v.referencia_acontecimiento,v.tipo_notificacion,v.id_cuenta_destinataria);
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
 SELECT n.id_notificacion::text,n.tipo_notificacion,n.fecha_generacion,n.fecha_lectura,CASE f.codigo_funcionalidad WHEN 'SOL_CASOS_BETA' THEN 'especial' WHEN 'CU02_ROLES_BETA' THEN 'transferencia' WHEN 'CU11_12_DOCENTES_BETA' THEN 'docente' ELSE 'tramite' END,au.id_recurso
 FROM transversal.notificacion n JOIN seguridad.auditoria au ON n.referencia_acontecimiento='AUDITORIA:'||au.id_auditoria::text JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 WHERE n.id_cuenta_destinataria=actor AND (transversal.fn_aviso_solicitud_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion,false) OR transversal.fn_aviso_docente_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion)) AND (filtro='todos' OR (filtro='leidos' AND n.fecha_lectura IS NOT NULL) OR (filtro='nuevos' AND n.fecha_lectura IS NULL)) AND pagina BETWEEN 1 AND 500 ORDER BY n.fecha_generacion DESC,n.id_notificacion DESC LIMIT 26 OFFSET (greatest(1,least(pagina,500))-1)*25;
$$;
CREATE OR REPLACE FUNCTION transversal.fn_marcar_aviso_beta(actor bigint,aviso bigint,leido boolean) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 UPDATE transversal.notificacion n SET fecha_lectura=CASE WHEN leido THEN coalesce(n.fecha_lectura,greatest(clock_timestamp(),n.fecha_generacion)) ELSE NULL END WHERE n.id_notificacion=aviso AND n.id_cuenta_destinataria=actor AND (transversal.fn_aviso_solicitud_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) OR transversal.fn_aviso_transferencia_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion,false) OR transversal.fn_aviso_docente_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion));
 RETURN FOUND;
END $$;
CREATE OR REPLACE VIEW seguridad.v_auditoria_beta WITH (security_barrier=true) AS
 SELECT id_auditoria,fecha_hora,id_cuenta_actor,actor,codigo_modulo,accion,tipo_recurso,resultado,canal FROM seguridad.v_auditoria_m01_beta
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION','CUENTA_PERSONAL','PERFIL_PROFESIONAL','REGISTRO_DOCENTE') THEN a.tipo_recurso ELSE NULL END,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo)
 LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='WEB' AND a.resultado IN ('EXITOSO','FALLIDO') AND (
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA' AND a.accion IN ('CONSULTAR_CORRESPONDENCIA','REGISTRAR_CORRESPONDENCIA','CORREGIR_CORRESPONDENCIA','REGISTRAR_ACTUACION_CORRESPONDENCIA','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO','REUTILIZAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.accion IN ('CONSULTAR_SOLICITUDES','CONSULTAR_SOLICITUD','CONSULTAR_RESPALDOS_SOLICITUD','REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU13_PERFILES_BETA' AND a.accion IN ('CONSULTAR_PERFILES','CONSULTAR_PERFIL','REVISAR_COINCIDENCIAS_PERFIL','REGISTRAR_PERFIL','MODIFICAR_PERFIL','ARCHIVAR_PERFIL','CONSULTAR_ARCHIVOS','ADJUNTAR_ARCHIVO','DESCARGAR_ARCHIVO')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU11_12_DOCENTES_BETA' AND a.accion IN ('CONSULTAR_IDENTIDADES_DOCENTES','CONSULTAR_REGISTROS_DOCENTES','CONSULTAR_REGISTRO_DOCENTE','REVISAR_COINCIDENCIAS_DOCENTES','REGISTRAR_DOCENTE','CORREGIR_DOCENTE','RESOLVER_DOCENTE','CONSULTAR_ARCHIVOS_DOCENTES','ADJUNTAR_ARCHIVO_DOCENTE','DESCARGAR_ARCHIVO_DOCENTE','CONSULTAR_CANDIDATOS_DOCENTES','VINCULAR_CANDIDATO_DOCENTE','CONSULTAR_INVITACIONES_DOCENTES','REGISTRAR_INVITACION_DOCENTE','ACTUALIZAR_INVITACION_DOCENTE')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU27_AVISOS_BETA' AND a.accion IN ('LEER_AVISO','MARCAR_NO_LEIDO','HABILITAR_PUSH','REVOCAR_PUSH')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS','CORREGIR_LISTADO_RESULTADOS','PREPARAR_VERSION_RESULTADOS')))
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,a.tipo_recurso,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='CLI' AND m.codigo_modulo='M01' AND f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('RECUPERAR_TITULARIDAD','CANCELAR_TRANSFERENCIA_EXTRAORDINARIA') AND a.tipo_recurso='TRANSFERENCIA_TITULARIDAD' AND a.resultado='EXITOSO';
REVOKE ALL ON seguridad.v_auditoria_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_beta TO di_beta_seguridad;
COMMIT;
