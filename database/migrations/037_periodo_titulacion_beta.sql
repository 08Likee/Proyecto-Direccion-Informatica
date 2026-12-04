-- C2 R03: gestión obligatoria y periodo opcional, decisión de aceptación.
-- No se reconstruye la base ni se infieren periodos históricos.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET LOCAL lock_timeout='10s';
DO $$ BEGIN
 IF current_database()<>'direccion_informatica_pruebas' OR inet_server_port() IS DISTINCT FROM 5433 OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN RAISE EXCEPTION 'Solo aceptación 127.0.0.1:5433'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_proc WHERE oid=to_regprocedure('asistencia.fn_adjunto_fuente_final()') AND prosecdef AND pg_get_userbyid(proowner)='di_pruebas_propietario') THEN RAISE EXCEPTION 'Falta migración 036'; END IF;
 IF NOT has_table_privilege('di_beta_seguridad','academico.periodo_academico','SELECT') OR NOT has_table_privilege('di_beta_seguridad','administrativo.antecedente_titulacion','INSERT') THEN RAISE EXCEPTION 'Privilegios previos no reconocidos'; END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
ALTER TABLE academico.periodo_academico ADD CONSTRAINT uq_periodo_id_gestion_r03 UNIQUE(id_periodo_academico,gestion);
ALTER TABLE administrativo.antecedente_titulacion ADD COLUMN id_periodo_academico BIGINT;
ALTER TABLE administrativo.antecedente_titulacion ADD CONSTRAINT fk_titulacion_periodo_gestion_r03 FOREIGN KEY(id_periodo_academico,gestion_referencia) REFERENCES academico.periodo_academico(id_periodo_academico,gestion) ON UPDATE RESTRICT ON DELETE RESTRICT;
CREATE INDEX ix_titulacion_periodo_r03 ON administrativo.antecedente_titulacion(id_periodo_academico) WHERE id_periodo_academico IS NOT NULL;
COMMENT ON COLUMN administrativo.antecedente_titulacion.id_periodo_academico IS 'R03: periodo de referencia documentado opcional; debe pertenecer a gestion_referencia. NULL si no consta; no se infiere por fecha.';
GRANT UPDATE(id_periodo_academico) ON administrativo.antecedente_titulacion TO di_beta_seguridad;
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM administrativo.antecedente_titulacion WHERE id_periodo_academico IS NOT NULL) OR NOT EXISTS(SELECT 1 FROM pg_constraint WHERE conrelid='administrativo.antecedente_titulacion'::regclass AND conname='fk_titulacion_periodo_gestion_r03' AND convalidated AND contype='f') THEN RAISE EXCEPTION 'Conservación de antecedentes o FK no verificada'; END IF;
 IF has_column_privilege('di_beta_portal','administrativo.antecedente_titulacion','id_periodo_academico','SELECT,INSERT,UPDATE') THEN RAISE EXCEPTION 'Acceso público no admitido'; END IF;
END $$;
COMMIT;
