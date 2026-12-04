# Ciclo 2 — R05: asistente flotante e historial propio

## Línea base y alcance

R04 aceptado manualmente 14/14. Evidencia aportada por el usuario: pruebas específicas de navegación 8/8, docentes 12/12, regresión Playwright 82/82 (46,2 s). Se mantienen sus dos ajustes manuales: configuración de Playwright con `serviceWorkers:'block'` y `DI_E2E_API_SIMULADA:'1'`, y las tres referencias a `Nombre documentado` en las pruebas docentes. Inventario precedente 153/153, dos archivos sin referencia ya documentados, cero faltantes o inconsistencias. No repetir migraciones.

Fuente funcional: CU-31, capítulo 5 del documento final TG1 (M05, RF-23/24/25). El asistente se abre desde una pantalla privada, con permiso específico; el historial, mensajes, archivos y fuentes permanecen asociados a su titular. La observación del usuario pide una mascota y la misma ventana al abrir una conversación desde su historial, sin desplazarse al final de la página. También se solicita eliminar `(texto)` de `Registro universitario`, únicamente en CU-16.

## Implementación

- `Access.tsx`: `AssistantHost` único por cuenta y conjunto efectivo de roles/permisos, fuera del límite de módulo que cambia al navegar. Mascota robot SVG integrada, sin recurso externo, accesible con teclado. La vista privada sólo la presenta si `canOpen('assistantChat',perfil)` es verdadero. El módulo `AssistantChat` conserva `lazy`; ni el portal ni otras pantallas autorizadas inician solicitudes al asistente antes de abrir la mascota o el historial.
- `AssistantChat.tsx`: un único diálogo nativo modal anclado abajo a la derecha en escritorio y a pantalla completa en móvil (hasta 600 px). El historial se muestra únicamente en la pantalla de asistente existente, con paginación; `Abrir` y `Nueva conversación` abren el mismo diálogo. El encabezado recibe foco, Escape minimiza, el navegador restaura el foco. Mientras hay una solicitud activa no se minimiza; se informa y las llamadas tienen límites de espera de cliente (GET 20 s, POST y transferencias 60 s por solicitud). No hay reenvío automático ni garantía de cancelar la operación del servidor tras timeout.
- El saludo es una plantilla de interfaz, no un turno generado por IA. Abrir la mascota no crea registros ni invoca un modelo. La creación sigue siendo explícita. Se identifica visualmente la pantalla de apertura sin transferir su contenido ni su identificador al proveedor. Se conserva el contrato de consultas GENERAL, INSTITUCIONAL y OPERACION, permisos, confirmación, conteo, fuentes, voz local y análisis documental supervisado. No se modifica el backend ni se amplía la autorización.
- Minimizando se conserva en memoria el borrador de texto y filtros de la conversación de esa sesión, no los adjuntos sin confirmar ni las confirmaciones. Se limpia la presentación de mensajes y fuentes, se detiene reproducción, se desmonta el control de captura de voz (aborta reconocimiento) y se revalida el historial antes de mostrarlo otra vez. Seleccionar otra conversación o iniciar una nueva sustituye el borrador actual. No se almacena contenido de chat en almacenamiento del navegador. Al salir, expirar sesión o perder acceso, el host se desmonta; al cambiar derechos se reinicia el estado de la sesión del asistente. La comprobación periódica de permisos de Access sigue siendo la existente; cada solicitud al servidor mantiene su propia autorización.
- Tras una respuesta confirmada se muestra el turno y, cuando existen anteriores, se recupera el historial propio por GET revalidado; si la lectura falla por indisponibilidad, se avisa que el turno fue guardado y no se reenvía. Si hay denegación, se limpia la presentación privada. No se incorporan turnos anteriores al contexto del modelo. Se enfoca la respuesta nueva, se conserva el tratamiento de turnos ocultos y se evita presentar sus fuentes.
- `AcademicRecords.tsx`: etiqueta bilingüe `Registro universitario` / `University registration`; dato textual, límite, validación y ceros a la izquierda sin cambios. Sólo se actualiza el selector correspondiente de `antecedentes-c2r03.spec.ts`; no se cambian los selectores de docentes.
- Diseño consistente con los cuatro temas existentes. Sin nuevas dependencias, migraciones, credenciales, permisos, proveedor externo o cambios en SQL. R06 queda pendiente: GroqCloud Free y Whisper según alcance autorizado, sin activar servicios externos desde R05.

## Verificaciones

- 356 pruebas de código ejecutadas satisfactoriamente (352 previas + cuatro comprobaciones estáticas R05). Typecheck de backend y frontend, compilación de backend y comprobación de aplicación del patch. Se adaptó una comprobación estática anterior de carga diferida para verificar la puerta de autorización y el host nuevo; no se elimina la exigencia de lazy ni la autorización.
- Cinco escenarios nuevos en `tests/e2e/asistente-c2r05.spec.ts`, escritorio y móvil (10 ejecuciones). Enumeración completa: 92 pruebas. Incluyen apertura sin consulta anticipada, saludo sin creación, confirmación de dos turnos con historial revalidado, conservación de borrador, retiro de adjuntos, apertura desde historial y nueva conversación, denegación, foco, diseño móvil, separación de cuentas, cancelación de reconocimiento local y sesión vencida. Todas usan API simulada, sin enviar peticiones a proveedor real.
- Limitación del entorno de desarrollo: las dependencias nativas disponibles pertenecen a Windows; Vite en Linux no encuentra `@rollup/rollup-linux-x64-gnu`. No se pudo ejecutar la compilación del frontend ni el navegador real; ejecutar en Windows `npm run build`, `npm run test:bundle`, `npm run test:e2e -- tests/e2e/asistente-c2r05.spec.ts` (10 esperadas), y `npm run test:e2e` (92 esperadas). No declarar aceptación antes de obtener resultados.

## Aceptación manual (datos ficticios)

1. Mascota visible desde Inicio y otras pantallas privadas autorizadas; ausente en portal y cuentas sin CU31.
2. Abrir mascota: saludo inmediato y ventana visible, sin crear conversación automáticamente.
3. Nueva conversación explícita, consulta confirmada y respuesta en la ventana.
4. Segundo turno y mensajes anteriores revalidados.
5. Minimizar, navegar, reabrir: mismo chat y texto pendiente; documentos no confirmados descartados, confirmación requerida otra vez.
6. Historial en Asistente inteligente; `Abrir` y `Nueva conversación` muestran la ventana, no una ficha debajo del listado.
7. Verificar foco, Escape y pantalla móvil, cuatro temas e idiomas.
8. Cerrar sesión: sin mascota ni datos privados; otro titular no hereda conversaciones.
9. Verificar etiqueta `Registro universitario` sin `(texto)` en titulación.

No es necesario crear documentos para probar R05. Si se confirma análisis de archivos ficticios, revisar inventario después de detener backend. La IA general sigue desactivada por defecto, con mensajes honestos de indisponibilidad: no confundir una respuesta convencional con una generación de modelo. El cierre de R05 requiere aceptación manual y regresión en Windows.

## Corrección de aceptación R05

Evidencia de Windows: 356/356 pruebas de código, typecheck, compilación de ambos espacios y `BUNDLE C2 A10 OK` (248706 bytes de entrada, 19 chunks); Playwright específico 6/10. Los dos escenarios fallidos se repiten en escritorio y móvil.

- Al revalidar la conversación se desmonta y vuelve a montar el compositor. El textarea controlado puede contener texto inicial dentro de la etiqueta envolvente; Chromium/Playwright no resuelve entonces `Mensaje` como etiqueta exacta. Se reprodujo aisladamente con Chromium y se corrigió mediante asociación explícita de etiqueta e identificador, sin alterar la conservación del borrador ni el requisito de confirmación. Se comprueba el valor y el nombre accesible al reabrir.
- La simulación de transferencias admite únicamente GET con sesión vigente; una petición de lectura en tránsito con un token previamente revocado devuelve 401. Un token desconocido sigue fallando la prueba. La revocación exige POST y token activo. No se relajan los controles de acceso al asistente ni se cambian rutas reales, tiempos de espera o permisos.
- Repetir las 10 ejecuciones específicas y, si pasan, las 92 de regresión. No repetir migraciones ni inventario por esta corrección.
