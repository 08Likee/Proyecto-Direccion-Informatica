-- DIRECCION INFORMATICA / UAGRM
-- v0.7: candidato integrado M01-M05, revisado estaticamente; NO liberacion de produccion.
-- Codigos de dominio M01-M05 sujetos a cierre de contrato fisico y pruebas reales.
-- No ejecutado en PostgreSQL. Usar primero el instalador aislado de pruebas v0.7.
-- Fuente: Mapeo_Relacional_M01_M02_M03_M04_M05_Convenciones_v062.xlsx
-- PostgreSQL 16; ejecutar exclusivamente mediante psql, conectado a postgres.
-- No ejecutar sobre datos reales. Requiere revision de reglas de negocio pendientes.
-- Sin DROP ni contrasenas. Si existe la base o alguno de los roles nuevos, aborta.
\set ON_ERROR_STOP on
\encoding UTF8
\echo '00 - Comprobaciones previas'
DO $$
BEGIN
    IF current_database() <> 'postgres' THEN
        RAISE EXCEPTION 'Conectarse a la base postgres para iniciar';
    END IF;
    IF current_setting('server_version_num')::integer < 160000 THEN
        RAISE EXCEPTION 'Se requiere PostgreSQL 16 o posterior compatible';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = current_user AND rolsuper) THEN
        RAISE EXCEPTION 'Se requiere una cuenta administrativa para el bootstrap';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_database WHERE datname = 'direccion_informatica') THEN
        RAISE EXCEPTION 'La base direccion_informatica ya existe; no se modifica';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname IN ('di_propietario','di_migraciones','di_aplicacion')) THEN
        RAISE EXCEPTION 'Existe al menos un rol di_* reservado; revisar antes de continuar';
    END IF;
END;
$$;

-- 01 - Roles tecnicos candidatos (grupo sin LOGIN, no credenciales).
BEGIN;
CREATE ROLE di_propietario NOLOGIN;
CREATE ROLE di_migraciones NOLOGIN NOINHERIT;
CREATE ROLE di_aplicacion NOLOGIN;
GRANT di_propietario TO di_migraciones WITH INHERIT FALSE, SET TRUE;
COMMIT;

-- 02 - CREATE DATABASE no admite transaccion explicita.
-- Se hereda locale de template0 (en la instalacion inspeccionada: libc / Spanish_Bolivia.1252).
-- Decision provisional: validar ordenamiento y portabilidad antes de liberar.
-- La configuracion regional se hereda; no se modifica la configuracion de otras bases.
CREATE DATABASE direccion_informatica
    WITH OWNER di_propietario
    TEMPLATE template0
    ENCODING 'UTF8';
\connect direccion_informatica
\encoding UTF8
BEGIN ISOLATION LEVEL READ COMMITTED;
SET ROLE di_propietario;
-- Los objetos futuros tampoco deben conceder ejecucion de funciones a PUBLIC.
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
SET LOCAL search_path TO pg_catalog;
SET LOCAL timezone TO 'UTC';
ALTER DATABASE direccion_informatica SET timezone TO 'UTC';
REVOKE ALL ON DATABASE direccion_informatica FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT CONNECT ON DATABASE direccion_informatica TO di_migraciones, di_aplicacion;
-- Sin permisos de escritura para di_aplicacion hasta cerrar la matriz de autorizacion.
-- 03 - Esquemas funcionales

CREATE SCHEMA seguridad AUTHORIZATION di_propietario;
CREATE SCHEMA administrativo AUTHORIZATION di_propietario;
CREATE SCHEMA academico AUTHORIZATION di_propietario;
CREATE SCHEMA transversal AUTHORIZATION di_propietario;
CREATE SCHEMA asistencia AUTHORIZATION di_propietario;

-- M01 / SEGURIDAD

-- Tabla logica 01. cuenta_personal
CREATE TABLE seguridad.cuenta_personal (
    id_cuenta BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    nombre_completo TEXT NOT NULL,
    nombre_visible TEXT NOT NULL,
    correo_institucional VARCHAR(254) NOT NULL,
    correo_pendiente_verificacion VARCHAR(254),
    identificador_personal TEXT NOT NULL,
    hash_contrasena TEXT,
    estado_cuenta VARCHAR(20) NOT NULL,
    correo_verificado_en TIMESTAMPTZ,
    referencia_fotografia TEXT,
    idioma_preferido VARCHAR(5) NOT NULL,
    tema_preferido VARCHAR(12) NOT NULL,
    fecha_creacion TIMESTAMPTZ NOT NULL,
    fecha_bienvenida_atendida TIMESTAMPTZ,
    CONSTRAINT pk_cuenta_personal PRIMARY KEY (id_cuenta),
    CONSTRAINT uq_cuenta_personal_correo_institucional UNIQUE (correo_institucional),
    CONSTRAINT uq_cuenta_personal_identificador_personal UNIQUE (identificador_personal),
    CONSTRAINT ck_cuenta_personal_correo_vigente_pendiente CHECK (correo_pendiente_verificacion IS NULL OR lower(btrim(correo_institucional)) <> lower(btrim(correo_pendiente_verificacion))),
    CONSTRAINT ck_cuenta_personal_nombre_completo CHECK (btrim(nombre_completo) <> ''),
    CONSTRAINT ck_cuenta_personal_nombre_visible CHECK (btrim(nombre_visible) <> ''),
    CONSTRAINT ck_cuenta_personal_correo_institucional CHECK (btrim(correo_institucional) <> ''),
    CONSTRAINT ck_cuenta_personal_identificador_personal CHECK (btrim(identificador_personal) <> ''),
    CONSTRAINT ck_cuenta_personal_correo_pendiente CHECK (correo_pendiente_verificacion IS NULL OR btrim(correo_pendiente_verificacion) <> ''),
    CONSTRAINT ck_cuenta_personal_idioma CHECK (idioma_preferido IN ('es', 'en'))
);
COMMENT ON TABLE seguridad.cuenta_personal IS 'Cuenta personal única, identificador personal y correo normalizados; unicidad cruzada vigente/pendiente serializada; no credenciales en claro. Desactivación conserva historia; bienvenida no certifica.';
COMMENT ON COLUMN seguridad.cuenta_personal.id_cuenta IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.nombre_completo IS 'Registro institucional; no editable | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.nombre_visible IS 'Editable por el titular | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.correo_institucional IS 'Único; correo vigente de acceso | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.correo_pendiente_verificacion IS 'Nullable; nuevo correo pendiente | Nulabilidad logica: Sí — mientras no exista cambio pendiente';
COMMENT ON COLUMN seguridad.cuenta_personal.identificador_personal IS 'Único; preservar ceros y complementos | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.hash_contrasena IS 'Hash; puede ser NULL antes de activación | Nulabilidad logica: Sí — solo antes de activación; obligatoria con acceso por contraseña';
COMMENT ON COLUMN seguridad.cuenta_personal.estado_cuenta IS 'Catálogo controlado por definir | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.correo_verificado_en IS 'Nullable hasta verificar el correo vigente | Nulabilidad logica: Sí — hasta verificar correo vigente';
COMMENT ON COLUMN seguridad.cuenta_personal.referencia_fotografia IS 'Referencia al archivo, no binario | Nulabilidad logica: Sí';
COMMENT ON COLUMN seguridad.cuenta_personal.idioma_preferido IS 'Valores iniciales es/en | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.tema_preferido IS 'Valores iniciales claro/oscuro/automático | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.fecha_creacion IS 'Fecha de alta | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.cuenta_personal.fecha_bienvenida_atendida IS 'Inicio u omisión de bienvenida, no certificación. | Nulabilidad logica: Sí';

-- Tabla logica 02. rol
CREATE TABLE seguridad.rol (
    id_rol BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    codigo_rol VARCHAR(50) NOT NULL,
    nombre VARCHAR(100) NOT NULL,
    descripcion TEXT,
    tipo_rol VARCHAR(20) NOT NULL,
    es_protegido BOOLEAN NOT NULL,
    estado_rol VARCHAR(20) NOT NULL,
    CONSTRAINT pk_rol PRIMARY KEY (id_rol),
    CONSTRAINT uq_rol_codigo_rol UNIQUE (codigo_rol)
);
COMMENT ON TABLE seguridad.rol IS 'Código único, rol protegido del Director; catálogo técnico, sin eliminar asignaciones históricas.';
COMMENT ON COLUMN seguridad.rol.id_rol IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.rol.codigo_rol IS 'Único | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.rol.nombre IS 'Unicidad normalizada propuesta | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.rol.descripcion IS 'Descripción del rol | Nulabilidad logica: Sí';
COMMENT ON COLUMN seguridad.rol.tipo_rol IS 'Predefinido/configurable; catálogo por definir | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.rol.es_protegido IS 'Identifica rol protegido | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.rol.estado_rol IS 'Catálogo controlado por definir | Nulabilidad logica: No';

-- Tabla logica 03. modulo
CREATE TABLE seguridad.modulo (
    id_modulo BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    codigo_modulo VARCHAR(30) NOT NULL,
    nombre VARCHAR(120) NOT NULL,
    descripcion TEXT,
    CONSTRAINT pk_modulo PRIMARY KEY (id_modulo),
    CONSTRAINT uq_modulo_codigo_modulo UNIQUE (codigo_modulo)
);
COMMENT ON TABLE seguridad.modulo IS 'Código de módulo único; catálogo técnico.';
COMMENT ON COLUMN seguridad.modulo.id_modulo IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.modulo.codigo_modulo IS 'Único | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.modulo.nombre IS 'Nombre | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.modulo.descripcion IS 'Descripción | Nulabilidad logica: Sí';

-- Tabla logica 04. funcionalidad
CREATE TABLE seguridad.funcionalidad (
    id_funcionalidad BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    codigo_funcionalidad VARCHAR(60) NOT NULL,
    nombre VARCHAR(120) NOT NULL,
    descripcion TEXT,
    id_modulo BIGINT NOT NULL,
    CONSTRAINT pk_funcionalidad PRIMARY KEY (id_funcionalidad),
    CONSTRAINT uq_funcionalidad_codigo_funcionalidad UNIQUE (codigo_funcionalidad)
);
COMMENT ON TABLE seguridad.funcionalidad IS 'Código de funcionalidad único, pertenece a módulo.';
COMMENT ON COLUMN seguridad.funcionalidad.id_funcionalidad IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.funcionalidad.codigo_funcionalidad IS 'Único | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.funcionalidad.nombre IS 'Nombre | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.funcionalidad.descripcion IS 'Descripción | Nulabilidad logica: Sí';
COMMENT ON COLUMN seguridad.funcionalidad.id_modulo IS 'FK obligatoria | Nulabilidad logica: No';

-- Tabla logica 05. permiso
CREATE TABLE seguridad.permiso (
    id_permiso BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    codigo_permiso VARCHAR(60) NOT NULL,
    nombre VARCHAR(120) NOT NULL,
    operacion VARCHAR(30) NOT NULL,
    descripcion TEXT,
    reservado_director BOOLEAN NOT NULL,
    disponible BOOLEAN NOT NULL,
    id_funcionalidad BIGINT NOT NULL,
    CONSTRAINT pk_permiso PRIMARY KEY (id_permiso),
    CONSTRAINT uq_permiso_codigo_permiso UNIQUE (codigo_permiso)
);
COMMENT ON TABLE seguridad.permiso IS 'Código de permiso único; alcance y operación controlados por software; confirmar clave de negocio.';
COMMENT ON COLUMN seguridad.permiso.id_permiso IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.permiso.codigo_permiso IS 'Único | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.permiso.nombre IS 'Nombre del permiso | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.permiso.operacion IS 'Operación autorizable | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.permiso.descripcion IS 'Descripción | Nulabilidad logica: Sí';
COMMENT ON COLUMN seguridad.permiso.reservado_director IS 'Indica atribución reservada | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.permiso.disponible IS 'Disponibilidad del permiso | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.permiso.id_funcionalidad IS 'FK obligatoria | Nulabilidad logica: No';

-- Tabla logica 06. rol_permiso
CREATE TABLE seguridad.rol_permiso (
    id_rol BIGINT NOT NULL,
    id_permiso BIGINT NOT NULL,
    CONSTRAINT pk_rol_permiso PRIMARY KEY (id_rol, id_permiso)
);
COMMENT ON TABLE seguridad.rol_permiso IS 'PK compuesta; una asociación por rol y permiso.';
COMMENT ON COLUMN seguridad.rol_permiso.id_rol IS 'PK compuesta + FK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.rol_permiso.id_permiso IS 'PK compuesta + FK | Nulabilidad logica: No';

-- Tabla logica 07. asignacion_rol
CREATE TABLE seguridad.asignacion_rol (
    id_asignacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_inicio TIMESTAMPTZ NOT NULL,
    fecha_fin TIMESTAMPTZ,
    id_cuenta BIGINT NOT NULL,
    id_rol BIGINT NOT NULL,
    CONSTRAINT pk_asignacion_rol PRIMARY KEY (id_asignacion),
    CONSTRAINT ck_asignacion_rol_fecha_fin CHECK (fecha_fin > fecha_inicio)
);
COMMENT ON TABLE seguridad.asignacion_rol IS 'Intervalos de asignación válidos; exclusividad Director vigente; impedir solapamientos incompatibles.';
COMMENT ON COLUMN seguridad.asignacion_rol.id_asignacion IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.asignacion_rol.fecha_inicio IS 'Inicio de vigencia | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.asignacion_rol.fecha_fin IS 'Nullable mientras siga vigente | Nulabilidad logica: Sí — asignación vigente';
COMMENT ON COLUMN seguridad.asignacion_rol.id_cuenta IS 'FK obligatoria | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.asignacion_rol.id_rol IS 'FK obligatoria | Nulabilidad logica: No';

-- Tabla logica 08. transferencia_titularidad
CREATE TABLE seguridad.transferencia_titularidad (
    id_transferencia BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_solicitud TIMESTAMPTZ NOT NULL,
    fecha_cierre TIMESTAMPTZ,
    estado_transferencia VARCHAR(20) NOT NULL,
    motivo_cancelacion TEXT,
    tipo_transferencia VARCHAR(20) NOT NULL,
    motivo_recuperacion TEXT,
    referencia_operador_tecnico TEXT,
    referencia_autorizacion_extraordinaria TEXT,
    id_cuenta_nuevo_titular BIGINT NOT NULL,
    id_asignacion_saliente BIGINT NOT NULL,
    id_asignacion_entrante BIGINT,
    CONSTRAINT pk_transferencia_titularidad PRIMARY KEY (id_transferencia),
    CONSTRAINT uq_transferencia_titularidad_id_asignacion_entrante UNIQUE (id_asignacion_entrante),
    CONSTRAINT ck_transferencia_titularidad_fecha_cierre CHECK (fecha_cierre >= fecha_solicitud),
    CONSTRAINT ck_transferencia_titularidad_asignaciones_distintas CHECK (id_asignacion_entrante IS NULL OR id_asignacion_entrante <> id_asignacion_saliente)
);
COMMENT ON TABLE seguridad.transferencia_titularidad IS 'Ordinaria requiere aceptación real; extraordinaria requiere motivo, operador autenticado y autorización verificable. Cierre y asignaciones coordinados, revocación efectiva; no simular aceptación ni registrar secretos.';
COMMENT ON COLUMN seguridad.transferencia_titularidad.id_transferencia IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.transferencia_titularidad.fecha_solicitud IS 'Fecha de solicitud | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.transferencia_titularidad.fecha_cierre IS 'Nullable mientras esté pendiente | Nulabilidad logica: Sí — mientras pendiente';
COMMENT ON COLUMN seguridad.transferencia_titularidad.estado_transferencia IS 'Pendiente/aceptada/rechazada/cancelada; validar catálogo | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.transferencia_titularidad.motivo_cancelacion IS 'Nullable salvo cancelación | Nulabilidad logica: Sí — exigible al cancelar según estado';
COMMENT ON COLUMN seguridad.transferencia_titularidad.tipo_transferencia IS 'Distingue ordinaria y extraordinaria. | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.transferencia_titularidad.motivo_recuperacion IS 'Motivo real de recuperación extraordinaria. | Nulabilidad logica: Sí — solo extraordinaria; obligatorio al ejecutarla';
COMMENT ON COLUMN seguridad.transferencia_titularidad.referencia_operador_tecnico IS 'Identidad técnica autenticada y verificable. | Nulabilidad logica: Sí — solo extraordinaria; obligatorio al ejecutarla';
COMMENT ON COLUMN seguridad.transferencia_titularidad.referencia_autorizacion_extraordinaria IS 'Referencia resoluble a autorización institucional, conservar evidencia. | Nulabilidad logica: Sí — solo extraordinaria; obligatorio al ejecutarla';
COMMENT ON COLUMN seguridad.transferencia_titularidad.id_cuenta_nuevo_titular IS 'FK obligatoria | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.transferencia_titularidad.id_asignacion_saliente IS 'FK obligatoria | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.transferencia_titularidad.id_asignacion_entrante IS 'FK nullable; único cuando exista | Nulabilidad logica: Sí — hasta transferencia ejecutada';

-- Tabla logica 09. token_seguridad
CREATE TABLE seguridad.token_seguridad (
    id_token BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    tipo_token VARCHAR(30) NOT NULL,
    correo_destino VARCHAR(254),
    hash_token TEXT NOT NULL,
    fecha_creacion TIMESTAMPTZ NOT NULL,
    fecha_expiracion TIMESTAMPTZ NOT NULL,
    fecha_consumo TIMESTAMPTZ,
    fecha_revocacion TIMESTAMPTZ,
    id_cuenta BIGINT NOT NULL,
    CONSTRAINT pk_token_seguridad PRIMARY KEY (id_token),
    CONSTRAINT uq_token_seguridad_hash_token UNIQUE (hash_token),
    CONSTRAINT ck_token_seguridad_fecha_expiracion CHECK (fecha_expiracion > fecha_creacion),
    CONSTRAINT ck_token_seguridad_fecha_consumo CHECK (fecha_consumo >= fecha_creacion),
    CONSTRAINT ck_token_seguridad_fecha_revocacion CHECK (fecha_revocacion >= fecha_creacion),
    CONSTRAINT ck_token_seguridad_consumo_expiracion CHECK (fecha_consumo IS NULL OR fecha_consumo < fecha_expiracion),
    CONSTRAINT ck_token_seguridad_consumo_revocacion CHECK (fecha_consumo IS NULL OR fecha_revocacion IS NULL)
);
COMMENT ON TABLE seguridad.token_seguridad IS 'Token hash único; expiración, consumo y revocación coherentes; no reuso indebido.';
COMMENT ON COLUMN seguridad.token_seguridad.id_token IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.token_seguridad.tipo_token IS 'Tipo de prueba/token | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.token_seguridad.correo_destino IS 'Correo al que se emitió, cuando corresponda | Nulabilidad logica: Sí — cuando tipo de token no lo requiere';
COMMENT ON COLUMN seguridad.token_seguridad.hash_token IS 'Único; nunca almacenar token en claro | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.token_seguridad.fecha_creacion IS 'Creación | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.token_seguridad.fecha_expiracion IS 'Vencimiento | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.token_seguridad.fecha_consumo IS 'Nullable hasta consumo | Nulabilidad logica: Sí — hasta consumo';
COMMENT ON COLUMN seguridad.token_seguridad.fecha_revocacion IS 'Nullable hasta revocación | Nulabilidad logica: Sí — hasta revocación';
COMMENT ON COLUMN seguridad.token_seguridad.id_cuenta IS 'FK obligatoria | Nulabilidad logica: No';

-- Tabla logica 10. sesion_usuario
CREATE TABLE seguridad.sesion_usuario (
    id_sesion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    hash_identificador_sesion TEXT NOT NULL,
    fecha_inicio TIMESTAMPTZ NOT NULL,
    fecha_expiracion TIMESTAMPTZ NOT NULL,
    fecha_revocacion TIMESTAMPTZ,
    motivo_revocacion TEXT,
    fecha_cierre TIMESTAMPTZ,
    id_cuenta BIGINT NOT NULL,
    CONSTRAINT pk_sesion_usuario PRIMARY KEY (id_sesion),
    CONSTRAINT uq_sesion_usuario_hash_identificador_sesion UNIQUE (hash_identificador_sesion),
    CONSTRAINT ck_sesion_usuario_fecha_expiracion CHECK (fecha_expiracion > fecha_inicio),
    CONSTRAINT ck_sesion_usuario_fecha_cierre CHECK (fecha_cierre >= fecha_inicio),
    CONSTRAINT ck_sesion_usuario_fecha_revocacion CHECK (fecha_revocacion >= fecha_inicio)
);
COMMENT ON TABLE seguridad.sesion_usuario IS 'Sesiones independientes por cuenta y pestaña; revocación individual y global por cuenta; validar permisos vigentes. Estrategia de credenciales renovables pendiente.';
COMMENT ON COLUMN seguridad.sesion_usuario.id_sesion IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.sesion_usuario.hash_identificador_sesion IS 'Único; hash del identificador | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.sesion_usuario.fecha_inicio IS 'Inicio | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.sesion_usuario.fecha_expiracion IS 'Vencimiento | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.sesion_usuario.fecha_revocacion IS 'Nullable hasta revocación | Nulabilidad logica: Sí — hasta revocación';
COMMENT ON COLUMN seguridad.sesion_usuario.motivo_revocacion IS 'Nullable salvo revocación | Nulabilidad logica: Sí — según revocación';
COMMENT ON COLUMN seguridad.sesion_usuario.fecha_cierre IS 'Nullable hasta cierre | Nulabilidad logica: Sí — hasta cierre';
COMMENT ON COLUMN seguridad.sesion_usuario.id_cuenta IS 'FK obligatoria | Nulabilidad logica: No';

-- Tabla logica 11. auditoria
CREATE TABLE seguridad.auditoria (
    id_auditoria BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    accion VARCHAR(100) NOT NULL,
    tipo_recurso VARCHAR(50),
    id_recurso TEXT,
    resultado VARCHAR(20) NOT NULL,
    canal VARCHAR(20) NOT NULL,
    fecha_hora TIMESTAMPTZ NOT NULL,
    motivo TEXT,
    datos_anteriores JSONB,
    datos_nuevos JSONB,
    id_correlacion UUID,
    id_cuenta_actor BIGINT,
    id_funcionalidad BIGINT NOT NULL,
    CONSTRAINT pk_auditoria PRIMARY KEY (id_auditoria),
    CONSTRAINT ck_auditoria_tipo_recurso_par CHECK ((tipo_recurso IS NULL) = (id_recurso IS NULL))
);
COMMENT ON TABLE seguridad.auditoria IS 'Auditoría conserva hechos y correlación; no credenciales; errores posteriores documentados sin modificar decisión. Referencia técnica verificable en recuperación extraordinaria.';
COMMENT ON COLUMN seguridad.auditoria.id_auditoria IS 'PK | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.auditoria.accion IS 'Acción registrada | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.auditoria.tipo_recurso IS 'Tipo de recurso | Nulabilidad logica: Sí — sin recurso aplicable';
COMMENT ON COLUMN seguridad.auditoria.id_recurso IS 'Identificador polimórfico; no FK convencional | Nulabilidad logica: Sí — sin recurso aplicable; coherente con tipoRecurso';
COMMENT ON COLUMN seguridad.auditoria.resultado IS 'Resultado | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.auditoria.canal IS 'Origen/canal de operación | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.auditoria.fecha_hora IS 'Instante del evento | Nulabilidad logica: No';
COMMENT ON COLUMN seguridad.auditoria.motivo IS 'Motivo cuando corresponda | Nulabilidad logica: Sí — obligatorio en actuación que lo requiere';
COMMENT ON COLUMN seguridad.auditoria.datos_anteriores IS 'Estado previo, sin secretos | Nulabilidad logica: Sí — según actuación';
COMMENT ON COLUMN seguridad.auditoria.datos_nuevos IS 'Estado resultante, sin secretos | Nulabilidad logica: Sí — según actuación';
COMMENT ON COLUMN seguridad.auditoria.id_correlacion IS 'Correlación de operaciones, especialmente IA | Nulabilidad logica: Sí — si no corresponde correlacionar';
COMMENT ON COLUMN seguridad.auditoria.id_cuenta_actor IS 'FK nullable | Nulabilidad logica: Sí — actuación técnica/sistema sin cuenta; evidencia verificable';
COMMENT ON COLUMN seguridad.auditoria.id_funcionalidad IS 'FK a funcionalidad | Nulabilidad logica: No';


-- M02 / ADMINISTRATIVO

-- Tabla logica 12. correspondencia
CREATE TABLE administrativo.correspondencia (
    id_correspondencia BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    sentido VARCHAR(10) NOT NULL,
    tipo_correspondencia VARCHAR(50) NOT NULL,
    numero_referencia VARCHAR(100),
    asunto TEXT NOT NULL,
    fecha_correspondencia DATE NOT NULL,
    remitente TEXT NOT NULL,
    destinatario TEXT NOT NULL,
    modalidad VARCHAR(30),
    requiere_respuesta BOOLEAN NOT NULL,
    CONSTRAINT pk_correspondencia PRIMARY KEY (id_correspondencia)
);
COMMENT ON TABLE administrativo.correspondencia IS 'Situación pendiente de respuesta derivada de requiereRespuesta y actuaciones válidas; reiteración no cierra respuesta; identidad documental según fuentes.';
COMMENT ON COLUMN administrativo.correspondencia.id_correspondencia IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia.sentido IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia.tipo_correspondencia IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia.numero_referencia IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — cuando no consta';
COMMENT ON COLUMN administrativo.correspondencia.asunto IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia.fecha_correspondencia IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia.remitente IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia.destinatario IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia.modalidad IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — cuando no aplica';
COMMENT ON COLUMN administrativo.correspondencia.requiere_respuesta IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 13. archivo_documental
CREATE TABLE administrativo.archivo_documental (
    id_archivo BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    nombre_original TEXT NOT NULL,
    tipo_soporte VARCHAR(20) NOT NULL,
    referencia_documento TEXT,
    referencia_almacenamiento TEXT,
    tipo_contenido VARCHAR(100),
    tamano_bytes BIGINT,
    hash_contenido VARCHAR(128),
    procedencia_archivo VARCHAR(30) NOT NULL,
    fecha_registro_archivo TIMESTAMPTZ NOT NULL,
    CONSTRAINT pk_archivo_documental PRIMARY KEY (id_archivo),
    CONSTRAINT ck_archivo_documental_tamano_bytes CHECK (tamano_bytes >= 0)
);
COMMENT ON TABLE administrativo.archivo_documental IS 'Identidad de contenido inmutable. Soporte físico puede carecer de metadatos digitales; alta válida coordinada con almacenamiento; fechaRegistroArchivo no equivale a fecha de emisión. Autorización contextual.';
COMMENT ON COLUMN administrativo.archivo_documental.id_archivo IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.archivo_documental.nombre_original IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.archivo_documental.tipo_soporte IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.archivo_documental.referencia_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — según soporte; referencia física exigible sin copia digital';
COMMENT ON COLUMN administrativo.archivo_documental.referencia_almacenamiento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no hay copia digital';
COMMENT ON COLUMN administrativo.archivo_documental.tipo_contenido IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no hay copia digital';
COMMENT ON COLUMN administrativo.archivo_documental.tamano_bytes IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no hay copia digital';
COMMENT ON COLUMN administrativo.archivo_documental.hash_contenido IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no hay copia digital';
COMMENT ON COLUMN administrativo.archivo_documental.procedencia_archivo IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.archivo_documental.fecha_registro_archivo IS 'Instante de incorporación válida; no fecha de emisión. | Nulabilidad logica: No en nuevas incorporaciones; histórico sin instante verificable no se inventa';

-- Tabla logica 14. correspondencia_archivo
CREATE TABLE administrativo.correspondencia_archivo (
    id_correspondencia BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    CONSTRAINT pk_correspondencia_archivo PRIMARY KEY (id_correspondencia, id_archivo)
);
COMMENT ON TABLE administrativo.correspondencia_archivo IS 'Asociación única por correspondencia y archivo; función principal controlada.';
COMMENT ON COLUMN administrativo.correspondencia_archivo.id_correspondencia IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.correspondencia_archivo.funcion_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 15. actuacion_correspondencia
CREATE TABLE administrativo.actuacion_correspondencia (
    id_actuacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    tipo_actuacion VARCHAR(30) NOT NULL,
    fecha_actuacion DATE NOT NULL,
    observacion TEXT,
    id_correspondencia BIGINT NOT NULL,
    id_correspondencia_relacionada BIGINT,
    CONSTRAINT pk_actuacion_correspondencia PRIMARY KEY (id_actuacion),
    CONSTRAINT ck_actuacion_correspondencia_sin_autorreferencia CHECK (id_correspondencia_relacionada IS NULL OR id_correspondencia <> id_correspondencia_relacionada)
);
COMMENT ON TABLE administrativo.actuacion_correspondencia IS 'Actuaciones compatibles con comunicación principal y relacionada; sin autorreferencia ni ciclos indebidos; respuesta y reiteración diferenciadas.';
COMMENT ON COLUMN administrativo.actuacion_correspondencia.id_actuacion IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actuacion_correspondencia.tipo_actuacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actuacion_correspondencia.fecha_actuacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actuacion_correspondencia.observacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — según actuación';
COMMENT ON COLUMN administrativo.actuacion_correspondencia.id_correspondencia IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actuacion_correspondencia.id_correspondencia_relacionada IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: Sí — según tipo de actuación';

-- Tabla logica 16. solicitud_estudiantil
CREATE TABLE administrativo.solicitud_estudiantil (
    id_solicitud_estudiantil BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    tipo_solicitud VARCHAR(60) NOT NULL,
    nombre_estudiante_documentado TEXT NOT NULL,
    fecha_recepcion DATE NOT NULL,
    modalidad_academica VARCHAR(30) NOT NULL,
    id_cuenta_registradora BIGINT,
    id_periodo_academico BIGINT NOT NULL,
    registro_universitario VARCHAR(50) NOT NULL,
    CONSTRAINT pk_solicitud_estudiantil PRIMARY KEY (id_solicitud_estudiantil),
    CONSTRAINT ck_solicitud_estudiantil_modalidad CHECK (modalidad_academica IN ('PRESENCIAL', 'VIRTUAL'))
);
COMMENT ON TABLE administrativo.solicitud_estudiantil IS 'Tipo determina categoría; registro universitario y periodo verificados; nombre documentado obligatorio en nuevas solicitudes; modalidad individual presencial o virtual; registrador original. SA-04: tras resolver proteger identidad, tipo, periodo, modalidad y respaldos sustantivos.';
COMMENT ON COLUMN administrativo.solicitud_estudiantil.id_solicitud_estudiantil IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_estudiantil.tipo_solicitud IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_estudiantil.nombre_estudiante_documentado IS 'Nombre que consta en el antecedente; no se actualiza por cambio posterior. | Nulabilidad logica: No — en nuevas solicitudes; excepción histórica solo con evidencia y revisión';
COMMENT ON COLUMN administrativo.solicitud_estudiantil.fecha_recepcion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_estudiantil.modalidad_academica IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_estudiantil.id_cuenta_registradora IS 'Cuenta que registró el antecedente; no equivale a responsable reasignable. | Nulabilidad logica: Sí — solo histórico admitido sin registrador identificable';
COMMENT ON COLUMN administrativo.solicitud_estudiantil.id_periodo_academico IS 'Periodo institucional identificado. | Nulabilidad logica: No en confirmados; antecedente ambiguo queda en revisión';
COMMENT ON COLUMN administrativo.solicitud_estudiantil.registro_universitario IS 'Identidad compartida del estudiante. | Nulabilidad logica: No';

-- Tabla logica 17. decision_solicitud_estudiantil
CREATE TABLE administrativo.decision_solicitud_estudiantil (
    id_solicitud_estudiantil BIGINT NOT NULL,
    resultado_decision VARCHAR(20) NOT NULL,
    fecha_decision DATE NOT NULL,
    fundamento_decision TEXT,
    id_cuenta_decisor BIGINT NOT NULL,
    CONSTRAINT pk_decision_solicitud_estudiantil PRIMARY KEY (id_solicitud_estudiantil)
);
COMMENT ON TABLE administrativo.decision_solicitud_estudiantil IS 'Una decisión definitiva por solicitud; pendiente derivado de ausencia; autoridad Director; error posterior documentado sin sobrescribir. SA-04: decisión y contexto resuelto permanecen inmutables; error documentado mediante actuación excepcional, sin simular resolución.';
COMMENT ON COLUMN administrativo.decision_solicitud_estudiantil.id_solicitud_estudiantil IS 'Marca original: PK compartida / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_solicitud_estudiantil.resultado_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_solicitud_estudiantil.fecha_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_solicitud_estudiantil.fundamento_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — salvo rechazo u otro supuesto que exige fundamento';
COMMENT ON COLUMN administrativo.decision_solicitud_estudiantil.id_cuenta_decisor IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 18. solicitud_estudiantil_archivo
CREATE TABLE administrativo.solicitud_estudiantil_archivo (
    id_solicitud_estudiantil BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    es_sustento_decision BOOLEAN NOT NULL,
    CONSTRAINT pk_solicitud_estudiantil_archivo PRIMARY KEY (id_solicitud_estudiantil, id_archivo)
);
COMMENT ON TABLE administrativo.solicitud_estudiantil_archivo IS 'Preservar archivo exacto de sustento de decisión; función y esSustentoDecision.';
COMMENT ON COLUMN administrativo.solicitud_estudiantil_archivo.id_solicitud_estudiantil IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_estudiantil_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_estudiantil_archivo.funcion_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_estudiantil_archivo.es_sustento_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 19. poa
CREATE TABLE administrativo.poa (
    id_poa BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    gestion SMALLINT NOT NULL,
    codigo_referencia VARCHAR(100),
    id_cuenta_director_responsable BIGINT,
    id_archivo_fuente BIGINT NOT NULL,
    CONSTRAINT pk_poa PRIMARY KEY (id_poa),
    CONSTRAINT uq_poa_gestion UNIQUE (gestion),
    CONSTRAINT ck_poa_gestion CHECK (gestion > 0)
);
COMMENT ON TABLE administrativo.poa IS 'Gestión única según alcance, fuente y responsable histórico; no actualizar por cambio de titularidad.';
COMMENT ON COLUMN administrativo.poa.id_poa IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.poa.gestion IS 'Marca original: UQ; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.poa.codigo_referencia IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no consta';
COMMENT ON COLUMN administrativo.poa.id_cuenta_director_responsable IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: Condicional — histórico sin responsable verificable, pendiente de política institucional';
COMMENT ON COLUMN administrativo.poa.id_archivo_fuente IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 20. actividad_poa
CREATE TABLE administrativo.actividad_poa (
    id_actividad_poa BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    identificacion_actividad VARCHAR(100) NOT NULL,
    descripcion TEXT NOT NULL,
    fecha_inicio_prevista DATE NOT NULL,
    fecha_fin_prevista DATE NOT NULL,
    estado_inicial VARCHAR(20) NOT NULL,
    responsable_externo_referencia TEXT,
    id_poa BIGINT NOT NULL,
    id_cuenta_responsable BIGINT,
    CONSTRAINT pk_actividad_poa PRIMARY KEY (id_actividad_poa),
    CONSTRAINT ck_actividad_poa_fecha_fin_prevista CHECK (fecha_fin_prevista >= fecha_inicio_prevista),
    CONSTRAINT ck_actividad_poa_responsable_exclusivo CHECK (id_cuenta_responsable IS NULL OR responsable_externo_referencia IS NULL)
);
COMMENT ON TABLE administrativo.actividad_poa IS 'Responsable interno FK o referencia externa documentada, mutuamente excluyentes (ambos NULL si no especificado).';
COMMENT ON COLUMN administrativo.actividad_poa.id_actividad_poa IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actividad_poa.identificacion_actividad IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actividad_poa.descripcion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actividad_poa.fecha_inicio_prevista IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actividad_poa.fecha_fin_prevista IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actividad_poa.estado_inicial IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actividad_poa.responsable_externo_referencia IS 'Denominación externa documentada; excluyente con responsable interno. | Nulabilidad logica: Sí — excluyente con idCuentaResponsable';
COMMENT ON COLUMN administrativo.actividad_poa.id_poa IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.actividad_poa.id_cuenta_responsable IS 'Responsable interno identificado. | Nulabilidad logica: Sí — excluyente con responsableExternoReferencia';

-- Tabla logica 21. seguimiento_actividad_poa
CREATE TABLE administrativo.seguimiento_actividad_poa (
    id_seguimiento BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    estado_registrado VARCHAR(20) NOT NULL,
    fecha_inicio_real DATE,
    fecha_fin_real DATE,
    fecha_seguimiento TIMESTAMPTZ NOT NULL,
    id_actividad_poa BIGINT NOT NULL,
    CONSTRAINT pk_seguimiento_actividad_poa PRIMARY KEY (id_seguimiento),
    CONSTRAINT ck_seguimiento_actividad_poa_fecha_fin_real CHECK (fecha_fin_real >= fecha_inicio_real)
);
COMMENT ON TABLE administrativo.seguimiento_actividad_poa IS 'Preservar seguimientos; precedencia efectiva por regla de negocio, no por PK. Distinguir fecha del hecho de registro. SA-05: fechaSeguimiento representa instante de confirmación del seguimiento; un respaldo histórico no altera por sí solo el estado actual.';
COMMENT ON COLUMN administrativo.seguimiento_actividad_poa.id_seguimiento IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.seguimiento_actividad_poa.estado_registrado IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.seguimiento_actividad_poa.fecha_inicio_real IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no consta o aún no inicia';
COMMENT ON COLUMN administrativo.seguimiento_actividad_poa.fecha_fin_real IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no consta o aún no finaliza';
COMMENT ON COLUMN administrativo.seguimiento_actividad_poa.fecha_seguimiento IS 'Instante de seguimiento; precedencia histórica pendiente. | Nulabilidad logica: No en nuevos seguimientos; histórico sin instante verificable requiere revisión';
COMMENT ON COLUMN administrativo.seguimiento_actividad_poa.id_actividad_poa IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 22. referencia_presupuestaria_poa
CREATE TABLE administrativo.referencia_presupuestaria_poa (
    id_referencia_presupuestaria BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    concepto TEXT NOT NULL,
    importe NUMERIC(14,2) NOT NULL,
    moneda VARCHAR(3) NOT NULL,
    id_poa BIGINT NOT NULL,
    CONSTRAINT pk_referencia_presupuestaria_poa PRIMARY KEY (id_referencia_presupuestaria),
    CONSTRAINT ck_referencia_presupuestaria_poa_importe CHECK (importe >= 0),
    CONSTRAINT ck_referencia_presupuestaria_poa_importe_finito CHECK (importe NOT IN ('NaN'::numeric, 'Infinity'::numeric, '-Infinity'::numeric))
);
COMMENT ON TABLE administrativo.referencia_presupuestaria_poa IS 'Importe exacto no negativo, moneda válida; presupuesto de referencia, no ejecución financiera.';
COMMENT ON COLUMN administrativo.referencia_presupuestaria_poa.id_referencia_presupuestaria IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.referencia_presupuestaria_poa.concepto IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.referencia_presupuestaria_poa.importe IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.referencia_presupuestaria_poa.moneda IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.referencia_presupuestaria_poa.id_poa IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 23. seguimiento_actividad_archivo
CREATE TABLE administrativo.seguimiento_actividad_archivo (
    id_seguimiento BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    CONSTRAINT pk_seguimiento_actividad_archivo PRIMARY KEY (id_seguimiento, id_archivo)
);
COMMENT ON TABLE administrativo.seguimiento_actividad_archivo IS 'Asociación única por seguimiento y archivo.';
COMMENT ON COLUMN administrativo.seguimiento_actividad_archivo.id_seguimiento IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.seguimiento_actividad_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 24. registro_docente
CREATE TABLE administrativo.registro_docente (
    id_registro_docente BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    naturaleza_registro VARCHAR(20) NOT NULL,
    tipo_actuacion VARCHAR(30) NOT NULL,
    nombre_docente_documentado TEXT,
    referencia_cobertura TEXT,
    fecha_referencia DATE NOT NULL,
    modalidad_academica VARCHAR(30),
    id_periodo_academico BIGINT,
    id_profesional_referencia BIGINT,
    CONSTRAINT pk_registro_docente PRIMARY KEY (id_registro_docente)
);
COMMENT ON TABLE administrativo.registro_docente IS 'Identidad profesional y periodo cuando aplican; cobertura sin solicitante no exige persona; nombre histórico. D-30.4: el catálogo técnico naturalezaRegistro + tipoActuacion determina si requiere resolución; solicitudes individuales interinato, suplencia y año sabático requieren decisión; antecedentes de cobertura sin solicitud individual no. Se elimina requiereDecision.';
COMMENT ON COLUMN administrativo.registro_docente.id_registro_docente IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.registro_docente.naturaleza_registro IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.registro_docente.tipo_actuacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.registro_docente.nombre_docente_documentado IS 'Nombre histórico; requerido para solicitud individual nueva. | Nulabilidad logica: Sí — cobertura sin solicitante; obligatorio en solicitud individual';
COMMENT ON COLUMN administrativo.registro_docente.referencia_cobertura IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — exigible en antecedente de cobertura';
COMMENT ON COLUMN administrativo.registro_docente.fecha_referencia IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.registro_docente.modalidad_academica IS 'Modalidad contextual; AMBAS solo para alcance compartido. | Nulabilidad logica: Condicional — según naturaleza y contexto';
COMMENT ON COLUMN administrativo.registro_docente.id_periodo_academico IS 'Periodo académico verificable; obligatorio cuando aplica. | Nulabilidad logica: Condicional — según naturaleza y contexto';
COMMENT ON COLUMN administrativo.registro_docente.id_profesional_referencia IS 'Identidad profesional; ausencia válida en cobertura sin solicitante. | Nulabilidad logica: Sí — cobertura sin solicitante; obligatorio en solicitud individual nueva';

-- Tabla logica 25. decision_docente
CREATE TABLE administrativo.decision_docente (
    id_registro_docente BIGINT NOT NULL,
    resultado_decision VARCHAR(20) NOT NULL,
    fecha_decision DATE NOT NULL,
    fundamento_decision TEXT,
    id_cuenta_decisor BIGINT NOT NULL,
    CONSTRAINT pk_decision_docente PRIMARY KEY (id_registro_docente)
);
COMMENT ON TABLE administrativo.decision_docente IS 'Una decisión confirmada por registro que requiere resolución; no contratación ni sobrescritura. El registro principal debe pertenecer a clase que exige resolución según D-30.4; preservar contexto sustantivo y respaldo.';
COMMENT ON COLUMN administrativo.decision_docente.id_registro_docente IS 'Marca original: PK compartida / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_docente.resultado_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_docente.fecha_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_docente.fundamento_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — salvo rechazo u otro supuesto que exige fundamento';
COMMENT ON COLUMN administrativo.decision_docente.id_cuenta_decisor IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 26. perfil_profesional
CREATE TABLE administrativo.perfil_profesional (
    id_perfil_profesional BIGINT NOT NULL,
    correo_contacto VARCHAR(254),
    telefono_contacto VARCHAR(30),
    especialidad TEXT,
    estado_perfil VARCHAR(20) NOT NULL,
    fecha_recepcion_antecedente DATE,
    CONSTRAINT pk_perfil_profesional PRIMARY KEY (id_perfil_profesional)
);
COMMENT ON TABLE administrativo.perfil_profesional IS 'PK(FK) heredada de 97; un perfil como máximo por profesional; recepción inicial, contacto y estado curricular independientes de identidad.';
COMMENT ON COLUMN administrativo.perfil_profesional.id_perfil_profesional IS 'PK heredada de profesional_referencia; máximo un perfil. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.perfil_profesional.correo_contacto IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — según disponibilidad';
COMMENT ON COLUMN administrativo.perfil_profesional.telefono_contacto IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — según disponibilidad';
COMMENT ON COLUMN administrativo.perfil_profesional.especialidad IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — según disponibilidad';
COMMENT ON COLUMN administrativo.perfil_profesional.estado_perfil IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.perfil_profesional.fecha_recepcion_antecedente IS 'Fecha de recepción inicial del antecedente profesional. | Nulabilidad logica: Sí — solo histórico con fecha desconocida; obligatoria en nuevas altas';

-- Tabla logica 27. registro_docente_archivo
CREATE TABLE administrativo.registro_docente_archivo (
    id_registro_docente BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    es_sustento_decision BOOLEAN NOT NULL,
    CONSTRAINT pk_registro_docente_archivo PRIMARY KEY (id_registro_docente, id_archivo)
);
COMMENT ON TABLE administrativo.registro_docente_archivo IS 'Asociación documental y respaldo de decisión inmutable.';
COMMENT ON COLUMN administrativo.registro_docente_archivo.id_registro_docente IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.registro_docente_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.registro_docente_archivo.funcion_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.registro_docente_archivo.es_sustento_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 28. perfil_profesional_archivo
CREATE TABLE administrativo.perfil_profesional_archivo (
    id_perfil_profesional BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    numero_version_cv INTEGER,
    CONSTRAINT pk_perfil_profesional_archivo PRIMARY KEY (id_perfil_profesional, id_archivo),
    CONSTRAINT uq_perfil_profesional_archivo_id_perfil_profesional__88bc6a973e UNIQUE (id_perfil_profesional, numero_version_cv),
    CONSTRAINT ck_perfil_profesional_archivo_numero_version_cv CHECK (numero_version_cv > 0)
);
COMMENT ON TABLE administrativo.perfil_profesional_archivo IS 'Versiones CV preservadas; UQ por perfil y número CV cuando corresponda; conservar asociación usada por invitación.';
COMMENT ON COLUMN administrativo.perfil_profesional_archivo.id_perfil_profesional IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.perfil_profesional_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.perfil_profesional_archivo.funcion_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.perfil_profesional_archivo.numero_version_cv IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — únicamente cuando no corresponde a CV';

-- Tabla logica 29. registro_docente_perfil
CREATE TABLE administrativo.registro_docente_perfil (
    id_registro_docente BIGINT NOT NULL,
    id_perfil_profesional BIGINT NOT NULL,
    CONSTRAINT pk_registro_docente_perfil PRIMARY KEY (id_registro_docente, id_perfil_profesional)
);
COMMENT ON TABLE administrativo.registro_docente_perfil IS 'PK compuesta candidato/necesidad; no representa identidad del solicitante.';
COMMENT ON COLUMN administrativo.registro_docente_perfil.id_registro_docente IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.registro_docente_perfil.id_perfil_profesional IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 30. invitacion_profesional
CREATE TABLE administrativo.invitacion_profesional (
    id_invitacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_invitacion DATE NOT NULL,
    contexto_invitacion TEXT NOT NULL,
    referencia_invitacion TEXT NOT NULL,
    resultado_invitacion VARCHAR(30),
    id_registro_docente BIGINT NOT NULL,
    id_perfil_profesional BIGINT NOT NULL,
    id_archivo_cv_considerado BIGINT NOT NULL,
    id_archivo_evidencia BIGINT,
    CONSTRAINT pk_invitacion_profesional PRIMARY KEY (id_invitacion)
);
COMMENT ON TABLE administrativo.invitacion_profesional IS 'FK1 a candidato vinculado (29), FK2 al CV específico del perfil (28); CV clasificado como tal. Nuevas invitaciones requieren cobertura y CV; evidencia original. Históricos faltantes en revisión, no inventar CV; no contratación. SA-03: nuevas invitaciones requieren ambas FK compuestas completas y clasificación CV; no permitir omisión por NULL.';
COMMENT ON COLUMN administrativo.invitacion_profesional.id_invitacion IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.invitacion_profesional.fecha_invitacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.invitacion_profesional.contexto_invitacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.invitacion_profesional.referencia_invitacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.invitacion_profesional.resultado_invitacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — mientras no se conozca';
COMMENT ON COLUMN administrativo.invitacion_profesional.id_registro_docente IS 'Parte FK1: candidato vinculado a necesidad de cobertura. | Nulabilidad logica: No — en nuevas invitaciones; histórico incompleto en revisión';
COMMENT ON COLUMN administrativo.invitacion_profesional.id_perfil_profesional IS 'Participa en ambas FK compuestas; mismo perfil. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.invitacion_profesional.id_archivo_cv_considerado IS 'Parte FK2: CV específico del perfil; no inventar CV histórico faltante. | Nulabilidad logica: No — en nuevas invitaciones; histórico incompleto en revisión';
COMMENT ON COLUMN administrativo.invitacion_profesional.id_archivo_evidencia IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: Sí — si no existe respaldo adicional';

-- Tabla logica 31. ambiente
CREATE TABLE administrativo.ambiente (
    id_ambiente BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    nombre_ambiente VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ambiente PRIMARY KEY (id_ambiente)
);
COMMENT ON TABLE administrativo.ambiente IS 'Identidad inequívoca del ambiente.';
COMMENT ON COLUMN administrativo.ambiente.id_ambiente IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.ambiente.nombre_ambiente IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 32. solicitud_ambiente
CREATE TABLE administrativo.solicitud_ambiente (
    id_solicitud_ambiente BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    organizador_solicitante TEXT NOT NULL,
    objeto_evento TEXT NOT NULL,
    fecha_hora_inicio_solicitada TIMESTAMPTZ NOT NULL,
    fecha_hora_fin_solicitada TIMESTAMPTZ NOT NULL,
    id_ambiente_solicitado BIGINT NOT NULL,
    CONSTRAINT pk_solicitud_ambiente PRIMARY KEY (id_solicitud_ambiente),
    CONSTRAINT ck_solicitud_ambiente_fecha_hora_fin_solicitada CHECK (fecha_hora_fin_solicitada > fecha_hora_inicio_solicitada)
);
COMMENT ON TABLE administrativo.solicitud_ambiente IS 'Ambiente solicitado e intervalo válidos; no cambiar ambiente tras reserva confirmada.';
COMMENT ON COLUMN administrativo.solicitud_ambiente.id_solicitud_ambiente IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_ambiente.organizador_solicitante IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_ambiente.objeto_evento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_ambiente.fecha_hora_inicio_solicitada IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_ambiente.fecha_hora_fin_solicitada IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_ambiente.id_ambiente_solicitado IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 33. decision_solicitud_ambiente
CREATE TABLE administrativo.decision_solicitud_ambiente (
    id_solicitud_ambiente BIGINT NOT NULL,
    resultado_decision VARCHAR(20) NOT NULL,
    fecha_decision DATE NOT NULL,
    fundamento_decision TEXT,
    id_cuenta_decisor BIGINT NOT NULL,
    CONSTRAINT pk_decision_solicitud_ambiente PRIMARY KEY (id_solicitud_ambiente)
);
COMMENT ON TABLE administrativo.decision_solicitud_ambiente IS 'Decisión única; aceptación y reserva consistentes en transacción.';
COMMENT ON COLUMN administrativo.decision_solicitud_ambiente.id_solicitud_ambiente IS 'Marca original: PK compartida / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_solicitud_ambiente.resultado_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_solicitud_ambiente.fecha_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.decision_solicitud_ambiente.fundamento_decision IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — salvo rechazo u otro supuesto que exige fundamento';
COMMENT ON COLUMN administrativo.decision_solicitud_ambiente.id_cuenta_decisor IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 34. reserva_ambiente
CREATE TABLE administrativo.reserva_ambiente (
    id_reserva BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_hora_inicio_reservada TIMESTAMPTZ NOT NULL,
    fecha_hora_fin_reservada TIMESTAMPTZ NOT NULL,
    situacion_reserva VARCHAR(20) NOT NULL,
    observacion_reserva TEXT,
    id_solicitud_ambiente BIGINT NOT NULL,
    CONSTRAINT pk_reserva_ambiente PRIMARY KEY (id_reserva),
    CONSTRAINT uq_reserva_ambiente_id_solicitud_ambiente UNIQUE (id_solicitud_ambiente),
    CONSTRAINT ck_reserva_ambiente_fecha_hora_fin_reservada CHECK (fecha_hora_fin_reservada > fecha_hora_inicio_reservada)
);
COMMENT ON TABLE administrativo.reserva_ambiente IS 'Ambiente obtenido de solicitud; UQ idSolicitudAmbiente; serializar por ambiente confirmación/reprogramación/cancelación, impedir intervalos vigentes solapados [inicio,fin). Observación opcional, no presume uso. SA-06: bloquear ambiente de solicitud antes de verificar solapamiento y confirmar/reprogramar/liberar reserva; todas las rutas de escritura siguen el protocolo. Mantener ambiente solicitado inmutable después de decisión.';
COMMENT ON COLUMN administrativo.reserva_ambiente.id_reserva IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.reserva_ambiente.fecha_hora_inicio_reservada IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.reserva_ambiente.fecha_hora_fin_reservada IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.reserva_ambiente.situacion_reserva IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.reserva_ambiente.observacion_reserva IS 'Incidencia opcional, no presume utilización del ambiente. | Nulabilidad logica: Sí';
COMMENT ON COLUMN administrativo.reserva_ambiente.id_solicitud_ambiente IS 'Marca original: FK, UQ; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 35. evento_institucional
CREATE TABLE administrativo.evento_institucional (
    id_evento BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    nombre_evento TEXT NOT NULL,
    tipo_evento VARCHAR(50) NOT NULL,
    organizador TEXT NOT NULL,
    fecha_hora_inicio_prevista TIMESTAMPTZ,
    fecha_hora_fin_prevista TIMESTAMPTZ,
    fecha_hora_inicio_real TIMESTAMPTZ,
    fecha_hora_fin_real TIMESTAMPTZ,
    cantidad_participantes INTEGER,
    modalidad VARCHAR(30) NOT NULL,
    id_ambiente BIGINT,
    id_reserva BIGINT,
    CONSTRAINT pk_evento_institucional PRIMARY KEY (id_evento),
    CONSTRAINT uq_evento_institucional_id_reserva UNIQUE (id_reserva),
    CONSTRAINT ck_evento_institucional_fecha_hora_fin_prevista CHECK (fecha_hora_fin_prevista >= fecha_hora_inicio_prevista),
    CONSTRAINT ck_evento_institucional_fecha_hora_fin_real CHECK (fecha_hora_fin_real >= fecha_hora_inicio_real),
    CONSTRAINT ck_evento_institucional_cantidad_participantes CHECK (cantidad_participantes >= 0)
);
COMMENT ON TABLE administrativo.evento_institucional IS 'Evento histórico puede no tener reserva; fechas previstas y reales distintas; cantidad desconocida ≠ cero. Ambiente efectivo no derivado necesariamente de reserva.';
COMMENT ON COLUMN administrativo.evento_institucional.id_evento IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.evento_institucional.nombre_evento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.evento_institucional.tipo_evento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.evento_institucional.organizador IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.evento_institucional.fecha_hora_inicio_prevista IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Condicional — histórico sin planificación documentada; política pendiente';
COMMENT ON COLUMN administrativo.evento_institucional.fecha_hora_fin_prevista IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Condicional — histórico sin planificación documentada; política pendiente';
COMMENT ON COLUMN administrativo.evento_institucional.fecha_hora_inicio_real IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no consta';
COMMENT ON COLUMN administrativo.evento_institucional.fecha_hora_fin_real IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si no consta';
COMMENT ON COLUMN administrativo.evento_institucional.cantidad_participantes IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — desconocida distinta de cero';
COMMENT ON COLUMN administrativo.evento_institucional.modalidad IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.evento_institucional.id_ambiente IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: Sí — según lugar efectivo conocido';
COMMENT ON COLUMN administrativo.evento_institucional.id_reserva IS 'Marca original: FK, UQ; atributo conservado. | Nulabilidad logica: Sí — evento sin reserva';

-- Tabla logica 36. expositor_evento
CREATE TABLE administrativo.expositor_evento (
    id_expositor_evento BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    nombre_expositor TEXT NOT NULL,
    id_evento BIGINT NOT NULL,
    CONSTRAINT pk_expositor_evento PRIMARY KEY (id_expositor_evento)
);
COMMENT ON TABLE administrativo.expositor_evento IS 'Expositores vinculados al evento; nombre no único global.';
COMMENT ON COLUMN administrativo.expositor_evento.id_expositor_evento IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.expositor_evento.nombre_expositor IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.expositor_evento.id_evento IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 37. evento_archivo
CREATE TABLE administrativo.evento_archivo (
    id_evento BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    CONSTRAINT pk_evento_archivo PRIMARY KEY (id_evento, id_archivo)
);
COMMENT ON TABLE administrativo.evento_archivo IS 'Asociación por evento y archivo; listados existentes sin inscripción individual.';
COMMENT ON COLUMN administrativo.evento_archivo.id_evento IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.evento_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.evento_archivo.funcion_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 38. solicitud_ambiente_archivo
CREATE TABLE administrativo.solicitud_ambiente_archivo (
    id_solicitud_ambiente BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    CONSTRAINT pk_solicitud_ambiente_archivo PRIMARY KEY (id_solicitud_ambiente, id_archivo)
);
COMMENT ON TABLE administrativo.solicitud_ambiente_archivo IS 'Asociación por solicitud y archivo.';
COMMENT ON COLUMN administrativo.solicitud_ambiente_archivo.id_solicitud_ambiente IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_ambiente_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.solicitud_ambiente_archivo.funcion_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 39. antecedente_titulacion
CREATE TABLE administrativo.antecedente_titulacion (
    id_antecedente_titulacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    nombre_estudiante_documentado TEXT NOT NULL,
    modalidad_academica VARCHAR(30) NOT NULL,
    modalidad_titulacion VARCHAR(50),
    estado_titulacion VARCHAR(20) NOT NULL,
    fecha_inicio_proceso DATE,
    fecha_titulacion DATE,
    gestion_referencia SMALLINT NOT NULL,
    registro_universitario VARCHAR(50) NOT NULL,
    id_plan_curricular BIGINT NOT NULL,
    CONSTRAINT pk_antecedente_titulacion PRIMARY KEY (id_antecedente_titulacion)
);
COMMENT ON TABLE administrativo.antecedente_titulacion IS 'Registro estudiantil y plan identificado (no versión exacta obligatoria); nombre documentado; fecha titulación según estado, en proceso excluido de titulados.';
COMMENT ON COLUMN administrativo.antecedente_titulacion.id_antecedente_titulacion IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.antecedente_titulacion.nombre_estudiante_documentado IS 'Nombre del antecedente; preservar evidencia. | Nulabilidad logica: No en confirmados ordinarios';
COMMENT ON COLUMN administrativo.antecedente_titulacion.modalidad_academica IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.antecedente_titulacion.modalidad_titulacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — si se desconoce';
COMMENT ON COLUMN administrativo.antecedente_titulacion.estado_titulacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.antecedente_titulacion.fecha_inicio_proceso IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — según estado y fuente';
COMMENT ON COLUMN administrativo.antecedente_titulacion.fecha_titulacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — hasta constancia de titulación';
COMMENT ON COLUMN administrativo.antecedente_titulacion.gestion_referencia IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.antecedente_titulacion.registro_universitario IS 'Identidad común del estudiante. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.antecedente_titulacion.id_plan_curricular IS 'Plan identificado sin exigir edición exacta. | Nulabilidad logica: No en confirmados; plan histórico ambiguo queda en revisión';

-- Tabla logica 40. antecedente_titulacion_archivo
CREATE TABLE administrativo.antecedente_titulacion_archivo (
    id_antecedente_titulacion BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    CONSTRAINT pk_antecedente_titulacion_archivo PRIMARY KEY (id_antecedente_titulacion, id_archivo)
);
COMMENT ON TABLE administrativo.antecedente_titulacion_archivo IS 'Asociación documental con evidencia según estado.';
COMMENT ON COLUMN administrativo.antecedente_titulacion_archivo.id_antecedente_titulacion IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.antecedente_titulacion_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.antecedente_titulacion_archivo.funcion_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 41. trabajo_investigacion
CREATE TABLE administrativo.trabajo_investigacion (
    id_trabajo_investigacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    titulo TEXT NOT NULL,
    fecha_realizacion DATE,
    fecha_publicacion DATE,
    descripcion TEXT,
    CONSTRAINT pk_trabajo_investigacion PRIMARY KEY (id_trabajo_investigacion)
);
COMMENT ON TABLE administrativo.trabajo_investigacion IS 'Identidad del trabajo, fecha realización/publicación diferenciada; al menos un autor al confirmar.';
COMMENT ON COLUMN administrativo.trabajo_investigacion.id_trabajo_investigacion IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.trabajo_investigacion.titulo IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.trabajo_investigacion.fecha_realizacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — al menos referencia temporal suficiente';
COMMENT ON COLUMN administrativo.trabajo_investigacion.fecha_publicacion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — al menos referencia temporal suficiente';
COMMENT ON COLUMN administrativo.trabajo_investigacion.descripcion IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí';

-- Tabla logica 42. autoria_trabajo
CREATE TABLE administrativo.autoria_trabajo (
    id_autoria BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    nombre_autor TEXT,
    referencia_autor TEXT,
    id_trabajo_investigacion BIGINT NOT NULL,
    CONSTRAINT pk_autoria_trabajo PRIMARY KEY (id_autoria)
);
COMMENT ON TABLE administrativo.autoria_trabajo IS 'Autoría documentada, no identidad universal; nombre no único.';
COMMENT ON COLUMN administrativo.autoria_trabajo.id_autoria IS 'Marca original: PK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.autoria_trabajo.nombre_autor IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Condicional — identificación documental admisible; validar mínimos';
COMMENT ON COLUMN administrativo.autoria_trabajo.referencia_autor IS 'Marca original: —; atributo conservado. | Nulabilidad logica: Sí — cuando no existe';
COMMENT ON COLUMN administrativo.autoria_trabajo.id_trabajo_investigacion IS 'Marca original: FK; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 43. trabajo_investigacion_archivo
CREATE TABLE administrativo.trabajo_investigacion_archivo (
    id_trabajo_investigacion BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    CONSTRAINT pk_trabajo_investigacion_archivo PRIMARY KEY (id_trabajo_investigacion, id_archivo)
);
COMMENT ON TABLE administrativo.trabajo_investigacion_archivo IS 'Asociación única trabajo/archivo.';
COMMENT ON COLUMN administrativo.trabajo_investigacion_archivo.id_trabajo_investigacion IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.trabajo_investigacion_archivo.id_archivo IS 'Marca original: PK compuesta / FK; atributo conservado. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.trabajo_investigacion_archivo.funcion_documento IS 'Marca original: —; atributo conservado. | Nulabilidad logica: No';

-- Tabla logica 94. estudiante_referencia
CREATE TABLE administrativo.estudiante_referencia (
    registro_universitario VARCHAR(50) NOT NULL,
    cedula_identidad VARCHAR(50),
    nombre_completo TEXT,
    CONSTRAINT pk_estudiante_referencia PRIMARY KEY (registro_universitario)
);
COMMENT ON TABLE administrativo.estudiante_referencia IS 'PK natural registro universitario sujeto a estabilidad/unicidad/no reutilización. CI opcional, UQ candidata; nombre NULL excepcional histórico oficial. No fusionar por nombre; nombre vigente distinto del documentado.';
COMMENT ON COLUMN administrativo.estudiante_referencia.registro_universitario IS 'Clave natural si estable, única y no reutilizable; validar institucionalmente. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.estudiante_referencia.cedula_identidad IS 'Búsqueda alternativa; UQ candidata sujeta a formato/identidad. | Nulabilidad logica: Sí';
COMMENT ON COLUMN administrativo.estudiante_referencia.nombre_completo IS 'Nombre vigente verificado; obligatorio para nuevas solicitudes. | Nulabilidad logica: Sí — solo histórico oficial sin nombre, identificable por registro; obligatorio en nueva solicitud';

-- Tabla logica 97. profesional_referencia
CREATE TABLE administrativo.profesional_referencia (
    id_profesional_referencia BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    registro_docente VARCHAR(50),
    cedula_identidad VARCHAR(50),
    nombre_completo TEXT NOT NULL,
    CONSTRAINT pk_profesional_referencia PRIMARY KEY (id_profesional_referencia),
    CONSTRAINT uq_profesional_referencia_registro_docente UNIQUE (registro_docente)
);
COMMENT ON TABLE administrativo.profesional_referencia IS 'PK interna estable; registro docente opcional único verificado; CI opcional UQ candidata; no asignar registro institucional ni fusionar por nombre; cambio de nombre conserva documentos.';
COMMENT ON COLUMN administrativo.profesional_referencia.id_profesional_referencia IS 'Identidad interna estable incluso antes de registro docente. | Nulabilidad logica: No';
COMMENT ON COLUMN administrativo.profesional_referencia.registro_docente IS 'Registro oficial externo; único cuando presente y verificado. | Nulabilidad logica: Sí';
COMMENT ON COLUMN administrativo.profesional_referencia.cedula_identidad IS 'Identificación alternativa; unicidad pendiente de validar. | Nulabilidad logica: Sí';
COMMENT ON COLUMN administrativo.profesional_referencia.nombre_completo IS 'Nombre vigente de referencia; no fusionar por nombre. | Nulabilidad logica: No';


-- M03 / ACADEMICO

-- Tabla logica 44. periodo_academico
CREATE TABLE academico.periodo_academico (
    id_periodo_academico BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    gestion SMALLINT NOT NULL,
    identificacion_periodo VARCHAR(30) NOT NULL,
    tipo_periodo VARCHAR(30) NOT NULL,
    CONSTRAINT pk_periodo_academico PRIMARY KEY (id_periodo_academico),
    CONSTRAINT uq_periodo_academico_gestion_tipo_periodo_identifica_908e526466 UNIQUE (gestion, tipo_periodo, identificacion_periodo),
    CONSTRAINT ck_periodo_academico_gestion CHECK (gestion > 0)
);
COMMENT ON TABLE academico.periodo_academico IS 'Gestión positiva; tipos: semestre regular, mesa examinadora, curso de verano, mesa extraordinaria. No confundir periodo con semestre curricular.';
COMMENT ON COLUMN academico.periodo_academico.id_periodo_academico IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.periodo_academico.gestion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.periodo_academico.identificacion_periodo IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.periodo_academico.tipo_periodo IS '— | Nulabilidad logica: No';

-- Tabla logica 45. calendario_universitario
CREATE TABLE academico.calendario_universitario (
    id_calendario_universitario BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_inicio_oficial DATE NOT NULL,
    fecha_fin_oficial DATE NOT NULL,
    referencia_disposicion VARCHAR(100),
    modalidad_aplicable VARCHAR(30),
    vigencia_desde DATE,
    vigencia_hasta DATE,
    referencia_vigencia TEXT,
    id_periodo_academico BIGINT NOT NULL,
    id_archivo_fuente BIGINT NOT NULL,
    CONSTRAINT pk_calendario_universitario PRIMARY KEY (id_calendario_universitario),
    CONSTRAINT ck_calendario_universitario_fecha_fin_oficial CHECK (fecha_fin_oficial >= fecha_inicio_oficial),
    CONSTRAINT ck_calendario_universitario_vigencia_hasta CHECK (vigencia_hasta >= vigencia_desde)
);
COMMENT ON TABLE academico.calendario_universitario IS 'Inicio <= fin; vigencia ordenada si ambas fechas constan. Fuente oficial obligatoria; NULL modalidad no equivale a ambas. Conservar ediciones utilizadas y comprobar aplicabilidad antes de confirmar.';
COMMENT ON COLUMN academico.calendario_universitario.id_calendario_universitario IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.calendario_universitario.fecha_inicio_oficial IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.calendario_universitario.fecha_fin_oficial IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.calendario_universitario.referencia_disposicion IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.calendario_universitario.modalidad_aplicable IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.calendario_universitario.vigencia_desde IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.calendario_universitario.vigencia_hasta IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.calendario_universitario.referencia_vigencia IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.calendario_universitario.id_periodo_academico IS '44 · periodo_academico.idPeriodoAcademico | Nulabilidad logica: No';
COMMENT ON COLUMN academico.calendario_universitario.id_archivo_fuente IS '13 · archivo_documental.idArchivo | Nulabilidad logica: No';

-- Tabla logica 46. cronograma_academico
CREATE TABLE academico.cronograma_academico (
    id_cronograma_academico BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    modalidad_academica VARCHAR(30) NOT NULL,
    id_periodo_academico BIGINT NOT NULL,
    CONSTRAINT pk_cronograma_academico PRIMARY KEY (id_cronograma_academico),
    CONSTRAINT uq_cronograma_academico_id_periodo_academico_modalid_d3fbf04597 UNIQUE (id_periodo_academico, modalidad_academica),
    CONSTRAINT ck_cronograma_academico_modalidad CHECK (modalidad_academica IN ('PRESENCIAL', 'VIRTUAL', 'AMBAS'))
);
COMMENT ON TABLE academico.cronograma_academico IS 'Presencial, virtual o ambas; no duplicar cronograma común. No crear cronograma confirmado sin versión. D-30.2: una única planificación vigente por periodo y modalidad efectiva; AMBAS cubre presencial y virtual, no se suma con otra planificación para la misma modalidad. Propuesta técnica: elegir última versión confirmada aplicable a cada modalidad; al confirmar una específica, sustituye la común solo para esa modalidad; al confirmar común, sustituye las específicas aplicables. No borrar versiones históricas.';
COMMENT ON COLUMN academico.cronograma_academico.id_cronograma_academico IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cronograma_academico.modalidad_academica IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cronograma_academico.id_periodo_academico IS '44 · periodo_academico.idPeriodoAcademico | Nulabilidad logica: No';

-- Tabla logica 47. version_cronograma
CREATE TABLE academico.version_cronograma (
    id_version_cronograma BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    numero_version INTEGER NOT NULL,
    fecha_confirmacion TIMESTAMPTZ NOT NULL,
    id_cronograma_academico BIGINT NOT NULL,
    id_calendario_universitario BIGINT NOT NULL,
    id_cuenta_confirmante BIGINT NOT NULL,
    id_archivo_cronograma BIGINT,
    CONSTRAINT pk_version_cronograma PRIMARY KEY (id_version_cronograma),
    CONSTRAINT uq_version_cronograma_id_cronograma_academico_numero_version UNIQUE (id_cronograma_academico, numero_version),
    CONSTRAINT ck_version_cronograma_numero_version CHECK (numero_version > 0)
);
COMMENT ON TABLE academico.version_cronograma IS 'Número positivo; calendario compatible con periodo y modalidad; versión confirmada inmutable. Confirmar actividades y versión en transacción con control de concurrencia; fuente externa opcional. D-30.2: coordinar confirmación por periodo y cobertura con tabla 46; la versión vigente no se determina solo por número entre cronogramas distintos.';
COMMENT ON COLUMN academico.version_cronograma.id_version_cronograma IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.version_cronograma.numero_version IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.version_cronograma.fecha_confirmacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.version_cronograma.id_cronograma_academico IS '46 · cronograma_academico.idCronogramaAcademico | Nulabilidad logica: No';
COMMENT ON COLUMN academico.version_cronograma.id_calendario_universitario IS '45 · calendario_universitario.idCalendarioUniversitario | Nulabilidad logica: No';
COMMENT ON COLUMN academico.version_cronograma.id_cuenta_confirmante IS '1 · cuenta_personal.idCuenta | Nulabilidad logica: No';
COMMENT ON COLUMN academico.version_cronograma.id_archivo_cronograma IS '13 · archivo_documental.idArchivo | Nulabilidad logica: Sí';

-- Tabla logica 48. actividad_cronograma
CREATE TABLE academico.actividad_cronograma (
    id_actividad_cronograma BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    nombre_actividad TEXT NOT NULL,
    fecha_inicio_prevista DATE NOT NULL,
    fecha_fin_prevista DATE NOT NULL,
    orden_actividad INTEGER,
    id_version_cronograma BIGINT NOT NULL,
    CONSTRAINT pk_actividad_cronograma PRIMARY KEY (id_actividad_cronograma),
    CONSTRAINT ck_actividad_cronograma_fecha_fin_prevista CHECK (fecha_fin_prevista >= fecha_inicio_prevista),
    CONSTRAINT ck_actividad_cronograma_orden_actividad CHECK (orden_actividad > 0),
    CONSTRAINT ck_actividad_cronograma_nombre CHECK (btrim(nombre_actividad) <> '')
);
COMMENT ON TABLE academico.actividad_cronograma IS 'Nombre no vacío; inicio <= fin; fechas dentro del calendario usado; orden positivo cuando conste. No prohibir solapamiento genérico; versión confirmada con al menos una actividad.';
COMMENT ON COLUMN academico.actividad_cronograma.id_actividad_cronograma IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actividad_cronograma.nombre_actividad IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actividad_cronograma.fecha_inicio_prevista IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actividad_cronograma.fecha_fin_prevista IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actividad_cronograma.orden_actividad IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.actividad_cronograma.id_version_cronograma IS '47 · version_cronograma.idVersionCronograma | Nulabilidad logica: No';

-- Tabla logica 49. materia
CREATE TABLE academico.materia (
    id_materia BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    codigo_materia VARCHAR(50) NOT NULL,
    nombre_materia TEXT NOT NULL,
    CONSTRAINT pk_materia PRIMARY KEY (id_materia),
    CONSTRAINT uq_materia_codigo_materia UNIQUE (codigo_materia)
);
COMMENT ON TABLE academico.materia IS 'Materia común entre planes y carreras según aclaración del usuario. No fusionar códigos diferentes por nombre ni inferir equivalencias oficiales.';
COMMENT ON COLUMN academico.materia.id_materia IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.materia.codigo_materia IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.materia.nombre_materia IS '— | Nulabilidad logica: No';

-- Tabla logica 50. oferta_academica
CREATE TABLE academico.oferta_academica (
    id_oferta_academica BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    id_materia BIGINT NOT NULL,
    id_periodo_academico BIGINT NOT NULL,
    CONSTRAINT pk_oferta_academica PRIMARY KEY (id_oferta_academica),
    CONSTRAINT uq_oferta_academica_id_materia_id_periodo_academico UNIQUE (id_materia, id_periodo_academico)
);
COMMENT ON TABLE academico.oferta_academica IS 'Oferta común, independiente de plan/carrera; modalidad en grupo. Oferta completa: al menos un grupo. No habilita grupos en plataforma universitaria.';
COMMENT ON COLUMN academico.oferta_academica.id_oferta_academica IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.oferta_academica.id_materia IS '49 · materia.idMateria | Nulabilidad logica: No';
COMMENT ON COLUMN academico.oferta_academica.id_periodo_academico IS '44 · periodo_academico.idPeriodoAcademico | Nulabilidad logica: No';

-- Tabla logica 51. grupo_ofertado
CREATE TABLE academico.grupo_ofertado (
    id_grupo_ofertado BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    identificacion_grupo VARCHAR(50) NOT NULL,
    modalidad_academica VARCHAR(30) NOT NULL,
    cupos_previstos INTEGER,
    id_oferta_academica BIGINT NOT NULL,
    id_archivo_fuente BIGINT,
    CONSTRAINT pk_grupo_ofertado PRIMARY KEY (id_grupo_ofertado),
    CONSTRAINT uq_grupo_ofertado_id_oferta_academica_identificacion_grupo UNIQUE (id_oferta_academica, identificacion_grupo),
    CONSTRAINT ck_grupo_ofertado_cupos_previstos CHECK (cupos_previstos >= 0)
);
COMMENT ON TABLE academico.grupo_ofertado IS 'Capacidad total no negativa; NULL = desconocida, cero = informado. Grupo común se registra una sola vez; materia y periodo se derivan de oferta. Sin reservas, inscripciones ni horarios. D-30.3: código de grupo inequívoco dentro de oferta, también entre modalidades; no duplicar grupo físico.';
COMMENT ON COLUMN academico.grupo_ofertado.id_grupo_ofertado IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.grupo_ofertado.identificacion_grupo IS 'Componente de UQ conjunta (idOfertaAcademica, identificacionGrupo); no UQ individual. D-30.3. — | Nulabilidad logica: No';
COMMENT ON COLUMN academico.grupo_ofertado.modalidad_academica IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.grupo_ofertado.cupos_previstos IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.grupo_ofertado.id_oferta_academica IS 'Componente de UQ conjunta (idOfertaAcademica, identificacionGrupo); no UQ individual. D-30.3. 50 · oferta_academica.idOfertaAcademica | Nulabilidad logica: No';
COMMENT ON COLUMN academico.grupo_ofertado.id_archivo_fuente IS '13 · archivo_documental.idArchivo | Nulabilidad logica: Sí';

-- Tabla logica 52. grupo_carrera_compartida
CREATE TABLE academico.grupo_carrera_compartida (
    id_grupo_ofertado BIGINT NOT NULL,
    carrera_referencia VARCHAR(120) NOT NULL,
    CONSTRAINT pk_grupo_carrera_compartida PRIMARY KEY (id_grupo_ofertado, carrera_referencia)
);
COMMENT ON TABLE academico.grupo_carrera_compartida IS 'Identifica cada carrera compartida documentada, sin administrar su malla, cupos o inscritos. Normalizar referencia de carrera y evitar variantes duplicadas. Ausencia de filas no prueba exclusividad.';
COMMENT ON COLUMN academico.grupo_carrera_compartida.id_grupo_ofertado IS '51 · grupo_ofertado.idGrupoOfertado | Nulabilidad logica: No';
COMMENT ON COLUMN academico.grupo_carrera_compartida.carrera_referencia IS '— | Nulabilidad logica: No';

-- Tabla logica 53. cantidad_historica
CREATE TABLE academico.cantidad_historica (
    id_cantidad_historica BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    cantidad_registrada INTEGER NOT NULL,
    nivel_consolidacion VARCHAR(30) NOT NULL,
    modalidad_academica VARCHAR(30) NOT NULL,
    referencia_grupo_origen VARCHAR(100),
    referencia_cobertura TEXT,
    estado_cobertura VARCHAR(20) NOT NULL,
    fecha_confirmacion TIMESTAMPTZ NOT NULL,
    id_materia BIGINT NOT NULL,
    id_periodo_academico BIGINT NOT NULL,
    id_archivo_fuente BIGINT NOT NULL,
    id_cantidad_historica_anterior BIGINT,
    CONSTRAINT pk_cantidad_historica PRIMARY KEY (id_cantidad_historica),
    CONSTRAINT uq_cantidad_historica_id_cantidad_historica_anterior UNIQUE (id_cantidad_historica_anterior),
    CONSTRAINT ck_cantidad_historica_cantidad_registrada CHECK (cantidad_registrada >= 0),
    CONSTRAINT ck_cantidad_historica_sin_autorreferencia CHECK (id_cantidad_historica_anterior IS NULL OR id_cantidad_historica_anterior <> id_cantidad_historica)
);
COMMENT ON TABLE academico.cantidad_historica IS 'Eliminada FK a grupo ofertado. Conservar referencia original de grupo, cobertura, fuente, corrección histórica inmutable; no duplicar total y desglose. Sin ciclos ni bifurcaciones incompatibles. SA-09: corrección de identidad exige evidencia y auditoría; conservar insumos anteriores. No usar el grupo ofertado como determinante.';
COMMENT ON COLUMN academico.cantidad_historica.id_cantidad_historica IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.cantidad_registrada IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.nivel_consolidacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.modalidad_academica IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.referencia_grupo_origen IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.cantidad_historica.referencia_cobertura IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.cantidad_historica.estado_cobertura IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.fecha_confirmacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.id_materia IS '49 · materia.idMateria | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.id_periodo_academico IS '44 · periodo_academico.idPeriodoAcademico | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.id_archivo_fuente IS '13 · archivo_documental.idArchivo | Nulabilidad logica: No';
COMMENT ON COLUMN academico.cantidad_historica.id_cantidad_historica_anterior IS '53 · cantidad_historica.idCantidadHistorica | Nulabilidad logica: Sí';

-- Tabla logica 54. evaluacion_demanda
CREATE TABLE academico.evaluacion_demanda (
    id_evaluacion_demanda BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    metodo_estimacion VARCHAR(30) NOT NULL,
    estimacion_manual NUMERIC,
    fundamento_manual TEXT,
    capacidad_considerada BIGINT,
    referencia_capacidad TEXT,
    modalidad_academica VARCHAR(30) NOT NULL,
    fecha_evaluacion TIMESTAMPTZ NOT NULL,
    cantidad_grupos_considerados INTEGER,
    id_materia BIGINT NOT NULL,
    id_periodo_academico BIGINT NOT NULL,
    id_archivo_capacidad BIGINT,
    id_plan_curricular BIGINT NOT NULL,
    CONSTRAINT pk_evaluacion_demanda PRIMARY KEY (id_evaluacion_demanda),
    CONSTRAINT ck_evaluacion_demanda_cantidad_grupos_considerados CHECK (cantidad_grupos_considerados >= 0),
    CONSTRAINT ck_evaluacion_demanda_capacidad_considerada CHECK (capacidad_considerada >= 0)
);
COMMENT ON TABLE academico.evaluacion_demanda IS 'Plan seleccionado y materia pertinentes; capacidad histórica no recalculada con oferta vigente; dos periodos completos comparables o manual fundamentado. Falta de capacidad ≠ cero; cálculos exactos y escenarios 95. D-30.1: cantidadGruposConsiderados INTEGER >= 0 cuando conocida, independiente de capacidadConsiderada; congelar ambos insumos. NULL impide comparación histórica de grupos, no necesariamente demanda o déficit.';
COMMENT ON COLUMN academico.evaluacion_demanda.id_evaluacion_demanda IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.evaluacion_demanda.metodo_estimacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.evaluacion_demanda.estimacion_manual IS '— | Nulabilidad logica: Sí — obligatorio exclusivamente en método manual';
COMMENT ON COLUMN academico.evaluacion_demanda.fundamento_manual IS '— | Nulabilidad logica: Sí — obligatorio exclusivamente en método manual';
COMMENT ON COLUMN academico.evaluacion_demanda.capacidad_considerada IS '— | Nulabilidad logica: Sí — desconocida distinta de cero; no calcular déficit si falta';
COMMENT ON COLUMN academico.evaluacion_demanda.referencia_capacidad IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.evaluacion_demanda.modalidad_academica IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.evaluacion_demanda.fecha_evaluacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.evaluacion_demanda.cantidad_grupos_considerados IS 'Cantidad no negativa de grupos previstos utilizada en la evaluación; entrada histórica, no derivar de oferta vigente. Comparación no disponible si falta. | Nulabilidad logica: Sí — desconocida; no confundir con cero';
COMMENT ON COLUMN academico.evaluacion_demanda.id_materia IS '49 · materia.idMateria | Nulabilidad logica: No';
COMMENT ON COLUMN academico.evaluacion_demanda.id_periodo_academico IS '44 · periodo_academico.idPeriodoAcademico | Nulabilidad logica: No';
COMMENT ON COLUMN academico.evaluacion_demanda.id_archivo_capacidad IS '13 · archivo_documental.idArchivo | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.evaluacion_demanda.id_plan_curricular IS 'Contexto curricular seleccionado; no significa demanda exclusiva por plan. | Nulabilidad logica: No';

-- Tabla logica 55. insumo_evaluacion_demanda
CREATE TABLE academico.insumo_evaluacion_demanda (
    id_evaluacion_demanda BIGINT NOT NULL,
    id_cantidad_historica BIGINT NOT NULL,
    CONSTRAINT pk_insumo_evaluacion_demanda PRIMARY KEY (id_evaluacion_demanda, id_cantidad_historica)
);
COMMENT ON TABLE academico.insumo_evaluacion_demanda IS 'Manual: cero insumos de cálculo. Promedio: exactamente dos periodos distintos anteriores, comparables y completos, uno o varios históricos por periodo; consolidar primero. Referencia a histórico inmutable conserva valor y fuente; validar materia/modalidad/cobertura y ausencia de solapamiento.';
COMMENT ON COLUMN academico.insumo_evaluacion_demanda.id_evaluacion_demanda IS '54 · evaluacion_demanda.idEvaluacionDemanda | Nulabilidad logica: No';
COMMENT ON COLUMN academico.insumo_evaluacion_demanda.id_cantidad_historica IS '53 · cantidad_historica.idCantidadHistorica | Nulabilidad logica: No';

-- Tabla logica 56. plan_curricular
CREATE TABLE academico.plan_curricular (
    id_plan_curricular BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    codigo_plan VARCHAR(50) NOT NULL,
    carrera_referencia VARCHAR(120) NOT NULL,
    CONSTRAINT pk_plan_curricular PRIMARY KEY (id_plan_curricular),
    CONSTRAINT uq_plan_curricular_carrera_referencia_codigo_plan UNIQUE (carrera_referencia, codigo_plan)
);
COMMENT ON TABLE academico.plan_curricular IS 'Identificar plan institucional; carrera como referencia controlada. No crear padrón de carreras externas.';
COMMENT ON COLUMN academico.plan_curricular.id_plan_curricular IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.plan_curricular.codigo_plan IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.plan_curricular.carrera_referencia IS '— | Nulabilidad logica: No';

-- Tabla logica 57. version_plan_curricular
CREATE TABLE academico.version_plan_curricular (
    id_version_plan BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    referencia_version VARCHAR(100),
    vigencia_desde DATE,
    vigencia_hasta DATE,
    referencia_vigencia TEXT,
    id_plan_curricular BIGINT NOT NULL,
    id_archivo_fuente BIGINT NOT NULL,
    CONSTRAINT pk_version_plan_curricular PRIMARY KEY (id_version_plan),
    CONSTRAINT ck_version_plan_curricular_vigencia_hasta CHECK (vigencia_hasta >= vigencia_desde)
);
COMMENT ON TABLE academico.version_plan_curricular IS 'Fuente oficial obligatoria, fechas de vigencia ordenadas; preservar mallas referenciadas. Confirmar versión y materias conjuntamente. Vigencia desconocida no se presume vigente.';
COMMENT ON COLUMN academico.version_plan_curricular.id_version_plan IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.version_plan_curricular.referencia_version IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.version_plan_curricular.vigencia_desde IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.version_plan_curricular.vigencia_hasta IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.version_plan_curricular.referencia_vigencia IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.version_plan_curricular.id_plan_curricular IS '56 · plan_curricular.idPlanCurricular | Nulabilidad logica: No';
COMMENT ON COLUMN academico.version_plan_curricular.id_archivo_fuente IS '13 · archivo_documental.idArchivo | Nulabilidad logica: No';

-- Tabla logica 58. materia_curricular
CREATE TABLE academico.materia_curricular (
    id_materia_curricular BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    semestre_curricular SMALLINT,
    nombre_materia_curricular TEXT NOT NULL,
    id_materia BIGINT NOT NULL,
    id_version_plan BIGINT NOT NULL,
    CONSTRAINT pk_materia_curricular PRIMARY KEY (id_materia_curricular)
);
COMMENT ON TABLE academico.materia_curricular IS 'Denominación oficial por versión curricular, código diferente no equivale automáticamente a misma materia; UQ versión + materia según regla validada.';
COMMENT ON COLUMN academico.materia_curricular.id_materia_curricular IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.materia_curricular.semestre_curricular IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.materia_curricular.nombre_materia_curricular IS 'Denominación oficial en la edición curricular concreta. | Nulabilidad logica: No en versiones confirmadas';
COMMENT ON COLUMN academico.materia_curricular.id_materia IS '49 · materia.idMateria | Nulabilidad logica: No';
COMMENT ON COLUMN academico.materia_curricular.id_version_plan IS '57 · version_plan_curricular.idVersionPlan | Nulabilidad logica: No';

-- Tabla logica 59. tabla_equivalencias
CREATE TABLE academico.tabla_equivalencias (
    id_tabla_equivalencias BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    referencia_disposicion VARCHAR(100) NOT NULL,
    vigencia_desde DATE,
    vigencia_hasta DATE,
    referencia_vigencia TEXT,
    id_version_plan_origen BIGINT NOT NULL,
    id_version_plan_destino BIGINT NOT NULL,
    id_archivo_fuente BIGINT NOT NULL,
    CONSTRAINT pk_tabla_equivalencias PRIMARY KEY (id_tabla_equivalencias),
    CONSTRAINT ck_tabla_equivalencias_vigencia_hasta CHECK (vigencia_hasta >= vigencia_desde),
    CONSTRAINT ck_tabla_equivalencias_versiones_distintas CHECK (id_version_plan_origen <> id_version_plan_destino)
);
COMMENT ON TABLE academico.tabla_equivalencias IS 'Fuente obligatoria; vigencia ordenada; versiones aplicables; conservar conjuntos anteriores. No asumir que disposición nueva deroga las anteriores.';
COMMENT ON COLUMN academico.tabla_equivalencias.id_tabla_equivalencias IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.tabla_equivalencias.referencia_disposicion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.tabla_equivalencias.vigencia_desde IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.tabla_equivalencias.vigencia_hasta IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.tabla_equivalencias.referencia_vigencia IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.tabla_equivalencias.id_version_plan_origen IS '57 · version_plan_curricular.idVersionPlan | Nulabilidad logica: No';
COMMENT ON COLUMN academico.tabla_equivalencias.id_version_plan_destino IS '57 · version_plan_curricular.idVersionPlan | Nulabilidad logica: No';
COMMENT ON COLUMN academico.tabla_equivalencias.id_archivo_fuente IS '13 · archivo_documental.idArchivo | Nulabilidad logica: No';

-- Tabla logica 60. equivalencia_oficial
CREATE TABLE academico.equivalencia_oficial (
    id_equivalencia_oficial BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    resultado_normativo VARCHAR(30) NOT NULL,
    condicion_oficial TEXT,
    id_tabla_equivalencias BIGINT NOT NULL,
    CONSTRAINT pk_equivalencia_oficial PRIMARY KEY (id_equivalencia_oficial)
);
COMMENT ON TABLE academico.equivalencia_oficial IS 'Distinguir reconocimiento explícito de negativa oficial; ausencia de fila no implica negativa. No aplicar condiciones ambiguas ni evaluar texto libre automáticamente.';
COMMENT ON COLUMN academico.equivalencia_oficial.id_equivalencia_oficial IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.equivalencia_oficial.resultado_normativo IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.equivalencia_oficial.condicion_oficial IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.equivalencia_oficial.id_tabla_equivalencias IS '59 · tabla_equivalencias.idTablaEquivalencias | Nulabilidad logica: No';

-- Tabla logica 61. componente_equivalencia
CREATE TABLE academico.componente_equivalencia (
    id_equivalencia_oficial BIGINT NOT NULL,
    id_materia_curricular BIGINT NOT NULL,
    condicion_particular TEXT,
    CONSTRAINT pk_componente_equivalencia PRIMARY KEY (id_equivalencia_oficial, id_materia_curricular)
);
COMMENT ON TABLE academico.componente_equivalencia IS 'PK compuesta equivalencia + materia curricular; lado derivado de versiones distintas origen/destino; verificar pertenencia, condiciones completas. SA-13: componente debe pertenecer a exactamente uno de los lados de la disposición; no inferir por nombre.';
COMMENT ON COLUMN academico.componente_equivalencia.id_equivalencia_oficial IS '60 · equivalencia_oficial.idEquivalenciaOficial | Nulabilidad logica: No';
COMMENT ON COLUMN academico.componente_equivalencia.id_materia_curricular IS '58 · materia_curricular.idMateriaCurricular | Nulabilidad logica: No';
COMMENT ON COLUMN academico.componente_equivalencia.condicion_particular IS '— | Nulabilidad logica: Sí';

-- Tabla logica 62. transicion_curricular
CREATE TABLE academico.transicion_curricular (
    id_transicion_curricular BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    referencia_disposicion VARCHAR(100) NOT NULL,
    criterio_cohorte TEXT,
    vigencia_desde DATE,
    vigencia_hasta DATE,
    referencia_vigencia TEXT,
    id_plan_origen BIGINT NOT NULL,
    id_plan_destino BIGINT NOT NULL,
    id_archivo_fuente BIGINT NOT NULL,
    CONSTRAINT pk_transicion_curricular PRIMARY KEY (id_transicion_curricular),
    CONSTRAINT ck_transicion_curricular_vigencia_hasta CHECK (vigencia_hasta >= vigencia_desde),
    CONSTRAINT ck_transicion_curricular_planes_distintos CHECK (id_plan_origen <> id_plan_destino)
);
COMMENT ON TABLE academico.transicion_curricular IS 'Origen y destino distintos; fuente oficial; vigencias ordenadas. Criterio aplica solo a la transición documentada; cuarto semestre de plan 3→4 no inferido.';
COMMENT ON COLUMN academico.transicion_curricular.id_transicion_curricular IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.transicion_curricular.referencia_disposicion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.transicion_curricular.criterio_cohorte IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.transicion_curricular.vigencia_desde IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.transicion_curricular.vigencia_hasta IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.transicion_curricular.referencia_vigencia IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.transicion_curricular.id_plan_origen IS '56 · plan_curricular.idPlanCurricular | Nulabilidad logica: No';
COMMENT ON COLUMN academico.transicion_curricular.id_plan_destino IS '56 · plan_curricular.idPlanCurricular | Nulabilidad logica: No';
COMMENT ON COLUMN academico.transicion_curricular.id_archivo_fuente IS '13 · archivo_documental.idArchivo | Nulabilidad logica: No';

-- Tabla logica 63. registro_migracion
CREATE TABLE academico.registro_migracion (
    id_registro_migracion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    naturaleza_registro VARCHAR(30) NOT NULL,
    nombre_estudiante_documentado TEXT,
    fecha_solicitud DATE,
    fecha_migracion_oficial DATE,
    semestre_cursado_referencia SMALLINT,
    modalidad_academica VARCHAR(30) NOT NULL,
    registro_universitario VARCHAR(50) NOT NULL,
    id_periodo_academico BIGINT NOT NULL,
    id_plan_origen BIGINT NOT NULL,
    id_plan_destino BIGINT NOT NULL,
    id_transicion_curricular BIGINT,
    CONSTRAINT pk_registro_migracion PRIMARY KEY (id_registro_migracion),
    CONSTRAINT ck_registro_migracion_planes_distintos CHECK (id_plan_origen <> id_plan_destino)
);
COMMENT ON TABLE academico.registro_migracion IS 'FK registro estudiantil; nombre documentado puede faltar únicamente en histórico oficial identificable; transición opcional compatible con planes, sin inferir migración oficial ni regla de cohorte. SA-12: conservar planes aunque no exista transición; si está presente, coincidencia obligatoria con ambos planes.';
COMMENT ON COLUMN academico.registro_migracion.id_registro_migracion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion.naturaleza_registro IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion.nombre_estudiante_documentado IS 'Nombre documentado si consta; requerido en solicitud individual nueva. | Nulabilidad logica: Sí, solo histórico oficial sin nombre';
COMMENT ON COLUMN academico.registro_migracion.fecha_solicitud IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.registro_migracion.fecha_migracion_oficial IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.registro_migracion.semestre_cursado_referencia IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.registro_migracion.modalidad_academica IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion.registro_universitario IS 'Registro estudiantil verificado; no inventar identificadores. | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion.id_periodo_academico IS '44 · periodo_academico.idPeriodoAcademico | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion.id_plan_origen IS '56 · plan_curricular.idPlanCurricular | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion.id_plan_destino IS '56 · plan_curricular.idPlanCurricular | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion.id_transicion_curricular IS '62 · transicion_curricular.idTransicionCurricular | Nulabilidad logica: Sí';

-- Tabla logica 64. registro_migracion_archivo
CREATE TABLE academico.registro_migracion_archivo (
    id_registro_migracion BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    funcion_documento VARCHAR(40) NOT NULL,
    CONSTRAINT pk_registro_migracion_archivo PRIMARY KEY (id_registro_migracion, id_archivo)
);
COMMENT ON TABLE academico.registro_migracion_archivo IS 'Expediente confirmado con evidencia según naturaleza. Reutilizar archivos físicos/digitales; carta/historial/disposición/listado, según fuente. No borrar evidencia anterior.';
COMMENT ON COLUMN academico.registro_migracion_archivo.id_registro_migracion IS '63 · registro_migracion.idRegistroMigracion | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion_archivo.id_archivo IS '13 · archivo_documental.idArchivo | Nulabilidad logica: No';
COMMENT ON COLUMN academico.registro_migracion_archivo.funcion_documento IS '— | Nulabilidad logica: No';

-- Tabla logica 65. historial_academico_revisado
CREATE TABLE academico.historial_academico_revisado (
    id_historial_revisado BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_revision TIMESTAMPTZ NOT NULL,
    id_registro_migracion BIGINT NOT NULL,
    id_archivo_fuente BIGINT NOT NULL,
    id_cuenta_revisora BIGINT NOT NULL,
    CONSTRAINT pk_historial_academico_revisado PRIMARY KEY (id_historial_revisado)
);
COMMENT ON TABLE academico.historial_academico_revisado IS 'Revisión humana confirmada, fuente original del mismo expediente y estudiante. Preservar revisiones usadas; verificar permisos. Confirmar revisión y datos conjuntamente.';
COMMENT ON COLUMN academico.historial_academico_revisado.id_historial_revisado IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.historial_academico_revisado.fecha_revision IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.historial_academico_revisado.id_registro_migracion IS '63 · registro_migracion.idRegistroMigracion | Nulabilidad logica: No';
COMMENT ON COLUMN academico.historial_academico_revisado.id_archivo_fuente IS '13 · archivo_documental.idArchivo | Nulabilidad logica: No';
COMMENT ON COLUMN academico.historial_academico_revisado.id_cuenta_revisora IS '1 · cuenta_personal.idCuenta | Nulabilidad logica: No';

-- Tabla logica 66. materia_historial
CREATE TABLE academico.materia_historial (
    id_materia_historial BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    codigo_materia_origen VARCHAR(50),
    nombre_materia_origen TEXT,
    situacion_academica VARCHAR(30),
    nota_registrada NUMERIC,
    periodo_intento_referencia VARCHAR(50),
    referencia_ubicacion_origen TEXT NOT NULL,
    estado_verificacion VARCHAR(20) NOT NULL,
    observacion_verificacion TEXT,
    id_historial_revisado BIGINT NOT NULL,
    id_materia_curricular BIGINT,
    CONSTRAINT pk_materia_historial PRIMARY KEY (id_materia_historial),
    CONSTRAINT ck_materia_historial_nota_finita CHECK (nota_registrada NOT IN ('NaN'::numeric, 'Infinity'::numeric, '-Infinity'::numeric))
);
COMMENT ON TABLE academico.materia_historial IS 'Conservar intentos distintos; no UQ por materia. Campos dudosos pueden ser NULL con observación. Solo utilizar aprobación, identidad y nota requeridas comprobadas; deduplicar materia al evaluar. Nota finita; escala oficial no inventada.';
COMMENT ON COLUMN academico.materia_historial.id_materia_historial IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.materia_historial.codigo_materia_origen IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.materia_historial.nombre_materia_origen IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.materia_historial.situacion_academica IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.materia_historial.nota_registrada IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.materia_historial.periodo_intento_referencia IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.materia_historial.referencia_ubicacion_origen IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.materia_historial.estado_verificacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.materia_historial.observacion_verificacion IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.materia_historial.id_historial_revisado IS '65 · historial_academico_revisado.idHistorialRevisado | Nulabilidad logica: No';
COMMENT ON COLUMN academico.materia_historial.id_materia_curricular IS '58 · materia_curricular.idMateriaCurricular | Nulabilidad logica: Sí';

-- Tabla logica 67. analisis_convalidacion
CREATE TABLE academico.analisis_convalidacion (
    id_analisis_convalidacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_analisis TIMESTAMPTZ NOT NULL,
    observaciones_analisis TEXT,
    id_historial_revisado BIGINT NOT NULL,
    id_version_plan_origen BIGINT NOT NULL,
    id_version_plan_destino BIGINT NOT NULL,
    CONSTRAINT pk_analisis_convalidacion PRIMARY KEY (id_analisis_convalidacion)
);
COMMENT ON TABLE academico.analisis_convalidacion IS 'Historial inmutable; versiones compatibles con planes del expediente y fuentes. Registro de migración derivable del historial. Confirmar análisis con conclusiones y contexto normativo, no presentar falta de fuentes como análisis completo.';
COMMENT ON COLUMN academico.analisis_convalidacion.id_analisis_convalidacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.analisis_convalidacion.fecha_analisis IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.analisis_convalidacion.observaciones_analisis IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.analisis_convalidacion.id_historial_revisado IS '65 · historial_academico_revisado.idHistorialRevisado | Nulabilidad logica: No';
COMMENT ON COLUMN academico.analisis_convalidacion.id_version_plan_origen IS '57 · version_plan_curricular.idVersionPlan | Nulabilidad logica: No';
COMMENT ON COLUMN academico.analisis_convalidacion.id_version_plan_destino IS '57 · version_plan_curricular.idVersionPlan | Nulabilidad logica: No';

-- Tabla logica 68. detalle_analisis_convalidacion
CREATE TABLE academico.detalle_analisis_convalidacion (
    id_detalle_analisis BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    categoria_resultado VARCHAR(40) NOT NULL,
    observacion_resultado TEXT,
    id_analisis_convalidacion BIGINT NOT NULL,
    id_materia_curricular_origen BIGINT,
    id_materia_curricular_destino BIGINT,
    CONSTRAINT pk_detalle_analisis_convalidacion PRIMARY KEY (id_detalle_analisis),
    CONSTRAINT ck_detalle_analisis_convalidacion_referencia_principal CHECK (num_nonnulls(id_materia_curricular_origen, id_materia_curricular_destino) = 1)
);
COMMENT ON TABLE academico.detalle_analisis_convalidacion IS 'Categorías: potencialmente convalidable (destino), sin equivalencia identificada (origen), pendiente del plan destino (destino). Exactamente una referencia principal según categoría; versiones compatibles. Distinguir negativa explícita, ausencia y condición no verificable en motivo y referencias; no duplicar por intento ni por equivalencia.';
COMMENT ON COLUMN academico.detalle_analisis_convalidacion.id_detalle_analisis IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.detalle_analisis_convalidacion.categoria_resultado IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.detalle_analisis_convalidacion.observacion_resultado IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.detalle_analisis_convalidacion.id_analisis_convalidacion IS '67 · analisis_convalidacion.idAnalisisConvalidacion | Nulabilidad logica: No';
COMMENT ON COLUMN academico.detalle_analisis_convalidacion.id_materia_curricular_origen IS '58 · materia_curricular.idMateriaCurricular | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.detalle_analisis_convalidacion.id_materia_curricular_destino IS '58 · materia_curricular.idMateriaCurricular | Nulabilidad logica: Sí';

-- Tabla logica 69. actuacion_convalidacion
CREATE TABLE academico.actuacion_convalidacion (
    id_actuacion_convalidacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    tipo_actuacion VARCHAR(30) NOT NULL,
    resultado_documentado TEXT NOT NULL,
    fundamento TEXT,
    fecha_actuacion DATE NOT NULL,
    id_analisis_convalidacion BIGINT NOT NULL,
    id_cuenta_responsable BIGINT NOT NULL,
    id_archivo_probatorio BIGINT,
    CONSTRAINT pk_actuacion_convalidacion PRIMARY KEY (id_actuacion_convalidacion)
);
COMMENT ON TABLE academico.actuacion_convalidacion IS 'Valoración administrativa y resultado oficial documental como acontecimientos distintos. Director autorizado al confirmar; respaldo obligatorio para resultado oficial. No ejecutar migración ni registrar detalle oficial por materia. Preservar actos y evitar decisiones contradictorias; verificar análisis vigente.';
COMMENT ON COLUMN academico.actuacion_convalidacion.id_actuacion_convalidacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actuacion_convalidacion.tipo_actuacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actuacion_convalidacion.resultado_documentado IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actuacion_convalidacion.fundamento IS '— | Nulabilidad logica: Sí';
COMMENT ON COLUMN academico.actuacion_convalidacion.fecha_actuacion IS '— | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actuacion_convalidacion.id_analisis_convalidacion IS '67 · analisis_convalidacion.idAnalisisConvalidacion | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actuacion_convalidacion.id_cuenta_responsable IS '1 · cuenta_personal.idCuenta | Nulabilidad logica: No';
COMMENT ON COLUMN academico.actuacion_convalidacion.id_archivo_probatorio IS '13 · archivo_documental.idArchivo | Nulabilidad logica: Sí';

-- Tabla logica 70. analisis_tabla_equivalencias
CREATE TABLE academico.analisis_tabla_equivalencias (
    id_analisis_convalidacion BIGINT NOT NULL,
    id_tabla_equivalencias BIGINT NOT NULL,
    CONSTRAINT pk_analisis_tabla_equivalencias PRIMARY KEY (id_analisis_convalidacion, id_tabla_equivalencias)
);
COMMENT ON TABLE academico.analisis_tabla_equivalencias IS 'Conjuntos normativos efectivos, no todas las búsquedas. Análisis normativo completo con al menos uno; verificar vigencia y versiones. No resolver prelación automáticamente.';
COMMENT ON COLUMN academico.analisis_tabla_equivalencias.id_analisis_convalidacion IS '67 · analisis_convalidacion.idAnalisisConvalidacion | Nulabilidad logica: No';
COMMENT ON COLUMN academico.analisis_tabla_equivalencias.id_tabla_equivalencias IS '59 · tabla_equivalencias.idTablaEquivalencias | Nulabilidad logica: No';

-- Tabla logica 71. detalle_analisis_equivalencia
CREATE TABLE academico.detalle_analisis_equivalencia (
    id_detalle_analisis BIGINT NOT NULL,
    id_equivalencia_oficial BIGINT NOT NULL,
    CONSTRAINT pk_detalle_analisis_equivalencia PRIMARY KEY (id_detalle_analisis, id_equivalencia_oficial)
);
COMMENT ON TABLE academico.detalle_analisis_equivalencia IS 'Equivalencia debe pertenecer a conjunto normativo del análisis y corresponder a conclusión; positiva con fundamento verificable. Ausencia de regla no requiere FK ficticia. Varias reglas no duplican materia destino. SA-13: regla pertenece al conjunto de disposiciones efectivamente seleccionadas en tabla 70 para el análisis del detalle.';
COMMENT ON COLUMN academico.detalle_analisis_equivalencia.id_detalle_analisis IS '68 · detalle_analisis_convalidacion.idDetalleAnalisis | Nulabilidad logica: No';
COMMENT ON COLUMN academico.detalle_analisis_equivalencia.id_equivalencia_oficial IS '60 · equivalencia_oficial.idEquivalenciaOficial | Nulabilidad logica: No';

-- Tabla logica 95. escenario_demanda
CREATE TABLE academico.escenario_demanda (
    id_evaluacion_demanda BIGINT NOT NULL,
    numero_escenario INTEGER NOT NULL,
    capacidad_uniforme_grupo INTEGER,
    capacidades_grupo INTEGER[],
    observacion_escenario TEXT,
    CONSTRAINT pk_escenario_demanda PRIMARY KEY (id_evaluacion_demanda, numero_escenario),
    CONSTRAINT ck_escenario_demanda_numero_escenario CHECK (numero_escenario > 0),
    CONSTRAINT ck_escenario_demanda_capacidad_uniforme_grupo CHECK (capacidad_uniforme_grupo > 0),
    CONSTRAINT ck_escenario_demanda_alternativa CHECK (num_nonnulls(capacidad_uniforme_grupo, capacidades_grupo) = 1),
    CONSTRAINT ck_escenario_demanda_vector CHECK (CASE WHEN capacidades_grupo IS NULL THEN TRUE WHEN array_ndims(capacidades_grupo) = 1 AND cardinality(capacidades_grupo) > 0 THEN array_position(capacidades_grupo, NULL) IS NULL AND 0 < ALL (capacidades_grupo) ELSE FALSE END)
);
COMMENT ON TABLE academico.escenario_demanda IS 'PK evaluación + número positivo; exactamente una de capacidadUniformeGrupo o capacidadesGrupo; enteros positivos y vector no vacío, sin NULL internos. Resultados derivados; vector solo parámetro de simulación. SA-11: vector unidimensional de capacidades hipotéticas positivas, no vacío y sin NULL; exactamente uno de capacidad uniforme o vector. Documentar excepción analítica 1FN, no grupos reales.';
COMMENT ON COLUMN academico.escenario_demanda.id_evaluacion_demanda IS 'Evaluación base que conserva insumos. | Nulabilidad logica: No';
COMMENT ON COLUMN academico.escenario_demanda.numero_escenario IS 'Numeración positiva dentro de evaluación. | Nulabilidad logica: No';
COMMENT ON COLUMN academico.escenario_demanda.capacidad_uniforme_grupo IS 'Supuesto uniforme entero positivo. | Nulabilidad logica: Sí — exactamente uno de capacidadUniformeGrupo y capacidadesGrupo';
COMMENT ON COLUMN academico.escenario_demanda.capacidades_grupo IS 'Vector tipado del escenario heterogéneo; no grupos reales; validar 1FN según dominio. | Nulabilidad logica: Sí — exactamente uno de capacidadUniformeGrupo y capacidadesGrupo';
COMMENT ON COLUMN academico.escenario_demanda.observacion_escenario IS 'Contexto explicativo del escenario. | Nulabilidad logica: Sí';


-- M04 / TRANSVERSAL

-- Tabla logica 72. procesamiento_documental
CREATE TABLE transversal.procesamiento_documental (
    id_procesamiento_documental BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    estado_procesamiento VARCHAR(30) NOT NULL,
    metodo_extraccion VARCHAR(40),
    fecha_inicio TIMESTAMPTZ NOT NULL,
    fecha_finalizacion TIMESTAMPTZ,
    referencia_procesador TEXT,
    detalle_incidencia TEXT,
    fecha_habilitacion_recuperacion TIMESTAMPTZ,
    fecha_deshabilitacion_recuperacion TIMESTAMPTZ,
    id_archivo BIGINT NOT NULL,
    CONSTRAINT pk_procesamiento_documental PRIMARY KEY (id_procesamiento_documental),
    CONSTRAINT ck_procesamiento_documental_fecha_finalizacion CHECK (fecha_finalizacion >= fecha_inicio),
    CONSTRAINT ck_procesamiento_documental_fecha_habilitacion_recuperacion CHECK (fecha_habilitacion_recuperacion >= fecha_finalizacion),
    CONSTRAINT ck_procesamiento_documental_fecha_deshabilitacion_recuperacion CHECK (fecha_deshabilitacion_recuperacion >= fecha_habilitacion_recuperacion),
    CONSTRAINT ck_procesamiento_documental_habilitacion_finalizada CHECK (fecha_habilitacion_recuperacion IS NULL OR fecha_finalizacion IS NOT NULL),
    CONSTRAINT ck_procesamiento_documental_deshabilitacion_previa CHECK (fecha_deshabilitacion_recuperacion IS NULL OR fecha_habilitacion_recuperacion IS NOT NULL)
);
COMMENT ON TABLE transversal.procesamiento_documental IS 'Fechas ordenadas; método al ejecutar, finalización al terminar; habilitar solo extracción recuperable con fragmentos; sustitución atómica; un fallo no deshabilita automáticamente el anterior válido. Archivo inmutable en contenido. La habilitación no concede permiso. Cardinalidad archivo 1 → 0..N procesamientos; cada procesamiento tiene exactamente un archivo, FK obligatoria no UQ individual. Procesar varios archivos genera ejecuciones individuales; no requiere asociación N:M.';
COMMENT ON COLUMN transversal.procesamiento_documental.id_procesamiento_documental IS 'Identidad estable del registro. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.procesamiento_documental.estado_procesamiento IS 'Situación técnica real del procesamiento. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.procesamiento_documental.metodo_extraccion IS 'Mecanismo efectivamente utilizado. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.procesamiento_documental.fecha_inicio IS 'Instante de inicio del procesamiento. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.procesamiento_documental.fecha_finalizacion IS 'Instante de finalización o fallo. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.procesamiento_documental.referencia_procesador IS 'Versión o configuración técnica relevante. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.procesamiento_documental.detalle_incidencia IS 'Incidencia o limitación de extracción. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.procesamiento_documental.fecha_habilitacion_recuperacion IS 'Habilitación del resultado para recuperación. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.procesamiento_documental.fecha_deshabilitacion_recuperacion IS 'Fin de habilitación del resultado. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.procesamiento_documental.id_archivo IS 'Fuente documental original. → 13 archivo_documental.idArchivo | Nulabilidad logica: No';

-- Tabla logica 73. fragmento_documental
CREATE TABLE transversal.fragmento_documental (
    id_fragmento_documental BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    orden_fragmento INTEGER NOT NULL,
    contenido_texto TEXT NOT NULL,
    referencia_ubicacion_origen TEXT NOT NULL,
    id_procesamiento_documental BIGINT NOT NULL,
    CONSTRAINT pk_fragmento_documental PRIMARY KEY (id_fragmento_documental),
    CONSTRAINT uq_fragmento_documental_id_procesamiento_documental__8a91a5a418 UNIQUE (id_procesamiento_documental, orden_fragmento),
    CONSTRAINT ck_fragmento_documental_orden_fragmento CHECK (orden_fragmento > 0),
    CONSTRAINT ck_fragmento_documental_texto CHECK (btrim(contenido_texto) <> '')
);
COMMENT ON TABLE transversal.fragmento_documental IS 'Orden positivo y único; texto no vacío; ubicación verificable. Fragmentos citados no se modifican; nuevo procesamiento genera otros fragmentos. Filtrar por permisos antes de recuperar y al abrir.';
COMMENT ON COLUMN transversal.fragmento_documental.id_fragmento_documental IS 'Identidad estable para citar un fragmento. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.fragmento_documental.orden_fragmento IS 'Posición dentro del procesamiento. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.fragmento_documental.contenido_texto IS 'Texto recuperable extraído. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.fragmento_documental.referencia_ubicacion_origen IS 'Página, hoja, fila, sección o intervalo verificable. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.fragmento_documental.id_procesamiento_documental IS 'Procesamiento que produjo el fragmento. → 72 procesamiento_documental.idProcesamientoDocumental | Nulabilidad logica: No';

-- Tabla logica 74. notificacion
CREATE TABLE transversal.notificacion (
    id_notificacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    titulo TEXT NOT NULL,
    mensaje TEXT NOT NULL,
    fecha_generacion TIMESTAMPTZ NOT NULL,
    fecha_lectura TIMESTAMPTZ,
    referencia_acontecimiento VARCHAR(250) NOT NULL,
    tipo_notificacion VARCHAR(50) NOT NULL,
    id_cuenta_destinataria BIGINT NOT NULL,
    CONSTRAINT pk_notificacion PRIMARY KEY (id_notificacion),
    CONSTRAINT uq_notificacion_referencia_acontecimiento_tipo_notif_29fba23ea3 UNIQUE (referencia_acontecimiento, tipo_notificacion, id_cuenta_destinataria),
    CONSTRAINT ck_notificacion_fecha_lectura CHECK (fecha_lectura >= fecha_generacion)
);
COMMENT ON TABLE transversal.notificacion IS 'Una notificación por clave compuesta del aviso 96 (UQ conjunta); sin tipo/id recurso duplicados. Referencia canónica resoluble; autorización vigente, contenido generado protegido y lectura propia.';
COMMENT ON COLUMN transversal.notificacion.id_notificacion IS 'Identidad estable del registro. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.notificacion.titulo IS 'Encabezado mínimo permitido. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.notificacion.mensaje IS 'Contenido informativo permitido. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.notificacion.fecha_generacion IS 'Instante de generación. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.notificacion.fecha_lectura IS 'Lectura actual; NULL significa no leída. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.notificacion.referencia_acontecimiento IS 'Parte FK1 y UQ1 conjuntas hacia aviso_pendiente. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.notificacion.tipo_notificacion IS 'Parte FK1 y UQ1 conjuntas; regla de aviso. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.notificacion.id_cuenta_destinataria IS 'Parte FK1 y UQ1 conjuntas; destino original. | Nulabilidad logica: No';

-- Tabla logica 75. suscripcion_push
CREATE TABLE transversal.suscripcion_push (
    id_suscripcion_push BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    referencia_suscripcion VARCHAR(128) NOT NULL,
    datos_suscripcion BYTEA,
    fecha_autorizacion TIMESTAMPTZ NOT NULL,
    fecha_expiracion TIMESTAMPTZ,
    fecha_revocacion TIMESTAMPTZ,
    id_cuenta BIGINT NOT NULL,
    CONSTRAINT pk_suscripcion_push PRIMARY KEY (id_suscripcion_push),
    CONSTRAINT ck_suscripcion_push_fecha_expiracion CHECK (fecha_expiracion >= fecha_autorizacion),
    CONSTRAINT ck_suscripcion_push_fecha_revocacion CHECK (fecha_revocacion >= fecha_autorizacion)
);
COMMENT ON TABLE transversal.suscripcion_push IS 'Autorización expresa; material cifrado requerido mientras habilitada, puede purgarse al revocar según retención; expiración/revocación coherentes. Un destino técnico no activo simultáneamente para cuentas incompatibles. Cambio de propietario crea nuevo registro, no reasignación histórica.';
COMMENT ON COLUMN transversal.suscripcion_push.id_suscripcion_push IS 'Identidad estable del registro. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.suscripcion_push.referencia_suscripcion IS 'Huella estable del destino técnico; no contiene secretos. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.suscripcion_push.datos_suscripcion IS 'Material técnico protegido (cifrado); obligatorio mientras esté habilitada. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.suscripcion_push.fecha_autorizacion IS 'Momento de autorización del navegador. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.suscripcion_push.fecha_expiracion IS 'Expiración conocida, cuando exista. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.suscripcion_push.fecha_revocacion IS 'Revocación de autorización o baja del destino. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.suscripcion_push.id_cuenta IS 'Cuenta propietaria de la suscripción. → 01 cuenta_personal.idCuenta | Nulabilidad logica: No';

-- Tabla logica 76. entrega_notificacion
CREATE TABLE transversal.entrega_notificacion (
    id_entrega_notificacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    canal_entrega VARCHAR(20) NOT NULL,
    numero_intento INTEGER NOT NULL,
    estado_entrega VARCHAR(30) NOT NULL,
    fecha_solicitud_envio TIMESTAMPTZ,
    fecha_resultado TIMESTAMPTZ,
    referencia_proveedor TEXT,
    referencia_destino VARCHAR(128),
    detalle_fallo TEXT,
    id_notificacion BIGINT NOT NULL,
    id_suscripcion_push BIGINT,
    CONSTRAINT pk_entrega_notificacion PRIMARY KEY (id_entrega_notificacion),
    CONSTRAINT ck_entrega_notificacion_numero_intento CHECK (numero_intento > 0),
    CONSTRAINT ck_entrega_notificacion_fecha_resultado CHECK (fecha_resultado >= fecha_solicitud_envio),
    CONSTRAINT ck_entrega_notificacion_destino CHECK ((canal_entrega = 'CORREO' AND referencia_destino IS NOT NULL AND id_suscripcion_push IS NULL) OR (canal_entrega = 'PUSH' AND referencia_destino IS NULL AND id_suscripcion_push IS NOT NULL))
);
COMMENT ON TABLE transversal.entrega_notificacion IS 'Canal correo exige huella destino y sin FK push; push exige FK push y sin huella correo. Suscripción pertenece al destinatario; revalidar permiso y destino verificado antes de cada envío. Intentos positivos; fechas coherentes; distinguir aceptado, confirmado, fallo, desconocido. No reenviar incertidumbre sin política. No modifica lectura. SA-16: preparar intentos externos durables en la transacción de generación de 74 o mediante mecanismo recuperable determinista; distinguir pendiente, solicitado, aceptado, confirmado, fallido, indeterminado y suprimido.';
COMMENT ON COLUMN transversal.entrega_notificacion.id_entrega_notificacion IS 'Identidad estable del registro. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.entrega_notificacion.canal_entrega IS 'Canal externo: correo o push. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.entrega_notificacion.numero_intento IS 'Secuencia de intentos por aviso, canal y destino. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.entrega_notificacion.estado_entrega IS 'Resultado disponible: pendiente, aceptado, confirmado, fallido, desconocido, etc. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.entrega_notificacion.fecha_solicitud_envio IS 'Instante de solicitud al proveedor. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.entrega_notificacion.fecha_resultado IS 'Instante del resultado disponible. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.entrega_notificacion.referencia_proveedor IS 'Identidad devuelta por el proveedor, si existe. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.entrega_notificacion.referencia_destino IS 'Huella protegida del destino de correo utilizado. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.entrega_notificacion.detalle_fallo IS 'Incidencia o motivo técnico pertinente. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.entrega_notificacion.id_notificacion IS 'Aviso interno del intento. → 74 notificacion.idNotificacion | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.entrega_notificacion.id_suscripcion_push IS 'Suscripción usada en el canal push. → 75 suscripcion_push.idSuscripcionPush | Nulabilidad logica: Sí, condicional';

-- Tabla logica 77. publicacion_institucional
CREATE TABLE transversal.publicacion_institucional (
    id_publicacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_creacion TIMESTAMPTZ NOT NULL,
    id_cuenta_creadora BIGINT NOT NULL,
    CONSTRAINT pk_publicacion_institucional PRIMARY KEY (id_publicacion)
);
COMMENT ON TABLE transversal.publicacion_institucional IS 'Crear publicación y borrador inicial coherentemente en una transacción; al menos una versión. No repetir título ni estado público.';
COMMENT ON COLUMN transversal.publicacion_institucional.id_publicacion IS 'Identidad común de las versiones. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.publicacion_institucional.fecha_creacion IS 'Instante de creación de la publicación. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.publicacion_institucional.id_cuenta_creadora IS 'Cuenta que inicia la publicación. → 01 cuenta_personal.idCuenta | Nulabilidad logica: No';

-- Tabla logica 78. version_publicacion
CREATE TABLE transversal.version_publicacion (
    id_version_publicacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    numero_version INTEGER NOT NULL,
    numero_revision_borrador INTEGER NOT NULL,
    tipo_publicacion VARCHAR(50) NOT NULL,
    titulo TEXT NOT NULL,
    contenido TEXT,
    vigencia_desde TIMESTAMPTZ,
    vigencia_hasta TIMESTAMPTZ,
    modalidad_academica VARCHAR(30),
    tipo_solicitud_listado VARCHAR(60),
    fecha_preparacion TIMESTAMPTZ NOT NULL,
    fecha_conformidad_resultados TIMESTAMPTZ,
    fecha_publicacion TIMESTAMPTZ,
    fecha_sustitucion TIMESTAMPTZ,
    fecha_retiro TIMESTAMPTZ,
    id_publicacion BIGINT NOT NULL,
    id_periodo_academico BIGINT,
    id_cuenta_preparadora BIGINT NOT NULL,
    id_cuenta_validadora_resultados BIGINT,
    id_cuenta_publicadora BIGINT,
    id_cuenta_retiro BIGINT,
    CONSTRAINT pk_version_publicacion PRIMARY KEY (id_version_publicacion),
    CONSTRAINT uq_version_publicacion_id_publicacion_numero_version UNIQUE (id_publicacion, numero_version),
    CONSTRAINT ck_version_publicacion_vigencia_hasta CHECK (vigencia_hasta >= vigencia_desde),
    CONSTRAINT ck_version_publicacion_numero_version CHECK (numero_version > 0),
    CONSTRAINT ck_version_publicacion_numero_revision_borrador CHECK (numero_revision_borrador > 0),
    CONSTRAINT ck_version_publicacion_fecha_conformidad_resultados_par CHECK ((fecha_conformidad_resultados IS NULL) = (id_cuenta_validadora_resultados IS NULL)),
    CONSTRAINT ck_version_publicacion_fecha_publicacion_par CHECK ((fecha_publicacion IS NULL) = (id_cuenta_publicadora IS NULL)),
    CONSTRAINT ck_version_publicacion_fecha_retiro_par CHECK ((fecha_retiro IS NULL) = (id_cuenta_retiro IS NULL)),
    CONSTRAINT ck_version_publicacion_fecha_conformidad_resultados CHECK (fecha_conformidad_resultados >= fecha_preparacion),
    CONSTRAINT ck_version_publicacion_fecha_publicacion CHECK (fecha_publicacion >= fecha_preparacion),
    CONSTRAINT ck_version_publicacion_fecha_sustitucion CHECK (fecha_sustitucion >= fecha_publicacion),
    CONSTRAINT ck_version_publicacion_fecha_sustitucion_publicada CHECK (fecha_sustitucion IS NULL OR fecha_publicacion IS NOT NULL),
    CONSTRAINT ck_version_publicacion_fecha_retiro CHECK (fecha_retiro >= fecha_publicacion),
    CONSTRAINT ck_version_publicacion_fecha_retiro_publicada CHECK (fecha_retiro IS NULL OR fecha_publicacion IS NOT NULL),
    CONSTRAINT ck_version_publicacion_retiro_sustitucion CHECK (fecha_retiro IS NULL OR fecha_sustitucion IS NULL)
);
COMMENT ON TABLE transversal.version_publicacion IS 'Versiones y revisiones positivas; vigencia ordenada; fecha/autor de publicación, retiro y conformidad aparecen en pares; sustitución y retiro coherentes y no simultáneos; borrador privado; contenido o adjuntos según tipo. Listados: periodo, tipo, modalidad aplicable, conformidad del Director sobre selección y datos exactos, revalidar aceptación y datos permitidos. Invalidar conformidad al cambiar alcance, selección o campos; revalidar fuente y contenido exactos al confirmar. Congelar versión y asociaciones; sustituir atómicamente. No reactivar versión histórica al retirar vigente. Conformidad directa del Director para conjunto exacto de resultados; personal autorizado puede publicar. Congelar versión autorizada, no exponer datos privados ni regenerar nombre histórico. SA-17: conservar representación pública exacta; una modificación invalida conformidad, incluidos nombres/campos autorizados.';
COMMENT ON COLUMN transversal.version_publicacion.id_version_publicacion IS 'Identidad estable del registro. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion.numero_version IS 'Edición de la publicación. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion.numero_revision_borrador IS 'Control de cambios concurrentes del borrador. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion.tipo_publicacion IS 'Tipo de contenido público admitido. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion.titulo IS 'Título del contenido preparado. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion.contenido IS 'Texto autorizado según el tipo de publicación. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.vigencia_desde IS 'Inicio de vigencia, si aplica. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.vigencia_hasta IS 'Fin de vigencia, si aplica. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.modalidad_academica IS 'Alcance del listado o contenido cuando corresponda. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.tipo_solicitud_listado IS 'Tipo de solicitud cuyos resultados se difunden. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.fecha_preparacion IS 'Instante de preparación. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion.fecha_conformidad_resultados IS 'Conformidad del Director sobre la selección y datos exactos. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.fecha_publicacion IS 'Instante de autorización y difusión efectiva. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.fecha_sustitucion IS 'Instante de sustitución por otra versión autorizada. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.fecha_retiro IS 'Instante de retiro de acceso público. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.id_publicacion IS 'Publicación de la que depende la versión. → 77 publicacion_institucional.idPublicacion | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion.id_periodo_academico IS 'Periodo del contenido/listado cuando corresponda. → 44 periodo_academico.idPeriodoAcademico | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.id_cuenta_preparadora IS 'Cuenta que prepara el borrador. → 01 cuenta_personal.idCuenta | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion.id_cuenta_validadora_resultados IS 'Director que da conformidad a los resultados. → 01 cuenta_personal.idCuenta | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.id_cuenta_publicadora IS 'Cuenta que autoriza y publica. → 01 cuenta_personal.idCuenta | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.version_publicacion.id_cuenta_retiro IS 'Cuenta que ejecuta el retiro. → 01 cuenta_personal.idCuenta | Nulabilidad logica: Sí, condicional';

-- Tabla logica 79. version_publicacion_archivo
CREATE TABLE transversal.version_publicacion_archivo (
    id_version_publicacion BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    orden_archivo INTEGER NOT NULL,
    CONSTRAINT pk_version_publicacion_archivo PRIMARY KEY (id_version_publicacion, id_archivo),
    CONSTRAINT uq_version_publicacion_archivo_id_version_publicacio_52165d3ed0 UNIQUE (id_version_publicacion, orden_archivo),
    CONSTRAINT ck_version_publicacion_archivo_orden_archivo CHECK (orden_archivo > 0)
);
COMMENT ON TABLE transversal.version_publicacion_archivo IS 'Orden positivo; material expresamente aprobado; inmutable una vez publicado. Acceso directo comprueba versión, vigencia y archivo; retirar revoca esa autorización, no otros usos autorizados. No enlaces públicos directos a almacenamiento privado.';
COMMENT ON COLUMN transversal.version_publicacion_archivo.id_version_publicacion IS 'Versión que autoriza el adjunto. → 78 version_publicacion.idVersionPublicacion | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion_archivo.id_archivo IS 'Documento o imagen expresamente autorizado. → 13 archivo_documental.idArchivo | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.version_publicacion_archivo.orden_archivo IS 'Secuencia de presentación de los adjuntos. | Nulabilidad logica: No';

-- Tabla logica 80. detalle_publicacion_resultado
CREATE TABLE transversal.detalle_publicacion_resultado (
    id_version_publicacion BIGINT NOT NULL,
    id_solicitud_estudiantil BIGINT NOT NULL,
    CONSTRAINT pk_detalle_publicacion_resultado PRIMARY KEY (id_version_publicacion, id_solicitud_estudiantil)
);
COMMENT ON TABLE transversal.detalle_publicacion_resultado IS 'FK a decisión registrada (tabla 17), no garantiza aceptación. Verificar aceptación, categoría, periodo/modalidad, campos y selección exacta antes de publicar. Correspondencia entre selección y PDF/imagen verificada; conservar archivo exacto. Asociación privada, sin consulta pública de expediente. Corrección posterior exige revisión de publicación.';
COMMENT ON COLUMN transversal.detalle_publicacion_resultado.id_version_publicacion IS 'Versión del listado de resultados. → 78 version_publicacion.idVersionPublicacion | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.detalle_publicacion_resultado.id_solicitud_estudiantil IS 'Decisión estudiantil seleccionada, no expediente público. → 17 decision_solicitud_estudiantil.idSolicitudEstudiantil | Nulabilidad logica: No';

-- Tabla logica 81. importacion_institucional
CREATE TABLE transversal.importacion_institucional (
    id_importacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    tipo_registro_destino VARCHAR(60) NOT NULL,
    referencia_version_esquema VARCHAR(100) NOT NULL,
    contexto_importacion JSONB,
    estado_importacion VARCHAR(30) NOT NULL,
    numero_revision INTEGER NOT NULL,
    fecha_creacion TIMESTAMPTZ NOT NULL,
    fecha_confirmacion TIMESTAMPTZ,
    fecha_finalizacion TIMESTAMPTZ,
    fecha_cancelacion TIMESTAMPTZ,
    detalle_incidencia TEXT,
    id_archivo_fuente BIGINT NOT NULL,
    id_cuenta_iniciadora BIGINT NOT NULL,
    id_cuenta_confirmante BIGINT,
    CONSTRAINT pk_importacion_institucional PRIMARY KEY (id_importacion),
    CONSTRAINT ck_importacion_institucional_numero_revision CHECK (numero_revision > 0),
    CONSTRAINT ck_importacion_institucional_fecha_confirmacion_par CHECK ((fecha_confirmacion IS NULL) = (id_cuenta_confirmante IS NULL)),
    CONSTRAINT ck_importacion_institucional_fecha_confirmacion CHECK (fecha_confirmacion >= fecha_creacion),
    CONSTRAINT ck_importacion_institucional_fecha_cancelacion CHECK (fecha_cancelacion >= fecha_creacion),
    CONSTRAINT ck_importacion_institucional_fecha_finalizacion CHECK (fecha_finalizacion >= fecha_creacion),
    CONSTRAINT ck_importacion_institucional_cancelacion_confirmacion CHECK (fecha_cancelacion IS NULL OR fecha_confirmacion IS NULL)
);
COMMENT ON TABLE transversal.importacion_institucional IS 'Revisión positiva; cambios de contexto/unidades incrementan revisión; confirmar versión exacta y congelar. Fechas y cuenta confirmante coherentes; cancelar solo antes de confirmar; conservar fuente incluso si falla extracción o se cancela. Estados reales, no éxito completo si hay fallos. Esquema controlado y versionado; revalidar permisos y duplicidad.';
COMMENT ON COLUMN transversal.importacion_institucional.id_importacion IS 'Identidad estable del registro. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.importacion_institucional.tipo_registro_destino IS 'Esquema de destino admitido, no nombre SQL libre. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.importacion_institucional.referencia_version_esquema IS 'Versión del esquema aplicado. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.importacion_institucional.contexto_importacion IS 'Parámetros específicos del esquema de destino. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.importacion_institucional.estado_importacion IS 'Situación de la tarea. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.importacion_institucional.numero_revision IS 'Revisión exacta de la vista previa. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.importacion_institucional.fecha_creacion IS 'Instante de creación de la tarea. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.importacion_institucional.fecha_confirmacion IS 'Confirmación de revisión y operaciones. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.importacion_institucional.fecha_finalizacion IS 'Finalización de ejecución o procesamiento fallido. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.importacion_institucional.fecha_cancelacion IS 'Cancelación antes de confirmar. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.importacion_institucional.detalle_incidencia IS 'Incidencias generales de la tarea. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.importacion_institucional.id_archivo_fuente IS 'Archivo original de importación. → 13 archivo_documental.idArchivo | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.importacion_institucional.id_cuenta_iniciadora IS 'Cuenta que inicia la tarea. → 01 cuenta_personal.idCuenta | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.importacion_institucional.id_cuenta_confirmante IS 'Cuenta que confirma la incorporación. → 01 cuenta_personal.idCuenta | Nulabilidad logica: Sí, condicional';

-- Tabla logica 82. unidad_importacion
CREATE TABLE transversal.unidad_importacion (
    id_unidad_importacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    numero_unidad INTEGER NOT NULL,
    referencia_ubicacion_origen TEXT NOT NULL,
    datos_originales JSONB NOT NULL,
    datos_interpretados JSONB,
    incidencias_validacion JSONB,
    operacion_propuesta VARCHAR(20),
    estado_unidad VARCHAR(30) NOT NULL,
    referencia_coincidencia VARCHAR(250),
    fecha_resultado TIMESTAMPTZ,
    detalle_resultado TEXT,
    id_importacion BIGINT NOT NULL,
    CONSTRAINT pk_unidad_importacion PRIMARY KEY (id_unidad_importacion),
    CONSTRAINT uq_unidad_importacion_id_importacion_numero_unidad UNIQUE (id_importacion, numero_unidad),
    CONSTRAINT ck_unidad_importacion_numero_unidad CHECK (numero_unidad > 0)
);
COMMENT ON TABLE transversal.unidad_importacion IS 'Número positivo; valores originales inmutables, ubicación por campo dentro de JSONB; interpretación y exclusión explícita; no incorporar datos inválidos. Corrección exige coincidencia inequívoca y permisos. Tras confirmar no editar ni reejecutar unidad ya incorporada. Una unidad atómica excluida/fallida no tiene resultados. No duplicar contadores. SA-18: unidad confirmada no repite efecto; registro de negocio y resultado 83 en misma transacción.';
COMMENT ON COLUMN transversal.unidad_importacion.id_unidad_importacion IS 'Identidad estable del registro. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.unidad_importacion.numero_unidad IS 'Identidad ordinal en la tarea. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.unidad_importacion.referencia_ubicacion_origen IS 'Ubicación de la unidad en el documento. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.unidad_importacion.datos_originales IS 'Valores extraídos y ubicación por campo; no se sobrescriben. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.unidad_importacion.datos_interpretados IS 'Valores corregidos y candidatos según esquema controlado. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.unidad_importacion.incidencias_validacion IS 'Errores, advertencias y limitaciones por campo. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.unidad_importacion.operacion_propuesta IS 'Crear, corregir o excluir de forma explícita. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.unidad_importacion.estado_unidad IS 'Situación de revisión o ejecución. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.unidad_importacion.referencia_coincidencia IS 'Referencia canónica al principal registro seleccionado para corrección. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.unidad_importacion.fecha_resultado IS 'Instante de resultado de la unidad. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.unidad_importacion.detalle_resultado IS 'Motivo de fallo o información pertinente. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.unidad_importacion.id_importacion IS 'Tarea de importación de la unidad. → 81 importacion_institucional.idImportacion | Nulabilidad logica: No';

-- Tabla logica 83. resultado_importacion_recurso
CREATE TABLE transversal.resultado_importacion_recurso (
    id_unidad_importacion BIGINT NOT NULL,
    tipo_recurso VARCHAR(60) NOT NULL,
    id_recurso VARCHAR(250) NOT NULL,
    operacion_realizada VARCHAR(20) NOT NULL,
    CONSTRAINT pk_resultado_importacion_recurso PRIMARY KEY (id_unidad_importacion, tipo_recurso, id_recurso)
);
COMMENT ON TABLE transversal.resultado_importacion_recurso IS 'Solo recursos efectivamente creados/corregidos; una operación neta por recurso/unidad. Registrar misma transacción que destino. Identidad canónica acotada, incluso claves compuestas; tipos permitidos y existencia verificados, proteger referencias ante borrado. No incluye registros meramente consultados/reutilizados.';
COMMENT ON COLUMN transversal.resultado_importacion_recurso.id_unidad_importacion IS 'Unidad que produjo la modificación. → 82 unidad_importacion.idUnidadImportacion | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.resultado_importacion_recurso.tipo_recurso IS 'Tipo de recurso admitido por el esquema. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.resultado_importacion_recurso.id_recurso IS 'Identidad canónica del recurso efectivamente creado o corregido. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.resultado_importacion_recurso.operacion_realizada IS 'Operación neta efectivamente realizada. | Nulabilidad logica: No';

-- Tabla logica 96. aviso_pendiente
CREATE TABLE transversal.aviso_pendiente (
    referencia_acontecimiento VARCHAR(250) NOT NULL,
    tipo_notificacion VARCHAR(50) NOT NULL,
    id_cuenta_destinataria BIGINT NOT NULL,
    fecha_creacion TIMESTAMPTZ NOT NULL,
    estado_procesamiento VARCHAR(30) NOT NULL,
    numero_intentos INTEGER NOT NULL,
    fecha_proximo_intento TIMESTAMPTZ,
    fecha_finalizacion TIMESTAMPTZ,
    detalle_incidencia TEXT,
    canal_complementario VARCHAR(20) NOT NULL,
    CONSTRAINT pk_aviso_pendiente PRIMARY KEY (referencia_acontecimiento, tipo_notificacion, id_cuenta_destinataria),
    CONSTRAINT ck_aviso_pendiente_numero_intentos CHECK (numero_intentos >= 0),
    CONSTRAINT ck_aviso_pendiente_fecha_proximo_intento CHECK (fecha_proximo_intento >= fecha_creacion),
    CONSTRAINT ck_aviso_pendiente_fecha_finalizacion CHECK (fecha_finalizacion >= fecha_creacion)
);
COMMENT ON TABLE transversal.aviso_pendiente IS 'PK natural acontecimiento + tipo + destinatario. Registro atómico con acontecimiento; referencia canónica durable; conservar destinatario y canal; revalidar permisos; generación 74 y finalización atómicas; reintentos/supresión separados de entregas 76. SA-14/15: fechaCreacion propia de obligación, no del acontecimiento; referencia canónica con espacio de nombres controlado, existencia, inmutabilidad, evidencia mínima y retención coordinada; verificar antes de comunicar. Preparar entregas durables 76.';
COMMENT ON COLUMN transversal.aviso_pendiente.referencia_acontecimiento IS 'Referencia canónica estable a hecho verificable e inmutable. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.aviso_pendiente.tipo_notificacion IS 'Código controlado de regla de aviso. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.aviso_pendiente.id_cuenta_destinataria IS 'Destinatario concreto preservado al ocurrir el hecho. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.aviso_pendiente.fecha_creacion IS 'Instante de registro del trabajo recuperable. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.aviso_pendiente.estado_procesamiento IS 'Estado de generación o supresión, separado de entrega externa. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.aviso_pendiente.numero_intentos IS 'Intentos de generación interna, no de correo o push. | Nulabilidad logica: No';
COMMENT ON COLUMN transversal.aviso_pendiente.fecha_proximo_intento IS 'Próximo intento recuperable. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.aviso_pendiente.fecha_finalizacion IS 'Instante de conclusión del trabajo. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.aviso_pendiente.detalle_incidencia IS 'Motivo de fallo o supresión sin datos sensibles. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN transversal.aviso_pendiente.canal_complementario IS 'Configuración externa del aviso; dominio controlado. | Nulabilidad logica: No';


-- M05 / ASISTENCIA

-- Tabla logica 84. conversacion
CREATE TABLE asistencia.conversacion (
    id_conversacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    titulo_conversacion TEXT NOT NULL,
    fecha_creacion TIMESTAMPTZ NOT NULL,
    id_cuenta BIGINT NOT NULL,
    CONSTRAINT pk_conversacion PRIMARY KEY (id_conversacion)
);
COMMENT ON TABLE asistencia.conversacion IS 'Cuenta obligatoria; historial privado; título generado no debe revelar datos restringidos; última actividad derivada de mensajes.';
COMMENT ON COLUMN asistencia.conversacion.id_conversacion IS 'Identidad estable de la conversación. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.conversacion.titulo_conversacion IS 'Identificación en el historial privado; título no único. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.conversacion.fecha_creacion IS 'Instante de creación. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.conversacion.id_cuenta IS 'Propietario individual de la conversación. → 01 cuenta_personal.idCuenta | Nulabilidad logica: No';

-- Tabla logica 85. mensaje_conversacion
CREATE TABLE asistencia.mensaje_conversacion (
    id_mensaje BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    numero_mensaje INTEGER NOT NULL,
    tipo_emisor VARCHAR(20) NOT NULL,
    contenido_mensaje TEXT NOT NULL,
    canal_entrada VARCHAR(10),
    ambito_consulta VARCHAR(30),
    fecha_mensaje TIMESTAMPTZ NOT NULL,
    referencia_modelo TEXT,
    id_conversacion BIGINT NOT NULL,
    id_mensaje_respondido BIGINT,
    CONSTRAINT pk_mensaje_conversacion PRIMARY KEY (id_mensaje),
    CONSTRAINT uq_mensaje_conversacion_id_conversacion_numero_mensaje UNIQUE (id_conversacion, numero_mensaje),
    CONSTRAINT ck_mensaje_conversacion_numero_mensaje CHECK (numero_mensaje > 0),
    CONSTRAINT ck_mensaje_conversacion_texto CHECK (btrim(contenido_mensaje) <> ''),
    CONSTRAINT ck_mensaje_conversacion_respuesta_distinta CHECK (id_mensaje_respondido IS NULL OR id_mensaje_respondido <> id_mensaje)
);
COMMENT ON TABLE asistencia.mensaje_conversacion IS 'Orden positivo, asignado consistentemente; respuesta apunta a mensaje anterior de la misma conversación, sin ciclos. Canal obligatorio para usuario; modelo si se generó mediante IA; ámbito clasificado cuando proceda. Texto final no vacío; voz revisada; fallo como aviso del sistema; no persistir parcial como definitivo.';
COMMENT ON COLUMN asistencia.mensaje_conversacion.id_mensaje IS 'Identidad de cada intervención. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.mensaje_conversacion.numero_mensaje IS 'Secuencia inequívoca dentro de la conversación. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.mensaje_conversacion.tipo_emisor IS 'Distingue usuario, asistente y aviso del sistema. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.mensaje_conversacion.contenido_mensaje IS 'Texto definitivo, incluida transcripción revisada. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.mensaje_conversacion.canal_entrada IS 'Canal texto o voz del mensaje del usuario. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.mensaje_conversacion.ambito_consulta IS 'Clasificación controlada de ámbitos y combinaciones autorizadas. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.mensaje_conversacion.fecha_mensaje IS 'Instante de registro de la intervención. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.mensaje_conversacion.referencia_modelo IS 'Identifica el modelo efectivamente utilizado cuando corresponde. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.mensaje_conversacion.id_conversacion IS 'Conversación a la que pertenece. → 84 conversacion.idConversacion | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.mensaje_conversacion.id_mensaje_respondido IS 'Intervención anterior de la misma conversación. → 85 mensaje_conversacion.idMensaje | Nulabilidad logica: Sí, condicional';

-- Tabla logica 86. archivo_conversacional
CREATE TABLE asistencia.archivo_conversacional (
    id_archivo BIGINT NOT NULL,
    id_conversacion BIGINT NOT NULL,
    CONSTRAINT pk_archivo_conversacional PRIMARY KEY (id_archivo)
);
COMMENT ON TABLE asistencia.archivo_conversacional IS 'Creación de archivo y propiedad privada coordinadas; procedenciaArchivo distingue origen conversacional; excluir de índice institucional, publicación e importación automática. Verificar contexto aun al reprocesar; transferencia institucional mediante CU-30 o CU autorizado y nueva identidad documental; no reutilizar identidad privada entre conversaciones.';
COMMENT ON COLUMN asistencia.archivo_conversacional.id_archivo IS 'Identidad documental heredada; no requiere ID artificial. → 13 archivo_documental.idArchivo | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.archivo_conversacional.id_conversacion IS 'Conversación propietaria del archivo local privado. → 84 conversacion.idConversacion | Nulabilidad logica: No';

-- Tabla logica 87. mensaje_archivo
CREATE TABLE asistencia.mensaje_archivo (
    id_mensaje BIGINT NOT NULL,
    id_archivo BIGINT NOT NULL,
    CONSTRAINT pk_mensaje_archivo PRIMARY KEY (id_mensaje, id_archivo)
);
COMMENT ON TABLE asistencia.mensaje_archivo IS 'Adjunto local pertenece a la misma conversación; documento institucional requiere autorización contextual vigente. Registrar al enviar; no asociar adjunto retirado o carga incompleta. Vínculo no otorga permiso permanente. SA-19: si adjunto institucional, guardar fuente contextual en 88 junto al vínculo; revalidar contexto también al abrir adjunto histórico.';
COMMENT ON COLUMN asistencia.mensaje_archivo.id_mensaje IS 'Mensaje que utiliza el adjunto; componente de PK compuesta. → 85 mensaje_conversacion.idMensaje | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.mensaje_archivo.id_archivo IS 'Archivo adjunto; componente de PK compuesta. → 13 archivo_documental.idArchivo | Nulabilidad logica: No';

-- Tabla logica 88. fuente_mensaje
CREATE TABLE asistencia.fuente_mensaje (
    id_fuente_mensaje BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    tipo_fuente VARCHAR(30) NOT NULL,
    tipo_recurso VARCHAR(60),
    id_recurso VARCHAR(250),
    referencia_ubicacion_origen TEXT,
    referencia_externa TEXT,
    referencia_consulta TEXT,
    criterios_consulta JSONB,
    fecha_consulta_fuente TIMESTAMPTZ NOT NULL,
    id_mensaje BIGINT NOT NULL,
    id_archivo BIGINT,
    id_fragmento_documental BIGINT,
    id_mensaje_fuente BIGINT,
    id_fuente_consulta BIGINT,
    CONSTRAINT pk_fuente_mensaje PRIMARY KEY (id_fuente_mensaje),
    CONSTRAINT ck_fuente_mensaje_tipo_recurso_par CHECK ((tipo_recurso IS NULL) = (id_recurso IS NULL)),
    CONSTRAINT ck_fuente_mensaje_fuente_distinta CHECK (id_fuente_consulta IS NULL OR id_fuente_consulta <> id_fuente_mensaje)
);
COMMENT ON TABLE asistencia.fuente_mensaje IS 'Tipo fuente determina referencia principal: archivo, fragmento, registro, consulta, externa o mensaje. No repetir archivo del fragmento. Par tipoRecurso/idRecurso juntos; en fuente documental pueden representar contexto de autorización. idFuenteConsulta apunta a consulta del mismo mensaje, sin ciclos; idMensajeFuente anterior y de misma conversación. Registrar dependencias efectivas, no solo citas visibles; verificar permisos antes de mostrar, reusar o sintetizar. Consultas generales sin contexto privado. SA-20: revalidar dependencias transitivas, fuentes directas y derivadas; sin ciclo ni cruce no autorizado; no devolver por ID aislado.';
COMMENT ON COLUMN asistencia.fuente_mensaje.id_fuente_mensaje IS 'Identidad de la referencia concreta. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.fuente_mensaje.tipo_fuente IS 'Discriminador del tipo de fuente principal. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.fuente_mensaje.tipo_recurso IS 'Clase de registro institucional o contexto de autorización documental. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.id_recurso IS 'Identidad canónica del registro o contexto; no FK convencional. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.referencia_ubicacion_origen IS 'Ubicación verificable o precisión adicional a la del fragmento. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.referencia_externa IS 'Referencia verificable de fuente externa habilitada. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.referencia_consulta IS 'Servicio o cálculo determinista utilizado; identifica versión aplicable. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.criterios_consulta IS 'Filtros, alcance y evidencia estructurada mínima bajo esquema controlado. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.fecha_consulta_fuente IS 'Instante de recuperación de la información. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.fuente_mensaje.id_mensaje IS 'Mensaje sustentado por la fuente. → 85 mensaje_conversacion.idMensaje | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.fuente_mensaje.id_archivo IS 'Documento utilizado directamente, si no se cita su fragmento. → 13 archivo_documental.idArchivo | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.id_fragmento_documental IS 'Fragmento exacto de procesamiento documental. → 73 fragmento_documental.idFragmentoDocumental | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.id_mensaje_fuente IS 'Mensaje anterior utilizado como antecedente. → 85 mensaje_conversacion.idMensaje | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.fuente_mensaje.id_fuente_consulta IS 'Fuente de consulta que agrupa los antecedentes del mismo mensaje. → 88 fuente_mensaje.idFuenteMensaje | Nulabilidad logica: Sí, condicional';

-- Tabla logica 89. propuesta_operacion
CREATE TABLE asistencia.propuesta_operacion (
    id_propuesta_operacion BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    fecha_creacion TIMESTAMPTZ NOT NULL,
    id_cuenta_propietaria BIGINT NOT NULL,
    id_mensaje_origen BIGINT,
    CONSTRAINT pk_propuesta_operacion PRIMARY KEY (id_propuesta_operacion)
);
COMMENT ON TABLE asistencia.propuesta_operacion IS 'Propietario coincide con titular de mensaje de origen al crear; mensaje obligatorio inicialmente, desvinculación solo por retención autorizada y evidencia preservada. No transferir por cambio de cargo. SA-21: propiedad independiente para retención; mientras exista mensaje, mismo propietario.';
COMMENT ON COLUMN asistencia.propuesta_operacion.id_propuesta_operacion IS 'Identidad estable de la propuesta a través de versiones. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.propuesta_operacion.fecha_creacion IS 'Instante de creación. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.propuesta_operacion.id_cuenta_propietaria IS 'Titular autorizado; conservación independiente por retención. → 01 cuenta_personal.idCuenta | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.propuesta_operacion.id_mensaje_origen IS 'Instrucción original; obligatorio al crear, desvinculación posterior controlada. → 85 mensaje_conversacion.idMensaje | Nulabilidad logica: Sí, condicional';

-- Tabla logica 90. version_propuesta_operacion
CREATE TABLE asistencia.version_propuesta_operacion (
    id_version_propuesta BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    numero_version INTEGER NOT NULL,
    codigo_operacion VARCHAR(60) NOT NULL,
    referencia_version_esquema TEXT NOT NULL,
    tipo_recurso_objetivo VARCHAR(60),
    id_recurso_objetivo VARCHAR(250),
    datos_propuestos JSONB NOT NULL,
    contexto_verificacion JSONB NOT NULL,
    efecto_previsto TEXT NOT NULL,
    estado_version VARCHAR(30) NOT NULL,
    fecha_preparacion TIMESTAMPTZ NOT NULL,
    fecha_expiracion TIMESTAMPTZ NOT NULL,
    fecha_confirmacion TIMESTAMPTZ,
    fecha_resultado TIMESTAMPTZ,
    detalle_resultado TEXT,
    tipo_recurso_resultado VARCHAR(60),
    id_recurso_resultado VARCHAR(250),
    id_correlacion_ejecucion UUID,
    id_propuesta_operacion BIGINT NOT NULL,
    id_mensaje_preparacion BIGINT,
    CONSTRAINT pk_version_propuesta_operacion PRIMARY KEY (id_version_propuesta),
    CONSTRAINT uq_version_propuesta_operacion_id_propuesta_operacio_081499392a UNIQUE (id_propuesta_operacion, numero_version),
    CONSTRAINT uq_version_propuesta_operacion_id_correlacion_ejecucion UNIQUE (id_correlacion_ejecucion),
    CONSTRAINT ck_version_propuesta_operacion_numero_version CHECK (numero_version > 0),
    CONSTRAINT ck_version_propuesta_operacion_fecha_expiracion CHECK (fecha_expiracion > fecha_preparacion),
    CONSTRAINT ck_version_propuesta_operacion_fecha_confirmacion CHECK (fecha_confirmacion >= fecha_preparacion),
    CONSTRAINT ck_version_propuesta_operacion_fecha_resultado CHECK (fecha_resultado >= fecha_confirmacion),
    CONSTRAINT ck_version_propuesta_operacion_tipo_recurso_resultado_par CHECK ((tipo_recurso_resultado IS NULL) = (id_recurso_resultado IS NULL))
);
COMMENT ON TABLE asistencia.version_propuesta_operacion IS 'Versión presentada inmutable en parámetros, fuentes, efecto y contexto; corrección crea nueva versión e invalida confirmación anterior. Solo una versión vigente ejecutable. Confirmación específica del titular y revalidación de permisos/estado. Fechas coherentes; correlación estable al confirmar; resultado real y modificación de negocio coordinados transaccionalmente. Tipo/ID resultado juntos; alta puede tener tipo objetivo sin ID; no reintentar automáticamente resultado incierto. Mensaje de preparación coincide con contexto propietario; desvinculación solo autorizada. SA-22: revisar dependencias del catálogo técnico; confirmación/ejecución coordinadas en mismo contexto autenticado, sin ejecución diferida autorizada pendiente.';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.id_version_propuesta IS 'Identidad de la versión exacta. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.numero_version IS 'Secuencia de revisiones de la propuesta. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.codigo_operacion IS 'Operación habilitada del catálogo controlado del backend. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.referencia_version_esquema IS 'Versión de reglas y esquema de parámetros admitido. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.tipo_recurso_objetivo IS 'Clase de recurso objetivo, cuando corresponda. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.id_recurso_objetivo IS 'Identidad canónica de registro existente; no FK convencional. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.datos_propuestos IS 'Parámetros exactos revisados, bajo esquema por operación. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.contexto_verificacion IS 'Precondiciones, valores de referencia y evidencia mínima necesaria para revalidar. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.efecto_previsto IS 'Efecto exacto comunicado al usuario para revisión. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.estado_version IS 'Situación real de la versión. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.fecha_preparacion IS 'Instante de preparación. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.fecha_expiracion IS 'Límite temporal de vigencia de la versión. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.fecha_confirmacion IS 'Confirmación humana específica de la versión. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.fecha_resultado IS 'Instante de resultado comprobable. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.detalle_resultado IS 'Resultado o incidencia de la ejecución. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.tipo_recurso_resultado IS 'Clase del recurso principal efectivamente afectado. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.id_recurso_resultado IS 'Identidad canónica del resultado real; no FK convencional. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.id_correlacion_ejecucion IS 'Identidad estable de ejecución lógica y correlación con auditoría. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.id_propuesta_operacion IS 'Propuesta principal. → 89 propuesta_operacion.idPropuestaOperacion | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.version_propuesta_operacion.id_mensaje_preparacion IS 'Mensaje que presenta la versión; desvinculación solo bajo retención autorizada. → 85 mensaje_conversacion.idMensaje | Nulabilidad logica: Sí, condicional';

-- Tabla logica 91. recordatorio
CREATE TABLE asistencia.recordatorio (
    id_recordatorio BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    tipo_condicion VARCHAR(60) NOT NULL,
    tipo_alcance VARCHAR(20) NOT NULL,
    tipo_recurso VARCHAR(60) NOT NULL,
    id_recurso VARCHAR(250),
    parametros_condicion JSONB,
    referencia_version_regla TEXT NOT NULL,
    fecha_programada TIMESTAMPTZ NOT NULL,
    tipo_recurrencia VARCHAR(20) NOT NULL,
    fecha_fin_recurrencia TIMESTAMPTZ,
    numero_revision INTEGER NOT NULL,
    fecha_confirmacion TIMESTAMPTZ NOT NULL,
    fecha_desactivacion TIMESTAMPTZ,
    canal_complementario VARCHAR(20) NOT NULL,
    id_cuenta_propietaria BIGINT NOT NULL,
    id_cuenta_destinataria BIGINT NOT NULL,
    CONSTRAINT pk_recordatorio PRIMARY KEY (id_recordatorio),
    CONSTRAINT ck_recordatorio_numero_revision CHECK (numero_revision > 0),
    CONSTRAINT ck_recordatorio_fecha_fin_recurrencia CHECK (fecha_fin_recurrencia >= fecha_programada),
    CONSTRAINT ck_recordatorio_fecha_desactivacion CHECK (fecha_desactivacion >= fecha_confirmacion)
);
COMMENT ON TABLE asistencia.recordatorio IS 'Único o semanal; alcance individual/colectivo, revisión confirmada; canal complementario confirmado; interno central y externos autorizados. Desactivar invalida futuras ocurrencias, no borra historia. SA-23: serializar revisión, desactivación y ocurrencia; canal complementario confirmado, interno central; revalidar autorización.';
COMMENT ON COLUMN asistencia.recordatorio.id_recordatorio IS 'Identidad de programación confirmada. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.tipo_condicion IS 'Condición verificable del catálogo controlado. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.tipo_alcance IS 'Distingue registro individual de conjunto dinámico. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.tipo_recurso IS 'Clase de registro evaluable. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.id_recurso IS 'Identidad canónica del registro individual; nulo para conjunto. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.recordatorio.parametros_condicion IS 'Filtros y parámetros admitidos por la regla. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.recordatorio.referencia_version_regla IS 'Definición de regla revisada y confirmada. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.fecha_programada IS 'Primera ocurrencia de la programación vigente. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.tipo_recurrencia IS 'Programación única o semanal inicialmente. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.fecha_fin_recurrencia IS 'Límite de recurrencia si fue establecido. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.recordatorio.numero_revision IS 'Revisión vigente para invalidar tareas obsoletas. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.fecha_confirmacion IS 'Instante de confirmación de la programación vigente. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.fecha_desactivacion IS 'Instante de desactivación voluntaria. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.recordatorio.canal_complementario IS 'Canal(es) complementario(s) confirmado(s); dominio cerrado por definir; aviso interno central. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.id_cuenta_propietaria IS 'Propietario autorizado de la programación. → 01 cuenta_personal.idCuenta | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recordatorio.id_cuenta_destinataria IS 'Cuenta destinataria autorizada. → 01 cuenta_personal.idCuenta | Nulabilidad logica: No';

-- Tabla logica 92. evaluacion_proactiva
CREATE TABLE asistencia.evaluacion_proactiva (
    id_evaluacion_proactiva BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL,
    referencia_ocurrencia VARCHAR(250) NOT NULL,
    origen_evaluacion VARCHAR(30) NOT NULL,
    tipo_condicion VARCHAR(60) NOT NULL,
    referencia_version_regla TEXT NOT NULL,
    tipo_alcance VARCHAR(20) NOT NULL,
    tipo_recurso VARCHAR(60) NOT NULL,
    id_recurso VARCHAR(250),
    fecha_ocurrencia_programada TIMESTAMPTZ,
    fecha_evaluacion TIMESTAMPTZ NOT NULL,
    resultado_evaluacion VARCHAR(30) NOT NULL,
    fundamento_evaluacion TEXT NOT NULL,
    parametros_evaluados JSONB,
    sugerencia_generada TEXT,
    resultado_decision_aviso VARCHAR(40) NOT NULL,
    revision_recordatorio INTEGER,
    id_recordatorio BIGINT,
    CONSTRAINT pk_evaluacion_proactiva PRIMARY KEY (id_evaluacion_proactiva),
    CONSTRAINT uq_evaluacion_proactiva_referencia_ocurrencia UNIQUE (referencia_ocurrencia),
    CONSTRAINT uq_evaluacion_proactiva_id_recordatorio_revision_rec_5a8a692d79 UNIQUE (id_recordatorio, revision_recordatorio, fecha_ocurrencia_programada),
    CONSTRAINT ck_evaluacion_proactiva_revision_recordatorio CHECK (revision_recordatorio > 0)
);
COMMENT ON TABLE asistencia.evaluacion_proactiva IS 'Evaluación lógica por ocurrencia, revisión y fecha; falso distinto de desconocido/error. Decisión general de aviso; destinatario, supresión, canal y reintentos en 96. Evaluación/detalle/trabajos atómicos. SA-23/24: comprobar vigencia de revisión y evitar doble aviso por misma ocurrencia incluso entre revisiones; no confundir falso con no verificable o error; ausencia de detalle no demuestra conjunto vacío.';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.id_evaluacion_proactiva IS 'Identidad de comprobación lógica. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.referencia_ocurrencia IS 'Identidad estable y canónica de la ocurrencia, personal o automática. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.origen_evaluacion IS 'Distingue recordatorio, evento y revisión periódica. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.tipo_condicion IS 'Condición efectivamente comprobada como evidencia histórica. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.referencia_version_regla IS 'Versión de regla efectivamente aplicada. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.tipo_alcance IS 'Alcance individual o colectivo evaluado. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.tipo_recurso IS 'Clase de recurso evaluado. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.id_recurso IS 'Identidad del recurso individual; nulo para conjunto. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.fecha_ocurrencia_programada IS 'Instante previsto; obligatorio en ocurrencias personales o periódicas programadas. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.fecha_evaluacion IS 'Instante real de comprobación. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.resultado_evaluacion IS 'Resultado determinista verificable o limitación. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.fundamento_evaluacion IS 'Fundamento del resultado, ausencia o insuficiencia de evidencia. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.parametros_evaluados IS 'Contexto histórico mínimo efectivamente evaluado. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.sugerencia_generada IS 'Recomendación no vinculante, diferenciada del resultado. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.resultado_decision_aviso IS 'Conclusión general de necesidad de aviso, no resultados por destinatario. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.revision_recordatorio IS 'Revisión de programación personal efectivamente evaluada. | Nulabilidad logica: Sí, condicional';
COMMENT ON COLUMN asistencia.evaluacion_proactiva.id_recordatorio IS 'Recordatorio de origen si la evaluación es personal. → 91 recordatorio.idRecordatorio | Nulabilidad logica: Sí, condicional';

-- Tabla logica 93. recurso_evaluacion_proactiva
CREATE TABLE asistencia.recurso_evaluacion_proactiva (
    id_evaluacion_proactiva BIGINT NOT NULL,
    id_recurso VARCHAR(250) NOT NULL,
    evidencia_recurso TEXT,
    CONSTRAINT pk_recurso_evaluacion_proactiva PRIMARY KEY (id_evaluacion_proactiva, id_recurso)
);
COMMENT ON TABLE asistencia.recurso_evaluacion_proactiva IS 'Solo evaluaciones colectivas de un tipo de recurso; ID canónico según tipo de la tabla 92. Sin duplicados. Cero filas significa conjunto vacío solo si evaluación completada correctamente; no confundir fallo. Evidencia mínima, no copia de expediente. Existencia/retención de referencia controlada por backend.';
COMMENT ON COLUMN asistencia.recurso_evaluacion_proactiva.id_evaluacion_proactiva IS 'Evaluación colectiva; componente heredado de PK compuesta. → 92 evaluacion_proactiva.idEvaluacionProactiva | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recurso_evaluacion_proactiva.id_recurso IS 'Identidad canónica del recurso coincidente; tipo heredado de evaluación, no FK. | Nulabilidad logica: No';
COMMENT ON COLUMN asistencia.recurso_evaluacion_proactiva.evidencia_recurso IS 'Evidencia histórica mínima de inclusión, si resulta necesaria. | Nulabilidad logica: Sí, condicional';

-- 09 - Integridad referencial completa, despues de crear todas las tablas.

ALTER TABLE seguridad.funcionalidad
    ADD CONSTRAINT fk_funcionalidad_id_modulo
    FOREIGN KEY (id_modulo)
    REFERENCES seguridad.modulo (id_modulo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.permiso
    ADD CONSTRAINT fk_permiso_id_funcionalidad
    FOREIGN KEY (id_funcionalidad)
    REFERENCES seguridad.funcionalidad (id_funcionalidad)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.rol_permiso
    ADD CONSTRAINT fk_rol_permiso_id_rol
    FOREIGN KEY (id_rol)
    REFERENCES seguridad.rol (id_rol)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.rol_permiso
    ADD CONSTRAINT fk_rol_permiso_id_permiso
    FOREIGN KEY (id_permiso)
    REFERENCES seguridad.permiso (id_permiso)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.asignacion_rol
    ADD CONSTRAINT fk_asignacion_rol_id_cuenta
    FOREIGN KEY (id_cuenta)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.asignacion_rol
    ADD CONSTRAINT fk_asignacion_rol_id_rol
    FOREIGN KEY (id_rol)
    REFERENCES seguridad.rol (id_rol)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.transferencia_titularidad
    ADD CONSTRAINT fk_transferencia_titularidad_id_cuenta_nuevo_titular
    FOREIGN KEY (id_cuenta_nuevo_titular)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.transferencia_titularidad
    ADD CONSTRAINT fk_transferencia_titularidad_id_asignacion_saliente
    FOREIGN KEY (id_asignacion_saliente)
    REFERENCES seguridad.asignacion_rol (id_asignacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.transferencia_titularidad
    ADD CONSTRAINT fk_transferencia_titularidad_id_asignacion_entrante
    FOREIGN KEY (id_asignacion_entrante)
    REFERENCES seguridad.asignacion_rol (id_asignacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.token_seguridad
    ADD CONSTRAINT fk_token_seguridad_id_cuenta
    FOREIGN KEY (id_cuenta)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.sesion_usuario
    ADD CONSTRAINT fk_sesion_usuario_id_cuenta
    FOREIGN KEY (id_cuenta)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.auditoria
    ADD CONSTRAINT fk_auditoria_id_cuenta_actor
    FOREIGN KEY (id_cuenta_actor)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE seguridad.auditoria
    ADD CONSTRAINT fk_auditoria_id_funcionalidad
    FOREIGN KEY (id_funcionalidad)
    REFERENCES seguridad.funcionalidad (id_funcionalidad)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.correspondencia_archivo
    ADD CONSTRAINT fk_correspondencia_archivo_id_correspondencia
    FOREIGN KEY (id_correspondencia)
    REFERENCES administrativo.correspondencia (id_correspondencia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.correspondencia_archivo
    ADD CONSTRAINT fk_correspondencia_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.actuacion_correspondencia
    ADD CONSTRAINT fk_actuacion_correspondencia_id_correspondencia
    FOREIGN KEY (id_correspondencia)
    REFERENCES administrativo.correspondencia (id_correspondencia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.actuacion_correspondencia
    ADD CONSTRAINT fk_actuacion_correspondencia_id_correspondencia_relacionada
    FOREIGN KEY (id_correspondencia_relacionada)
    REFERENCES administrativo.correspondencia (id_correspondencia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.solicitud_estudiantil
    ADD CONSTRAINT fk_solicitud_estudiantil_id_cuenta_registradora
    FOREIGN KEY (id_cuenta_registradora)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.solicitud_estudiantil
    ADD CONSTRAINT fk_solicitud_estudiantil_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.solicitud_estudiantil
    ADD CONSTRAINT fk_solicitud_estudiantil_registro_universitario
    FOREIGN KEY (registro_universitario)
    REFERENCES administrativo.estudiante_referencia (registro_universitario)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.decision_solicitud_estudiantil
    ADD CONSTRAINT fk_decision_solicitud_estudiantil_id_solicitud_estudiantil
    FOREIGN KEY (id_solicitud_estudiantil)
    REFERENCES administrativo.solicitud_estudiantil (id_solicitud_estudiantil)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.decision_solicitud_estudiantil
    ADD CONSTRAINT fk_decision_solicitud_estudiantil_id_cuenta_decisor
    FOREIGN KEY (id_cuenta_decisor)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.solicitud_estudiantil_archivo
    ADD CONSTRAINT fk_solicitud_estudiantil_archivo_id_solicitud_estudiantil
    FOREIGN KEY (id_solicitud_estudiantil)
    REFERENCES administrativo.solicitud_estudiantil (id_solicitud_estudiantil)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.solicitud_estudiantil_archivo
    ADD CONSTRAINT fk_solicitud_estudiantil_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.poa
    ADD CONSTRAINT fk_poa_id_cuenta_director_responsable
    FOREIGN KEY (id_cuenta_director_responsable)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.poa
    ADD CONSTRAINT fk_poa_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.actividad_poa
    ADD CONSTRAINT fk_actividad_poa_id_poa
    FOREIGN KEY (id_poa)
    REFERENCES administrativo.poa (id_poa)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.actividad_poa
    ADD CONSTRAINT fk_actividad_poa_id_cuenta_responsable
    FOREIGN KEY (id_cuenta_responsable)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.seguimiento_actividad_poa
    ADD CONSTRAINT fk_seguimiento_actividad_poa_id_actividad_poa
    FOREIGN KEY (id_actividad_poa)
    REFERENCES administrativo.actividad_poa (id_actividad_poa)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.referencia_presupuestaria_poa
    ADD CONSTRAINT fk_referencia_presupuestaria_poa_id_poa
    FOREIGN KEY (id_poa)
    REFERENCES administrativo.poa (id_poa)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.seguimiento_actividad_archivo
    ADD CONSTRAINT fk_seguimiento_actividad_archivo_id_seguimiento
    FOREIGN KEY (id_seguimiento)
    REFERENCES administrativo.seguimiento_actividad_poa (id_seguimiento)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.seguimiento_actividad_archivo
    ADD CONSTRAINT fk_seguimiento_actividad_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.registro_docente
    ADD CONSTRAINT fk_registro_docente_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.registro_docente
    ADD CONSTRAINT fk_registro_docente_id_profesional_referencia
    FOREIGN KEY (id_profesional_referencia)
    REFERENCES administrativo.profesional_referencia (id_profesional_referencia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.decision_docente
    ADD CONSTRAINT fk_decision_docente_id_registro_docente
    FOREIGN KEY (id_registro_docente)
    REFERENCES administrativo.registro_docente (id_registro_docente)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.decision_docente
    ADD CONSTRAINT fk_decision_docente_id_cuenta_decisor
    FOREIGN KEY (id_cuenta_decisor)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.perfil_profesional
    ADD CONSTRAINT fk_perfil_profesional_id_perfil_profesional
    FOREIGN KEY (id_perfil_profesional)
    REFERENCES administrativo.profesional_referencia (id_profesional_referencia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.registro_docente_archivo
    ADD CONSTRAINT fk_registro_docente_archivo_id_registro_docente
    FOREIGN KEY (id_registro_docente)
    REFERENCES administrativo.registro_docente (id_registro_docente)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.registro_docente_archivo
    ADD CONSTRAINT fk_registro_docente_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.perfil_profesional_archivo
    ADD CONSTRAINT fk_perfil_profesional_archivo_id_perfil_profesional
    FOREIGN KEY (id_perfil_profesional)
    REFERENCES administrativo.perfil_profesional (id_perfil_profesional)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.perfil_profesional_archivo
    ADD CONSTRAINT fk_perfil_profesional_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.registro_docente_perfil
    ADD CONSTRAINT fk_registro_docente_perfil_id_registro_docente
    FOREIGN KEY (id_registro_docente)
    REFERENCES administrativo.registro_docente (id_registro_docente)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.registro_docente_perfil
    ADD CONSTRAINT fk_registro_docente_perfil_id_perfil_profesional
    FOREIGN KEY (id_perfil_profesional)
    REFERENCES administrativo.perfil_profesional (id_perfil_profesional)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.invitacion_profesional
    ADD CONSTRAINT fk_invitacion_profesional_id_registro_docente_id_per_b28428adf4
    FOREIGN KEY (id_registro_docente, id_perfil_profesional)
    REFERENCES administrativo.registro_docente_perfil (id_registro_docente, id_perfil_profesional)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.invitacion_profesional
    ADD CONSTRAINT fk_invitacion_profesional_id_perfil_profesional_id_a_e46684da09
    FOREIGN KEY (id_perfil_profesional, id_archivo_cv_considerado)
    REFERENCES administrativo.perfil_profesional_archivo (id_perfil_profesional, id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.invitacion_profesional
    ADD CONSTRAINT fk_invitacion_profesional_id_archivo_evidencia
    FOREIGN KEY (id_archivo_evidencia)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.solicitud_ambiente
    ADD CONSTRAINT fk_solicitud_ambiente_id_ambiente_solicitado
    FOREIGN KEY (id_ambiente_solicitado)
    REFERENCES administrativo.ambiente (id_ambiente)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.decision_solicitud_ambiente
    ADD CONSTRAINT fk_decision_solicitud_ambiente_id_solicitud_ambiente
    FOREIGN KEY (id_solicitud_ambiente)
    REFERENCES administrativo.solicitud_ambiente (id_solicitud_ambiente)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.decision_solicitud_ambiente
    ADD CONSTRAINT fk_decision_solicitud_ambiente_id_cuenta_decisor
    FOREIGN KEY (id_cuenta_decisor)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.reserva_ambiente
    ADD CONSTRAINT fk_reserva_ambiente_id_solicitud_ambiente
    FOREIGN KEY (id_solicitud_ambiente)
    REFERENCES administrativo.solicitud_ambiente (id_solicitud_ambiente)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.evento_institucional
    ADD CONSTRAINT fk_evento_institucional_id_ambiente
    FOREIGN KEY (id_ambiente)
    REFERENCES administrativo.ambiente (id_ambiente)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.evento_institucional
    ADD CONSTRAINT fk_evento_institucional_id_reserva
    FOREIGN KEY (id_reserva)
    REFERENCES administrativo.reserva_ambiente (id_reserva)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.expositor_evento
    ADD CONSTRAINT fk_expositor_evento_id_evento
    FOREIGN KEY (id_evento)
    REFERENCES administrativo.evento_institucional (id_evento)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.evento_archivo
    ADD CONSTRAINT fk_evento_archivo_id_evento
    FOREIGN KEY (id_evento)
    REFERENCES administrativo.evento_institucional (id_evento)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.evento_archivo
    ADD CONSTRAINT fk_evento_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.solicitud_ambiente_archivo
    ADD CONSTRAINT fk_solicitud_ambiente_archivo_id_solicitud_ambiente
    FOREIGN KEY (id_solicitud_ambiente)
    REFERENCES administrativo.solicitud_ambiente (id_solicitud_ambiente)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.solicitud_ambiente_archivo
    ADD CONSTRAINT fk_solicitud_ambiente_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.antecedente_titulacion
    ADD CONSTRAINT fk_antecedente_titulacion_registro_universitario
    FOREIGN KEY (registro_universitario)
    REFERENCES administrativo.estudiante_referencia (registro_universitario)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.antecedente_titulacion
    ADD CONSTRAINT fk_antecedente_titulacion_id_plan_curricular
    FOREIGN KEY (id_plan_curricular)
    REFERENCES academico.plan_curricular (id_plan_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.antecedente_titulacion_archivo
    ADD CONSTRAINT fk_antecedente_titulacion_archivo_id_antecedente_titulacion
    FOREIGN KEY (id_antecedente_titulacion)
    REFERENCES administrativo.antecedente_titulacion (id_antecedente_titulacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.antecedente_titulacion_archivo
    ADD CONSTRAINT fk_antecedente_titulacion_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.autoria_trabajo
    ADD CONSTRAINT fk_autoria_trabajo_id_trabajo_investigacion
    FOREIGN KEY (id_trabajo_investigacion)
    REFERENCES administrativo.trabajo_investigacion (id_trabajo_investigacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.trabajo_investigacion_archivo
    ADD CONSTRAINT fk_trabajo_investigacion_archivo_id_trabajo_investigacion
    FOREIGN KEY (id_trabajo_investigacion)
    REFERENCES administrativo.trabajo_investigacion (id_trabajo_investigacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE administrativo.trabajo_investigacion_archivo
    ADD CONSTRAINT fk_trabajo_investigacion_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.calendario_universitario
    ADD CONSTRAINT fk_calendario_universitario_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.calendario_universitario
    ADD CONSTRAINT fk_calendario_universitario_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.cronograma_academico
    ADD CONSTRAINT fk_cronograma_academico_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.version_cronograma
    ADD CONSTRAINT fk_version_cronograma_id_cronograma_academico
    FOREIGN KEY (id_cronograma_academico)
    REFERENCES academico.cronograma_academico (id_cronograma_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.version_cronograma
    ADD CONSTRAINT fk_version_cronograma_id_calendario_universitario
    FOREIGN KEY (id_calendario_universitario)
    REFERENCES academico.calendario_universitario (id_calendario_universitario)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.version_cronograma
    ADD CONSTRAINT fk_version_cronograma_id_cuenta_confirmante
    FOREIGN KEY (id_cuenta_confirmante)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.version_cronograma
    ADD CONSTRAINT fk_version_cronograma_id_archivo_cronograma
    FOREIGN KEY (id_archivo_cronograma)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.actividad_cronograma
    ADD CONSTRAINT fk_actividad_cronograma_id_version_cronograma
    FOREIGN KEY (id_version_cronograma)
    REFERENCES academico.version_cronograma (id_version_cronograma)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.oferta_academica
    ADD CONSTRAINT fk_oferta_academica_id_materia
    FOREIGN KEY (id_materia)
    REFERENCES academico.materia (id_materia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.oferta_academica
    ADD CONSTRAINT fk_oferta_academica_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.grupo_ofertado
    ADD CONSTRAINT fk_grupo_ofertado_id_oferta_academica
    FOREIGN KEY (id_oferta_academica)
    REFERENCES academico.oferta_academica (id_oferta_academica)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.grupo_ofertado
    ADD CONSTRAINT fk_grupo_ofertado_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.grupo_carrera_compartida
    ADD CONSTRAINT fk_grupo_carrera_compartida_id_grupo_ofertado
    FOREIGN KEY (id_grupo_ofertado)
    REFERENCES academico.grupo_ofertado (id_grupo_ofertado)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.cantidad_historica
    ADD CONSTRAINT fk_cantidad_historica_id_materia
    FOREIGN KEY (id_materia)
    REFERENCES academico.materia (id_materia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.cantidad_historica
    ADD CONSTRAINT fk_cantidad_historica_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.cantidad_historica
    ADD CONSTRAINT fk_cantidad_historica_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.cantidad_historica
    ADD CONSTRAINT fk_cantidad_historica_id_cantidad_historica_anterior
    FOREIGN KEY (id_cantidad_historica_anterior)
    REFERENCES academico.cantidad_historica (id_cantidad_historica)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.evaluacion_demanda
    ADD CONSTRAINT fk_evaluacion_demanda_id_materia
    FOREIGN KEY (id_materia)
    REFERENCES academico.materia (id_materia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.evaluacion_demanda
    ADD CONSTRAINT fk_evaluacion_demanda_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.evaluacion_demanda
    ADD CONSTRAINT fk_evaluacion_demanda_id_archivo_capacidad
    FOREIGN KEY (id_archivo_capacidad)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.evaluacion_demanda
    ADD CONSTRAINT fk_evaluacion_demanda_id_plan_curricular
    FOREIGN KEY (id_plan_curricular)
    REFERENCES academico.plan_curricular (id_plan_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.insumo_evaluacion_demanda
    ADD CONSTRAINT fk_insumo_evaluacion_demanda_id_evaluacion_demanda
    FOREIGN KEY (id_evaluacion_demanda)
    REFERENCES academico.evaluacion_demanda (id_evaluacion_demanda)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.insumo_evaluacion_demanda
    ADD CONSTRAINT fk_insumo_evaluacion_demanda_id_cantidad_historica
    FOREIGN KEY (id_cantidad_historica)
    REFERENCES academico.cantidad_historica (id_cantidad_historica)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.version_plan_curricular
    ADD CONSTRAINT fk_version_plan_curricular_id_plan_curricular
    FOREIGN KEY (id_plan_curricular)
    REFERENCES academico.plan_curricular (id_plan_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.version_plan_curricular
    ADD CONSTRAINT fk_version_plan_curricular_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.materia_curricular
    ADD CONSTRAINT fk_materia_curricular_id_materia
    FOREIGN KEY (id_materia)
    REFERENCES academico.materia (id_materia)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.materia_curricular
    ADD CONSTRAINT fk_materia_curricular_id_version_plan
    FOREIGN KEY (id_version_plan)
    REFERENCES academico.version_plan_curricular (id_version_plan)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.tabla_equivalencias
    ADD CONSTRAINT fk_tabla_equivalencias_id_version_plan_origen
    FOREIGN KEY (id_version_plan_origen)
    REFERENCES academico.version_plan_curricular (id_version_plan)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.tabla_equivalencias
    ADD CONSTRAINT fk_tabla_equivalencias_id_version_plan_destino
    FOREIGN KEY (id_version_plan_destino)
    REFERENCES academico.version_plan_curricular (id_version_plan)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.tabla_equivalencias
    ADD CONSTRAINT fk_tabla_equivalencias_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.equivalencia_oficial
    ADD CONSTRAINT fk_equivalencia_oficial_id_tabla_equivalencias
    FOREIGN KEY (id_tabla_equivalencias)
    REFERENCES academico.tabla_equivalencias (id_tabla_equivalencias)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.componente_equivalencia
    ADD CONSTRAINT fk_componente_equivalencia_id_equivalencia_oficial
    FOREIGN KEY (id_equivalencia_oficial)
    REFERENCES academico.equivalencia_oficial (id_equivalencia_oficial)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.componente_equivalencia
    ADD CONSTRAINT fk_componente_equivalencia_id_materia_curricular
    FOREIGN KEY (id_materia_curricular)
    REFERENCES academico.materia_curricular (id_materia_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.transicion_curricular
    ADD CONSTRAINT fk_transicion_curricular_id_plan_origen
    FOREIGN KEY (id_plan_origen)
    REFERENCES academico.plan_curricular (id_plan_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.transicion_curricular
    ADD CONSTRAINT fk_transicion_curricular_id_plan_destino
    FOREIGN KEY (id_plan_destino)
    REFERENCES academico.plan_curricular (id_plan_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.transicion_curricular
    ADD CONSTRAINT fk_transicion_curricular_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.registro_migracion
    ADD CONSTRAINT fk_registro_migracion_registro_universitario
    FOREIGN KEY (registro_universitario)
    REFERENCES administrativo.estudiante_referencia (registro_universitario)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.registro_migracion
    ADD CONSTRAINT fk_registro_migracion_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.registro_migracion
    ADD CONSTRAINT fk_registro_migracion_id_plan_origen
    FOREIGN KEY (id_plan_origen)
    REFERENCES academico.plan_curricular (id_plan_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.registro_migracion
    ADD CONSTRAINT fk_registro_migracion_id_plan_destino
    FOREIGN KEY (id_plan_destino)
    REFERENCES academico.plan_curricular (id_plan_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.registro_migracion
    ADD CONSTRAINT fk_registro_migracion_id_transicion_curricular
    FOREIGN KEY (id_transicion_curricular)
    REFERENCES academico.transicion_curricular (id_transicion_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.registro_migracion_archivo
    ADD CONSTRAINT fk_registro_migracion_archivo_id_registro_migracion
    FOREIGN KEY (id_registro_migracion)
    REFERENCES academico.registro_migracion (id_registro_migracion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.registro_migracion_archivo
    ADD CONSTRAINT fk_registro_migracion_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.historial_academico_revisado
    ADD CONSTRAINT fk_historial_academico_revisado_id_registro_migracion
    FOREIGN KEY (id_registro_migracion)
    REFERENCES academico.registro_migracion (id_registro_migracion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.historial_academico_revisado
    ADD CONSTRAINT fk_historial_academico_revisado_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.historial_academico_revisado
    ADD CONSTRAINT fk_historial_academico_revisado_id_cuenta_revisora
    FOREIGN KEY (id_cuenta_revisora)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.materia_historial
    ADD CONSTRAINT fk_materia_historial_id_historial_revisado
    FOREIGN KEY (id_historial_revisado)
    REFERENCES academico.historial_academico_revisado (id_historial_revisado)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.materia_historial
    ADD CONSTRAINT fk_materia_historial_id_materia_curricular
    FOREIGN KEY (id_materia_curricular)
    REFERENCES academico.materia_curricular (id_materia_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.analisis_convalidacion
    ADD CONSTRAINT fk_analisis_convalidacion_id_historial_revisado
    FOREIGN KEY (id_historial_revisado)
    REFERENCES academico.historial_academico_revisado (id_historial_revisado)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.analisis_convalidacion
    ADD CONSTRAINT fk_analisis_convalidacion_id_version_plan_origen
    FOREIGN KEY (id_version_plan_origen)
    REFERENCES academico.version_plan_curricular (id_version_plan)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.analisis_convalidacion
    ADD CONSTRAINT fk_analisis_convalidacion_id_version_plan_destino
    FOREIGN KEY (id_version_plan_destino)
    REFERENCES academico.version_plan_curricular (id_version_plan)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.detalle_analisis_convalidacion
    ADD CONSTRAINT fk_detalle_analisis_convalidacion_id_analisis_convalidacion
    FOREIGN KEY (id_analisis_convalidacion)
    REFERENCES academico.analisis_convalidacion (id_analisis_convalidacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.detalle_analisis_convalidacion
    ADD CONSTRAINT fk_detalle_analisis_convalidacion_id_materia_curricular_origen
    FOREIGN KEY (id_materia_curricular_origen)
    REFERENCES academico.materia_curricular (id_materia_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.detalle_analisis_convalidacion
    ADD CONSTRAINT fk_detalle_analisis_convalidacion_id_materia_curricular_destino
    FOREIGN KEY (id_materia_curricular_destino)
    REFERENCES academico.materia_curricular (id_materia_curricular)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.actuacion_convalidacion
    ADD CONSTRAINT fk_actuacion_convalidacion_id_analisis_convalidacion
    FOREIGN KEY (id_analisis_convalidacion)
    REFERENCES academico.analisis_convalidacion (id_analisis_convalidacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.actuacion_convalidacion
    ADD CONSTRAINT fk_actuacion_convalidacion_id_cuenta_responsable
    FOREIGN KEY (id_cuenta_responsable)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.actuacion_convalidacion
    ADD CONSTRAINT fk_actuacion_convalidacion_id_archivo_probatorio
    FOREIGN KEY (id_archivo_probatorio)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.analisis_tabla_equivalencias
    ADD CONSTRAINT fk_analisis_tabla_equivalencias_id_analisis_convalidacion
    FOREIGN KEY (id_analisis_convalidacion)
    REFERENCES academico.analisis_convalidacion (id_analisis_convalidacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.analisis_tabla_equivalencias
    ADD CONSTRAINT fk_analisis_tabla_equivalencias_id_tabla_equivalencias
    FOREIGN KEY (id_tabla_equivalencias)
    REFERENCES academico.tabla_equivalencias (id_tabla_equivalencias)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.detalle_analisis_equivalencia
    ADD CONSTRAINT fk_detalle_analisis_equivalencia_id_detalle_analisis
    FOREIGN KEY (id_detalle_analisis)
    REFERENCES academico.detalle_analisis_convalidacion (id_detalle_analisis)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.detalle_analisis_equivalencia
    ADD CONSTRAINT fk_detalle_analisis_equivalencia_id_equivalencia_oficial
    FOREIGN KEY (id_equivalencia_oficial)
    REFERENCES academico.equivalencia_oficial (id_equivalencia_oficial)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.procesamiento_documental
    ADD CONSTRAINT fk_procesamiento_documental_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.fragmento_documental
    ADD CONSTRAINT fk_fragmento_documental_id_procesamiento_documental
    FOREIGN KEY (id_procesamiento_documental)
    REFERENCES transversal.procesamiento_documental (id_procesamiento_documental)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.notificacion
    ADD CONSTRAINT fk_notificacion_referencia_acontecimiento_tipo_notif_fec0440c12
    FOREIGN KEY (referencia_acontecimiento, tipo_notificacion, id_cuenta_destinataria)
    REFERENCES transversal.aviso_pendiente (referencia_acontecimiento, tipo_notificacion, id_cuenta_destinataria)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.suscripcion_push
    ADD CONSTRAINT fk_suscripcion_push_id_cuenta
    FOREIGN KEY (id_cuenta)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.entrega_notificacion
    ADD CONSTRAINT fk_entrega_notificacion_id_notificacion
    FOREIGN KEY (id_notificacion)
    REFERENCES transversal.notificacion (id_notificacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.entrega_notificacion
    ADD CONSTRAINT fk_entrega_notificacion_id_suscripcion_push
    FOREIGN KEY (id_suscripcion_push)
    REFERENCES transversal.suscripcion_push (id_suscripcion_push)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.publicacion_institucional
    ADD CONSTRAINT fk_publicacion_institucional_id_cuenta_creadora
    FOREIGN KEY (id_cuenta_creadora)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.version_publicacion
    ADD CONSTRAINT fk_version_publicacion_id_publicacion
    FOREIGN KEY (id_publicacion)
    REFERENCES transversal.publicacion_institucional (id_publicacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.version_publicacion
    ADD CONSTRAINT fk_version_publicacion_id_periodo_academico
    FOREIGN KEY (id_periodo_academico)
    REFERENCES academico.periodo_academico (id_periodo_academico)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.version_publicacion
    ADD CONSTRAINT fk_version_publicacion_id_cuenta_preparadora
    FOREIGN KEY (id_cuenta_preparadora)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.version_publicacion
    ADD CONSTRAINT fk_version_publicacion_id_cuenta_validadora_resultados
    FOREIGN KEY (id_cuenta_validadora_resultados)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.version_publicacion
    ADD CONSTRAINT fk_version_publicacion_id_cuenta_publicadora
    FOREIGN KEY (id_cuenta_publicadora)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.version_publicacion
    ADD CONSTRAINT fk_version_publicacion_id_cuenta_retiro
    FOREIGN KEY (id_cuenta_retiro)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.version_publicacion_archivo
    ADD CONSTRAINT fk_version_publicacion_archivo_id_version_publicacion
    FOREIGN KEY (id_version_publicacion)
    REFERENCES transversal.version_publicacion (id_version_publicacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.version_publicacion_archivo
    ADD CONSTRAINT fk_version_publicacion_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.detalle_publicacion_resultado
    ADD CONSTRAINT fk_detalle_publicacion_resultado_id_version_publicacion
    FOREIGN KEY (id_version_publicacion)
    REFERENCES transversal.version_publicacion (id_version_publicacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.detalle_publicacion_resultado
    ADD CONSTRAINT fk_detalle_publicacion_resultado_id_solicitud_estudiantil
    FOREIGN KEY (id_solicitud_estudiantil)
    REFERENCES administrativo.decision_solicitud_estudiantil (id_solicitud_estudiantil)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.importacion_institucional
    ADD CONSTRAINT fk_importacion_institucional_id_archivo_fuente
    FOREIGN KEY (id_archivo_fuente)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.importacion_institucional
    ADD CONSTRAINT fk_importacion_institucional_id_cuenta_iniciadora
    FOREIGN KEY (id_cuenta_iniciadora)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.importacion_institucional
    ADD CONSTRAINT fk_importacion_institucional_id_cuenta_confirmante
    FOREIGN KEY (id_cuenta_confirmante)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.unidad_importacion
    ADD CONSTRAINT fk_unidad_importacion_id_importacion
    FOREIGN KEY (id_importacion)
    REFERENCES transversal.importacion_institucional (id_importacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.resultado_importacion_recurso
    ADD CONSTRAINT fk_resultado_importacion_recurso_id_unidad_importacion
    FOREIGN KEY (id_unidad_importacion)
    REFERENCES transversal.unidad_importacion (id_unidad_importacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.conversacion
    ADD CONSTRAINT fk_conversacion_id_cuenta
    FOREIGN KEY (id_cuenta)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.mensaje_conversacion
    ADD CONSTRAINT fk_mensaje_conversacion_id_conversacion
    FOREIGN KEY (id_conversacion)
    REFERENCES asistencia.conversacion (id_conversacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.mensaje_conversacion
    ADD CONSTRAINT fk_mensaje_conversacion_id_mensaje_respondido
    FOREIGN KEY (id_mensaje_respondido)
    REFERENCES asistencia.mensaje_conversacion (id_mensaje)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.archivo_conversacional
    ADD CONSTRAINT fk_archivo_conversacional_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.archivo_conversacional
    ADD CONSTRAINT fk_archivo_conversacional_id_conversacion
    FOREIGN KEY (id_conversacion)
    REFERENCES asistencia.conversacion (id_conversacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.mensaje_archivo
    ADD CONSTRAINT fk_mensaje_archivo_id_mensaje
    FOREIGN KEY (id_mensaje)
    REFERENCES asistencia.mensaje_conversacion (id_mensaje)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.mensaje_archivo
    ADD CONSTRAINT fk_mensaje_archivo_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.fuente_mensaje
    ADD CONSTRAINT fk_fuente_mensaje_id_mensaje
    FOREIGN KEY (id_mensaje)
    REFERENCES asistencia.mensaje_conversacion (id_mensaje)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.fuente_mensaje
    ADD CONSTRAINT fk_fuente_mensaje_id_archivo
    FOREIGN KEY (id_archivo)
    REFERENCES administrativo.archivo_documental (id_archivo)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.fuente_mensaje
    ADD CONSTRAINT fk_fuente_mensaje_id_fragmento_documental
    FOREIGN KEY (id_fragmento_documental)
    REFERENCES transversal.fragmento_documental (id_fragmento_documental)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.fuente_mensaje
    ADD CONSTRAINT fk_fuente_mensaje_id_mensaje_fuente
    FOREIGN KEY (id_mensaje_fuente)
    REFERENCES asistencia.mensaje_conversacion (id_mensaje)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.fuente_mensaje
    ADD CONSTRAINT fk_fuente_mensaje_id_fuente_consulta
    FOREIGN KEY (id_fuente_consulta)
    REFERENCES asistencia.fuente_mensaje (id_fuente_mensaje)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.propuesta_operacion
    ADD CONSTRAINT fk_propuesta_operacion_id_cuenta_propietaria
    FOREIGN KEY (id_cuenta_propietaria)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.propuesta_operacion
    ADD CONSTRAINT fk_propuesta_operacion_id_mensaje_origen
    FOREIGN KEY (id_mensaje_origen)
    REFERENCES asistencia.mensaje_conversacion (id_mensaje)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.version_propuesta_operacion
    ADD CONSTRAINT fk_version_propuesta_operacion_id_propuesta_operacion
    FOREIGN KEY (id_propuesta_operacion)
    REFERENCES asistencia.propuesta_operacion (id_propuesta_operacion)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.version_propuesta_operacion
    ADD CONSTRAINT fk_version_propuesta_operacion_id_mensaje_preparacion
    FOREIGN KEY (id_mensaje_preparacion)
    REFERENCES asistencia.mensaje_conversacion (id_mensaje)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.recordatorio
    ADD CONSTRAINT fk_recordatorio_id_cuenta_propietaria
    FOREIGN KEY (id_cuenta_propietaria)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.recordatorio
    ADD CONSTRAINT fk_recordatorio_id_cuenta_destinataria
    FOREIGN KEY (id_cuenta_destinataria)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.evaluacion_proactiva
    ADD CONSTRAINT fk_evaluacion_proactiva_id_recordatorio
    FOREIGN KEY (id_recordatorio)
    REFERENCES asistencia.recordatorio (id_recordatorio)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE asistencia.recurso_evaluacion_proactiva
    ADD CONSTRAINT fk_recurso_evaluacion_proactiva_id_evaluacion_proactiva
    FOREIGN KEY (id_evaluacion_proactiva)
    REFERENCES asistencia.evaluacion_proactiva (id_evaluacion_proactiva)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE academico.escenario_demanda
    ADD CONSTRAINT fk_escenario_demanda_id_evaluacion_demanda
    FOREIGN KEY (id_evaluacion_demanda)
    REFERENCES academico.evaluacion_demanda (id_evaluacion_demanda)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

ALTER TABLE transversal.aviso_pendiente
    ADD CONSTRAINT fk_aviso_pendiente_id_cuenta_destinataria
    FOREIGN KEY (id_cuenta_destinataria)
    REFERENCES seguridad.cuenta_personal (id_cuenta)
    ON UPDATE NO ACTION ON DELETE RESTRICT;

-- 10 - Unicidades adicionales justificadas por notas vigentes.
-- Normalizacion inicial: minúsculas y recorte de espacios exteriores, sin eliminar tildes.
-- La unicidad cruzada se refuerza con trigger y cerrojo transaccional en seccion 12A.
CREATE UNIQUE INDEX ux_cuenta_correo_vigente_normalizado
    ON seguridad.cuenta_personal (lower(btrim(correo_institucional)));
CREATE UNIQUE INDEX ux_cuenta_correo_pendiente_normalizado
    ON seguridad.cuenta_personal (lower(btrim(correo_pendiente_verificacion)))
    WHERE correo_pendiente_verificacion IS NOT NULL;
CREATE UNIQUE INDEX ux_cuenta_identificador_normalizado
    ON seguridad.cuenta_personal (lower(btrim(identificador_personal)));
CREATE UNIQUE INDEX ux_rol_nombre_normalizado
    ON seguridad.rol (lower(btrim(nombre)));
CREATE UNIQUE INDEX ux_asignacion_rol_abierta
    ON seguridad.asignacion_rol (id_cuenta, id_rol) WHERE fecha_fin IS NULL;
CREATE UNIQUE INDEX ux_procesamiento_archivo_habilitado
    ON transversal.procesamiento_documental (id_archivo)
    WHERE fecha_habilitacion_recuperacion IS NOT NULL AND fecha_deshabilitacion_recuperacion IS NULL;
CREATE UNIQUE INDEX ux_publicacion_version_operativa
    ON transversal.version_publicacion (id_publicacion)
    WHERE fecha_publicacion IS NOT NULL AND fecha_sustitucion IS NULL AND fecha_retiro IS NULL;
CREATE UNIQUE INDEX ux_entrega_correo_intento
    ON transversal.entrega_notificacion (id_notificacion, referencia_destino, numero_intento)
    WHERE canal_entrega = 'CORREO';
CREATE UNIQUE INDEX ux_entrega_push_intento
    ON transversal.entrega_notificacion (id_notificacion, id_suscripcion_push, numero_intento)
    WHERE canal_entrega = 'PUSH';

-- 11 - Indices no unicos: seleccion inicial para consultas documentadas.
CREATE INDEX ix_asignacion_rol_cuenta ON seguridad.asignacion_rol (id_cuenta, fecha_inicio);
CREATE INDEX ix_sesion_usuario_cuenta ON seguridad.sesion_usuario (id_cuenta, fecha_expiracion);
CREATE INDEX ix_token_seguridad_cuenta ON seguridad.token_seguridad (id_cuenta, tipo_token, fecha_expiracion);
CREATE INDEX ix_auditoria_fecha ON seguridad.auditoria (fecha_hora);
CREATE INDEX ix_auditoria_actor ON seguridad.auditoria (id_cuenta_actor, fecha_hora);
CREATE INDEX ix_solicitud_estudiantil_registro ON administrativo.solicitud_estudiantil (registro_universitario);
CREATE INDEX ix_solicitud_ambiente_ambiente ON administrativo.solicitud_ambiente (id_ambiente_solicitado);
CREATE INDEX ix_notificacion_destinatario ON transversal.notificacion (id_cuenta_destinataria, fecha_generacion);
CREATE INDEX ix_aviso_pendiente_proximo ON transversal.aviso_pendiente (fecha_proximo_intento) WHERE fecha_finalizacion IS NULL;
CREATE INDEX ix_conversacion_cuenta ON asistencia.conversacion (id_cuenta, fecha_creacion);

-- 12 - Datos iniciales autorizados: solamente los cinco modulos.
-- No se crean usuarios, passwords ni permisos ficticios; los tres roles documentados se agregan en 12A.
INSERT INTO seguridad.modulo (codigo_modulo, nombre) VALUES
    ('M01', 'Seguridad'),
    ('M02', 'Administrativo'),
    ('M03', 'Académico'),
    ('M04', 'Transversal'),
    ('M05', 'Asistencia inteligente');

-- 12A - M01: restricciones fisicas complementarias (RF-01..04, RF-28, CU-01..04,
-- RN-01, RN-02, RBD-02; decisiones D-07..10; notas vigentes v0.6.2).
-- Codigos fisicos propuestos para estados expresamente descritos por los requisitos.
-- EJECUTADA distingue recuperacion extraordinaria de aceptacion humana ordinaria.
-- No se definen aqui duraciones de tokens, algoritmo de hash ni catalogo de permisos.
ALTER TABLE seguridad.cuenta_personal
    ADD CONSTRAINT ck_cuenta_estado CHECK (estado_cuenta IN ('PENDIENTE_ACTIVACION','ACTIVA','INACTIVA')),
    ADD CONSTRAINT ck_cuenta_tema CHECK (tema_preferido IN ('CLARO','OSCURO','AUTOMATICO')),
    ADD CONSTRAINT ck_cuenta_hash_no_vacio CHECK (hash_contrasena IS NULL OR btrim(hash_contrasena) <> ''),
    ADD CONSTRAINT ck_cuenta_credencial_estado CHECK (
        (estado_cuenta = 'PENDIENTE_ACTIVACION' AND hash_contrasena IS NULL) OR
        (estado_cuenta IN ('ACTIVA','INACTIVA') AND hash_contrasena IS NOT NULL AND correo_verificado_en IS NOT NULL)),
    ADD CONSTRAINT ck_cuenta_verificacion_fecha CHECK (correo_verificado_en >= fecha_creacion),
    ADD CONSTRAINT ck_cuenta_bienvenida_fecha CHECK (fecha_bienvenida_atendida >= fecha_creacion),
    ADD CONSTRAINT ck_cuenta_identificador_control CHECK (identificador_personal !~ '[[:cntrl:]]');

ALTER TABLE seguridad.rol
    ADD CONSTRAINT ck_rol_tipo CHECK (tipo_rol IN ('PREDEFINIDO','CONFIGURABLE')),
    ADD CONSTRAINT ck_rol_estado CHECK (estado_rol IN ('ACTIVO','INACTIVO')),
    ADD CONSTRAINT ck_rol_nombre CHECK (btrim(nombre) <> '' AND nombre !~ '[[:cntrl:]]'),
    ADD CONSTRAINT ck_rol_codigo CHECK (codigo_rol ~ '^[A-Z][A-Z0-9_]*$'),
    ADD CONSTRAINT ck_rol_predefinido CHECK ((tipo_rol = 'PREDEFINIDO') =
        (codigo_rol IN ('DIRECTOR','COORDINADOR','PERSONAL_APOYO'))),
    ADD CONSTRAINT ck_rol_protegido CHECK (es_protegido = (codigo_rol = 'DIRECTOR')
        AND (NOT es_protegido OR estado_rol = 'ACTIVO'));

ALTER TABLE seguridad.transferencia_titularidad
    ADD CONSTRAINT ck_transferencia_tipo_estado CHECK (
        (tipo_transferencia = 'ORDINARIA' AND estado_transferencia IN ('PENDIENTE','ACEPTADA','RECHAZADA','CANCELADA'))
        OR (tipo_transferencia = 'EXTRAORDINARIA' AND estado_transferencia = 'EJECUTADA')),
    ADD CONSTRAINT ck_transferencia_cierre CHECK ((fecha_cierre IS NULL) = (estado_transferencia = 'PENDIENTE')),
    ADD CONSTRAINT ck_transferencia_entrante CHECK ((id_asignacion_entrante IS NOT NULL) =
        (estado_transferencia IN ('ACEPTADA','EJECUTADA'))),
    ADD CONSTRAINT ck_transferencia_cancelacion CHECK (
        (estado_transferencia = 'CANCELADA' AND motivo_cancelacion IS NOT NULL AND btrim(motivo_cancelacion) <> '')
        OR (estado_transferencia <> 'CANCELADA' AND motivo_cancelacion IS NULL)),
    ADD CONSTRAINT ck_transferencia_evidencia CHECK (
        (tipo_transferencia = 'ORDINARIA' AND num_nonnulls(motivo_recuperacion,referencia_operador_tecnico,referencia_autorizacion_extraordinaria) = 0)
        OR (tipo_transferencia = 'EXTRAORDINARIA'
            AND num_nonnulls(motivo_recuperacion,referencia_operador_tecnico,referencia_autorizacion_extraordinaria) = 3
            AND btrim(motivo_recuperacion) <> '' AND btrim(referencia_operador_tecnico) <> ''
            AND btrim(referencia_autorizacion_extraordinaria) <> ''));
CREATE UNIQUE INDEX ux_transferencia_pendiente
    ON seguridad.transferencia_titularidad (id_asignacion_saliente) WHERE estado_transferencia = 'PENDIENTE';
CREATE UNIQUE INDEX ux_transferencia_ejecutada
    ON seguridad.transferencia_titularidad (id_asignacion_saliente) WHERE estado_transferencia IN ('ACEPTADA','EJECUTADA');

ALTER TABLE seguridad.token_seguridad
    ADD CONSTRAINT ck_token_hash_no_vacio CHECK (btrim(hash_token) <> ''),
    ADD CONSTRAINT ck_token_tipo_no_vacio CHECK (btrim(tipo_token) <> ''),
    ADD CONSTRAINT ck_token_destino_no_vacio CHECK (correo_destino IS NULL OR btrim(correo_destino) <> '');
ALTER TABLE seguridad.sesion_usuario
    ADD CONSTRAINT ck_sesion_hash_no_vacio CHECK (btrim(hash_identificador_sesion) <> '');
ALTER TABLE seguridad.auditoria
    ADD CONSTRAINT ck_auditoria_accion_no_vacia CHECK (btrim(accion) <> ''),
    ADD CONSTRAINT ck_auditoria_resultado_no_vacio CHECK (btrim(resultado) <> ''),
    ADD CONSTRAINT ck_auditoria_canal_no_vacio CHECK (btrim(canal) <> ''),
    ADD CONSTRAINT ck_auditoria_recurso_no_vacio CHECK (tipo_recurso IS NULL OR
        (btrim(tipo_recurso) <> '' AND btrim(id_recurso) <> ''));

-- Exclusividad provisional de escrituras sensibles de varios modulos. No bloquea consultas simples.
-- v0.7: POA, actividad, seguimientos, vinculos de seguimiento y escenarios no usan este cerrojo.
-- El resto se conserva hasta validar concurrencia. Backend: obtener el cerrojo antes de bloqueos de fila cuando aplique.
-- Un unico cerrojo transaccional local a esta BD evita carreras entre tablas.
-- READ COMMITTED es obligatorio para estas escrituras: los SELECT de los triggers
-- VOLATILE deben observar el estado comprometido despues de obtener el cerrojo.
-- Backend: adquirir este mismo cerrojo antes de SELECT FOR UPDATE en operaciones
-- de M01; mantener la transaccion corta; ante 40P01 reintentar la unidad completa.
CREATE FUNCTION seguridad.fn_serializar_m01() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION USING ERRCODE = '0A000', MESSAGE = 'Las escrituras sensibles de M01 requieren READ COMMITTED';
    END IF;
    PERFORM pg_advisory_xact_lock(20261126, 101);
    RETURN NULL;
END;
$$;
CREATE TRIGGER trg_00_serializar_cuenta_personal
    BEFORE INSERT OR UPDATE OR DELETE ON seguridad.cuenta_personal
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_rol
    BEFORE INSERT OR UPDATE OR DELETE ON seguridad.rol
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_permiso
    BEFORE INSERT OR UPDATE OR DELETE ON seguridad.permiso
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_rol_permiso
    BEFORE INSERT OR UPDATE OR DELETE ON seguridad.rol_permiso
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_asignacion_rol
    BEFORE INSERT OR UPDATE OR DELETE ON seguridad.asignacion_rol
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_transferencia_titularidad
    BEFORE INSERT OR UPDATE OR DELETE ON seguridad.transferencia_titularidad
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_token_seguridad
    BEFORE INSERT OR UPDATE OR DELETE ON seguridad.token_seguridad
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_sesion_usuario
    BEFORE INSERT OR UPDATE OR DELETE ON seguridad.sesion_usuario
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

-- D-08: los dos indices individuales no cubren la colision cruzada.
CREATE FUNCTION seguridad.fn_cuenta_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Conservar la cuenta personal y su historial';
    END IF;
    IF TG_OP = 'INSERT' AND NEW.estado_cuenta <> 'PENDIENTE_ACTIVACION' THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Toda nueva cuenta inicia pendiente de activacion';
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF OLD.estado_cuenta IS DISTINCT FROM NEW.estado_cuenta AND NOT (
            (OLD.estado_cuenta = 'PENDIENTE_ACTIVACION' AND NEW.estado_cuenta = 'ACTIVA') OR
            (OLD.estado_cuenta = 'ACTIVA' AND NEW.estado_cuenta = 'INACTIVA') OR
            (OLD.estado_cuenta = 'INACTIVA' AND NEW.estado_cuenta = 'ACTIVA')) THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Transicion de cuenta no admitida';
        END IF;
        IF NEW.id_cuenta <> OLD.id_cuenta OR NEW.fecha_creacion <> OLD.fecha_creacion THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Identidad y alta de cuenta inmutables';
        END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM seguridad.cuenta_personal c
        WHERE c.id_cuenta IS DISTINCT FROM NEW.id_cuenta
          AND (lower(btrim(c.correo_institucional)) = lower(btrim(NEW.correo_pendiente_verificacion))
            OR lower(btrim(c.correo_pendiente_verificacion)) = lower(btrim(NEW.correo_institucional)))) THEN
        RAISE EXCEPTION USING ERRCODE = '23505', MESSAGE = 'Correo ya reservado por otra cuenta';
    END IF;
    IF NEW.estado_cuenta <> 'ACTIVA' AND EXISTS (
        SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING (id_rol)
        WHERE a.id_cuenta = NEW.id_cuenta AND a.fecha_fin IS NULL AND r.es_protegido) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'El titular vigente debe conservar una cuenta activa';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_cuenta_integridad BEFORE INSERT OR UPDATE OR DELETE ON seguridad.cuenta_personal
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_cuenta_integridad();

-- Revocacion persistente de sesiones al desactivar. No altera la historia.
-- Recuperacion de contrasena, cambio de correo y tokens renovables: politica backend pendiente.
CREATE FUNCTION seguridad.fn_revocar_sesiones_desactivacion() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF OLD.estado_cuenta = 'ACTIVA' AND NEW.estado_cuenta = 'INACTIVA' THEN
        UPDATE seguridad.sesion_usuario SET fecha_revocacion = greatest(clock_timestamp(),fecha_inicio),
            motivo_revocacion = 'DESACTIVACION_CUENTA'
        WHERE id_cuenta = NEW.id_cuenta AND fecha_revocacion IS NULL AND fecha_cierre IS NULL;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_cuenta_revocar_sesiones AFTER UPDATE OF estado_cuenta ON seguridad.cuenta_personal
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_revocar_sesiones_desactivacion();

-- Roles predefinidos: conservar identidad; Director no editable por flujo ordinario.
CREATE FUNCTION seguridad.fn_rol_integridad() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Los roles se conservan; no se eliminan';
    END IF;
    IF OLD.es_protegido OR NEW.id_rol <> OLD.id_rol OR NEW.codigo_rol <> OLD.codigo_rol
        OR NEW.tipo_rol <> OLD.tipo_rol OR NEW.es_protegido <> OLD.es_protegido THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Rol protegido o identidad de rol no modificable';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_rol_integridad BEFORE UPDATE OR DELETE ON seguridad.rol
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_rol_integridad();

CREATE FUNCTION seguridad.fn_rol_permiso_integridad() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_rol seguridad.rol%ROWTYPE;
    v_permiso seguridad.permiso%ROWTYPE;
BEGIN
    IF TG_OP IN ('UPDATE','DELETE') THEN
        IF EXISTS (SELECT 1 FROM seguridad.rol WHERE id_rol = OLD.id_rol AND es_protegido)
            AND current_user <> 'di_propietario' THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'Configuracion del Director reservada a migracion tecnica';
        END IF;
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    SELECT * INTO STRICT v_rol FROM seguridad.rol WHERE id_rol = NEW.id_rol;
    SELECT * INTO STRICT v_permiso FROM seguridad.permiso WHERE id_permiso = NEW.id_permiso;
    IF (v_rol.es_protegido AND current_user <> 'di_propietario')
       OR (v_permiso.reservado_director AND NOT v_rol.es_protegido)
       OR NOT v_permiso.disponible THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Permiso reservado, no disponible o rol protegido';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_rol_permiso_integridad BEFORE INSERT OR UPDATE OR DELETE ON seguridad.rol_permiso
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_rol_permiso_integridad();
CREATE FUNCTION seguridad.fn_permiso_integridad() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.reservado_director AND EXISTS (SELECT 1 FROM seguridad.rol_permiso rp
        JOIN seguridad.rol r USING (id_rol) WHERE rp.id_permiso = NEW.id_permiso AND NOT r.es_protegido) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Retirar asociaciones incompatibles antes de reservar permiso';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_permiso_integridad BEFORE UPDATE OF reservado_director ON seguridad.permiso
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_permiso_integridad();

-- Intervalos [inicio,fin). No se imponen reglas de incompatibilidad entre roles
-- distintos no previstas; si se aprueban, se completaran en autorizacion.
CREATE FUNCTION seguridad.fn_asignacion_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_protegido boolean; v_estado_rol varchar(20);
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Conservar historial de asignaciones';
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF (NEW.id_asignacion,NEW.id_cuenta,NEW.id_rol,NEW.fecha_inicio) IS DISTINCT FROM
            (OLD.id_asignacion,OLD.id_cuenta,OLD.id_rol,OLD.fecha_inicio)
            OR (OLD.fecha_fin IS NOT NULL AND NEW.fecha_fin IS DISTINCT FROM OLD.fecha_fin) THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Asignacion historica inmutable; cerrar y crear nueva';
        END IF;
    END IF;
    SELECT es_protegido,estado_rol INTO STRICT v_protegido,v_estado_rol FROM seguridad.rol WHERE id_rol = NEW.id_rol;
    IF TG_OP = 'INSERT' AND (v_estado_rol <> 'ACTIVO' OR NOT EXISTS (
        SELECT 1 FROM seguridad.cuenta_personal WHERE id_cuenta = NEW.id_cuenta
            AND estado_cuenta IN ('ACTIVA','PENDIENTE_ACTIVACION'))) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Nueva asignacion a cuenta o rol no habilitado';
    END IF;
    IF NEW.fecha_fin IS NOT NULL AND NEW.fecha_fin <= NEW.fecha_inicio THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Intervalo de asignacion invalido';
    END IF;
    IF v_protegido THEN
        IF NEW.fecha_inicio > clock_timestamp() OR NEW.fecha_fin > clock_timestamp() THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'La titularidad del Director no se programa a futuro';
        END IF;
        IF NEW.fecha_fin IS NULL AND NOT EXISTS (SELECT 1 FROM seguridad.cuenta_personal
            WHERE id_cuenta = NEW.id_cuenta AND estado_cuenta = 'ACTIVA') THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'El nuevo titular debe estar activo';
        END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM seguridad.asignacion_rol a
        WHERE a.id_asignacion IS DISTINCT FROM NEW.id_asignacion AND a.id_rol = NEW.id_rol
          AND (v_protegido OR a.id_cuenta = NEW.id_cuenta)
          AND tstzrange(a.fecha_inicio,a.fecha_fin,'[)') && tstzrange(NEW.fecha_inicio,NEW.fecha_fin,'[)')) THEN
        RAISE EXCEPTION USING ERRCODE = '23P01', MESSAGE = 'Asignaciones de rol superpuestas';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_asignacion_integridad BEFORE INSERT OR UPDATE OR DELETE ON seguridad.asignacion_rol
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_asignacion_integridad();

CREATE FUNCTION seguridad.fn_revocar_sesiones_transferencia() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF OLD.fecha_fin IS NULL AND NEW.fecha_fin IS NOT NULL AND EXISTS (
        SELECT 1 FROM seguridad.rol WHERE id_rol = NEW.id_rol AND es_protegido) THEN
        UPDATE seguridad.sesion_usuario SET fecha_revocacion = greatest(clock_timestamp(),fecha_inicio),
            motivo_revocacion = 'TRANSFERENCIA_TITULARIDAD'
        WHERE id_cuenta = NEW.id_cuenta AND fecha_revocacion IS NULL AND fecha_cierre IS NULL;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_asignacion_revocar_sesiones AFTER UPDATE OF fecha_fin ON seguridad.asignacion_rol
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_revocar_sesiones_transferencia();

CREATE FUNCTION seguridad.fn_transferencia_integridad() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_saliente seguridad.asignacion_rol%ROWTYPE;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Conservar evidencia de transferencia';
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF OLD.estado_transferencia <> 'PENDIENTE' OR
            (NEW.id_transferencia,NEW.id_asignacion_saliente,NEW.id_cuenta_nuevo_titular,NEW.fecha_solicitud,NEW.tipo_transferencia)
            IS DISTINCT FROM
            (OLD.id_transferencia,OLD.id_asignacion_saliente,OLD.id_cuenta_nuevo_titular,OLD.fecha_solicitud,OLD.tipo_transferencia) THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Transferencia cerrada o contexto original inmutable';
        END IF;
    ELSIF NEW.tipo_transferencia = 'ORDINARIA' AND NEW.estado_transferencia <> 'PENDIENTE' THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Transferencia ordinaria debe iniciar pendiente';
    END IF;
    SELECT * INTO STRICT v_saliente FROM seguridad.asignacion_rol WHERE id_asignacion = NEW.id_asignacion_saliente;
    IF NOT EXISTS (SELECT 1 FROM seguridad.rol WHERE id_rol = v_saliente.id_rol AND es_protegido)
        OR v_saliente.id_cuenta = NEW.id_cuenta_nuevo_titular OR NEW.fecha_solicitud < v_saliente.fecha_inicio THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Asignacion saliente o destinatario incompatibles';
    END IF;
    IF NEW.estado_transferencia IN ('PENDIENTE','ACEPTADA','EJECUTADA') AND NOT EXISTS (
        SELECT 1 FROM seguridad.cuenta_personal WHERE id_cuenta = NEW.id_cuenta_nuevo_titular AND estado_cuenta = 'ACTIVA') THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'El nuevo titular debe estar activo';
    END IF;
    IF NEW.estado_transferencia = 'PENDIENTE' AND v_saliente.fecha_fin IS NOT NULL THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'La asignacion saliente ya fue cerrada';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_transferencia_integridad BEFORE INSERT OR UPDATE OR DELETE ON seguridad.transferencia_titularidad
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_transferencia_integridad();

-- Verificacion al COMMIT. Permite cerrar la asignacion anterior, insertar la
-- entrante y confirmar la transferencia dentro de la MISMA transaccion.
-- Primer titular: unico origen de la cadena; su provision sigue restringida
-- al backend administrativo. Se admite cero titular solo antes de ese alta.
CREATE FUNCTION seguridad.fn_titularidad_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_total bigint; v_abiertas bigint; v_raices bigint;
BEGIN
    SELECT count(*),count(*) FILTER (WHERE a.fecha_fin IS NULL),
        count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM seguridad.transferencia_titularidad t
            WHERE t.id_asignacion_entrante = a.id_asignacion AND t.estado_transferencia IN ('ACEPTADA','EJECUTADA')))
    INTO v_total,v_abiertas,v_raices
    FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING (id_rol) WHERE r.es_protegido;
    IF v_total > 0 AND (v_abiertas <> 1 OR v_raices <> 1) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Debe existir una sola cadena de titularidad y un titular vigente';
    END IF;
    IF EXISTS (SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING (id_rol)
        WHERE r.es_protegido AND a.fecha_fin IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM seguridad.transferencia_titularidad t WHERE t.id_asignacion_saliente = a.id_asignacion
                AND t.estado_transferencia IN ('ACEPTADA','EJECUTADA'))) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Cierre de titularidad sin transferencia ejecutada';
    END IF;
    IF EXISTS (SELECT 1 FROM seguridad.transferencia_titularidad t
        JOIN seguridad.asignacion_rol a ON a.id_asignacion = t.id_asignacion_saliente
        LEFT JOIN seguridad.asignacion_rol b ON b.id_asignacion = t.id_asignacion_entrante
        WHERE (t.estado_transferencia = 'PENDIENTE' AND a.fecha_fin IS NOT NULL)
           OR (t.estado_transferencia IN ('ACEPTADA','EJECUTADA') AND
               (a.fecha_fin IS DISTINCT FROM t.fecha_cierre OR b.fecha_inicio IS DISTINCT FROM a.fecha_fin
                OR b.id_rol IS DISTINCT FROM a.id_rol OR b.id_cuenta IS DISTINCT FROM t.id_cuenta_nuevo_titular))) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Transferencia y asignaciones no coinciden';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_titularidad_final_asignacion
    AFTER INSERT OR UPDATE ON seguridad.asignacion_rol DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_titularidad_final();
CREATE CONSTRAINT TRIGGER trg_titularidad_final_transferencia
    AFTER INSERT OR UPDATE ON seguridad.transferencia_titularidad DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_titularidad_final();

-- Un token emitido no se recicla. El backend debe validar tipo, destino, cuenta,
-- prueba y hash; consumir con UPDATE condicional y comprobar una fila afectada.
CREATE FUNCTION seguridad.fn_token_integridad() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF (NEW.id_token,NEW.id_cuenta,NEW.tipo_token,NEW.correo_destino,NEW.hash_token,NEW.fecha_creacion,NEW.fecha_expiracion)
        IS DISTINCT FROM (OLD.id_token,OLD.id_cuenta,OLD.tipo_token,OLD.correo_destino,OLD.hash_token,OLD.fecha_creacion,OLD.fecha_expiracion)
        OR (OLD.fecha_consumo IS NOT NULL AND NEW.fecha_consumo IS DISTINCT FROM OLD.fecha_consumo)
        OR (OLD.fecha_revocacion IS NOT NULL AND NEW.fecha_revocacion IS DISTINCT FROM OLD.fecha_revocacion) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Token emitido o terminal no modificable';
    END IF;
    IF OLD.fecha_consumo IS NULL AND NEW.fecha_consumo IS NOT NULL AND
        (OLD.fecha_revocacion IS NOT NULL OR clock_timestamp() >= OLD.fecha_expiracion) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Token revocado o expirado';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_token_integridad BEFORE UPDATE ON seguridad.token_seguridad
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_token_integridad();

CREATE FUNCTION seguridad.fn_sesion_integridad() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NOT EXISTS (SELECT 1 FROM seguridad.cuenta_personal WHERE id_cuenta = NEW.id_cuenta AND estado_cuenta = 'ACTIVA') THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'No se emiten sesiones a cuentas no activas';
        END IF;
    ELSE
        IF (NEW.id_sesion,NEW.id_cuenta,NEW.hash_identificador_sesion,NEW.fecha_inicio)
           IS DISTINCT FROM (OLD.id_sesion,OLD.id_cuenta,OLD.hash_identificador_sesion,OLD.fecha_inicio)
           OR (OLD.fecha_revocacion IS NOT NULL AND NEW.fecha_revocacion IS DISTINCT FROM OLD.fecha_revocacion)
           OR (OLD.fecha_cierre IS NOT NULL AND NEW.fecha_cierre IS DISTINCT FROM OLD.fecha_cierre) THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'No se transfiere ni reactiva una sesion terminal';
        END IF;
        IF NEW.fecha_expiracion > OLD.fecha_expiracion AND
            (OLD.fecha_revocacion IS NOT NULL OR OLD.fecha_cierre IS NOT NULL OR OLD.fecha_expiracion <= clock_timestamp()) THEN
            RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'No se extiende una sesion terminal o vencida';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_sesion_integridad BEFORE INSERT OR UPDATE ON seguridad.sesion_usuario
    FOR EACH ROW EXECUTE FUNCTION seguridad.fn_sesion_integridad();

-- CU-04: bitacora de solo adicion. No pretende proteger contra superusuario
-- ni reemplazar respaldos. La seleccion de campos JSONB sin secretos es backend.
CREATE FUNCTION seguridad.fn_auditoria_inmutable() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'La auditoria es de solo adicion';
END;
$$;
CREATE TRIGGER trg_auditoria_inmutable BEFORE UPDATE OR DELETE OR TRUNCATE ON seguridad.auditoria
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_auditoria_inmutable();

-- Roles institucionales previstos por RF-03. No se asigna ningun permiso
-- inventado ni se crea el primer titular. Los roles tecnicos son distintos.
INSERT INTO seguridad.rol (codigo_rol,nombre,tipo_rol,es_protegido,estado_rol) VALUES
    ('DIRECTOR','Director de Carrera','PREDEFINIDO',TRUE,'ACTIVO'),
    ('COORDINADOR','Coordinador/a','PREDEFINIDO',FALSE,'ACTIVO'),
    ('PERSONAL_APOYO','Personal de apoyo','PREDEFINIDO',FALSE,'ACTIVO');

-- 12B - M02 Administrativo: candidato de integridad fisica v0.3.
-- Codigos tecnicos propuestos, pendientes de ratificacion de catalogos institucionales.
-- No convertir fuentes historicas incompletas en registros confirmados ficticios.
-- Las escrituras sensibles comparten el cerrojo de M01 para evitar carreras con
-- cambios de titularidad y evidencia. READ COMMITTED; adquirir antes de bloquear filas.
-- Transacciones breves; no mantener el cerrojo durante servicios externos.

ALTER TABLE administrativo.archivo_documental ADD CONSTRAINT ck_archivo_documental_soporte_metadatos CHECK ((tipo_soporte = 'DIGITAL' AND NULLIF(btrim(referencia_almacenamiento),'') IS NOT NULL AND NULLIF(btrim(tipo_contenido),'') IS NOT NULL AND tamano_bytes IS NOT NULL AND NULLIF(btrim(hash_contenido),'') IS NOT NULL) OR (tipo_soporte = 'FISICO' AND NULLIF(btrim(referencia_documento),'') IS NOT NULL AND num_nonnulls(referencia_almacenamiento,tipo_contenido,tamano_bytes,hash_contenido)=0));

ALTER TABLE administrativo.archivo_documental ADD CONSTRAINT ck_archivo_documental_nombre_no_vacio CHECK (btrim(nombre_original) <> '');

ALTER TABLE administrativo.correspondencia ADD CONSTRAINT ck_correspondencia_sentido CHECK (sentido IN ('ENTRANTE','SALIENTE'));

ALTER TABLE administrativo.perfil_profesional_archivo ADD CONSTRAINT ck_perfil_profesional_archivo_version_cv CHECK ((funcion_documento = 'CV') = (numero_version_cv IS NOT NULL));

ALTER TABLE administrativo.registro_docente ADD CONSTRAINT ck_registro_docente_contexto_individual_cobertura CHECK ((naturaleza_registro='SOLICITUD_INDIVIDUAL' AND tipo_actuacion IN ('INTERINATO','SUPLENCIA','ANIO_SABATICO') AND id_profesional_referencia IS NOT NULL AND NULLIF(btrim(nombre_docente_documentado),'') IS NOT NULL AND id_periodo_academico IS NOT NULL AND (modalidad_academica IS NULL OR modalidad_academica IN ('PRESENCIAL','VIRTUAL'))) OR (naturaleza_registro='COBERTURA' AND NULLIF(btrim(referencia_cobertura),'') IS NOT NULL AND (modalidad_academica IS NULL OR modalidad_academica IN ('PRESENCIAL','VIRTUAL','AMBAS'))));

ALTER TABLE administrativo.reserva_ambiente ADD CONSTRAINT ck_reserva_ambiente_situacion CHECK (situacion_reserva IN ('CONFIRMADA','CANCELADA'));

ALTER TABLE administrativo.referencia_presupuestaria_poa ADD CONSTRAINT ck_referencia_presupuestaria_poa_moneda_formato CHECK (moneda ~ '^[A-Z]{3}$');

ALTER TABLE administrativo.antecedente_titulacion ADD CONSTRAINT ck_antecedente_titulacion_estado_fecha CHECK ((estado_titulacion='TITULADO' AND fecha_titulacion IS NOT NULL) OR (estado_titulacion='EN_PROCESO' AND fecha_titulacion IS NULL));

ALTER TABLE administrativo.antecedente_titulacion ADD CONSTRAINT ck_antecedente_titulacion_orden_fechas CHECK (fecha_inicio_proceso IS NULL OR fecha_titulacion IS NULL OR fecha_titulacion >= fecha_inicio_proceso);

ALTER TABLE administrativo.antecedente_titulacion ADD CONSTRAINT ck_antecedente_titulacion_gestion_positiva CHECK (gestion_referencia > 0);

ALTER TABLE administrativo.autoria_trabajo ADD CONSTRAINT ck_autoria_trabajo_identificacion CHECK (NULLIF(btrim(nombre_autor),'') IS NOT NULL OR NULLIF(btrim(referencia_autor),'') IS NOT NULL);

ALTER TABLE administrativo.estudiante_referencia ADD CONSTRAINT ck_estudiante_referencia_registro_no_vacio CHECK (btrim(registro_universitario) <> '');

ALTER TABLE administrativo.profesional_referencia ADD CONSTRAINT ck_profesional_referencia_nombre_no_vacio CHECK (btrim(nombre_completo) <> '');

CREATE TRIGGER trg_00_serializar_archivo_documental BEFORE INSERT OR UPDATE OR DELETE ON administrativo.archivo_documental
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_correspondencia BEFORE INSERT OR UPDATE OR DELETE ON administrativo.correspondencia
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_actuacion_correspondencia BEFORE INSERT OR UPDATE OR DELETE ON administrativo.actuacion_correspondencia
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_solicitud_estudiantil BEFORE INSERT OR UPDATE OR DELETE ON administrativo.solicitud_estudiantil
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_decision_solicitud_estudiantil BEFORE INSERT OR UPDATE OR DELETE ON administrativo.decision_solicitud_estudiantil
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_solicitud_estudiantil_archivo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.solicitud_estudiantil_archivo
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();





CREATE TRIGGER trg_00_serializar_registro_docente BEFORE INSERT OR UPDATE OR DELETE ON administrativo.registro_docente
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_decision_docente BEFORE INSERT OR UPDATE OR DELETE ON administrativo.decision_docente
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_registro_docente_archivo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.registro_docente_archivo
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_perfil_profesional_archivo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.perfil_profesional_archivo
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_registro_docente_perfil BEFORE INSERT OR UPDATE OR DELETE ON administrativo.registro_docente_perfil
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_invitacion_profesional BEFORE INSERT OR UPDATE OR DELETE ON administrativo.invitacion_profesional
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_ambiente BEFORE INSERT OR UPDATE OR DELETE ON administrativo.ambiente
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_solicitud_ambiente BEFORE INSERT OR UPDATE OR DELETE ON administrativo.solicitud_ambiente
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_decision_solicitud_ambiente BEFORE INSERT OR UPDATE OR DELETE ON administrativo.decision_solicitud_ambiente
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_reserva_ambiente BEFORE INSERT OR UPDATE OR DELETE ON administrativo.reserva_ambiente
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_solicitud_ambiente_archivo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.solicitud_ambiente_archivo
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_antecedente_titulacion BEFORE INSERT OR UPDATE OR DELETE ON administrativo.antecedente_titulacion
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_antecedente_titulacion_archivo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.antecedente_titulacion_archivo
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_trabajo_investigacion BEFORE INSERT OR UPDATE OR DELETE ON administrativo.trabajo_investigacion
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_autoria_trabajo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.autoria_trabajo
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE FUNCTION administrativo.fn_conservar_registro() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    END IF;
    RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Registro confirmado inmutable; documentar rectificacion autorizada';
END;
$$;

CREATE TRIGGER trg_conservar_decision_solicitud_estudiantil BEFORE UPDATE OR DELETE ON administrativo.decision_solicitud_estudiantil
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_decision_docente BEFORE UPDATE OR DELETE ON administrativo.decision_docente
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_decision_solicitud_ambiente BEFORE UPDATE OR DELETE ON administrativo.decision_solicitud_ambiente
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_seguimiento_actividad_poa BEFORE UPDATE OR DELETE ON administrativo.seguimiento_actividad_poa
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_seguimiento_actividad_archivo BEFORE UPDATE OR DELETE ON administrativo.seguimiento_actividad_archivo
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE FUNCTION administrativo.fn_archivo_identidad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF (NEW.id_archivo,NEW.nombre_original,NEW.tipo_soporte,NEW.referencia_documento,NEW.tipo_contenido,NEW.tamano_bytes,NEW.hash_contenido,NEW.procedencia_archivo,NEW.fecha_registro_archivo)
        IS DISTINCT FROM (OLD.id_archivo,OLD.nombre_original,OLD.tipo_soporte,OLD.referencia_documento,OLD.tipo_contenido,OLD.tamano_bytes,OLD.hash_contenido,OLD.procedencia_archivo,OLD.fecha_registro_archivo) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad documental inmutable; nueva fuente requiere nueva identidad';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_archivo_identidad BEFORE UPDATE ON administrativo.archivo_documental
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_archivo_identidad();

ALTER TABLE administrativo.decision_solicitud_estudiantil ADD CONSTRAINT ck_decision_solicitud_estudiantil_resultado CHECK (resultado_decision IN ('ACEPTADO','RECHAZADO'));

ALTER TABLE administrativo.decision_solicitud_estudiantil ADD CONSTRAINT ck_decision_solicitud_estudiantil_fundamento_rechazo CHECK (resultado_decision <> 'RECHAZADO' OR NULLIF(btrim(fundamento_decision),'') IS NOT NULL);

CREATE FUNCTION administrativo.fn_validar_decision_solicitud_estudiantil() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM administrativo.solicitud_estudiantil p WHERE p.id_solicitud_estudiantil=NEW.id_solicitud_estudiantil AND p.fecha_recepcion>NEW.fecha_decision) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Decision anterior al antecedente';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r ON r.id_rol=a.id_rol JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta WHERE a.id_cuenta=NEW.id_cuenta_decisor AND r.codigo_rol='DIRECTOR' AND r.estado_rol='ACTIVO' AND a.fecha_fin IS NULL AND a.fecha_inicio<=clock_timestamp() AND c.estado_cuenta='ACTIVA') THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Decision nueva requiere Director vigente';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM administrativo.solicitud_estudiantil_archivo x WHERE x.id_solicitud_estudiantil=NEW.id_solicitud_estudiantil AND x.es_sustento_decision) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Falta respaldo marcado de decision';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_decision_solicitud_estudiantil BEFORE INSERT ON administrativo.decision_solicitud_estudiantil
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_validar_decision_solicitud_estudiantil();

CREATE FUNCTION administrativo.fn_conservar_solicitud_estudiantil() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM administrativo.decision_solicitud_estudiantil d WHERE d.id_solicitud_estudiantil=OLD.id_solicitud_estudiantil) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Contexto decidido inmutable';
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_conservar_solicitud_estudiantil BEFORE UPDATE OR DELETE ON administrativo.solicitud_estudiantil
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_solicitud_estudiantil();

CREATE FUNCTION administrativo.fn_conservar_solicitud_estudiantil_archivo() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    END IF;
    IF TG_OP<>'INSERT' THEN
        IF EXISTS (SELECT 1 FROM administrativo.decision_solicitud_estudiantil d WHERE d.id_solicitud_estudiantil=OLD.id_solicitud_estudiantil) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Vinculo documental decidido inmutable';
        END IF;
    END IF;
    IF TG_OP<>'DELETE' THEN
        IF EXISTS (SELECT 1 FROM administrativo.decision_solicitud_estudiantil d WHERE d.id_solicitud_estudiantil=NEW.id_solicitud_estudiantil) AND (TG_OP='UPDATE' OR NEW.es_sustento_decision) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No modificar sustento de una decision confirmada';
        END IF;
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_conservar_solicitud_estudiantil_archivo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.solicitud_estudiantil_archivo
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_solicitud_estudiantil_archivo();

ALTER TABLE administrativo.decision_docente ADD CONSTRAINT ck_decision_docente_resultado CHECK (resultado_decision IN ('ACEPTADO','RECHAZADO'));

ALTER TABLE administrativo.decision_docente ADD CONSTRAINT ck_decision_docente_fundamento_rechazo CHECK (resultado_decision <> 'RECHAZADO' OR NULLIF(btrim(fundamento_decision),'') IS NOT NULL);

CREATE FUNCTION administrativo.fn_validar_decision_docente() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM administrativo.registro_docente p WHERE p.id_registro_docente=NEW.id_registro_docente AND p.fecha_referencia>NEW.fecha_decision) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Decision anterior al antecedente';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM administrativo.registro_docente p WHERE p.id_registro_docente=NEW.id_registro_docente AND p.naturaleza_registro='SOLICITUD_INDIVIDUAL') THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='La cobertura no genera decision individual';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r ON r.id_rol=a.id_rol JOIN seguridad.cuenta_personal c ON c.id_cuenta=a.id_cuenta WHERE a.id_cuenta=NEW.id_cuenta_decisor AND r.codigo_rol='DIRECTOR' AND r.estado_rol='ACTIVO' AND a.fecha_fin IS NULL AND a.fecha_inicio<=clock_timestamp() AND c.estado_cuenta='ACTIVA') THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Decision nueva requiere Director vigente';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM administrativo.registro_docente_archivo x WHERE x.id_registro_docente=NEW.id_registro_docente AND x.es_sustento_decision) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Falta respaldo marcado de decision';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_decision_docente BEFORE INSERT ON administrativo.decision_docente
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_validar_decision_docente();

CREATE FUNCTION administrativo.fn_conservar_registro_docente() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM administrativo.decision_docente d WHERE d.id_registro_docente=OLD.id_registro_docente) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Contexto decidido inmutable';
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF NEW.referencia_cobertura IS DISTINCT FROM OLD.referencia_cobertura AND EXISTS (SELECT 1 FROM administrativo.invitacion_profesional i WHERE i.id_registro_docente=OLD.id_registro_docente) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Cobertura usada por invitacion no modificable';
        END IF;
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_conservar_registro_docente BEFORE UPDATE OR DELETE ON administrativo.registro_docente
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro_docente();

CREATE FUNCTION administrativo.fn_conservar_registro_docente_archivo() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    END IF;
    IF TG_OP<>'INSERT' THEN
        IF EXISTS (SELECT 1 FROM administrativo.decision_docente d WHERE d.id_registro_docente=OLD.id_registro_docente) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Vinculo documental decidido inmutable';
        END IF;
    END IF;
    IF TG_OP<>'DELETE' THEN
        IF EXISTS (SELECT 1 FROM administrativo.decision_docente d WHERE d.id_registro_docente=NEW.id_registro_docente) AND (TG_OP='UPDATE' OR NEW.es_sustento_decision) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No modificar sustento de una decision confirmada';
        END IF;
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_conservar_registro_docente_archivo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.registro_docente_archivo
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro_docente_archivo();

ALTER TABLE administrativo.decision_solicitud_ambiente ADD CONSTRAINT ck_decision_solicitud_ambiente_resultado CHECK (resultado_decision IN ('ACEPTADO','RECHAZADO'));

ALTER TABLE administrativo.decision_solicitud_ambiente ADD CONSTRAINT ck_decision_solicitud_ambiente_fundamento_rechazo CHECK (resultado_decision <> 'RECHAZADO' OR NULLIF(btrim(fundamento_decision),'') IS NOT NULL);

CREATE FUNCTION administrativo.fn_conservar_solicitud_ambiente() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM administrativo.decision_solicitud_ambiente d WHERE d.id_solicitud_ambiente=OLD.id_solicitud_ambiente) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Contexto decidido inmutable';
    END IF;
    IF EXISTS (SELECT 1 FROM administrativo.reserva_ambiente r WHERE r.id_solicitud_ambiente=OLD.id_solicitud_ambiente) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Contexto de solicitud con reserva inmutable';
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_conservar_solicitud_ambiente BEFORE UPDATE OR DELETE ON administrativo.solicitud_ambiente
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_solicitud_ambiente();

CREATE FUNCTION administrativo.fn_conservar_solicitud_ambiente_archivo() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    END IF;
    IF TG_OP<>'INSERT' THEN
        IF EXISTS (SELECT 1 FROM administrativo.decision_solicitud_ambiente d WHERE d.id_solicitud_ambiente=OLD.id_solicitud_ambiente) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Vinculo documental decidido inmutable';
        END IF;
    END IF;
    IF TG_OP<>'DELETE' THEN
        IF EXISTS (SELECT 1 FROM administrativo.decision_solicitud_ambiente d WHERE d.id_solicitud_ambiente=NEW.id_solicitud_ambiente) AND (TG_OP='UPDATE' OR FALSE) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No modificar sustento de una decision confirmada';
        END IF;
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_conservar_solicitud_ambiente_archivo BEFORE INSERT OR UPDATE OR DELETE ON administrativo.solicitud_ambiente_archivo
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_solicitud_ambiente_archivo();

CREATE FUNCTION administrativo.fn_validar_invitacion_cv() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        IF (NEW.id_invitacion,NEW.id_registro_docente,NEW.id_perfil_profesional,NEW.id_archivo_cv_considerado,NEW.fecha_invitacion,NEW.contexto_invitacion,NEW.referencia_invitacion,NEW.id_archivo_evidencia) IS DISTINCT FROM
           (OLD.id_invitacion,OLD.id_registro_docente,OLD.id_perfil_profesional,OLD.id_archivo_cv_considerado,OLD.fecha_invitacion,OLD.contexto_invitacion,OLD.referencia_invitacion,OLD.id_archivo_evidencia) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Contexto de invitacion inmutable';
        END IF;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM administrativo.registro_docente WHERE id_registro_docente=NEW.id_registro_docente AND NULLIF(btrim(referencia_cobertura),'') IS NOT NULL) OR
       NOT EXISTS (SELECT 1 FROM administrativo.perfil_profesional_archivo WHERE id_perfil_profesional=NEW.id_perfil_profesional AND id_archivo=NEW.id_archivo_cv_considerado AND funcion_documento='CV' AND numero_version_cv IS NOT NULL) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Invitacion requiere cobertura y version CV exacta';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_invitacion_cv BEFORE INSERT OR UPDATE ON administrativo.invitacion_profesional
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_validar_invitacion_cv();

CREATE TRIGGER trg_conservar_invitacion BEFORE DELETE ON administrativo.invitacion_profesional
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE FUNCTION administrativo.fn_conservar_cv() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
    END IF;
    IF OLD.funcion_documento='CV' OR EXISTS (SELECT 1 FROM administrativo.invitacion_profesional i WHERE i.id_perfil_profesional=OLD.id_perfil_profesional AND i.id_archivo_cv_considerado=OLD.id_archivo) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Version de CV preservada; registrar una nueva version';
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_conservar_cv BEFORE UPDATE OR DELETE ON administrativo.perfil_profesional_archivo
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_cv();

CREATE FUNCTION administrativo.fn_validar_reserva_ambiente() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_ambiente bigint;
BEGIN
    IF TG_OP='DELETE' THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conservar reserva; cancelar cuando corresponda';
    ELSIF TG_OP='INSERT' THEN
        IF NEW.situacion_reserva<>'CONFIRMADA' THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Nueva reserva debe confirmarse';
        END IF;
    ELSE
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
        IF NEW.id_reserva<>OLD.id_reserva OR NEW.id_solicitud_ambiente<>OLD.id_solicitud_ambiente OR OLD.situacion_reserva='CANCELADA' THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad y reserva cancelada inmutables';
        END IF;
        IF NEW.situacion_reserva='CANCELADA' AND (NEW.fecha_hora_inicio_reservada,NEW.fecha_hora_fin_reservada) IS DISTINCT FROM (OLD.fecha_hora_inicio_reservada,OLD.fecha_hora_fin_reservada) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Cancelacion conserva intervalo anterior';
        END IF;
    END IF;
    SELECT id_ambiente_solicitado INTO v_ambiente FROM administrativo.solicitud_ambiente WHERE id_solicitud_ambiente=NEW.id_solicitud_ambiente;
    IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='23503', MESSAGE='Solicitud inexistente'; END IF;
    PERFORM 1 FROM administrativo.ambiente WHERE id_ambiente=v_ambiente FOR UPDATE;
    IF NEW.situacion_reserva='CONFIRMADA' AND EXISTS (
        SELECT 1 FROM administrativo.reserva_ambiente r JOIN administrativo.solicitud_ambiente s ON s.id_solicitud_ambiente=r.id_solicitud_ambiente
        WHERE s.id_ambiente_solicitado=v_ambiente AND r.situacion_reserva='CONFIRMADA'
        AND r.id_reserva IS DISTINCT FROM NEW.id_reserva
        AND r.fecha_hora_inicio_reservada < NEW.fecha_hora_fin_reservada
        AND r.fecha_hora_fin_reservada > NEW.fecha_hora_inicio_reservada) THEN
        RAISE EXCEPTION USING ERRCODE='23P01', MESSAGE='Reserva confirmada solapada en el mismo ambiente';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_reserva_ambiente BEFORE INSERT OR UPDATE OR DELETE ON administrativo.reserva_ambiente
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_validar_reserva_ambiente();

CREATE FUNCTION administrativo.fn_reserva_decision_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_resultado text; v_tiene boolean;
BEGIN
    SELECT resultado_decision INTO v_resultado FROM administrativo.decision_solicitud_ambiente WHERE id_solicitud_ambiente=NEW.id_solicitud_ambiente;
    SELECT EXISTS (SELECT 1 FROM administrativo.reserva_ambiente WHERE id_solicitud_ambiente=NEW.id_solicitud_ambiente) INTO v_tiene;
    IF (v_resultado IS NOT DISTINCT FROM 'ACEPTADO') <> v_tiene THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Aceptacion y reserva deben quedar consistentes en la misma transaccion';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_decision_reserva_final AFTER INSERT ON administrativo.decision_solicitud_ambiente
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION administrativo.fn_reserva_decision_final();

CREATE CONSTRAINT TRIGGER trg_reserva_decision_final AFTER INSERT OR UPDATE ON administrativo.reserva_ambiente
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION administrativo.fn_reserva_decision_final();

CREATE FUNCTION administrativo.fn_autoria_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_old bigint; v_new bigint; v_id bigint;
BEGIN
    IF TG_OP<>'INSERT' THEN v_old:=OLD.id_trabajo_investigacion; END IF;
    IF TG_OP<>'DELETE' THEN v_new:=NEW.id_trabajo_investigacion; END IF;
    FOREACH v_id IN ARRAY ARRAY[v_old,v_new] LOOP
        IF EXISTS (SELECT 1 FROM administrativo.trabajo_investigacion WHERE id_trabajo_investigacion=v_id) AND NOT EXISTS (SELECT 1 FROM administrativo.autoria_trabajo WHERE id_trabajo_investigacion=v_id) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Trabajo confirmado requiere al menos una autoria';
        END IF;
    END LOOP;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_trabajo_autoria_final AFTER INSERT OR UPDATE ON administrativo.trabajo_investigacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION administrativo.fn_autoria_final();

CREATE CONSTRAINT TRIGGER trg_autoria_trabajo_final AFTER INSERT OR UPDATE OR DELETE ON administrativo.autoria_trabajo
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION administrativo.fn_autoria_final();

CREATE FUNCTION administrativo.fn_evidencia_titulacion_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_old bigint; v_new bigint; v_id bigint;
BEGIN
    IF TG_OP<>'INSERT' THEN v_old:=OLD.id_antecedente_titulacion; END IF;
    IF TG_OP<>'DELETE' THEN v_new:=NEW.id_antecedente_titulacion; END IF;
    FOREACH v_id IN ARRAY ARRAY[v_old,v_new] LOOP
        IF EXISTS (SELECT 1 FROM administrativo.antecedente_titulacion WHERE id_antecedente_titulacion=v_id AND estado_titulacion='TITULADO') AND NOT EXISTS (SELECT 1 FROM administrativo.antecedente_titulacion_archivo WHERE id_antecedente_titulacion=v_id) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Titulacion confirmada requiere respaldo documental';
        END IF;
    END LOOP;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_titulacion_evidencia_final AFTER INSERT OR UPDATE ON administrativo.antecedente_titulacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION administrativo.fn_evidencia_titulacion_final();

CREATE CONSTRAINT TRIGGER trg_evidencia_titulacion_final AFTER INSERT OR UPDATE OR DELETE ON administrativo.antecedente_titulacion_archivo
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION administrativo.fn_evidencia_titulacion_final();

CREATE FUNCTION administrativo.fn_actuacion_correspondencia() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.tipo_actuacion IN ('RESPUESTA','REITERACION') AND NEW.id_correspondencia_relacionada IS NULL THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Respuesta o reiteracion requiere correspondencia relacionada';
    END IF;
    IF NEW.id_correspondencia_relacionada IS NOT NULL AND EXISTS (
        WITH RECURSIVE alcance(id) AS (
            SELECT NEW.id_correspondencia_relacionada
            UNION
            SELECT a.id_correspondencia_relacionada FROM administrativo.actuacion_correspondencia a JOIN alcance b ON a.id_correspondencia=b.id
            WHERE a.id_correspondencia_relacionada IS NOT NULL AND a.id_actuacion IS DISTINCT FROM NEW.id_actuacion
        ) SELECT 1 FROM alcance WHERE id=NEW.id_correspondencia) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Ciclo de correspondencia relacionada';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_actuacion_correspondencia BEFORE INSERT OR UPDATE ON administrativo.actuacion_correspondencia
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_actuacion_correspondencia();

CREATE FUNCTION administrativo.fn_correspondencia_ciclo_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (WITH RECURSIVE alcance(origen,destino) AS (
        SELECT id_correspondencia,id_correspondencia_relacionada FROM administrativo.actuacion_correspondencia WHERE id_correspondencia_relacionada IS NOT NULL
        UNION
        SELECT b.origen,a.id_correspondencia_relacionada FROM alcance b JOIN administrativo.actuacion_correspondencia a ON a.id_correspondencia=b.destino WHERE a.id_correspondencia_relacionada IS NOT NULL
    ) SELECT 1 FROM alcance WHERE origen=destino) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Ciclo de correspondencia relacionada';
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_correspondencia_ciclo_final AFTER INSERT OR UPDATE ON administrativo.actuacion_correspondencia
    FOR EACH STATEMENT EXECUTE FUNCTION administrativo.fn_correspondencia_ciclo_final();

CREATE FUNCTION administrativo.fn_reservas_solapamiento_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM administrativo.reserva_ambiente a JOIN administrativo.solicitud_ambiente sa ON sa.id_solicitud_ambiente=a.id_solicitud_ambiente
        JOIN administrativo.solicitud_ambiente sb ON sb.id_ambiente_solicitado=sa.id_ambiente_solicitado
        JOIN administrativo.reserva_ambiente b ON b.id_solicitud_ambiente=sb.id_solicitud_ambiente AND a.id_reserva<b.id_reserva
        WHERE a.situacion_reserva='CONFIRMADA' AND b.situacion_reserva='CONFIRMADA' AND a.fecha_hora_inicio_reservada<b.fecha_hora_fin_reservada AND a.fecha_hora_fin_reservada>b.fecha_hora_inicio_reservada) THEN
        RAISE EXCEPTION USING ERRCODE='23P01', MESSAGE='Solapamiento de reservas en estado final de sentencia';
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_reservas_solapamiento_final AFTER INSERT OR UPDATE ON administrativo.reserva_ambiente
    FOR EACH STATEMENT EXECUTE FUNCTION administrativo.fn_reservas_solapamiento_final();

CREATE INDEX ix_seguimiento_actividad_confirmacion ON administrativo.seguimiento_actividad_poa (id_actividad_poa, fecha_seguimiento DESC);

CREATE INDEX ix_invitacion_cv ON administrativo.invitacion_profesional (id_perfil_profesional, id_archivo_cv_considerado);

CREATE INDEX ix_autoria_trabajo ON administrativo.autoria_trabajo (id_trabajo_investigacion);

CREATE INDEX ix_actuacion_correspondencia ON administrativo.actuacion_correspondencia (id_correspondencia);

CREATE INDEX ix_actuacion_correspondencia_rel ON administrativo.actuacion_correspondencia (id_correspondencia_relacionada);

CREATE INDEX ix_invitacion_registro ON administrativo.invitacion_profesional (id_registro_docente);

REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA administrativo FROM PUBLIC;
-- Pendientes M02: catalogos de soporte, sentido, decisiones y naturaleza son
-- propuestas fisicas. Confirmar codigos, excepciones historicas, respaldo
-- exigible por tipo, autenticidad de fuentes, autoridad de solicitudes de
-- ambientes, vigencia de permisos, auditoria de correcciones y almacenamiento.
-- Fecha de confirmacion POA suministrada por servicio; desempate no resuelto.
-- Los vinculos posteriores a una decision se admiten solo como anexos, sin
-- cambiar su sustento; para ambientes la distincion es responsabilidad del servicio.
-- No se afirma validacion de contenido de CV ni evidencia oficial de titulacion.
-- No se habilitan LOGIN ni escrituras operativas en este candidato.

-- Sin LOGIN ni grants operativos hasta definir la matriz de autorizacion final.
-- Mantener funciones no ejecutables por PUBLIC (incluidas las de trigger).
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA seguridad FROM PUBLIC;

-- 12C - M03 Academico: candidato v0.4 (RF-10, RF-11, RF-14; CU-18..23).
-- Fuente estructural v0.6.2, notas 44..71 y 95, SA-07..13; D-30.1..3.
-- No inventar cronologia intra-gestion, escala de notas, vigencias ni condiciones oficiales.
-- Los codigos nuevos son propuestas de contrato fisico; confirmar antes de liberar.
-- Los conjuntos confirmados se ensamblan en una transaccion. El cierre contra
-- inserciones tardias requiere servicios de escritura controlados (sin INSERT directo
-- operativo en hijos de conjuntos confirmados). No hay marca de borrador en el modelo.
-- Se conserva el cerrojo comun de v0.3 para reglas multitabla y titularidad.
-- Granularidad provisional; medir contencion y probar dos sesiones antes de liberar.

ALTER TABLE academico.periodo_academico ADD CONSTRAINT ck_periodo_academico_tipo CHECK (tipo_periodo IN ('SEMESTRE_REGULAR','MESA_EXAMINADORA','CURSO_VERANO','MESA_EXTRAORDINARIA'));

ALTER TABLE academico.periodo_academico ADD CONSTRAINT ck_periodo_academico_identificacion CHECK (btrim(identificacion_periodo) <> '');

ALTER TABLE academico.calendario_universitario ADD CONSTRAINT ck_calendario_universitario_modalidad CHECK (modalidad_aplicable IN ('PRESENCIAL','VIRTUAL','AMBAS'));

ALTER TABLE academico.grupo_ofertado ADD CONSTRAINT ck_grupo_ofertado_modalidad CHECK (modalidad_academica IN ('PRESENCIAL','VIRTUAL','AMBAS'));

ALTER TABLE academico.cantidad_historica ADD CONSTRAINT ck_cantidad_historica_modalidad CHECK (modalidad_academica IN ('PRESENCIAL','VIRTUAL','AMBAS'));

ALTER TABLE academico.evaluacion_demanda ADD CONSTRAINT ck_evaluacion_demanda_modalidad CHECK (modalidad_academica IN ('PRESENCIAL','VIRTUAL','AMBAS'));

ALTER TABLE academico.registro_migracion ADD CONSTRAINT ck_registro_migracion_modalidad CHECK (modalidad_academica IN ('PRESENCIAL','VIRTUAL'));

ALTER TABLE academico.materia ADD CONSTRAINT ck_materia_codigo_materia_no_vacio CHECK (btrim(codigo_materia) <> '');

ALTER TABLE academico.materia ADD CONSTRAINT ck_materia_nombre_materia_no_vacio CHECK (btrim(nombre_materia) <> '');

ALTER TABLE academico.grupo_ofertado ADD CONSTRAINT ck_grupo_ofertado_identificacion_grupo_no_vacio CHECK (btrim(identificacion_grupo) <> '');

ALTER TABLE academico.grupo_carrera_compartida ADD CONSTRAINT ck_grupo_carrera_compartida_carrera_referencia_no_vacio CHECK (btrim(carrera_referencia) <> '');

ALTER TABLE academico.plan_curricular ADD CONSTRAINT ck_plan_curricular_codigo_plan_no_vacio CHECK (btrim(codigo_plan) <> '');

ALTER TABLE academico.plan_curricular ADD CONSTRAINT ck_plan_curricular_carrera_referencia_no_vacio CHECK (btrim(carrera_referencia) <> '');

ALTER TABLE academico.materia_curricular ADD CONSTRAINT ck_materia_curricular_nombre_materia_curricular_no_vacio CHECK (btrim(nombre_materia_curricular) <> '');

ALTER TABLE academico.tabla_equivalencias ADD CONSTRAINT ck_tabla_equivalencias_referencia_disposicion_no_vacio CHECK (btrim(referencia_disposicion) <> '');

ALTER TABLE academico.transicion_curricular ADD CONSTRAINT ck_transicion_curricular_referencia_disposicion_no_vacio CHECK (btrim(referencia_disposicion) <> '');

ALTER TABLE academico.materia_historial ADD CONSTRAINT ck_materia_historial_referencia_ubicacion_origen_no_vacio CHECK (btrim(referencia_ubicacion_origen) <> '');

ALTER TABLE academico.actuacion_convalidacion ADD CONSTRAINT ck_actuacion_convalidacion_resultado_documentado_no_vacio CHECK (btrim(resultado_documentado) <> '');

ALTER TABLE academico.registro_migracion_archivo ADD CONSTRAINT ck_registro_migracion_archivo_funcion_documento_no_vacio CHECK (btrim(funcion_documento) <> '');

ALTER TABLE academico.materia_curricular ADD CONSTRAINT ck_materia_curricular_semestre_positivo CHECK (semestre_curricular > 0);

ALTER TABLE academico.registro_migracion ADD CONSTRAINT ck_registro_migracion_semestre_positivo CHECK (semestre_cursado_referencia > 0);

ALTER TABLE academico.registro_migracion ADD CONSTRAINT ck_registro_migracion_nombre_si_consta CHECK (nombre_estudiante_documentado IS NULL OR btrim(nombre_estudiante_documentado) <> '');

ALTER TABLE academico.registro_migracion ADD CONSTRAINT ck_registro_migracion_naturaleza_minimos CHECK ((naturaleza_registro='SOLICITUD_INDIVIDUAL' AND nombre_estudiante_documentado IS NOT NULL AND fecha_solicitud IS NOT NULL) OR naturaleza_registro='HISTORICO_OFICIAL');

ALTER TABLE academico.registro_migracion ADD CONSTRAINT ck_registro_migracion_orden_fechas CHECK (fecha_migracion_oficial IS NULL OR fecha_solicitud IS NULL OR fecha_migracion_oficial >= fecha_solicitud);

ALTER TABLE academico.cantidad_historica ADD CONSTRAINT ck_cantidad_historica_nivel CHECK (nivel_consolidacion IN ('GRUPO','PERIODO'));

ALTER TABLE academico.cantidad_historica ADD CONSTRAINT ck_cantidad_historica_grupo CHECK ((nivel_consolidacion='GRUPO' AND NULLIF(btrim(referencia_grupo_origen),'') IS NOT NULL) OR (nivel_consolidacion='PERIODO' AND referencia_grupo_origen IS NULL));

ALTER TABLE academico.cantidad_historica ADD CONSTRAINT ck_cantidad_historica_cobertura CHECK (estado_cobertura IN ('COMPLETA','INCOMPLETA','DESCONOCIDA'));

ALTER TABLE academico.evaluacion_demanda ADD CONSTRAINT ck_evaluacion_demanda_metodo CHECK ((metodo_estimacion='MANUAL' AND estimacion_manual IS NOT NULL AND NULLIF(btrim(fundamento_manual),'') IS NOT NULL) OR (metodo_estimacion='PROMEDIO_DOS_PERIODOS' AND estimacion_manual IS NULL AND fundamento_manual IS NULL));

ALTER TABLE academico.evaluacion_demanda ADD CONSTRAINT ck_evaluacion_demanda_estimacion_finita CHECK (estimacion_manual >= 0 AND estimacion_manual NOT IN ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric));

ALTER TABLE academico.evaluacion_demanda ADD CONSTRAINT ck_evaluacion_demanda_fuente_capacidad CHECK ((capacidad_considerada IS NULL AND cantidad_grupos_considerados IS NULL) OR id_archivo_capacidad IS NOT NULL OR NULLIF(btrim(referencia_capacidad),'') IS NOT NULL);

ALTER TABLE academico.analisis_convalidacion ADD CONSTRAINT ck_analisis_convalidacion_versiones_distintas CHECK (id_version_plan_origen <> id_version_plan_destino);

ALTER TABLE academico.detalle_analisis_convalidacion ADD CONSTRAINT ck_detalle_analisis_convalidacion_categoria_lado CHECK ((categoria_resultado='SIN_EQUIVALENCIA_IDENTIFICADA' AND id_materia_curricular_origen IS NOT NULL) OR (categoria_resultado IN ('POTENCIALMENTE_CONVALIDABLE','PENDIENTE_PLAN_DESTINO') AND id_materia_curricular_destino IS NOT NULL));

ALTER TABLE academico.actuacion_convalidacion ADD CONSTRAINT ck_actuacion_convalidacion_tipo_evidencia CHECK (tipo_actuacion='VALORACION_ADMINISTRATIVA' OR (tipo_actuacion='RESULTADO_OFICIAL' AND id_archivo_probatorio IS NOT NULL));

CREATE TRIGGER trg_00_serializar_periodo_academico BEFORE INSERT OR UPDATE OR DELETE ON academico.periodo_academico
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_calendario_universitario BEFORE INSERT OR UPDATE OR DELETE ON academico.calendario_universitario
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_cronograma_academico BEFORE INSERT OR UPDATE OR DELETE ON academico.cronograma_academico
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_version_cronograma BEFORE INSERT OR UPDATE OR DELETE ON academico.version_cronograma
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_actividad_cronograma BEFORE INSERT OR UPDATE OR DELETE ON academico.actividad_cronograma
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_materia BEFORE INSERT OR UPDATE OR DELETE ON academico.materia
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_oferta_academica BEFORE INSERT OR UPDATE OR DELETE ON academico.oferta_academica
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_grupo_ofertado BEFORE INSERT OR UPDATE OR DELETE ON academico.grupo_ofertado
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_cantidad_historica BEFORE INSERT OR UPDATE OR DELETE ON academico.cantidad_historica
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_evaluacion_demanda BEFORE INSERT OR UPDATE OR DELETE ON academico.evaluacion_demanda
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_insumo_evaluacion_demanda BEFORE INSERT OR UPDATE OR DELETE ON academico.insumo_evaluacion_demanda
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_plan_curricular BEFORE INSERT OR UPDATE OR DELETE ON academico.plan_curricular
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_version_plan_curricular BEFORE INSERT OR UPDATE OR DELETE ON academico.version_plan_curricular
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_materia_curricular BEFORE INSERT OR UPDATE OR DELETE ON academico.materia_curricular
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_tabla_equivalencias BEFORE INSERT OR UPDATE OR DELETE ON academico.tabla_equivalencias
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_equivalencia_oficial BEFORE INSERT OR UPDATE OR DELETE ON academico.equivalencia_oficial
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_componente_equivalencia BEFORE INSERT OR UPDATE OR DELETE ON academico.componente_equivalencia
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_transicion_curricular BEFORE INSERT OR UPDATE OR DELETE ON academico.transicion_curricular
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_registro_migracion BEFORE INSERT OR UPDATE OR DELETE ON academico.registro_migracion
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_registro_migracion_archivo BEFORE INSERT OR UPDATE OR DELETE ON academico.registro_migracion_archivo
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_historial_academico_revisado BEFORE INSERT OR UPDATE OR DELETE ON academico.historial_academico_revisado
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_materia_historial BEFORE INSERT OR UPDATE OR DELETE ON academico.materia_historial
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_analisis_convalidacion BEFORE INSERT OR UPDATE OR DELETE ON academico.analisis_convalidacion
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_detalle_analisis_convalidacion BEFORE INSERT OR UPDATE OR DELETE ON academico.detalle_analisis_convalidacion
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_actuacion_convalidacion BEFORE INSERT OR UPDATE OR DELETE ON academico.actuacion_convalidacion
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_analisis_tabla_equivalencias BEFORE INSERT OR UPDATE OR DELETE ON academico.analisis_tabla_equivalencias
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();

CREATE TRIGGER trg_00_serializar_detalle_analisis_equivalencia BEFORE INSERT OR UPDATE OR DELETE ON academico.detalle_analisis_equivalencia
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();


CREATE TRIGGER trg_conservar_calendario_universitario BEFORE UPDATE OR DELETE ON academico.calendario_universitario
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_cronograma_academico BEFORE UPDATE OR DELETE ON academico.cronograma_academico
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_version_cronograma BEFORE UPDATE OR DELETE ON academico.version_cronograma
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_actividad_cronograma BEFORE UPDATE OR DELETE ON academico.actividad_cronograma
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_cantidad_historica BEFORE UPDATE OR DELETE ON academico.cantidad_historica
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_evaluacion_demanda BEFORE UPDATE OR DELETE ON academico.evaluacion_demanda
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_insumo_evaluacion_demanda BEFORE UPDATE OR DELETE ON academico.insumo_evaluacion_demanda
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_version_plan_curricular BEFORE UPDATE OR DELETE ON academico.version_plan_curricular
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_materia_curricular BEFORE UPDATE OR DELETE ON academico.materia_curricular
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_tabla_equivalencias BEFORE UPDATE OR DELETE ON academico.tabla_equivalencias
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_equivalencia_oficial BEFORE UPDATE OR DELETE ON academico.equivalencia_oficial
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_componente_equivalencia BEFORE UPDATE OR DELETE ON academico.componente_equivalencia
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_transicion_curricular BEFORE UPDATE OR DELETE ON academico.transicion_curricular
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_historial_academico_revisado BEFORE UPDATE OR DELETE ON academico.historial_academico_revisado
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_materia_historial BEFORE UPDATE OR DELETE ON academico.materia_historial
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_analisis_convalidacion BEFORE UPDATE OR DELETE ON academico.analisis_convalidacion
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_detalle_analisis_convalidacion BEFORE UPDATE OR DELETE ON academico.detalle_analisis_convalidacion
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_actuacion_convalidacion BEFORE UPDATE OR DELETE ON academico.actuacion_convalidacion
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_analisis_tabla_equivalencias BEFORE UPDATE OR DELETE ON academico.analisis_tabla_equivalencias
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_detalle_analisis_equivalencia BEFORE UPDATE OR DELETE ON academico.detalle_analisis_equivalencia
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE TRIGGER trg_conservar_escenario_demanda BEFORE UPDATE OR DELETE ON academico.escenario_demanda
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE FUNCTION academico.fn_identidad_materia() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.codigo_materia IS DISTINCT FROM OLD.codigo_materia AND (
        EXISTS (SELECT 1 FROM academico.materia_curricular WHERE id_materia=OLD.id_materia) OR
        EXISTS (SELECT 1 FROM academico.cantidad_historica WHERE id_materia=OLD.id_materia) OR
        EXISTS (SELECT 1 FROM academico.oferta_academica WHERE id_materia=OLD.id_materia) OR
        EXISTS (SELECT 1 FROM academico.evaluacion_demanda WHERE id_materia=OLD.id_materia)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Codigo de materia utilizado: rectificacion institucional controlada';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_identidad_materia BEFORE UPDATE ON academico.materia
    FOR EACH ROW EXECUTE FUNCTION academico.fn_identidad_materia();

CREATE FUNCTION academico.fn_identidad_periodo() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NEW IS DISTINCT FROM OLD AND (
        EXISTS (SELECT 1 FROM academico.calendario_universitario WHERE id_periodo_academico=OLD.id_periodo_academico) OR
        EXISTS (SELECT 1 FROM academico.cronograma_academico WHERE id_periodo_academico=OLD.id_periodo_academico) OR
        EXISTS (SELECT 1 FROM academico.oferta_academica WHERE id_periodo_academico=OLD.id_periodo_academico) OR
        EXISTS (SELECT 1 FROM academico.cantidad_historica WHERE id_periodo_academico=OLD.id_periodo_academico) OR
        EXISTS (SELECT 1 FROM academico.evaluacion_demanda WHERE id_periodo_academico=OLD.id_periodo_academico) OR
        EXISTS (SELECT 1 FROM academico.registro_migracion WHERE id_periodo_academico=OLD.id_periodo_academico) OR
        EXISTS (SELECT 1 FROM administrativo.solicitud_estudiantil WHERE id_periodo_academico=OLD.id_periodo_academico) OR
        EXISTS (SELECT 1 FROM administrativo.registro_docente WHERE id_periodo_academico=OLD.id_periodo_academico) OR
        EXISTS (SELECT 1 FROM transversal.version_publicacion WHERE id_periodo_academico=OLD.id_periodo_academico)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad de periodo utilizado protegida';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_identidad_periodo BEFORE UPDATE ON academico.periodo_academico
    FOR EACH ROW EXECUTE FUNCTION academico.fn_identidad_periodo();

CREATE FUNCTION academico.fn_identidad_plan() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NEW IS DISTINCT FROM OLD AND (
        EXISTS (SELECT 1 FROM academico.version_plan_curricular WHERE id_plan_curricular=OLD.id_plan_curricular) OR
        EXISTS (SELECT 1 FROM academico.evaluacion_demanda WHERE id_plan_curricular=OLD.id_plan_curricular) OR
        EXISTS (SELECT 1 FROM academico.transicion_curricular WHERE id_plan_origen=OLD.id_plan_curricular OR id_plan_destino=OLD.id_plan_curricular) OR
        EXISTS (SELECT 1 FROM academico.registro_migracion WHERE id_plan_origen=OLD.id_plan_curricular OR id_plan_destino=OLD.id_plan_curricular) OR
        EXISTS (SELECT 1 FROM administrativo.antecedente_titulacion WHERE id_plan_curricular=OLD.id_plan_curricular)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad de plan utilizado protegida';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_identidad_plan BEFORE UPDATE ON academico.plan_curricular
    FOR EACH ROW EXECUTE FUNCTION academico.fn_identidad_plan();

CREATE FUNCTION academico.fn_version_cronograma() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE c record; k record; dia date;
BEGIN
    SELECT * INTO STRICT c FROM academico.cronograma_academico WHERE id_cronograma_academico=NEW.id_cronograma_academico;
    SELECT * INTO STRICT k FROM academico.calendario_universitario WHERE id_calendario_universitario=NEW.id_calendario_universitario;
    dia := (NEW.fecha_confirmacion AT TIME ZONE 'America/La_Paz')::date;
    IF c.id_periodo_academico<>k.id_periodo_academico OR k.modalidad_aplicable IS NULL OR NOT (k.modalidad_aplicable=c.modalidad_academica OR k.modalidad_aplicable='AMBAS') THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Calendario no aplicable al periodo y modalidad';
    END IF;
    IF (k.vigencia_desde IS NOT NULL AND dia<k.vigencia_desde) OR (k.vigencia_hasta IS NOT NULL AND dia>k.vigencia_hasta) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Confirmacion fuera de vigencia conocida del calendario';
    END IF;
    IF NEW.fecha_confirmacion>clock_timestamp() THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Confirmacion futura no admitida';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.version_cronograma v JOIN academico.cronograma_academico x USING(id_cronograma_academico)
        WHERE x.id_periodo_academico=c.id_periodo_academico AND (x.modalidad_academica=c.modalidad_academica OR x.modalidad_academica='AMBAS' OR c.modalidad_academica='AMBAS') AND v.fecha_confirmacion=NEW.fecha_confirmacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Empate de confirmaciones para cobertura efectiva';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.version_cronograma v WHERE v.id_cronograma_academico=c.id_cronograma_academico AND (v.numero_version>=NEW.numero_version OR v.fecha_confirmacion>=NEW.fecha_confirmacion)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Nueva version debe avanzar numero y confirmacion';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_version_cronograma BEFORE INSERT ON academico.version_cronograma
    FOR EACH ROW EXECUTE FUNCTION academico.fn_version_cronograma();

CREATE FUNCTION academico.fn_actividad_calendario() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.version_cronograma v JOIN academico.calendario_universitario c USING(id_calendario_universitario)
        WHERE v.id_version_cronograma=NEW.id_version_cronograma AND NEW.fecha_inicio_prevista>=c.fecha_inicio_oficial AND NEW.fecha_fin_prevista<=c.fecha_fin_oficial) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Actividad fuera de limites del calendario';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_actividad_calendario BEFORE INSERT ON academico.actividad_cronograma
    FOR EACH ROW EXECUTE FUNCTION academico.fn_actividad_calendario();

CREATE FUNCTION academico.fn_final_cronograma_academico() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.cronograma_academico WHERE id_cronograma_academico=NEW.id_cronograma_academico) AND NOT EXISTS (SELECT 1 FROM academico.version_cronograma WHERE id_cronograma_academico=NEW.id_cronograma_academico) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Cronograma confirmado requiere version';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_final_cronograma_academico AFTER INSERT ON academico.cronograma_academico
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_final_cronograma_academico();

CREATE FUNCTION academico.fn_final_version_cronograma() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.version_cronograma WHERE id_version_cronograma=NEW.id_version_cronograma) AND NOT EXISTS (SELECT 1 FROM academico.actividad_cronograma WHERE id_version_cronograma=NEW.id_version_cronograma) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Version confirmada requiere actividad';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_final_version_cronograma AFTER INSERT ON academico.version_cronograma
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_final_version_cronograma();

CREATE FUNCTION academico.fn_final_oferta_academica() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.oferta_academica WHERE id_oferta_academica=NEW.id_oferta_academica) AND NOT EXISTS (SELECT 1 FROM academico.grupo_ofertado WHERE id_oferta_academica=NEW.id_oferta_academica) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Oferta completa requiere grupo';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_final_oferta_academica AFTER INSERT ON academico.oferta_academica
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_final_oferta_academica();

CREATE FUNCTION academico.fn_final_version_plan_curricular() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.version_plan_curricular WHERE id_version_plan=NEW.id_version_plan) AND NOT EXISTS (SELECT 1 FROM academico.materia_curricular WHERE id_version_plan=NEW.id_version_plan) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Version curricular confirmada requiere materias';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_final_version_plan_curricular AFTER INSERT ON academico.version_plan_curricular
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_final_version_plan_curricular();

CREATE FUNCTION academico.fn_final_equivalencia_oficial() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.equivalencia_oficial WHERE id_equivalencia_oficial=NEW.id_equivalencia_oficial) AND NOT EXISTS (SELECT 1 FROM academico.componente_equivalencia WHERE id_equivalencia_oficial=NEW.id_equivalencia_oficial) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Equivalencia requiere componentes documentados';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_final_equivalencia_oficial AFTER INSERT ON academico.equivalencia_oficial
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_final_equivalencia_oficial();

CREATE FUNCTION academico.fn_final_registro_migracion() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.registro_migracion WHERE id_registro_migracion=NEW.id_registro_migracion) AND NOT EXISTS (SELECT 1 FROM academico.registro_migracion_archivo WHERE id_registro_migracion=NEW.id_registro_migracion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Expediente requiere respaldo documental';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_final_registro_migracion AFTER INSERT ON academico.registro_migracion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_final_registro_migracion();

CREATE FUNCTION academico.fn_grupo_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.oferta_academica WHERE id_oferta_academica=OLD.id_oferta_academica) AND NOT EXISTS (SELECT 1 FROM academico.grupo_ofertado WHERE id_oferta_academica=OLD.id_oferta_academica) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No dejar oferta sin grupos';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_grupo_final AFTER UPDATE OR DELETE ON academico.grupo_ofertado
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_grupo_final();

CREATE VIEW academico.vw_cronograma_vigente AS
SELECT DISTINCT ON (c.id_periodo_academico, m.modalidad_efectiva)
    c.id_periodo_academico, m.modalidad_efectiva,
    c.modalidad_academica AS cobertura_version,
    v.id_version_cronograma, v.numero_version, v.fecha_confirmacion,
    v.id_calendario_universitario
FROM academico.cronograma_academico c
JOIN academico.version_cronograma v USING (id_cronograma_academico)
CROSS JOIN (VALUES ('PRESENCIAL'::text), ('VIRTUAL'::text)) AS m(modalidad_efectiva)
WHERE c.modalidad_academica IN (m.modalidad_efectiva, 'AMBAS')
ORDER BY c.id_periodo_academico, m.modalidad_efectiva,
         v.fecha_confirmacion DESC, v.id_version_cronograma DESC;
COMMENT ON VIEW academico.vw_cronograma_vigente IS 'D-30.2: ultima confirmacion aplicable por modalidad efectiva; propuesta de precedencia. No sumar filas que remitan a una misma version comun.';

CREATE FUNCTION academico.fn_correccion_historica() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.id_cantidad_historica_anterior IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM academico.cantidad_historica h WHERE h.id_cantidad_historica=NEW.id_cantidad_historica_anterior AND h.fecha_confirmacion<NEW.fecha_confirmacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Correccion requiere antecedente existente y anterior';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_correccion_historica BEFORE INSERT ON academico.cantidad_historica
    FOR EACH ROW EXECUTE FUNCTION academico.fn_correccion_historica();

CREATE FUNCTION academico.fn_validar_insumo_demanda() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE e record; h record; g_obj smallint; g_hist smallint;
BEGIN
    SELECT * INTO STRICT e FROM academico.evaluacion_demanda WHERE id_evaluacion_demanda=NEW.id_evaluacion_demanda;
    SELECT * INTO STRICT h FROM academico.cantidad_historica WHERE id_cantidad_historica=NEW.id_cantidad_historica;
    SELECT gestion INTO STRICT g_obj FROM academico.periodo_academico WHERE id_periodo_academico=e.id_periodo_academico;
    SELECT gestion INTO STRICT g_hist FROM academico.periodo_academico WHERE id_periodo_academico=h.id_periodo_academico;
    IF e.metodo_estimacion<>'PROMEDIO_DOS_PERIODOS' OR e.id_materia<>h.id_materia OR e.id_periodo_academico=h.id_periodo_academico OR g_hist>g_obj OR h.fecha_confirmacion>e.fecha_evaluacion OR h.estado_cobertura<>'COMPLETA' OR (e.modalidad_academica<>'AMBAS' AND h.modalidad_academica<>e.modalidad_academica) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Insumo no compatible con evaluacion de demanda';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.cantidad_historica x WHERE x.id_cantidad_historica_anterior=h.id_cantidad_historica AND x.fecha_confirmacion<=e.fecha_evaluacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Insumo sustituido antes de la evaluacion';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.insumo_evaluacion_demanda i JOIN academico.cantidad_historica x USING(id_cantidad_historica)
        WHERE i.id_evaluacion_demanda=e.id_evaluacion_demanda AND x.id_periodo_academico=h.id_periodo_academico
        AND ((x.nivel_consolidacion='GRUPO' AND h.nivel_consolidacion='GRUPO' AND x.referencia_grupo_origen=h.referencia_grupo_origen)
             OR ((x.modalidad_academica=h.modalidad_academica OR x.modalidad_academica='AMBAS' OR h.modalidad_academica='AMBAS')
                 AND (x.nivel_consolidacion='PERIODO' OR h.nivel_consolidacion='PERIODO')))) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No acumular total y desglose ni duplicar grupo en cobertura compatible';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_insumo_demanda BEFORE INSERT ON academico.insumo_evaluacion_demanda
    FOR EACH ROW EXECUTE FUNCTION academico.fn_validar_insumo_demanda();

CREATE FUNCTION academico.fn_evaluacion_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE e record; n integer;
BEGIN
    SELECT * INTO e FROM academico.evaluacion_demanda WHERE id_evaluacion_demanda=NEW.id_evaluacion_demanda;
    IF NOT FOUND THEN RETURN NULL; END IF;
    IF NOT EXISTS (SELECT 1 FROM academico.version_plan_curricular v JOIN academico.materia_curricular m USING(id_version_plan) WHERE v.id_plan_curricular=e.id_plan_curricular AND m.id_materia=e.id_materia) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Materia no documentada en plan seleccionado';
    END IF;
    SELECT count(DISTINCT h.id_periodo_academico) INTO n FROM academico.insumo_evaluacion_demanda i JOIN academico.cantidad_historica h USING(id_cantidad_historica) WHERE i.id_evaluacion_demanda=e.id_evaluacion_demanda;
    IF (e.metodo_estimacion='MANUAL' AND n<>0) OR (e.metodo_estimacion='PROMEDIO_DOS_PERIODOS' AND n<>2) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Promedio exige exactamente dos periodos; manual no usa insumos de calculo';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_evaluacion_final AFTER INSERT ON academico.evaluacion_demanda
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_evaluacion_final();

CREATE CONSTRAINT TRIGGER trg_insumo_evaluacion_final AFTER INSERT ON academico.insumo_evaluacion_demanda
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_evaluacion_final();

CREATE FUNCTION academico.fn_componente_equivalencia() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.equivalencia_oficial e JOIN academico.tabla_equivalencias t USING(id_tabla_equivalencias)
        JOIN academico.materia_curricular m ON m.id_materia_curricular=NEW.id_materia_curricular
        WHERE e.id_equivalencia_oficial=NEW.id_equivalencia_oficial AND m.id_version_plan IN (t.id_version_plan_origen,t.id_version_plan_destino)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Componente ajeno a versiones normativas';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_componente_equivalencia BEFORE INSERT ON academico.componente_equivalencia
    FOR EACH ROW EXECUTE FUNCTION academico.fn_componente_equivalencia();

CREATE FUNCTION academico.fn_validar_migracion() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP<>'INSERT' THEN
        IF EXISTS (SELECT 1 FROM academico.historial_academico_revisado h WHERE h.id_registro_migracion=OLD.id_registro_migracion) THEN
            IF TG_OP='UPDATE' THEN
                IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
            END IF;
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Expediente revisado protegido; rectificacion documentada';
        END IF;
        IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    END IF;
    IF NEW.id_transicion_curricular IS NOT NULL AND NOT EXISTS (SELECT 1 FROM academico.transicion_curricular t WHERE t.id_transicion_curricular=NEW.id_transicion_curricular AND t.id_plan_origen=NEW.id_plan_origen AND t.id_plan_destino=NEW.id_plan_destino) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Transicion incompatible con planes del expediente';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_migracion BEFORE INSERT OR UPDATE OR DELETE ON academico.registro_migracion
    FOR EACH ROW EXECUTE FUNCTION academico.fn_validar_migracion();

CREATE FUNCTION academico.fn_archivo_migracion_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.registro_migracion WHERE id_registro_migracion=OLD.id_registro_migracion) AND NOT EXISTS (SELECT 1 FROM academico.registro_migracion_archivo WHERE id_registro_migracion=OLD.id_registro_migracion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Expediente sin respaldo';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_archivo_migracion_final AFTER UPDATE OR DELETE ON academico.registro_migracion_archivo
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_archivo_migracion_final();

CREATE FUNCTION academico.fn_proteger_archivo_migracion() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.historial_academico_revisado h WHERE h.id_registro_migracion=OLD.id_registro_migracion AND h.id_archivo_fuente=OLD.id_archivo) THEN
        IF TG_OP='UPDATE' THEN IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF; END IF;
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Fuente utilizada en historial revisado protegida';
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_proteger_archivo_migracion BEFORE UPDATE OR DELETE ON academico.registro_migracion_archivo
    FOR EACH ROW EXECUTE FUNCTION academico.fn_proteger_archivo_migracion();

CREATE FUNCTION academico.fn_historial_fuente() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.registro_migracion_archivo a WHERE a.id_registro_migracion=NEW.id_registro_migracion AND a.id_archivo=NEW.id_archivo_fuente) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Historial requiere fuente asociada al mismo expediente';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_historial_fuente BEFORE INSERT ON academico.historial_academico_revisado
    FOR EACH ROW EXECUTE FUNCTION academico.fn_historial_fuente();

CREATE FUNCTION academico.fn_materia_historial() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.analisis_convalidacion WHERE id_historial_revisado=NEW.id_historial_revisado) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Historial utilizado: registrar nueva revision';
    END IF;
    IF NEW.id_materia_curricular IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM academico.historial_academico_revisado h JOIN academico.registro_migracion r USING(id_registro_migracion)
        JOIN academico.materia_curricular m ON m.id_materia_curricular=NEW.id_materia_curricular JOIN academico.version_plan_curricular v USING(id_version_plan)
        WHERE h.id_historial_revisado=NEW.id_historial_revisado AND r.id_plan_origen=v.id_plan_curricular) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Materia revisada ajena al plan origen';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_materia_historial_contexto BEFORE INSERT ON academico.materia_historial
    FOR EACH ROW EXECUTE FUNCTION academico.fn_materia_historial();

CREATE FUNCTION academico.fn_analisis_contexto() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.historial_academico_revisado h JOIN academico.registro_migracion r USING(id_registro_migracion)
        JOIN academico.version_plan_curricular o ON o.id_version_plan=NEW.id_version_plan_origen
        JOIN academico.version_plan_curricular d ON d.id_version_plan=NEW.id_version_plan_destino
        WHERE h.id_historial_revisado=NEW.id_historial_revisado AND r.id_plan_origen=o.id_plan_curricular AND r.id_plan_destino=d.id_plan_curricular AND NEW.fecha_analisis>=h.fecha_revision) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Analisis incompatible con expediente o revision';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM academico.materia_historial WHERE id_historial_revisado=NEW.id_historial_revisado) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Analisis requiere datos revisados';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_analisis_contexto BEFORE INSERT ON academico.analisis_convalidacion
    FOR EACH ROW EXECUTE FUNCTION academico.fn_analisis_contexto();

CREATE FUNCTION academico.fn_analisis_normativa() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.analisis_convalidacion a JOIN academico.tabla_equivalencias t ON t.id_tabla_equivalencias=NEW.id_tabla_equivalencias
        WHERE a.id_analisis_convalidacion=NEW.id_analisis_convalidacion AND a.id_version_plan_origen=t.id_version_plan_origen AND a.id_version_plan_destino=t.id_version_plan_destino) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conjunto normativo no corresponde a versiones analizadas';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.actuacion_convalidacion WHERE id_analisis_convalidacion=NEW.id_analisis_convalidacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Analisis valorado no admite nuevas normas';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_analisis_normativa BEFORE INSERT ON academico.analisis_tabla_equivalencias
    FOR EACH ROW EXECUTE FUNCTION academico.fn_analisis_normativa();

CREATE FUNCTION academico.fn_detalle_analisis_contexto() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.analisis_convalidacion a JOIN academico.materia_curricular m ON m.id_materia_curricular=COALESCE(NEW.id_materia_curricular_origen,NEW.id_materia_curricular_destino)
        WHERE a.id_analisis_convalidacion=NEW.id_analisis_convalidacion AND m.id_version_plan=CASE WHEN NEW.id_materia_curricular_origen IS NOT NULL THEN a.id_version_plan_origen ELSE a.id_version_plan_destino END) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conclusion fuera de version curricular correspondiente';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.actuacion_convalidacion WHERE id_analisis_convalidacion=NEW.id_analisis_convalidacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Analisis valorado no admite nuevas conclusiones';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_detalle_analisis_contexto BEFORE INSERT ON academico.detalle_analisis_convalidacion
    FOR EACH ROW EXECUTE FUNCTION academico.fn_detalle_analisis_contexto();

CREATE FUNCTION academico.fn_detalle_equivalencia_contexto() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.detalle_analisis_convalidacion d JOIN academico.analisis_tabla_equivalencias a USING(id_analisis_convalidacion)
        JOIN academico.equivalencia_oficial e ON e.id_tabla_equivalencias=a.id_tabla_equivalencias AND e.id_equivalencia_oficial=NEW.id_equivalencia_oficial
        JOIN academico.componente_equivalencia c ON c.id_equivalencia_oficial=e.id_equivalencia_oficial AND c.id_materia_curricular=COALESCE(d.id_materia_curricular_origen,d.id_materia_curricular_destino)
        WHERE d.id_detalle_analisis=NEW.id_detalle_analisis) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Regla fuera del conjunto normativo o ajena a conclusion';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.detalle_analisis_convalidacion d JOIN academico.actuacion_convalidacion a USING(id_analisis_convalidacion) WHERE d.id_detalle_analisis=NEW.id_detalle_analisis) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Fundamento de analisis valorado protegido';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_detalle_equivalencia_contexto BEFORE INSERT ON academico.detalle_analisis_equivalencia
    FOR EACH ROW EXECUTE FUNCTION academico.fn_detalle_equivalencia_contexto();

CREATE FUNCTION academico.fn_final_analisis_convalidacion() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.analisis_convalidacion WHERE id_analisis_convalidacion=NEW.id_analisis_convalidacion) AND NOT EXISTS (SELECT 1 FROM academico.analisis_tabla_equivalencias WHERE id_analisis_convalidacion=NEW.id_analisis_convalidacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Analisis completo requiere conjunto normativo';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM academico.detalle_analisis_convalidacion WHERE id_analisis_convalidacion=NEW.id_analisis_convalidacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Analisis completo requiere conclusiones';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_final_analisis_convalidacion AFTER INSERT ON academico.analisis_convalidacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_final_analisis_convalidacion();


CREATE FUNCTION academico.fn_conclusion_positiva_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.categoria_resultado='POTENCIALMENTE_CONVALIDABLE' AND NOT EXISTS (SELECT 1 FROM academico.detalle_analisis_equivalencia WHERE id_detalle_analisis=NEW.id_detalle_analisis) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conclusion potencial requiere regla oficial asociada';
    END IF;
    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_conclusion_positiva_final AFTER INSERT ON academico.detalle_analisis_convalidacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION academico.fn_conclusion_positiva_final();

CREATE FUNCTION academico.fn_actuacion_convalidacion() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.cuenta_personal c USING(id_cuenta)
        WHERE a.id_cuenta=NEW.id_cuenta_responsable AND r.codigo_rol='DIRECTOR' AND r.estado_rol='ACTIVO' AND a.fecha_fin IS NULL AND a.fecha_inicio<=clock_timestamp() AND c.estado_cuenta='ACTIVA') THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Actuacion nueva requiere Director vigente';
    END IF;
    -- La autoridad actual no prueba identidad de la sesion; backend valida y audita.
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_autoridad_actuacion BEFORE INSERT ON academico.actuacion_convalidacion
    FOR EACH ROW EXECUTE FUNCTION academico.fn_actuacion_convalidacion();

CREATE FUNCTION academico.fn_no_ampliar_materia_curricular() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.tabla_equivalencias WHERE id_version_plan_origen=NEW.id_version_plan OR id_version_plan_destino=NEW.id_version_plan) OR EXISTS (SELECT 1 FROM academico.analisis_convalidacion WHERE id_version_plan_origen=NEW.id_version_plan OR id_version_plan_destino=NEW.id_version_plan) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conjunto normativo utilizado: registrar nueva version';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_no_ampliar_materia_curricular BEFORE INSERT ON academico.materia_curricular
    FOR EACH ROW EXECUTE FUNCTION academico.fn_no_ampliar_materia_curricular();

CREATE FUNCTION academico.fn_no_ampliar_equivalencia_oficial() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.analisis_tabla_equivalencias WHERE id_tabla_equivalencias=NEW.id_tabla_equivalencias) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conjunto normativo utilizado: registrar nueva version';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_no_ampliar_equivalencia_oficial BEFORE INSERT ON academico.equivalencia_oficial
    FOR EACH ROW EXECUTE FUNCTION academico.fn_no_ampliar_equivalencia_oficial();

CREATE FUNCTION academico.fn_no_ampliar_componente_equivalencia() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.equivalencia_oficial e JOIN academico.analisis_tabla_equivalencias a USING(id_tabla_equivalencias) WHERE e.id_equivalencia_oficial=NEW.id_equivalencia_oficial) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conjunto normativo utilizado: registrar nueva version';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_no_ampliar_componente_equivalencia BEFORE INSERT ON academico.componente_equivalencia
    FOR EACH ROW EXECUTE FUNCTION academico.fn_no_ampliar_componente_equivalencia();

CREATE UNIQUE INDEX ux_detalle_analisis_origen ON academico.detalle_analisis_convalidacion (id_analisis_convalidacion,id_materia_curricular_origen) WHERE id_materia_curricular_origen IS NOT NULL;
CREATE UNIQUE INDEX ux_detalle_analisis_destino ON academico.detalle_analisis_convalidacion (id_analisis_convalidacion,id_materia_curricular_destino) WHERE id_materia_curricular_destino IS NOT NULL;
CREATE INDEX ix_version_cronograma_confirmacion ON academico.version_cronograma (id_cronograma_academico,fecha_confirmacion DESC);
CREATE INDEX ix_actividad_cronograma_version ON academico.actividad_cronograma (id_version_cronograma);
CREATE INDEX ix_cantidad_historica_contexto ON academico.cantidad_historica (id_materia,id_periodo_academico,modalidad_academica);
CREATE INDEX ix_version_plan_curricular_plan ON academico.version_plan_curricular (id_plan_curricular);
CREATE INDEX ix_materia_curricular_version ON academico.materia_curricular (id_version_plan,id_materia);
CREATE INDEX ix_equivalencia_oficial_tabla ON academico.equivalencia_oficial (id_tabla_equivalencias);
CREATE INDEX ix_historial_academico_migracion ON academico.historial_academico_revisado (id_registro_migracion);
CREATE INDEX ix_materia_historial_revision ON academico.materia_historial (id_historial_revisado);
CREATE INDEX ix_analisis_convalidacion_historial ON academico.analisis_convalidacion (id_historial_revisado);
CREATE INDEX ix_actuacion_convalidacion_analisis ON academico.actuacion_convalidacion (id_analisis_convalidacion);
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA academico FROM PUBLIC;
REVOKE ALL ON academico.vw_cronograma_vigente FROM PUBLIC;
-- Pendientes M03 antes de uso operativo:
-- 1. Catálogos técnicos y naturaleza histórica; tipos de evidencia oficial y vigencia.
-- 2. Cierre de conjuntos ante INSERT posterior: API transaccional y privilegios sin
--    escritura directa a hijos confirmados; proteger cronogramas, insumos/escenarios,
--    mallas, equivalencias y conclusiones aun sin uso posterior. No se afirma resuelto.
-- 3. Confirmar orden oficial de periodos dentro de una gestión, completitud de cada
--    conjunto histórico, identidad y cobertura de grupos y correcciones auditadas.
-- 4. Verificar pertinencia de versión del plan, escala de notas, aprobación humana,
--    condiciones normativas múltiples, precedencia/vigencia y deduplicación de intentos.
-- 5. Calcular promedio de totales por periodo (no promedio de filas), déficit solo con
--    capacidad conocida, ceil(demanda/capacidad uniforme) y suma del vector hipotético.
--    No persistir derivados ni contar cupos por carrera o plan dos veces.
-- 6. UQ materia por versión pendiente de validación institucional; no imponerla aún.
-- 7. Correcciones históricas e identidades requieren evidencia y auditoría de servicio.
-- 8. Pruebas concurrentes, rendimiento y privilegios definitivos; no LOGIN ni DML operativo.


-- 12-D - M04: refuerzo fisico transversal (candidato v0.5).
-- RF-19..22, RF-27, RF-29; CU-24..30; SA-15..18. No se crean tablas adicionales.
-- Los codigos de flujo son candidatos de contrato tecnico, no catalogos institucionales.
-- La autorizacion contextual, autenticidad, filtros y correspondencia de contenido
-- requieren servicios de aplicacion. No se concede acceso publico a tablas ni vistas.
ALTER TABLE transversal.procesamiento_documental
    ADD CONSTRAINT ck_procesamiento_habilitacion_util CHECK (
        fecha_habilitacion_recuperacion IS NULL OR
        (estado_procesamiento IN ('COMPLETADO','PARCIAL') AND
         NULLIF(btrim(metodo_extraccion),'') IS NOT NULL));
ALTER TABLE transversal.fragmento_documental
    ADD CONSTRAINT ck_fragmento_ubicacion_no_vacia CHECK (btrim(referencia_ubicacion_origen) <> '');

CREATE FUNCTION transversal.fn_procesamiento_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Operacion M04 requiere READ COMMITTED'; END IF;
    IF TG_OP='UPDATE' THEN
        IF (NEW.id_procesamiento_documental,NEW.id_archivo,NEW.fecha_inicio) IS DISTINCT FROM
           (OLD.id_procesamiento_documental,OLD.id_archivo,OLD.fecha_inicio) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad de procesamiento inmutable';
        END IF;
        IF OLD.fecha_finalizacion IS NOT NULL AND
           (NEW.estado_procesamiento,NEW.metodo_extraccion,NEW.fecha_finalizacion,NEW.referencia_procesador,NEW.detalle_incidencia) IS DISTINCT FROM
           (OLD.estado_procesamiento,OLD.metodo_extraccion,OLD.fecha_finalizacion,OLD.referencia_procesador,OLD.detalle_incidencia) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Resultado terminado: crear otro procesamiento';
        END IF;
        IF (OLD.fecha_habilitacion_recuperacion IS NOT NULL AND NEW.fecha_habilitacion_recuperacion IS DISTINCT FROM OLD.fecha_habilitacion_recuperacion)
           OR (OLD.fecha_deshabilitacion_recuperacion IS NOT NULL AND NEW.fecha_deshabilitacion_recuperacion IS DISTINCT FROM OLD.fecha_deshabilitacion_recuperacion) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No reescribir historial de habilitacion';
        END IF;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM administrativo.archivo_documental a WHERE a.id_archivo=NEW.id_archivo AND a.tipo_soporte='DIGITAL') THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Procesamiento requiere archivo digital';
    END IF;
    IF NEW.fecha_habilitacion_recuperacion IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM transversal.fragmento_documental f WHERE f.id_procesamiento_documental=NEW.id_procesamiento_documental) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No habilitar procesamiento sin fragmentos';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_procesamiento_integridad BEFORE INSERT OR UPDATE ON transversal.procesamiento_documental
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_procesamiento_integridad();

CREATE FUNCTION transversal.fn_fragmento_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_id bigint; v_fin timestamptz;
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Operacion M04 requiere READ COMMITTED'; END IF;
    IF TG_OP='UPDATE' AND NEW.id_procesamiento_documental IS DISTINCT FROM OLD.id_procesamiento_documental THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No trasladar fragmento entre procesamientos';
    END IF;
    IF TG_OP='DELETE' THEN v_id:=OLD.id_procesamiento_documental; ELSE v_id:=NEW.id_procesamiento_documental; END IF;
    SELECT fecha_finalizacion INTO v_fin FROM transversal.procesamiento_documental WHERE id_procesamiento_documental=v_id FOR UPDATE;
    IF v_fin IS NOT NULL THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Fragmentos de procesamiento terminado inmutables'; END IF;
    IF TG_OP<>'INSERT' AND EXISTS (SELECT 1 FROM asistencia.fuente_mensaje WHERE id_fragmento_documental=OLD.id_fragmento_documental) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Fragmento citado inmutable';
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_fragmento_integridad BEFORE INSERT OR UPDATE OR DELETE ON transversal.fragmento_documental
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_fragmento_integridad();

-- La referencia de acontecimiento es canonica y verificable, no una FK polimorfica.
ALTER TABLE transversal.aviso_pendiente
    ADD CONSTRAINT ck_aviso_estado CHECK (estado_procesamiento IN ('PENDIENTE','REINTENTO','GENERADO','SUPRIMIDO','FALLIDO')),
    ADD CONSTRAINT ck_aviso_cierre CHECK ((estado_procesamiento IN ('GENERADO','SUPRIMIDO','FALLIDO')) = (fecha_finalizacion IS NOT NULL)),
    ADD CONSTRAINT ck_aviso_reintento CHECK ((estado_procesamiento <> 'REINTENTO' OR (fecha_proximo_intento IS NOT NULL AND numero_intentos>0)) AND (fecha_finalizacion IS NULL OR fecha_proximo_intento IS NULL)),
    ADD CONSTRAINT ck_aviso_tipo_no_vacio CHECK (btrim(tipo_notificacion)<>''),
    ADD CONSTRAINT ck_aviso_canal_no_vacio CHECK (btrim(canal_complementario)<>'');
CREATE FUNCTION transversal.fn_aviso_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_id bigint; v_ns text;
BEGIN
    IF TG_OP='UPDATE' THEN
        IF (NEW.referencia_acontecimiento,NEW.tipo_notificacion,NEW.id_cuenta_destinataria,NEW.fecha_creacion,NEW.canal_complementario) IS DISTINCT FROM
           (OLD.referencia_acontecimiento,OLD.tipo_notificacion,OLD.id_cuenta_destinataria,OLD.fecha_creacion,OLD.canal_complementario) OR NEW.numero_intentos<OLD.numero_intentos OR
           (OLD.fecha_finalizacion IS NOT NULL AND NEW IS DISTINCT FROM OLD) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Obligacion historica o finalizada no modificable';
        END IF;
    END IF;
    IF NEW.referencia_acontecimiento !~ '^(AUDITORIA|EVALUACION_PROACTIVA):[1-9][0-9]{0,18}$' THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Referencia de acontecimiento no canonica';
    END IF;
    v_ns:=split_part(NEW.referencia_acontecimiento,':',1);
    IF split_part(NEW.referencia_acontecimiento,':',2)::numeric>9223372036854775807 THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identificador fuera de rango';
    END IF;
    v_id:=split_part(NEW.referencia_acontecimiento,':',2)::bigint;
    IF (v_ns='AUDITORIA' AND NOT EXISTS (SELECT 1 FROM seguridad.auditoria WHERE id_auditoria=v_id)) OR
       (v_ns='EVALUACION_PROACTIVA' AND NOT EXISTS (SELECT 1 FROM asistencia.evaluacion_proactiva WHERE id_evaluacion_proactiva=v_id)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Acontecimiento inexistente';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_aviso_integridad BEFORE INSERT OR UPDATE ON transversal.aviso_pendiente
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_aviso_integridad();
CREATE TRIGGER trg_aviso_no_borrar BEFORE DELETE ON transversal.aviso_pendiente
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

ALTER TABLE transversal.notificacion ADD CONSTRAINT ck_notificacion_contenido CHECK (btrim(titulo)<>'' AND btrim(mensaje)<>'');
CREATE FUNCTION transversal.fn_notificacion_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_creacion timestamptz;
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Operacion M04 requiere READ COMMITTED'; END IF;
    IF TG_OP='UPDATE' THEN
        IF (NEW.id_notificacion,NEW.titulo,NEW.mensaje,NEW.fecha_generacion,NEW.referencia_acontecimiento,NEW.tipo_notificacion,NEW.id_cuenta_destinataria) IS DISTINCT FROM
           (OLD.id_notificacion,OLD.titulo,OLD.mensaje,OLD.fecha_generacion,OLD.referencia_acontecimiento,OLD.tipo_notificacion,OLD.id_cuenta_destinataria) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Contenido y destino de notificacion inmutables';
        END IF;
    END IF;
    SELECT fecha_creacion INTO v_creacion FROM transversal.aviso_pendiente
      WHERE (referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria)=(NEW.referencia_acontecimiento,NEW.tipo_notificacion,NEW.id_cuenta_destinataria) FOR UPDATE;
    IF NEW.fecha_generacion<v_creacion THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Notificacion anterior a obligacion'; END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_notificacion_integridad BEFORE INSERT OR UPDATE ON transversal.notificacion
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_notificacion_integridad();
CREATE TRIGGER trg_notificacion_no_borrar BEFORE DELETE ON transversal.notificacion
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();
CREATE FUNCTION transversal.fn_aviso_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_estado text; v_fin timestamptz; v_generacion timestamptz;
BEGIN
    SELECT estado_procesamiento,fecha_finalizacion INTO STRICT v_estado,v_fin FROM transversal.aviso_pendiente
        WHERE (referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria)=(NEW.referencia_acontecimiento,NEW.tipo_notificacion,NEW.id_cuenta_destinataria);
    SELECT fecha_generacion INTO v_generacion FROM transversal.notificacion
        WHERE (referencia_acontecimiento,tipo_notificacion,id_cuenta_destinataria)=(NEW.referencia_acontecimiento,NEW.tipo_notificacion,NEW.id_cuenta_destinataria);
    IF (v_estado='GENERADO') IS DISTINCT FROM (v_generacion IS NOT NULL) OR (v_generacion IS NOT NULL AND v_fin<v_generacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Generacion interna y cierre de obligacion deben ser atomicos';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_aviso_final AFTER INSERT OR UPDATE ON transversal.aviso_pendiente
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION transversal.fn_aviso_final();
CREATE CONSTRAINT TRIGGER trg_notificacion_final AFTER INSERT OR UPDATE ON transversal.notificacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION transversal.fn_aviso_final();

ALTER TABLE transversal.suscripcion_push
    ADD CONSTRAINT ck_push_material CHECK (btrim(referencia_suscripcion)<>'' AND
        (fecha_revocacion IS NOT NULL OR (datos_suscripcion IS NOT NULL AND octet_length(datos_suscripcion)>0)));
-- Una huella sin revocacion es exclusiva, aunque haya expirado: revocar antes de sustituir.
CREATE UNIQUE INDEX ux_push_destino_no_revocado ON transversal.suscripcion_push (referencia_suscripcion) WHERE fecha_revocacion IS NULL;
CREATE FUNCTION transversal.fn_push_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF (NEW.id_suscripcion_push,NEW.id_cuenta,NEW.referencia_suscripcion,NEW.fecha_autorizacion) IS DISTINCT FROM
       (OLD.id_suscripcion_push,OLD.id_cuenta,OLD.referencia_suscripcion,OLD.fecha_autorizacion) OR
       (OLD.fecha_revocacion IS NOT NULL AND (NEW.fecha_revocacion IS DISTINCT FROM OLD.fecha_revocacion OR (NEW.datos_suscripcion IS NOT NULL AND NEW.datos_suscripcion IS DISTINCT FROM OLD.datos_suscripcion))) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Suscripcion historica: no reasignar ni reactivar';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_push_integridad BEFORE UPDATE ON transversal.suscripcion_push
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_push_integridad();

ALTER TABLE transversal.entrega_notificacion
    ADD CONSTRAINT ck_entrega_estado CHECK (estado_entrega IN ('PENDIENTE','SOLICITADO','ACEPTADO','CONFIRMADO','FALLIDO','INDETERMINADO','SUPRIMIDO')),
    ADD CONSTRAINT ck_entrega_fechas_estado CHECK (
        (estado_entrega='PENDIENTE' AND num_nonnulls(fecha_solicitud_envio,fecha_resultado)=0) OR
        (estado_entrega='SOLICITADO' AND fecha_solicitud_envio IS NOT NULL AND fecha_resultado IS NULL) OR
        (estado_entrega IN ('ACEPTADO','CONFIRMADO','INDETERMINADO') AND fecha_solicitud_envio IS NOT NULL AND fecha_resultado IS NOT NULL) OR
        (estado_entrega IN ('FALLIDO','SUPRIMIDO') AND fecha_resultado IS NOT NULL)),
    ADD CONSTRAINT ck_entrega_destino_correo CHECK (referencia_destino IS NULL OR btrim(referencia_destino)<>''),
    ADD CONSTRAINT ck_entrega_incidencia CHECK (estado_entrega NOT IN ('FALLIDO','INDETERMINADO','SUPRIMIDO') OR NULLIF(btrim(detalle_fallo),'') IS NOT NULL);
CREATE FUNCTION transversal.fn_entrega_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_dest bigint; v_fecha timestamptz;
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Operacion M04 requiere READ COMMITTED'; END IF;
    SELECT id_cuenta_destinataria,fecha_generacion INTO STRICT v_dest,v_fecha FROM transversal.notificacion WHERE id_notificacion=NEW.id_notificacion FOR UPDATE;
    IF NEW.canal_entrega='PUSH' AND NOT EXISTS (SELECT 1 FROM transversal.suscripcion_push WHERE id_suscripcion_push=NEW.id_suscripcion_push AND id_cuenta=v_dest) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Suscripcion ajena al destinatario';
    END IF;
    IF NEW.fecha_solicitud_envio<v_fecha OR NEW.fecha_resultado<v_fecha THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Entrega anterior a notificacion'; END IF;
    IF TG_OP='INSERT' THEN
        IF NEW.estado_entrega<>'PENDIENTE' THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Persistir intento pendiente antes de solicitar envio'; END IF;
        IF NEW.numero_intento::bigint <> 1+COALESCE((SELECT max(e.numero_intento)::bigint FROM transversal.entrega_notificacion e WHERE e.id_notificacion=NEW.id_notificacion AND e.canal_entrega=NEW.canal_entrega AND e.id_suscripcion_push IS NOT DISTINCT FROM NEW.id_suscripcion_push AND e.referencia_destino IS NOT DISTINCT FROM NEW.referencia_destino),0) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Numero de intento no consecutivo para destino';
        END IF;
        IF EXISTS (SELECT 1 FROM transversal.entrega_notificacion e WHERE e.id_notificacion=NEW.id_notificacion AND e.canal_entrega=NEW.canal_entrega
            AND e.id_suscripcion_push IS NOT DISTINCT FROM NEW.id_suscripcion_push AND e.referencia_destino IS NOT DISTINCT FROM NEW.referencia_destino
            AND e.estado_entrega IN ('PENDIENTE','SOLICITADO','ACEPTADO','CONFIRMADO','INDETERMINADO')) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Intento activo, exitoso o incierto: reconciliar antes de reintentar';
        END IF;
    ELSE
        IF (NEW.id_entrega_notificacion,NEW.id_notificacion,NEW.canal_entrega,NEW.numero_intento,NEW.referencia_destino,NEW.id_suscripcion_push) IS DISTINCT FROM
           (OLD.id_entrega_notificacion,OLD.id_notificacion,OLD.canal_entrega,OLD.numero_intento,OLD.referencia_destino,OLD.id_suscripcion_push) OR
           (OLD.fecha_solicitud_envio IS NOT NULL AND NEW.fecha_solicitud_envio IS DISTINCT FROM OLD.fecha_solicitud_envio) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad del intento inmutable';
        END IF;
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
        IF OLD.fecha_resultado IS NOT NULL AND (NEW.fecha_resultado IS NULL OR NEW.fecha_resultado<OLD.fecha_resultado) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No retroceder fecha de resultado de entrega';
        END IF;
        IF NOT ((OLD.estado_entrega='PENDIENTE' AND NEW.estado_entrega IN ('SOLICITADO','SUPRIMIDO','FALLIDO')) OR
                (OLD.estado_entrega='SOLICITADO' AND NEW.estado_entrega IN ('ACEPTADO','CONFIRMADO','FALLIDO','INDETERMINADO')) OR
                (OLD.estado_entrega IN ('ACEPTADO','INDETERMINADO') AND NEW.estado_entrega IN ('CONFIRMADO','FALLIDO','INDETERMINADO'))) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Transicion de entrega no permitida';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_entrega_integridad BEFORE INSERT OR UPDATE ON transversal.entrega_notificacion
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_entrega_integridad();
CREATE TRIGGER trg_entrega_no_borrar BEFORE DELETE ON transversal.entrega_notificacion
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

-- Publicaciones: cierre exacto de version; no exponer tablas privadas.
ALTER TABLE transversal.version_publicacion
    ADD CONSTRAINT ck_publicacion_titulo CHECK (btrim(titulo)<>'' AND btrim(tipo_publicacion)<>''),
    ADD CONSTRAINT ck_publicacion_modalidad CHECK (modalidad_academica IS NULL OR modalidad_academica IN ('PRESENCIAL','VIRTUAL','AMBAS')),
    ADD CONSTRAINT ck_publicacion_listado_contexto CHECK (tipo_solicitud_listado IS NULL OR (btrim(tipo_solicitud_listado)<>'' AND id_periodo_academico IS NOT NULL AND modalidad_academica IS NOT NULL)),
    ADD CONSTRAINT ck_publicacion_conformidad_previa CHECK (fecha_conformidad_resultados IS NULL OR fecha_publicacion IS NULL OR fecha_conformidad_resultados<=fecha_publicacion);
CREATE FUNCTION transversal.fn_version_publicacion_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_cambio boolean:=false;
BEGIN
    IF TG_OP='DELETE' THEN
        IF OLD.fecha_publicacion IS NOT NULL OR OLD.fecha_conformidad_resultados IS NOT NULL THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Version publicada o conformada no eliminable'; END IF;
        RETURN OLD;
    END IF;
    IF TG_OP='INSERT' AND (NEW.fecha_publicacion IS NOT NULL OR NEW.fecha_conformidad_resultados IS NOT NULL) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Crear borrador antes de conformar o publicar';
    END IF;
    IF TG_OP='UPDATE' THEN
        IF (NEW.id_version_publicacion,NEW.id_publicacion,NEW.numero_version,NEW.fecha_preparacion,NEW.id_cuenta_preparadora) IS DISTINCT FROM
           (OLD.id_version_publicacion,OLD.id_publicacion,OLD.numero_version,OLD.fecha_preparacion,OLD.id_cuenta_preparadora) OR NEW.numero_revision_borrador<OLD.numero_revision_borrador THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad de version inmutable';
        END IF;
        v_cambio := (NEW.tipo_publicacion,NEW.titulo,NEW.contenido,NEW.vigencia_desde,NEW.vigencia_hasta,NEW.modalidad_academica,NEW.tipo_solicitud_listado,NEW.id_periodo_academico) IS DISTINCT FROM
           (OLD.tipo_publicacion,OLD.titulo,OLD.contenido,OLD.vigencia_desde,OLD.vigencia_hasta,OLD.modalidad_academica,OLD.tipo_solicitud_listado,OLD.id_periodo_academico);
        IF OLD.fecha_publicacion IS NOT NULL THEN
            IF v_cambio OR (NEW.numero_revision_borrador,NEW.fecha_conformidad_resultados,NEW.id_cuenta_validadora_resultados,NEW.fecha_publicacion,NEW.id_cuenta_publicadora) IS DISTINCT FROM
                (OLD.numero_revision_borrador,OLD.fecha_conformidad_resultados,OLD.id_cuenta_validadora_resultados,OLD.fecha_publicacion,OLD.id_cuenta_publicadora) OR
               ((OLD.fecha_sustitucion IS NOT NULL OR OLD.fecha_retiro IS NOT NULL) AND NEW IS DISTINCT FROM OLD) THEN
                RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Version publicada inmutable; no reactivar historicos';
            END IF;
            RETURN NEW;
        END IF;
        IF v_cambio OR NEW.numero_revision_borrador<>OLD.numero_revision_borrador THEN
            IF NEW.fecha_publicacion IS NOT NULL THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Editar y revisar antes de publicar'; END IF;
            NEW.numero_revision_borrador:=GREATEST(NEW.numero_revision_borrador,OLD.numero_revision_borrador+1);
            NEW.fecha_conformidad_resultados:=NULL; NEW.id_cuenta_validadora_resultados:=NULL;
        END IF;
    END IF;
    IF NEW.fecha_conformidad_resultados IS NOT NULL AND (TG_OP='INSERT' OR NEW.fecha_conformidad_resultados IS DISTINCT FROM OLD.fecha_conformidad_resultados OR NEW.id_cuenta_validadora_resultados IS DISTINCT FROM OLD.id_cuenta_validadora_resultados) THEN
        IF NOT EXISTS (SELECT 1 FROM seguridad.asignacion_rol a JOIN seguridad.rol r USING(id_rol) JOIN seguridad.cuenta_personal c USING(id_cuenta)
           WHERE a.id_cuenta=NEW.id_cuenta_validadora_resultados AND r.codigo_rol='DIRECTOR' AND r.estado_rol='ACTIVO' AND a.fecha_fin IS NULL AND a.fecha_inicio<=clock_timestamp() AND c.estado_cuenta='ACTIVA') THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conformidad de resultados requiere Director vigente';
        END IF;
    END IF;
    IF NEW.fecha_conformidad_resultados IS NOT NULL OR NEW.fecha_publicacion IS NOT NULL THEN
        IF NEW.tipo_solicitud_listado IS NOT NULL OR NEW.tipo_publicacion='LISTADO_RESULTADOS' OR EXISTS (SELECT 1 FROM transversal.detalle_publicacion_resultado WHERE id_version_publicacion=NEW.id_version_publicacion) THEN
            IF NEW.fecha_conformidad_resultados IS NULL OR NEW.tipo_solicitud_listado IS NULL OR NOT EXISTS (SELECT 1 FROM transversal.detalle_publicacion_resultado WHERE id_version_publicacion=NEW.id_version_publicacion) OR
               EXISTS (SELECT 1 FROM transversal.detalle_publicacion_resultado x JOIN administrativo.decision_solicitud_estudiantil d USING(id_solicitud_estudiantil) JOIN administrativo.solicitud_estudiantil s USING(id_solicitud_estudiantil)
                 WHERE x.id_version_publicacion=NEW.id_version_publicacion AND (d.resultado_decision<>'ACEPTADO' OR s.tipo_solicitud<>NEW.tipo_solicitud_listado OR s.id_periodo_academico<>NEW.id_periodo_academico OR (NEW.modalidad_academica<>'AMBAS' AND s.modalidad_academica<>NEW.modalidad_academica))) THEN
                RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Listado sin conformidad o seleccion incompatible';
            END IF;
        END IF;
        IF NULLIF(btrim(NEW.contenido),'') IS NULL AND NOT EXISTS (SELECT 1 FROM transversal.version_publicacion_archivo WHERE id_version_publicacion=NEW.id_version_publicacion) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Falta representacion autorizada persistente';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_version_publicacion_integridad BEFORE INSERT OR UPDATE OR DELETE ON transversal.version_publicacion
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_version_publicacion_integridad();
CREATE FUNCTION transversal.fn_publicacion_hijo() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_id bigint; v_fecha timestamptz;
BEGIN
    IF TG_OP='UPDATE' AND NEW.id_version_publicacion<>OLD.id_version_publicacion THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No trasladar vinculo entre versiones'; END IF;
    IF TG_OP='DELETE' THEN v_id:=OLD.id_version_publicacion; ELSE v_id:=NEW.id_version_publicacion; END IF;
    SELECT fecha_publicacion INTO STRICT v_fecha FROM transversal.version_publicacion WHERE id_version_publicacion=v_id FOR UPDATE;
    IF v_fecha IS NOT NULL THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conjunto publicado inmutable'; END IF;
    IF TG_TABLE_NAME='version_publicacion_archivo' AND TG_OP<>'DELETE' THEN
        IF EXISTS (SELECT 1 FROM asistencia.archivo_conversacional WHERE id_archivo=NEW.id_archivo) OR NOT EXISTS (SELECT 1 FROM administrativo.archivo_documental WHERE id_archivo=NEW.id_archivo AND tipo_soporte='DIGITAL' AND procedencia_archivo<>'CONVERSACIONAL') THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Adjunto no apto para publicacion institucional';
        END IF;
    END IF;
    UPDATE transversal.version_publicacion SET numero_revision_borrador=numero_revision_borrador+1,fecha_conformidad_resultados=NULL,id_cuenta_validadora_resultados=NULL WHERE id_version_publicacion=v_id;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_publicacion_archivo_integridad BEFORE INSERT OR UPDATE OR DELETE ON transversal.version_publicacion_archivo
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_publicacion_hijo();
CREATE TRIGGER trg_publicacion_resultado_integridad BEFORE INSERT OR UPDATE OR DELETE ON transversal.detalle_publicacion_resultado
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_publicacion_hijo();
CREATE FUNCTION transversal.fn_publicacion_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_id bigint;
BEGIN
    IF TG_OP='DELETE' THEN v_id:=OLD.id_publicacion; ELSE v_id:=NEW.id_publicacion; END IF;
    IF EXISTS (SELECT 1 FROM transversal.publicacion_institucional WHERE id_publicacion=v_id) AND NOT EXISTS (SELECT 1 FROM transversal.version_publicacion WHERE id_publicacion=v_id) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Publicacion requiere al menos una version';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_publicacion_final AFTER INSERT ON transversal.publicacion_institucional
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION transversal.fn_publicacion_final();
CREATE CONSTRAINT TRIGGER trg_version_publicacion_final AFTER DELETE ON transversal.version_publicacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION transversal.fn_publicacion_final();
-- Proyeccion candidata, sin GRANT. El backend autoriza cada archivo y nunca expone rutas.
CREATE VIEW transversal.vw_publicacion_vigente WITH (security_barrier=true) AS
SELECT id_publicacion,id_version_publicacion,tipo_publicacion,titulo,contenido,fecha_publicacion,vigencia_desde,vigencia_hasta
FROM transversal.version_publicacion
WHERE fecha_publicacion<=statement_timestamp() AND fecha_retiro IS NULL AND fecha_sustitucion IS NULL
  AND (vigencia_desde IS NULL OR vigencia_desde<=statement_timestamp())
  AND (vigencia_hasta IS NULL OR statement_timestamp()<vigencia_hasta);
REVOKE ALL ON transversal.vw_publicacion_vigente FROM PUBLIC;

-- Importacion: fuente y revision exacta, no SQL arbitrario ni destino inventado.
ALTER TABLE transversal.importacion_institucional
    ADD CONSTRAINT ck_importacion_esquema CHECK (btrim(tipo_registro_destino)<>'' AND btrim(referencia_version_esquema)<>''),
    ADD CONSTRAINT ck_importacion_estado CHECK (estado_importacion IN ('EXTRACCION','REVISION','CONFIRMADA','FINALIZADA','FINALIZADA_CON_FALLOS','FALLIDA','CANCELADA')),
    ADD CONSTRAINT ck_importacion_fechas_estado CHECK (
        (estado_importacion IN ('CONFIRMADA','FINALIZADA','FINALIZADA_CON_FALLOS')) = (fecha_confirmacion IS NOT NULL) AND
        (estado_importacion='CANCELADA') = (fecha_cancelacion IS NOT NULL) AND
        (estado_importacion IN ('FINALIZADA','FINALIZADA_CON_FALLOS','FALLIDA')) = (fecha_finalizacion IS NOT NULL) AND
        (fecha_finalizacion IS NULL OR fecha_confirmacion IS NULL OR fecha_finalizacion>=fecha_confirmacion));
ALTER TABLE transversal.unidad_importacion
    ADD CONSTRAINT ck_unidad_importacion_ubicacion CHECK (btrim(referencia_ubicacion_origen)<>''),
    ADD CONSTRAINT ck_unidad_importacion_operacion CHECK (operacion_propuesta IS NULL OR operacion_propuesta IN ('CREAR','CORREGIR','EXCLUIR')),
    ADD CONSTRAINT ck_unidad_importacion_estado CHECK (estado_unidad IN ('REVISION','LISTA','EXCLUIDA','INCORPORADA','FALLIDA')),
    ADD CONSTRAINT ck_unidad_importacion_lista CHECK (estado_unidad NOT IN ('LISTA','INCORPORADA','FALLIDA') OR (operacion_propuesta IS NOT NULL AND operacion_propuesta IN ('CREAR','CORREGIR') AND datos_interpretados IS NOT NULL AND jsonb_typeof(datos_interpretados)<>'null' AND (operacion_propuesta<>'CORREGIR' OR NULLIF(btrim(referencia_coincidencia),'') IS NOT NULL))),
    ADD CONSTRAINT ck_unidad_importacion_exclusion CHECK ((estado_unidad='EXCLUIDA') = (operacion_propuesta IS NOT DISTINCT FROM 'EXCLUIR')),
    ADD CONSTRAINT ck_unidad_importacion_fecha CHECK ((estado_unidad IN ('INCORPORADA','FALLIDA')) = (fecha_resultado IS NOT NULL));
ALTER TABLE transversal.resultado_importacion_recurso
    ADD CONSTRAINT ck_resultado_importacion_identidad CHECK (btrim(tipo_recurso)<>'' AND btrim(id_recurso)<>'' AND operacion_realizada IN ('CREAR','CORREGIR'));

CREATE FUNCTION transversal.fn_importacion_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
BEGIN
    IF TG_OP='DELETE' THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conservar tarea y fuente de importacion'; END IF;
    IF NOT EXISTS (SELECT 1 FROM administrativo.archivo_documental WHERE id_archivo=NEW.id_archivo_fuente AND tipo_soporte='DIGITAL' AND procedencia_archivo<>'CONVERSACIONAL') OR
       EXISTS (SELECT 1 FROM asistencia.archivo_conversacional WHERE id_archivo=NEW.id_archivo_fuente) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Importacion requiere fuente digital institucional';
    END IF;
    IF TG_OP='INSERT' THEN
        IF NEW.estado_importacion NOT IN ('EXTRACCION','REVISION') THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Crear tarea antes de confirmar'; END IF;
        RETURN NEW;
    END IF;
    IF (NEW.id_importacion,NEW.id_archivo_fuente,NEW.id_cuenta_iniciadora,NEW.fecha_creacion,NEW.tipo_registro_destino,NEW.referencia_version_esquema) IS DISTINCT FROM
       (OLD.id_importacion,OLD.id_archivo_fuente,OLD.id_cuenta_iniciadora,OLD.fecha_creacion,OLD.tipo_registro_destino,OLD.referencia_version_esquema) OR NEW.numero_revision<OLD.numero_revision THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad de tarea inmutable';
    END IF;
    IF OLD.estado_importacion IN ('FINALIZADA','FINALIZADA_CON_FALLOS','FALLIDA','CANCELADA') AND NEW IS DISTINCT FROM OLD THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Tarea finalizada inmutable';
    END IF;
    IF OLD.fecha_confirmacion IS NOT NULL AND
       ((NEW.fecha_confirmacion,NEW.id_cuenta_confirmante,NEW.numero_revision,NEW.contexto_importacion) IS DISTINCT FROM
        (OLD.fecha_confirmacion,OLD.id_cuenta_confirmante,OLD.numero_revision,OLD.contexto_importacion) OR NEW.estado_importacion NOT IN ('CONFIRMADA','FINALIZADA','FINALIZADA_CON_FALLOS')) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No cambiar revision confirmada ni cancelar ejecucion';
    END IF;
    IF NEW.contexto_importacion IS DISTINCT FROM OLD.contexto_importacion THEN
        IF NEW.fecha_confirmacion IS NOT NULL THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Revisar nuevo contexto antes de confirmar'; END IF;
        NEW.numero_revision:=GREATEST(NEW.numero_revision,OLD.numero_revision+1);
    END IF;
    IF NEW.fecha_confirmacion IS NOT NULL AND OLD.fecha_confirmacion IS NULL THEN
        IF OLD.estado_importacion<>'REVISION' OR NEW.estado_importacion<>'CONFIRMADA' OR NEW.numero_revision<>OLD.numero_revision OR
           NOT EXISTS (SELECT 1 FROM transversal.unidad_importacion WHERE id_importacion=NEW.id_importacion AND estado_unidad='LISTA') OR
           EXISTS (SELECT 1 FROM transversal.unidad_importacion WHERE id_importacion=NEW.id_importacion AND estado_unidad NOT IN ('LISTA','EXCLUIDA')) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Confirmacion requiere revision exacta y unidades listas o excluidas';
        END IF;
    END IF;
    IF NEW.estado_importacion IN ('FINALIZADA','FINALIZADA_CON_FALLOS') THEN
        IF EXISTS (SELECT 1 FROM transversal.unidad_importacion WHERE id_importacion=NEW.id_importacion AND estado_unidad NOT IN ('INCORPORADA','FALLIDA','EXCLUIDA')) OR
           (NEW.estado_importacion='FINALIZADA_CON_FALLOS') IS DISTINCT FROM (EXISTS (SELECT 1 FROM transversal.unidad_importacion WHERE id_importacion=NEW.id_importacion AND estado_unidad='FALLIDA')) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Resultado de lote no corresponde a resultados de unidades';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_importacion_integridad BEFORE INSERT OR UPDATE OR DELETE ON transversal.importacion_institucional
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_importacion_integridad();

CREATE FUNCTION transversal.fn_unidad_importacion_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_id bigint; v_estado text; v_confirmacion timestamptz;
BEGIN
    IF TG_OP='DELETE' THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Conservar unidad original; excluir explicitamente'; END IF;
    IF TG_OP='UPDATE' AND (NEW.id_unidad_importacion,NEW.id_importacion,NEW.numero_unidad,NEW.referencia_ubicacion_origen,NEW.datos_originales) IS DISTINCT FROM
       (OLD.id_unidad_importacion,OLD.id_importacion,OLD.numero_unidad,OLD.referencia_ubicacion_origen,OLD.datos_originales) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Datos originales de unidad inmutables';
    END IF;
    v_id:=NEW.id_importacion;
    SELECT estado_importacion,fecha_confirmacion INTO STRICT v_estado,v_confirmacion FROM transversal.importacion_institucional WHERE id_importacion=v_id FOR UPDATE;
    IF v_estado IN ('EXTRACCION','REVISION') THEN
        IF NEW.estado_unidad NOT IN ('REVISION','LISTA','EXCLUIDA') THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No ejecutar sin confirmacion'; END IF;
        UPDATE transversal.importacion_institucional SET numero_revision=numero_revision+1 WHERE id_importacion=v_id;
    ELSIF v_estado='CONFIRMADA' THEN
        IF TG_OP='INSERT' THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='No ampliar conjunto confirmado'; END IF;
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
        IF OLD.estado_unidad<>'LISTA' OR NEW.estado_unidad NOT IN ('INCORPORADA','FALLIDA') OR NEW.fecha_resultado<v_confirmacion OR
           (NEW.datos_interpretados,NEW.incidencias_validacion,NEW.operacion_propuesta,NEW.referencia_coincidencia) IS DISTINCT FROM
           (OLD.datos_interpretados,OLD.incidencias_validacion,OLD.operacion_propuesta,OLD.referencia_coincidencia) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Revision confirmada congelada; unidad no reejecutable';
        END IF;
    ELSE
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Tarea cerrada';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_unidad_importacion_integridad BEFORE INSERT OR UPDATE OR DELETE ON transversal.unidad_importacion
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_unidad_importacion_integridad();

CREATE FUNCTION transversal.fn_resultado_importacion_integridad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_estado text; v_unidad text;
BEGIN
    SELECT i.estado_importacion,u.estado_unidad INTO STRICT v_estado,v_unidad FROM transversal.unidad_importacion u JOIN transversal.importacion_institucional i USING(id_importacion) WHERE u.id_unidad_importacion=NEW.id_unidad_importacion FOR UPDATE OF i;
    IF v_estado<>'CONFIRMADA' OR v_unidad<>'LISTA' THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Registrar resultado solo durante ejecucion de unidad lista'; END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_resultado_importacion_integridad BEFORE INSERT ON transversal.resultado_importacion_recurso
    FOR EACH ROW EXECUTE FUNCTION transversal.fn_resultado_importacion_integridad();
CREATE TRIGGER trg_resultado_importacion_inmutable BEFORE UPDATE OR DELETE ON transversal.resultado_importacion_recurso
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();
CREATE FUNCTION transversal.fn_unidad_importacion_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path = pg_catalog AS $$
DECLARE v_estado text; v_resultado boolean;
BEGIN
    SELECT estado_unidad INTO STRICT v_estado FROM transversal.unidad_importacion WHERE id_unidad_importacion=NEW.id_unidad_importacion;
    SELECT EXISTS (SELECT 1 FROM transversal.resultado_importacion_recurso WHERE id_unidad_importacion=NEW.id_unidad_importacion) INTO v_resultado;
    IF (v_estado='INCORPORADA') IS DISTINCT FROM v_resultado THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Unidad y resultados deben confirmarse atomicamente'; END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_unidad_importacion_final AFTER INSERT OR UPDATE ON transversal.unidad_importacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION transversal.fn_unidad_importacion_final();
CREATE CONSTRAINT TRIGGER trg_resultado_importacion_final AFTER INSERT ON transversal.resultado_importacion_recurso
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION transversal.fn_unidad_importacion_final();

-- Serializar solo familias que requieren comprobacion cruzada con el Director y
-- fuentes institucionales. Reutiliza cerrojo previo; revisar contencion en integracion.
CREATE TRIGGER trg_00_serializar_publicacion_institucional BEFORE INSERT OR UPDATE OR DELETE ON transversal.publicacion_institucional
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_version_publicacion BEFORE INSERT OR UPDATE OR DELETE ON transversal.version_publicacion
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_version_publicacion_archivo BEFORE INSERT OR UPDATE OR DELETE ON transversal.version_publicacion_archivo
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_detalle_publicacion_resultado BEFORE INSERT OR UPDATE OR DELETE ON transversal.detalle_publicacion_resultado
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_importacion_institucional BEFORE INSERT OR UPDATE OR DELETE ON transversal.importacion_institucional
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_unidad_importacion BEFORE INSERT OR UPDATE OR DELETE ON transversal.unidad_importacion
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE TRIGGER trg_00_serializar_resultado_importacion_recurso BEFORE INSERT OR UPDATE OR DELETE ON transversal.resultado_importacion_recurso
    FOR EACH STATEMENT EXECUTE FUNCTION seguridad.fn_serializar_m01();
CREATE INDEX ix_procesamiento_archivo ON transversal.procesamiento_documental (id_archivo,fecha_inicio);
CREATE INDEX ix_push_cuenta ON transversal.suscripcion_push (id_cuenta) WHERE fecha_revocacion IS NULL;
CREATE INDEX ix_entrega_estado ON transversal.entrega_notificacion (estado_entrega,id_entrega_notificacion) WHERE estado_entrega IN ('PENDIENTE','SOLICITADO','INDETERMINADO');
CREATE INDEX ix_importacion_iniciadora ON transversal.importacion_institucional (id_cuenta_iniciadora,fecha_creacion);
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA transversal FROM PUBLIC;
-- Pendientes M04:
-- * Contratos exactos de codigos, canales, tipos de publicacion/importador y esquema JSONB.
-- * RF-19/20/21: autorizacion antes de buscar (tambien titulo/resumen), filtros, formulas,
--   relevancia y exportacion; no indice global ni GRANT de fragmentos al publico.
-- * RF-22: matriz de destinatarios, revalidacion permisos, huella del correo, cifrado y
--   consentimiento push; preparacion durable y recuperacion de entrega; trabajador debe
--   confirmar SOLICITADO antes de llamar al proveedor. No garantiza exactamente una vez.
-- * SA-15: v0.6 protege evaluacion proactiva; retencion y evidencia por cerrar; no aceptar
--   referencias fuera de espacios de nombres sin ampliar contrato. Retencion coordinada.
-- * RF-27: campos publicables, autenticar conformidad exacta, verificar correspondencia
--   de contenido/PDF, controlar vigencia, sustitucion atomica y acceso a cada archivo.
--   Cierre de evaluacion es conformidad directa, no nueva tabla; no exponer expediente.
-- * RF-29: validar origen y esquema, controlar revision con WHERE numero_revision=...
--   y bloqueo, lista de destinos permitidos, existencia del recurso canonico, escribir
--   negocio y resultado en misma transaccion, permisos y deduplicacion entre tareas.
-- * No se conceden privilegios de DML ni LOGIN. Pruebas reales y concurrencia pendientes.


-- 12-E - M05: candidato fisico (RF-23/24/25/26/30, CU-31..34, SA-19..24).
-- Codigos tecnicos candidatos; no autoriza una operacion por el solo hecho de persistirla.
ALTER TABLE asistencia.conversacion
    ADD CONSTRAINT ck_conversacion_titulo CHECK (btrim(titulo_conversacion)<>'');
ALTER TABLE asistencia.mensaje_conversacion
    ADD CONSTRAINT ck_mensaje_emisor CHECK (tipo_emisor IN ('USUARIO','ASISTENTE','SISTEMA')),
    ADD CONSTRAINT ck_mensaje_canal CHECK (CASE WHEN tipo_emisor='USUARIO' THEN canal_entrada IS NOT NULL AND canal_entrada IN ('TEXTO','VOZ') ELSE canal_entrada IS NULL END),
    ADD CONSTRAINT ck_mensaje_modelo CHECK ((referencia_modelo IS NULL OR (tipo_emisor='ASISTENTE' AND btrim(referencia_modelo)<>'')));

CREATE FUNCTION asistencia.fn_conversacion_identidad() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
BEGIN
    IF (NEW.id_conversacion,NEW.id_cuenta,NEW.fecha_creacion) IS DISTINCT FROM (OLD.id_conversacion,OLD.id_cuenta,OLD.fecha_creacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Identidad y propietario de conversacion inmutables';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_conversacion_identidad BEFORE UPDATE ON asistencia.conversacion
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_conversacion_identidad();

CREATE FUNCTION asistencia.fn_mensaje_contexto() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
BEGIN
    IF NEW.fecha_mensaje < (SELECT fecha_creacion FROM asistencia.conversacion WHERE id_conversacion=NEW.id_conversacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Mensaje anterior a su conversacion';
    END IF;
    IF NEW.id_mensaje_respondido IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM asistencia.mensaje_conversacion m WHERE m.id_mensaje=NEW.id_mensaje_respondido AND m.id_conversacion=NEW.id_conversacion AND m.numero_mensaje<NEW.numero_mensaje AND m.fecha_mensaje<=NEW.fecha_mensaje) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Respuesta debe apuntar a mensaje anterior del mismo chat';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_mensaje_contexto BEFORE INSERT ON asistencia.mensaje_conversacion
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_mensaje_contexto();
CREATE TRIGGER trg_mensaje_inmutable BEFORE UPDATE ON asistencia.mensaje_conversacion
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();
-- DELETE de historial requiere politica autorizada de retencion y dependencias; no GRANT.

-- Identidad privada obligatoria, incluso cuando un archivo no llega a adjuntarse.
CREATE FUNCTION asistencia.fn_archivo_privado_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
DECLARE v_id bigint; v_origen text; v_soporte text; v_subtipo boolean;
BEGIN
    IF TG_OP='DELETE' THEN v_id:=OLD.id_archivo; ELSE v_id:=NEW.id_archivo; END IF;
    SELECT procedencia_archivo,tipo_soporte INTO v_origen,v_soporte FROM administrativo.archivo_documental WHERE id_archivo=v_id;
    IF NOT FOUND THEN RETURN NULL; END IF;
    SELECT EXISTS(SELECT 1 FROM asistencia.archivo_conversacional WHERE id_archivo=v_id) INTO v_subtipo;
    IF (v_origen='CONVERSACIONAL') IS DISTINCT FROM v_subtipo OR (v_subtipo AND v_soporte<>'DIGITAL') THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Archivo conversacional requiere origen digital y propietario privado';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_archivo_privado_final AFTER INSERT ON administrativo.archivo_documental
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION asistencia.fn_archivo_privado_final();
CREATE CONSTRAINT TRIGGER trg_subtipo_privado_final AFTER INSERT OR DELETE ON asistencia.archivo_conversacional
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION asistencia.fn_archivo_privado_final();
CREATE TRIGGER trg_subtipo_privado_identidad BEFORE UPDATE ON asistencia.archivo_conversacional
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

-- Reutilizar una sola funcion en todos los enlaces documentales institucionales.
-- El discriminador de archivo es inmutable desde M02; no depende de encontrar el subtipo.
CREATE FUNCTION asistencia.fn_no_archivo_privado_institucional() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
DECLARE v_id bigint;
BEGIN
    v_id:=(to_jsonb(NEW)->>TG_ARGV[0])::bigint;
    IF EXISTS(SELECT 1 FROM administrativo.archivo_documental WHERE id_archivo=v_id AND procedencia_archivo='CONVERSACIONAL') THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Archivo privado no puede vincularse a registro institucional; crear nueva identidad por flujo autorizado';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.correspondencia_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.solicitud_estudiantil_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON administrativo.poa
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.seguimiento_actividad_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.registro_docente_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.perfil_profesional_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo_evidencia BEFORE INSERT OR UPDATE OF id_archivo_evidencia ON administrativo.invitacion_profesional
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_evidencia');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.evento_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.solicitud_ambiente_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.antecedente_titulacion_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON administrativo.trabajo_investigacion_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON academico.calendario_universitario
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');
CREATE TRIGGER trg_privado_id_archivo_cronograma BEFORE INSERT OR UPDATE OF id_archivo_cronograma ON academico.version_cronograma
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_cronograma');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON academico.grupo_ofertado
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON academico.cantidad_historica
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');
CREATE TRIGGER trg_privado_id_archivo_capacidad BEFORE INSERT OR UPDATE OF id_archivo_capacidad ON academico.evaluacion_demanda
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_capacidad');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON academico.version_plan_curricular
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON academico.tabla_equivalencias
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON academico.transicion_curricular
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON academico.registro_migracion_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON academico.historial_academico_revisado
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');
CREATE TRIGGER trg_privado_id_archivo_probatorio BEFORE INSERT OR UPDATE OF id_archivo_probatorio ON academico.actuacion_convalidacion
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_probatorio');
CREATE TRIGGER trg_privado_id_archivo BEFORE INSERT OR UPDATE OF id_archivo ON transversal.version_publicacion_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo');
CREATE TRIGGER trg_privado_id_archivo_fuente BEFORE INSERT OR UPDATE OF id_archivo_fuente ON transversal.importacion_institucional
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_no_archivo_privado_institucional('id_archivo_fuente');

-- El procesamiento privado puede habilitar recuperacion dentro del chat autorizado.
-- No conceder acceso general a fragmentos ni incluirlos en indice institucional.
-- Los servicios deben filtrar procedencia y propietario ANTES de recuperar.

ALTER TABLE asistencia.fuente_mensaje
    ADD CONSTRAINT ck_fuente_variante CHECK (
        CASE tipo_fuente
            WHEN 'ARCHIVO' THEN id_archivo IS NOT NULL AND num_nonnulls(id_fragmento_documental,id_mensaje_fuente,referencia_externa,referencia_consulta)=0 AND criterios_consulta IS NULL
            WHEN 'FRAGMENTO' THEN id_fragmento_documental IS NOT NULL AND num_nonnulls(id_archivo,id_mensaje_fuente,referencia_externa,referencia_consulta)=0 AND criterios_consulta IS NULL
            WHEN 'REGISTRO' THEN tipo_recurso IS NOT NULL AND id_recurso IS NOT NULL AND num_nonnulls(id_archivo,id_fragmento_documental,id_mensaje_fuente,referencia_externa,referencia_consulta)=0 AND criterios_consulta IS NULL
            WHEN 'CONSULTA' THEN NULLIF(btrim(referencia_consulta),'') IS NOT NULL AND criterios_consulta IS NOT NULL AND num_nonnulls(id_archivo,id_fragmento_documental,id_mensaje_fuente,referencia_externa)=0
            WHEN 'EXTERNA' THEN NULLIF(btrim(referencia_externa),'') IS NOT NULL AND num_nonnulls(id_archivo,id_fragmento_documental,id_mensaje_fuente,referencia_consulta,tipo_recurso,id_recurso)=0 AND criterios_consulta IS NULL
            WHEN 'MENSAJE' THEN id_mensaje_fuente IS NOT NULL AND num_nonnulls(id_archivo,id_fragmento_documental,referencia_externa,referencia_consulta,tipo_recurso,id_recurso)=0 AND criterios_consulta IS NULL
            ELSE FALSE END),
    ADD CONSTRAINT ck_fuente_contexto_no_vacio CHECK (tipo_recurso IS NULL OR (btrim(tipo_recurso)<>'' AND btrim(id_recurso)<>''));

CREATE FUNCTION asistencia.fn_fuente_contexto() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
DECLARE v_m asistencia.mensaje_conversacion%ROWTYPE; v_arch bigint; v_priv bigint; v_origen text;
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Fuentes requieren READ COMMITTED'; END IF;
    -- Alta de adjunto y retiro de fuente comparten el mismo bloqueo de mensaje.
    IF TG_OP='DELETE' THEN
        PERFORM 1 FROM asistencia.mensaje_conversacion WHERE id_mensaje=OLD.id_mensaje FOR UPDATE;
        RETURN OLD;
    END IF;
    SELECT * INTO STRICT v_m FROM asistencia.mensaje_conversacion WHERE id_mensaje=NEW.id_mensaje FOR UPDATE;
    IF NEW.id_mensaje_fuente IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM asistencia.mensaje_conversacion WHERE id_mensaje=NEW.id_mensaje_fuente AND id_conversacion=v_m.id_conversacion AND numero_mensaje<v_m.numero_mensaje) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Fuente de mensaje ajena o no anterior';
    END IF;
    IF NEW.id_fuente_consulta IS NOT NULL AND (NEW.tipo_fuente='CONSULTA' OR NOT EXISTS (
        SELECT 1 FROM asistencia.fuente_mensaje WHERE id_fuente_mensaje=NEW.id_fuente_consulta AND id_mensaje=NEW.id_mensaje AND tipo_fuente='CONSULTA' AND id_fuente_consulta IS NULL)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Agrupacion de fuente debe apuntar a consulta raiz del mismo mensaje';
    END IF;
    v_arch:=NEW.id_archivo;
    IF NEW.id_fragmento_documental IS NOT NULL THEN
        SELECT p.id_archivo INTO v_arch FROM transversal.fragmento_documental f JOIN transversal.procesamiento_documental p USING(id_procesamiento_documental)
        WHERE f.id_fragmento_documental=NEW.id_fragmento_documental AND p.estado_procesamiento IN ('COMPLETADO','PARCIAL') AND p.fecha_finalizacion IS NOT NULL
          AND p.fecha_habilitacion_recuperacion <= NEW.fecha_consulta_fuente
          AND (p.fecha_deshabilitacion_recuperacion IS NULL OR NEW.fecha_consulta_fuente < p.fecha_deshabilitacion_recuperacion);
        IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Fragmento requiere procesamiento terminado y habilitado al consultar'; END IF;
    END IF;
    IF v_arch IS NOT NULL THEN
        SELECT procedencia_archivo INTO v_origen FROM administrativo.archivo_documental WHERE id_archivo=v_arch;
        IF v_origen='CONVERSACIONAL' THEN
            SELECT id_conversacion INTO v_priv FROM asistencia.archivo_conversacional WHERE id_archivo=v_arch;
            IF v_priv IS DISTINCT FROM v_m.id_conversacion THEN
                RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Fuente privada de otra conversacion';
            END IF;
        ELSIF NEW.tipo_recurso IS NULL THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Fuente documental institucional requiere contexto';
        END IF;
    END IF;
    -- GENERAL no permite fuentes institucionales directas. Dependencias indirectas,
    -- contenido de consultas y autorizacion transitiva se comprueban en el servicio.
    IF v_m.ambito_consulta='GENERAL' AND (NEW.tipo_fuente='REGISTRO' OR NEW.tipo_recurso IS NOT NULL OR (v_arch IS NOT NULL AND v_origen IS DISTINCT FROM 'CONVERSACIONAL')) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Consulta general no admite registros privados institucionales';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_fuente_contexto BEFORE INSERT OR DELETE ON asistencia.fuente_mensaje
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_fuente_contexto();
CREATE TRIGGER trg_fuente_inmutable BEFORE UPDATE ON asistencia.fuente_mensaje
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE FUNCTION asistencia.fn_adjunto_contexto() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
DECLARE v_chat bigint; v_emisor text; v_priv bigint; v_origen text;
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Adjuntos requieren READ COMMITTED'; END IF;
    SELECT id_conversacion,tipo_emisor INTO v_chat,v_emisor FROM asistencia.mensaje_conversacion WHERE id_mensaje=NEW.id_mensaje FOR UPDATE;
    IF v_emisor IS DISTINCT FROM 'USUARIO' THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Adjunto corresponde a mensaje enviado por usuario'; END IF;
    SELECT procedencia_archivo INTO v_origen FROM administrativo.archivo_documental WHERE id_archivo=NEW.id_archivo;
    IF v_origen='CONVERSACIONAL' THEN
        SELECT id_conversacion INTO v_priv FROM asistencia.archivo_conversacional WHERE id_archivo=NEW.id_archivo;
        IF v_priv IS DISTINCT FROM v_chat THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Adjunto privado de otra conversacion'; END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_adjunto_contexto BEFORE INSERT ON asistencia.mensaje_archivo
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_adjunto_contexto();
CREATE TRIGGER trg_adjunto_inmutable BEFORE UPDATE ON asistencia.mensaje_archivo
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();
CREATE FUNCTION asistencia.fn_adjunto_fuente_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
DECLARE v_m bigint;
BEGIN
    IF TG_OP='DELETE' THEN v_m:=OLD.id_mensaje; ELSE v_m:=NEW.id_mensaje; END IF;
    IF EXISTS(SELECT 1 FROM asistencia.mensaje_archivo ma JOIN administrativo.archivo_documental a USING(id_archivo)
        WHERE ma.id_mensaje=v_m AND a.procedencia_archivo<>'CONVERSACIONAL' AND NOT EXISTS (
            SELECT 1 FROM asistencia.fuente_mensaje f WHERE f.id_mensaje=ma.id_mensaje AND f.tipo_fuente='ARCHIVO' AND f.id_archivo=ma.id_archivo AND f.tipo_recurso IS NOT NULL)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Adjunto institucional requiere fuente contextual en el mismo mensaje';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_adjunto_fuente_final AFTER INSERT ON asistencia.mensaje_archivo
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION asistencia.fn_adjunto_fuente_final();
CREATE CONSTRAINT TRIGGER trg_fuente_adjunto_final AFTER DELETE ON asistencia.fuente_mensaje
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION asistencia.fn_adjunto_fuente_final();

-- Propuestas: sin estado persistente de autorizacion pendiente para ejecutar mas tarde.
ALTER TABLE asistencia.version_propuesta_operacion
    ADD CONSTRAINT ck_propuesta_estado CHECK (estado_version IN ('PREPARADA','SUSTITUIDA','CANCELADA','EXPIRADA','INVALIDADA','EJECUTADA','FALLIDA')),
    ADD CONSTRAINT ck_propuesta_objetivo CHECK (id_recurso_objetivo IS NULL OR (tipo_recurso_objetivo IS NOT NULL AND btrim(id_recurso_objetivo)<>'')),
    ADD CONSTRAINT ck_propuesta_parametros CHECK (jsonb_typeof(datos_propuestos)='object' AND jsonb_typeof(contexto_verificacion)='object' AND btrim(codigo_operacion)<>'' AND btrim(referencia_version_esquema)<>'' AND btrim(efecto_previsto)<>''),
    ADD CONSTRAINT ck_propuesta_confirmacion CHECK ((estado_version IN ('EJECUTADA','FALLIDA'))=(fecha_confirmacion IS NOT NULL) AND (fecha_confirmacion IS NULL)=(id_correlacion_ejecucion IS NULL) AND (fecha_confirmacion IS NULL)=(fecha_resultado IS NULL) AND (fecha_confirmacion IS NULL OR fecha_confirmacion<fecha_expiracion)),
    ADD CONSTRAINT ck_propuesta_resultado CHECK ((estado_version='EJECUTADA' AND tipo_recurso_resultado IS NOT NULL AND NULLIF(btrim(tipo_recurso_resultado),'') IS NOT NULL AND NULLIF(btrim(id_recurso_resultado),'') IS NOT NULL) OR (estado_version<>'EJECUTADA' AND tipo_recurso_resultado IS NULL AND id_recurso_resultado IS NULL)),
    ADD CONSTRAINT ck_propuesta_fallo CHECK (estado_version<>'FALLIDA' OR NULLIF(btrim(detalle_resultado),'') IS NOT NULL);
CREATE UNIQUE INDEX ux_propuesta_preparada ON asistencia.version_propuesta_operacion(id_propuesta_operacion) WHERE estado_version='PREPARADA';
CREATE UNIQUE INDEX ux_propuesta_ejecutada ON asistencia.version_propuesta_operacion(id_propuesta_operacion) WHERE estado_version='EJECUTADA';

CREATE FUNCTION asistencia.fn_propuesta_propietario() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
BEGIN
    IF TG_OP='UPDATE' THEN
        -- Desvinculacion por retencion se definira con politica y evidencia; no habilitada aqui.
        IF NEW IS DISTINCT FROM OLD THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Propietario y origen de propuesta protegidos'; END IF;
        RETURN NEW;
    END IF;
    IF NOT EXISTS(SELECT 1 FROM asistencia.mensaje_conversacion m JOIN asistencia.conversacion c USING(id_conversacion)
        WHERE m.id_mensaje=NEW.id_mensaje_origen AND m.tipo_emisor='USUARIO' AND c.id_cuenta=NEW.id_cuenta_propietaria AND m.fecha_mensaje<=NEW.fecha_creacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Propuesta requiere instruccion del propietario';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_propuesta_propietario BEFORE INSERT OR UPDATE ON asistencia.propuesta_operacion
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_propuesta_propietario();

CREATE FUNCTION asistencia.fn_version_propuesta() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
DECLARE v_p asistencia.propuesta_operacion%ROWTYPE; v_n integer;
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Propuesta requiere READ COMMITTED'; END IF;
    SELECT * INTO STRICT v_p FROM asistencia.propuesta_operacion WHERE id_propuesta_operacion=NEW.id_propuesta_operacion FOR UPDATE;
    IF TG_OP='INSERT' THEN
        SELECT max(numero_version) INTO v_n FROM asistencia.version_propuesta_operacion WHERE id_propuesta_operacion=NEW.id_propuesta_operacion;
        IF NEW.estado_version<>'PREPARADA' OR NEW.numero_version<>coalesce(v_n,0)+1 OR NEW.fecha_preparacion<v_p.fecha_creacion OR EXISTS(SELECT 1 FROM asistencia.version_propuesta_operacion WHERE id_propuesta_operacion=NEW.id_propuesta_operacion AND estado_version='EJECUTADA') THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Nueva version no valida o propuesta ya ejecutada';
        END IF;
        IF NOT EXISTS(SELECT 1 FROM asistencia.mensaje_conversacion m JOIN asistencia.conversacion c USING(id_conversacion)
            WHERE m.id_mensaje=NEW.id_mensaje_preparacion AND c.id_cuenta=v_p.id_cuenta_propietaria AND m.tipo_emisor='ASISTENTE' AND m.fecha_mensaje<=NEW.fecha_preparacion) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Preparacion debe pertenecer al propietario de la propuesta';
        END IF;
    ELSE
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
        IF OLD.estado_version<>'PREPARADA' OR NEW.estado_version='PREPARADA' OR
           (to_jsonb(NEW)-ARRAY['estado_version','fecha_confirmacion','fecha_resultado','detalle_resultado','tipo_recurso_resultado','id_recurso_resultado','id_correlacion_ejecucion']) IS DISTINCT FROM
           (to_jsonb(OLD)-ARRAY['estado_version','fecha_confirmacion','fecha_resultado','detalle_resultado','tipo_recurso_resultado','id_recurso_resultado','id_correlacion_ejecucion']) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Version presentada inmutable o transicion no permitida';
        END IF;
        IF NEW.estado_version='EJECUTADA' THEN
            PERFORM 1 FROM seguridad.cuenta_personal WHERE id_cuenta=v_p.id_cuenta_propietaria FOR SHARE;
        END IF;
        IF NEW.estado_version='EJECUTADA' AND (clock_timestamp()>=NEW.fecha_expiracion OR NEW.fecha_confirmacion>clock_timestamp() OR NEW.fecha_resultado>clock_timestamp() OR NOT EXISTS(SELECT 1 FROM seguridad.cuenta_personal WHERE id_cuenta=v_p.id_cuenta_propietaria AND estado_cuenta='ACTIVA')) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Version expirada, fecha futura o propietario inactivo';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_version_propuesta BEFORE INSERT OR UPDATE ON asistencia.version_propuesta_operacion
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_version_propuesta();
CREATE TRIGGER trg_version_propuesta_no_borrar BEFORE DELETE ON asistencia.version_propuesta_operacion
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();
CREATE FUNCTION asistencia.fn_propuesta_auditoria_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
BEGIN
    IF EXISTS(SELECT 1 FROM asistencia.version_propuesta_operacion v JOIN asistencia.propuesta_operacion p USING(id_propuesta_operacion)
        WHERE v.id_version_propuesta=NEW.id_version_propuesta AND v.estado_version='EJECUTADA' AND NOT EXISTS (
            SELECT 1 FROM seguridad.auditoria a WHERE a.id_correlacion=v.id_correlacion_ejecucion AND a.id_cuenta_actor=p.id_cuenta_propietaria AND a.resultado='EXITO' AND a.tipo_recurso=v.tipo_recurso_resultado AND a.id_recurso=v.id_recurso_resultado AND a.fecha_hora>=v.fecha_confirmacion)) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Ejecucion requiere auditoria correlacionada del titular y resultado';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_propuesta_auditoria_final AFTER UPDATE ON asistencia.version_propuesta_operacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION asistencia.fn_propuesta_auditoria_final();
-- Una propuesta sin version no representa una propuesta presentada. Validacion final.
CREATE FUNCTION asistencia.fn_propuesta_version_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
BEGIN
    IF EXISTS(SELECT 1 FROM asistencia.propuesta_operacion WHERE id_propuesta_operacion=NEW.id_propuesta_operacion) AND NOT EXISTS(SELECT 1 FROM asistencia.version_propuesta_operacion WHERE id_propuesta_operacion=NEW.id_propuesta_operacion) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Propuesta requiere al menos una version';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_propuesta_version_final AFTER INSERT ON asistencia.propuesta_operacion
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION asistencia.fn_propuesta_version_final();

-- Recordatorios: ancla en Bolivia, revision explicita, sin cron arbitrario.
ALTER TABLE asistencia.recordatorio
    ADD CONSTRAINT ck_recordatorio_alcance CHECK ((tipo_alcance='INDIVIDUAL' AND NULLIF(btrim(id_recurso),'') IS NOT NULL) OR (tipo_alcance='COLECTIVO' AND id_recurso IS NULL)),
    ADD CONSTRAINT ck_recordatorio_recurrencia CHECK ((tipo_recurrencia='UNICA' AND fecha_fin_recurrencia IS NULL) OR tipo_recurrencia='SEMANAL'),
    ADD CONSTRAINT ck_recordatorio_programacion CHECK (fecha_programada>=fecha_confirmacion),
    ADD CONSTRAINT ck_recordatorio_regla CHECK (btrim(tipo_condicion)<>'' AND btrim(tipo_recurso)<>'' AND btrim(referencia_version_regla)<>'' AND btrim(canal_complementario)<>'' AND (parametros_condicion IS NULL OR jsonb_typeof(parametros_condicion)='object'));
CREATE FUNCTION asistencia.fn_recordatorio_revision() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Recordatorio requiere READ COMMITTED'; END IF;
    IF TG_OP='INSERT' THEN
        IF NEW.numero_revision<>1 OR NEW.fecha_desactivacion IS NOT NULL THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Recordatorio nuevo inicia con revision 1 y activo'; END IF;
    ELSE
        IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF;
        IF (NEW.id_recordatorio,NEW.id_cuenta_propietaria) IS DISTINCT FROM (OLD.id_recordatorio,OLD.id_cuenta_propietaria) OR OLD.fecha_desactivacion IS NOT NULL OR NEW.numero_revision<>OLD.numero_revision+1 THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Propietario fijo; revision siguiente obligatoria; recordatorio desactivado no se reactiva';
        END IF;
        IF NEW.fecha_desactivacion IS NOT NULL THEN
            IF (to_jsonb(NEW)-ARRAY['numero_revision','fecha_desactivacion']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['numero_revision','fecha_desactivacion']) THEN
                RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Desactivar no modifica programacion confirmada';
            END IF;
        ELSIF NEW.fecha_confirmacion<=OLD.fecha_confirmacion THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Revision requiere nueva confirmacion';
        END IF;
    END IF;
    IF NEW.fecha_confirmacion>clock_timestamp() OR NEW.fecha_desactivacion>clock_timestamp() THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Confirmacion o desactivacion futura'; END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_recordatorio_revision BEFORE INSERT OR UPDATE ON asistencia.recordatorio
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_recordatorio_revision();
CREATE TRIGGER trg_recordatorio_no_borrar BEFORE DELETE ON asistencia.recordatorio
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

-- Resultado logico distinto de decision general de aviso y de entrega por destinatario.
ALTER TABLE asistencia.evaluacion_proactiva
    ADD CONSTRAINT ck_evaluacion_origen CHECK (origen_evaluacion IN ('RECORDATORIO','EVENTO','PERIODICA')),
    ADD CONSTRAINT ck_evaluacion_recordatorio CHECK ((origen_evaluacion='RECORDATORIO' AND id_recordatorio IS NOT NULL AND revision_recordatorio IS NOT NULL AND fecha_ocurrencia_programada IS NOT NULL) OR (origen_evaluacion<>'RECORDATORIO' AND id_recordatorio IS NULL AND revision_recordatorio IS NULL AND (origen_evaluacion<>'PERIODICA' OR fecha_ocurrencia_programada IS NOT NULL))),
    ADD CONSTRAINT ck_evaluacion_alcance CHECK ((tipo_alcance='INDIVIDUAL' AND NULLIF(btrim(id_recurso),'') IS NOT NULL) OR (tipo_alcance='COLECTIVO' AND id_recurso IS NULL)),
    ADD CONSTRAINT ck_evaluacion_resultado CHECK (resultado_evaluacion IN ('VERDADERO','FALSO','NO_VERIFICABLE','ERROR')),
    ADD CONSTRAINT ck_evaluacion_decision CHECK (resultado_decision_aviso IN ('GENERAR','NO_GENERAR','SUPRIMIR') AND (resultado_decision_aviso<>'GENERAR' OR resultado_evaluacion='VERDADERO')),
    ADD CONSTRAINT ck_evaluacion_fundamento CHECK (btrim(referencia_ocurrencia)<>'' AND btrim(fundamento_evaluacion)<>'' AND btrim(tipo_condicion)<>'' AND btrim(tipo_recurso)<>'' AND btrim(referencia_version_regla)<>'' AND (parametros_evaluados IS NULL OR jsonb_typeof(parametros_evaluados)='object')),
    ADD CONSTRAINT ck_evaluacion_fecha CHECK (fecha_ocurrencia_programada IS NULL OR fecha_evaluacion>=fecha_ocurrencia_programada);
-- Una evaluacion fallida/no concluyente no consume la posibilidad de un aviso posterior.
CREATE UNIQUE INDEX ux_evaluacion_aviso_ocurrencia ON asistencia.evaluacion_proactiva(id_recordatorio,fecha_ocurrencia_programada)
    WHERE id_recordatorio IS NOT NULL AND resultado_decision_aviso='GENERAR';
CREATE INDEX ix_recordatorio_propietario ON asistencia.recordatorio(id_cuenta_propietaria,fecha_confirmacion);
CREATE INDEX ix_recordatorio_programado ON asistencia.recordatorio(fecha_programada) WHERE fecha_desactivacion IS NULL;
CREATE INDEX ix_propuesta_propietaria ON asistencia.propuesta_operacion(id_cuenta_propietaria,fecha_creacion);
CREATE INDEX ix_fuente_mensaje ON asistencia.fuente_mensaje(id_mensaje);
CREATE INDEX ix_archivo_conversacion ON asistencia.archivo_conversacional(id_conversacion);
-- La UQ mensaje/conversacion/numero ya soporta recuperar mensajes por chat.

CREATE FUNCTION asistencia.fn_evaluacion_vigente() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
DECLARE v_r asistencia.recordatorio%ROWTYPE; v_dias integer;
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Evaluacion requiere READ COMMITTED'; END IF;
    IF NEW.fecha_evaluacion>clock_timestamp() THEN RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Evaluacion futura'; END IF;
    IF NEW.id_recordatorio IS NOT NULL THEN
        SELECT * INTO STRICT v_r FROM asistencia.recordatorio WHERE id_recordatorio=NEW.id_recordatorio FOR UPDATE;
        IF v_r.fecha_desactivacion IS NOT NULL OR NEW.revision_recordatorio IS DISTINCT FROM v_r.numero_revision OR
           (NEW.tipo_condicion,NEW.referencia_version_regla,NEW.tipo_alcance,NEW.tipo_recurso,NEW.id_recurso) IS DISTINCT FROM
           (v_r.tipo_condicion,v_r.referencia_version_regla,v_r.tipo_alcance,v_r.tipo_recurso,v_r.id_recurso) OR
           NEW.fecha_evaluacion<v_r.fecha_confirmacion OR NEW.fecha_ocurrencia_programada<v_r.fecha_programada OR
           (v_r.fecha_fin_recurrencia IS NOT NULL AND NEW.fecha_ocurrencia_programada>v_r.fecha_fin_recurrencia) THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Recordatorio obsoleto, desactivado o contexto incompatible';
        END IF;
        IF v_r.tipo_recurrencia='UNICA' AND NEW.fecha_ocurrencia_programada IS DISTINCT FROM v_r.fecha_programada THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Ocurrencia unica no coincide con ancla';
        ELSIF v_r.tipo_recurrencia='SEMANAL' THEN
            v_dias:=(NEW.fecha_ocurrencia_programada AT TIME ZONE 'America/La_Paz')::date-(v_r.fecha_programada AT TIME ZONE 'America/La_Paz')::date;
            IF v_dias<0 OR mod(v_dias,7)<>0 OR (NEW.fecha_ocurrencia_programada AT TIME ZONE 'America/La_Paz')::time IS DISTINCT FROM (v_r.fecha_programada AT TIME ZONE 'America/La_Paz')::time THEN
                RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Ocurrencia semanal no coincide con ancla local';
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_evaluacion_vigente BEFORE INSERT ON asistencia.evaluacion_proactiva
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_evaluacion_vigente();
CREATE TRIGGER trg_evaluacion_inmutable BEFORE UPDATE OR DELETE ON asistencia.evaluacion_proactiva
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE FUNCTION asistencia.fn_recurso_evaluado() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
BEGIN
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Evidencia proactiva requiere READ COMMITTED'; END IF;
    PERFORM 1 FROM asistencia.evaluacion_proactiva WHERE id_evaluacion_proactiva=NEW.id_evaluacion_proactiva FOR UPDATE;
    IF NOT EXISTS(SELECT 1 FROM asistencia.evaluacion_proactiva WHERE id_evaluacion_proactiva=NEW.id_evaluacion_proactiva AND tipo_alcance='COLECTIVO' AND resultado_evaluacion IN ('VERDADERO','FALSO')) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Detalle solo para evaluacion colectiva verificable';
    END IF;
    IF EXISTS(SELECT 1 FROM transversal.aviso_pendiente WHERE referencia_acontecimiento='EVALUACION_PROACTIVA:'||NEW.id_evaluacion_proactiva::text) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Registrar evidencia antes de generar obligaciones';
    END IF;
    RETURN NEW;
END;
$$;
ALTER TABLE asistencia.recurso_evaluacion_proactiva ADD CONSTRAINT ck_recurso_evaluado_id CHECK (btrim(id_recurso)<>'');
CREATE TRIGGER trg_recurso_evaluado BEFORE INSERT ON asistencia.recurso_evaluacion_proactiva
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_recurso_evaluado();
CREATE TRIGGER trg_recurso_evaluado_inmutable BEFORE UPDATE OR DELETE ON asistencia.recurso_evaluacion_proactiva
    FOR EACH ROW EXECUTE FUNCTION administrativo.fn_conservar_registro();

CREATE FUNCTION asistencia.fn_aviso_proactivo_contexto() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
DECLARE v_e asistencia.evaluacion_proactiva%ROWTYPE; v_r asistencia.recordatorio%ROWTYPE;
BEGIN
    IF NEW.referencia_acontecimiento NOT LIKE 'EVALUACION_PROACTIVA:%' THEN RETURN NEW; END IF;
    IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION USING ERRCODE='0A000', MESSAGE='Aviso proactivo requiere READ COMMITTED'; END IF;
    -- trg_aviso_integridad anterior valida formato, rango y existencia.
    SELECT * INTO STRICT v_e FROM asistencia.evaluacion_proactiva WHERE id_evaluacion_proactiva=split_part(NEW.referencia_acontecimiento,':',2)::bigint;
    IF v_e.resultado_decision_aviso<>'GENERAR' OR NEW.fecha_creacion<v_e.fecha_evaluacion THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Evaluacion no habilita aviso o fecha incoherente';
    END IF;
    IF v_e.id_recordatorio IS NOT NULL THEN
        SELECT * INTO STRICT v_r FROM asistencia.recordatorio WHERE id_recordatorio=v_e.id_recordatorio FOR UPDATE;
        IF v_r.numero_revision<>v_e.revision_recordatorio OR v_r.fecha_desactivacion IS NOT NULL OR NEW.id_cuenta_destinataria<>v_r.id_cuenta_destinataria OR NEW.canal_complementario<>v_r.canal_complementario THEN
            RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Destinatario, canal o revision de aviso no corresponde';
        END IF;
    END IF;
    -- Orden: recordatorio (si existe), evaluacion. El detalle toma el mismo cerrojo de evaluacion.
    PERFORM 1 FROM asistencia.evaluacion_proactiva WHERE id_evaluacion_proactiva=v_e.id_evaluacion_proactiva FOR UPDATE;
    IF v_e.id_recordatorio IS NOT NULL AND EXISTS (SELECT 1 FROM transversal.aviso_pendiente WHERE referencia_acontecimiento=NEW.referencia_acontecimiento) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Ocurrencia personal ya tiene una obligacion de aviso';
    END IF;
    RETURN NEW;
END;
$$;
-- Orden alfabetico posterior a trg_aviso_integridad.
CREATE TRIGGER trg_aviso_proactivo_contexto BEFORE INSERT ON transversal.aviso_pendiente
    FOR EACH ROW EXECUTE FUNCTION asistencia.fn_aviso_proactivo_contexto();
CREATE FUNCTION asistencia.fn_evaluacion_aviso_final() RETURNS trigger
LANGUAGE plpgsql VOLATILE SET search_path=pg_catalog AS $$
BEGIN
    IF NEW.resultado_decision_aviso='GENERAR' AND NOT EXISTS(SELECT 1 FROM transversal.aviso_pendiente WHERE referencia_acontecimiento='EVALUACION_PROACTIVA:'||NEW.id_evaluacion_proactiva::text) THEN
        RAISE EXCEPTION USING ERRCODE='23514', MESSAGE='Evaluacion y obligacion de aviso deben confirmarse juntas';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_evaluacion_aviso_final AFTER INSERT ON asistencia.evaluacion_proactiva
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION asistencia.fn_evaluacion_aviso_final();
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA asistencia FROM PUBLIC;
-- Pendientes de integracion:
-- * RF23/25: autorizar cada chat, titulo, fuente y dependencia transitiva antes de leer,
--   recuperar, sintetizar o reusar; clasificar alcance GENERAL y evitar contexto privado.
--   Revisar voz antes de enviar; no registrar parciales. Control de carga y almacenamiento,
--   formato real Word/Excel/PDF, uso de extracciones privadas separado de las institucionales.
-- * SA19/20: guardar adjuntos y todas las dependencias efectivas junto al mensaje; no
--   agregar evidencia retrospectiva; contrato de fuentes, criterios, claves canonicas y retencion.
-- * SA21: propuesta y propietario independiente; desvinculacion de mensajes solo mediante
--   politica de retencion autorizada con evidencia preservada (no habilitada en este candidato).
-- * SA22: catalogo de operaciones/versiones, esquema JSONB, idempotencia y control de permisos,
--   sesion, confirmacion humana y revision vigente al ejecutar. Bloquear propuesta primero;
--   servicio escribe negocio + resultado + auditoria en misma transaccion. No SQL libre.
--   Para fallos, rollback del negocio y evidencia posterior independiente. No reintento incierto.
-- * SA23/24: catalogo de condiciones/versiones, identidad canonica de ocurrencias automaticas,
--   deduplicacion por cambio relevante, revalidar destinatarios, frecuencia y datos. Desactivar
--   invalida tareas futuras; worker debe revalidar tambien avisos pendientes antes de entregar.
--   El detalle 93 se crea junto a evaluacion; sin GRANT de insercion tardia; revisar frontera
--   de servicios y evidencia en integracion. FALSO no equivale a NO_VERIFICABLE ni ERROR.
-- * RF30: guias versionadas de interfaz, sin tablas LMS; fecha_bienvenida_atendida existente;
--   modo practica no persiste negocio; permisos vigentes y guias predefinidas en backend/frontend.
-- * No LOGIN ni privilegios DML; no probado en motor; retencion y codigos fisicos por cerrar.


-- 12F - Integracion v0.7: privilegios conservadores; no habilitar backend todavia.
REVOKE ALL ON ALL TABLES IN SCHEMA seguridad, administrativo, academico, transversal, asistencia FROM PUBLIC, di_aplicacion;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA seguridad, administrativo, academico, transversal, asistencia FROM PUBLIC, di_aplicacion;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA seguridad, administrativo, academico, transversal, asistencia FROM PUBLIC, di_aplicacion;
REVOKE ALL ON SCHEMA seguridad, administrativo, academico, transversal, asistencia FROM PUBLIC, di_aplicacion;
-- di_aplicacion tiene CONNECT, pero no LOGIN, USAGE, DML ni lectura de vistas.
-- No se concede rol propietario al backend. Roles de migracion requieren SET ROLE explicito.
-- Backend debe comprobar identidad/sesion/permisos y no ofrecer SQL directo. Triggers son invocadores.
-- Aplicacion futura: revisar DML, SELECT/locks requeridos por triggers, retencion y cierre de hijos,
-- antes de conceder permisos. No otorgar TRUNCATE, TRIGGER ni CREATE a di_aplicacion.
-- Prueba aislada: los roles y la base del instalador de pruebas son distintos a los definitivos.

-- 13 - Validacion estructural previa a COMMIT. Si falla, psql aborta y revierte el bloque.
DO $$
DECLARE
    v_tablas integer;
    v_columnas integer;
    v_pk integer;
    v_fk integer;
BEGIN
    IF current_database() <> 'direccion_informatica' THEN
        RAISE EXCEPTION 'Base incorrecta';
    END IF;
    SELECT count(*) INTO v_tablas FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('seguridad','administrativo','academico','transversal','asistencia') AND c.relkind = 'r';
    SELECT count(*) INTO v_columnas FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('seguridad','administrativo','academico','transversal','asistencia') AND c.relkind = 'r' AND a.attnum > 0 AND NOT a.attisdropped;
    SELECT count(*) FILTER (WHERE k.contype = 'p'), count(*) FILTER (WHERE k.contype = 'f') INTO v_pk, v_fk
    FROM pg_constraint k JOIN pg_class c ON c.oid = k.conrelid JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('seguridad','administrativo','academico','transversal','asistencia');
    IF (v_tablas, v_columnas, v_pk, v_fk) <> (97,643,97,169) THEN
        RAISE EXCEPTION 'Estructura inesperada: tablas %, columnas %, PK %, FK %', v_tablas, v_columnas, v_pk, v_fk;
    END IF;
    IF (SELECT count(*) FROM seguridad.rol WHERE tipo_rol = 'PREDEFINIDO') <> 3 THEN
        RAISE EXCEPTION 'Catalogo de roles predefinidos incompleto';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_namespace WHERE nspname IN ('seguridad','administrativo','academico','transversal','asistencia')
        AND (has_schema_privilege('di_aplicacion',oid,'USAGE') OR has_schema_privilege('di_aplicacion',oid,'CREATE'))) OR
       EXISTS (SELECT 1 FROM pg_roles WHERE rolname='di_aplicacion' AND (rolsuper OR rolcreaterole OR rolcreatedb OR rolcanlogin OR rolbypassrls)) OR
       pg_has_role('di_aplicacion','di_propietario','MEMBER') THEN
        RAISE EXCEPTION 'Rol de aplicacion no debe tener privilegios operativos en candidato';
    END IF;
    RAISE NOTICE 'Estructura: % tablas, % columnas, % PK, % FK', v_tablas, v_columnas, v_pk, v_fk;
END;
$$;
RESET ROLE;
COMMIT;
\echo 'Fin del candidato v0.7. NO habilitar uso operativo sin cerrar las reglas pendientes.'


-- ANEXO: pendientes documentados del modelo v0.6.2 (NO implementados integralmente).
-- P-01 Catálogos y dependencias semánticas: Validar operaciones, tipo/alcance, gestión de referencia, identificación oficial de periodos y tipo de publicación; D-30.4 resuelve necesidad de decisión; comprobar restantes DF antes de afirmar 3FN.
-- P-02 Identidades: Verificar estabilidad, unicidad y no reutilización de registros, formato CI y reconciliación; no fusionar por nombre ni crear registros ficticios.
-- P-03 Excepciones históricas: Resolver mínimos de antecedentes incompletos; mantener fuente y revisión, no inventar nombres, fechas o responsables.
-- P-04 Cronogramas: D-30.2 aprobada; precedencia propuesta: última confirmación aplicable a modalidad, sin empate y sin simultaneidad incompatible; conservar historia. No asumir programación futura.
-- P-05 DF condicionadas: Transición y planes; mensaje y propietario. Conservación independiente y coherencia cuando FK presente. Excepción documentada, no BCNF incondicional.
-- P-06 Vector INTEGER[]: Valor analítico compuesto, no relación de grupos; justificar excepción a 1FN estricta en RBD-09, tamaño máximo y validación.
-- P-07 JSONB: Contratos versionados, datos mínimos, sin claves de negocio ocultas, sin secretos; validar estructuras y límites.
-- P-08 Referencias heterogéneas: Espacios de nombres, claves canónicas, existencia verificable, conservación, resolución, autorización contextual y evidencia suficiente.
-- P-09 Seguridad y sesiones: v0.2 refuerza unicidad cruzada, titularidad, revocacion persistente y roles. Pendientes: autenticacion humana, verificacion correo, bootstrap restringido del primer titular, recuperacion extraordinaria autorizada, tipos y TTL de tokens, revocacion credenciales renovables, autorizacion por sesion, pestanas, push y pruebas concurrentes.
-- P-10 Documentos y recuperación: Aislamiento privado/institucional, retención, índice léxico/semántico, proveedor y revocación transitiva.
-- P-11 Notificaciones: Matriz de destinatarios, canal, recurrencia, ocurrencias vencidas, reintentos, recuperación durable y supresión.
-- P-12 Publicación e importación: Campos publicables, autorización exacta, esquemas por importador y atomicidad según dominio; conservación de resultados.
-- P-13 Pruebas físicas: DDL solo después de aprobación, concurrencia, seguridad, restauración datos+archivos, rendimiento y 84 escenarios conceptuales (no ejecutados).
-- P-14 Trazabilidad: Actualizar capítulos 4/5 para formalizar ampliaciones aprobadas; actualizar bitácora v0.6, conservar v0.5. No sustituir reglas institucionales por decisiones técnicas.
