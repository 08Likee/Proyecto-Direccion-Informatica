-- Avance 26. Explicitly authorized for the isolated acceptance cluster only.
\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SET LOCAL lock_timeout = '10s';
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas'
    OR inet_server_port() IS DISTINCT FROM 5433
    OR inet_server_addr() IS DISTINCT FROM '127.0.0.1'::inet THEN
  RAISE EXCEPTION 'Solo instancia de aceptacion local 5433';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_class WHERE oid='seguridad.cuenta_personal'::regclass AND pg_get_userbyid(relowner)='di_pruebas_propietario') THEN
  RAISE EXCEPTION 'Propietario de cuenta_personal no reconocido';
 END IF;
END $$;
SET LOCAL ROLE di_pruebas_propietario;
SELECT pg_advisory_xact_lock(20261126,101);
LOCK TABLE seguridad.cuenta_personal IN ACCESS EXCLUSIVE MODE;
DO $$
DECLARE definition text; marker text; migrated bigint;
BEGIN
 SELECT pg_get_constraintdef(oid),obj_description(oid,'pg_constraint') INTO definition,marker
 FROM pg_constraint WHERE conrelid='seguridad.cuenta_personal'::regclass AND conname='ck_cuenta_tema' AND contype='c' AND convalidated;
 IF definition IS NULL THEN RAISE EXCEPTION 'Restriccion anterior no reconocida'; END IF;
 IF marker='DI_BETA26_TEMAS_V1' AND position('AZUL_MARINO' in definition)>0 THEN
  RAISE NOTICE 'Migracion 026 ya aplicada; se conservan todas las preferencias actuales';
  RETURN;
 END IF;
 IF position('AZUL_MARINO' in definition)>0 OR position('CLARO' in definition)=0 OR position('OSCURO' in definition)=0 OR position('AUTOMATICO' in definition)=0 THEN
  RAISE EXCEPTION 'Restriccion no corresponde a la version anterior; no se modifica';
 END IF;
 ALTER TABLE seguridad.cuenta_personal DROP CONSTRAINT ck_cuenta_tema;
 ALTER TABLE seguridad.cuenta_personal ADD CONSTRAINT ck_cuenta_tema
  CHECK (tema_preferido IN ('CLARO','OSCURO','AZUL_MARINO','AUTOMATICO'));
 UPDATE seguridad.cuenta_personal SET tema_preferido='AZUL_MARINO' WHERE tema_preferido='OSCURO';
 GET DIAGNOSTICS migrated = ROW_COUNT;
 COMMENT ON CONSTRAINT ck_cuenta_tema ON seguridad.cuenta_personal IS 'DI_BETA26_TEMAS_V1';
 COMMENT ON COLUMN seguridad.cuenta_personal.tema_preferido IS 'CLARO, OSCURO (negro neutro), AZUL_MARINO, AUTOMATICO (claro/oscuro del sistema)';
 RAISE NOTICE 'Preferencias oscuras anteriores conservadas como azul marino: %',migrated;
END $$;
SELECT tema_preferido, count(*) AS cuentas FROM seguridad.cuenta_personal GROUP BY tema_preferido ORDER BY tema_preferido;
COMMIT;
