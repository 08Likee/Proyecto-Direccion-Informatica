# Ciclo 2 · Avance 01 — Antecedentes curriculares docentes (CU-13, procesos 1–3)

Fuente funcional: GRUPO #6 - FINAL TG1.docx, capítulo 5, detalle CU-13; RF-13, RF-05, RF-19, RF-25, RF-04; RN-13 y RNF-01, 02, 14 y 16. Referencia de datos: bitácora BD §16.4 y §62.1.6–7; SQL v0.7 tablas 26, 28, 97 y relaciones 29–30.

- Alta: datos básicos, contacto válido (al menos uno), especialidad opcional confirmada, fecha inicial, respaldo digital o referencia física si existe. Se revisan coincidencias por identificación, contacto y nombre; no se fusiona automáticamente. Si una identidad verificada ya existe sin perfil, se vincula por confirmación explícita conservando los datos de identidad; no se duplica el perfil. Se registra auditoría. El alta digital valida el original antes de escribir y vincula los metadatos dentro de una transacción.
- Consulta: filtros paginados por datos registrados, especialidad y estado. El permiso del perfil no concede acceso a CV. Descarga contextual, comprobación de tamaño, firma y SHA-256. No se muestran rutas de almacenamiento ni se infieren competencias.
- Rectificación y archivo: comparación de instantánea previa, motivo, revisión de coincidencias y auditoría de datos anteriores y posteriores. El archivo conserva perfil y respaldos; no hay eliminación ni rechazo. Nuevos CV reciben versión correlativa; originales previos se conservan.
- Proceso 4: pendiente de integrar con CU-11/12. La FK de invitación exige una necesidad de cobertura y una versión concreta de CV vinculada. No se crean coberturas ficticias, no se envían invitaciones y no se contrata. Recomendaciones mediante CU-31 quedan para su avance.

Decisiones técnicas: VIGENTE/ARCHIVADO y CV/CARTA/RESPALDO son códigos técnicos iniciales; no alteran el modelo relacional. Se conserva el esquema v0.7, la infraestructura de almacenamiento y la autorización transaccional de C1. Se asignan inicialmente los cuatro permisos CU13 al Director; el Director podrá configurar otros roles sin cambiar reglas institucionales. La vista de auditoría expone metadatos, no datos personales del profesional ni documentos. Se reutilizan los límites de 50 MB y formatos PDF/PNG/JPEG. No se incorpora análisis antimalware, OCR o IA; una referencia física es una declaración humana verificable, no una verificación externa automática. El alta admite un respaldo inicial y permite incorporar los adicionales después. Se conserva la limitación conocida de archivos sin referencia si falla la transacción después de almacenar el binario; el inventario de C1 los detecta.

## Verificación local (Windows, desde la raíz)

Detener backend y trabajadores. Aplicar el patch tras `git apply --check`. Ejecutar `npm test`, `npm run typecheck`, `npm run build`. Migración 027: exclusivamente para 127.0.0.1:5433, base direccion_informatica_pruebas y propietario de aceptación. No reejecutar SQL integrado ni modificar el 5432. El cluster 5433 debe estar activo; si está detenido, usar el lanzador beta:start y detener solo el backend con Ctrl+C. Recomendada copia PostgreSQL de aceptación antes de migrar.

```powershell
& 'C:\Program Files\PostgreSQL\16\bin\psql.exe' -X -h 127.0.0.1 -p 5433 -U postgres -W -d direccion_informatica_pruebas -v ON_ERROR_STOP=1 -f database/migrations/027_perfiles_profesionales_beta.sql
```

La migración crea catálogo de funcionalidad, permisos mínimos y amplía la vista de auditoría sin ALTER TABLE ni nuevas tablas. Si ya fue aplicada, aborta antes de cambiar datos. Requiere aprobación antes de ejecución; la aplicación local corresponde al responsable.

```powershell
npm run beta:profiles
```

Con backend detenido, el lanzador valida la instancia y configuración, solicita credenciales técnicas y Director, y exige confirmación `PROBAR-5433`. Genera un perfil ficticio, dos CV digitales y una referencia física, y archiva el perfil preservando el historial. No repetir indiscriminadamente. No se envían correos ni push. Resultado esperado `PERFILES C2 A01 OK`. En caso de error, conservar los registros ficticios y enviar el resultado sin contraseñas; no recargar B24.

Después, `npm run beta:start` y en otra terminal `npm run dev:frontend`. Acceder a Antecedentes curriculares docentes con la cuenta del Director o rol autorizado. La aceptación visual general se mantiene agrupada al cierre de ciclo.

## Evidencia y estado

Las pruebas de código de este avance verifican validaciones, permisos, coincidencias, estados, flujo de alta con original, rectificación, archivo, descargas contextuales, auditoría y protecciones de migración. Los mocks no prueban rollback real ni restricciones PostgreSQL. La prueba de integración `beta:profiles` está preparada para ejecución en la instancia local. No se declara CU-13 completo hasta incorporar el proceso 4 y comprobar su integración.

## Corrección A01 — SQLSTATE 42P08

La primera ejecución local de `beta:profiles` confirmó la migración 027 y el arranque de PK03, pero el alta digital devolvió HTTP 503 por inferencia incompatible de `$3` (text y varchar) en la asociación de perfil y archivo. Se explicita `varchar` en ambas apariciones del parámetro, sin cambiar el modelo físico ni la política de versiones. La prueba de repositorio comprueba la sentencia y sus parámetros para CV, CARTA y RESPALDO; no sustituye la integración PostgreSQL. La transacción fallida debe revertir sus filas; el binario escrito antes del error puede quedar sin referencia. Ejecutar `npm run beta:inventory` con backend detenido para diagnosticar, sin borrar archivos, y repetir una sola vez `npm run beta:profiles` tras aplicar la corrección. No repetir la migración ni la carga B24. El resultado de la nueva integración permanece pendiente de evidencia local.
