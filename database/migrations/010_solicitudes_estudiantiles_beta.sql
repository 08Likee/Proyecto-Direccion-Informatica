-- Exclusivamente base aislada. Catálogo provisional; no altera las tablas originales.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='CU05_CORRESPONDENCIA_BETA') THEN RAISE EXCEPTION 'Aplicar migracion 009'; END IF;
 IF EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA')) THEN RAISE EXCEPTION 'Migracion ya aplicada'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT v.codigo,v.nombre,'Solicitudes estudiantiles beta con referencia documental física',m.id_modulo FROM seguridad.modulo m CROSS JOIN (VALUES ('SOL_CASOS_BETA','Casos especiales'),('SOL_TRAMITES_BETA','Trámites estudiantiles')) v(codigo,nombre) WHERE m.codigo_modulo='M02';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT replace(f.codigo_funcionalidad,'_BETA','_'||v.codigo||'_BETA'),v.nombre||' — '||f.nombre,v.operacion,'Ámbito institucional beta; permiso específico',v.reservado,true,f.id_funcionalidad FROM seguridad.funcionalidad f CROSS JOIN (VALUES ('CONSULTAR','Consultar','CONSULTAR',false),('REGISTRAR','Registrar','REGISTRAR',false),('CORREGIR','Corregir','MODIFICAR',false),('RESOLVER','Resolver','AUTORIZAR',true),('DOCUMENTOS','Consultar y registrar respaldos físicos','CONSULTAR',false)) v(codigo,nombre,operacion,reservado) WHERE f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA');
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso)
SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p JOIN seguridad.funcionalidad f USING(id_funcionalidad) WHERE r.codigo_rol='DIRECTOR' AND f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA');
GRANT USAGE ON SCHEMA academico TO di_beta_seguridad;
GRANT SELECT ON academico.periodo_academico TO di_beta_seguridad;
GRANT SELECT,INSERT ON administrativo.estudiante_referencia,administrativo.solicitud_estudiantil,administrativo.decision_solicitud_estudiantil,administrativo.solicitud_estudiantil_archivo TO di_beta_seguridad;
GRANT UPDATE(tipo_solicitud,registro_universitario,nombre_estudiante_documentado,fecha_recepcion,modalidad_academica,id_periodo_academico) ON administrativo.solicitud_estudiantil TO di_beta_seguridad;
GRANT UPDATE(es_sustento_decision) ON administrativo.solicitud_estudiantil_archivo TO di_beta_seguridad;
GRANT SELECT(id_archivo,nombre_original,tipo_soporte,referencia_documento,procedencia_archivo), INSERT(nombre_original,tipo_soporte,referencia_documento,procedencia_archivo,fecha_registro_archivo) ON administrativo.archivo_documental TO di_beta_seguridad;
-- Los disparadores diferidos originales se ejecutan al COMMIT con el rol de conexión.
-- Solo columnas imprescindibles para comprobar identidades y cierre de avisos; sin contenido privado.
GRANT USAGE ON SCHEMA asistencia,transversal TO di_beta_seguridad;
GRANT SELECT(id_archivo) ON asistencia.archivo_conversacional TO di_beta_seguridad;
GRANT SELECT(referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria,estado_procesamiento,fecha_finalizacion) ON transversal.aviso_pendiente TO di_beta_seguridad;
GRANT SELECT(referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria,fecha_generacion) ON transversal.notificacion TO di_beta_seguridad;
GRANT INSERT(motivo,datos_anteriores,datos_nuevos) ON seguridad.auditoria TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.solicitud_estudiantil','id_solicitud_estudiantil')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('administrativo.archivo_documental','id_archivo')) \gexec
-- Encolar el hecho auditado en la misma transacción, sin conceder lectura directa de auditoría.
CREATE FUNCTION seguridad.fn_aviso_solicitud_beta() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE k text; v_registrador bigint; v_lectura text; v_resolver text; v_tipo text;
BEGIN
 IF NEW.accion NOT IN ('REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD') OR NEW.resultado<>'EXITOSO' OR NEW.canal<>'WEB' OR NEW.tipo_recurso IS DISTINCT FROM 'SOLICITUD_ESTUDIANTIL' THEN RETURN NEW; END IF;
 SELECT codigo_funcionalidad INTO k FROM seguridad.funcionalidad WHERE id_funcionalidad=NEW.id_funcionalidad;
 IF k NOT IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') THEN RETURN NEW; END IF;
 IF NEW.id_recurso IS NULL OR NEW.id_recurso !~ '^[1-9][0-9]{0,18}$' THEN RAISE EXCEPTION 'Referencia de solicitud invalida'; END IF;
 SELECT s.id_cuenta_registradora INTO v_registrador FROM administrativo.solicitud_estudiantil s WHERE s.id_solicitud_estudiantil=NEW.id_recurso::bigint AND ((k='SOL_CASOS_BETA' AND s.tipo_solicitud='CASO_ESPECIAL') OR (k='SOL_TRAMITES_BETA' AND s.tipo_solicitud IN ('CAMBIO_CARRERA','CARRERA_PARALELA','CAMBIO_RESIDENCIA','EXENCION')));
 IF NOT FOUND THEN RAISE EXCEPTION 'Solicitud de aviso inexistente'; END IF;
 v_lectura:=replace(k,'_BETA','_CONSULTAR_BETA'); v_resolver:=replace(k,'_BETA','_RESOLVER_BETA'); v_tipo:=NEW.accion;
 INSERT INTO transversal.aviso_pendiente(referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria,fecha_creacion,estado_procesamiento,numero_intentos,canal_complementario)
 SELECT 'AUDITORIA:'||NEW.id_auditoria::text,v_tipo,c.id_cuenta,clock_timestamp(),'PENDIENTE',0,'NINGUNO'
 FROM seguridad.cuenta_personal c JOIN seguridad.asignacion_rol a USING(id_cuenta) JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso)
 WHERE c.estado_cuenta='ACTIVA' AND a.fecha_inicio<=clock_timestamp() AND a.fecha_fin IS NULL AND r.estado_rol='ACTIVO' AND p.disponible AND p.codigo_permiso=v_lectura AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR')
 AND ((NEW.accion IN ('REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD') AND r.codigo_rol='DIRECTOR' AND EXISTS (SELECT 1 FROM seguridad.rol_permiso rr JOIN seguridad.permiso pp USING(id_permiso) WHERE rr.id_rol=r.id_rol AND pp.disponible AND pp.codigo_permiso=v_resolver)) OR (NEW.accion='RESOLVER_SOLICITUD' AND c.id_cuenta=v_registrador)) GROUP BY c.id_cuenta;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION seguridad.fn_aviso_solicitud_beta() FROM PUBLIC;
CREATE TRIGGER trg_aviso_solicitud_beta AFTER INSERT ON seguridad.auditoria FOR EACH ROW EXECUTE FUNCTION seguridad.fn_aviso_solicitud_beta();
COMMIT;
