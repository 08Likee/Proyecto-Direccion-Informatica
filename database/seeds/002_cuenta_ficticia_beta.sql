-- Opcional, solo para la prueba local de CU03. No es un flujo de alta/activación institucional.
-- Ejecutar como administrador en base aislada. No utilizar credenciales reales.
\set ON_ERROR_STOP on
\prompt 'Hash scrypt-v1 generado para la cuenta ficticia: ' hash_beta
BEGIN ISOLATION LEVEL READ COMMITTED;
DO $$ BEGIN
 IF current_database() <> 'direccion_informatica_pruebas' THEN RAISE EXCEPTION 'Solo pruebas aisladas'; END IF;
 IF EXISTS(SELECT 1 FROM seguridad.cuenta_personal WHERE identificador_personal='TEST-CU03-BETA' OR correo_institucional='cu03-beta@example.invalid') THEN RAISE EXCEPTION 'Cuenta ficticia ya existe; no sobrescribir'; END IF;
END $$;
CREATE TEMP TABLE beta_hash(hash text CHECK(hash ~ '^scrypt-v1\$[0-9a-f]{32}\$[0-9a-f]{64}$')) ON COMMIT DROP;
INSERT INTO beta_hash VALUES (:'hash_beta');
INSERT INTO seguridad.cuenta_personal(nombre_completo,nombre_visible,correo_institucional,identificador_personal,estado_cuenta,idioma_preferido,tema_preferido,fecha_creacion) VALUES('Persona Ficticia','Persona Ficticia','cu03-beta@example.invalid','TEST-CU03-BETA','PENDIENTE_ACTIVACION','es','CLARO',clock_timestamp());
UPDATE seguridad.cuenta_personal SET hash_contrasena=(SELECT hash FROM beta_hash),estado_cuenta='ACTIVA',correo_verificado_en=clock_timestamp() WHERE identificador_personal='TEST-CU03-BETA';
-- No se otorga ningún permiso institucional ni se crea otro Director. Se prueba solo el acceso personal.
COMMIT;
\unset hash_beta
