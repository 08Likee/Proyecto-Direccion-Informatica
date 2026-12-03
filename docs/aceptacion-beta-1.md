# Preparación de aceptación — Beta 1 (pendiente de ejecución)

Fuente: Grupo#6 - Taller.docx, capítulo 5 (CU-01 a CU-09 y CU-27 a CU-29), RNF-02, RNF-07, RNF-09 a RNF-14. Este documento es un procedimiento de verificación; no constituye una bitácora de pruebas ejecutadas ni una declaración de conformidad.

## Condiciones de partida

- Verificar aplicación del avance 30, `npm run test`, `npm run typecheck`, `npm run build`; registrar resultados reales y revisión Git. La migración 026 ya debe estar aplicada al entorno de aceptación; el avance 30 no agrega migraciones. Ver procedimiento de calidad en `docs/calidad-final-beta.md`.
- Usar únicamente datos ficticios; no usar cartas, registros o fotografías reales en pruebas. No publicar identificadores estudiantiles sin política aprobada. Mantener `BETA_PUBLICAR_REGISTRO_UNIVERSITARIO=0`.
- Mantener `DI_BETA_NOTICE_MAIL=0`, `DI_BETA_SECURITY_MAIL=0`, `DI_BETA_PUSH=0` hasta definir proveedor, destinatarios ficticios y consentimiento. Usar captura local únicamente de forma explícita y proteger sus enlaces; no compartirlos en capturas ni en Git.
- Antes de operaciones de cambio de titularidad o restauración, crear un entorno aislado independiente de la base de trabajo, con copia de base, archivos y configuración. No desactivar restricciones de PostgreSQL, no utilizar la cuenta técnica de aplicación como administrador y no compartir contraseñas, claves VAPID ni tokens. El nombre de base permitido por el backend es fijo en esta beta: para una réplica de aceptación, utilizar una instancia PostgreSQL separada con ese mismo nombre y roles dedicados, no sobrescribir la base de trabajo. No ejecutar scripts extraordinarios en la base de trabajo.

## Inventario documental previo (solo lectura)

Detener backend y trabajadores; usar la misma cuenta de Windows que ejecuta el backend, con la configuración local existente, y ejecutar desde la raíz:

```powershell
npm run beta:inventory
```

El script utiliza la conexión dedicada `SECURITY_DATABASE_URL`, exige base y rol de pruebas locales, abre una transacción de solo lectura y comprueba el mismo cerrojo de la aplicación. Revisa referencias digitales de `administrativo.archivo_documental` y fotografías actuales de `seguridad.cuenta_personal` contra el directorio privado de usuario `.di-beta-archivos`. No lee documentos de almacenamiento externo. No exporta bytes, hashes, nombres ni credenciales; muestra conteos y hasta 100 incidencias identificadas por ID interno. El código de salida 0 indica que no detectó incidencias, 1 indica incidencias o referencias no cubiertas y 2 indica que no pudo completar la inspección. Un resultado limpio no sustituye una restauración real.

`sinReferencia` significa candidato sin vínculo reconocido en la instantánea inspeccionada, no autorización de borrado: puede corresponder a una foto sustituida, a una transacción fallida, a referencias no interpretables o a archivos de otra instancia. No hay purga automática. Investigar y conservar originales; no eliminar ni mover ningún archivo sin política de retención y verificación de respaldos. Se requiere detener también otros procesos que usen el directorio: la confirmación del operador no puede comprobar todos los procesos externos.

## Respaldo previo a la aceptación

Con servicios detenidos y sin escritores externos:

1. Crear una carpeta de destino independiente del repositorio y del almacenamiento de trabajo, con permisos NTFS restringidos al operador responsable. Revisar ACL de la carpeta privada y del destino con `icacls`; no copiar secretos a Git ni pegar su contenido en el chat. Las ACL de Windows se verifican administrativamente, no mediante modos POSIX.
2. Generar un `pg_dump` de formato custom de la base de pruebas (`-Fc`), usando el administrador autorizado, nombre de archivo nuevo y comprobando `$LASTEXITCODE` antes de continuar. Usar `pg_restore --list` para verificar que el contenedor es legible. Esto no comprueba la restauración.
3. Copiar la carpeta privada completa, incluso candidatos sin referencia, con servicios detenidos; si aún no existe, registrar ese hecho. Conservar configuración necesaria de forma cifrada/protegida por separado (claves de suscripciones push si se activaron, credenciales técnicas y parámetros); no incluir buzones con tokens activos en evidencias compartidas. Registrar fecha, versión del código, conteos y resultado del inventario.
4. Restaurar en instancia separada y verificar datos, permisos, archivos, auditoría e inicio de sesión. Comparar conteos e inventario antes/después; registrar tiempo de recuperación y pérdida temporal observada. No declarar RPO/RTO cumplidos sin medición. Requiere preparación explícita del entorno; no restaurar sobre la base original.

RNF-12 exige respaldos diarios automáticos, retención mínima de 30 días y almacenamiento independiente protegido. El Avance 30 incorpora `beta:backup` y verificación de manifiesto, como procedimiento manual repetible. La programación diaria, retención, alertas de fallo y restauración real siguen pendientes; ver `docs/calidad-final-beta.md`. Objetivos provisionales RPO 24 h / RTO 4 h del documento oficial.

## Recorrido de aceptación por interfaz

Ejecutar en orden con cuentas ficticias (Director, Coordinador/a, Personal de apoyo y visitante anónimo) y permisos explícitos; conservar evidencia de cada escenario positivo y negativo. No basta que una pantalla cargue: comprobar persistencia y ausencia de cambios indebidos.

| CU | Recorrido positivo y comprobación negativa |
|---|---|
| CU-01 | Crear cuenta pendiente, activar con enlace individual, corregir identificador/correo, desactivar/reactivar; impedir alta de visitante, duplicado, desactivación de titular y acceso de cuenta inactiva. |
| CU-02 | Crear rol configurable, revisar permisos, asignar y retirar; transferir cargo ordinario entre cuentas ficticias solo en copia aislada, comprobar titular único y sesiones revocadas. Rechazar/cancelar sin alterar autoridad. Recuperación CLI solo en instancia aislada y con autorización de prueba. |
| CU-03 | Login, logout, recuperación, cambio de contraseña, perfil, foto y preferencias; rechazar contraseña incorrecta, token usado/vencido, formatos inválidos y sesión revocada. |
| CU-04 | Filtrar por módulo, actor, fecha y acción, consultar detalle; negar ámbitos no asignados y comprobar que no se revelan secretos o documentos. |
| CU-05 | Registrar comunicación recibida/enviada, alta con original digital, rectificar, reutilizar, registrar despacho/recepción/respuesta/reiteración; revisar coincidencias, tamaño, permiso y acceso a vínculo incorrecto. |
| CU-06 | Registrar caso especial físico y digital, corregir pendiente, revisar duplicidad y consultar respaldos; denegar corrección posterior a decisión y descarga no autorizada. |
| CU-07 | Director acepta o rechaza con respaldo, actor, fecha y fundamento; impedir resolución por otro rol o segunda resolución; no ejecutar cambios externos. |
| CU-08 | Registrar y filtrar los cuatro trámites, corregir pendiente y revisar coincidencias; evitar tipos ajenos y datos inválidos. |
| CU-09 | Aceptar tras revisión de disposición oficial de prueba y respaldo, o rechazar con fundamento; no inferir elegibilidad ni usar normativa inventada como real. |
| CU-27 | Consultar avisos propios, marcar lectura sin alterar negocio, abrir recurso solo con permiso; activar canales externos exclusivamente en prueba consentida y verificar resultado real, revocación y fallos. |
| CU-28 | Preparar borrador, adjuntar y revisar versión exacta, publicar y retirar; conservar historial y verificar que se bloquea difusión de identificadores sin aprobación. Probar sustitución de listados solo con política autorizada y datos ficticios. |
| CU-29 | Visitante filtra, abre detalle, recarga enlace directo y descarga adjunto público; comprobar borrador, retirada y ruta directa de versión no vigente, temas e idiomas. |

## Verificaciones no funcionales

- Navegación por teclado, foco, contraste, lectores de pantalla, etiquetas, errores, español/inglés y temas claro/oscuro/azul marino/automático; probar escritorio y móvil en navegadores definidos. Registrar resultados, no asumir WCAG por inspección de código.
- Límites de archivos: 50.000.000 bytes exactos, rechazo de un byte adicional, nombres y firmas inválidos, alteración de bytes y descarga no autorizada. Límite provisional de dos cargas y dos descargas activas de forma independiente: comprobar HTTP 429 y recuperación del cupo. Los límites son por proceso/respuesta, no garantizan cota absoluta de memoria ante desconexión ni sustituyen streaming. Validaciones estructurales no sustituyen antivirus.
- RNF-07: escenario habitual 4 internos, escenario máximo 10 internos y 100 visitantes simultáneos; definir duración, mezcla de peticiones y tamaño de documentos antes de ejecutar, medir P95, errores y concurrencia. No equiparar usuarios con solicitudes por segundo; no afirmar cumplimiento sin medición.
- Canales externos: usar destinatarios ficticios explícitamente autorizados; registrar aceptación del proveedor separada de recepción efectiva. Verificar push en navegador compatible, consentimiento, revocación y destinos expirados. No exponer claves ni tokens en evidencias.
- HTTPS, permisos de respaldo, recuperación, análisis antimalware y políticas institucionales pendientes no quedan aprobados por el resultado de las pruebas unitarias.

## Registro de resultados (sin completar)

Para cada escenario: fecha, código CU/RNF, versión Git, cuenta de prueba (alias), precondición, pasos, resultado esperado, resultado observado, evidencia anonimizada, estado (pendiente/superado/fallido/bloqueado) y corrección requerida. Registrar solo resultados obtenidos; no usar los resultados simulados del documento académico como evidencia de ejecución real. La aceptación requiere revisar brechas de normativa y datos publicables con el responsable institucional. No etiquetar ni liberar Beta 1 hasta contar con las verificaciones y decisiones de alcance correspondientes.
