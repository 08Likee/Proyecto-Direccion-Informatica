-- Exclusivamente base de pruebas. No modificar tablas del modelo v0.7.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname IN ('di_beta_seguridad','di_beta_portal') AND (NOT rolcanlogin OR rolsuper OR rolcreatedb OR rolcreaterole OR rolbypassrls OR rolreplication)) OR (SELECT count(*) FROM pg_roles WHERE rolname IN ('di_beta_seguridad','di_beta_portal'))<>2 OR EXISTS(SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname IN ('di_beta_seguridad','di_beta_portal')) THEN RAISE EXCEPTION 'Roles beta no seguros'; END IF;
 IF NOT EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='PUBLICACIONES_AUTORIZAR_BETA') OR NOT EXISTS(SELECT 1 FROM seguridad.permiso WHERE codigo_permiso='SOL_CASOS_CONSULTAR_BETA') THEN RAISE EXCEPTION 'Aplicar migraciones previas'; END IF;
END $$;
SELECT format('SET LOCAL ROLE %I',pg_get_userbyid(c.relowner)) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='transversal' AND c.relname='version_publicacion' \gexec
GRANT SELECT(id_archivo,orden_archivo), INSERT(id_version_publicacion,id_archivo,orden_archivo) ON transversal.version_publicacion_archivo TO di_beta_seguridad;
GRANT DELETE ON transversal.version_publicacion_archivo TO di_beta_seguridad;
GRANT INSERT(id_version_publicacion,id_solicitud_estudiantil) ON transversal.detalle_publicacion_resultado TO di_beta_seguridad;
GRANT INSERT(id_periodo_academico,tipo_solicitud_listado,modalidad_academica), UPDATE(fecha_conformidad_resultados,id_cuenta_validadora_resultados) ON transversal.version_publicacion TO di_beta_seguridad;
-- Solo originales cargados específicamente para esta versión, no expedientes ni adjuntos históricos.
CREATE VIEW transversal.vw_adjuntos_publicos_beta WITH (security_barrier=true) AS
 SELECT v.id_version_publicacion,x.id_archivo,a.nombre_original,a.tipo_contenido,a.tamano_bytes,a.hash_contenido,a.referencia_almacenamiento,x.orden_archivo
 FROM transversal.vw_publicacion_vigente v JOIN transversal.version_publicacion_archivo x USING(id_version_publicacion) JOIN administrativo.archivo_documental a USING(id_archivo)
 WHERE v.tipo_publicacion IN ('COMUNICADO','CRONOGRAMA','EVENTO','TALLER') AND a.tipo_soporte='DIGITAL' AND a.procedencia_archivo='INSTITUCIONAL' AND a.referencia_documento='PUBLICACION_BETA:'||v.id_version_publicacion::text AND a.referencia_almacenamiento LIKE 'beta-privado:%' AND a.tipo_contenido IN ('application/pdf','image/png','image/jpeg') AND a.tamano_bytes BETWEEN 12 AND 50000000;
REVOKE ALL ON transversal.vw_adjuntos_publicos_beta FROM PUBLIC;
GRANT SELECT ON transversal.vw_adjuntos_publicos_beta TO di_beta_portal;
COMMIT;
