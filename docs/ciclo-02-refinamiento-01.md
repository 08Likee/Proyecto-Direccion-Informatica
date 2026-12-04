# Ciclo 2 — Refinamiento R01: ambientes y eventos

## Línea base y alcance

- Avances A01–A10, correcciones SQL 036, bundle y E2E, cierre candidato técnico.
- Evidencia anterior del usuario: 328/328 pruebas principales, 44/44 Playwright, 5/5 extracciones, 570/570 solicitudes B30, 145/145 originales; dos huérfanos conservados.
- Aceptación manual: 9/14; pendientes solicitudes docentes, eventos/ambientes, titulación/investigación, asistente y voz.
- Fuente: ObservacionesC2.docx, página 1 (CU-15); capítulo 5 de GRUPO #6 - FINAL TG1.docx, CU-14 y CU-15, RF-15. No se modifica el contrato físico ni se amplía la competencia de resolución.

## Decisiones confirmadas para la fase de refinamiento

1. Titulación: gestión obligatoria y periodo opcional. R03 estudiará referencia a periodo existente, coherencia con gestión y registros previos sin periodo; no se deducirá semestre ni se alterará el esquema en R01.
2. Modalidades confirmadas por el usuario: Proyecto de grado, Tesis, Trabajo dirigido, Diplomado, Excelencia, Buen rendimiento. R03 conservará distinción respecto de modalidad académica y procedencia del dato histórico. La confirmación del usuario no sustituye el respaldo normativo que corresponda.
3. Navegación: últimas diez funciones distintas utilizadas por cuenta, ordenadas por acceso reciente; permisos vigentes, no datos de negocio. R04.
4. GroqCloud y Whisper: pruebas exclusivamente ficticias, sin contratar ni cambiar a un plan de pago (presupuesto US$0), sin enviar documentos institucionales reales. R06 debe comprobar Free, cuotas efectivas y manejar 429; no se activa proveedor ni se solicita clave en R01. Referencias públicas consultadas: https://console.groq.com/docs/rate-limits, https://console.groq.com/docs/billing-faqs y https://console.groq.com/docs/speech-to-text (2026-12-04).

## Corrección OBS-01

Antes, `begin()` anulaba `availability` pero la confirmación dependía de ella. La consulta anterior y el alta compartían el mismo ambiente, intervalo y revisión sin que los controles de revisión estuvieran presentes en el alta.

Ahora la consulta independiente conserva su estado. Al iniciar el alta se copian únicamente ambiente y horario (si constan), NO el sello de revisión. Se ocultan filtros y listado durante alta/realización, se enfoca el encabezado y se permite completar y revisar todo el horario dentro del formulario. Se mantiene la posibilidad de cancelar y volver al listado. El alta tiene una revisión propia, ligada al ambiente y al intervalo civil normalizado, sin conversión a la zona del navegador. Cambio de ambiente u horario, nueva consulta y respuesta 409 de alta invalidan revisión y reconocimiento previo de conflicto. Se deshabilitan controles durante operaciones. La confirmación muestra requisitos pendientes y el error cerca de la acción. Soporte físico requiere nombre y referencia; digital requiere selección de archivo, extensión y tamaño admitidos; el servidor verifica la firma real y los permisos. Cambiar soporte descarta el archivo seleccionado.

El alta sigue enviando datos, sello de revisión, evidencia y confirmación al mismo endpoint. Solicitud pendiente no crea ni bloquea reserva. Conflicto conocido permite solicitud pendiente únicamente tras reconocimiento explícito; reserva confirmada requiere resolución autorizada, evidencia y nueva comprobación por el servidor. Un error de refresco posterior a una alta confirmada no vuelve a presentar el formulario como si no se hubiera registrado. Reprogramación/cancelación siguen sin habilitarse hasta validar el procedimiento institucional.

CU-14: se separa alta/realización de listado, se muestran requisitos de datos, intervalos, cantidades, coincidencias, motivo y revisión de diferencias. No se cambia la semántica de eventos históricos ni de reserva asociada. Sin evidencia disponible sigue siendo una opción del flujo de eventos, no de solicitudes de ambiente. Validaciones avanzadas (p.ej. nombres de expositores, realización futura, firma documental y compatibilidad de reserva) siguen a cargo del backend. No se promete validación completa de cada regla en cliente.

## Pruebas y aceptación

- Cuatro pruebas principales nuevas de hora civil, sello ligado a intervalo/ambiente, respaldo y contrato UI; objetivo total 332/332.
- Cuatro escenarios Playwright x escritorio/móvil = ocho ejecuciones nuevas; objetivo 52/52 total. API simulada aislada. Incluye consulta seguida de alta, respaldo físico, alta digital con bytes exactos simulados, conflicto y 409, permisos, alta de evento sin reserva. La prueba digital verifica transporte, no extracción o firma; el backend conserva sus validaciones previas.
- No hay migración ni dependencia nueva. Aplicar sobre la última corrección E2E, no sobre A04 directamente.
- Con backend y frontend detenidos: `npm test`, `npm run typecheck`, `npm run build`, `npm run test:bundle`, `npm run test:e2e -- tests/e2e/eventos-c2r01.spec.ts`, `npm run test:e2e`.
- Comprobación local de desarrollo: typecheck y pruebas principales; compilación Vite y ejecución Playwright bloqueadas por dependencia nativa Linux de Rollup ausente en el ZIP Windows. La ejecución en Windows y aceptación manual quedan pendientes.
- Después de pruebas verdes, iniciar `npm run beta:start` en una terminal y `npm run dev:frontend` en otra. Usar exclusivamente perfil de aceptación 5433, cuenta autorizada y datos ficticios. Abrir ambientes, seleccionar un ambiente y horario, consultar, pulsar registrar y verificar que el formulario trae los datos pero pide consulta propia; completar organizador, objeto y respaldo físico o PDF ficticio, consultar dentro del formulario, confirmar y comprobar ficha PENDIENTE sin reserva. Si hay conflicto conocido, probar reconocimiento; no confirmar reservas reales. Si se realiza alta, guardar el identificador y ejecutar inventario al terminar. No repetir altas innecesarias. Confirmar estado de CU-14: consulta, alta de evento ficticio si hace falta, evidencia y realización sin crear reserva. Registrar cualquier observación y dejar marcado solo lo comprobado.
- No se ha validado voz, proveedor generativo, catálogos de R03 ni otras observaciones. R02 seguirá después de aceptación R01; Beta 2 no se etiqueta todavía.
