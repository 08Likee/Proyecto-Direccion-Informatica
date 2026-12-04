-- C2 R06.1b. Diseño físico aprobado: evidencia por cuenta y versión, sin aceptación implícita.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET LOCAL lock_timeout='10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo aceptación 127.0.0.1:5433'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_constraint WHERE conrelid='administrativo.antecedente_titulacion'::regclass AND conname='fk_titulacion_periodo_gestion_r03' AND convalidated) THEN RAISE EXCEPTION 'Falta migración 037'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
CREATE TABLE asistencia.aceptacion_condiciones (
 id_aceptacion BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 id_cuenta BIGINT NOT NULL REFERENCES seguridad.cuenta_personal(id_cuenta) ON UPDATE RESTRICT ON DELETE RESTRICT,
 version_condiciones VARCHAR(64) NOT NULL CHECK (version_condiciones ~ '^[a-z0-9-]{1,64}$'),
 fecha_aceptacion TIMESTAMPTZ NOT NULL,
 autoriza_audio_externo BOOLEAN NOT NULL,
 fecha_revocacion TIMESTAMPTZ CHECK (fecha_revocacion IS NULL OR fecha_revocacion>=fecha_aceptacion)
);
CREATE UNIQUE INDEX uq_aceptacion_vigente_r061b ON asistencia.aceptacion_condiciones(id_cuenta,version_condiciones) WHERE fecha_revocacion IS NULL;
COMMENT ON TABLE asistencia.aceptacion_condiciones IS 'R06.1b: evidencia de aceptación de condiciones versionadas, con audio externo opcional. No implica permiso CU31 ni autorización de datos reales.';
REVOKE ALL ON asistencia.aceptacion_condiciones FROM PUBLIC;
GRANT SELECT ON asistencia.aceptacion_condiciones TO di_beta_seguridad;
GRANT INSERT(id_cuenta,version_condiciones,fecha_aceptacion,autoriza_audio_externo), UPDATE(fecha_revocacion) ON asistencia.aceptacion_condiciones TO di_beta_seguridad;
SELECT format('GRANT USAGE ON SEQUENCE %s TO di_beta_seguridad',pg_get_serial_sequence('asistencia.aceptacion_condiciones','id_aceptacion')) \gexec
GRANT UPDATE(titulo_conversacion) ON asistencia.conversacion TO di_beta_seguridad;
-- Únicamente metadatos de renombrado: nunca títulos ni contenido en bitácora.
CREATE OR REPLACE VIEW seguridad.v_auditoria_beta WITH (security_barrier=true) AS
 SELECT id_auditoria,fecha_hora,id_cuenta_actor,actor,codigo_modulo,accion,tipo_recurso,resultado,canal FROM seguridad.v_auditoria_m01_beta
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,
 CASE WHEN a.tipo_recurso IN ('CORRESPONDENCIA','SOLICITUD_ESTUDIANTIL','NOTIFICACION','VERSION_PUBLICACION','CUENTA_PERSONAL','PERFIL_PROFESIONAL','REGISTRO_DOCENTE','POA','ACTIVIDAD_POA','EVENTO_INSTITUCIONAL','SOLICITUD_AMBIENTE','ANTECEDENTE_TITULACION','TRABAJO_INVESTIGACION','FUENTE_BUSQUEDA','IMPORTACION_INSTITUCIONAL','CONVERSACION') THEN a.tipo_recurso ELSE NULL END,a.resultado,a.canal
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
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU16_TITULACION_BETA' AND a.accion IN ('CONSULTAR_TITULACIONES','CONSULTAR_TITULACION','REVISAR_COINCIDENCIAS_TITULACION','REGISTRAR_TITULACION','CORREGIR_TITULACION','CONSULTAR_ARCHIVOS_TITULACION','DESCARGAR_ARCHIVO_TITULACION')) OR
 (m.codigo_modulo='M02' AND f.codigo_funcionalidad='CU17_INVESTIGACION_BETA' AND a.accion IN ('CONSULTAR_INVESTIGACIONES','CONSULTAR_INVESTIGACION','REVISAR_COINCIDENCIAS_INVESTIGACION','REGISTRAR_INVESTIGACION','CORREGIR_INVESTIGACION','CONSULTAR_ARCHIVOS_INVESTIGACION','DESCARGAR_ARCHIVO_INVESTIGACION')) OR
 (m.codigo_modulo='M05' AND f.codigo_funcionalidad='CU31_ASISTENTE_BETA' AND a.accion IN ('RENOMBRAR_CONVERSACION','CREAR_CONVERSACION','CONSULTAR_CONVERSACION','REGISTRAR_TURNO_ASISTENTE','ABRIR_FUENTE_ASISTENTE')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU30_IMPORTACION_BETA' AND a.accion IN ('CREAR_TAREA_IMPORTACION','CONSULTAR_TAREA_IMPORTACION','DESCARGAR_FUENTE_IMPORTACION','REVISAR_UNIDAD_IMPORTACION','CONFIRMAR_IMPORTACION','CANCELAR_IMPORTACION')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU24_BUSQUEDA_BETA' AND a.accion IN ('BUSCAR_INFORMACION','ABRIR_FUENTE_BUSQUEDA')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU27_AVISOS_BETA' AND a.accion IN ('LEER_AVISO','MARCAR_NO_LEIDO','HABILITAR_PUSH','REVOCAR_PUSH')) OR
 (m.codigo_modulo='M04' AND f.codigo_funcionalidad='CU28_PUBLICACIONES_BETA' AND a.accion IN ('CREAR_BORRADOR','EDITAR_BORRADOR','PREPARAR_NUEVA_VERSION','PUBLICAR_VERSION','RETIRAR_VERSION','ADJUNTAR_ARCHIVO_PUBLICACION','DESVINCULAR_ARCHIVO_PUBLICACION','DESCARGAR_ADJUNTO_PUBLICACION','PREPARAR_LISTADO_RESULTADOS','PUBLICAR_LISTADO_RESULTADOS','CORREGIR_LISTADO_RESULTADOS','PREPARAR_VERSION_RESULTADOS')))
 UNION ALL
 SELECT a.id_auditoria,a.fecha_hora,a.id_cuenta_actor,c.nombre_completo,m.codigo_modulo,a.accion,a.tipo_recurso,a.resultado,a.canal
 FROM seguridad.auditoria a JOIN seguridad.funcionalidad f USING(id_funcionalidad) JOIN seguridad.modulo m USING(id_modulo) LEFT JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta_actor
 WHERE a.canal='CLI' AND m.codigo_modulo='M01' AND f.codigo_funcionalidad='CU02_ROLES_BETA' AND a.accion IN ('RECUPERAR_TITULARIDAD','CANCELAR_TRANSFERENCIA_EXTRAORDINARIA') AND a.tipo_recurso='TRANSFERENCIA_TITULARIDAD' AND a.resultado='EXITOSO';
REVOKE ALL ON seguridad.v_auditoria_beta FROM PUBLIC;
GRANT SELECT ON seguridad.v_auditoria_beta TO di_beta_seguridad;
DO $$ BEGIN
 IF has_any_column_privilege('di_beta_portal','asistencia.aceptacion_condiciones','SELECT,INSERT,UPDATE,REFERENCES') OR has_table_privilege('di_beta_portal','asistencia.aceptacion_condiciones','DELETE,TRUNCATE,TRIGGER') OR has_column_privilege('di_beta_portal','asistencia.conversacion','titulo_conversacion','UPDATE') OR has_table_privilege('di_beta_seguridad','asistencia.aceptacion_condiciones','DELETE,TRUNCATE') OR has_column_privilege('di_beta_seguridad','asistencia.conversacion','id_cuenta','UPDATE') THEN RAISE EXCEPTION 'Privilegios no admitidos'; END IF;
END $$;
COMMIT;
