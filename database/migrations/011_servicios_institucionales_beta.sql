-- Solo base aislada. Avisos internos y publicaciones de texto; sin canales externos ni listados.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_beta_seguridad' AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole AND NOT rolbypassrls AND NOT rolreplication) OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='di_beta_seguridad') THEN RAISE EXCEPTION 'LOGIN beta no seguro'; END IF;
 IF NOT EXISTS (SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad='SOL_CASOS_BETA') THEN RAISE EXCEPTION 'Aplicar migracion 010'; END IF;
 IF EXISTS(SELECT 1 FROM seguridad.funcionalidad WHERE codigo_funcionalidad IN ('CU27_AVISOS_BETA','CU28_PUBLICACIONES_BETA')) THEN RAISE EXCEPTION 'Migracion ya aplicada'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='seguridad' AND c.relname='rol_permiso' \gexec
INSERT INTO seguridad.funcionalidad(codigo_funcionalidad,nombre,descripcion,id_modulo)
SELECT v.codigo,v.nombre,'Servicios institucionales beta',m.id_modulo FROM seguridad.modulo m CROSS JOIN (VALUES ('CU27_AVISOS_BETA','Notificaciones internas'),('CU28_PUBLICACIONES_BETA','Publicaciones institucionales')) v(codigo,nombre) WHERE m.codigo_modulo='M04';
INSERT INTO seguridad.permiso(codigo_permiso,nombre,operacion,descripcion,reservado_director,disponible,id_funcionalidad)
SELECT v.codigo,v.nombre,v.operacion,'Permiso especifico beta',v.reservado,true,f.id_funcionalidad FROM seguridad.funcionalidad f JOIN (VALUES ('CU27_AVISOS_BETA','AVISOS_PROPIOS_BETA','Consultar y marcar avisos propios','CONSULTAR',false),('CU28_PUBLICACIONES_BETA','PUBLICACIONES_CONSULTAR_BETA','Consultar publicaciones privadas','CONSULTAR',false),('CU28_PUBLICACIONES_BETA','PUBLICACIONES_PREPARAR_BETA','Preparar publicaciones','REGISTRAR',false),('CU28_PUBLICACIONES_BETA','PUBLICACIONES_AUTORIZAR_BETA','Autorizar y retirar publicaciones','AUTORIZAR',true)) v(funcionalidad,codigo,nombre,operacion,reservado) ON f.codigo_funcionalidad=v.funcionalidad;
INSERT INTO seguridad.rol_permiso(id_rol,id_permiso) SELECT r.id_rol,p.id_permiso FROM seguridad.rol r CROSS JOIN seguridad.permiso p JOIN seguridad.funcionalidad f USING(id_funcionalidad) WHERE r.codigo_rol='DIRECTOR' AND f.codigo_funcionalidad IN ('CU27_AVISOS_BETA','CU28_PUBLICACIONES_BETA');
-- Deriva el recurso desde la evidencia inmutable; no recibe un identificador de recurso del navegador.
CREATE FUNCTION transversal.fn_aviso_solicitud_autorizado_beta(actor bigint, ref text, tipo text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT EXISTS(SELECT 1 FROM seguridad.auditoria au JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 JOIN administrativo.solicitud_estudiantil s ON s.id_solicitud_estudiantil::text=au.id_recurso
 JOIN seguridad.cuenta_personal c ON c.id_cuenta=actor
 JOIN seguridad.asignacion_rol a ON a.id_cuenta=c.id_cuenta JOIN seguridad.rol r USING(id_rol) JOIN seguridad.rol_permiso rp USING(id_rol) JOIN seguridad.permiso p USING(id_permiso)
 WHERE ref='AUDITORIA:'||au.id_auditoria::text AND au.accion=tipo AND au.resultado='EXITOSO' AND au.canal='WEB' AND au.tipo_recurso='SOLICITUD_ESTUDIANTIL'
 AND ((f.codigo_funcionalidad='SOL_CASOS_BETA' AND s.tipo_solicitud='CASO_ESPECIAL') OR (f.codigo_funcionalidad='SOL_TRAMITES_BETA' AND s.tipo_solicitud IN ('CAMBIO_CARRERA','CARRERA_PARALELA','CAMBIO_RESIDENCIA','EXENCION')))
 AND c.estado_cuenta='ACTIVA' AND c.correo_verificado_en IS NOT NULL AND a.fecha_inicio<=statement_timestamp() AND (a.fecha_fin IS NULL OR a.fecha_fin>statement_timestamp()) AND r.estado_rol='ACTIVO' AND p.disponible AND (NOT p.reservado_director OR r.codigo_rol='DIRECTOR')
 AND p.codigo_permiso=replace(f.codigo_funcionalidad,'_BETA','_CONSULTAR_BETA')
 AND ((tipo='RESOLVER_SOLICITUD' AND s.id_cuenta_registradora=actor) OR (tipo IN ('REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD') AND r.codigo_rol='DIRECTOR' AND EXISTS(SELECT 1 FROM seguridad.rol_permiso rr JOIN seguridad.permiso pp USING(id_permiso) WHERE rr.id_rol=r.id_rol AND pp.disponible AND pp.codigo_permiso=replace(f.codigo_funcionalidad,'_BETA','_RESOLVER_BETA'))))
 AND EXISTS(SELECT 1 FROM seguridad.asignacion_rol aa JOIN seguridad.rol rr USING(id_rol) JOIN seguridad.rol_permiso ar USING(id_rol) JOIN seguridad.permiso ap USING(id_permiso) WHERE aa.id_cuenta=actor AND aa.fecha_inicio<=statement_timestamp() AND (aa.fecha_fin IS NULL OR aa.fecha_fin>statement_timestamp()) AND rr.estado_rol='ACTIVO' AND ap.disponible AND (NOT ap.reservado_director OR rr.codigo_rol='DIRECTOR') AND ap.codigo_permiso='AVISOS_PROPIOS_BETA'));
$$;
-- Trabajador acotado: solo avisos internos de solicitudes creados por 010. Sin datos confidenciales.
CREATE FUNCTION transversal.fn_generar_avisos_beta() RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE v record; n integer:=0; t timestamptz;
BEGIN
 PERFORM pg_advisory_xact_lock(20261126,101);
 FOR v IN SELECT a.* FROM transversal.aviso_pendiente a JOIN seguridad.auditoria au ON a.referencia_acontecimiento='AUDITORIA:'||au.id_auditoria::text JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 WHERE f.codigo_funcionalidad IN ('SOL_CASOS_BETA','SOL_TRAMITES_BETA') AND a.tipo_notificacion IN ('REGISTRAR_SOLICITUD','CORREGIR_SOLICITUD','RESOLVER_SOLICITUD') AND a.canal_complementario='NINGUNO' AND a.estado_procesamiento IN ('PENDIENTE','REINTENTO') AND (a.fecha_proximo_intento IS NULL OR a.fecha_proximo_intento<=clock_timestamp()) ORDER BY a.fecha_creacion LIMIT 25 FOR UPDATE OF a SKIP LOCKED LOOP
  BEGIN
   t:=clock_timestamp();
   IF transversal.fn_aviso_solicitud_autorizado_beta(v.id_cuenta_destinataria,v.referencia_acontecimiento,v.tipo_notificacion) THEN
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
CREATE FUNCTION transversal.fn_avisos_propios_beta(actor bigint, filtro text, pagina integer) RETURNS TABLE(id text,tipo text,fecha timestamptz,lectura timestamptz,categoria text,recurso text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT n.id_notificacion::text,n.tipo_notificacion,n.fecha_generacion,n.fecha_lectura,CASE f.codigo_funcionalidad WHEN 'SOL_CASOS_BETA' THEN 'especial' ELSE 'tramite' END,au.id_recurso
 FROM transversal.notificacion n JOIN seguridad.auditoria au ON n.referencia_acontecimiento='AUDITORIA:'||au.id_auditoria::text JOIN seguridad.funcionalidad f USING(id_funcionalidad)
 WHERE n.id_cuenta_destinataria=actor AND transversal.fn_aviso_solicitud_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion) AND (filtro='todos' OR (filtro='leidos' AND n.fecha_lectura IS NOT NULL) OR (filtro='nuevos' AND n.fecha_lectura IS NULL)) AND pagina BETWEEN 1 AND 500 ORDER BY n.fecha_generacion DESC,n.id_notificacion DESC LIMIT 26 OFFSET (greatest(1,least(pagina,500))-1)*25;
$$;
CREATE FUNCTION transversal.fn_marcar_aviso_beta(actor bigint, aviso bigint, leido boolean) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 UPDATE transversal.notificacion n SET fecha_lectura=CASE WHEN leido THEN coalesce(n.fecha_lectura,greatest(clock_timestamp(),n.fecha_generacion)) ELSE NULL END WHERE n.id_notificacion=aviso AND n.id_cuenta_destinataria=actor AND transversal.fn_aviso_solicitud_autorizado_beta(actor,n.referencia_acontecimiento,n.tipo_notificacion);
 RETURN FOUND;
END $$;
REVOKE ALL ON FUNCTION transversal.fn_aviso_solicitud_autorizado_beta(bigint,text,text),transversal.fn_generar_avisos_beta(),transversal.fn_avisos_propios_beta(bigint,text,integer),transversal.fn_marcar_aviso_beta(bigint,bigint,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION transversal.fn_generar_avisos_beta(),transversal.fn_avisos_propios_beta(bigint,text,integer),transversal.fn_marcar_aviso_beta(bigint,bigint,boolean) TO di_beta_seguridad;
-- Publicaciones de texto. Las comprobaciones diferidas requieren acceso de lectura de las asociaciones.
GRANT SELECT ON transversal.publicacion_institucional,transversal.version_publicacion TO di_beta_seguridad;
GRANT SELECT(id_version_publicacion,id_solicitud_estudiantil) ON transversal.detalle_publicacion_resultado TO di_beta_seguridad;
GRANT SELECT(id_version_publicacion) ON transversal.version_publicacion_archivo TO di_beta_seguridad;
GRANT INSERT(fecha_creacion,id_cuenta_creadora) ON transversal.publicacion_institucional TO di_beta_seguridad;
GRANT INSERT(numero_version,numero_revision_borrador,tipo_publicacion,titulo,contenido,vigencia_desde,vigencia_hasta,fecha_preparacion,id_publicacion,id_cuenta_preparadora), UPDATE(tipo_publicacion,titulo,contenido,vigencia_desde,vigencia_hasta,numero_revision_borrador,fecha_publicacion,id_cuenta_publicadora,fecha_sustitucion,fecha_retiro,id_cuenta_retiro) ON transversal.version_publicacion TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('transversal.publicacion_institucional','id_publicacion')) \gexec
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('transversal.version_publicacion','id_version_publicacion')) \gexec
COMMIT;
