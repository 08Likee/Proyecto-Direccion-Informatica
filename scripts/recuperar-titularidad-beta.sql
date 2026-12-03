-- Comando administrativo. Ejecutar mediante psql -X -W -v ON_ERROR_STOP=1 -f.
-- Solo después de validar la autorización institucional y conservar su evidencia.
\set ON_ERROR_STOP on
\encoding UTF8
\prompt 'ID de la cuenta entrante (activa y verificada): ' destino
SELECT * FROM seguridad.beta_recuperacion_vista(:'destino'::bigint) \gset vista_
\echo 'Titular saliente:' :vista_saliente
\echo 'Titular entrante:' :vista_entrante
\echo 'Correo verificado:' :vista_correo
\echo 'Asignación vigente:' :vista_asignacion
\echo 'Solicitudes ordinarias pendientes que serán canceladas:' :vista_pendientes
\echo 'Verifique la autorización institucional fuera del sistema. Ambas sesiones y tokens serán revocados.'
\prompt 'Referencia resoluble del documento de autorización (sin secretos): ' autorizacion
\prompt 'Motivo extraordinario: ' motivo
\prompt 'Escriba EJECUTAR RECUPERACION para confirmar: ' confirmacion
SELECT (:'confirmacion' = 'EJECUTAR RECUPERACION') AS confirmado \gset
\if :confirmado
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT seguridad.beta_recuperar_titularidad(:'vista_asignacion'::bigint,:'destino'::bigint,:'vista_correo',:'motivo',:'autorizacion',:'confirmacion') AS transferencia;
COMMIT;
\echo 'Recuperación confirmada. El nuevo titular debe iniciar sesión con su cuenta propia.'
\else
\echo 'Cancelado sin modificar las asignaciones.'
\endif
