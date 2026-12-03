# Dirección de Ingeniería Informática — Beta 1, avances 01–02

**Entrega parcial, no es el cierre del ciclo 1.** Monorepositorio NestJS/React con primer corte vertical del portal público CU-29. Los demás CU y la descarga de adjuntos están pendientes. No usar en producción. El logo y fotos son recursos aportados por el equipo; verificar vigencia y derechos antes de publicación real.

## Aplicación en Windows
Partir de una carpeta nueva, vacía, sin código anterior. Desde PowerShell en VS Code:

```powershell
git init
git apply --check "$env:USERPROFILE\Downloads\Ciclo_01_Beta_avance_01.patch"
if ($LASTEXITCODE -ne 0) { throw 'Patch incompatible' }
git apply "$env:USERPROFILE\Downloads\Ciclo_01_Beta_avance_01.patch"
if ($LASTEXITCODE -ne 0) { throw 'No se aplicó el patch' }
git status --short
node --version
npm --version
npm install
npm run test
npm run typecheck
npm run build
```

Node 22.16+ recomendado. Instalar dependencias requiere acceso a npm. No existe lockfile aún: conservar el generado localmente y compartirlo en el siguiente incremento. No se ejecutan commits ni cambios a PostgreSQL mediante git apply. No ejecutar instalador integrado v0.7 sobre datos reales.

## Ejecutar el portal sin base de datos
Abrir dos terminales desde la raíz:

```powershell
npm run dev:backend
```

```powershell
npm run dev:frontend
```

Abrir http://127.0.0.1:5173. Sin DATABASE_URL se muestra un error controlado de publicaciones (no contenido inventado). El acceso privado presenta el formulario y comunica indisponibilidad si no se configura SECURITY_DATABASE_URL; no registra cuentas. No se requiere ningún usuario ficticio.

## Conexión opcional a PostgreSQL aislado
No es un paso obligatorio para ver el frontend. El SQL fuente se conserva en `database/scripts/` y no se modifica. La bitácora registra pruebas sobre `direccion_informatica_pruebas`. El candidato no concede permisos a di_aplicacion. La migración propuesta 001 solo concede acceso a la vista pública existente. Debe revisarse y aprobarse antes de ejecutar; no ejecutar si la vista o la base no existen. Crear un LOGIN dedicado sin privilegios adicionales desde psql como administrador, conectado a la base aislada, mediante `CREATE ROLE di_beta_portal LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;` y `\password di_beta_portal` (no pegar contraseña en chat ni SQL). Luego ejecutar `\i database/migrations/001_portal_lectura_beta.sql` desde raíz del repositorio. Revisar privilegios efectivos antes de uso. No usar cuenta postgres en el backend. Configurar en terminal una variable de entorno `DATABASE_URL` (ejemplo sin contraseña real en `.env.example`); codificar caracteres reservados de la contraseña en la URL. No incluirla en Git. Reiniciar backend. La migración no se ha ejecutado ni validado contra PostgreSQL aquí. La vista no autoriza archivos: no se habilita la descarga en esta entrega.

## Pruebas
`npm run test` ejecuta validadores puros con Node. `npm run typecheck` y `npm run build` verifican compilación una vez instaladas las dependencias. Para pruebas de navegador con API simulada (no integración real):

```powershell
npx playwright install chromium
npm run test:e2e
```

Cerrar antes el servidor Vite si ocupa 5173. Las pruebas de PostgreSQL, seguridad operativa y backend real se deben completar antes del cierre del ciclo. Consultar `docs/bitacora.md` y `docs/trazabilidad.md`.

## Avance 02: aplicar sobre el avance 01
Desde la raíz del proyecto existente, sin reinicializar ni volver a aplicar el primer patch:

```powershell
git apply --check "$env:USERPROFILE\Downloads\Ciclo_01_Beta_avance_02.patch"
if ($LASTEXITCODE -ne 0) { throw 'Patch incompatible: revisar cambios locales' }
git apply "$env:USERPROFILE\Downloads\Ciclo_01_Beta_avance_02.patch"
if ($LASTEXITCODE -ne 0) { throw 'No se aplicó el patch' }
npm run test
npm run typecheck
npm run build
```

No hay dependencias nuevas. Reiniciar backend y frontend para comprobar fondo y acceso. Sin conexión de seguridad configurada, el formulario informa indisponibilidad: no acepta credenciales simuladas. Las preferencias públicas y privadas se conservan por separado.

### Prueba opcional de acceso real (solo base aislada)
No es necesaria para observar el ajuste visual. Requiere revisar y aprobar la migración 002 antes de ejecutarla, comprobar versión v0.7 de `direccion_informatica_pruebas` y confirmar que no se trata de datos reales. No ejecutar el SQL integrado otra vez. Desde psql como administrador conectado a la base aislada:

```sql
CREATE ROLE di_beta_seguridad LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
\password di_beta_seguridad
\i database/migrations/002_seguridad_acceso_beta.sql
```

La migración aborta si el rol ya tiene privilegios en los esquemas funcionales, si falta el catálogo o si la base no es la aislada. Revisar permisos efectivos; no usar rol propietario o postgres en backend. La migración agrega un código técnico de auditoría CU03_ACCESO_BETA y grants acotados, no modifica tablas. La cuenta para prueba manual es ficticia, sin permisos ni rol institucional. Para generar su credencial local aleatoria:

```powershell
node --experimental-strip-types scripts/credencial-beta.mjs
```

Copiar solo el hash generado al prompt de psql (en base aislada y desde raíz):

```sql
\i database/seeds/002_cuenta_ficticia_beta.sql
```

La semilla aborta si ya existe esa cuenta; no sobrescribe credenciales. En la terminal del backend configurar `SECURITY_DATABASE_URL` con el LOGIN dedicado y su contraseña, siguiendo `.env.example` (codificar caracteres reservados de la URL). Reiniciar backend. Iniciar sesión con `cu03-beta@example.invalid` y la contraseña ficticia generada. No compartirla ni usarla fuera de este ensayo. El login no habilita gestión de cuentas, roles u otras funciones pendientes. La sesión se mantiene en memoria de esa pestaña; recargar obliga a iniciar otra sesión; no es política final.

### Prueba HTTP de integración (backend en ejecución, semilla ficticia)
Configurar temporalmente la contraseña ficticia en una terminal diferente con entrada protegida, ejecutar y limpiar la variable:

```powershell
$secret = Read-Host 'Contraseña ficticia CU03' -AsSecureString
$env:BETA_TEST_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password
try { npm run test:integration:acceso } finally { Remove-Item Env:BETA_TEST_PASSWORD; $secret.Dispose() }
```

Usar solo la cuenta ficticia. Prueba inicio, rechazo, lectura propia, validaciones, persistencia de preferencias y revocación al cerrar; deja registros de auditoría. Playwright (`npm run test:e2e`) usa API simulada y comprueba la interfaz, no PostgreSQL. Las migraciones, la semilla y las pruebas HTTP/Playwright no se ejecutaron en el entorno que generó este patch.

## Avance 03 — consulta de cuentas y cambio de contraseña
Aplicar sobre avance 02, no reinicializar Git. Ejecutar `git apply --check` y luego `git apply` con `Ciclo_01_Beta_avance_03.patch` desde la raíz. No se añaden dependencias. Ejecutar `npm run test`, `npm run typecheck`, `npm run build` y reiniciar los servidores. No se modifica el SQL integrado ni la bitácora documental de los avances anteriores.

**Conexión real opcional, solo en la base aislada:** requiere migración 002 ya aplicada, rol LOGIN dedicado sin privilegios adicionales y la revisión de grants. Ejecutar en psql como administrador, conectado a `direccion_informatica_pruebas`:

```sql
\i database/migrations/003_seguridad_credencial_beta.sql
\i database/migrations/004_consulta_cuentas_beta.sql
```

003 permite cambiar el hash y revocar sesiones y tokens propios mediante el servicio. 004 registra un permiso de consulta provisional reservado al rol DIRECTOR, sin crear ni asignar cuentas o titularidad. Si el trigger del instalador aislado exige un propietario distinto, la operación abortará y deberá revisarse; no deshabilitarlo. No modificar el Director ficticio existente de las pruebas PC-02 ni crear otro. Solo un Director con una sesión válida y el permiso específico podrá consultar. La cuenta de semilla 002 no tiene ese rol ni permiso y debe recibir 403. El catálogo definitivo, el alta, rectificación y cambios de estado se completarán posteriormente. No hay autorregistro.

La política de nueva contraseña (mínimo 10 caracteres Unicode, mayúscula, minúscula, número y símbolo; máximo 1024 bytes, no igual a la actual; se revocan todas las sesiones y tokens no consumidos) es provisional. El servicio usa una transacción READ COMMITTED con el mismo bloqueo de M01. El perfil solo deriva la identidad de la sesión. Si falla el cierre remoto o el resultado del cambio es incierto se oculta el contenido privado; no se declara éxito.

Para probar cambio de credencial por HTTP, usar exclusivamente la cuenta ficticia de la semilla 002 con contraseña inicial que cumpla la política beta, migración 003 aplicada y backend en ejecución. Configurar `BETA_TEST_PASSWORD` mediante el procedimiento de entrada protegida indicado en avance 02 y ejecutar `npm run test:integration:credencial`. La prueba cambia y restaura la contraseña ficticia; revoca sesiones y registra auditoría real. Si la restauración no se confirma, detenerse y revisar el fixture. No ejecutar con cuentas reales. Los ensayos Playwright de avance 03 usan API simulada y no demuestran integración PostgreSQL.

## Avance 04 — política de credenciales y consulta de auditoría
Sobre avance 03. Aplicar `Ciclo_01_Beta_avance_04.patch` con `git apply --check` y luego `git apply`. Sin nuevas dependencias. Ejecutar `npm run test`, `npm run typecheck`, `npm run build`; reiniciar ambos servidores. Las nuevas contraseñas exigen 10 caracteres Unicode, mayúscula, minúscula, dígito y puntuación/símbolo (un espacio no cuenta como símbolo), hasta 1024 bytes, sin caracteres de control/formato. El login conserva compatibilidad con contraseñas anteriores; no se cambia ninguna credencial existente. Las pruebas de cambio/restauración requieren una contraseña ficticia inicial que cumpla la política nueva. No utilizar ejemplos publicados como contraseñas reales.

CU04 parcial: consulta M01 de eventos WEB de las funcionalidades beta ya implementadas; filtros de fechas en America/La_Paz, actor, módulo, operación, recurso, resultado y canal, paginación y detalle reautorizado y auditado. Se omiten JSON, motivos, correlaciones y referencias internas; no se abre el recurso vinculado. El permiso provisional de alcance M01 se asigna inicialmente al rol DIRECTOR, sin crear titular ni modificar cuentas. No es una reserva institucional exclusiva de Director. La consulta de otros ámbitos y las actuaciones de IA quedan pendientes de sus integraciones.

Solo en la base aislada, previa revisión, después de 004, ejecutar como administrador desde psql conectado a `direccion_informatica_pruebas`:

```sql
\i database/migrations/005_consulta_auditoria_beta.sql
```

La migración agrega una vista de metadatos acotada y un permiso; no altera tablas existentes ni concede SELECT sobre la auditoría original. La cuenta de semilla sin permiso debe recibir HTTP 403 en GET `/api/cuenta/auditoria` y `/api/cuenta/auditoria/1`; sin sesión, 401. No asignar titularidad ficticia adicional. No se ejecutó la migración ni se verificó PostgreSQL en el entorno de generación. La prueba Playwright usa API simulada. No volver a ejecutar el instalador completo. La bitácora documental se elaborará al final del ciclo.

## Avance 05 — navegación privada y conexión local persistente
Aplicar después de los avances 01–04 y `Ciclo_01_Beta_diagnostico_acceso.patch`. No hay migraciones ni cambios en las credenciales de cuentas. El menú muestra pantallas independientes para perfil, preferencias, seguridad, consulta de cuentas y auditoría. El Director puede explorar el catálogo de los siete paquetes (34 casos), pero las operaciones no implementadas no tienen acciones habilitadas. El catálogo no concede permisos; el servidor conserva sus controles. Las imágenes tecnológicas aportadas se utilizan provisionalmente en cabeceras estáticas, con superposición y sin animación automática. Revisar derechos y sustituir por material autorizado de alta resolución antes de producción.

Opcional, una sola vez, desde PowerShell en raíz, con el backend detenido:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\configurar-beta.ps1
npm run dev:backend
```

El script verifica ambos LOGIN mediante psql antes de guardar `.env` local, sin ejecutar migraciones ni modificar cuentas. Si ya existe `.env`, no lo sobrescribe. El archivo contiene secretos en texto local, está excluido de Git y no debe compartirse. El backend carga el archivo de raíz al iniciar; las variables de entorno ya presentes tienen prioridad. Si una terminal conserva valores antiguos, abrir una nueva o quitar ambas variables de esa sesión antes de iniciar. Si se omite el script, la configuración anterior por variables sigue funcionando. No iniciar otra instancia si 3000 está ocupado. No se ha cambiado la política de sesión en memoria. Pruebas de navegador simuladas no sustituyen integración real.
Al iniciar NestJS se comprueba `SELECT 1` en ambos pools y se informa `inicio_portal` e `inicio_seguridad` con código `OK`, `URL_AUSENTE` o diagnóstico SQLSTATE sin secretos. Una conexión indisponible no habilita autenticación ni contenido ficticio; la comprobación no reemplaza la prueba funcional. Para evitar variables antiguas después de configurar, ejecutar en la terminal padre `Remove-Item Env:DATABASE_URL,Env:SECURITY_DATABASE_URL -ErrorAction SilentlyContinue` antes de iniciar.

### Roles configurables (avance 06)
Aplicar **solo** `database/migrations/006_roles_configurables_beta.sql` en `direccion_informatica_pruebas` con `psql -X -v ON_ERROR_STOP=1 -f ...` como administrador, después de 005. No repetir las migraciones anteriores. El permiso nuevo se asigna al Director vigente a través de su rol protegido. Cerrar e iniciar sesión para refrescar el perfil. No hay cambios en tablas del instalador original.

`npm test` ejecuta validadores, autorización y agrupaciones. `npm run test:integration:roles` requiere backend local y las variables temporales `BETA_DIRECTOR_EMAIL` y `BETA_DIRECTOR_PASSWORD` de un Director ficticio. Por defecto verifica consultas y rechazos (genera eventos de auditoría). Solo con `BETA_ROLES_WRITE=1` crea un rol de prueba, comprueba duplicidad y concurrencia, y retira sus permisos; el rol sin asignación queda conservado por las reglas de integridad. No ejecutar estas pruebas contra producción. La asignación de personal, transferencia y notificación de cambios siguen pendientes.

### Avance 07 — administración de cuentas existentes

Después de la migración 006 aplicar **solo** `database/migrations/007_administracion_cuentas_beta.sql` con psql administrador en `direccion_informatica_pruebas`. No repetir migraciones anteriores. Reiniciar backend y volver a iniciar sesión para cargar el permiso nuevo. La ficha permite rectificar identificador, modificar asignaciones ordinarias y desactivar/reactivar cuentas; no permite alta, cambio de correo ni transferencia de titularidad todavía. La reactivación requiere roles vigentes válidos. La modificación de roles revoca sesiones; el trigger original de desactivación también las revoca. No se exponen secretos en auditoría.

Pruebas: `npm run test`, `npm run typecheck`, `npm run build`. Con backend beta operativo y credenciales ficticias configuradas temporalmente como `BETA_DIRECTOR_EMAIL` y `BETA_DIRECTOR_PASSWORD`, `npm run test:integration:cuentas` comprueba rechazos y lectura. Para comprobar escrituras, exclusivamente con un fixture **no Director, activo y con roles válidos** y autorización expresa, configurar `BETA_STAFF_WRITE=1` y `BETA_STAFF_FIXTURE_ID`. La prueba intenta restituir el estado y roles iniciales, pero conserva historial y revoca sesiones. No ejecutar sobre cuentas reales. No enviar las variables ni sus valores al chat. La prueba de integración no sustituye la aceptación del ciclo.

### Avance 08 — alta y credenciales iniciales

Aplicar únicamente `database/migrations/008_invitaciones_credenciales_beta.sql` después de 007, con administrador de `direccion_informatica_pruebas`. Se conservan las tablas, restricciones y datos anteriores. Las invitaciones se prueban **solo con identidades ficticias**. El adaptador local está deshabilitado por defecto: antes de `npm run dev:backend` en PowerShell, ejecutar `$env:DI_BETA_MAIL_CAPTURE = '1'` (o definir `DI_BETA_MAIL_CAPTURE=1` en el `.env` local existente, sin duplicar la variable). El archivo `.env` no se comparte ni se versiona.

El buzón de captura es la carpeta privada del perfil del usuario que ejecuta el backend, `.di-beta-mail` (Windows: `$env:USERPROFILE\.di-beta-mail`). Los archivos de mensaje contienen enlaces individuales sensibles, **no son correos enviados**. Solo el operador local de pruebas debe acceder a ellos; comprobar permisos del perfil, no compartirlos ni subirlos a Git, y eliminarlos después del uso. El backend no expone ese buzón por HTTP, no registra tokens en bitácora ni devuelve enlaces al Director. No utilizar datos institucionales reales, producción ni un equipo compartido. Para producción falta integrar un proveedor de correo autorizado con entrega y confirmación. Duraciones provisionales: invitación 24 h; recuperación 30 min. Reemitir revoca enlaces previos del mismo tipo; cambiar credencial revoca sesiones y otros tokens pendientes. La rectificación de correo, foto y transferencia del cargo no están implementadas en este incremento.

`npm test` comprueba validadores y captura local sin red, además de las pruebas acumuladas. `npm run test:integration:invitaciones` exige `BETA_INVITATION_WRITE=1`, `BETA_DIRECTOR_EMAIL` y `BETA_DIRECTOR_PASSWORD` de un Director ficticio y backend beta iniciado con buzón activo. Crea un fixture de correo `.invalid`, prueba reemisión, canje, recuperación, denegaciones y revocación; intenta desactivarlo al finalizar y eliminar los mensajes utilizados. Si falla antes de la activación, la cuenta pendiente puede permanecer por las reglas de historial, y los mensajes no leídos también pueden quedar. No ejecutar contra producción. Las pruebas no necesitan enviar correos reales. No imprimir ni compartir valores de las variables de credenciales.

### Correspondencia (avance 09)
Aplicar una sola vez `database/migrations/009_correspondencia_beta.sql` en `direccion_informatica_pruebas`. Reiniciar backend y frontend; iniciar sesión nuevamente para actualizar los accesos visibles. El Director recibe tres permisos distintos de consulta, registro y seguimiento; puede delegarlos mediante roles configurables. Los tipos y modalidades documentales son catálogos beta provisionales; no hay envío de cartas. La interfaz no permite adjuntar/descargar archivos ni corregir metadatos todavía. El ámbito beta es institucional (todas las comunicaciones para quienes tienen permiso de consulta); confirmar antes de producción. Los eventos se persisten en M02, no se presentan aún en la vista M01 de auditoría.

Prueba HTTP: `npm run test:integration:correspondencia` con el backend activo y las variables temporales `BETA_DIRECTOR_EMAIL` y `BETA_DIRECTOR_PASSWORD` de la cuenta ficticia. `BETA_CORRESPONDENCE_WRITE=1` permite además crear tres registros ficticios permanentes, identificados como PRUEBA AUTOMATIZADA, y sus actuaciones; usar exclusivamente en base de pruebas. No se eliminan registros ni historiales.

### Avance 10 — solicitudes estudiantiles
Aplicar solo `database/migrations/010_solicitudes_estudiantiles_beta.sql` con administrador en `direccion_informatica_pruebas`, después de la 009. Dos apartados separados con permisos por categoría y operación. El catálogo de casos especiales usa provisionalmente `CASO_ESPECIAL`; los trámites corresponden a las cuatro categorías documentadas. Los periodos se seleccionan del catálogo existente; no se inventan periodos. Si está vacío, el alta queda deshabilitada hasta incorporar un periodo institucional comprobado. Solo se admiten referencias físicas reales y revisión manual de los requisitos; carga/descarga digital, catálogo de requisitos versionados y evaluación PPA quedan pendientes. No se ejecutan cambios en sistemas académicos externos. Por seguridad, las coincidencias de estudiante/tipo/periodo se bloquean hasta incorporar el procedimiento de revisión de duplicados con respaldo. La rectificación no reemplaza los documentos. Las decisiones son definitivas y requieren el respaldo físico vinculado. Se generan obligaciones de aviso en `transversal.aviso_pendiente` vinculadas a la auditoría (destinatario Director vigente autorizado para recepción/corrección y registrador autorizado para decisión). El procesamiento de avisos, su visualización y la ampliación de auditoría M02 están pendientes. La función de aviso es SECURITY DEFINER con search_path fijo, sin ejecución pública; se conceden únicamente columnas adicionales para los triggers diferidos de identidad documental y aviso.

Pruebas: `npm run test`, `npm run typecheck`, `npm run build`; con backend beta levantado y variables de prueba `BETA_DIRECTOR_EMAIL`/`BETA_DIRECTOR_PASSWORD` (no compartir ni versionar), `npm run test:integration:solicitudes` consulta y verifica denegaciones. `BETA_SOLICITUD_WRITE=1` habilita escrituras ficticias auditadas en ambos apartados, **solo en base de integración desechable** con periodo académico válido, no en datos reales; no elimina los antecedentes al terminar. La arquitectura de conexión actual exige nombre de base `direccion_informatica_pruebas`; para pruebas de escritura, emplear una instancia PostgreSQL separada con ese nombre y los roles/migraciones requeridos. No ejecutar escrituras de integración sobre la base institucional.

### Avance 11: servicios institucionales

Aplicar únicamente `database/migrations/011_servicios_institucionales_beta.sql` con `PGCLIENTENCODING=UTF8` en `direccion_informatica_pruebas`. Reiniciar backend para activar el procesador interno (cada 15 segundos, máximo 25 avisos de solicitudes por lote; 5 intentos, espera de 60 segundos). Los avisos no contienen cartas, nombres ni motivos; requieren permiso propio y permiso vigente del expediente. Por ahora, el permiso de avisos se concede al Director; asignar explícitamente a los roles de atención autorizados desde roles. No se envía push ni correo.

Publicaciones: cuatro tipos de texto, revisión, autorización exclusiva del Director en beta, sustitución y retiro. Sin vigencia programada, adjuntos ni listados de resultados. Retirar una versión con borrador pendiente bloquea su publicación posterior (no reactiva histórico).

Pruebas: `npm run test`, `npm run typecheck`, `npm run build`. Con backend ejecutándose, credenciales de prueba en variables `BETA_DIRECTOR_EMAIL` y `BETA_DIRECTOR_PASSWORD`, ejecutar `npm run test:integration:servicios`. Para comprobar el ciclo completo de publicación en la base aislada, activar explícitamente `BETA_PUBLICACION_WRITE=1`; genera historial ficticio y retira las publicaciones. No se borran antecedentes. Los avisos se prueban después de generar solicitudes mediante la prueba de escritura opt-in del avance 10.

## Avance 12 — originales digitales privados

Aplicar exclusivamente `database/migrations/012_archivos_privados_beta.sql` sobre `direccion_informatica_pruebas` después de las migraciones 001–011. Configurar `PGCLIENTENCODING=UTF8` en PowerShell y usar `psql -v ON_ERROR_STOP=1`. No reinstalar la base. Reiniciar el backend y el frontend; cerrar sesión y autenticarse otra vez para actualizar el catálogo de navegación.

En correspondencia: abrir un registro existente, adjuntar PDF, PNG o JPEG (hasta 50 MB (50.000.000 bytes)) y descargar por la API autenticada. La consulta requiere permiso de correspondencia y permiso específico de documentos; el alta exige también permiso de registro. En solicitudes: registrar con documento digital o referencia física existente; adjuntar respaldos adicionales únicamente mientras esté pendiente, con permiso de corrección y documentos. El Director puede confirmar la decisión con un original digital íntegro. Los archivos no son públicos y no se comparten automáticamente entre expedientes. No se habilita eliminación ni sustitución de originales. El permiso adicional se asigna inicialmente al Director; otros roles requieren asignación explícita.

Los bytes originales se conservan en `%USERPROFILE%\.di-beta-archivos` (fuera del repositorio; permisos del usuario del sistema operativo; restringir ACL de Windows a la cuenta de servicio). PostgreSQL almacena referencia opaca, MIME comprobado por firma, tamaño y SHA-256. La entrega comprueba el vínculo exacto, el permiso vigente, los bytes, y registra auditoría antes de responder. La detección de firma/extensión no sustituye análisis antimalware, saneamiento, cifrado o validación completa del formato; usar solo archivos ficticios/confiables para la beta. No se publican ni renderizan inline. El registro y su vínculo se confirman en una única transacción; el sistema de archivos no participa en la transacción: un fallo de persistencia puede dejar un original huérfano, no accesible por HTTP. No borrarlo automáticamente; reconciliar con respaldo y revisión técnica. Respaldar base y archivos conjuntamente; el respaldo PostgreSQL no incluye los bytes. No versionar ese directorio, credenciales ni archivos privados.

Pruebas: `npm run test`, `npm run typecheck`, `npm run build`. Con backend en marcha y credenciales ficticias del Director en `BETA_DIRECTOR_EMAIL` y `BETA_DIRECTOR_PASSWORD`, `npm run test:integration:archivos` prueba denegaciones y catálogo. Solo con `BETA_FILES_WRITE=1` se crean dos comunicaciones, una solicitud, archivos ficticios y una decisión permanentes para verificar el flujo completo; requiere un periodo académico real. Usar entorno desechable compatible o la base aislada de desarrollo con autorización expresa. Las pruebas de integración no fueron ejecutadas durante la generación del patch. Pendientes: reutilización autorizada, adjuntos públicos, escaneo, retención/reconciliación, corrección de correspondencia, pruebas completas de permisos y concurrencia.

### Avance 13: tamaño de documentos y rectificación de correspondencia

El máximo por archivo digital es 50 MB decimales (50.000.000 bytes). Se conserva el límite normal de las rutas JSON. La carga y descarga de documentos de mayor tamaño disponen de tres minutos de espera en el cliente. El almacenamiento local sigue usando archivos inmutables y SHA-256. El backend recibe el archivo completo en memoria: el límite por archivo no equivale a un límite global de memoria; antes de producción se requiere control de concurrencia y almacenamiento en flujo.

La migración 013 concede un permiso independiente de rectificación, inicialmente al Director, y actualización únicamente de tipo, referencia, asunto, remitente, destinatario y modalidad. Se conserva sentido, fecha, necesidad de respuesta, documentos y actuaciones. La operación requiere motivo, instantánea previa y confirmación de coincidencias; el historial anterior y nuevo queda en auditoría.

### Transferencia ordinaria de titularidad (avance 14)

Aplicar únicamente `database/migrations/014_transferencia_titularidad_beta.sql` después de 013. El Director inicia desde Roles y permisos; la persona destinataria revisa la solicitud desde su inicio privado. Ambos comprueban su contraseña actual. El cierre de la asignación y la apertura de la nueva se realizan en una transacción, con revocación de sesiones de ambos. El rechazo o cancelación no cambia asignaciones. No se implementa recuperación extraordinaria ni entrega por correo; la consulta privada muestra las solicitudes propias.

La prueba `npm run test:integration:transferencia` exige dos cuentas ficticias activas en variables temporales `BETA_DIRECTOR_EMAIL`, `BETA_DIRECTOR_PASSWORD`, `BETA_TRANSFER_EMAIL`, `BETA_TRANSFER_PASSWORD`. Por defecto comprueba acceso y validación sin cambiar titularidad. `BETA_TRANSFER_TEST_WRITE=1` permite crear, rechazar y cancelar solicitudes ficticias, conservando su historial; no acepta transferencias. La aceptación real debe probarse en una copia desechable de la base, nunca con el titular institucional.

### Avance 15 — Rectificación de correo y fotografía personal

Aplicar `database/migrations/015_verificacion_correo_beta.sql` únicamente después de la 014 en la base aislada (cliente UTF-8). La rectificación administrativa exige Director y permisos vigentes de consulta y administración, motivo y confirmación de la instantánea del correo. Para cuentas activas, el correo vigente permanece operativo hasta comprobar el enlace individual (24 horas) y la contraseña propia. Se consume el enlace una sola vez, se conserva la contraseña y se revocan todas las sesiones y tokens restantes. Puede cancelarse o reemitirse la verificación. En cuentas pendientes de activación se reemplaza el correo y se invalida la invitación anterior, sin activar la cuenta. Las cuentas inactivas deben reactivarse antes de rectificar; no se modifica su estado automáticamente. Usar solo cuentas ficticias y `DI_BETA_MAIL_CAPTURE=1` para probar: el enlace se captura en `%USERPROFILE%\.di-beta-mail`; no se envía correo real. El token no se devuelve a la administración ni se registra en auditoría. No compartir los mensajes del buzón.

Fotografía propia: PNG/JPEG, hasta 2.000.000 bytes y dimensiones máximas de 4096 por lado y 16 millones de píxeles. Los documentos institucionales mantienen el máximo de 50.000.000 bytes. La imagen se almacena fuera de Git, en el mismo almacenamiento privado de originales, con referencia opaca e integridad SHA-256; la API deriva la identidad de la sesión, no acepta IDs de terceros. Sustituir/retirar cambia la referencia vigente y conserva el archivo anterior. Verificación estructural, no decodificación completa ni análisis antimalware; pendientes de producción: límites de concurrencia, escaneo y reconciliación/retención de originales. La referencia de foto incluye metadatos técnicos serializados en el campo existente `referencia_fotografia`, sin modificar el modelo físico.

Pruebas de cierre en interfaz (base de pruebas y cuentas ficticias): rectificar correo, comprobar que el anterior funciona hasta la verificación; cancelar y reemitir; probar enlace revocado, expirado, reutilizado, contraseña incorrecta y correo duplicado; verificar cierre de sesión anterior y acceso con el nuevo correo; corregir correo de una cuenta pendiente y activar con la nueva invitación. En perfil: cargar, consultar, reemplazar y retirar foto propia; rechazar archivo inválido o sobredimensionado; comprobar persistencia y que una solicitud sin sesión no obtiene la foto; revisar auditoría y ausencia de secretos. Ejecutar `npm run test`, `npm run typecheck` y `npm run build`. Las pruebas unitarias no sustituyen estas pruebas de integración/aceptación.

### Avance 17 — Bitácora por ámbitos y reutilización documental

Aplicar `017_auditoria_reutilizacion_beta.sql` en la base aislada después de 016. Los permisos explícitos de auditoría se separan en seguridad, documentación y servicios institucionales; inicialmente se conceden al Director, y pueden asignarse mediante roles configurables. La vista de lectura no devuelve identificadores de recursos, motivos, secretos ni datos anteriores/nuevos. La consulta de actores, listados y detalle usa únicamente los ámbitos efectivos de la sesión. No se amplía a IA ni a canales futuros.

En correspondencia, los usuarios con consulta, registro, documentos y permiso de reutilización pueden seleccionar un original digital existente por registro de origen, revisarlo y vincularlo como respaldo a otra correspondencia. Se comprueba la integridad y se conserva la misma identidad documental; se rechazan vínculos repetidos y archivos asociados a solicitudes estudiantiles o versiones públicas. La operación exige motivo y confirmación; se audita origen, destino y archivo. No sustituye originales ni cambia actuaciones. Se limita a expedientes ya registrados; no habilita reutilización entre solicitudes ni promoción a público.

Pruebas de integración al cierre: `npm run test:integration:auditoria` (lectura con las credenciales ficticias `BETA_DIRECTOR_EMAIL` y `BETA_DIRECTOR_PASSWORD`; opcional `BETA_AUDIT_M02_EMAIL` y `BETA_AUDIT_M02_PASSWORD` para probar aislamiento real de una cuenta con permiso de auditoría documental exclusivamente). `npm run test:integration:archivos` con `BETA_FILES_WRITE=1` prueba vínculos reales y deja expedientes/archivos ficticios en la base aislada. No ejecutar las pruebas de escritura en producción.

### Avance 18 — avisos de titularidad y correo administrativo opcional

Aplicar `018_avisos_transferencia_correo_beta.sql` únicamente a `direccion_informatica_pruebas`. Las nuevas transferencias ordinarias generan avisos internos de forma atómica: inicio al entrante, cierre a ambos participantes activos y verificados. El centro requiere `AVISOS_PROPIOS_BETA`; quien todavía no dispone de roles consulta sus propias transferencias desde Inicio. No se reconstruyen avisos históricos de transferencia.

Correo complementario: adaptador HTTPS de Resend (propuesta, requiere aprobación institucional), deshabilitado por defecto. No afecta invitaciones, activación o recuperación, que conservan el buzón local. No necesita paquetes nuevos. Para una prueba externa controlada, configurar exclusivamente en `.env` (nunca en Git): `DI_BETA_NOTICE_MAIL=1`, `DI_BETA_RESEND_KEY` (clave de envío), `DI_BETA_MAIL_FROM` (remitente autorizado), `DI_BETA_MAIL_ALLOWED` (hasta 20 correos de cuentas ficticias verificadas, separados por comas), `DI_BETA_MAIL_NAMESPACE` (UUID exclusivo de esta base, estable entre reinicios), `DI_BETA_MAIL_SINCE` (fecha UTC ISO con segundos, anterior a los nuevos avisos de prueba), `DI_BETA_MAIL_PORTAL` (origen HTTPS aprobado o http://127.0.0.1:5173/ exclusivamente en pruebas locales). Reiniciar backend. La integración envía únicamente un mensaje genérico y el acceso al portal; no incluye nombres de estudiantes, motivos, identificadores, contraseñas ni adjuntos. El destino debe coincidir con correo vigente, verificado y lista autorizada; una corrección de correo pendiente bloquea envíos.

Se prepara un intento durable antes de solicitar envío, revalida destinatario y alcance justo antes de llamar al proveedor, distingue aceptado de confirmado, y limita los reintentos por HTTP 429 a 3 intentos separados al menos 60 segundos. Un resultado incierto no se reenvía automáticamente; solicitudes abandonadas pasan a indeterminado después de 5 minutos al habilitar el trabajador. Se omiten avisos ya leídos, de más de 24 horas o anteriores a la fecha de inicio configurada. El historial propio no expone la dirección ni la referencia de proveedor. El proveedor recibe el correo del destinatario de prueba; requiere revisión de privacidad. No se implementó recepción de webhooks, envío de credenciales por correo ni web push real. No afirmar entrega confirmada solamente por aceptación del proveedor. Referencia API e idempotencia: https://resend.com/blog/engineering-idempotency-keys.

Prueba de cierre: `npm run test:integration:transferencia`, con dos cuentas ficticias y `BETA_TRANSFER_TEST_WRITE=1` solo en una base de pruebas; verifica avisos de rechazo/cancelación para los participantes con permiso, sin aceptar automáticamente la titularidad. Mantener el correo externo deshabilitado para esta prueba, salvo ensayo deliberado con destinatarios autorizados.

### Avance 19: canales externos de seguridad y push web (pruebas aisladas)

- Mantener `DI_BETA_SECURITY_MAIL=0` y `DI_BETA_PUSH=0` hasta autorizar proveedor, entorno y destinatarios de prueba. Los avisos internos continúan funcionando. El envío real de enlaces de activación, recuperación y verificación utiliza el mismo proveedor HTTPS y lista permitida del avance 18, pero con habilitación independiente. No activar simultáneamente `DI_BETA_SECURITY_MAIL=1` y `DI_BETA_MAIL_CAPTURE=1`. Nunca usar correos reales sin autorización; los enlaces contienen un secreto de un solo uso y el proveedor tendrá acceso al mensaje. Verificar dominio y desactivar rastreo de enlaces en el proveedor antes de probar. Un resultado incierto o fallido revoca el token, sin reenvío automático; el titular puede solicitar uno nuevo. La aceptación por el proveedor no acredita entrega al buzón.
- Para push, generar las dos claves independientes **localmente**, con `node scripts/claves-push-beta.mjs`, y copiar su salida al `.env` excluido de Git. Definir `DI_BETA_PUSH_SUBJECT=mailto:<contacto autorizado>`, `DI_BETA_PUSH_ALLOWED` (lista de hasta 20 correos ficticios separados por coma) y `DI_BETA_PUSH_SINCE` (fecha ISO UTC a partir de la cual se permiten avisos); después activar `DI_BETA_PUSH=1` y reiniciar backend. No subir ni compartir claves; la clave VAPID debe conservarse y la de almacenamiento respaldarse de forma protegida. Rotación: revocar suscripciones anteriores y volver a suscribirse con claves nuevas.
- El navegador debe admitir Service Worker y Push API en contexto seguro (HTTPS o loopback local). Admitidos inicialmente endpoints HTTPS específicos de FCM y Mozilla. No aceptar otros destinos, redirecciones ni rutas arbitrarias. El usuario autoriza explícitamente desde el centro de notificaciones; máximo cinco dispositivos, autorización de 30 días, sin enviar avisos anteriores a su autorización. Al revocar todos los dispositivos se purga el material técnico de las suscripciones propias; la entrega ya aceptada por un proveedor no se puede retirar. No usar dispositivos compartidos.
- Push sin payload: firma VAPID (RFC 8292), TTL 60 s (RFC 8030); el service worker muestra texto genérico y abre el portal raíz, sin datos de expediente ni caché. Se registra aceptación, fallo o incertidumbre; solo HTTP 429 permite hasta tres intentos con pausa mínima de 60 s, sin garantía de entrega final. Validar compatibilidad y política de Retry-After en el cierre. La notificación del sistema operativo usa el idioma del navegador.
- El cierre debe probar en dos cuentas ficticias: consentimiento concedido y denegado, alta propia y revocación, rechazo de destino ajeno, evento confirmado tras suscripción, llegada de aviso genérico y enlace, cambio de permisos y sesión, revocación de destino expirado, aislamiento de historial y pruebas de correo para activación, recuperación y verificación. El test HTTP `npm run test:integration:push` solo consulta disponibilidad y comprueba denegaciones; no realiza envíos ni cambia suscripciones. Las pruebas unitarias usan proveedores simulados. No habilitar canales reales en producción con este avance sin validación de seguridad, anti-abuso y privacidad.

### Avance 20 — recuperación extraordinaria y corrección de listados

La migración 020 crea el grupo técnico `di_beta_recuperacion` (NOLOGIN), inicialmente sin miembros. No conceder este grupo a `di_beta_seguridad`, `di_beta_portal`, cuentas compartidas ni a la aplicación web. Un administrador de PostgreSQL puede crear un LOGIN individual dedicado, sin otros privilegios administrativos, asignarle el grupo temporalmente y establecer su contraseña mediante `\password` en psql (no poner contraseñas en scripts, argumentos o Git). Revocar la membresía al concluir. La función registra la identidad autenticada de PostgreSQL (`session_user`), motivo y referencia resoluble a la autorización. La comprobación material y custodia de esa autorización corresponden al operador y a la institución; la función no autentica el documento externo. El operador debe confirmar que se trata de una circunstancia extraordinaria, no de una transferencia ordinaria. No ejecutar sobre titulares reales durante la aceptación; utilizar una copia aislada con cuentas ficticias y detener la aplicación durante el mantenimiento.

Ejecutar desde la raíz, únicamente con el LOGIN técnico individual autorizado: `psql -X -h 127.0.0.1 -p 5432 -U <operador_individual> -d direccion_informatica_pruebas -W -v ON_ERROR_STOP=1 -f scripts/recuperar-titularidad-beta.sql`. El comando muestra la asignación y el destino, solicita referencia, motivo y confirmación exacta. La transacción conserva historial, cancela pendientes ordinarios, cierra la asignación anterior, abre la nueva, revoca sesiones y tokens no consumidos de ambos y audita el hecho como CLI. No representa aceptación del saliente. Las solicitudes de cambio de correo que queden pendientes podrán requerir reemisión. La revisión de evidencia técnica completa se realiza administrativamente, no se expone en el portal.

Los listados admiten corrección de selección en borrador y preparación de una nueva versión desde una publicada, manteniendo el mismo periodo, modalidad y tipo. La versión anterior sigue pública hasta autorización de la nueva; las versiones retiradas no se reactivan. Se revalidan origen, selección y revisión antes de guardar o publicar. Los identificadores públicos continúan bloqueados por defecto (`BETA_PUBLICAR_REGISTRO_UNIVERSITARIO`); no habilitar sin aprobación institucional. Pruebas de aceptación: comprobar que la cuenta sin permiso documental no ve listados privados, modificar la selección, comprobar revisión obsoleta rechazada y, con datos ficticios y política expresamente aprobada, sustituir la versión vigente. En copia aislada, probar cancelación del comando, rechazo del login web, autorización técnica válida y revocación efectiva de sesiones y tokens.

### Flujos de aceptación B29 (escritura explícita, solo Windows/5433)

Con el backend normal detenido, `npm run beta:flows` usa el lanzador protegido y una API temporal. Confirmar `PROBAR-5433` e introducir las credenciales técnicas y las del Director vigente de aceptación; no se escriben en `.env`. Los perfiles B24 de registro, correspondencia y preparación de publicaciones deben conservar sus permisos de prueba.

Cada ejecución añade una cuenta ficticia B29 (desactivada al completar), cuatro solicitudes físicas (aceptación y rechazo por categoría), ocho avisos internos comprobados y un comunicado con PNG (retirado al finalizar). No cambia el catálogo académico ni los registros B24 existentes. Se utiliza el tercer periodo ficticio B24, no los dos alcances históricos de listados cerrados. La referencia de requisitos del trámite aceptado es explícitamente ficticia: no acredita normativa universitaria. No se envían correos ni push externos. El diario `flujos-beta29-<uuid>.jsonl` queda en el perfil de aceptación, sin contraseñas ni tokens. Ante interrupción, revisar el diario y el estado de los registros antes de repetir: no hay borrado automático ni rollback global de operaciones HTTP ya confirmadas. Un fallo antes de retirar una publicación puede requerir revisar su ficha. Los avisos se esperan de forma acotada mediante la API; no se insertan directamente. El flujo no sustituye la revisión manual de imágenes, formularios ni canales externos.
